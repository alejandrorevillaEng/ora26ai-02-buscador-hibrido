# ADR-006 · Continuidad: ARCHIVELOG, backup y recuperación

Estado: aceptado (2026-12-10; propuesto el 2026-12-08) · Autor: E054 · Revisor: E048 · Tema: T9 · Fase: F8

## Contexto

El caso fija **RPO de 24 h** (se puede perder como mucho un día de datos) y **RTO de 1 h** (el servicio vuelve en menos de una hora). El RTO **incluye reconstruir el índice vectorial y el de Oracle Text**. La base es pequeña (menos de 1 GB), pero la parte de IA tarda en regenerarse: hay que calcular los embeddings y montar el grafo HNSW.

Limitaciones de Oracle Free: no hay `RECOVER TABLE` ni paralelismo mayor que 1, pero sí Flashback Table, Flashback PDB y PITR de PDB.

## Opciones

1. **NOARCHIVELOG** con un backup en frío diario (parando la base).
2. **ARCHIVELOG + backup RMAN completo diario + archivelogs**, con Data Pump como copia lógica.
3. ARCHIVELOG + RMAN incremental (nivel 0 semanal y nivel 1 diario).

## Decisión

**Opción 2.**

- **ARCHIVELOG** activado (`SHUTDOWN IMMEDIATE`, `STARTUP MOUNT`, `ALTER DATABASE ARCHIVELOG`).
- **RMAN:**
  - `BACKUP DATABASE PLUS ARCHIVELOG` diario;
  - `CONFIGURE RETENTION POLICY TO RECOVERY WINDOW OF 7 DAYS`;
  - comprobación con `RESTORE DATABASE VALIDATE`.
- **Data Pump** (`expdp`) del esquema `BRISA_OWNER` como copia lógica. Es la misma que va en la release de F9.
- **Fallo que se simula: la pérdida del índice vectorial.** Es el fallo más probable de la parte de IA (un `DROP` por error, una corrupción o la memoria de Vector Pool perdida tras un reinicio) y el más grave para el negocio: sin el índice, el buscador vuelve al 18 % de búsquedas sin resultados. Se cronometran dos caminos y se documenta el más rápido:
  1. **Reconstruir** el índice desde la tabla de vectores (`CREATE VECTOR INDEX …`).
  2. **Restaurar** la PDB a un punto anterior al fallo (PITR de PDB o Flashback PDB).
- Después de recuperar se vuelve a medir el **recall@10** de F4: tiene que salir igual (±1 %).

## Por qué no las otras

- **NOARCHIVELOG y backup en frío:** cumple el RPO de 24 h, pero obliga a parar el servicio cada día y no permite volver a un punto concreto (por ejemplo, justo antes de un `DROP`).
- **Incrementales:** con menos de 1 GB, un backup completo diario tarda poco y simplifica la restauración (un solo nivel). El incremental compensa en bases grandes, y esta no lo es.

## Consecuencias

- \+ Con los archivelogs, el RPO real es de minutos, muy por debajo de las 24 h.
- \+ Hay un procedimiento probado y cronometrado (runbook), no teórico.
- − Los archivelogs y los backups ocupan disco en el portátil. La FRA se dimensiona en F8 y se purga con la política de retención.
- Medido en F8 (2026-12-08): la imagen de Free **ya viene en ARCHIVELOG**, así que no hizo falta reiniciar. Pero no tenía FRA y los archivelogs iban a `$ORACLE_HOME/dbs/arch`, dentro del contenedor, donde se perdían al recrearlo. La FRA inicial del simulacro era de `10G`.
- Después, el 2026-12-10, la FRA se llenó (`ORA-19809`) y la base no arrancaba. Se subió el tope a `20G` en `sql/80_continuidad.sql`; el cambio queda reflejado en `docs/runbook-recuperacion.md`, escenario 6, y en la entrada 27 de la bitácora. El primer backup más su validación tarda 23 s con la base vacía.
- − Todo vive en el mismo portátil, así que no se cumple la regla 3-2-1. Se recoge como riesgo en el informe.

## Cómo se comprueba

- `docs/runbook-recuperacion.md` con los pasos exactos.
- Simulacro cronometrado con `date` antes y después: fallo provocado, recuperación, **RTO medido** y **RPO real** (filas perdidas).
- El recall@10 antes y después.
- Evidencia E08. `aceptacion.sh` → **CA5** (RTO ≤ 1 h y recall igual ±1 %).

## Medido en F8 (simulacro, 2026-12-10)

`tests/ca5.sh` (evidencia `docs/evidencias/F8/F8-simulacro.txt`) borra el índice HNSW y cronometra los dos caminos:

- **Camino A (reconstruir): RTO 0,71 min, RPO 0** y recall igual (99,75 → 99,75, con el evaluador de F5). Es el camino que se documenta para este fallo.
- **Camino B (Flashback PDB): RTO 0,10 min**, pero pierde todo lo posterior al punto de restauración, y la primera búsqueda tarda 0,7 s mientras se recarga el grafo. Se reserva para daños mayores que el índice.
- **Hallazgo:** sin el índice, el buscador **no** se queda sin resultados, como suponía el contexto de este ADR. `FETCH APPROX` pasa a búsqueda exacta (182 ms con la búsqueda de F5). Además, con el ranking adaptativo de F5 la rama semántica solo se usa cuando no hay coincidencia exacta, así que perder el índice afecta a pocas consultas. Por eso el recall no se mueve. El impacto real de perder el índice es el coste de CPU con carga (F6), no la disponibilidad.
- **CA5 se cumple:** RTO ≤ 60 min y recall igual (±1) en los dos caminos.
- Estas cifras corresponden al simulacro F8 en `oraia-02`: `0,71 min` por
  reconstrucción y `0,10 min` por Flashback. La aceptación final posterior de
  F9 en `oraia-02-prueba` es una medición distinta: `3,09 min` y `0,83 min`,
  con recall `99,75 %`.
- **Escenario 2 (Oracle Text), `tests/texto.sh`:** perder el índice de texto **sí** tumba el buscador (ORA-30600 / DRG-10599 en cada búsqueda), pero se recrea en 0,04 min. RTO 0,06 min y RPO 0. El índice más crítico es el que más rápido se recupera.
