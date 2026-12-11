#!/usr/bin/env bash
# scripts/restaurar.sh: restaura un dump Data Pump de F9 en el contenedor seleccionado.
set -euo pipefail
source "$(dirname "$0")/config.sh"
: "${ORACLE_PWD:?Falta ORACLE_PWD en config/.env}"

DUMP_LOCAL=${1:?Uso: scripts/restaurar.sh release/f9/brisa_owner_f9.dmp}
[[ -f "$DUMP_LOCAL" ]] || { echo "No existe el dump: $DUMP_LOCAL" >&2; exit 2; }
if [[ "$CONT" == "oraia-02" && "${CONFIRMAR_RESTAURACION:-}" != "SI" ]]; then
  echo "Restauracion bloqueada sobre oraia-02; usa oraia-02-prueba o CONFIRMAR_RESTAURACION=SI" >&2
  exit 2
fi
DUMPFILE=$(basename "$DUMP_LOCAL")
RUTA_CONTENEDOR=${RUTA_CONTENEDOR:-/opt/oracle/oradata/f9}
LOGFILE=${DUMPFILE%.dmp}_import.log

docker exec "$CONT" mkdir -p "$RUTA_CONTENEDOR"
docker cp "$DUMP_LOCAL" "$CONT:$RUTA_CONTENEDOR/$DUMPFILE"
docker exec -i "$CONT" sqlplus -s -L / as sysdba <<SQL
ALTER SESSION SET CONTAINER = $PDB;
CREATE OR REPLACE DIRECTORY BRISA_EXPORT AS '$RUTA_CONTENEDOR';
GRANT READ, WRITE ON DIRECTORY BRISA_EXPORT TO SYSTEM;
EXIT
SQL

printf '%s\n' "$ORACLE_PWD" | docker exec -i "$CONT" impdp "system@//localhost:1521/$SERVICIO" \
  schemas=BRISA_OWNER \
  directory=BRISA_EXPORT \
  dumpfile="$DUMPFILE" \
  logfile="$LOGFILE" \
  table_exists_action=REPLACE \
  exclude=STATISTICS \
  metrics=YES

echo "Data Pump restaurado en $CONT desde $DUMP_LOCAL"
