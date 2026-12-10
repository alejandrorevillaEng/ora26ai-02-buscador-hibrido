#!/usr/bin/env python3
"""Compara recall lexico e hibrido en erratas y sinonimos."""

from __future__ import annotations

import argparse
import array
import csv

from buscar import buscar, cargar_modelo, conectar
from evaluar import regla_relevancia


def cargar_preguntas(ruta: str) -> list[dict[str, str]]:
    with open(ruta, newline="", encoding="utf-8") as fichero:
        return [fila for fila in csv.DictReader(fichero) if fila["tipo"] in ("errata", "sinonimo")]


def consulta_lexica(texto: str) -> str:
    return " ACCUM ".join(
        f"fuzzy({{{token.replace('{', ' ').replace('}', ' ')}}}, 60, 3, WEIGHT)"
        for token in texto.split()
    )


def recall(ids: set[int], fila: dict[str, str]) -> tuple[int, int]:
    relevantes = regla_relevancia(fila)
    return len(ids & relevantes), min(10, len(relevantes))


def main() -> None:
    parser = argparse.ArgumentParser()
    parser.add_argument("--csv", default="tests/preguntas.csv")
    parser.add_argument("--usuario", default="sys")
    parser.add_argument("--variable-password", default="ORACLE_PWD")
    args = parser.parse_args()

    filas = cargar_preguntas(args.csv)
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
        lexicos = hibridos = objetivos = 0
        for fila, vector in zip(filas, vectores):
            resultados_lexicos = cursor.execute(
                """
                SELECT p.producto_id
                FROM BRISA_OWNER.productos p
                WHERE CONTAINS(p.texto_busqueda, :consulta, 1) > 0
                  AND (:talla IS NULL OR EXISTS (
                    SELECT 1 FROM BRISA_OWNER.tallas_stock s
                    WHERE s.producto_id = p.producto_id AND s.talla = :talla AND s.stock > 0
                  ))
                ORDER BY SCORE(1) DESC, p.producto_id
                FETCH FIRST 10 ROWS ONLY
                """,
                consulta=consulta_lexica(fila["consulta"]),
                talla=fila["talla"] or None,
            ).fetchall()
            lex_hits, objetivo = recall({fila[0] for fila in resultados_lexicos}, fila)
            resultados_hibridos = buscar(
                conexion,
                fila["consulta"],
                fila["talla"] or None,
                array.array("f", vector.tolist()),
            )
            hybrid_hits, _ = recall({int(row["producto_id"]) for row in resultados_hibridos}, fila)
            lexicos += lex_hits
            hibridos += hybrid_hits
            objetivos += objetivo

        lex_recall = 100 * lexicos / objetivos if objetivos else 0
        hybrid_recall = 100 * hibridos / objetivos if objetivos else 0
        print(f"lexico_recall_at_10={lex_recall:.2f}")
        print(f"hibrido_recall_at_10={hybrid_recall:.2f}")
        print(f"mejora_puntos={hybrid_recall - lex_recall:.2f}")
    finally:
        conexion.close()


if __name__ == "__main__":
    main()
