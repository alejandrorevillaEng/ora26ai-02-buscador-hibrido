-- sql/00_pdb.sql: crea la PDB IAPDB si no existe, la abre y guarda su estado.
-- Se ejecuta como SYSDBA en CDB$ROOT. desplegar.sh define antes &IAADMIN_PWD (sale de config/.env).
-- Se puede repetir: si la PDB ya existe, solo se asegura de que está abierta.
WHENEVER SQLERROR EXIT FAILURE
SET SERVEROUTPUT ON FEEDBACK OFF VERIFY OFF

DECLARE
  n NUMBER;
BEGIN
  SELECT COUNT(*) INTO n FROM v$pdbs WHERE name = 'IAPDB';
  IF n = 0 THEN
    -- La CDB no tiene db_create_file_dest: hay que decir dónde van los ficheros de la PDB
    EXECUTE IMMEDIATE q'[CREATE PLUGGABLE DATABASE IAPDB
      ADMIN USER iaadmin IDENTIFIED BY "&IAADMIN_PWD"
      FILE_NAME_CONVERT = ('/opt/oracle/oradata/FREE/pdbseed/', '/opt/oracle/oradata/FREE/IAPDB/')]';
    DBMS_OUTPUT.PUT_LINE('IAPDB creada');
  ELSE
    DBMS_OUTPUT.PUT_LINE('IAPDB ya existía');
  END IF;

  SELECT COUNT(*) INTO n FROM v$pdbs WHERE name = 'IAPDB' AND open_mode = 'READ WRITE';
  IF n = 0 THEN
    EXECUTE IMMEDIATE 'ALTER PLUGGABLE DATABASE IAPDB OPEN';
    DBMS_OUTPUT.PUT_LINE('IAPDB abierta');
  END IF;

  EXECUTE IMMEDIATE 'ALTER PLUGGABLE DATABASE IAPDB SAVE STATE';
  DBMS_OUTPUT.PUT_LINE('IAPDB: estado guardado (se abre sola al reiniciar)');
END;
/
EXIT
