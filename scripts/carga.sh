#!/usr/bin/env bash
# scripts/carga.sh: prueba de concurrencia del ADR-004 (F6). Envuelve scripts/carga.py.
# Necesita python3 con oracledb (por defecto, el entorno ~/.venv-abd; se puede cambiar con PYTHON=...)
# y config/.env con ORACLE_PWD, PRUEBAS_PWD y BRISA_APP_PWD.
# Ejemplos:
#   bash scripts/carga.sh --modo provisional --sesiones 1,10,25,50,75 --segundos 15    # punto de rotura
#   bash scripts/carga.sh --modo provisional --sesiones 50 --segundos 30 --conflicto    # 50 + catálogo
#   bash scripts/carga.sh --modo buscar --sesiones 1,10,25,50,75 --segundos 15          # con BUSCAR_HIBRIDA
#   bash tests/ca3.sh y bash tests/ca4.sh                                               # CA3 y CA4
set -euo pipefail
source "$(dirname "$0")/config.sh"
set -a; source config/.env; set +a
export PUERTO
PYTHON=${PYTHON:-$HOME/.venv-abd/bin/python}
"$PYTHON" -c "import oracledb" 2>/dev/null || {
  echo "Falta oracledb: python3 -m venv ~/.venv-abd && ~/.venv-abd/bin/pip install oracledb" >&2; exit 1; }
exec "$PYTHON" scripts/carga.py "$@"
