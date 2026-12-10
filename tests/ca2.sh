#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
${PYTHON:-python3} datos/evaluar.py --usuario brisa_app --variable-password BRISA_APP_PWD | tee /tmp/ca2_f4.txt
sed -n 's/^sin_resultados_pct=//p' /tmp/ca2_f4.txt
