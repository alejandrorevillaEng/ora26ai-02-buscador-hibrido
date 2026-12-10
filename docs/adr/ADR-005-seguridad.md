# ADR-005 · Seguridad: controles de acceso, auditoría y retención

Estado: aceptado (2026-12-10; propuesto el 2026-12-08) · Autor: E054 · Revisor: E048 · Tema: T7 · Fase: F7

## Contexto

El dato sensible del caso es el **historial de búsquedas de cada cliente**. Es un dato personal sujeto al RGPD: puede revelar talla, gustos o incluso eventos de su vida («algo para una boda»). Hay tres actores con necesidades distintas:

| Actor | Necesita | No debe |
|---|---|---|
| Cliente web | Buscar y filtrar el catálogo | Ver el historial de otros clientes |
| Responsable de catálogo | Mantener productos y sinónimos | Ver el historial identificado |
| Analista de marketing | Ver qué búsquedas fallan, en agregado | Saber qué buscó cada cliente |

## Opciones

1. Vistas por actor, sin más controles.
2. **Roles mínimos por actor + historial separado + vista de agregados + Data Redaction + auditoría unificada.**
3. VPD (políticas de filas) sobre el historial.

## Decisión

**Opción 2.**

- **Un rol por actor, con lo mínimo:**
  - `ROL_CLIENTE`: ejecutar el procedimiento de búsqueda. No tiene SELECT directo sobre las tablas.
  - `ROL_CATALOGO`: DML sobre productos, tallas, stock y sinónimos. Nada sobre el historial.
  - `ROL_ANALISTA`: SELECT sobre la vista `V_BUSQUEDAS_AGREGADAS` (búsqueda normalizada, día, número de veces y número de veces sin resultados). Nada sobre la tabla del historial.
  - Tres usuarios de prueba por actor (9 en total).
- **Historial separado:** una tabla `HISTORIAL_BUSQUEDAS` propia, con `cliente_id`, sin datos del catálogo. El texto de la búsqueda no lleva nombre ni correo.
- **Data Redaction (FULL) sobre `cliente_id`** para cualquier sesión que no sea la del propietario o la de operación autorizada. Así, aunque alguien consiguiera un SELECT por error, no vería quién buscó.
- **Auditoría unificada:**
  - SELECT sobre `HISTORIAL_BUSQUEDAS`;
  - DDL sobre el esquema `BRISA_OWNER`;
  - inicios de sesión fallidos;
  - cambios de privilegios (`GRANT` y `REVOKE`).
- **Retención:**
  - historial de búsquedas, **6 meses** (minimización del RGPD), con una purga diaria mediante un job (ADR-001);
  - auditoría, **90 días**, con `DBMS_AUDIT_MGMT`.
- **Análisis de privilegios** con `DBMS_PRIVILEGE_CAPTURE` durante una carga real, para demostrar que ningún rol tiene un privilegio que no usa.

## Por qué no las otras

- **Solo vistas:** el responsable de catálogo o un DBA con acceso a la tabla seguiría viendo quién buscó qué, y no quedaría rastro de quién consultó el historial.
- **VPD:** sirve para filtrar filas («cada cliente ve las suyas»), pero el problema aquí es una **columna** (quién) y un **agregado** (qué falla). Redaction y la vista lo resuelven con menos complejidad.

## Consecuencias

- \+ Cada actor tiene exactamente lo que necesita, y se puede demostrar con pruebas que fallan si alguien rompe el control.
- \+ Hay rastro de cada acceso al dato personal (RGPD, responsabilidad proactiva).
- − Redaction añade algo de coste a las consultas sobre el historial. Como no está en la ruta del buscador, no afecta al p95.
- − La auditoría ocupa espacio. Se mide en F7 y se purga a los 90 días.

## Cómo se comprueba

- `tests/acceso.sh` con **20 pruebas (10 permitidas y 10 denegadas)**, cada una ejecutada con la cuenta del actor y con su resultado esperado (permitida, o denegada con ORA-00942, ORA-01031 u ORA-01017). Sin ningún privilegio sobre una tabla, Oracle responde ORA-00942 (como si no existiera) y no ORA-01031, así que tampoco revela que la tabla existe. Por ejemplo: el analista no puede leer `HISTORIAL_BUSQUEDAS`, el catálogo ve `cliente_id` oculto y `BRISA_OWNER` no puede conectarse (ADR-001).
- Registros de `UNIFIED_AUDIT_TRAIL` generados por esas pruebas.
- Evidencia E07: `docs/evidencias/F7/F7-acceso.txt` (20/20 PASS el 2026-12-09, con la demostración de Redaction y el rastro de `UNIFIED_AUDIT_TRAIL`).

## Medido en F7 (segunda parte, 2026-12-09)

`tests/privilegios.sh` (evidencia `docs/evidencias/F7/F7-privilegios.txt`) captura con `DBMS_PRIVILEGE_CAPTURE` el trabajo normal de BRISA_APP, CATALOGO1 y ANALISTA1:

- **BRISA_APP solo usa `EXECUTE` sobre `BUSCADOR_API`** (por `ROL_CLIENTE`), además de `CREATE SESSION`. La aplicación no toca ninguna tabla.
- **ANALISTA1 solo usa `SELECT` sobre `V_BUSQUEDAS_AGREGADAS`.**
- **ROL_CLIENTE y ROL_ANALISTA no tienen ningún privilegio sin usar.** Los que quedan sin usar son de ROL_CATALOGO (altas y bajas de productos, sinónimos y vectores). Son las funciones del responsable de catálogo que justifica este ADR; la carga de la captura solo consulta y cambia stock y precio. Por eso la afirmación se matiza: ningún rol tiene privilegios que su actor no necesite, y los no usados en la captura están justificados uno a uno.
- **Espacio de la auditoría:** 39,4 MB en AUDSYS el primer día de pruebas, con la retención de 90 días ya programada.
