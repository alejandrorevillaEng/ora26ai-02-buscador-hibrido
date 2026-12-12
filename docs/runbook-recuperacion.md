# Runbook de recuperación · Proyecto 02

Procedimiento del ADR-006. Objetivos del caso: **RPO 24 h** (como mucho un día de datos perdido) y **RTO 1 h** (servicio de vuelta en menos de una hora, **incluidos el índice vectorial y el de Oracle Text**).

> **Estado:** escenario 1 medido en el simulacro de F8 (2026-12-10, `tests/ca5.sh`, evidencia `docs/evidencias/F8/F8-simulacro.txt`), con los 80.000 productos y sus vectores. El escenario 2, con `tests/texto.sh` (evidencia `docs/evidencias/F8/F8-texto.txt`).

## Qué protege a la base

| Mecanismo | Dónde | Para qué |
|---|---|---|
| ARCHIVELOG | Archivelogs en la FRA `/opt/oracle/oradata/fra` (volumen `oraia-02-data`) | Recuperar hasta el último cambio confirmado (RPO real de minutos) |
| Backup RMAN diario (`scripts/backup.sh`) | `fra/FREE/backupset` + autobackup del controlfile y del SPFILE | Restaurar datafiles, la PDB o la base entera |
| Retención de 7 días | Política de RMAN | Poder volver a cualquier punto de la última semana |
| Flashback Database (24 h) | `fra/FREE/flashback` | Volver atrás la PDB en minutos sin restaurar ficheros |
| Data Pump del esquema `BRISA_OWNER` | Release de GitHub (F9) | Copia lógica **fuera del portátil** |

> ⚠️ **Hallazgo de F8 (2026-12-08):** la imagen de Free ya venía en ARCHIVELOG, pero sin FRA, así que los archivelogs se escribían en `$ORACLE_HOME/dbs/arch`, **dentro del contenedor**. Si se recreaba el contenedor, se perdían. `sql/80_continuidad.sql` los lleva a la FRA, dentro del volumen.

## Comprobaciones diarias

```bash
bash scripts/backup.sh       # backup + borrar lo obsoleto + RESTORE DATABASE VALIDATE (unos 25 s con la base vacía)
bash scripts/verificar.sh    # incluye ARCHIVELOG, FRA y Flashback
bash scripts/salud.sh        # espacio y Vector Pool
```
En producción, `backup.sh` lo lanzaría `cron` todos los días a las 02:00.

## Escenario 1 · Pérdida del índice vectorial (el que se simula, CA5)

Síntoma: el índice `IX_PRODUCTOS_HNSW` desaparece o queda inválido. Por ejemplo, `ORA-51962` tras reiniciar sin Vector Pool, o un `DROP INDEX` por error. **Medido en el simulacro: la búsqueda no se cae.** `FETCH APPROX` pasa a búsqueda exacta y sigue devolviendo resultados (182 ms frente a 319 ms con el índice, con la búsqueda de F5: la búsqueda exacta con 80.000 vectores es barata y la rama semántica solo se usa cuando no hay coincidencia exacta). El riesgo real es el coste de CPU cuando hay carga, no que el buscador deje de responder.

**Camino A · Reconstruir el índice** (no se pierde ningún dato: los vectores siguen en la tabla):
```sql
-- como SYSDBA
ALTER SESSION SET CONTAINER = IAPDB;
ALTER SESSION SET CURRENT_SCHEMA = BRISA_OWNER;
-- la misma sentencia de sql/30_ia.sql (F4)
CREATE VECTOR INDEX ix_productos_hnsw ON productos_vec(embedding)
  ORGANIZATION INMEMORY NEIGHBOR GRAPH DISTANCE COSINE WITH TARGET ACCURACY 95;
```

**Camino B · Volver atrás la PDB** (si el daño es mayor que el índice):
```sql
-- como SYSDBA, en CDB$ROOT
ALTER PLUGGABLE DATABASE IAPDB CLOSE IMMEDIATE;
FLASHBACK PLUGGABLE DATABASE IAPDB TO TIMESTAMP (SYSTIMESTAMP - INTERVAL '15' MINUTE);  -- o TO RESTORE POINT …
ALTER PLUGGABLE DATABASE IAPDB OPEN RESETLOGS;
```

Después de cualquiera de los dos: comprobar que el índice HNSW está en el Vector Pool (`salud.sh`, apartado 8) y **medir el recall@10 de F4: tiene que salir igual ±1 %**.

| Medida (simulacro de F8, 2026-12-10) | Camino A · reconstruir | Camino B · Flashback PDB |
|---|---|---|
| Tiempo hasta servicio (RTO) | **0,71 min** (el índice se crea en 0,67 min) | **0,10 min** |
| Primera búsqueda después | 173 ms | 680 ms (el grafo HNSW se vuelve a cargar en el Vector Pool) |
| Datos perdidos (RPO real) | **0** | **todo lo posterior al punto elegido** |
| Recall@10 antes / después | 99,75 / 99,75 | 99,75 / 99,75 |

**Qué camino usar:** el **A**, siempre que el daño sea solo el índice. Tarda menos de un minuto y no pierde nada. El B es más rápido, pero en un incidente real no hay un punto de restauración justo antes del fallo, así que se vuelve a un `TIMESTAMP` y **se pierden los cambios de catálogo** desde ese momento (precios, stock). Solo compensa si el daño va más allá del índice (por ejemplo, un borrado de datos). Las dos opciones quedan muy por debajo del RTO de 1 h.

> El recall@10 se mide con `datos/evaluar.py` de F4 (contra los `esperados` del CSV). En F5 se cambia a la relevancia por atributos (ADR-002), así que el valor absoluto cambiará. Para CA5 solo importa que sea **igual antes y después** (±1 punto), y lo es en los dos caminos.

## Escenario 2 · Pérdida del índice de Oracle Text

Síntoma: **todas** las búsquedas fallan con `ORA-30600: Oracle Text error DRG-10599: column is not indexed`. Al contrario que el HNSW, sin este índice el buscador **sí se cae**, porque `CONTAINS` no puede funcionar sin él.

```sql
-- como SYSDBA, la misma sentencia de sql/30_ia.sql (F4)
ALTER SESSION SET CONTAINER = IAPDB;
ALTER SESSION SET CURRENT_SCHEMA = BRISA_OWNER;
CREATE INDEX ix_productos_text ON productos(texto_busqueda)
  INDEXTYPE IS CTXSYS.CONTEXT PARAMETERS ('SYNC (ON COMMIT)');
-- si el índice existe pero está dañado: ALTER INDEX ix_productos_text REBUILD;
```
**Medido (2026-12-10, 80.000 productos):** el índice se crea en **0,04 min** (unos 3 s) y el RTO total, del fallo al servicio, es de **0,06 min**, sin perder datos.

## Escenario 3 · Pérdida o corrupción de un datafile

```bash
docker exec -it oraia-02 rman target /
```
```
RMAN> ALTER PLUGGABLE DATABASE IAPDB CLOSE;
RMAN> RESTORE PLUGGABLE DATABASE IAPDB;
RMAN> RECOVER PLUGGABLE DATABASE IAPDB;
RMAN> ALTER PLUGGABLE DATABASE IAPDB OPEN;
```
En Free no hay `RECOVER TABLE`: para recuperar una sola tabla, Flashback Table (si está en la ventana de undo) o Data Pump.

## Escenario 4 · Se pierde el contenedor, pero no el volumen

```bash
docker rm -f oraia-02          # (el accidente)
bash scripts/desplegar.sh      # crea otro oraia-02 con el mismo volumen: datos, FRA y backups intactos
```

## Escenario 5 · Se pierde el portátil o el volumen

Los backups de RMAN están en el mismo volumen, así que **se pierden con él**. No se cumple la regla 3-2-1, y esto va como riesgo en el informe. La salida es la release de GitHub (F9): `bash scripts/desplegar.sh` en otra máquina + `restaurar.sh` con el volcado de Data Pump. RPO = la fecha de la última release.

## Escenario 6 · La FRA se llena y la base no arranca

**Ocurrió de verdad el 2026-12-10**, en el contenedor de E054. Síntoma: `oraia-02` aparece `unhealthy`, las conexiones fallan (`ORA-01034`, `DPY-6001`) y el alert log muestra `ORA-19809: limit exceeded for recovery files` y `ORA-16038: log … cannot be archived`. La FRA había llegado a su tope (entonces, 10 GB). Sin sitio para archivar el redo, Oracle no abre la base, para no perder cambios.

```sql
-- docker exec -it oraia-02 sqlplus / as sysdba
STARTUP MOUNT
ALTER SYSTEM SET db_recovery_file_dest_size = 20G SCOPE = BOTH;
ALTER DATABASE OPEN;
-- comprobar qué ocupa la FRA
SELECT file_type, percent_space_used FROM v$recovery_area_usage WHERE percent_space_used > 0;
```

No se perdieron datos ni se borró ninguna copia. `sql/80_continuidad.sql` ya fija 20 GB, para que repetir `desplegar.sh` no vuelva a bajar el tope.

**Límite conocido:** un backup completo ocupa unos 2,7 GB, así que una semana de backups diarios sin comprimir puede rozar los 20 GB. Hay que vigilar el espacio con la consulta anterior. No hay que borrar archivelogs a mano: se usa `DELETE OBSOLETE` de RMAN, que respeta la política de 7 días.
