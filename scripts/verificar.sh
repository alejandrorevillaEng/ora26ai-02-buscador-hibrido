#!/usr/bin/env bash
# scripts/verificar.sh: comprueba que el entorno del proyecto 02 está arriba.
#   - el contenedor está en marcha
#   - la PDB IAPDB está abierta en READ WRITE y con su estado guardado
#   - el servicio iapdb está registrado en el listener
#   - iaadmin conecta por el servicio
# Imprime PASS/FAIL por comprobación y sale con 1 si alguna falla.
# Uso: bash scripts/verificar.sh
set -uo pipefail
source "$(dirname "$0")/config.sh"
fallos=0
comprobar() {  # comprobar <descripción> <valor obtenido> <valor esperado>
  if [ "$2" = "$3" ]; then echo "PASS  $1 ($2)"; else echo "FAIL  $1 (obtenido: ${2:-nada}, esperado: $3)"; fallos=$((fallos + 1)); fi
}
consulta() { printf 'SET HEADING OFF FEEDBACK OFF PAGESIZE 0\n%s\nEXIT\n' "$1" | sysdba 2>/dev/null | tr -d '[:space:]'; }

comprobar "contenedor $CONT en marcha" "$(docker inspect -f '{{.State.Running}}' "$CONT" 2>/dev/null)" "true"
comprobar "PDB $PDB abierta"           "$(consulta "SELECT open_mode FROM v\$pdbs WHERE name = '$PDB';")" "READWRITE"
comprobar "PDB $PDB con estado guardado" "$(consulta "SELECT state FROM dba_pdb_saved_states WHERE con_name = '$PDB';")" "OPEN"

servicio=$(docker exec "$CONT" lsnrctl status 2>/dev/null | grep -c "Service \"$SERVICIO\"")
comprobar "servicio $SERVICIO en el listener" "$servicio" "1"

conecta=$(printf 'CONNECT iaadmin/"%s"@//localhost:1521/%s\nSET HEADING OFF FEEDBACK OFF PAGESIZE 0\nSELECT SYS_CONTEXT('"'"'USERENV'"'"','"'"'CON_NAME'"'"') FROM dual;\nEXIT\n' \
          "${IAADMIN_PWD:-}" "$SERVICIO" \
          | docker exec -i "$CONT" sqlplus -s -L /nolog 2>/dev/null | grep -m1 -o "$PDB")
comprobar "iaadmin conecta a $PDB por el servicio" "$conecta" "$PDB"

[ $fallos -eq 0 ] && echo "== Entorno OK" || echo "== $fallos comprobación(es) fallida(s)"
exit $((fallos > 0))
