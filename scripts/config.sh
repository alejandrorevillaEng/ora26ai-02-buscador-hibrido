#!/usr/bin/env bash
# scripts/config.sh: nombres del proyecto 02 y lectura de config/.env.
# Lo cargan los demás scripts con: source scripts/config.sh
CONT=${CONT:-oraia-02}
VOLUMEN=${VOLUMEN:-oraia-02-data}
PUERTO=${PUERTO:-1502}
PDB=${PDB:-IAPDB}
SERVICIO=${SERVICIO:-iapdb}
# Misma imagen que oralab-26ai, fijada por digest para que el entorno sea reproducible
IMAGEN=${IMAGEN:-container-registry.oracle.com/database/free@sha256:f988b0c04c4c386cd306a2a914c0d7a9702d83acc31b064a28ad8eb6278a8fba}

cd "$(dirname "${BASH_SOURCE[0]}")/.." || exit 2
[ -f config/.env ] || { echo "Falta config/.env: cp config/.env.example config/.env y rellénalo" >&2; exit 2; }
set -a; source config/.env; set +a
export CONT VOLUMEN PUERTO PDB SERVICIO IMAGEN
[[ "${ALUMNO:-}" =~ ^E[0-9]{3}$ ]] || { echo "Pon ALUMNO=E054 o E048 en config/.env" >&2; exit 2; }

# SQL*Plus como SYSDBA dentro del contenedor, sin contraseña (autenticación del SO)
sysdba() { docker exec -i -e NLS_LANG=AMERICAN_AMERICA.AL32UTF8 "$CONT" sqlplus -s -L / as sysdba; }
