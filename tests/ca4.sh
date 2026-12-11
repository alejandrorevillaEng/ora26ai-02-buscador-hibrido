#!/usr/bin/env bash
# tests/ca4.sh: CA4 · 0 productos sin stock o sin la talla pedida (ADR-004, F6).
# 50 sesiones buscan mientras el catálogo actualiza 2.000 productos en lotes de 200 y deja sin stock
# a la mitad. Cada búsqueda con talla se comprueba AS OF SCN. La última línea es el número de
# productos devueltos sin stock en la talla pedida. Al terminar, el catálogo queda como estaba.
set -euo pipefail
cd "$(dirname "$0")/.."
bash scripts/carga.sh --modo buscar --sesiones 50 --segundos 30 --conflicto --salida ca4
