#!/usr/bin/env bash
# scripts/exportar.sh: copia logica Data Pump de BRISA_OWNER para la release de F9.
# No incluye credenciales ni sube el dump al repositorio.
set -euo pipefail
source "$(dirname "$0")/config.sh"
: "${ORACLE_PWD:?Falta ORACLE_PWD en config/.env}"

SALIDA=${1:-release/f9}
DUMPFILE=${DUMPFILE:-brisa_owner_f9.dmp}
LOGFILE=${DUMPFILE%.dmp}.log
CONT_EXPORT=${CONT_EXPORT:-$CONT}
RUTA_CONTENEDOR=${RUTA_CONTENEDOR:-/opt/oracle/oradata/f9}

mkdir -p "$SALIDA"
docker exec "$CONT_EXPORT" mkdir -p "$RUTA_CONTENEDOR"
docker exec -i "$CONT_EXPORT" sqlplus -s -L / as sysdba <<SQL
ALTER SESSION SET CONTAINER = IAPDB;
CREATE OR REPLACE DIRECTORY BRISA_EXPORT AS '$RUTA_CONTENEDOR';
GRANT READ, WRITE ON DIRECTORY BRISA_EXPORT TO SYSTEM;
EXIT
SQL

# Data Pump no consume de forma fiable la contraseña desde stdin en todos los
# entornos. Se usa un parfile temporal dentro del contenedor: no aparece en
# argv/ps y se elimina siempre al terminar.
{
  printf 'userid=system/%s@//localhost:1521/%s\n' "$ORACLE_PWD" "$SERVICIO"
  printf 'schemas=BRISA_OWNER\n'
  printf 'directory=BRISA_EXPORT\n'
  printf 'dumpfile=%s\n' "$DUMPFILE"
  printf 'logfile=%s\n' "$LOGFILE"
  printf 'content=ALL\n'
  printf 'exclude=STATISTICS\n'
  printf 'metrics=YES\n'
} | docker exec -i "$CONT_EXPORT" sh -c '
  set -eu
  par=/tmp/brisa_export.par
  trap "rm -f \"$par\"" EXIT
  umask 077
  cat > "$par"
  expdp parfile="$par"
'

docker cp "$CONT_EXPORT:$RUTA_CONTENEDOR/$DUMPFILE" "$SALIDA/$DUMPFILE"
docker cp "$CONT_EXPORT:$RUTA_CONTENEDOR/$LOGFILE" "$SALIDA/$LOGFILE"
(cd "$SALIDA" && sha256sum "$DUMPFILE" "$LOGFILE" > SHA256SUMS)
echo "Data Pump exportado en $SALIDA/$DUMPFILE"
