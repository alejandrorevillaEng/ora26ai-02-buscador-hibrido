-- sql/40_busqueda.sql: consulta hibrida RRF de F4.
WHENEVER SQLERROR EXIT FAILURE
SET SERVEROUTPUT ON FEEDBACK OFF
ALTER SESSION SET CONTAINER = IAPDB;
ALTER SESSION SET CURRENT_SCHEMA = BRISA_OWNER;

CREATE OR REPLACE PACKAGE buscador_api AS
  FUNCTION buscar_hibrida(
    p_texto    IN VARCHAR2,
    p_talla    IN VARCHAR2,
    p_embedding IN VECTOR
  ) RETURN SYS_REFCURSOR;
END buscador_api;
/

CREATE OR REPLACE PACKAGE BODY buscador_api AS
  FUNCTION buscar_hibrida(
    p_texto     IN VARCHAR2,
    p_talla     IN VARCHAR2,
    p_embedding IN VECTOR
  ) RETURN SYS_REFCURSOR IS
    l_resultado SYS_REFCURSOR;
  BEGIN
    OPEN l_resultado FOR
      WITH candidatos_lexicos AS (
        SELECT producto_id,
               ROW_NUMBER() OVER (ORDER BY puntuacion DESC, producto_id) AS puesto
        FROM (
          SELECT p.producto_id, SCORE(1) AS puntuacion
          FROM productos p
          WHERE CONTAINS(
                  p.texto_busqueda,
                  'fuzzy({' || REPLACE(REPLACE(REPLACE(NVL(TRIM(p_texto), ' '), '{', ' '), '}', ' '), ' ', '}, 60, 3, WEIGHT) ACCUM fuzzy({') || '}, 60, 3, WEIGHT)',
                  1
                ) > 0
          ORDER BY SCORE(1) DESC, p.producto_id
          FETCH FIRST 50 ROWS ONLY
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
      ),
      vecinos_semanticos AS (
        SELECT /*+ MATERIALIZE */ v.producto_id,
               VECTOR_DISTANCE(v.embedding, p_embedding, COSINE) AS distancia
        FROM productos_vec v
        WHERE v.embedding IS NOT NULL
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
END buscador_api;
/

PROMPT API de busqueda hibrida RRF creada
EXIT
