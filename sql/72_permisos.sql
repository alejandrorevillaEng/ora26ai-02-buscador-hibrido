-- sql/72_permisos.sql: permisos sobre objetos, Data Redaction, vista de agregados, auditoría del
-- historial y purga a 6 meses (ADR-005). Dentro de IAPDB, como SYSDBA.
-- Depende de los objetos de F2 (modelo) y F4 (paquete de búsqueda): cada bloque comprueba que
-- su objeto existe y, si no, escribe "PEND" y sigue. Se puede repetir.
-- Nombres que se esperan de F2/F4 (si cambian en sql/20_modelo.sql, se ajustan aquí):
--   PRODUCTOS, TALLAS_STOCK, SINONIMOS, PRODUCTOS_VEC, HISTORIAL_BUSQUEDAS(cliente_id, texto_busqueda,
--   fecha_busqueda, sin_resultados) de sql/20_modelo.sql (F2) y el paquete BUSCADOR_API (sql/40_busqueda.sql, F4).
WHENEVER SQLERROR EXIT FAILURE
SET FEEDBACK OFF
ALTER SESSION SET CONTAINER = IAPDB;
-- SERVEROUTPUT después del cambio de contenedor: si va antes, no se ven los mensajes
SET SERVEROUTPUT ON

DECLARE
  n NUMBER;
  FUNCTION existe(p_objeto VARCHAR2) RETURN BOOLEAN IS
    n NUMBER;
  BEGIN
    SELECT COUNT(*) INTO n FROM dba_objects
     WHERE owner = 'BRISA_OWNER' AND object_name = p_objeto AND object_type IN ('TABLE', 'VIEW', 'PROCEDURE', 'PACKAGE');
    RETURN n > 0;
  END;
  PROCEDURE dar(p_priv VARCHAR2, p_objeto VARCHAR2, p_rol VARCHAR2) IS
  BEGIN
    IF existe(p_objeto) THEN
      EXECUTE IMMEDIATE 'GRANT ' || p_priv || ' ON brisa_owner.' || p_objeto || ' TO ' || p_rol;
      DBMS_OUTPUT.PUT_LINE('OK    ' || p_rol || ': ' || p_priv || ' ON ' || p_objeto);
    ELSE
      DBMS_OUTPUT.PUT_LINE('PEND  ' || p_rol || ': falta ' || p_objeto);
    END IF;
  END;
  PROCEDURE ejecutar(p_que VARCHAR2, p_sql VARCHAR2) IS
  BEGIN
    EXECUTE IMMEDIATE p_sql;
    DBMS_OUTPUT.PUT_LINE('OK    ' || p_que);
  END;
BEGIN
  -- 1. Permisos mínimos por actor
  dar('EXECUTE', 'BUSCADOR_API', 'ROL_CLIENTE');   -- BRISA_APP lo recibe por ROL_CLIENTE
  FOR t IN (SELECT COLUMN_VALUE AS tabla FROM TABLE(sys.odcivarchar2list('PRODUCTOS', 'TALLAS_STOCK', 'SINONIMOS', 'PRODUCTOS_VEC'))) LOOP
    dar('SELECT, INSERT, UPDATE, DELETE', t.tabla, 'ROL_CATALOGO');
  END LOOP;

  IF NOT existe('HISTORIAL_BUSQUEDAS') THEN
    DBMS_OUTPUT.PUT_LINE('PEND  vista de agregados, Redaction, auditoría del historial y purga: falta HISTORIAL_BUSQUEDAS (F2)');
    RETURN;
  END IF;

  -- 2. Vista de agregados para el analista: sin cliente_id, solo búsqueda normalizada, día y recuentos
  ejecutar('vista V_BUSQUEDAS_AGREGADAS',
    'CREATE OR REPLACE VIEW brisa_owner.v_busquedas_agregadas AS
       SELECT LOWER(TRIM(texto_busqueda)) AS busqueda, TRUNC(fecha_busqueda) AS dia,
              COUNT(*) AS veces, SUM(CASE WHEN sin_resultados = ''S'' THEN 1 ELSE 0 END) AS veces_sin_resultados
         FROM brisa_owner.historial_busquedas
        GROUP BY LOWER(TRIM(texto_busqueda)), TRUNC(fecha_busqueda)');
  dar('SELECT', 'V_BUSQUEDAS_AGREGADAS', 'ROL_ANALISTA');

  -- 3. Data Redaction (FULL) sobre cliente_id para todo el que no sea operación (SYS está exento siempre)
  SELECT COUNT(*) INTO n FROM redaction_policies WHERE object_owner = 'BRISA_OWNER' AND policy_name = 'RED_HISTORIAL_CLIENTE';
  IF n = 0 THEN
    DBMS_REDACT.ADD_POLICY(
      object_schema => 'BRISA_OWNER', object_name => 'HISTORIAL_BUSQUEDAS',
      policy_name   => 'RED_HISTORIAL_CLIENTE', column_name => 'CLIENTE_ID',
      function_type => DBMS_REDACT.FULL,
      expression    => 'SYS_CONTEXT(''USERENV'',''SESSION_USER'') <> ''BRISA_OPS''');
    DBMS_OUTPUT.PUT_LINE('OK    Data Redaction sobre HISTORIAL_BUSQUEDAS.CLIENTE_ID');
  END IF;

  -- 4. Auditoría de cada SELECT sobre el historial (dato personal)
  SELECT COUNT(*) INTO n FROM audit_unified_policies WHERE policy_name = 'BRISA_LECTURA_HISTORIAL';
  IF n = 0 THEN
    EXECUTE IMMEDIATE 'CREATE AUDIT POLICY brisa_lectura_historial ACTIONS SELECT ON brisa_owner.historial_busquedas';
  END IF;
  ejecutar('auditoría BRISA_LECTURA_HISTORIAL activa', 'AUDIT POLICY brisa_lectura_historial');

  -- 5. Purga del historial a 6 meses (RGPD, minimización): procedimiento del dueño y job de operación
  ejecutar('procedimiento PURGAR_HISTORIAL',
    'CREATE OR REPLACE PROCEDURE brisa_owner.purgar_historial AS
     BEGIN
       DELETE FROM brisa_owner.historial_busquedas WHERE fecha_busqueda < ADD_MONTHS(SYSDATE, -6);
       COMMIT;
     END;');
  dar('EXECUTE', 'PURGAR_HISTORIAL', 'BRISA_OPS');
  SELECT COUNT(*) INTO n FROM dba_scheduler_jobs WHERE owner = 'BRISA_OPS' AND job_name = 'J_PURGA_HISTORIAL';
  IF n = 0 THEN
    DBMS_SCHEDULER.CREATE_JOB(
      job_name => 'BRISA_OPS.J_PURGA_HISTORIAL', job_type => 'STORED_PROCEDURE',
      job_action => 'BRISA_OWNER.PURGAR_HISTORIAL', repeat_interval => 'FREQ=DAILY;BYHOUR=2',
      enabled => TRUE, comments => 'ADR-005: historial de búsquedas, 6 meses');
    DBMS_OUTPUT.PUT_LINE('OK    job BRISA_OPS.J_PURGA_HISTORIAL (02:00)');
  END IF;
END;
/
EXIT
