#!/usr/bin/env bash
# tests/ca3.sh: CA3 · p95 < 200 ms con 50 búsquedas a la vez (ADR-004, F6).
# 50 sesiones de BRISA_APP llaman a BUSCAR_HIBRIDA sin pausa durante 30 s; la última línea es el p95 en ms.
# El coste del embedding de la consulta (cliente Python) se informa aparte en la salida.
set -euo pipefail
cd "$(dirname "$0")/.."
bash scripts/carga.sh --modo buscar --sesiones 50 --segundos 30
