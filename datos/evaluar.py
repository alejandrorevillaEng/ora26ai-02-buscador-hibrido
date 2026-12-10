#!/usr/bin/env python3
"""Mide recall@10 y respuestas vacias sobre tests/preguntas.csv."""

from __future__ import annotations

import argparse
import array
import csv
import collections

from buscar import cargar_modelo, conectar, buscar
from generar import CATEGORIAS, COLORES, OCASIONES, TALLAS, relevant_ids

TOTAL_PRODUCTOS = 80_000


def preguntas(ruta: str) -> list[dict[str, str]]:
    with open(ruta, newline="", encoding="utf-8") as fichero:
        return list(csv.DictReader(fichero))


def regla_relevancia(fila: dict[str, str]) -> set[int]:
    pregunta_id = int(fila["pregunta_id"])
    if fila["tipo"] == "trampa":
        return set()
    if pregunta_id == 1:
        atributos = ("vestido", "rojo", "fiesta")
    elif pregunta_id == 2:
        atributos = ("pantalon", "azul", None)
    elif pregunta_id == 3:
        atributos = ("chaqueta", None, None)
    elif pregunta_id == 4:
        atributos = ("camiseta", None, None)
    elif pregunta_id <= 45:
        color = COLORES[(pregunta_id - 6) % len(COLORES)]
        atributos = ("pantalon", color, None)
    elif pregunta_id <= 85:
        color = COLORES[(pregunta_id - 46) % len(COLORES)]
        atributos = ("chaqueta", color, None)
    else:
        offset = pregunta_id - 86
        atributos = (
            CATEGORIAS[offset % len(CATEGORIAS)],
            COLORES[(offset // len(CATEGORIAS)) % len(COLORES)],
            OCASIONES[offset % len(OCASIONES)],
        )
    return set(relevant_ids(*atributos, fila["talla"] or None, TOTAL_PRODUCTOS))


def main() -> None:
    parser = argparse.ArgumentParser()
    parser.add_argument("--csv", default="tests/preguntas.csv")
    parser.add_argument("--modelo")
    parser.add_argument("--batch-size", type=int, default=64)
    parser.add_argument("--usuario", default="sys")
    parser.add_argument("--variable-password", default="ORACLE_PWD")
    args = parser.parse_args()

    filas = preguntas(args.csv)
    modelo = cargar_modelo(args.modelo) if args.modelo else cargar_modelo()
    consultas = [fila["consulta"] for fila in filas]
    vectores = modelo.encode(
        consultas,
        batch_size=args.batch_size,
        normalize_embeddings=True,
        show_progress_bar=True,
    )

    conexion = conectar(args.usuario, args.variable_password)
    try:
        aciertos = 0
        objetivos = 0
        vacias = 0
        trampa_vacias = 0
        por_tipo: dict[str, list[int]] = collections.defaultdict(lambda: [0, 0, 0])
        for fila, vector in zip(filas, vectores):
            relevantes = regla_relevancia(fila)
            resultados = buscar(
                conexion,
                fila["consulta"],
                fila["talla"] or None,
                array.array("f", vector.tolist()),
            )
            ids = {int(resultado["producto_id"]) for resultado in resultados[:10]}
            if relevantes:
                aciertos += len(ids & relevantes)
                objetivos += min(10, len(relevantes))
                por_tipo[fila["tipo"]][0] += len(ids & relevantes)
                por_tipo[fila["tipo"]][1] += min(10, len(relevantes))
            por_tipo[fila["tipo"]][2] += 1
            if not resultados:
                vacias += 1
                if not relevantes:
                    trampa_vacias += 1

        total = len(filas)
        recall = 100 * aciertos / objetivos if objetivos else 0
        vacias_pct = 100 * vacias / total if total else 0
        print(f"preguntas={total}")
        print(f"aciertos_top10={aciertos}")
        print(f"objetivos_top10={objetivos}")
        print(f"recall_at_10={recall:.2f}")
        print(f"sin_resultados={vacias}")
        print(f"sin_resultados_pct={vacias_pct:.2f}")
        print(f"trampas_sin_resultados={trampa_vacias}")
        for tipo, (hits, objetivo, total_tipo) in sorted(por_tipo.items()):
            recall_tipo = 100 * hits / objetivo if objetivo else 0
            print(f"tipo_{tipo}_recall_at_10={recall_tipo:.2f} preguntas={total_tipo}")
    finally:
        conexion.close()


if __name__ == "__main__":
    main()
