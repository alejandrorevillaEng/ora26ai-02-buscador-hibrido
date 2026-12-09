#!/usr/bin/env bash
# tests/acceso.sh: 20 pruebas de acceso del ADR-005 (10 permitidas y 10 denegadas), cada una
# ejecutada con la cuenta del actor, más una demostración de Data Redaction y el rastro que deja
# la auditoría unificada. Necesita los datos de F2 cargados y config/.env con PRUEBAS_PWD,
# BRISA_APP_PWD y BRISA_OPS_PWD.
# Uso: bash tests/acceso.sh
#      bash scripts/evidencia.sh F7-acceso bash tests/acceso.sh   -> evidencia E07
# Código de salida: 0 si las 20 pruebas dan el resultado esperado.
set -uo pipefail
source "$(dirname "$0")/../scripts/config.sh"
: "${PRUEBAS_PWD:?Falta PRUEBAS_PWD en config/.env}"

clave() {  # contraseña de cada cuenta (nunca se escribe en la salida)
  case "$1" in
    BRISA_APP) echo "$BRISA_APP_PWD" ;; BRISA_OPS) echo "$BRISA_OPS_PWD" ;;
    BRISA_OWNER) echo "cualquiera" ;;  # cuenta sin contraseña: tiene que fallar siempre
    *) echo "$PRUEBAS_PWD" ;;
  esac
}
como() {  # como <usuario> <sql>: ejecuta el SQL con esa cuenta y devuelve la salida
  printf 'SET HEADING OFF FEEDBACK ON PAGESIZE 0 LINESIZE 200\nWHENEVER SQLERROR EXIT 1\nCONNECT %s/"%s"@//localhost:1521/%s\n%s\nROLLBACK;\nEXIT\n' \
    "$1" "$(clave "$1")" "$SERVICIO" "$2" | docker exec -i -e NLS_LANG=AMERICAN_AMERICA.AL32UTF8 "$CONT" sqlplus -s -L /nolog 2>&1
}

#    n | actor       | qué se prueba                                       | esperado | SQL
PRUEBAS=(
  "1|CATALOGO1|el catálogo lee productos|OK|SELECT COUNT(*) FROM brisa_owner.productos;"
  "2|CATALOGO1|el catálogo cambia el stock de una talla|OK|UPDATE brisa_owner.tallas_stock SET stock = stock WHERE producto_id = 1 AND talla = 'M';"
  "3|CATALOGO2|el catálogo da de alta un sinónimo|OK|INSERT INTO brisa_owner.sinonimos (termino, equivalencias) VALUES ('prueba acceso', 'camiseta');"
  "4|CATALOGO3|el catálogo mantiene la tabla de vectores|OK|SELECT COUNT(*) FROM brisa_owner.productos_vec;"
  "5|ANALISTA1|el analista lee la vista de agregados|OK|SELECT COUNT(*) FROM brisa_owner.v_busquedas_agregadas;"
  "6|ANALISTA2|el analista ve qué búsquedas fallan|OK|SELECT busqueda, veces_sin_resultados FROM brisa_owner.v_busquedas_agregadas ORDER BY veces_sin_resultados DESC FETCH FIRST 3 ROWS ONLY;"
  "7|CLIENTE1|el cliente web puede conectarse|OK|SELECT USER FROM dual;"
  "8|BRISA_APP|la aplicación puede conectarse con el rol de cliente|OK|SELECT role FROM session_roles;"
  "9|BRISA_OPS|operación consulta los jobs de mantenimiento|OK|SELECT job_name, enabled FROM dba_scheduler_jobs WHERE owner = 'BRISA_OPS';"
  "10|BRISA_OPS|operación ejecuta la purga del historial (6 meses)|OK|EXEC brisa_owner.purgar_historial"
  "11|ANALISTA1|el analista NO lee el historial identificado|DENEGADO|SELECT cliente_id, texto_busqueda FROM brisa_owner.historial_busquedas FETCH FIRST 1 ROWS ONLY;"
  "12|ANALISTA3|el analista NO lee los clientes|DENEGADO|SELECT nombre, email FROM brisa_owner.clientes FETCH FIRST 1 ROWS ONLY;"
  "13|ANALISTA2|el analista NO modifica productos|DENEGADO|UPDATE brisa_owner.productos SET precio = precio WHERE producto_id = 1;"
  "14|CATALOGO1|el catálogo NO lee el historial|DENEGADO|SELECT COUNT(*) FROM brisa_owner.historial_busquedas;"
  "15|CATALOGO3|el catálogo NO borra el historial|DENEGADO|DELETE FROM brisa_owner.historial_busquedas;"
  "16|CATALOGO2|el catálogo NO borra tablas|DENEGADO|DROP TABLE brisa_owner.sinonimos;"
  "17|CLIENTE1|el cliente NO lee las tablas directamente|DENEGADO|SELECT COUNT(*) FROM brisa_owner.productos;"
  "18|CLIENTE2|el cliente NO lee el historial de otros|DENEGADO|SELECT * FROM brisa_owner.historial_busquedas FETCH FIRST 1 ROWS ONLY;"
  "19|BRISA_APP|la aplicación NO lee el historial|DENEGADO|SELECT COUNT(*) FROM brisa_owner.historial_busquedas;"
  "20|BRISA_OWNER|nadie inicia sesión como dueño de los objetos|DENEGADO|SELECT USER FROM dual;"
)

echo "== 1. Pruebas de acceso (10 permitidas y 10 denegadas)"
ok=0; mal=0
for p in "${PRUEBAS[@]}"; do
  IFS='|' read -r n actor desc esperado sql <<< "$p"
  salida=$(como "$actor" "$sql")
  error=$(grep -o -m1 -E 'ORA-[0-9]{5}' <<< "$salida" || true)
  if [ -z "$error" ]; then obtenido=OK; detalle=$(grep -v -E '^\s*$|Connected|Rollback|PL/SQL procedure' <<< "$salida" | head -1 | tr -s ' \t' ' ')
  else obtenido=DENEGADO; detalle=$error; fi
  if [ "$obtenido" = "$esperado" ]; then r=PASS; ok=$((ok + 1)); else r=FAIL; mal=$((mal + 1)); fi
  printf "%s  %2s · %-11s · %-52s · esperado %-8s · %s\n" "$r" "$n" "$actor" "$desc" "$esperado" "${detalle:-sin filas}"
done

echo; echo "== 2. Data Redaction: aunque alguien recibiera un SELECT por error, no vería quién buscó"
printf 'ALTER SESSION SET CONTAINER = %s;\nGRANT SELECT ON brisa_owner.historial_busquedas TO catalogo1;\nEXIT\n' "$PDB" | sysdba >/dev/null
como CATALOGO1 "SELECT 'busqueda ' || busqueda_id AS fila, cliente_id, texto_busqueda FROM brisa_owner.historial_busquedas ORDER BY busqueda_id FETCH FIRST 3 ROWS ONLY;" | grep -v -E '^\s*$|Connected|Rollback|rows selected'
printf 'ALTER SESSION SET CONTAINER = %s;\nREVOKE SELECT ON brisa_owner.historial_busquedas FROM catalogo1;\nEXIT\n' "$PDB" | sysdba >/dev/null
echo "(GRANT temporal a CATALOGO1 retirado. cliente_id real: 1, 2 y 3; con Redaction se ve 0)"

echo; echo "== 3. Rastro en UNIFIED_AUDIT_TRAIL de estas pruebas (últimos 15 min)"
sysdba <<SQL
SET LINESIZE 200 PAGESIZE 60 FEEDBACK OFF
ALTER SESSION SET CONTAINER = $PDB;
COLUMN usuario FORMAT A12
COLUMN accion FORMAT A8
COLUMN objeto FORMAT A20
COLUMN politica FORMAT A24
COLUMN codigo FORMAT 99999
PROMPT Accesos de los actores (sin SYS):
SELECT dbusername AS usuario, action_name AS accion, object_name AS objeto,
       CASE WHEN unified_audit_policies LIKE '%BRISA_LECTURA_HISTORIAL%' THEN 'BRISA_LECTURA_HISTORIAL'
            ELSE 'ORA_LOGON_FAILURES' END AS politica,
       return_code AS codigo, COUNT(*) AS veces
  FROM unified_audit_trail
 WHERE event_timestamp > SYSTIMESTAMP - INTERVAL '15' MINUTE AND dbusername <> 'SYS'
   AND (unified_audit_policies LIKE '%BRISA_LECTURA_HISTORIAL%' OR unified_audit_policies LIKE '%ORA_LOGON_FAILURES%')
 GROUP BY dbusername, action_name, object_name, return_code,
          CASE WHEN unified_audit_policies LIKE '%BRISA_LECTURA_HISTORIAL%' THEN 'BRISA_LECTURA_HISTORIAL' ELSE 'ORA_LOGON_FAILURES' END
 ORDER BY 1, 5;
PROMPT
PROMPT Resumen de lo registrado para SYS (despliegue y demostración de Redaction):
COLUMN accion FORMAT A14
SELECT action_name AS accion,
       CASE WHEN unified_audit_policies LIKE '%BRISA_DDL%' THEN 'BRISA_DDL'
            WHEN unified_audit_policies LIKE '%BRISA_PRIVILEGIOS%' THEN 'BRISA_PRIVILEGIOS'
            ELSE 'BRISA_LECTURA_HISTORIAL' END AS politica, COUNT(*) AS veces
  FROM unified_audit_trail
 WHERE event_timestamp > SYSTIMESTAMP - INTERVAL '15' MINUTE AND dbusername = 'SYS'
   AND unified_audit_policies LIKE '%BRISA%'
 GROUP BY action_name,
          CASE WHEN unified_audit_policies LIKE '%BRISA_DDL%' THEN 'BRISA_DDL'
               WHEN unified_audit_policies LIKE '%BRISA_PRIVILEGIOS%' THEN 'BRISA_PRIVILEGIOS'
               ELSE 'BRISA_LECTURA_HISTORIAL' END
 ORDER BY 2, 1;
EXIT
SQL
echo "(código 0 = permitido; 2004 = acceso denegado y registrado; 1017 = inicio de sesión rechazado."
echo " Leer la vista de agregados queda registrado como SELECT sobre HISTORIAL_BUSQUEDAS, la tabla de debajo.)"

echo; echo "== Resultado: $ok PASS · $mal FAIL de 20"
[ $mal -eq 0 ]
