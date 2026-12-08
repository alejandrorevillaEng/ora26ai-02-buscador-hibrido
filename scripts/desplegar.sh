#!/usr/bin/env bash
# scripts/desplegar.sh: levanta el entorno del proyecto 02 desde cero (o completa lo que falte).
#   1) contenedor oraia-02 con volumen oraia-02-data y puerto 1502
#   2) espera a que la base esté lista
#   3) PDB IAPDB (sql/00_pdb.sql)
#   4) prompt con el código del alumno (login.sql y glogin.sql del contenedor)
#   5) verificar.sh
# Uso: bash scripts/desplegar.sh
set -euo pipefail
source "$(dirname "$0")/config.sh"
: "${ORACLE_PWD:?Falta ORACLE_PWD en config/.env}" "${IAADMIN_PWD:?Falta IAADMIN_PWD en config/.env}"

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
for ((t = 0; t <= 900; t += 10)); do
  modo=$(printf 'SET HEADING OFF FEEDBACK OFF PAGESIZE 0\nSELECT open_mode FROM v$database;\nEXIT\n' \
         | sysdba 2>/dev/null | tr -d '[:space:]') || modo=''
  [ "$modo" = "READWRITE" ] && { echo "Lista (t=${t}s)"; break; }
  [ $t -eq 900 ] && { echo "La base no arrancó. Mira: docker logs --tail 50 $CONT" >&2; exit 1; }
  sleep 10
done

echo "== 3. PDB $PDB"
{ echo "DEFINE IAADMIN_PWD = \"$IAADMIN_PWD\""; cat sql/00_pdb.sql; } | sysdba

echo "== 4. Prompt con el código $ALUMNO"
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

echo "== 5. Verificación"
bash scripts/verificar.sh
