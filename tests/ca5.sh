#!/usr/bin/env bash
# tests/ca5.sh: CA5 · simulacro de pérdida del índice vectorial (ADR-006, F8).
# Provoca el fallo (DROP del índice HNSW) y cronometra los dos caminos del runbook:
#   A) reconstruir el índice desde la tabla de vectores (la misma sentencia de sql/30_ia.sql);
#   B) volver atrás la PDB con Flashback a un punto de restauración tomado justo antes del fallo.
# Mide el recall@10 antes y después de cada camino con datos/evaluar.py (F4) y la latencia de una
# búsqueda con el índice perdido. Contrato de aceptacion.sh: la última línea es el RTO (minutos) del
# camino más rápido; termina con código != 0 si el recall tras recuperar no queda igual (±1 punto).
# ATENCIÓN: el camino B hace FLASHBACK de la PDB IAPDB completa al punto de restauración: todo lo
# que se haya escrito en la PDB durante el simulacro se pierde (por diseño no se escribe nada más).
# Uso: bash tests/ca5.sh
#      bash scripts/evidencia.sh F8-simulacro bash tests/ca5.sh   -> evidencia E08
set -uo pipefail
source "$(dirname "$0")/../scripts/config.sh"
export PUERTO HF_HUB_OFFLINE=${HF_HUB_OFFLINE:-1}
PYTHON=${PYTHON:-$HOME/.venv-abd/bin/python}
CREAR_HNSW=$(sed -n '/^CREATE VECTOR INDEX/,/;/p' sql/30_ia.sql)   # la sentencia de F4, sin copiarla
[ -n "$CREAR_HNSW" ] || { echo "No encuentro CREATE VECTOR INDEX en sql/30_ia.sql" >&2; exit 2; }

ahora() { date +%s.%N; }
minutos() { awk -v a="$1" -v b="$2" 'BEGIN { printf "%.2f", (b - a) / 60 }'; }
enpdb() { printf 'SET HEADING OFF FEEDBACK OFF PAGESIZE 0\nWHENEVER SQLERROR EXIT 1\nALTER SESSION SET CONTAINER = IAPDB;\n%s\nEXIT\n' "$1" | sysdba; }
recall() {  # recall@10 de F4 sobre las 200 preguntas
  "$PYTHON" datos/evaluar.py 2>/dev/null | sed -n 's/^recall_at_10=//p'
}
estado_hnsw() { enpdb "SELECT COUNT(*) FROM dba_indexes WHERE owner = 'BRISA_OWNER' AND index_name = 'IX_PRODUCTOS_HNSW' AND status = 'VALID';" | xargs; }
busqueda_ms() {  # una búsqueda real (con vector de un producto) y su tiempo en ms
  local t0 t1; t0=$(ahora)
  enpdb "ALTER SESSION SET CURRENT_SCHEMA = BRISA_OWNER;
VARIABLE e VECTOR
VARIABLE c REFCURSOR
EXEC SELECT embedding INTO :e FROM productos_vec WHERE producto_id = 7300
EXEC :c := buscador_api.buscar_hibrida('vestido rojo de fiesta', 'M', :e)
PRINT c" >/dev/null || { echo "ERROR"; return; }
  t1=$(ahora); awk -v a="$t0" -v b="$t1" 'BEGIN { printf "%.0f", (b - a) * 1000 }'
}
dentro() { awk -v a="$1" -v b="$2" 'BEGIN { d = a - b; if (d < 0) d = -d; exit !(d <= 1) }'; }

echo "== 0. Situación de partida"
[ "$(estado_hnsw)" = "1" ] || { echo "El índice HNSW no está VALID: despliega F4 antes del simulacro" >&2; exit 2; }
R0=$(recall); echo "recall@10 de partida: $R0 · búsqueda con índice: $(busqueda_ms) ms"
[ -n "$R0" ] || { echo "No pude medir el recall (datos/evaluar.py)" >&2; exit 2; }
printf 'ALTER SESSION SET CONTAINER = CDB$ROOT;\nDROP RESTORE POINT rp_ca5 FOR PLUGGABLE DATABASE iapdb;\nEXIT\n' | sysdba >/dev/null 2>&1
printf 'WHENEVER SQLERROR EXIT 1\nCREATE RESTORE POINT rp_ca5 FOR PLUGGABLE DATABASE iapdb;\nEXIT\n' | sysdba >/dev/null \
  && echo "punto de restauración RP_CA5 creado (para el camino B)" || { echo "No pude crear el punto de restauración" >&2; exit 2; }

echo; echo "== 1. Fallo: se pierde el índice vectorial (DROP INDEX por error)"
T_FALLO=$(ahora)
enpdb "DROP INDEX brisa_owner.ix_productos_hnsw;" >/dev/null && echo "$(date +%T) índice IX_PRODUCTOS_HNSW borrado"
echo "Con el índice perdido, la búsqueda sigue respondiendo (FETCH APPROX pasa a búsqueda exacta): $(busqueda_ms) ms"

echo; echo "== 2. Camino A: reconstruir el índice desde PRODUCTOS_VEC"
T0=$(ahora)
enpdb "ALTER SESSION SET CURRENT_SCHEMA = BRISA_OWNER;
$CREAR_HNSW" >/dev/null || { echo "Falló la reconstrucción" >&2; exit 1; }
T1=$(ahora)
echo "índice reconstruido en $(minutos "$T0" "$T1") min · VALID: $(estado_hnsw) · búsqueda: $(busqueda_ms) ms"
T_A=$(ahora); RTO_A=$(minutos "$T_FALLO" "$T_A")
R_A=$(recall); echo "RTO camino A: $RTO_A min (del fallo al servicio) · recall@10: $R_A (antes $R0)"

echo; echo "== 3. Camino B: Flashback de la PDB al punto anterior al fallo"
enpdb "DROP INDEX brisa_owner.ix_productos_hnsw;" >/dev/null && echo "$(date +%T) se repite el fallo (DROP INDEX)"
T_FALLO_B=$(ahora)
sysdba <<'SQL' | grep -E "ORA-|Flashback|cerrada|abierta"
WHENEVER SQLERROR EXIT 1
ALTER PLUGGABLE DATABASE IAPDB CLOSE IMMEDIATE;
PROMPT PDB cerrada
FLASHBACK PLUGGABLE DATABASE IAPDB TO RESTORE POINT rp_ca5;
PROMPT Flashback hecho
ALTER PLUGGABLE DATABASE IAPDB OPEN RESETLOGS;
PROMPT PDB abierta (RESETLOGS)
EXIT
SQL
echo "índice tras el flashback · VALID: $(estado_hnsw) · búsqueda: $(busqueda_ms) ms"
T_B=$(ahora); RTO_B=$(minutos "$T_FALLO_B" "$T_B")
R_B=$(recall); echo "RTO camino B: $RTO_B min · recall@10: $R_B (antes $R0)"
printf 'ALTER SESSION SET CONTAINER = CDB$ROOT;\nDROP RESTORE POINT rp_ca5 FOR PLUGGABLE DATABASE iapdb;\nEXIT\n' | sysdba >/dev/null 2>&1

echo; echo "== Resumen"
printf '%-34s %10s %10s\n' "" "Camino A" "Camino B"
printf '%-34s %10s %10s\n' "RTO (min)" "$RTO_A" "$RTO_B"
printf '%-34s %10s %10s\n' "recall@10 (antes: $R0)" "$R_A" "$R_B"
printf '%-34s %10s %10s\n' "datos perdidos (RPO)" "0" "desde RP"
ok=0
dentro "$R_A" "$R0" && echo "Camino A: recall igual (±1)" || { echo "Camino A: el recall NO queda igual (±1)"; ok=1; }
dentro "$R_B" "$R0" && echo "Camino B: recall igual (±1)" || { echo "Camino B: el recall NO queda igual (±1)"; ok=1; }
MEJOR=$(awk -v a="$RTO_A" -v b="$RTO_B" 'BEGIN { print (a <= b) ? a : b }')
echo "Camino más rápido: $(awk -v a="$RTO_A" -v b="$RTO_B" 'BEGIN { print (a <= b) ? "A (reconstruir)" : "B (flashback)" }')"
echo "$MEJOR"
exit $ok
