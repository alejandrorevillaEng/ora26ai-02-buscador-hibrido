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

# F3 · organización física y operación (ADR-001)
enpdb() { consulta "ALTER SESSION SET CONTAINER = $PDB;
$1"; }
comprobar "tablespaces BRISA_DATOS, BRISA_IA y BRISA_IDX" \
  "$(enpdb "SELECT COUNT(*) FROM dba_tablespaces WHERE tablespace_name IN ('BRISA_DATOS','BRISA_IA','BRISA_IDX');")" "3"
comprobar "cuentas BRISA_OWNER, BRISA_APP y BRISA_OPS" \
  "$(enpdb "SELECT COUNT(*) FROM dba_users WHERE username IN ('BRISA_OWNER','BRISA_APP','BRISA_OPS');")" "3"
comprobar "BRISA_OWNER es solo de esquema (sin contraseña)" \
  "$(enpdb "SELECT authentication_type FROM dba_users WHERE username = 'BRISA_OWNER';")" "NONE"
comprobar "job de estadísticas activo" \
  "$(enpdb "SELECT enabled FROM dba_scheduler_jobs WHERE owner = 'BRISA_OPS' AND job_name = 'J_ESTADISTICAS';")" "TRUE"
comprobar "alertas de espacio en los 3 tablespaces" \
  "$(enpdb "SELECT COUNT(*) FROM dba_thresholds WHERE metrics_name = 'Tablespace Space Usage' AND object_name LIKE 'BRISA%';")" "3"
vp=$(consulta "SELECT CASE WHEN TO_NUMBER(value) > 0 THEN 'SI' ELSE 'NO' END FROM v\$parameter WHERE name = 'vector_memory_size';")
comprobar "Vector Pool configurado (VECTOR_MEMORY_SIZE > 0)" "$vp" "SI"

# F2 · modelo de datos (los recuentos se comprueban en la evidencia E02)
comprobar "modelo F2 de BRISA_OWNER (8 tablas)" \
  "$(enpdb "SELECT COUNT(*) FROM dba_tables WHERE owner = 'BRISA_OWNER' AND table_name IN ('PRODUCTOS','TALLAS_STOCK','SINONIMOS','CLIENTES','HISTORIAL_BUSQUEDAS','PRODUCTOS_VEC','PREGUNTAS_PRUEBA','PREGUNTAS_RELEVANTES');")" "8"

# F7 · seguridad (ADR-005)
comprobar "roles ROL_CLIENTE, ROL_CATALOGO y ROL_ANALISTA" "$(enpdb "SELECT COUNT(*) FROM dba_roles WHERE role IN ('ROL_CLIENTE','ROL_CATALOGO','ROL_ANALISTA');")" "3"
comprobar "9 usuarios de prueba (3 por actor)" "$(enpdb "SELECT COUNT(*) FROM dba_role_privs WHERE granted_role IN ('ROL_CLIENTE','ROL_CATALOGO','ROL_ANALISTA') AND REGEXP_LIKE(grantee, '^(CLIENTE|CATALOGO|ANALISTA)[1-3]$');")" "9"
comprobar "auditoría de DDL, privilegios y logons fallidos activa" "$(enpdb "SELECT COUNT(DISTINCT policy_name) FROM audit_unified_enabled_policies WHERE policy_name IN ('BRISA_DDL','BRISA_PRIVILEGIOS','ORA_LOGON_FAILURES');")" "3"
comprobar "purga de auditoría a 90 días programada" "$(enpdb "SELECT COUNT(*) FROM dba_audit_mgmt_cleanup_jobs WHERE job_name = 'BRISA_PURGA_AUDITORIA' AND job_status = 'ENABLED';")" "1"

# F8 · continuidad (ADR-006)
comprobar "base en ARCHIVELOG" "$(consulta "SELECT log_mode FROM v\$database;")" "ARCHIVELOG"
comprobar "FRA dentro del volumen" "$(consulta "SELECT value FROM v\$parameter WHERE name = 'db_recovery_file_dest';")" "/opt/oracle/oradata/fra"
comprobar "Flashback Database activado" "$(consulta "SELECT flashback_on FROM v\$database;")" "YES"

[ $fallos -eq 0 ] && echo "== Entorno OK" || echo "== $fallos comprobación(es) fallida(s)"
exit $((fallos > 0))
