#!/usr/bin/env bash
# scripts/desplegar.sh: levanta el entorno del proyecto 02 desde cero (o completa lo que falte).
#   1) contenedor oraia-02 con volumen oraia-02-data y puerto 1502
#   2) espera a que la base esté lista
#   3) PDB IAPDB (sql/00_pdb.sql)
#   4) Vector Pool para el índice HNSW (VECTOR_MEMORY_SIZE; la primera vez reinicia la base)
#   5) organización física y operación (sql/10_tablespaces, 15_cuentas, 18_mantenimiento) [F3]
#  5b) continuidad: FRA en el volumen, Flashback y política de RMAN (sql/80_continuidad, rman_configurar) [F8]
#   6) modelo de F2 (sql/20_modelo.sql)
#  6b) búsqueda híbrida: paquete BUSCADOR_API y, con los embeddings cargados, índices Text y HNSW (sql/40, 30) [F4]
#  6c) seguridad: roles, usuarios de prueba, auditoría y permisos sobre objetos (sql/70, 75, 72) [F7]
#   7) prompt con el código del alumno (login.sql y glogin.sql del contenedor)
#   8) verificar.sh
# Uso: bash scripts/desplegar.sh
set -euo pipefail
source "$(dirname "$0")/config.sh"
: "${ORACLE_PWD:?Falta ORACLE_PWD en config/.env}" "${IAADMIN_PWD:?Falta IAADMIN_PWD en config/.env}"
: "${BRISA_APP_PWD:?Falta BRISA_APP_PWD en config/.env}" "${BRISA_OPS_PWD:?Falta BRISA_OPS_PWD en config/.env}"
: "${PRUEBAS_PWD:?Falta PRUEBAS_PWD en config/.env (usuarios de prueba de F7)}"
VECTOR_POOL=256M   # ADR-001: ~123 MB de vectores (80.000 x 384 x 4 B) más el grafo HNSW

esperar_base() {
  for ((t = 0; t <= 900; t += 10)); do
    modo=$(printf 'SET HEADING OFF FEEDBACK OFF PAGESIZE 0\nSELECT open_mode FROM v$database;\nEXIT\n' \
           | sysdba 2>/dev/null | tr -d '[:space:]') || modo=''
    [ "$modo" = "READWRITE" ] && { echo "Lista (t=${t}s)"; return 0; }
    sleep 10
  done
  echo "La base no arrancó. Mira: docker logs --tail 50 $CONT" >&2; exit 1
}
valor() { printf 'SET HEADING OFF FEEDBACK OFF PAGESIZE 0\n%s\nEXIT\n' "$1" | sysdba 2>/dev/null | tr -d '[:space:]'; }

echo "== 1. Contenedor $CONT"
if docker inspect "$CONT" >/dev/null 2>&1; then
  echo "Ya existe; me aseguro de que está arrancado"
  docker start "$CONT" >/dev/null
else
  docker run -d --name "$CONT" -p "$PUERTO:1521" -v "$VOLUMEN:/opt/oracle/oradata" \
    -e ORACLE_PWD="$ORACLE_PWD" "$IMAGEN" >/dev/null
  echo "Creado. La primera vez tarda unos minutos"
fi

echo "== 2. Esperando a la base (máximo 15 min)"
esperar_base

echo "== 3. PDB $PDB"
{ echo "DEFINE IAADMIN_PWD = \"$IAADMIN_PWD\""; cat sql/00_pdb.sql; } | sysdba

echo "== 4. Vector Pool ($VECTOR_POOL)"
actual=$(valor "SELECT value FROM v\$parameter WHERE name = 'vector_memory_size';")
if [ "$actual" = "0" ]; then
  echo "Está a 0: lo pongo en el SPFILE y reinicio la base (la PDB se abre sola por SAVE STATE)"
  printf 'ALTER SYSTEM SET vector_memory_size = %s SCOPE = SPFILE;\nSHUTDOWN IMMEDIATE\nSTARTUP\nEXIT\n' "$VECTOR_POOL" | sysdba
  esperar_base
else
  echo "Ya configurado: $actual bytes"
fi

echo "== 5. Organización física y operación (F3)"
sysdba < sql/10_tablespaces.sql
{ echo "DEFINE BRISA_APP_PWD = \"$BRISA_APP_PWD\""; echo "DEFINE BRISA_OPS_PWD = \"$BRISA_OPS_PWD\""; cat sql/15_cuentas.sql; } | sysdba
sysdba < sql/18_mantenimiento.sql

echo "== 5b. Continuidad: ARCHIVELOG, FRA en el volumen, Flashback y política de RMAN (F8)"
docker exec "$CONT" mkdir -p /opt/oracle/oradata/fra
sysdba < sql/80_continuidad.sql
docker exec -i "$CONT" rman target / < sql/rman_configurar.rman | grep -E "^CONFIGURE (RETENTION|CONTROLFILE AUTOBACKUP ON|BACKUP OPTIMIZATION|ARCHIVELOG DELETION)"

echo "== 6. Modelo F2"
modelo=$(printf 'SET HEADING OFF FEEDBACK OFF PAGESIZE 0\nALTER SESSION SET CONTAINER = IAPDB;\nSELECT COUNT(*) FROM dba_tables WHERE owner = '\''BRISA_OWNER'\'' AND table_name IN ('\''PRODUCTOS'\'', '\''TALLAS_STOCK'\'', '\''SINONIMOS'\'', '\''CLIENTES'\'', '\''HISTORIAL_BUSQUEDAS'\'', '\''PRODUCTOS_VEC'\'', '\''PREGUNTAS_PRUEBA'\'', '\''PREGUNTAS_RELEVANTES'\'');\nEXIT\n' | sysdba 2>/dev/null | tr -d '[:space:]')
if [ "$modelo" = "8" ]; then
  echo "Modelo F2 ya existía"
elif [ "$modelo" = "0" ]; then
  sysdba < sql/20_modelo.sql
else
  echo "Modelo F2 incompleto ($modelo/8 tablas); no intento recrearlo automáticamente" >&2
  exit 1
fi

echo "== 6b. Búsqueda híbrida (F4)"
# Los datos (datos/generar.py) y los embeddings (datos/embeddings.py) se cargan con Python, fuera de este
# script. Los índices se crean cuando los 80.000 embeddings están cargados: el HNSW se construye de una vez.
sysdba < sql/40_busqueda.sql
f4=$(printf 'SET HEADING OFF FEEDBACK OFF PAGESIZE 0\nALTER SESSION SET CONTAINER = IAPDB;\nSELECT (SELECT COUNT(*) FROM dba_indexes WHERE owner = '\''BRISA_OWNER'\'' AND index_name IN ('\''IX_PRODUCTOS_TEXT'\'', '\''IX_PRODUCTOS_HNSW'\'')) || '\'' '\'' || (SELECT COUNT(*) FROM brisa_owner.productos) || '\'' '\'' || (SELECT COUNT(*) FROM brisa_owner.productos_vec WHERE embedding IS NOT NULL) FROM dual;\nEXIT\n' | sysdba 2>/dev/null | xargs)
read -r indices productos vectores <<< "$f4"
[[ "$indices,$productos,$vectores" =~ ^[0-9]+,[0-9]+,[0-9]+$ ]] || { echo "No pude leer el estado de F4: $f4" >&2; exit 1; }
if [ "$indices" = "2" ]; then
  echo "Índices Oracle Text y HNSW ya existían"
elif [ "$indices" = "0" ] && [ "$productos" -gt 0 ] && [ "$vectores" = "$productos" ]; then
  sysdba < sql/30_ia.sql
elif [ "$indices" = "0" ]; then
  echo "PEND  índices de F4: hay $vectores/$productos embeddings. Carga los datos y los embeddings y vuelve a lanzar desplegar.sh:"
  echo "      ~/.venv-abd/bin/python datos/generar.py --porcentaje 100 --cargar --reiniciar --verificar"
  echo "      ~/.venv-abd/bin/python datos/embeddings.py"
else
  echo "Índices de F4 a medias ($indices/2); no intento recrearlos automáticamente" >&2
  exit 1
fi

echo "== 6c. Seguridad: roles por actor, usuarios de prueba, auditoría y permisos (F7)"
{ echo "DEFINE PRUEBAS_PWD = \"$PRUEBAS_PWD\""; cat sql/70_roles.sql; } | sysdba
sysdba < sql/75_auditoria.sql
sysdba < sql/72_permisos.sql   # va después del modelo F2 y del paquete de F4

echo "== 7. Prompt con el código $ALUMNO"
cat > login.sql <<SQL
-- login.sql: GENERADO por scripts/desplegar.sh a partir de config/.env. No lo edites a mano
DEFINE ESTUDIANTE = $ALUMNO
SET SQLPROMPT "$ALUMNO _USER'@'_CONNECT_IDENTIFIER> "
SET TIME ON
SQL
docker exec -i "$CONT" bash -c '
f="$ORACLE_HOME/sqlplus/admin/glogin.sql"
sed -i "/^REM proyecto02 inicio/,/^REM proyecto02 fin/d" "$f"
cat >> "$f"' <<SQL
REM proyecto02 inicio (scripts/desplegar.sh)
DEFINE ESTUDIANTE = $ALUMNO
SET SQLPROMPT "$ALUMNO _USER'@'_CONNECT_IDENTIFIER> "
SET TIME ON
REM proyecto02 fin
SQL

echo "== 8. Verificación"
bash scripts/verificar.sh
