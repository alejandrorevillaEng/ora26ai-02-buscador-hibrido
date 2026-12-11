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
RUTA_CONTENEDOR=${RUTA_CONTENEDOR:-/tmp/f9-import}
LOGFILE=${DUMPFILE%.dmp}_import.log

docker exec "$CONT" mkdir -p "$RUTA_CONTENEDOR"
docker cp "$DUMP_LOCAL" "$CONT:$RUTA_CONTENEDOR/$DUMPFILE"
docker exec -u 0 "$CONT" chown oracle:oinstall "$RUTA_CONTENEDOR/$DUMPFILE"
docker exec -u 0 "$CONT" chmod 640 "$RUTA_CONTENEDOR/$DUMPFILE"
docker exec -i "$CONT" sqlplus -s -L / as sysdba <<SQL
ALTER SESSION SET CONTAINER = $PDB;
CREATE OR REPLACE DIRECTORY BRISA_EXPORT AS '$RUTA_CONTENEDOR';
GRANT READ, WRITE ON DIRECTORY BRISA_EXPORT TO SYSTEM;
EXIT
SQL

{
  printf 'userid=system/%s@//localhost:1521/%s\n' "$ORACLE_PWD" "$SERVICIO"
  printf 'schemas=BRISA_OWNER\n'
  printf 'directory=BRISA_EXPORT\n'
  printf 'dumpfile=%s\n' "$DUMPFILE"
  printf 'logfile=%s\n' "$LOGFILE"
  printf 'table_exists_action=REPLACE\n'
  printf 'exclude=STATISTICS\n'
  printf 'exclude=USER\n'
  printf 'exclude=SEQUENCE\n'
  printf 'exclude=PACKAGE\n'
  printf 'exclude=PROCEDURE\n'
  printf 'exclude=VIEW\n'
  printf 'metrics=YES\n'
} | docker exec -i "$CONT" sh -c '
  set -eu
  par=/tmp/brisa_import.par
  trap "rm -f \"$par\"" EXIT
  umask 077
  cat > "$par"
  impdp parfile="$par"
'

echo "Data Pump restaurado en $CONT desde $DUMP_LOCAL"
