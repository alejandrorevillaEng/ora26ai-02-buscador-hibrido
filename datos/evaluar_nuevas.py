#!/usr/bin/env python3
"""Comprueba recall sobre consultas nuevas fuera de tests/preguntas.csv."""

from __future__ import annotations

import argparse
import array
import csv

from buscar import buscar, cargar_modelo, conectar, generar_embedding
from generar import relevant_ids


def main() -> None:
    parser = argparse.ArgumentParser()
    parser.add_argument("--csv", default="tests/preguntas_nuevas.csv")
    parser.add_argument("--usuario", default="sys")
    parser.add_argument("--variable-password", default="ORACLE_PWD")
    args = parser.parse_args()

    with open(args.csv, newline="", encoding="utf-8") as fichero:
        filas = list(csv.DictReader(fichero))
    modelo = cargar_modelo()
    conexion = conectar(args.usuario, args.variable_password)
    try:
        hits = objetivos = 0
        for fila in filas:
            relevantes = set(relevant_ids(
                fila["categoria"], fila["color"] or None, fila["ocasion"] or None,
                fila["talla"] or None, 80_000,
            ))
            resultados = buscar(
                conexion,
                fila["consulta"],
                fila["talla"] or None,
                array.array("f", generar_embedding(modelo, fila["consulta"])),
            )
            hits += len({int(row["producto_id"]) for row in resultados} & relevantes)
            objetivos += min(10, len(relevantes))
        print(f"preguntas_nuevas={len(filas)}")
        print(f"recall_at_10={100 * hits / objetivos if objetivos else 0:.2f}")
    finally:
        conexion.close()


if __name__ == "__main__":
    main()
