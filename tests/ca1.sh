#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
${PYTHON:-python3} datos/evaluar.py --usuario brisa_app --variable-password BRISA_APP_PWD | tee /tmp/ca1_f4.txt
sed -n 's/^recall_at_10=//p' /tmp/ca1_f4.txt
