He leído la política de uso de IA de la asignatura.

# Declaración de uso de IA - Investigación U10

Proyecto 02 · E054 · E048

## Entrada 1 · F1 · configuración del repositorio en GitHub

- **Alumno:** E054
- **Herramienta:** Claude Code (Claude Opus 5.5), 2026-12-08
- **Prompt (literal):**
  > conectate a mi vault de obsidian y lee la nota investigacion ABD caso 02 y seguimos con F1

  > paso lo ponemos en publico 

  > estos comandos no los he puesto aun
- **Código / acción recibida:** Claude ejecutó con `gh` desde la cuenta del alumno: `gh repo edit --visibility public`; `PUT /repos/.../branches/main/protection` (PR obligatorio con 1 aprobación, `enforce_admins`, sin force-push ni borrado); `gh issue edit 10 --remove-assignee alejandrorevillaEng` y `gh issue edit 11 --add-assignee navarro807`.
- **Dónde se usó:** F1, paso 1 (repositorio y protección de `main`) y paso 2 (responsables de los Issues).
- **Propósito:** proteger `main` sin GitHub Pro (en un repositorio privado de cuenta gratuita la API devuelve 403) y dejar cada Issue con su responsable según el caso.
- **Qué hace:** al pasar el repositorio a público, GitHub permite reglas de rama sin plan de pago. La regla obliga a que todo cambio en `main` entre por un PR aprobado por el compañero, también para el propietario, y bloquea el force-push y el borrado de la rama. Con la reasignación, F9 queda a cargo de B y Aceptación de los dos.
- **Evidencia de ejecución:** `docs/evidencias/F1/F1-entorno.txt` (sección GitHub).

## Entrada 2 · F1 · etiqueta, hitos e Issues

- **Alumno:** E054
- **Herramienta:** Claude Code (Claude Opus 5.5), 2026-12-08
- **Prompt (literal):**
  > vamos a pasar a la parte 2 para hacerla completa 
- **Código / acción recibida:** script de PowerShell `crear_issues.ps1`, ejecutado por el alumno: crea la etiqueta `bloqueo`, los hitos H1–H4 y los Issues #1–#11 (Diseño, F1–F9 y Aceptación), cada uno con su responsable y su lista de tareas.
- **Dónde se usó:** F1, paso 2.
- **Propósito:** un Issue por fase con su responsable, como pide el flujo de trabajo del caso.
- **Qué hace:** recorre las fases del caso y, para cada una, llama a `gh issue create` con el título, el responsable (A o B), el hito que le toca y una lista de tareas sacada del enunciado. Antes crea la etiqueta `bloqueo` y los cuatro hitos con la API de GitHub, para que los Issues se puedan asociar a ellos.
- **Evidencia de ejecución:** `docs/evidencias/F1/F1-entorno.txt` (sección GitHub: `gh issue list`).

## Entrada 3 · F1 · scripts del entorno

- **Alumno:** E054
- **Herramienta:** Claude Code (Claude Opus 5.5), 2026-12-08
- **Prompt (literal):**
  > Sí, paso 3

  > Sí, paso 4

  > Sí, paso 5
- **Código / acción recibida:** el comando `docker run` del contenedor y las sentencias de creación de la PDB (ejecutados por el alumno); los archivos `scripts/config.sh`, `scripts/evidencia.sh` (adaptado de `scripts/ops/cabecera.sh` del kit del Lab 6), `scripts/desplegar.sh`, `scripts/verificar.sh`, `sql/00_pdb.sql`, `.gitignore`, `.gitattributes`, `config/.env.example` y `.github/pull_request_template.md`.
- **Dónde se usó:** F1, pasos 3 a 6 (rama `f1-entorno`).
- **Propósito:** que el entorno salga desde cero con un comando y que todas las evidencias lleven cabecera.
- **Qué hace:** `desplegar.sh` crea el contenedor `oraia-02` (si no existe) con el volumen `oraia-02-data` y el puerto 1502, espera hasta que la base está en READ WRITE, ejecuta `00_pdb.sql` y pone el prompt con el código del alumno. Se puede lanzar varias veces, porque cada paso comprueba antes si ya está hecho. `00_pdb.sql` crea IAPDB clonando la semilla; necesita `FILE_NAME_CONVERT` porque la CDB no tiene `db_create_file_dest` y no sabría dónde poner los ficheros. `SAVE STATE` hace que IAPDB se abra sola al reiniciar. `verificar.sh` hace cinco comprobaciones (contenedor en marcha, PDB abierta, estado guardado, servicio en el listener y conexión de `iaadmin`) y devuelve 1 si alguna falla, para poder usarlo en otros scripts. `evidencia.sh` saca de la propia base el contenedor, el DBID, la hora de arranque, el SCN y la hora UTC, de modo que la cabecera no se puede inventar desde el PC.
- **Evidencia de ejecución:** `docs/evidencias/F1/F1-entorno.txt`.

## Entrada 4 · Diseño · documentos del caso, matriz y arquitectura

- **Alumno:** E054
- **Herramienta:** Claude Code (Claude Opus 5.5), 2026-12-08
- **Prompt (literal):**
  > vale buen vamos a seguir con lo mio que hago ahora

  > me parecen bien la verdad muy completos
- **Código / acción recibida:** `docs/caso.md`, `docs/matriz.md` y `docs/arquitectura.md` (incluidos los diagramas Mermaid de la arquitectura y del flujo de la IA). Los ADR-001, 004, 005 y 006 también los redactó la IA; según el profesor (Canvas, 8 dic 2026), el texto de los ADR no se declara.
- **Dónde se usó:** Parte B, Diseño (hito H1, rama `diseno`).
- **Propósito:** dejar escrita la ficha del caso, la trazabilidad de cada requisito con su decisión, tema, fase y evidencia, y la arquitectura con el mapa del proceso, a partir de las decisiones que tomó el alumno.
- **Qué hace:** son documentos, no código. La matriz une cada cifra, RF y CA con su decisión y el ADR que la justifica, y deja la evidencia pendiente hasta su fase. La arquitectura muestra dónde vive cada cosa (tablespaces, esquemas y roles), el camino de una búsqueda (léxica + semántica → RRF → filtros) y qué entra y sale de cada fase.
- **Evidencia de ejecución:** no aplica (documentos). Los diagramas Mermaid se ven renderizados en GitHub.

## Entrada 5 · Diseño · ADR-002 y ADR-003

- **Alumno:** E048
- **Herramienta:** OpenCode (GPT-5.6-Luna), 2026-12-08
- **Prompt (literal):**
  > acepto las recomendaciones
- **Código / acción recibida:** `docs/adr/ADR-002-solucion-ia.md`, `docs/adr/ADR-003-rendimiento.md`, y ajustes de `docs/matriz.md`, `docs/arquitectura.md` y esta bitácora.
- **Dónde se usó:** Parte B, Diseño (hito H1, rama `diseno`).
- **Propósito:** documentar las decisiones de IA y rendimiento aceptadas por el alumno antes de comenzar F2.
- **Qué hace:** fija embeddings multilingües de 384 dimensiones sobre nombre y descripción, HNSW, RRF equilibrado con `k=60`, filtros adaptativos en la consulta híbrida, índices B-tree mínimos, estadísticas tras cambios relevantes y selección medida de `TARGET ACCURACY`.
- **Evidencia de ejecución:** no aplica (documentos); el diff de la rama contiene los cambios.

## Entrada 6 · F3 · organización física y operación

- **Alumno:** E054
- **Herramienta:** Claude Code (Claude Opus 5.5), 2026-12-08
- **Prompt (literal):**
  > vale pue vams a seguir con lo mio

  > Puestas, lanza
- **Código / acción recibida:** `sql/10_tablespaces.sql`, `sql/15_cuentas.sql`, `sql/18_mantenimiento.sql`, `sql/salud.sql`, `scripts/salud.sh`, y los cambios en `scripts/desplegar.sh` (Vector Pool y pasos de F3), `scripts/verificar.sh` (6 comprobaciones nuevas) y `config/.env.example`. También la previsión de capacidad de `docs/arquitectura.md`. La IA ejecutó `desplegar.sh` en el contenedor del alumno, lo que reinició la base una vez para activar el Vector Pool, y lanzó el job a mano para comprobarlo.
- **Dónde se usó:** F3 (rama `f3-operacion`), implementando el ADR-001.
- **Propósito:** que la base se opere como en producción: espacio separado y limitado por tipo de dato, cuentas con el mínimo privilegio, mantenimiento automático, alertas de espacio y memoria para el índice HNSW.
- **Qué hace:** crea los tablespaces `BRISA_DATOS`, `BRISA_IA` y `BRISA_IDX` con autoextend y un máximo. Crea `BRISA_OWNER` como cuenta solo de esquema (nadie puede entrar con ella; los objetos se crean como SYSDBA cambiando el esquema actual), `BRISA_APP` (solo puede conectarse) y `BRISA_OPS` (diccionario, jobs y estadísticas), con cuota solo para el dueño. Programa un job de estadísticas cada noche y alertas al 80 y al 90 % en cada tablespace. Pone `VECTOR_MEMORY_SIZE` a 256M en el SPFILE y reinicia, porque con 0 no se puede crear un índice HNSW (ORA-51962). `salud.sql` resume el espacio, el tamaño frente a 1 GB, las cuentas, las sesiones, los jobs, las alertas y el Vector Pool.
- **Evidencia de ejecución:** `docs/evidencias/F3/F3-operacion.txt`.

## Entrada 7 · F8 (primera parte) · ARCHIVELOG, FRA, RMAN y runbook

- **Alumno:** E054
- **Herramienta:** Claude Code (Claude Opus 5.5), 2026-12-08
- **Prompt (literal):**
  > perfecto todo terminado seguimos 
- **Código / acción recibida:** `sql/80_continuidad.sql`, `sql/rman_configurar.rman`, `scripts/backup.sh`, `docs/runbook-recuperacion.md` (borrador), los cambios en `scripts/desplegar.sh` (paso 5b) y en `scripts/verificar.sh` (3 comprobaciones), y la nota de lo medido en el ADR-006. La IA ejecutó `desplegar.sh` y `backup.sh` en el contenedor del alumno.
- **Dónde se usó:** F8, primera parte. El simulacro de pérdida del índice vectorial queda para cuando exista F4.
- **Propósito:** que los archivelogs y los backups sobrevivan a recrear el contenedor, y tener un backup diario validado y un procedimiento de recuperación escrito.
- **Qué hace:** se vio que la base ya estaba en ARCHIVELOG, pero guardaba los archivelogs dentro del contenedor. `80_continuidad.sql` crea la FRA en el volumen (10G), fija una ventana de Flashback de 24 h (el RPO) y activa Flashback Database. `rman_configurar.rman` deja la retención en 7 días, el autobackup del controlfile y la política de borrado de archivelogs. `backup.sh` hace el backup completo con archivelogs, borra lo obsoleto y lo valida con `RESTORE DATABASE VALIDATE` sin restaurar nada. El runbook describe 5 escenarios, con los pasos y los tiempos que hay que medir.
- **Evidencia de ejecución:** `docs/evidencias/F8/F8-backup-inicial.txt` (0 errores, 23 s).

## Entrada 8 · Aceptación · esqueleto de `aceptacion.sh`

- **Alumno:** E054
- **Herramienta:** Claude Code (Claude Opus 5.5), 2026-12-09
- **Prompt (literal):**
  > revisa lo q esta y vamos a seguir con el esqueleto que aún no puso la review navarro
- **Código / acción recibida:** `scripts/aceptacion.sh`. La IA lo probó en el contenedor del alumno con dos `tests/caN.sh` provisionales (uno que cumple y otro que no), que se borraron después.
- **Dónde se usó:** Issue #11 (aceptación), adelantado mientras F2 está en marcha.
- **Propósito:** tener desde ahora el script final que da PASS/FAIL por criterio, para que cada fase sepa qué tiene que entregar y cómo se va a comprobar.
- **Qué hace:** primero exige que `verificar.sh` dé todo PASS. Después, para CA1–CA6, ejecuta `tests/caN.sh`, toma el número de la última línea y lo compara con el umbral del caso (recall ≥ 90 %, sin resultados < 5 %, p95 < 200 ms, 0 filas sin stock o sin talla, RTO ≤ 60 min y +20 puntos frente a la léxica). Si el script de un criterio aún no existe, lo marca PEND. Solo sale con 0 si los 6 dan PASS.
- **Evidencia de ejecución:** se generará en la fase de aceptación, con `scripts/evidencia.sh aceptacion bash scripts/aceptacion.sh`. Hoy da 0 PASS, 0 FAIL y 6 PENDIENTES, con el entorno en 14/14.

## Entrada 9 · F7 (primera parte) · roles, usuarios de prueba, auditoría y permisos condicionales

- **Alumno:** E054
- **Herramienta:** Claude Code (Claude Opus 5.5), 2026-12-09
- **Prompt (literal):**
  > adelantar f7

  > Puesta, lanza
- **Código / acción recibida:** `sql/70_roles.sql`, `sql/72_permisos.sql`, `sql/75_auditoria.sql`, el paso 5c de `scripts/desplegar.sh`, 4 comprobaciones nuevas en `scripts/verificar.sh` y `PRUEBAS_PWD` en `config/.env.example`. También se ha movido `SET SERVEROUTPUT ON` detrás de `ALTER SESSION SET CONTAINER` en los scripts de F3, porque al cambiar de contenedor se perdía y no se veían los mensajes. La IA ejecutó `desplegar.sh` en el contenedor del alumno y probó `72_permisos.sql` con una tabla `HISTORIAL_BUSQUEDAS` provisional, que se borró después (`BRISA_OWNER` volvió a tener 0 objetos).
- **Dónde se usó:** F7, adelantada mientras F2 está en marcha. Implementa el ADR-005.
- **Propósito:** tener ya los controles que no dependen del modelo de datos, y dejar escritos los que sí dependen para que se apliquen solos cuando existan las tablas de F2 y el procedimiento de F4.
- **Qué hace:** crea `ROL_CLIENTE`, `ROL_CATALOGO` y `ROL_ANALISTA`, con 3 usuarios de prueba por actor, y da `ROL_CLIENTE` a `BRISA_APP`. Activa la auditoría unificada de DDL sobre `BRISA_OWNER`, de cambios de privilegios y de logons fallidos, con retención de 90 días (un job mueve la marca de archivado y `DBMS_AUDIT_MGMT` purga cada 24 h). `72_permisos.sql` da los permisos mínimos por actor, crea la vista `V_BUSQUEDAS_AGREGADAS` (sin `cliente_id`), aplica Data Redaction FULL sobre `cliente_id`, audita cada SELECT sobre el historial y programa su purga a 6 meses. Cada bloque comprueba antes que su objeto exista y, si no, escribe PEND.
- **Evidencia de ejecución:** `verificar.sh` da 18/18 PASS. En la prueba provisional, un usuario sin exención ve `cliente_id = 0` en las 3 filas, la vista agrupa «Vestido Rojo» y «vestido rojo » y la purga borra la búsqueda de hace 7 meses. La evidencia E07 (con `tests/acceso.sql` y las 20 pruebas) se hará cuando existan las tablas de F2.
