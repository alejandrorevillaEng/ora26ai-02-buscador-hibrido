#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
python datos/evaluar.py --usuario brisa_app --variable-password BRISA_APP_PWD | tee /tmp/ca1_f4.txt
