#!/usr/bin/env bash
set -euo pipefail
source "$(dirname "$0")/../scripts/config.sh"
PYTHON=${PYTHON:-$HOME/.venv-abd/bin/python}
"$PYTHON" datos/evaluar_ca6.py --usuario sys --variable-password ORACLE_PWD | tee /tmp/ca6_f4.txt
sed -n 's/^mejora_puntos=//p' /tmp/ca6_f4.txt
