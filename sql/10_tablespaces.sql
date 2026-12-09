-- sql/10_tablespaces.sql: tablespaces del ADR-001, dentro de IAPDB.
-- Se ejecuta como SYSDBA (desplegar.sh). Se puede repetir: crea los que falten y, si ya existen,
-- les aplica el crecimiento y el máximo de esta versión. Los máximos suman 950 MB (< 1 GB del caso).
-- La CDB no tiene db_create_file_dest, así que cada datafile lleva su ruta.
WHENEVER SQLERROR EXIT FAILURE
SET FEEDBACK OFF
ALTER SESSION SET CONTAINER = IAPDB;
-- SERVEROUTPUT después del cambio de contenedor: si va antes, no se ven los mensajes
SET SERVEROUTPUT ON

DECLARE
  PROCEDURE crear(p_ts VARCHAR2, p_fichero VARCHAR2, p_inicial VARCHAR2, p_next VARCHAR2, p_max VARCHAR2) IS
    n NUMBER;
  BEGIN
    SELECT COUNT(*) INTO n FROM dba_tablespaces WHERE tablespace_name = p_ts;
    IF n = 0 THEN
      EXECUTE IMMEDIATE 'CREATE TABLESPACE ' || p_ts
        || ' DATAFILE ''/opt/oracle/oradata/FREE/IAPDB/' || p_fichero || ''' SIZE ' || p_inicial
        || ' AUTOEXTEND ON NEXT ' || p_next || ' MAXSIZE ' || p_max
        || ' EXTENT MANAGEMENT LOCAL SEGMENT SPACE MANAGEMENT AUTO';
      DBMS_OUTPUT.PUT_LINE(p_ts || ' creado (' || p_inicial || ', máx. ' || p_max || ')');
    ELSE
      EXECUTE IMMEDIATE 'ALTER DATABASE DATAFILE ''/opt/oracle/oradata/FREE/IAPDB/' || p_fichero
        || ''' AUTOEXTEND ON NEXT ' || p_next || ' MAXSIZE ' || p_max;
      DBMS_OUTPUT.PUT_LINE(p_ts || ' ya existía: máximo ajustado a ' || p_max);
    END IF;
  END;
BEGIN
  crear('BRISA_DATOS', 'brisa_datos01.dbf', '200M', '50M', '400M');  -- negocio e historial
  crear('BRISA_IA',    'brisa_ia01.dbf',    '200M', '50M', '400M');  -- vectores y Oracle Text
  crear('BRISA_IDX',   'brisa_idx01.dbf',   '100M', '25M', '150M');  -- índices B-tree
END;
/
EXIT
