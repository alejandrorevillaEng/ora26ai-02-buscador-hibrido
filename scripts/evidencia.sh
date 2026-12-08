#!/usr/bin/env bash
# scripts/evidencia.sh: cabecera de evidencias (adaptada de scripts/ops/cabecera.sh del Lab 6).
# Dos líneas leídas de la propia base: quién, en qué contenedor y PDB, y cuándo.
# Uso: bash scripts/evidencia.sh <origen>                       -> imprime la cabecera
#      bash scripts/evidencia.sh <origen> <comando...>          -> cabecera + salida del comando en
#                                                                 docs/evidencias/<Fx>/<origen>.txt
set -euo pipefail
source "$(dirname "$0")/config.sh"
ORIGEN="${1:?Uso: evidencia.sh <origen> [comando...]}"; shift

cabecera() {
  local bd
  bd=$(sysdba <<SQL 2>/dev/null | awk '/^contenedor=/ {print; exit}'
SET HEADING OFF FEEDBACK OFF PAGESIZE 0 LINESIZE 300
SELECT 'contenedor=' || i.host_name || ' pdb=' || p.name || ' dbid=' || p.dbid
       || ' arranque=' || TO_CHAR(i.startup_time, 'YYYY-MM-DD"T"HH24:MI:SS')
       || ' scn=' || d.current_scn
       || ' hora=' || TO_CHAR(SYS_EXTRACT_UTC(SYSTIMESTAMP), 'YYYY-MM-DD"T"HH24:MI:SS"Z"')
  FROM v\$instance i, v\$database d, v\$pdbs p
 WHERE p.name = '$PDB';
SQL
) || bd=''
  if [ -n "$bd" ]; then
    echo "== EVIDENCIA proyecto=$PROYECTO alumno=$ALUMNO ${bd##* } origen=$ORIGEN"
    echo "== EVIDENCIA ${bd% hora=*}"
  else
    echo "== EVIDENCIA proyecto=$PROYECTO alumno=$ALUMNO hora=$(date -u +%Y-%m-%dT%H:%M:%SZ) origen=$ORIGEN"
    echo "== EVIDENCIA contenedor=$CONT pdb=$PDB base=no-disponible"
  fi
}

if [ $# -eq 0 ]; then
  cabecera
else
  FASE="${ORIGEN%%-*}"                      # F1-entorno -> F1
  mkdir -p "docs/evidencias/$FASE"
  { cabecera; "$@" 2>&1; } | tee "docs/evidencias/$FASE/$ORIGEN.txt"
fi
