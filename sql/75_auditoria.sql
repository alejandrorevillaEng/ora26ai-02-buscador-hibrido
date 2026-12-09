-- sql/75_auditoria.sql: auditoría unificada y su retención de 90 días (ADR-005), dentro de IAPDB.
-- No depende de F2. La auditoría del SELECT sobre el historial va en 72_permisos.sql.
-- Se puede repetir.
WHENEVER SQLERROR EXIT FAILURE
SET FEEDBACK OFF
ALTER SESSION SET CONTAINER = IAPDB;
-- SERVEROUTPUT después del cambio de contenedor: si va antes, no se ven los mensajes
SET SERVEROUTPUT ON

DECLARE
  n NUMBER;
  PROCEDURE politica(p_nombre VARCHAR2, p_definicion VARCHAR2) IS
    c NUMBER;
  BEGIN
    SELECT COUNT(*) INTO c FROM audit_unified_policies WHERE policy_name = p_nombre;
    IF c = 0 THEN
      EXECUTE IMMEDIATE 'CREATE AUDIT POLICY ' || p_nombre || ' ' || p_definicion;
      DBMS_OUTPUT.PUT_LINE(p_nombre || ' creada');
    END IF;
  END;
BEGIN
  -- DDL sobre el esquema de la solución
  politica('BRISA_DDL',
    'ACTIONS CREATE TABLE, ALTER TABLE, DROP TABLE, TRUNCATE TABLE, CREATE INDEX, ALTER INDEX, DROP INDEX,
             CREATE VIEW, DROP VIEW, CREATE PROCEDURE, DROP PROCEDURE
     WHEN ''SYS_CONTEXT(''''USERENV'''', ''''CURRENT_SCHEMA'''') = ''''BRISA_OWNER'''''' EVALUATE PER STATEMENT');
  -- Cambios de privilegios y de roles
  politica('BRISA_PRIVILEGIOS', 'ACTIONS GRANT, REVOKE, CREATE ROLE, DROP ROLE, ALTER USER, CREATE USER, DROP USER');

  EXECUTE IMMEDIATE 'AUDIT POLICY brisa_ddl';
  EXECUTE IMMEDIATE 'AUDIT POLICY brisa_privilegios';
  -- Inicios de sesión fallidos: política predefinida de Oracle, solo los no correctos
  EXECUTE IMMEDIATE 'AUDIT POLICY ora_logon_failures WHENEVER NOT SUCCESSFUL';

  -- Retención de 90 días: un job mueve cada día la marca de "archivado" a hace 90 días
  -- y el job de purga de DBMS_AUDIT_MGMT borra lo anterior a esa marca.
  SELECT COUNT(*) INTO n FROM dba_scheduler_jobs WHERE owner = 'SYS' AND job_name = 'J_MARCA_AUDITORIA_90D';
  IF n = 0 THEN
    DBMS_SCHEDULER.CREATE_JOB(
      job_name => 'SYS.J_MARCA_AUDITORIA_90D', job_type => 'PLSQL_BLOCK',
      job_action => 'BEGIN DBMS_AUDIT_MGMT.SET_LAST_ARCHIVE_TIMESTAMP(DBMS_AUDIT_MGMT.AUDIT_TRAIL_UNIFIED, SYSTIMESTAMP - INTERVAL ''90'' DAY); END;',
      repeat_interval => 'FREQ=DAILY;BYHOUR=1', enabled => TRUE, comments => 'ADR-005: retención de auditoría de 90 días');
    DBMS_OUTPUT.PUT_LINE('job J_MARCA_AUDITORIA_90D creado');
  END IF;
  DBMS_AUDIT_MGMT.SET_LAST_ARCHIVE_TIMESTAMP(DBMS_AUDIT_MGMT.AUDIT_TRAIL_UNIFIED, SYSTIMESTAMP - INTERVAL '90' DAY);

  SELECT COUNT(*) INTO n FROM dba_audit_mgmt_cleanup_jobs WHERE job_name = 'BRISA_PURGA_AUDITORIA';
  IF n = 0 THEN
    DBMS_AUDIT_MGMT.CREATE_PURGE_JOB(
      audit_trail_type           => DBMS_AUDIT_MGMT.AUDIT_TRAIL_UNIFIED,
      audit_trail_purge_interval => 24,
      audit_trail_purge_name     => 'BRISA_PURGA_AUDITORIA',
      use_last_arch_timestamp    => TRUE);
    DBMS_OUTPUT.PUT_LINE('job de purga BRISA_PURGA_AUDITORIA creado (cada 24 h)');
  END IF;
END;
/
EXIT
