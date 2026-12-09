-- sql/70_roles.sql: roles por actor y usuarios de prueba del ADR-005, dentro de IAPDB.
-- desplegar.sh define antes &PRUEBAS_PWD (sale de config/.env): la comparten los 9 usuarios de prueba.
-- Se puede repetir. No depende de las tablas de F2: los permisos sobre objetos van en 72_permisos.sql.
--   ROL_CLIENTE:  buscar (EXECUTE sobre el procedimiento de búsqueda). Nada de SELECT directo.
--   ROL_CATALOGO: mantener productos, tallas, stock y sinónimos. Nada sobre el historial.
--   ROL_ANALISTA: leer la vista de agregados. Nada sobre la tabla del historial.
WHENEVER SQLERROR EXIT FAILURE
SET FEEDBACK OFF VERIFY OFF
ALTER SESSION SET CONTAINER = IAPDB;
-- SERVEROUTPUT después del cambio de contenedor: si va antes, no se ven los mensajes
SET SERVEROUTPUT ON

DECLARE
  n NUMBER;
  TYPE t_lista IS TABLE OF VARCHAR2(30);
  roles   t_lista := t_lista('ROL_CLIENTE', 'ROL_CATALOGO', 'ROL_ANALISTA');
  prefijo t_lista := t_lista('CLIENTE',     'CATALOGO',     'ANALISTA');
  usuario VARCHAR2(30);
BEGIN
  FOR i IN 1 .. roles.COUNT LOOP
    SELECT COUNT(*) INTO n FROM dba_roles WHERE role = roles(i);
    IF n = 0 THEN
      EXECUTE IMMEDIATE 'CREATE ROLE ' || roles(i);
      DBMS_OUTPUT.PUT_LINE(roles(i) || ' creado');
    END IF;
    -- 3 usuarios de prueba por actor: CLIENTE1..3, CATALOGO1..3, ANALISTA1..3
    FOR j IN 1 .. 3 LOOP
      usuario := prefijo(i) || j;
      SELECT COUNT(*) INTO n FROM dba_users WHERE username = usuario;
      IF n = 0 THEN
        EXECUTE IMMEDIATE 'CREATE USER ' || usuario || ' IDENTIFIED BY "&PRUEBAS_PWD" QUOTA 0 ON brisa_datos';
        DBMS_OUTPUT.PUT_LINE(usuario || ' creado');
      ELSE
        EXECUTE IMMEDIATE 'ALTER USER ' || usuario || ' IDENTIFIED BY "&PRUEBAS_PWD"';
      END IF;
      EXECUTE IMMEDIATE 'GRANT CREATE SESSION TO ' || usuario;
      EXECUTE IMMEDIATE 'GRANT ' || roles(i) || ' TO ' || usuario;
    END LOOP;
  END LOOP;
  -- La aplicación del buscador actúa como cliente web (ADR-001)
  EXECUTE IMMEDIATE 'GRANT ROL_CLIENTE TO brisa_app';
END;
/
EXIT
