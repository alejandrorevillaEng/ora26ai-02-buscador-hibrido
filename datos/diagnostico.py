#!/usr/bin/env python3
"""Mide por separado las ramas lexica y semantica de F5."""

from __future__ import annotations

import argparse
import time

import oracledb

from buscar import cargar_modelo, conectar, generar_embedding


def medir(cursor: oracledb.Cursor, sql: str, **binds: object) -> tuple[float, int]:
    inicio = time.perf_counter()
    filas = cursor.execute(sql, binds).fetchall()
    return (time.perf_counter() - inicio) * 1000, len(filas)


def main() -> None:
    parser = argparse.ArgumentParser()
    parser.add_argument("texto", nargs="?", default="vestido rojo de fiesta")
    parser.add_argument("--talla", default="M")
    args = parser.parse_args()

    modelo = cargar_modelo()
    embedding = generar_embedding(modelo, args.texto)
    lex_query = "fuzzy({" + "}, 60, 3, WEIGHT) ACCUM fuzzy({".join(args.texto.split()) + "}, 60, 3, WEIGHT)"
    conexion = conectar()
    try:
        cursor = conexion.cursor()
        ms, count = medir(
            cursor,
            """
            SELECT p.producto_id
            FROM BRISA_OWNER.productos p
            WHERE CONTAINS(p.texto_busqueda, :lex_query, 1) > 0
            ORDER BY SCORE(1) DESC, p.producto_id
            FETCH FIRST 50 ROWS ONLY
            """,
            lex_query=lex_query,
        )
        print(f"lexico_ms={ms:.1f} filas={count}")
        cursor.setinputsizes(embedding=oracledb.DB_TYPE_VECTOR)
        ms, count = medir(
            cursor,
            """
            SELECT v.producto_id
            FROM BRISA_OWNER.productos_vec v
            WHERE v.embedding IS NOT NULL
              /* F5_SEMANTIC_BIND */
            ORDER BY VECTOR_DISTANCE(v.embedding, :embedding, COSINE), v.producto_id
            FETCH APPROX FIRST 200 ROWS ONLY
            """,
            embedding=embedding,
        )
        print(f"semantico_sin_filtro_ms={ms:.1f} filas={count}")
        sql_id = cursor.execute(
            """
            SELECT sql_id
            FROM v$sql
            WHERE sql_text LIKE '%F5_SEMANTIC_BIND%'
            ORDER BY last_active_time DESC
            FETCH FIRST 1 ROW ONLY
            """
        ).fetchone()[0]
        plan = cursor.execute(
            "SELECT plan_table_output FROM TABLE(DBMS_XPLAN.DISPLAY_CURSOR(:sql_id, NULL, 'ALLSTATS LAST'))",
            sql_id=sql_id,
        ).fetchall()
        print("plan_semantico_bind=")
        print("\n".join(row[0] for row in plan))
        ms, count = medir(
            cursor,
            """
            WITH vecinos AS (
              SELECT /*+ MATERIALIZE */ v.producto_id,
                     VECTOR_DISTANCE(v.embedding, :embedding, COSINE) AS distancia
              FROM BRISA_OWNER.productos_vec v
              WHERE v.embedding IS NOT NULL
              ORDER BY distancia, v.producto_id
              FETCH APPROX FIRST 200 ROWS ONLY
            )
            SELECT producto_id
            FROM vecinos v
            WHERE EXISTS (
                    SELECT 1 FROM BRISA_OWNER.tallas_stock s
                    WHERE s.producto_id = v.producto_id
                      AND s.talla = :talla
                      AND s.stock > 0
                  )
            ORDER BY distancia, producto_id
            FETCH FIRST 50 ROWS ONLY
            """,
            embedding=embedding,
            talla=args.talla,
        )
        print(f"semantico_con_filtro_ms={ms:.1f} filas={count}")
    finally:
        conexion.close()


if __name__ == "__main__":
    main()
