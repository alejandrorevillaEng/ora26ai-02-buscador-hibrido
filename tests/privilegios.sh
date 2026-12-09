#!/usr/bin/env bash
# tests/privilegios.sh: comprueba el mínimo privilegio del ADR-005 con DBMS_PRIVILEGE_CAPTURE.
# Captura los privilegios que usan BRISA_APP y un usuario de cada actor mientras hacen su trabajo
# normal (buscar, mantener el catálogo y consultar agregados) y lista los usados y los no usados.
# Termina con el espacio que ocupa la auditoría unificada. Necesita F2, F4 y F7 desplegados.
# Uso: bash tests/privilegios.sh
#      bash scripts/evidencia.sh F7-privilegios bash tests/privilegios.sh
set -uo pipefail
source "$(dirname "$0")/../scripts/config.sh"
: "${PRUEBAS_PWD:?Falta PRUEBAS_PWD en config/.env}"

como() {  # como <usuario> <clave> <sql>
  printf 'SET HEADING OFF FEEDBACK OFF PAGESIZE 0 LINESIZE 200\nCONNECT %s/"%s"@//localhost:1521/%s\n%s\nROLLBACK;\nEXIT\n' \
    "$1" "$2" "$SERVICIO" "$3" | docker exec -i -e NLS_LANG=AMERICAN_AMERICA.AL32UTF8 "$CONT" sqlplus -s -L /nolog 2>&1
}
VECTOR="[$(printf '0.05,%.0s' $(seq 383))0.05]"   # vector de consulta fijo: solo importa que se ejecute

echo "== 1. Captura de privilegios BRISA_MINIMO (contexto: BRISA_APP, CATALOGO1 y ANALISTA1)"
sysdba <<'SQL'
SET FEEDBACK OFF
ALTER SESSION SET CONTAINER = IAPDB;
SET SERVEROUTPUT ON
BEGIN
  BEGIN DBMS_PRIVILEGE_CAPTURE.DISABLE_CAPTURE('BRISA_MINIMO'); EXCEPTION WHEN OTHERS THEN NULL; END;
  BEGIN DBMS_PRIVILEGE_CAPTURE.DROP_CAPTURE('BRISA_MINIMO'); EXCEPTION WHEN OTHERS THEN NULL; END;
  DBMS_PRIVILEGE_CAPTURE.CREATE_CAPTURE(
    name      => 'BRISA_MINIMO',
    type      => DBMS_PRIVILEGE_CAPTURE.G_CONTEXT,
    condition => q'[SYS_CONTEXT('USERENV','SESSION_USER') IN ('BRISA_APP','CATALOGO1','ANALISTA1')]');
  DBMS_PRIVILEGE_CAPTURE.ENABLE_CAPTURE('BRISA_MINIMO');
  DBMS_OUTPUT.PUT_LINE('captura activada');
END;
/
EXIT
SQL

echo "== 2. Trabajo normal de cada actor"
echo "-- BRISA_APP busca (BUSCAR_HIBRIDA con talla M):"
como BRISA_APP "$BRISA_APP_PWD" "VARIABLE c REFCURSOR
EXEC :c := brisa_owner.buscador_api.buscar_hibrida('vestido rojo de fiesta', 'M', TO_VECTOR('$VECTOR', 384, FLOAT32))
PRINT c" | grep -c "^ *[0-9]" | sed 's/$/ resultados devueltos/'
echo "-- CATALOGO1 consulta y cambia stock y precio (se deshace):"
como CATALOGO1 "$PRUEBAS_PWD" "SELECT COUNT(*) FROM brisa_owner.productos;
UPDATE brisa_owner.tallas_stock SET stock = stock WHERE producto_id = 1;
UPDATE brisa_owner.productos SET precio = precio WHERE producto_id = 1;
SELECT COUNT(*) FROM brisa_owner.sinonimos;" | xargs
echo "-- ANALISTA1 consulta la vista de agregados:"
como ANALISTA1 "$PRUEBAS_PWD" "SELECT COUNT(*) FROM brisa_owner.v_busquedas_agregadas;" | xargs

echo "== 3. Resultado de la captura"
sysdba <<'SQL'
SET FEEDBACK OFF LINESIZE 200 PAGESIZE 100
ALTER SESSION SET CONTAINER = IAPDB;
EXEC DBMS_PRIVILEGE_CAPTURE.DISABLE_CAPTURE('BRISA_MINIMO')
EXEC DBMS_PRIVILEGE_CAPTURE.GENERATE_RESULT('BRISA_MINIMO')
COLUMN usuario FORMAT A10
COLUMN privilegio FORMAT A26
COLUMN objeto FORMAT A36
COLUMN via FORMAT A14
PROMPT -- Privilegios USADOS (lo que cada actor necesita de verdad)
SELECT DISTINCT username AS usuario, NVL(obj_priv, sys_priv) AS privilegio,
       NVL2(object_name, object_owner || '.' || object_name, '-') AS objeto,
       NVL(used_role, '(directo)') AS via
  FROM dba_used_privs WHERE capture = 'BRISA_MINIMO'
   AND NVL(object_owner, 'BRISA_OWNER') = 'BRISA_OWNER' AND username <> 'PUBLIC'
 ORDER BY 1, 3, 2;
PROMPT -- Privilegios sobre BRISA_OWNER concedidos a sus roles y NO usados en la captura
PROMPT -- (los de ROL_CATALOGO son las altas y bajas de productos, sinónimos y vectores que ADR-005 justifica;
PROMPT --  esta carga corta solo consulta y cambia stock y precio. ROL_CLIENTE y ROL_ANALISTA no deben salir aquí)
SELECT DISTINCT rol AS via, privilegio, objeto FROM (
  SELECT grantee AS rol, privilege AS privilegio, owner || '.' || table_name AS objeto
    FROM dba_tab_privs WHERE owner = 'BRISA_OWNER' AND grantee IN ('ROL_CLIENTE','ROL_CATALOGO','ROL_ANALISTA')
  MINUS
  SELECT used_role, obj_priv, object_owner || '.' || object_name
    FROM dba_used_privs WHERE capture = 'BRISA_MINIMO' AND obj_priv IS NOT NULL)
 ORDER BY 1, 3, 2;
PROMPT -- Espacio de la auditoría unificada (retención de 90 días)
SELECT ROUND(SUM(bytes) / 1048576, 1) || ' MB en ' || COUNT(*) || ' segmentos de AUDSYS' AS espacio
  FROM dba_segments WHERE owner = 'AUDSYS';
SELECT COUNT(*) || ' registros de auditoría; el más antiguo: ' || TO_CHAR(MIN(event_timestamp), 'YYYY-MM-DD') AS rastro
  FROM unified_audit_trail;
EXIT
SQL
