#!/usr/bin/env python3
"""Mide recall@10 y respuestas vacias sobre tests/preguntas.csv."""

from __future__ import annotations

import argparse
import array
import csv

from buscar import cargar_modelo, conectar, buscar


def preguntas(ruta: str) -> list[dict[str, str]]:
    with open(ruta, newline="", encoding="utf-8") as fichero:
        return list(csv.DictReader(fichero))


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
        for fila, vector in zip(filas, vectores):
            esperados = {
                int(valor)
                for valor in fila["esperados"].split(",")
                if valor.strip() and valor.strip() != "0"
            }
            resultados = buscar(
                conexion,
                fila["consulta"],
                fila["talla"] or None,
                array.array("f", vector.tolist()),
            )
            ids = {int(resultado["producto_id"]) for resultado in resultados[:10]}
            aciertos += len(ids & esperados)
            objetivos += min(10, len(esperados))
            if not resultados:
                vacias += 1
                if not esperados:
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
    finally:
        conexion.close()


if __name__ == "__main__":
    main()
