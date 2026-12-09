#!/usr/bin/env bash
# scripts/salud.sh: resumen del estado del servicio (sql/salud.sql).
# Uso: bash scripts/salud.sh                  -> por pantalla
#      bash scripts/evidencia.sh F3-salud bash scripts/salud.sh   -> como evidencia
set -euo pipefail
source "$(dirname "$0")/config.sh"
sysdba < sql/salud.sql
