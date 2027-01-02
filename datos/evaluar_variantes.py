#!/usr/bin/env python3
"""Compare lexical, semantic and hybrid ranking over the official questions."""

from __future__ import annotations

import argparse
import array
import collections

from buscar import buscar, cargar_modelo, conectar
from evaluar import TOTAL_PRODUCTOS, preguntas, regla_relevancia
from evaluar_ca6 import consulta_lexica


def lexica(cursor, texto: str, talla: str | None) -> list[int]:
    rows = cursor.execute(
        """
        SELECT p.producto_id
          FROM BRISA_OWNER.productos p
         WHERE CONTAINS(p.texto_busqueda, :consulta, 1) > 0
           AND (:talla IS NULL OR EXISTS (
                 SELECT 1
                   FROM BRISA_OWNER.tallas_stock s
                  WHERE s.producto_id = p.producto_id
                    AND s.talla = :talla
                    AND s.stock > 0
           ))
         ORDER BY SCORE(1) DESC, p.producto_id
         FETCH FIRST 10 ROWS ONLY
        """,
        consulta=consulta_lexica(texto),
        talla=talla,
    )
    return [int(row[0]) for row in rows]


def semantica(cursor, vector: array.array, talla: str | None) -> list[int]:
    rows = cursor.execute(
        """
        SELECT producto_id
          FROM (
                SELECT v.producto_id,
                       VECTOR_DISTANCE(v.embedding, :embedding, COSINE) AS distancia
                  FROM BRISA_OWNER.productos_vec v
                 ORDER BY distancia
                 FETCH APPROX FIRST 20 ROWS ONLY
          ) vecinos
         WHERE :talla IS NULL OR EXISTS (
               SELECT 1
                 FROM BRISA_OWNER.tallas_stock s
                WHERE s.producto_id = vecinos.producto_id
                  AND s.talla = :talla
                  AND s.stock > 0
         )
         ORDER BY distancia, producto_id
         FETCH FIRST 10 ROWS ONLY
        """,
        embedding=vector,
        talla=talla,
    )
    return [int(row[0]) for row in rows]


def detalles(cursor, ids: set[int]) -> dict[int, tuple[str, str, str, str]]:
    if not ids:
        return {}
    binds = ", ".join(f":id{i}" for i in range(len(ids)))
    rows = cursor.execute(
        f"SELECT producto_id, nombre, descripcion, categoria, color FROM BRISA_OWNER.productos WHERE producto_id IN ({binds})",
        {f"id{i}": producto_id for i, producto_id in enumerate(sorted(ids))},
    )
    return {int(row[0]): (str(row[1]), str(row[2]), str(row[3]), str(row[4])) for row in rows}


def main() -> None:
    parser = argparse.ArgumentParser()
    parser.add_argument("--csv", default="tests/preguntas.csv")
    parser.add_argument("--usuario", default="sys")
    parser.add_argument("--variable-password", default="ORACLE_PWD")
    args = parser.parse_args()

    filas = preguntas(args.csv)
    modelo = cargar_modelo()
    vectores = modelo.encode(
        [fila["consulta"] for fila in filas],
        batch_size=64,
        normalize_embeddings=True,
        show_progress_bar=True,
    )
    conexion = conectar(args.usuario, args.variable_password)
    try:
        cursor = conexion.cursor()
        resultados: dict[str, list[list[int]]] = {"lexica": [], "semantica": [], "hibrida": []}
        origenes_hibrida: list[dict[int, str]] = []
        for fila, vector in zip(filas, vectores):
            talla = fila["talla"] or None
            embedding = array.array("f", vector.tolist())
            resultados["lexica"].append(lexica(cursor, fila["consulta"], talla))
            resultados["semantica"].append(semantica(cursor, embedding, talla))
            hibridos = buscar(conexion, fila["consulta"], talla, embedding)
            resultados["hibrida"].append([int(row["producto_id"]) for row in hibridos])
            origenes_hibrida.append({int(row["producto_id"]): str(row["origen"]) for row in hibridos})

        print("## RESUMEN VARIANTES")
        for variante, listas in resultados.items():
            aciertos = objetivos = vacias = 0
            por_tipo: dict[str, list[int]] = collections.defaultdict(lambda: [0, 0, 0, 0])
            for fila, ids in zip(filas, listas):
                relevantes = regla_relevancia(fila)
                hits = len(set(ids[:10]) & relevantes)
                objetivo = min(10, len(relevantes))
                aciertos += hits
                objetivos += objetivo
                vacias += not ids
                estadistica = por_tipo[fila["tipo"]]
                estadistica[0] += hits
                estadistica[1] += objetivo
                estadistica[2] += 1
                estadistica[3] += not ids
            recall = 100 * aciertos / objetivos if objetivos else 0
            print(f"{variante}_aciertos_top10={aciertos} objetivos_top10={objetivos}")
            print(f"{variante}_recall_total={recall:.2f}")
            for tipo in ("normal", "errata", "sinonimo", "limite", "trampa"):
                hits, objetivo, total, vacias_tipo = por_tipo[tipo]
                recall_tipo = 100 * hits / objetivo if objetivo else 0
                print(f"{variante}_{tipo}_recall={recall_tipo:.2f} preguntas={total}")
            print(f"{variante}_sin_resultados={vacias} porcentaje={100 * vacias / len(filas):.2f}")

        print("## FALLOS HIBRIDA")
        fallos = 0
        for fila, ids, origenes in zip(filas, resultados["hibrida"], origenes_hibrida):
            if fila["tipo"] == "trampa":
                continue
            relevantes = regla_relevancia(fila)
            incorrectos = [producto_id for producto_id in ids[:10] if producto_id not in relevantes]
            if not incorrectos:
                continue
            fallos += len(incorrectos)
            info = detalles(cursor, set(ids[:10]))
            print(
                f"pregunta_id={fila['pregunta_id']} tipo={fila['tipo']} "
                f"consulta={fila['consulta']!r} talla={fila['talla'] or '-'}"
            )
            print(f"productos_no_relevantes={incorrectos}")
            print(f"top10_hibrida={ids[:10]}")
            for producto_id in incorrectos:
                print(
                    f"fallo={producto_id} origen={origenes.get(producto_id, '?')} "
                    f"detalle={info.get(producto_id, ('?', '?', '?', '?'))}"
                )
        print(f"fallos_hibrida_productos={fallos}")
    finally:
        conexion.close()


if __name__ == "__main__":
    main()
