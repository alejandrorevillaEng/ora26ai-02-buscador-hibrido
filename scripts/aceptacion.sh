#!/usr/bin/env bash
# scripts/aceptacion.sh: una línea PASS/FAIL por criterio de aceptación del caso (docs/caso.md).
#
# Contrato: cada criterio lo mide su propio script, tests/caN.sh (N = 1..6), que:
#   - se ejecuta desde la raíz del repositorio y puede usar scripts/config.sh;
#   - puede escribir lo que quiera (detalle de la medición);
#   - escribe en su ÚLTIMA línea solo el valor medido, con punto decimal (por ejemplo, 92.5);
#   - termina con código 0 si ha podido medir y con otro código si no.
# Si tests/caN.sh no existe todavía, el criterio sale como PEND (pendiente de su fase).
#
# Uso: bash scripts/aceptacion.sh
#      bash scripts/evidencia.sh aceptacion bash scripts/aceptacion.sh   -> como evidencia
# Código de salida: 0 solo si los 6 criterios dan PASS.
set -uo pipefail
source "$(dirname "$0")/config.sh"

#        id   descripción                                              operador umbral  unidad  fase (responsable)
CRITERIOS=(
  "CA1|Recall@10 en las 200 consultas|>=|90|%|F4 (B)"
  "CA2|Búsquedas sin resultados|<|5|%|F4 (B)"
  "CA3|p95 con 50 búsquedas a la vez|<|200|ms|F5-F6 (B+A)"
  "CA4|Productos sin stock o sin la talla pedida (50 consultas con filtro)|==|0|filas|F4-F6 (B+A)"
  "CA5|RTO tras perder el índice vectorial|<=|60|min|F8 (A)"
  "CA6|Mejora de recall de la híbrida frente a la léxica en erratas y sinónimos|>=|20|puntos|F4 (B)"
)
# CA5 también exige que el recall tras restaurar sea igual (±1 %): tests/ca5.sh debe fallar (código != 0) si no lo es.

cumple() {  # cumple <valor> <operador> <umbral>
  awk -v v="$1" -v op="$2" -v u="$3" 'BEGIN {
    if (op == ">=") r = (v >= u); else if (op == "<") r = (v < u);
    else if (op == "<=") r = (v <= u); else if (op == "==") r = (v == u); else r = 0;
    exit !r }'
}

echo "== Requisito previo: entorno (scripts/verificar.sh)"
if bash scripts/verificar.sh > /tmp/aceptacion_verificar.txt 2>&1; then
  echo "PASS  entorno ($(grep -c '^PASS' /tmp/aceptacion_verificar.txt) comprobaciones)"
else
  grep '^FAIL' /tmp/aceptacion_verificar.txt
  echo "FAIL  entorno: arregla verificar.sh antes de medir los criterios"; exit 1
fi

echo; echo "== Criterios de aceptación"
pass=0; fail=0; pend=0
for c in "${CRITERIOS[@]}"; do
  IFS='|' read -r id desc op umbral unidad fase <<< "$c"
  script="tests/$(echo "$id" | tr 'A-Z' 'a-z').sh"
  objetivo="$op $umbral $unidad"
  if [ ! -f "$script" ]; then
    printf "PEND  %s · %s · objetivo %s · falta %s (%s)\n" "$id" "$desc" "$objetivo" "$script" "$fase"
    pend=$((pend + 1)); continue
  fi
  salida=$(bash "$script" 2>&1); codigo=$?
  valor=$(printf '%s\n' "$salida" | tail -n 1 | tr -d '[:space:]')
  if [ $codigo -eq 0 ] && [[ "$valor" =~ ^-?[0-9]+(\.[0-9]+)?$ ]] && cumple "$valor" "$op" "$umbral"; then
    printf "PASS  %s · %s · %s %s (objetivo %s)\n" "$id" "$desc" "$valor" "$unidad" "$objetivo"
    pass=$((pass + 1))
  else
    printf "FAIL  %s · %s · medido '%s' (objetivo %s, código %s)\n" "$id" "$desc" "$valor" "$objetivo" "$codigo"
    printf '%s\n' "$salida" | tail -n 6 | sed 's/^/      | /'
    fail=$((fail + 1))
  fi
done

echo; echo "== Resultado: $pass PASS · $fail FAIL · $pend PENDIENTES de 6"
[ $pass -eq 6 ]
