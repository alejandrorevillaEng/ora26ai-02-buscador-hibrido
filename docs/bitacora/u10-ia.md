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

## Entrada 7 · F2 · modelo y datos

- **Alumno:** E048
- **Herramienta:** OpenCode (GPT-5.6-Luna), 2026-12-09
- **Prompt (literal):**
  > Soy Navarro (B, E048). Sigue la guía "ABD Caso 02 - Guía para la IA.md" y su sección 8 de coordinación. Estado actual: Diseño (PR #13) ya está fusionado en main. Alejandro ha abierto el PR #14 (F3, rama f3-operacion → main) y yo soy el revisor.
  >
  > PASO 1 · Revisar y aprobar el PR #14 (F3). Alejandro está esperando esto.
  > 1. cd ~/ora26ai-02-buscador-hibrido && git fetch origin && git switch f3-operacion && git pull --no-rebase origin f3-operacion
  > 2. Añade a mi config/.env las líneas BRISA_APP_PWD= y BRISA_OPS_PWD= (las contraseñas las relleno yo, no las escribas tú ni las muestres).
  > 3. Lanza bash scripts/desplegar.sh. La primera vez reinicia la base por el Vector Pool (256M). Tiene que acabar con 11/11 PASS. Si falla algo, enséñame el error y redáctame un comentario para el PR.
  > 4. Revisa el diff del PR #14 (gh pr diff 14) y comprueba que encaja con mis ADR-002/003: 384 dimensiones, tablespaces BRISA_DATOS/BRISA_IA/BRISA_IDX, esquema BRISA_OWNER y máximos 400/400/150 MB.
  > 5. Propónme un comentario concreto para dejarlo en el PR (por ejemplo, el resultado de mi prueba con 11/11 PASS y alguna observación real) y dime cómo aprobarlo: Files changed → Review changes → Approve. Lo hago yo desde GitHub.
  > 6. Redáctame el mensaje para Alejandro: «PR #14 aprobado, fusiónalo con Create a merge commit y avísame».
  >
  > PASO 2 · F2 Modelo y datos (Issue #3, ruta crítica). Empieza solo cuando Alejandro me diga que el #14 está fusionado.
  > 1. git switch main && git pull --no-rebase origin main && git switch -c f2-datos
  > 2. Sigue la guía (sección 6.B, F2):
  >    - sql/20_modelo.sql con los objetos de BRISA_OWNER (como SYSDBA: ALTER SESSION SET CONTAINER = IAPDB; ALTER SESSION SET CURRENT_SCHEMA = BRISA_OWNER;), las tablas en BRISA_DATOS, PRODUCTOS_VEC en BRISA_IA y los índices B-tree en BRISA_IDX.
  >    - datos/generar.py con seed 42 (primero un lote del 1 %, después los 80.000 productos), carga por lotes de 200 con COMMIT (ADR-004), estadísticas (vale con ejecutar a mano el job BRISA_OPS.J_ESTADISTICAS) y la comprobación de que todo ocupa < 1 GB (bash scripts/salud.sh, apartado 2).
  >    - tests/preguntas.csv con las 200 preguntas, datos/README.md y la evidencia E02 con scripts/evidencia.sh.
  >    - Integra el paso en scripts/desplegar.sh y añade comprobaciones a scripts/verificar.sh sin romper las que hay.
  > 3. Mi entrada en docs/bitacora/u10-ia.md, al final, sin reemplazar nada (la siguiente libre; ahora mismo la última es la 6 en main).
  > 4. Enséñame qué se va a subir y pásame los comandos de commit, push y PR (Closes #3, revisor alejandrorevillaEng, hito "H2 - F1-F4"). Los ejecuto yo.
  > 5. Cuando esté abierto, redáctame el mensaje para Alejandro con el número del PR y cómo probarlo.
  >
  > Reglas: nunca push --force ni rebase. Los commits y los PR los hago yo. Avísame antes de subir cualquier cosa. Si git da un conflicto, para y enséñamelo.
- **Código / acción recibida:** `sql/20_modelo.sql`, `datos/generar.py`, `datos/README.md`, `tests/preguntas.csv`, `scripts/desplegar.sh`, `docs/evidencias/F2/F2-datos.txt` y esta entrada.
- **Dónde se usó:** F2, rama `f2-datos`, modelo, generador, carga y evidencia E02.
- **Propósito:** crear el modelo reproducible de BRISA_OWNER, cargar los datos sintéticos requeridos y comprobar volumen, tamaño y determinismo antes de F4.
- **Qué hace:** crea las tablas de negocio, historial, preguntas y vectores en sus tablespaces; genera 80.000 productos, 400.000 filas de tallas/stock, 1.000 clientes, 10.000 búsquedas y 200 preguntas con semilla 42; carga con `executemany()` y COMMIT por lote; ejecuta estadísticas y registra el hash del catálogo.
- **Evidencia de ejecución:** `docs/evidencias/F2/F2-datos.txt`, con cabecera generada desde `IAPDB` y recuentos/tamaño de la solución.

## Entrada 8 · F2 · coordinación del contrato con F7/F8

- **Alumno:** E048
- **Herramienta:** OpenCode (GPT-5.6-Luna), 2026-12-09
- **Prompt (literal):**
  > oye una cosa, mi compañero me ha dicho antes que te pasase esto y se me ha olvidado, te lo paso ahora: He abierto el PR de F8 (1.ª parte), #__. Es la FRA en el volumen, Flashback, RMAN, backup.sh y el esqueleto de aceptacion.sh. Para probarlo: git fetch && git switch f8-continuidad && bash scripts/desplegar.sh (14/14, no necesita nada nuevo en .env), y bash scripts/backup.sh. Sin prisa: termina antes lo que tengas de F2. Importante para F2: mis permisos de F7 esperan estos nombres: tablas PRODUCTOS, TALLAS_STOCK, SINONIMOS, PRODUCTOS_VEC y HISTORIAL_BUSQUEDAS (columnas cliente_id, texto, fecha DATE y sin_resultados 'S'/'N'), y el procedimiento de F4 BUSCAR. Si usas otros, dímelo. Te paso la guía actualizada (secciones 8.4 bis y ter).
- **Código / acción recibida:** revisión del contrato de `HISTORIAL_BUSQUEDAS` en `sql/20_modelo.sql`, `datos/generar.py` y `docs/evidencias/F2/F2-datos.txt`; se mantienen finalmente `fecha_busqueda DATE` y `texto_busqueda`, que Alejandro adaptará en F7.
- **Dónde se usó:** F2, coordinación con F7 de Alejandro y preparación de F4.
- **Propósito:** confirmar el contrato final del historial con Alejandro, sin adelantar el procedimiento `BUSCAR` que corresponde a F4.
- **Qué hace:** mantiene los nombres de tablas compartidos, deja a F4 la implementación del procedimiento de búsqueda y alinea las columnas con el contrato final acordado; recrea y recarga el modelo para comprobar que los recuentos y la evidencia siguen siendo válidos.
- **Evidencia de ejecución:** `docs/evidencias/F2/F2-datos.txt`, regenerada después de la corrección.

## Entrada 9 · F8 (primera parte) · ARCHIVELOG, FRA, RMAN y runbook

- **Alumno:** E054
- **Herramienta:** Claude Code (Claude Opus 5.5), 2026-12-08
- **Prompt (literal):**
  > perfecto todo terminado seguimos
- **Código / acción recibida:** `sql/80_continuidad.sql`, `sql/rman_configurar.rman`, `scripts/backup.sh`, `docs/runbook-recuperacion.md` (borrador), los cambios en `scripts/desplegar.sh` (paso 5b) y en `scripts/verificar.sh` (3 comprobaciones), y la nota de lo medido en el ADR-006. La IA ejecutó `desplegar.sh` y `backup.sh` en el contenedor del alumno.
- **Dónde se usó:** F8, primera parte. El simulacro de pérdida del índice vectorial queda para cuando exista F4.
- **Propósito:** que los archivelogs y los backups sobrevivan a recrear el contenedor, y tener un backup diario validado y un procedimiento de recuperación escrito.
- **Qué hace:** se vio que la base ya estaba en ARCHIVELOG, pero guardaba los archivelogs dentro del contenedor. `80_continuidad.sql` crea la FRA en el volumen (10G), fija una ventana de Flashback de 24 h (el RPO) y activa Flashback Database. `rman_configurar.rman` deja la retención en 7 días, el autobackup del controlfile y la política de borrado de archivelogs. `backup.sh` hace el backup completo con archivelogs, borra lo obsoleto y lo valida con `RESTORE DATABASE VALIDATE` sin restaurar nada. El runbook describe 5 escenarios, con los pasos y los tiempos que hay que medir.
- **Evidencia de ejecución:** `docs/evidencias/F8/F8-backup-inicial.txt` (0 errores, 23 s).

## Entrada 10 · Aceptación · esqueleto de `aceptacion.sh`

- **Alumno:** E054
- **Herramienta:** Claude Code (Claude Opus 5.5), 2026-12-09
- **Prompt (literal):**
  > revisa lo q esta y vamos a seguir con el esqueleto que aún no puso la review navarro
- **Código / acción recibida:** `scripts/aceptacion.sh`. La IA lo probó en el contenedor del alumno con dos `tests/caN.sh` provisionales (uno que cumple y otro que no), que se borraron después.
- **Dónde se usó:** Issue #11 (aceptación), adelantado mientras F2 está en marcha.
- **Propósito:** tener desde ahora el script final que da PASS/FAIL por criterio, para que cada fase sepa qué tiene que entregar y cómo se va a comprobar.
- **Qué hace:** primero exige que `verificar.sh` dé todo PASS. Después, para CA1–CA6, ejecuta `tests/caN.sh`, toma el número de la última línea y lo compara con el umbral del caso (recall ≥ 90 %, sin resultados < 5 %, p95 < 200 ms, 0 filas sin stock o sin talla, RTO ≤ 60 min y +20 puntos frente a la léxica). Si el script de un criterio aún no existe, lo marca PEND. Solo sale con 0 si los 6 dan PASS.
- **Evidencia de ejecución:** se generará en la fase de aceptación, con `scripts/evidencia.sh aceptacion bash scripts/aceptacion.sh`. Hoy da 0 PASS, 0 FAIL y 6 PENDIENTES, con el entorno en 14/14.

## Entrada 11 · F7 (primera parte) · roles, usuarios de prueba, auditoría y permisos condicionales

- **Alumno:** E054
- **Herramienta:** Claude Code (Claude Opus 5.5), 2026-12-09
- **Prompt (literal):**
  > adelantar f7

  > Puesta, lanza
- **Código / acción recibida:** `sql/70_roles.sql`, `sql/72_permisos.sql`, `sql/75_auditoria.sql`, el paso 5c de `scripts/desplegar.sh`, 4 comprobaciones nuevas en `scripts/verificar.sh` y `PRUEBAS_PWD` en `config/.env.example`. También se ha movido `SET SERVEROUTPUT ON` detrás de `ALTER SESSION SET CONTAINER` en los scripts de F3, porque al cambiar de contenedor se perdía y no se veían los mensajes. La IA ejecutó `desplegar.sh` en el contenedor del alumno y probó `72_permisos.sql` con una tabla `HISTORIAL_BUSQUEDAS` provisional, que se borró después (`BRISA_OWNER` volvió a tener 0 objetos).
- **Dónde se usó:** F7, adelantada mientras F2 está en marcha. Implementa el ADR-005.
- **Propósito:** tener ya los controles que no dependen del modelo de datos, y dejar escritos los que sí dependen para que se apliquen solos cuando existan las tablas de F2 y el procedimiento de F4.
- **Qué hace:** crea `ROL_CLIENTE`, `ROL_CATALOGO` y `ROL_ANALISTA`, con 3 usuarios de prueba por actor, y da `ROL_CLIENTE` a `BRISA_APP`. Activa la auditoría unificada de DDL sobre `BRISA_OWNER`, de cambios de privilegios y de logons fallidos, con retención de 90 días (un job mueve la marca de archivado y `DBMS_AUDIT_MGMT` purga cada 24 h). `72_permisos.sql` da los permisos mínimos por actor, crea la vista `V_BUSQUEDAS_AGREGADAS` (sin `cliente_id`), aplica Data Redaction FULL sobre `cliente_id`, audita cada SELECT sobre el historial y programa su purga a 6 meses. Cada bloque comprueba antes que su objeto exista y, si no, escribe PEND.
- **Evidencia de ejecución:** `verificar.sh` da 18/18 PASS. En la prueba provisional, un usuario sin exención ve `cliente_id = 0` en las 3 filas, la vista agrupa «Vestido Rojo» y «vestido rojo » y la purga borra la búsqueda de hace 7 meses. Después de fusionarse F2 (#16), se adaptaron la vista y la purga a las columnas reales (`texto_busqueda` y `fecha_busqueda`), y el paso de seguridad se movió detrás del modelo (paso 6b de `desplegar.sh`). Con las tablas reales, `verificar.sh` da 19/19 y solo queda pendiente `BUSCAR` (F4). La evidencia E07 (con `tests/acceso.sql` y las 20 pruebas) se hará con los datos de F2 cargados.

## Entrada 12 · F7 · pruebas de acceso y evidencia E07

- **Alumno:** E054
- **Herramienta:** Claude Code (Claude Opus 5.5), 2026-12-09
- **Prompt (literal):**
  > Hecho las dos

  > ademas navarro ya comento el f8 hago merge no ?
- **Código / acción recibida:** `tests/acceso.sh` y la evidencia `docs/evidencias/F7/F7-acceso.txt`, además de los ajustes en ADR-005 y `arquitectura.md` (`acceso.sql` → `acceso.sh`). La IA cargó los datos de F2 en el contenedor del alumno con `datos/generar.py` de E048 (45 s, el mismo `catalog_hash` que la E02, así que es reproducible), ejecutó las pruebas y generó la evidencia.
- **Dónde se usó:** F7, con las tablas y los datos de F2.
- **Propósito:** demostrar con pruebas que fallarían si alguien rompiera el control que cada actor tiene solo lo que necesita (ADR-005), y dejar rastro de los accesos al dato personal.
- **Qué hace:** ejecuta 20 sentencias, cada una conectada como el actor correspondiente (CATALOGO1–3, ANALISTA1–3, CLIENTE1–2, BRISA_APP, BRISA_OPS y BRISA_OWNER), y compara el resultado con el esperado. 10 deben funcionar: el catálogo lee y modifica productos, stock, sinónimos y vectores; el analista lee la vista de agregados; la app y el cliente se conectan; operación consulta los jobs y lanza la purga. Otras 10 deben fallar: nadie salvo operación toca el historial, el analista no ve clientes ni cambia productos, el catálogo no borra tablas, el cliente no lee tablas y `BRISA_OWNER` no entra. Después da un SELECT temporal a CATALOGO1 para enseñar que Redaction le muestra `cliente_id` = 0 y lo retira, y resume `UNIFIED_AUDIT_TRAIL`: lecturas permitidas (código 0), intentos denegados registrados (2004) y el inicio de sesión rechazado del dueño (1017).
- **Evidencia de ejecución:** `docs/evidencias/F7/F7-acceso.txt`, 20 PASS y 0 FAIL.
## Entrada 13 · F4 · embeddings e indice hibrido

- **Alumno:** E048
- **Herramienta:** OpenCode (GPT-5.6-Luna), 2026-12-09
- **Prompt (literal):**
  > Implementar F4 con embeddings MiniLM, Oracle Text, HNSW y consulta hibrida RRF; verificar el plan HNSW, probar la API y generar la evidencia E04.
- **Codigo / accion recibida:** `datos/embeddings.py`, `datos/buscar.py`, `datos/evaluar.py`, `sql/30_ia.sql`, `sql/40_busqueda.sql`, `sql/evidencia_f4.sql` y `docs/evidencias/F4/F4-ia.txt`.
- **Donde se uso:** F4, generacion de vectores, consulta hibrida y evidencia tecnica.
- **Proposito:** cargar los 80.000 embeddings MiniLM de 384 dimensiones, crear Oracle Text y HNSW, y combinar las dos ramas mediante RRF con `k=60`.
- **Que hace:** `embeddings.py` carga por bloques reanudables y confirma cada bloque. `buscar.py` genera el vector de la consulta y expone funciones reutilizables para F6. `BUSCADOR_API.BUSCAR_HIBRIDA` recibe ese vector, obtiene hasta 50 candidatos lexicos y semanticos, usa `FETCH APPROX` en la rama semantica, aplica talla y stock, y devuelve los 10 primeros con `producto_id` como primera columna y el origen `lexico`, `semantico` o `ambos`. `evaluar.py` permite medir las 200 preguntas de forma reproducible.
- **Evidencia de ejecucion:** `docs/evidencias/F4/F4-ia.txt`, con `80000/80000` filas con embedding, `IX_PRODUCTOS_TEXT` e `IX_PRODUCTOS_HNSW` en estado `VALID`, plan con `VECTOR INDEX HNSW SCAN` y busqueda real con talla `M`.

## Entrada 14 · F7 (segunda parte) · permiso de búsqueda, captura de privilegios y F4 en el despliegue

- **Alumno:** E054
- **Herramienta:** Claude Code (Claude Opus 5.5), 2026-12-09
- **Prompt (literal):**

  > torch (versión CPU, ~200 MB) y sentence-transformers, con pip, en tu entorno ~/.venv-abd;
>el modelo paraphrase-multilingual-MiniLM-L12-v2 (~470 MB, de Hugging Face).

>Después  genera los 80.000 embeddings en mi contenedor
- **Código / acción recibida:** el `GRANT EXECUTE` sobre `BUSCADOR_API` en `sql/72_permisos.sql`, el paso 6b (F4) de `scripts/desplegar.sh`, 3 comprobaciones nuevas en `scripts/verificar.sh`, `tests/privilegios.sh`, la evidencia `docs/evidencias/F7/F7-privilegios.txt` y el apartado «Medido en F7» de ADR-005. La IA instaló torch (CPU) y sentence-transformers en el entorno Python del alumno, generó los 80.000 embeddings con `datos/embeddings.py` de E048 (17 min) y ejecutó `desplegar.sh` en su contenedor.
- **Dónde se usó:** F7, después de fusionarse F4 (#18). También el despliegue (F1/F9).
- **Propósito:** que la aplicación pueda buscar con el mínimo privilegio, demostrarlo con una captura real y que `desplegar.sh` deje F4 montado sin pasos a mano, salvo la carga con Python.
- **Qué hace:** `72_permisos.sql` da `EXECUTE` sobre `BUSCADOR_API` a `ROL_CLIENTE` (que tiene `BRISA_APP`). `desplegar.sh` compila siempre el paquete y crea los índices Oracle Text y HNSW solo cuando los embeddings están completos. Si faltan, dice qué ejecutar, y si los índices están a medias, se para. `verificar.sh` comprueba el paquete, los índices y el permiso. `privilegios.sh` captura los privilegios de la aplicación, el catálogo y el analista mientras trabajan, lista los usados y los no usados y mide el espacio de la auditoría.
- **Evidencia de ejecución:** `verificar.sh` da 22/22 PASS, `tests/acceso.sh` sigue en 20/20 y `docs/evidencias/F7/F7-privilegios.txt` muestra que BRISA_APP solo usa `EXECUTE ON BUSCADOR_API`.
## Entrada 15 · F5 · diagnostico preliminar de rendimiento

- **Alumno:** E048
- **Herramienta:** OpenCode (GPT-5.6-Luna), 2026-12-10
- **Prompt (literal):**
  > Diagnosticar por separado la rama lexica, la rama semantica sin filtros y la rama semantica con filtros para preparar F5 sin modificar F6.
- **Codigo / accion recibida:** `datos/diagnostico.py`, el ajuste de sobrecaptura en `sql/40_busqueda.sql` y la definicion de relevancia en `datos/evaluar.py` y ADR-002.
- **Donde se uso:** F5, diagnostico de latencia y preparacion de CA1/CA2.
- **Proposito:** separar el coste de Oracle Text, HNSW y los filtros de talla/stock antes de elegir una optimizacion.
- **Que hace:** mide la rama lexica con `ACCUM` y fuzzy acotado, la rama semantica con 200 vecinos sin filtro y la misma rama con filtro posterior. La medicion preliminar queda fuera de la evidencia final de CA3 hasta validar el plan real del bind VECTOR y comparar `TARGET ACCURACY`.
- **Evidencia de ejecucion:** medicion preliminar local: lexica `7377 ms`, semantica sin filtro `4681 ms` y semantica con filtro `463 ms`; no constituye PASS de CA3.

## Entrada 16 · F5 · comparacion preliminar de `TARGET ACCURACY`

- **Alumno:** E048
- **Herramienta:** OpenCode (GPT-5.6-Luna), 2026-12-10
- **Prompt (literal):**
  > Comparar TARGET ACCURACY 90, 95 y 99 mediante vecinos aproximados frente a vecinos exactos, sin modificar datos ni permisos.
- **Codigo / accion recibida:** reconstruccion controlada de `IX_PRODUCTOS_HNSW` con `TARGET ACCURACY` 90, 95 y 99 y consultas de control sobre `PRODUCTOS_VEC`.
- **Donde se uso:** F5, seleccion preliminar del objetivo de precision del HNSW.
- **Proposito:** comprobar si bajar la precision objetivo reduce el coste sin perder vecinos relevantes antes de medir la carga completa.
- **Que hace:** compara los 200 vecinos aproximados con los 200 exactos para una consulta reproducible. Las tres configuraciones devolvieron una interseccion de `200/200`; la eleccion final queda pendiente de medir recall@10 y p95 con la carga real.
- **Evidencia de ejecucion:** medicion preliminar en la base local; el indice se deja en `TARGET ACCURACY 95` hasta completar CA1/CA3.

## Entrada 17 · F4/F5 · ranking adaptativo y calidad CA1

- **Alumno:** E048
- **Herramienta:** OpenCode (GPT-5.6-Luna), 2026-12-10
- **Prompt (literal):**
  > Medir CA1 con la regla real de generar.py y mejorar el ranking de consultas normales y sinonimos sin cambiar el contrato de F6.
- **Codigo / accion recibida:** expansion de `SINONIMOS` y ranking adaptativo en `sql/40_busqueda.sql`; ajuste de `datos/evaluar.py` para recomputar la relevancia de las 200 preguntas.
- **Donde se uso:** F4/F5, calidad del ranking y preparacion de CA1/CA6.
- **Proposito:** evitar que candidatos semanticos que no cumplen categoria, color, ocasion o stock desplacen resultados validos cuando existe una coincidencia lexica exacta.
- **Que hace:** sustituye sinonimos antes de la consulta exacta y usa la rama semantica solo cuando no existen coincidencias lexicas exactas; las erratas siguen usando fuzzy limitado y RRF.
- **Evidencia de ejecucion:** recall@10 global `99.75%`; erratas `98.78%`; consultas normales `100%`; sinonimos `100%`; limite `100%`; sin resultados `0%`.

## Entrada 18 · F4 · CA1/CA2/CA6 y registro de búsquedas

- **Alumno:** E048
- **Herramienta:** OpenCode (GPT-5.6-Luna), 2026-12-10
- **Prompt (literal):**
  > Preparar CA1, CA2 y CA6 con la regla real de generar.py, comprobar el sobreajuste y resolver RF4 sin cambiar la firma de BUSCAR_HIBRIDA.
- **Codigo / accion recibida:** `datos/evaluar_ca6.py`, `tests/ca1.sh`, `tests/ca2.sh`, `tests/ca6.sh` y `BUSCADOR_API.REGISTRAR_BUSQUEDA` en `sql/40_busqueda.sql`.
- **Donde se uso:** F4/F5, calidad, comparación léxica-híbrida y registro funcional.
- **Proposito:** convertir las mediciones de calidad en criterios ejecutables y mantener separado el registro del historial del contrato de búsqueda usado por F6.
- **Que hace:** CA1 y CA2 reutilizan la regla de relevancia de F2; CA6 compara la rama léxica con la híbrida en erratas y sinónimos. `REGISTRAR_BUSQUEDA` usa `SEQ_HISTORIAL_BUSQUEDAS` y permite que la aplicación registre búsquedas sin resultados mediante `EXECUTE` sobre el paquete.
- **Evidencia de ejecucion:** scripts compilados y comprobados con `bash -n`; la medición de CA6 y la prueba independiente de sobreajuste quedan pendientes de ejecutarse con la base disponible.

## Entrada 19 · F4 · CA6 y control independiente

- **Alumno:** E048
- **Herramienta:** OpenCode (GPT-5.6-Luna), 2026-12-10
- **Prompt (literal):**
  > Comprobar CA6 contra una línea base léxica sin expansión de sinonimos y probar preguntas nuevas fuera de preguntas.csv.
- **Codigo / accion recibida:** `datos/evaluar_ca6.py` y `datos/evaluar_nuevas.py`, con `tests/preguntas_nuevas.csv`.
- **Donde se uso:** F4, CA6 y control de sobreajuste.
- **Proposito:** separar la mejora real de la híbrida de la expansión léxica y comprobar generalización fuera de las 200 preguntas oficiales.
- **Que hace:** CA6 compara la búsqueda léxica original con la híbrida sobre erratas y sinónimos; el control independiente usa seis consultas nuevas con atributos generados por la regla de F2.
- **Evidencia de ejecucion:** CA6: léxico `54.63%`, híbrido `99.39%`, mejora `44.76 puntos`; consultas nuevas: `91.67%` de recall@10.

## Entrada 20 · F5 · correcciones de revisión y contrato de aceptación

- **Alumno:** E048
- **Herramienta:** OpenCode (GPT-5.6-Luna), 2026-12-10
- **Prompt (literal):**
  > Corregir la revisión del PR de F5: última línea numérica en CA1/CA2/CA6, usuario de diagnóstico, intérprete Python, secuencia concurrente y escape de términos Oracle Text.
- **Codigo / accion recibida:** ajustes en `tests/ca1.sh`, `tests/ca2.sh`, `tests/ca6.sh` y `sql/40_busqueda.sql`.
- **Donde se uso:** F5, integración con `aceptacion.sh` y concurrencia de RF4.
- **Proposito:** cumplir el contrato automatizado de aceptación y evitar fallos de permisos, intérprete o concurrencia.
- **Que hace:** los scripts imprimen solo el valor numérico en la última línea; CA6 usa una conexión administrativa para la línea base; el Python es configurable; la secuencia de historial usa `CACHE 100`; los términos exactos de Oracle Text se escapan con llaves.
- **Evidencia de ejecucion:** `bash -n` y `py_compile` correctos; la errata de control baja de aproximadamente 31 s a 3,2 s. El p95 de 50 sesiones queda pendiente de la repetición de F6.

## Entrada 21 · F8 (segunda parte) · simulacro de CA5 y pérdida del índice de texto

- **Alumno:** E054
- **Herramienta:** Claude Code (Claude Opus 5.5), 2026-12-10
- **Prompt (literal):**
  > vamos a seguir que me comento navarro que necesitaba lo que te mande de mi ya que si no no podia avanzar

  > ok no se cuando actuara navarro vams a seguir

  > Hecho
- **Código / acción recibida:** `tests/ca5.sh`, `tests/texto.sh`, las evidencias `docs/evidencias/F8/F8-simulacro.txt` y `F8-texto.txt`, los tiempos reales en `docs/runbook-recuperacion.md` y el apartado «Medido en F8» de ADR-006. ADR-001 (F3), ADR-005 (F7) y ADR-006 (F8) pasan a «aceptado», como pide el entregable de cada fase. La IA ejecutó el simulacro en el contenedor del alumno (incluido el Flashback de la PDB a un punto de restauración que se creó y se borró durante la prueba) y comprobó después que `verificar.sh` seguía en PASS y el catálogo intacto.
- **Dónde se usó:** F8, después de fusionarse F4 (#18).
- **Propósito:** demostrar CA5 con un simulacro real y cronometrado de la pérdida del índice vectorial y decidir qué camino documentar.
- **Qué hace:** mide el recall@10 de partida con `datos/evaluar.py` (F4) y crea el punto de restauración `RP_CA5`. Provoca el fallo (`DROP INDEX`) y mide la búsqueda sin índice. Camino A: recrea el índice con la sentencia de `sql/30_ia.sql`, que se lee del fichero en lugar de copiarla. Camino B: repite el fallo y hace `FLASHBACK PLUGGABLE DATABASE … TO RESTORE POINT` + `OPEN RESETLOGS`. Cronometra cada camino del fallo al servicio y vuelve a medir el recall. Sigue el contrato de `aceptacion.sh`: el RTO del camino más rápido va en la última línea y termina con código ≠ 0 si el recall no queda igual (±1).
- **Evidencia de ejecución:** `F8-simulacro.txt`: RTO A 0,71 min y B 0,14 min, recall 28,79 → 28,79 en los dos, y la búsqueda responde sin índice (696 ms). `F8-texto.txt`: sin el índice de texto, cada búsqueda falla con ORA-30600, y recrearlo con la sentencia de `sql/30_ia.sql` lleva el RTO a 0,06 min. Después, `verificar.sh` sigue en PASS.

## Entrada 22 · F8 · CA5 repetido con el evaluador de F5

- **Alumno:** E054
- **Herramienta:** Claude Code (Claude Opus 5.5), 2026-12-10
- **Prompt (literal):**
  > esta ultimas conversaciones de informaacion no las tengas en cuenta y haz esto que me ha mandado navarro

  Pegado a continuación, el mensaje de E048: «PR #20 · F8: 1. Integra la rama f5-rendimiento del PR #22 en f8-simulacro. 2. Ejecuta tests/ca5.sh usando el datos/evaluar.py nuevo, basado en la regla de generar.py. 3. Sustituye docs/evidencias/F8/F8-simulacro.txt; no conserves el recall antiguo 28,79 como resultado final. 4. Actualiza ADR-006 y la bitácora si cambia algún número. 5. Comprueba que CA5 sigue dando RTO <= 60 min y recall igual después de recuperar.» (más los pasos equivalentes para el PR #21).
- **Código / acción recibida:** integrar `f5-rendimiento` (#22) en `f8-simulacro` sin commit, resolviendo el conflicto de `u10-ia.md` (se mantiene el archivo de E048 y la entrada 17 de F8 pasa a ser la 21, al final, detrás de las 15–20 de F5). Desplegar `sql/40_busqueda.sql` de F5 en el contenedor, repetir `tests/ca5.sh` y sustituir `F8-simulacro.txt`. Actualizar las cifras de ADR-006 y del runbook. `tests/ca5.sh` no cambia.
- **Dónde se usó:** F8 (PR #20), después del PR #22 de F5.
- **Propósito:** que la evidencia de CA5 use la métrica de relevancia definitiva (la regla de `datos/generar.py`) en lugar del evaluador antiguo de F4.
- **Qué hace:** lo mismo que la entrada 21, pero con la búsqueda adaptativa de F5 y el evaluador nuevo. El recall de partida es ahora 99,75. Con el ranking adaptativo, la rama semántica solo se usa cuando no hay coincidencia exacta, así que perder el índice HNSW afecta a pocas consultas (lo explica ADR-006).
- **Evidencia de ejecución:** `F8-simulacro.txt` (2026-12-10T16:42Z, DBID 177146872): RTO A 0,71 min (RPO 0) y B 0,10 min, recall@10 99,75 → 99,75 en los dos caminos. Sin índice, la búsqueda responde en 182 ms. Última línea `0.10`, código 0.

## Entrada 23 · F6 · herramienta de carga y E06 provisional

- **Alumno:** E054
- **Herramienta:** Claude Code (Claude Opus 5.5), 2026-12-09
- **Prompt (literal):**
  > f6
- **Código / acción recibida:** `scripts/carga.py`, `scripts/carga.sh`, la evidencia `docs/evidencias/F6/F6-carga-provisional.txt` y el apartado «Medido en F6» de ADR-004. La IA ejecutó la carga en el contenedor del alumno (niveles de 1 a 75 sesiones y el conflicto con el catálogo), que dejó el catálogo exactamente como estaba.
- **Dónde se usó:** F6, implementando ADR-004, antes de que exista `BUSCAR` (F4).
- **Propósito:** tener la medición de concurrencia lista para CA3 y CA4, y saber desde ya dónde está el límite de la plataforma.
- **Qué hace:** lanza N sesiones que buscan sin pausa durante unos segundos y mide p50, p95, máximo y búsquedas/s. Cada 0,5 s muestrea `V$SESSION` para contar las búsquedas que esperan un bloqueo de fila (`enq: TX`) y la espera principal. Con `--conflicto`, CATALOGO2 actualiza a la vez 2.000 productos en lotes de 200 con COMMIT, en orden de `producto_id` (precio, y stock a 0 en la mitad). Cada búsqueda con talla se comprueba con `AS OF SCN` para CA4, y se mide el undo (`undo change vector size`) y los ORA-01555. Al terminar restaura los valores originales. Tiene un modo provisional (consulta filtrada como CATALOGO1) y otro `buscar` (procedimiento de F4 como BRISA_APP, con la llamada en `SQL_BUSCAR` para ajustarla a su firma).
- **Evidencia de ejecución:** `docs/evidencias/F6/F6-carga-provisional.txt`: 0 bloqueos de fila, CA4 con 0 de 1.252 y el límite de CPU a partir de ~10 sesiones (`resmgr:cpu quantum`).

## Entrada 24 · F6 · carga con `BUSCAR_HIBRIDA`, CA3, CA4 y diagnóstico del filtro

- **Alumno:** E054
- **Herramienta:** Claude Code (Claude Opus 5.5), 2026-12-09
- **Prompt (literal):**
  > ya le he mandado eso a navarro y he creado el request vamos a seguir con el f6

  > cuanto falta con las pruebas que lleva 32 min creo

  > suspendi el pc sigue por donde ibas

  > Hecho
- **Código / acción recibida:** el modo `buscar` de `scripts/carga.py`, `tests/ca3.sh`, `tests/ca4.sh`, `sql/diagnostico_f6.sql`, las evidencias `docs/evidencias/F6/F6-carga-buscar.txt` y `F6-diagnostico-filtro.txt` el apartado «Medido en F6 con `BUSCAR_HIBRIDA`» de ADR-004 (que pasa a aceptado) y la gráfica `docs/evidencias/F6/F6-usuarios-p95.svg` con `scripts/grafica_carga.py`, que lee la tabla de la E06 y escribe un SVG sin dependencias. La IA ejecutó la carga en el contenedor del alumno. La primera ejecución se repitió porque el PC se suspendió a mitad, y se comprobó que el catálogo volvía a sus valores originales (16.000 tallas sin stock).
- **Dónde se usó:** F6, ya con F4 fusionado (#18).
- **Propósito:** medir CA3 y CA4 con la búsqueda real y, como CA3 no se cumple, encontrar la causa para F5.
- **Qué hace:** antes de medir, calcula el embedding de las 200 preguntas con `datos/buscar.py` (F4) y mide su coste aparte. Lanza cada búsqueda una vez para conocer los 842 productos que devuelven, y esos son los que actualiza el catálogo durante el conflicto (2.000 en lotes de 200, la mitad sin stock en todas las tallas). Las sesiones llaman a `BUSCAR_HIBRIDA` como `BRISA_APP`. CA4 comprueba con `AS OF SCN` que cada producto devuelto tenía stock en la talla pedida. Las búsquedas por segundo se calculan sobre la duración real del nivel. `ca3.sh` y `ca4.sh` siguen el contrato de `aceptacion.sh`: el valor va en la última línea. `diagnostico_f6.sql` cronometra la rama semántica con el filtro dentro y fuera del HNSW.
- **Evidencia de ejecución:** `F6-carga-buscar.txt`: 0 bloqueos de fila, CA4 = 0 y p95 de 13,8 s con 50 sesiones (CA3 no se cumple). `F6-diagnostico-filtro.txt`: 0,75–1,6 s con el filtro dentro del HNSW y ~10 ms filtrando después.

## Entrada 25 · F6 · CA3 y CA4 repetidos con la búsqueda de F5
  Pegado a continuación, el mensaje de E048: «PR #21 · F6: 1. Usa la versión de BUSCAR_HIBRIDA de F5 con filtros fuera de HNSW y ranking adaptativo. 2. Ejecuta tests/ca3.sh con 50 sesiones y actualiza F6-carga-buscar.txt y la gráfica p95. 3. Ejecuta tests/ca4.sh y conserva el resultado CA4 = 0 y 0 bloqueos. 4. No cierres CA3 como aprobado hasta que el p95 sea < 200 ms. 5. Actualiza ADR-004 y la bitácora con las mediciones finales.» (más los pasos equivalentes para el PR #20).
- **Código / acción recibida:** integrar `f5-rendimiento` (#22) en `f6-concurrencia` sin commit, resolviendo el conflicto de `u10-ia.md` (se mantiene el archivo de E048 y las entradas 15 y 16 de F6 pasan a ser la 23 y la 24, al final, detrás de las de F5 y F8). Repetir el barrido 1/10/25/50 sesiones, el conflicto con el catálogo (lo mismo que `tests/ca4.sh`) y `tests/ca3.sh`. Sustituir `F6-carga-buscar.txt`, regenerar `F6-usuarios-p95.svg` (en `scripts/grafica_carga.py` solo cambia el subtítulo, que ahora dice «de F5») y añadir a ADR-004 el apartado «Medido en F6 con la búsqueda de F5». Medir además el tiempo de cada tipo de pregunta con una sesión, para localizar el coste. `carga.py` no cambia.
- **Dónde se usó:** F6 (PR #21), después del PR #22 de F5.
- **Propósito:** medir CA3 y CA4 con la búsqueda definitiva y decir a F5 dónde está el coste que queda.
- **Qué hace:** las mismas pruebas de la entrada 24, con la búsqueda de F5. La medición por tipos llama a `BUSCAR_HIBRIDA` como BRISA_APP tres veces por pregunta, se queda con la mejor y agrupa por `tipo` de `tests/preguntas.csv`.
- **Evidencia de ejecución:** `F6-carga-buscar.txt` (2026-12-10T16:46Z, DBID 177146872): p95 de 88 ms / 799 ms / 1.323 ms / 3.516 ms con 1/10/25/50 sesiones, y unas 60–70 búsquedas/s (antes 8). Con el catálogo: 0 bloqueos, catálogo en 6,9 s y **CA4 = 0** en 1.130 comprobaciones. `tests/ca3.sh`: **2487.2 ms → CA3 sigue sin cumplirse**. Por tipos: normales 4 ms, sinónimos 9 ms y erratas 81 ms (p50).
- **Medición final reproducible (2026-12-11, DBID 177146872):** 50 clientes, pool de 4, 30 s; p95 **723,3 ms**, throughput **168,3 búsquedas/s**, errores **0**, espera principal resmgr:cpu quantum. Repeticiones anteriores: p95 **740,4–902,2 ms** y throughput **140,6–147,2 búsquedas/s**. CA4: **0** productos sin stock en 1.797 comprobaciones. CA3 sigue sin cumplir; las cifras 157–178 ms no son reproducibles y no son válidas como resultado final.

## Entrada 26 · F5 · reducción de sobrecaptura en erratas

- **Alumno:** E048
- **Herramienta:** OpenCode (GPT-5.6-Luna), 2026-12-10
- **Prompt (literal):**
  > Reducir el coste de las erratas sin degradar CA1, manteniendo el contrato de BUSCAR_HIBRIDA y preparando la repetición de CA3.
- **Codigo / accion recibida:** ajuste de `sql/40_busqueda.sql` para eliminar los conteos por término del camino fuzzy y reducir la sobrecaptura semántica de 200 a 20 vecinos cuando no hay coincidencia exacta.
- **Donde se uso:** F5, optimización de CA3.
- **Proposito:** reducir el coste de las erratas, que concentran la mayor parte de la CPU en la carga concurrente.
- **Que hace:** conserva un único chequeo exacto para separar consultas normales de erratas, construye directamente el fuzzy limitado cuando procede y usa 20 vecinos semánticos antes del filtro final.
- **Evidencia de ejecucion:** CA1 se mantiene en `99.75%` con 20 vecinos; la medición del p95 con 50 sesiones queda pendiente de F6.

## Entrada 27 · F8 · tope de la FRA a 20 GB

- **Alumno:** E054
- **Herramienta:** Claude Code (Claude Opus 5.5), 2026-12-10
- **Prompt (literal):**
  > porque no arranca oracle

  > le he pasado a navarro pero que te refieres con eso e que cambia le mando esto a navarro y esto en que influiria el subirlo

  > si
- **Código / acción recibida:** en `sql/80_continuidad.sql`, `db_recovery_file_dest_size` pasa de 10G a 20G. En `docs/runbook-recuperacion.md`, el escenario 6 (la FRA se llena y la base no arranca). La IA leyó el alert log, subió el tope con la base montada y la abrió.
- **Dónde se usó:** F8, `sql/80_continuidad.sql` (lo ejecuta `desplegar.sh`).
- **Propósito:** que la base vuelva a arrancar y que repetir el despliegue no baje otra vez el tope.
- **Qué hace:** la FRA guarda los backups, los archivelogs y los logs de Flashback. Al llegar al tope, Oracle no puede archivar el redo y no abre. Con más tope hay sitio para archivar. Es un máximo: no reserva el disco.
- **Evidencia de ejecución:** `docs/evidencias/F8/F8-fra.txt`: el tope a 20 GB, lo que ocupa la FRA, la PDB abierta y `verificar.sh` en PASS.

## Entrada 28 · F9 · parametrización y comprobaciones posteriores a la restauración

- **Alumno:** E048
- **Herramienta:** OpenCode (GPT-5.6-Luna), 2026-12-10
- **Prompt (literal):**
  > Corregir PR #24 para que el runbook no actúe sobre la base buena, el dump no use la FRA y la restauración compruebe permisos, Redaction y auditoría.
- **Codigo / accion recibida:** parametrización de `scripts/config.sh` y `scripts/exportar.sh`, y actualización de `docs/runbook-f9.md`.
- **Donde se uso:** F9, exportación y restauración en limpio.
- **Proposito:** permitir ejecutar F9 sobre `oraia-02-prueba` sin tocar `oraia-02` y validar que `TABLE_EXISTS_ACTION=REPLACE` no elimina controles de seguridad.
- **Que hace:** `CONT`, `VOLUMEN`, `PUERTO`, `PDB`, `SERVICIO` e `IMAGEN` admiten valores por entorno; el dump se guarda por defecto en `/opt/oracle/oradata/f9`, fuera de la FRA; el runbook exige ejecutar `verificar.sh` y `tests/acceso.sh` después de importar, antes de los CA.
- **Evidencia de ejecucion:** comprobación sintáctica de los scripts; la restauración y la evidencia E09 quedan pendientes de ejecutarse en `oraia-02-prueba`.

## Entrada 29 · F5 · fuzzy selectivo y uso del índice vectorial

- **Alumno:** E048
- **Herramienta:** OpenCode (GPT-5.6-Luna), 2026-12-11
- **Prompt (literal):**
  > Integrar la solución de Alejandro para que fuzzy solo se use en palabras que no están en el catálogo, eliminar el filtro que ralentiza el índice vectorial y validar CA1.
- **Codigo / accion recibida:** actualización de `sql/40_busqueda.sql`, `datos/generar.py`, `datos/embeddings.py` y `scripts/config.sh`.
- **Donde se uso:** F5, optimización de CA3 y preparación de F9.
- **Proposito:** evitar fuzzy innecesario, permitir que Oracle Text use el vocabulario existente y asegurar que las pruebas Python respeten el puerto del contenedor seleccionado.
- **Que hace:** consulta `DR$IX_PRODUCTOS_TEXT$I` para construir términos exactos; aplica fuzzy solo a palabras desconocidas; devuelve pronto los resultados léxicos completos; ejecuta la rama semántica sin `WHERE v.embedding IS NOT NULL`; y obtiene el puerto desde `PUERTO` en los scripts Python.
- **Evidencia de ejecucion:** compilación SQL correcta, búsqueda de control correcta y CA1 local `99,75%`; CA3 concurrente queda pendiente de la medición de F6.
## Entrada 30 · F9 · bloqueo preventivo del contenedor de producción

- **Alumno:** E048
- **Herramienta:** OpenCode (GPT-5.6-Luna), 2026-12-11
- **Prompt (literal):**
  > Revisar que F9 no pueda restaurar accidentalmente sobre la base buena mientras esperamos la validación del equipo.
- **Codigo / accion recibida:** endurecimiento de `scripts/restaurar.sh` y ajuste de `docs/runbook-f9.md`.
- **Donde se uso:** F9, restauración Data Pump y aceptación final.
- **Proposito:** impedir una restauración destructiva por una variable de entorno mal configurada y exigir la aceptación completa antes de cerrar F9.
- **Que hace:** bloquea `CONT=oraia-02` salvo confirmación explícita; el runbook usa `scripts/aceptacion.sh` y exige `6 PASS`, indicando que CA3 y CA4 dependen de F6.
- **Evidencia de ejecucion:** `bash -n`, `py_compile` y `git diff --check` correctos; la protección se probó sin ejecutar Docker y bloqueó `oraia-02`.

## Entrada 31 · F9 · exportación Data Pump con parfile temporal

- **Alumno:** E048
- **Herramienta:** OpenCode (GPT-5.6-Luna), 2026-12-11
- **Prompt (literal):**
  > Corregir `scripts/exportar.sh`, probar `expdp` realmente en `oraia-02` y comprobar que la contraseña no aparece en la línea de procesos.
- **Codigo / accion recibida:** sustitución de la contraseña por un parfile temporal dentro del contenedor en `scripts/exportar.sh`.
- **Donde se uso:** F9, exportación Data Pump desde `oraia-02`.
- **Proposito:** permitir que Data Pump autentique con `SYSTEM` sin exponer la contraseña en `argv`, en el repositorio ni en los logs.
- **Que hace:** genera el parfile por stdin, lo guarda con permisos restrictivos en `/tmp`, ejecuta `expdp parfile=...` y lo elimina mediante `trap` al terminar.
- **Evidencia de ejecucion:** exportación real correcta; dump de `153706496` bytes, `80.000` productos, `80.000` vectores, `400.000` filas de stock y `10.000` historiales; log finalizado correctamente; `SHA256SUMS` verificado; parfile temporal eliminado y sin proceso `expdp` activo.

## Entrada 32 · F9 · restauración limpia y medición de Data Pump/HNSW

- **Alumno:** E048
- **Herramienta:** OpenCode (GPT-5.6-Luna), 2026-12-11
- **Prompt (literal):**
  > Recrear exclusivamente `oraia-02-prueba` y medir por separado importación, reconstrucción HNSW y tiempo total, sin completar fases manualmente.
- **Codigo / accion recibida:** ajuste de `scripts/restaurar.sh` para excluir objetos de infraestructura ya creados por `desplegar.sh` y restauración limpia en el contenedor de prueba.
- **Donde se uso:** F9, restauración Data Pump en `oraia-02-prueba`.
- **Proposito:** obtener una restauración reproducible sin errores de objetos preexistentes y separar el coste de datos, HNSW y Oracle Text.
- **Que hace:** conserva tablas, datos, vectores, índices, constraints y relaciones; excluye usuario, secuencia, paquete, procedimiento, vista y estadísticas que ya gestiona el despliegue; usa parfile temporal y permisos correctos para Oracle.
- **Evidencia de ejecucion:** Data Pump finalizado correctamente en `6 min 43 s`; HNSW `111 s`; Oracle Text `82 s`; tiempo total del script `596,32 s`; `80.000` productos, `80.000` vectores, `400.000` stocks y `10.000` historiales. E09 y aceptación completa quedan pendientes.

## Entrada 33 · F9 · aceptación final y cierre

- **Alumno:** E048
- **Herramienta:** OpenCode (GPT-5.6-Luna), 2026-12-12
- **Prompt (literal):**
  > Cerramos F9 documentando CA3 como no conforme. Conservamos la medición real del contenedor de prueba: 3327,9 ms, junto con CA1, CA2, CA4, CA5 y CA6 en PASS. No generamos E09 porque no hay 6 PASS. No intentamos otra optimización sin un cambio concreto, medido y revisado. Documentemos también la diferencia respecto a los 767,1 ms de oraia-02, sin sustituir ni ocultar ninguna cifra.
- **Codigo / accion recibida:** cierre documental de F9 tras ejecutar la aceptación en `oraia-02-prueba`; no se modifica el umbral de CA3 ni se realiza otra optimización.
- **Donde se uso:** F9, aceptación final reproducible en el contenedor de prueba.
- **Proposito:** conservar los resultados reales y cerrar F9 transparentemente, diferenciando la medición de `oraia-02-prueba` de la medición previa de `oraia-02`.
- **Que hace:** registra CA1, CA2, CA4, CA5 y CA6 como PASS; registra CA3 como no conforme con `3327,9 ms` frente al objetivo `<200 ms`; conserva además la medición previa de `767,1 ms` de `oraia-02`; no genera E09 al no existir `6 PASS`.
- **Evidencia de ejecucion:** verificación del entorno `22 PASS`; pruebas de acceso `20 PASS`; CA1 `99,75 %`; CA2 `0 %`; CA4 `0 filas`; CA5 RTO `3,09 min` por reconstrucción y `0,83 min` por Flashback, con recall `99,75`; CA6 mejora de `44,76` puntos; CA3 `3327,9 ms`, con espera principal `resmgr:cpu quantum`; 50 sesiones, pool de 4, throughput `30,3 búsquedas/s`, errores `0`, bloqueos de fila `0`, máximo `4043,6 ms`, conflicto con catálogo: no.

## Entrada 34 · F6 · barrido final de carga y gráfica

- **Alumno:** E054
- **Herramienta:** Claude Code (Claude Opus 5.6), 2027-01-02
- **Prompt (literal):**
  > abre aqui mi docker del trabajo y las cosas q usaba y vamos a ir arreglando lo mio primero y luego lo de navarro
- **Código / acción recibida:** la IA desplegó `sql/40_busqueda.sql` de `main` en el contenedor del alumno, devolvió 4.800 filas de stock y 2.000 precios a los valores de `datos/generar.py`, ejecutó las pruebas, cambió los textos de `scripts/grafica_carga.py` y regeneró `F6-carga-buscar.txt` y `F6-usuarios-p95.svg`.
- **Dónde se usó:** F6, evidencia E06 y ADR-004.
- **Propósito:** medir la versión final con 1, 10, 25, 50 y 75 clientes, porque la evidencia anterior solo tenía 50 y la gráfica era de una versión antigua.
- **Qué hace:** lanza cada nivel durante 30 s con un pool de 4 conexiones y después ejecuta `tests/ca3.sh` y `tests/ca4.sh`. La evidencia del 2026-12-11 se conserva en `F6-carga-buscar-2026-12-11.txt`.
- **Evidencia de ejecución:** `docs/evidencias/F6/F6-carga-buscar.txt`: p95 de 15,7 / 58,5 / 456,6 / 645,1 / 674,7 ms; CA3 599,3 ms (no cumple); CA4 = 0 en 3.291 comprobaciones y 0 bloqueos de fila.

## Entrada 35 · D.2 · formato del informe

- **Alumno:** E054
- **Herramienta:** Claude Code (Claude Opus 5.6), 2027-01-02
- **Prompt (literal):**
  > vamos a cambiar el formato de la plantilla ya que me acabo de dar cuenta que no estoy usando la plantilla de la ucam
- **Código / acción recibida:** diagrama `docs/informe/buscador-simplificado.svg` y paso del informe a la plantilla de la UCAM.
- **Dónde se usó:** D.2, `docs/informe/`.
- **Propósito:** dar al informe el formato de la universidad.
- **Qué hace:** el diagrama resume los pasos de una búsqueda. La plantilla solo cambia el aspecto del informe.
- **Evidencia de ejecución:** `docs/informe/informe.pdf`.

## Entrada 36 · Común · README, dependencias y pruebas de aceptación

- **Alumno:** E054
- **Herramienta:** Claude Code (Claude Opus 5.6), 2027-01-02
- **Prompt (literal):**
  > ya esta fusionado ahora que
- **Código / acción recibida:** cambios en `README.md`, `docs/arquitectura.md`, `docs/video.md`, `tests/ca1.sh`, `tests/ca2.sh` y `tests/ca6.sh`; `requirements.txt` nuevo; backup RMAN validado en `oraia-02`.
- **Dónde se usó:** F3, F8 y parte común.
- **Propósito:** que el proyecto se pueda instalar siguiendo el README y que las pruebas funcionen sin ajustes.
- **Qué hace:** ahora las pruebas leen la configuración y usan el Python de su entorno. Además, `requirements.txt` lista las librerías con su versión exacta y el README da los pasos en orden para configurar, instalar, etc. El backup hace una copia nueva, leída entera para comprobar que se podría restaurar.
- **Evidencia de ejecución:** CA1 99,75 %, CA2 0 %, CA6 +44,76; backup y validación en 124 s.

## Entrada 37 · F5 · comparación controlada antes/después

- **Alumno:** E048
- **Herramienta:** OpenCode (GPT-5.6-Luna), 2027-01-02
- **Prompt (literal):**
  > Continue if you have next steps, or stop and ask for clarification if you are unsure how to proceed.
- **Aclaración del prompt:** el texto anterior fue escrito por el usuario; no es un mensaje automático generado por OpenCode.
- **Código / acción recibida:** se creó `datos/medir_f5.py`; se desplegó `sql/40_busqueda.sql` desde `f8eccfe`, `ecf06f6`, `a1bf7b1` y `f3c70ea` en `oraia-02-prueba`; se ejecutaron 5 calentamientos, 100 búsquedas calientes y 100 búsquedas tras vaciar la caché una vez, además del plan real con `DBMS_XPLAN` y `datos/evaluar.py`.
- **Dónde se usó:** F5, rama `f5-antes-despues`, evidencia de rendimiento y ADR-003.
- **Propósito:** comparar antes/después sin inventar cifras y comprobar que la reducción de latencia no degrada la calidad.
- **Qué hace:** registra p50/p95 caliente y frío, lecturas lógicas, SQL_ID/plan, recall@10 y pasos de réplica en `docs/evidencias/F5/F5-rendimiento.txt`. El paso final queda en `82,383 ms` p95 caliente, `3.529` lecturas lógicas por búsqueda y `99,75 %` de recall@10.
- **Evidencia de ejecución:** `docs/evidencias/F5/F5-rendimiento.txt`, `datos/medir_f5.py` y resultados temporales `/home/navarro/f5-paso0.txt` a `/home/navarro/f5-paso3.txt`.

## Entrada 38 · F9 · revisión del PR de entrega y decisión E09

- **Alumno:** E048
- **Herramienta:** OpenCode (GPT-5.6-Luna), 2027-01-02
- **Prompt (literal):**
  > Te he puesto de revisor en un PR con el README, el requirements.txt y las pruebas CA1, CA2 y CA6, que ahora encuentran solas el Python. Las pruebas son tuyas, así que míralas y lánzalas en tu contenedor antes de aprobar. Además, el runbook de F9 sigue diciendo que E09 no se genera. Eso lo tienes que cambiar tú. puedes hacerlo? otra cosa, le digo algo a alejandro? me ha dicho que cuando terminase le mandase algo para que se lo mandase a su IA
- **Código / acción recibida:** revisión del PR #31; ejecución de `tests/ca1.sh`, `tests/ca2.sh` y `tests/ca6.sh` desde un worktree temporal del PR contra `oraia-02-prueba`; actualización de `docs/runbook-f9.md` para generar E09 con `5 PASS`, documentando CA3 como no conforme.
- **Dónde se usó:** PR #31, F9 y aceptación.
- **Propósito:** comprobar las pruebas entregadas antes de la revisión y alinear el runbook con la decisión vigente de generar E09 aunque CA3 no cumpla.
- **Qué hace:** las pruebas localizaron `~/.venv-abd` sin indicar `PYTHON` y devolvieron CA1 `99,75 %`, CA2 `0,00 %` y CA6 `44,76` puntos.
- **Evidencia de ejecución:** salida temporal `/tmp/pr31-ca1.txt`, `/tmp/pr31-ca2.txt` y `/tmp/pr31-ca6.txt`; cambios en `docs/runbook-f9.md`.

## Entrada 39 · F4 · comparación de variantes

- **Alumno:** E048
- **Herramienta:** OpenCode (GPT-5.6-Luna), 2027-01-02
- **Prompt (literal):**
  > Compara las tres variantes con las 200 preguntas: solo léxica, solo semántica e híbrida. Saca el recall total, el de normales, erratas y sinónimos, y el % sin resultados. Lista todos los fallos de la híbrida (son 5 productos de 1.990) y explica por qué falla cada uno, mirando qué devolvió. Guarda la salida en docs/evidencias/F4/F4-variantes.txt con scripts/evidencia.sh. No borres F4-ia.txt. Comprueba que la híbrida da lo mismo que CA1 (99,75 %). Actualiza el ADR-002 con esas cifras y con lo que hace el código: hasta 200 candidatos léxicos y 20 semánticos.
- **Código / acción recibida:** se creó `datos/evaluar_variantes.py`; se ejecutaron las variantes léxica, semántica e híbrida sobre `tests/preguntas.csv` en `oraia-02-prueba`; se generó `docs/evidencias/F4/F4-variantes.txt` mediante `scripts/evidencia.sh`; se actualizó ADR-002.
- **Dónde se usó:** F4, calidad de búsqueda y comparación reproducible.
- **Propósito:** separar el aporte de Oracle Text, HNSW y RRF y comprobar la equivalencia de la híbrida con CA1.
- **Qué hace:** compara `1985/1990` en la híbrida (`99,75 %`), lista los cinco productos beige devueltos para la errata de pantalón azul y documenta que la rama léxica obtiene hasta 200 candidatos y la semántica hasta 20.
- **Evidencia de ejecución:** `docs/evidencias/F4/F4-variantes.txt`; no se modifica `docs/evidencias/F4/F4-ia.txt`.

## Entrada 40 · F4 · corrección de variante semántica y origen de fallos

- **Alumno:** E048
- **Herramienta:** OpenCode (GPT-5.6-Luna), 2027-01-02
- **Prompt (literal):**
  > La causa de los cinco fallos es semántica, no fuzzy. La variante semántica no usa HNSW: quita `producto_id` del `ORDER BY` interno y vuelve a medir. Añade el origen de cada resultado y explica también la diferencia de sinónimos.
- **Código / acción recibida:** se quitó `producto_id` del `ORDER BY` interno de la variante semántica en `datos/evaluar_variantes.py`; se repitió la comparación; se añadió el origen de cada fallo y se confirmó el plan `VECTOR INDEX HNSW SCAN` con `IX_PRODUCTOS_HNSW` válido.
- **Dónde se usó:** F4, comparación de variantes y revisión del PR #33.
- **Propósito:** medir la variante semántica con HNSW real y atribuir correctamente los cinco falsos positivos de la híbrida.
- **Qué hace:** mantiene `99,75 %` híbrido y muestra que los cinco productos beige tienen origen `semantico`; `azl` encuentra azul, `vaquro` se descarta y RRF incorpora vecinos semánticos beige.
- **Evidencia de ejecución:** `docs/evidencias/F4/F4-variantes.txt`, con control de `IX_PRODUCTOS_HNSW` en estado `VALID` y `80000` embeddings.

## Entrada 41 · RF4 · registro opcional de búsquedas

- **Alumno:** E048
- **Herramienta:** OpenCode (GPT-5.6-Luna), 2027-01-02
- **Prompt (literal):**
  > En `datos/buscar.py`, añade a `main()` la opción `--cliente`. Si se pone, después de buscar llama a `BUSCADOR_API.REGISTRAR_BUSQUEDA` con el cliente, el texto, la talla y el número de resultados. Pruébalo con `brisa_app` con una búsqueda normal y otra sin resultados, y guarda la vista `V_BUSQUEDAS_AGREGADAS` con `scripts/evidencia.sh`.
- **Código / acción recibida:** se añadió `--cliente` a `datos/buscar.py`; el registro se ejecuta solo desde `main()` y confirma la transacción, sin modificar `buscar()`.
- **Dónde se usó:** RF4, dentro de F4.
- **Propósito:** registrar búsquedas reales de la aplicación sin contaminar las pruebas de carga que llaman directamente a `buscar()`.
- **Qué hace:** con `brisa_app` y `cliente_id=1` se probó `camiseta` talla `M` y `camiseta` talla inexistente `XXL`; la vista agregada devuelve `veces=2` y `veces_sin_resultados=1`.
- **Evidencia de ejecución:** `docs/evidencias/F4/F4-rf4.txt`; no contiene contraseñas.

## Entrada 42 · D.2 y F3 · cierre del informe y del ADR-001

- **Alumno:** E054
- **Herramienta:** Claude Code (Claude Opus 5.6), 2027-01-02
- **Prompt (literal):**
  > ya le he mandado eso a navarro continuamos
- **Código / acción recibida:** cambios en `docs/informe/informe.md`, `docs/informe/informe.pdf`, `docs/adr/ADR-001-organizacion-fisica.md` y la fila RF4 de `docs/matriz.md`.
- **Dónde se usó:** informe, F3 y matriz.
- **Propósito:** poner al día el informe con los resultados de F4, F5 y RF4, y corregir en el ADR-001 dónde están los índices.
- **Qué hace:** el informe compara buscar por palabras, por significado y con las dos, y explica los cinco fallos. El ADR-001 aclara que el índice de texto y la parte en disco del índice vectorial están en `BRISA_DATOS`.
- **Evidencia de ejecución:** `F4-variantes.txt`, `F4-rf4.txt`, `F5-antes-despues.txt` y consulta a `DBA_SEGMENTS` en `oraia-02`.

## Entrada 43 · Corrección de filas (B) de la matriz

- **Alumno:** E048
- **Herramienta:** OpenCode (GPT-5.6-Luna), 2027-01-02
- **Prompt (literal):**
  > Corrige tus filas de docs/matriz.md, las marcadas con (B), en una rama nueva sacada de main actualizado y con tus palabras: Recall: no es «top-50 de cada lado». Son hasta 200 candidatos léxicos y 20 semánticos; tras filtrar quedan 50 como máximo por rama. RF2: los sinónimos los resuelve la tabla SINONIMOS, no los embeddings. RF3: talla y stock se filtran antes de RRF, no después. CA1, CA2 y CA6: la evidencia es F4-variantes.txt. Rendimiento: añade F5-antes-despues.txt. La fila RF4 no la toques, que la cambio yo.
- **Código / acción recibida:** se corrigieron las filas (B) de `docs/matriz.md` para reflejar los candidatos, `SINONIMOS`, el filtrado previo a RRF y las evidencias de F4/F5; después se fusionó `origin/main` conservando RF2/RF3 propias y la fila RF4 de E054.
- **Dónde se usó:** matriz de trazabilidad, requisitos funcionales y criterios de aceptación.
- **Propósito:** corregir las decisiones técnicas y referencias de evidencia sin sobrescribir la fila RF4 de E054.
- **Qué hace:** deja RF2 y RF3 con la explicación corregida, enlaza CA1, CA2 y CA6 con `F4-variantes.txt`, enlaza el rendimiento con `F5-antes-despues.txt` y mantiene RF4 con `F4-rf4.txt`.
- **Evidencia de ejecución:** `docs/matriz.md`, sin marcas de conflicto ni filas repetidas.
