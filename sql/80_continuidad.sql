-- sql/80_continuidad.sql: modo de archivado y área de recuperación del ADR-006 (en la CDB).
-- Se ejecuta como SYSDBA (desplegar.sh). Se puede repetir.
-- Qué corrige: la imagen de Free ya viene en ARCHIVELOG, pero sin FRA, así que los archivelogs iban
-- a $ORACLE_HOME/dbs/arch, que está DENTRO del contenedor y se pierde si se recrea. Con la FRA en
-- /opt/oracle/oradata/fra quedan en el volumen oraia-02-data, junto con los backups de RMAN.
WHENEVER SQLERROR EXIT FAILURE
SET SERVEROUTPUT ON FEEDBACK OFF

-- 20G: con 10G la FRA se llenó y la instancia no arrancaba (ORA-19809, 2026-12-10; runbook, escenario 6)
ALTER SYSTEM SET db_recovery_file_dest_size = 20G SCOPE = BOTH;
ALTER SYSTEM SET db_recovery_file_dest = '/opt/oracle/oradata/fra' SCOPE = BOTH;
-- Ventana de Flashback igual al RPO del caso (24 h = 1440 min)
ALTER SYSTEM SET db_flashback_retention_target = 1440 SCOPE = BOTH;

DECLARE
  v_modo VARCHAR2(20);
  v_fb   VARCHAR2(20);
BEGIN
  SELECT log_mode, flashback_on INTO v_modo, v_fb FROM v$database;
  IF v_modo <> 'ARCHIVELOG' THEN
    RAISE_APPLICATION_ERROR(-20001, 'La base no está en ARCHIVELOG: ver docs/runbook-recuperacion.md');
  END IF;
  IF v_fb = 'NO' THEN
    EXECUTE IMMEDIATE 'ALTER DATABASE FLASHBACK ON';
    DBMS_OUTPUT.PUT_LINE('Flashback Database activado (permite FLASHBACK PLUGGABLE DATABASE)');
  END IF;
  DBMS_OUTPUT.PUT_LINE('ARCHIVELOG con FRA en /opt/oracle/oradata/fra (20G)');
END;
/
-- Cambiar de log para que el siguiente archivelog ya caiga en la FRA
ALTER SYSTEM ARCHIVE LOG CURRENT;
EXIT
