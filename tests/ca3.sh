#!/usr/bin/env bash
# tests/ca3.sh: CA3 · p95 < 200 ms con 50 búsquedas a la vez (ADR-004, F6).
# 50 clientes buscan a la vez y sin pausa durante 30 s; la última línea es el p95 en ms.
# Comparten un pool de 4 conexiones de BRISA_APP, como el servidor de la web: con 2 CPU, 50 sesiones
# activas se quitan la CPU unas a otras. La latencia INCLUYE la espera de una conexión libre (ADR-004).
# El coste del embedding de la consulta (cliente Python) se informa aparte en la salida.
set -euo pipefail
cd "$(dirname "$0")/.."
bash scripts/carga.sh --modo buscar --sesiones 50 --segundos 30 --conexiones 4
