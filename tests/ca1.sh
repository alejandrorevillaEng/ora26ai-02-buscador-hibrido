#!/usr/bin/env bash
set -euo pipefail
source "$(dirname "$0")/../scripts/config.sh"
PYTHON=${PYTHON:-$HOME/.venv-abd/bin/python}
"$PYTHON" datos/evaluar.py --usuario brisa_app --variable-password BRISA_APP_PWD | tee /tmp/ca1_f4.txt
sed -n 's/^recall_at_10=//p' /tmp/ca1_f4.txt
