-- sql/18_mantenimiento.sql: operación automática del ADR-001, dentro de IAPDB.
--   1) Job de estadísticas del esquema BRISA_OWNER, cada noche a las 03:00, propiedad de BRISA_OPS.
--   2) Alertas de espacio por tablespace: aviso al 80 % y crítico al 90 % (sobre el MAXSIZE).
-- La purga del historial (6 meses, ADR-005) se añade en F7, cuando exista la tabla.
-- Se puede repetir.
WHENEVER SQLERROR EXIT FAILURE
SET FEEDBACK OFF
ALTER SESSION SET CONTAINER = IAPDB;
-- SERVEROUTPUT después del cambio de contenedor: si va antes, no se ven los mensajes
SET SERVEROUTPUT ON

DECLARE
  n NUMBER;
BEGIN
  SELECT COUNT(*) INTO n FROM dba_scheduler_jobs WHERE owner = 'BRISA_OPS' AND job_name = 'J_ESTADISTICAS';
  IF n = 0 THEN
    DBMS_SCHEDULER.CREATE_JOB(
      job_name        => 'BRISA_OPS.J_ESTADISTICAS',
      job_type        => 'PLSQL_BLOCK',
      job_action      => q'[BEGIN DBMS_STATS.GATHER_SCHEMA_STATS(ownname => 'BRISA_OWNER', options => 'GATHER AUTO'); END;]',
      start_date      => SYSTIMESTAMP,
      repeat_interval => 'FREQ=DAILY; BYHOUR=3; BYMINUTE=0; BYSECOND=0',
      enabled         => TRUE,
      comments        => 'ADR-001: estadísticas del esquema del buscador cada noche');
    DBMS_OUTPUT.PUT_LINE('Job BRISA_OPS.J_ESTADISTICAS creado');
  ELSE
    DBMS_OUTPUT.PUT_LINE('Job BRISA_OPS.J_ESTADISTICAS ya existía');
  END IF;

  FOR t IN (SELECT tablespace_name FROM dba_tablespaces WHERE tablespace_name LIKE 'BRISA\_%' ESCAPE '\') LOOP
    DBMS_SERVER_ALERT.SET_THRESHOLD(
      metrics_id              => DBMS_SERVER_ALERT.TABLESPACE_PCT_FULL,
      warning_operator        => DBMS_SERVER_ALERT.OPERATOR_GE,
      warning_value           => '80',
      critical_operator       => DBMS_SERVER_ALERT.OPERATOR_GE,
      critical_value          => '90',
      observation_period      => 1,
      consecutive_occurrences => 1,
      instance_name           => NULL,
      object_type             => DBMS_SERVER_ALERT.OBJECT_TYPE_TABLESPACE,
      object_name             => t.tablespace_name);
    DBMS_OUTPUT.PUT_LINE('Alerta de espacio 80/90 % en ' || t.tablespace_name);
  END LOOP;
END;
/
EXIT
