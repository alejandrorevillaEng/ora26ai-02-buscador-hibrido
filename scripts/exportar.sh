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

printf '%s\n' "$ORACLE_PWD" | docker exec -i "$CONT_EXPORT" expdp "system@//localhost:1521/$SERVICIO" \
  schemas=BRISA_OWNER \
  directory=BRISA_EXPORT \
  dumpfile="$DUMPFILE" \
  logfile="$LOGFILE" \
  content=ALL \
  exclude=STATISTICS \
  metrics=YES

docker cp "$CONT_EXPORT:$RUTA_CONTENEDOR/$DUMPFILE" "$SALIDA/$DUMPFILE"
docker cp "$CONT_EXPORT:$RUTA_CONTENEDOR/$LOGFILE" "$SALIDA/$LOGFILE"
(cd "$SALIDA" && sha256sum "$DUMPFILE" "$LOGFILE" > SHA256SUMS)
echo "Data Pump exportado en $SALIDA/$DUMPFILE"
