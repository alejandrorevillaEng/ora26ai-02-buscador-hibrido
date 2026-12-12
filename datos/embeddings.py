#!/usr/bin/env python3
"""Genera los embeddings de nombre + descripción y los guarda en Oracle."""

from __future__ import annotations

import argparse
import array
import os

import oracledb
import torch
from sentence_transformers import SentenceTransformer

MODEL_NAME = "paraphrase-multilingual-MiniLM-L12-v2"


def connect() -> oracledb.Connection:
    connection = oracledb.connect(
        user="sys",
        password=os.environ["ORACLE_PWD"],
        dsn=f"localhost:{os.getenv('PUERTO', '1502')}/iapdb",
        mode=oracledb.SYSDBA,
    )
    connection.call_timeout = 120_000
    return connection


def main() -> None:
    parser = argparse.ArgumentParser()
    parser.add_argument("--limite", type=int, default=0)
    parser.add_argument("--batch-size", type=int, default=256)
    parser.add_argument("--modelo", default=MODEL_NAME)
    parser.add_argument("--no-cargar", action="store_true")
    args = parser.parse_args()

    torch.set_num_threads(2)
    torch.set_num_interop_threads(1)
    model = SentenceTransformer(args.modelo)
    with connect() as connection:
        cursor = connection.cursor()
        sql = "SELECT p.producto_id, p.nombre || ' ' || p.descripcion FROM BRISA_OWNER.productos p JOIN BRISA_OWNER.productos_vec v ON v.producto_id = p.producto_id WHERE v.embedding IS NULL ORDER BY p.producto_id"
        if args.limite:
            sql += f" FETCH FIRST {args.limite} ROWS ONLY"
        products = cursor.execute(sql).fetchall()
        print(f"modelo={args.modelo} pendientes={len(products)} batch_size={args.batch_size}")
        if args.no_cargar:
            return
        cursor.setinputsizes(producto_id=oracledb.DB_TYPE_NUMBER, embedding=oracledb.DB_TYPE_VECTOR)
        for start in range(0, len(products), args.batch_size):
            group = products[start:start + args.batch_size]
            vectors = model.encode([row[1] for row in group], batch_size=args.batch_size, normalize_embeddings=True, show_progress_bar=False)
            if vectors.shape[1] != 384:
                raise RuntimeError(f"El modelo produjo {vectors.shape[1]} dimensiones; se esperaban 384")
            values = [
                {"producto_id": product_id, "embedding": array.array("f", vector.tolist())}
                for (product_id, _), vector in zip(group, vectors)
            ]
            cursor.executemany(
                "UPDATE BRISA_OWNER.productos_vec SET embedding = :embedding WHERE producto_id = :producto_id",
                values,
            )
            connection.commit()
            print(f"embeddings={min(start + len(group), len(products))}/{len(products)}")
        print("embeddings cargados con COMMIT por bloque")


if __name__ == "__main__":
    main()
