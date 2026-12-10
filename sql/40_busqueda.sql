-- sql/40_busqueda.sql: consulta hibrida RRF de F4.
WHENEVER SQLERROR EXIT FAILURE
SET SERVEROUTPUT ON FEEDBACK OFF
ALTER SESSION SET CONTAINER = IAPDB;
ALTER SESSION SET CURRENT_SCHEMA = BRISA_OWNER;

DECLARE
  l_secuencias NUMBER;
BEGIN
  SELECT COUNT(*) INTO l_secuencias
  FROM dba_sequences
  WHERE sequence_owner = 'BRISA_OWNER'
    AND sequence_name = 'SEQ_HISTORIAL_BUSQUEDAS';
  IF l_secuencias = 0 THEN
    EXECUTE IMMEDIATE 'CREATE SEQUENCE seq_historial_busquedas START WITH 10001 INCREMENT BY 1 CACHE 100';
  END IF;
END;
/

CREATE OR REPLACE PACKAGE buscador_api AS
  FUNCTION buscar_hibrida(
    p_texto    IN VARCHAR2,
    p_talla    IN VARCHAR2,
    p_embedding IN VECTOR
  ) RETURN SYS_REFCURSOR;

  PROCEDURE registrar_busqueda(
    p_cliente_id IN NUMBER,
    p_texto      IN VARCHAR2,
    p_talla      IN VARCHAR2,
    p_resultados IN NUMBER
  );
END buscador_api;
/

CREATE OR REPLACE PACKAGE BODY buscador_api AS
  FUNCTION buscar_hibrida(
    p_texto     IN VARCHAR2,
    p_talla     IN VARCHAR2,
    p_embedding IN VECTOR
  ) RETURN SYS_REFCURSOR IS
    l_resultado SYS_REFCURSOR;
    l_texto_lexico VARCHAR2(4000) := NVL(p_texto, ' ');
    l_consulta_exacta VARCHAR2(4000);
    l_consulta_lexica VARCHAR2(4000);
    l_coincidencias NUMBER;
    l_token VARCHAR2(200);
    l_pieza VARCHAR2(500);
    l_token_coincidencias NUMBER;
  BEGIN
    FOR sinonimo IN (
      SELECT termino, equivalencias
      FROM sinonimos
      WHERE INSTR(LOWER(p_texto), LOWER(termino)) > 0
      ORDER BY LENGTH(termino) DESC
    ) LOOP
      l_texto_lexico := REGEXP_REPLACE(
        l_texto_lexico,
        sinonimo.termino,
        sinonimo.equivalencias,
        1,
        0,
        'i'
      );
    END LOOP;
    l_consulta_exacta := '{' || REPLACE(REPLACE(REPLACE(TRIM(l_texto_lexico), '{', ' '), '}', ' '), ' ', '} AND {') || '}';
    SELECT COUNT(*)
    INTO l_coincidencias
    FROM productos
    WHERE CONTAINS(texto_busqueda, l_consulta_exacta, 1) > 0;
    IF l_coincidencias > 0 THEN
      -- Las coincidencias exactas evitan que vecinos semanticos irrelevantes desplacen resultados validos.
      l_consulta_lexica := l_consulta_exacta;
    ELSE
      l_consulta_lexica := NULL;
      FOR posicion IN 1..REGEXP_COUNT(TRIM(l_texto_lexico), '[^[:space:]]+') LOOP
        l_token := REGEXP_SUBSTR(TRIM(l_texto_lexico), '[^[:space:]]+', 1, posicion);
        SELECT COUNT(*)
        INTO l_token_coincidencias
        FROM productos
        WHERE CONTAINS(texto_busqueda, '{' || REPLACE(REPLACE(l_token, '{', ' '), '}', ' ') || '}', 1) > 0;
        IF l_token_coincidencias > 0 THEN
          l_pieza := '{' || l_token || '}';
        ELSE
          l_pieza := 'fuzzy({' || l_token || '}, 60, 3, WEIGHT)';
        END IF;
        l_consulta_lexica := CASE
          WHEN l_consulta_lexica IS NULL THEN l_pieza
          ELSE l_consulta_lexica || ' ACCUM ' || l_pieza
        END;
      END LOOP;
    END IF;

    OPEN l_resultado FOR
      WITH candidatos_lexicos AS (
        SELECT producto_id,
               ROW_NUMBER() OVER (ORDER BY puntuacion DESC, producto_id) AS puesto
        FROM (
          SELECT p.producto_id, SCORE(1) AS puntuacion
          FROM productos p
          WHERE CONTAINS(
                  p.texto_busqueda,
                  l_consulta_lexica,
                  1
                ) > 0
          ORDER BY SCORE(1) DESC, p.producto_id
          FETCH FIRST 200 ROWS ONLY
        ) lex
        WHERE (
                p_talla IS NULL
                OR EXISTS (
                  SELECT 1
                  FROM tallas_stock s
                  WHERE s.producto_id = lex.producto_id
                    AND s.talla = p_talla
                    AND s.stock > 0
                )
              )
          AND (
                p_talla IS NOT NULL
                OR EXISTS (
                  SELECT 1
                  FROM tallas_stock s
                  WHERE s.producto_id = lex.producto_id
                    AND s.stock > 0
              )
            )
        ORDER BY puntuacion DESC, producto_id
        FETCH FIRST 50 ROWS ONLY
      ),
      vecinos_semanticos AS (
        SELECT /*+ MATERIALIZE */ v.producto_id,
               VECTOR_DISTANCE(v.embedding, p_embedding, COSINE) AS distancia
        FROM productos_vec v
        WHERE l_coincidencias = 0
          AND v.embedding IS NOT NULL
        ORDER BY distancia, v.producto_id
        FETCH APPROX FIRST 200 ROWS ONLY
      ),
      candidatos_semanticos AS (
        SELECT producto_id,
               ROW_NUMBER() OVER (ORDER BY distancia, producto_id) AS puesto
        FROM vecinos_semanticos v
        WHERE (
                p_talla IS NULL
                OR EXISTS (
                  SELECT 1
                  FROM tallas_stock s
                  WHERE s.producto_id = v.producto_id
                    AND s.talla = p_talla
                    AND s.stock > 0
                )
              )
          AND (
                p_talla IS NOT NULL
                OR EXISTS (
                  SELECT 1
                  FROM tallas_stock s
                  WHERE s.producto_id = v.producto_id
                    AND s.stock > 0
                )
              )
        ORDER BY distancia, producto_id
        FETCH FIRST 50 ROWS ONLY
      ),
      puntuaciones AS (
        SELECT producto_id,
               SUM(1 / (60 + puesto)) AS puntuacion_rrf,
               COUNT(*) AS ramas,
               MAX(origen) AS origen_unico
        FROM (
          SELECT producto_id, puesto, 'lexico' AS origen FROM candidatos_lexicos
          UNION ALL
          SELECT producto_id, puesto, 'semantico' AS origen FROM candidatos_semanticos
        )
        GROUP BY producto_id
      )
      SELECT p.producto_id,
             p.nombre,
             p.descripcion,
             p.categoria,
             p.color,
             p.precio,
             r.puntuacion_rrf,
             CASE r.ramas
               WHEN 2 THEN 'ambos'
               ELSE r.origen_unico
             END AS origen
      FROM puntuaciones r
      JOIN productos p ON p.producto_id = r.producto_id
      ORDER BY r.puntuacion_rrf DESC, p.producto_id
      FETCH FIRST 10 ROWS ONLY;

    RETURN l_resultado;
  END buscar_hibrida;

  PROCEDURE registrar_busqueda(
    p_cliente_id IN NUMBER,
    p_texto      IN VARCHAR2,
    p_talla      IN VARCHAR2,
    p_resultados IN NUMBER
  ) IS
  BEGIN
    INSERT INTO historial_busquedas(
      busqueda_id, cliente_id, fecha_busqueda, texto_busqueda,
      talla, resultados, sin_resultados
    ) VALUES (
      seq_historial_busquedas.NEXTVAL,
      p_cliente_id,
      SYSDATE,
      SUBSTR(p_texto, 1, 500),
      p_talla,
      LEAST(GREATEST(NVL(p_resultados, 0), 0), 10),
      CASE WHEN NVL(p_resultados, 0) = 0 THEN 'S' ELSE 'N' END
    );
  END registrar_busqueda;
END buscador_api;
/

PROMPT API de busqueda hibrida RRF creada
EXIT
