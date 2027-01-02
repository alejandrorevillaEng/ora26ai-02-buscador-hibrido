#!/usr/bin/env python3
"""Ejecuta una busqueda hibrida y devuelve los diez primeros resultados."""

from __future__ import annotations

import argparse
import array
import json
import os

import oracledb
import torch
from sentence_transformers import SentenceTransformer

MODEL_NAME = "paraphrase-multilingual-MiniLM-L12-v2"


def cargar_modelo(nombre: str = MODEL_NAME) -> SentenceTransformer:
    torch.set_num_threads(2)
    torch.set_num_interop_threads(1)
    return SentenceTransformer(nombre)


def generar_embedding(modelo: SentenceTransformer, texto: str) -> array.array:
    vector = modelo.encode([texto], normalize_embeddings=True, show_progress_bar=False)[0]
    if vector.shape[0] != 384:
        raise RuntimeError(f"El modelo produjo {vector.shape[0]} dimensiones; se esperaban 384")
    return array.array("f", vector.tolist())


def conectar(usuario: str = "sys", variable_password: str = "ORACLE_PWD") -> oracledb.Connection:
    parametros = dict(
        user=usuario,
        password=os.environ[variable_password],
        dsn=f"localhost:{os.getenv('PUERTO', '1502')}/iapdb",
    )
    if usuario.lower() == "sys":
        parametros["mode"] = oracledb.SYSDBA
    connection = oracledb.connect(
        **parametros,
    )
    connection.call_timeout = 120_000
    return connection


def buscar(connection: oracledb.Connection, texto: str, talla: str | None, embedding: array.array) -> list[dict]:
    cursor = connection.cursor()
    resultado = cursor.callfunc(
        "BRISA_OWNER.BUSCADOR_API.BUSCAR_HIBRIDA",
        oracledb.DB_TYPE_CURSOR,
        [texto, talla, embedding],
    )
    columnas = [descripcion[0].lower() for descripcion in resultado.description]
    return [dict(zip(columnas, fila)) for fila in resultado]


def main() -> None:
    parser = argparse.ArgumentParser()
    parser.add_argument("texto")
    parser.add_argument("--talla")
    parser.add_argument("--modelo", default=MODEL_NAME)
    parser.add_argument("--usuario", default="sys")
    parser.add_argument("--variable-password", default="ORACLE_PWD")
    parser.add_argument("--cliente", type=int, help="cliente_id para registrar esta búsqueda")
    args = parser.parse_args()

    modelo = cargar_modelo(args.modelo)
    embedding = generar_embedding(modelo, args.texto)
    connection = conectar(args.usuario, args.variable_password)
    try:
        resultados = buscar(connection, args.texto, args.talla, embedding)
        if args.cliente is not None:
            connection.cursor().callproc(
                "BRISA_OWNER.BUSCADOR_API.REGISTRAR_BUSQUEDA",
                [args.cliente, args.texto, args.talla, len(resultados)],
            )
            connection.commit()
        print(json.dumps(resultados, default=str, ensure_ascii=True))
    finally:
        connection.close()


if __name__ == "__main__":
    main()
