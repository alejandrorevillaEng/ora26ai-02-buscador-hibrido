-- sql/15_cuentas.sql: cuentas del ADR-001, dentro de IAPDB.
-- desplegar.sh define antes &BRISA_APP_PWD y &BRISA_OPS_PWD (salen de config/.env).
-- Se puede repetir: crea lo que falte y vuelve a aplicar cuotas y privilegios.
--   BRISA_OWNER: dueña de los objetos. Cuenta solo de esquema (NO AUTHENTICATION): nadie puede
--                iniciar sesión con ella. Los scripts crean sus objetos como SYSDBA con
--                ALTER SESSION SET CURRENT_SCHEMA = BRISA_OWNER.
--   BRISA_APP:   la aplicación del buscador. Solo CREATE SESSION; los permisos sobre objetos
--                llegan en F7 con los roles por actor (ADR-005).
--   BRISA_OPS:   operación: diccionario, jobs de mantenimiento y estadísticas.
WHENEVER SQLERROR EXIT FAILURE
SET FEEDBACK OFF VERIFY OFF
ALTER SESSION SET CONTAINER = IAPDB;
-- SERVEROUTPUT después del cambio de contenedor: si va antes, no se ven los mensajes
SET SERVEROUTPUT ON

DECLARE
  FUNCTION existe(p_usuario VARCHAR2) RETURN BOOLEAN IS
    n NUMBER;
  BEGIN
    SELECT COUNT(*) INTO n FROM dba_users WHERE username = p_usuario;
    RETURN n > 0;
  END;
BEGIN
  IF NOT existe('BRISA_OWNER') THEN
    EXECUTE IMMEDIATE 'CREATE USER brisa_owner NO AUTHENTICATION DEFAULT TABLESPACE brisa_datos';
    DBMS_OUTPUT.PUT_LINE('BRISA_OWNER creada (solo esquema, sin contraseña)');
  END IF;
  IF NOT existe('BRISA_APP') THEN
    EXECUTE IMMEDIATE 'CREATE USER brisa_app IDENTIFIED BY "&BRISA_APP_PWD" DEFAULT TABLESPACE brisa_datos';
    DBMS_OUTPUT.PUT_LINE('BRISA_APP creada');
  ELSE
    EXECUTE IMMEDIATE 'ALTER USER brisa_app IDENTIFIED BY "&BRISA_APP_PWD"';
  END IF;
  IF NOT existe('BRISA_OPS') THEN
    EXECUTE IMMEDIATE 'CREATE USER brisa_ops IDENTIFIED BY "&BRISA_OPS_PWD" DEFAULT TABLESPACE brisa_datos';
    DBMS_OUTPUT.PUT_LINE('BRISA_OPS creada');
  ELSE
    EXECUTE IMMEDIATE 'ALTER USER brisa_ops IDENTIFIED BY "&BRISA_OPS_PWD"';
  END IF;
END;
/

-- Cuotas: solo el dueño ocupa espacio. La aplicación y la operación no crean segmentos.
ALTER USER brisa_owner QUOTA UNLIMITED ON brisa_datos;
ALTER USER brisa_owner QUOTA UNLIMITED ON brisa_ia;
ALTER USER brisa_owner QUOTA UNLIMITED ON brisa_idx;
ALTER USER brisa_app   QUOTA 0 ON brisa_datos;
ALTER USER brisa_ops   QUOTA 0 ON brisa_datos;

-- Dueño: lo justo para tener objetos (tablas, vistas, código e índices de Oracle Text).
GRANT CREATE TABLE, CREATE VIEW, CREATE SEQUENCE, CREATE PROCEDURE, CREATE TRIGGER, CREATE TYPE TO brisa_owner;
GRANT CTXAPP TO brisa_owner;
GRANT EXECUTE ON CTXSYS.CTX_DDL TO brisa_owner;

-- Aplicación: solo conectarse (los roles por actor llegan en F7).
GRANT CREATE SESSION TO brisa_app;

-- Operación: diccionario, jobs y estadísticas del esquema del dueño.
GRANT CREATE SESSION, SELECT_CATALOG_ROLE, CREATE JOB, ANALYZE ANY TO brisa_ops;

PROMPT Cuentas listas
EXIT
