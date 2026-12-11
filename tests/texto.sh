#!/usr/bin/env bash
# tests/texto.sh: escenario 2 del runbook (ADR-006, F8): pérdida del índice de Oracle Text.
# Borra IX_PRODUCTOS_TEXT, comprueba qué le pasa a la búsqueda sin él y lo recrea con la misma
# sentencia de sql/30_ia.sql, cronometrando del fallo al servicio. No toca datos.
# Uso: bash scripts/evidencia.sh F8-texto bash tests/texto.sh
set -uo pipefail
source "$(dirname "$0")/../scripts/config.sh"
CREAR_TEXT=$(sed -n '/^CREATE INDEX ix_productos_text/,/;/p' sql/30_ia.sql)
[ -n "$CREAR_TEXT" ] || { echo "No encuentro CREATE INDEX ix_productos_text en sql/30_ia.sql" >&2; exit 2; }

ahora() { date +%s.%N; }
enpdb() { printf 'SET HEADING OFF FEEDBACK OFF PAGESIZE 0\nALTER SESSION SET CONTAINER = IAPDB;\nALTER SESSION SET CURRENT_SCHEMA = BRISA_OWNER;\n%s\nEXIT\n' "$1" | sysdba; }
busqueda() {  # una búsqueda real: su tiempo en ms o el error que da
  local t0 t1 salida; t0=$(ahora)
  salida=$(enpdb "VARIABLE e VECTOR
VARIABLE c REFCURSOR
EXEC SELECT embedding INTO :e FROM productos_vec WHERE producto_id = 7300
EXEC :c := buscador_api.buscar_hibrida('vestido rojo de fiesta', 'M', :e)
PRINT c" 2>&1)
  t1=$(ahora)
  if grep -q "ORA-\|DRG-" <<< "$salida"; then grep -m2 -o "\(ORA\|DRG\)-[0-9]*:[^.]*" <<< "$salida" | paste -sd' '
  else echo "responde con resultados en $(awk -v a="$t0" -v b="$t1" 'BEGIN { printf "%.0f", (b - a) * 1000 }') ms"; fi
}

echo "== 0. Antes del fallo"
echo "búsqueda: $(busqueda)"
echo; echo "== 1. Fallo: se pierde el índice de Oracle Text (DROP INDEX por error)"
T_FALLO=$(ahora)
enpdb "DROP INDEX ix_productos_text;" >/dev/null && echo "$(date +%T) índice IX_PRODUCTOS_TEXT borrado"
echo "búsqueda sin el índice: $(busqueda)"
echo; echo "== 2. Recuperación: recrear el índice con la sentencia de sql/30_ia.sql"
T0=$(ahora)
enpdb "WHENEVER SQLERROR EXIT 1
$CREAR_TEXT" >/dev/null || { echo "Falló la creación del índice" >&2; exit 1; }
T1=$(ahora)
estado=$(enpdb "SELECT status || ' / ' || NVL(domidx_status, '-') FROM dba_indexes WHERE index_name = 'IX_PRODUCTOS_TEXT';" | xargs)
echo "índice recreado en $(awk -v a="$T0" -v b="$T1" 'BEGIN { printf "%.2f", (b - a) / 60 }') min · estado: $estado"
echo "búsqueda: $(busqueda)"
T_FIN=$(ahora)
echo; echo "RTO (del fallo al servicio): $(awk -v a="$T_FALLO" -v b="$T_FIN" 'BEGIN { printf "%.2f", (b - a) / 60 }') min · datos perdidos: 0"
