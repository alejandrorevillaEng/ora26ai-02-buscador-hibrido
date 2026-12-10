#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
${PYTHON:-python3} datos/evaluar_ca6.py --usuario sys --variable-password ORACLE_PWD | tee /tmp/ca6_f4.txt
sed -n 's/^mejora_puntos=//p' /tmp/ca6_f4.txt
