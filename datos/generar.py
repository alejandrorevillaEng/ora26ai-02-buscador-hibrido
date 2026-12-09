#!/usr/bin/env python3
"""Genera y carga los datos sintéticos de F2 de forma reproducible."""

from __future__ import annotations

import argparse
import csv
import hashlib
import os
import random
from datetime import datetime, timedelta, timezone
from pathlib import Path

import oracledb

SEED = 42
TOTAL_PRODUCTOS = 80_000
TOTAL_CLIENTES = 1_000
TALLAS = ("XS", "S", "M", "L", "XL")
CATEGORIAS = ("camiseta", "pantalon", "vestido", "chaqueta", "falda", "abrigo", "sudadera", "camisa")
COLORES = ("rojo", "azul", "negro", "verde", "blanco", "beige", "gris", "rosa")
SINONIMOS = {
    "cazadora": "chaqueta,abrigo",
    "pantalon": "pantalón,vaquero",
    "jersey": "sudadera,prenda de punto",
    "camiseta": "tee,camisa ligera",
    "vestido": "prenda,modelo de fiesta",
}


def producto(producto_id: int) -> tuple:
    categoria = CATEGORIAS[(producto_id - 1) % len(CATEGORIAS)]
    color = COLORES[(producto_id * 3) % len(COLORES)]
    nombre = f"{categoria.capitalize()} {color} Brisa {producto_id:05d}"
    descripcion = f"Prenda {categoria} de color {color}, colección Moda Brisa, para diario y temporada actual."
    texto = f"{nombre} {descripcion}"
    precio = round(15 + ((producto_id * 37) % 18500) / 100, 2)
    return producto_id, nombre, descripcion, categoria, color, precio, texto


def csv_questions(path: Path) -> None:
    rows = []
    fixed = [
        ("vestido rojo de fiesta", "normal", "", "3"),
        ("pantalon vaquro azl", "errata", "M", "2"),
        ("cazadora", "sinonimo", "L", "4"),
        ("camiseta", "limite", "", "1,2,3"),
        ("producto sin stock", "trampa", "S", "0"),
    ]
    for i in range(200):
        if i < len(fixed):
            query, kind, size, expected = fixed[i]
        elif i < 45:
            query, kind, size, expected = f"pantalon vaquro {i}", "errata", TALLAS[i % 5], str((i * 97) % TOTAL_PRODUCTOS + 1)
        elif i < 85:
            query, kind, size, expected = f"cazadora para mujer {i}", "sinonimo", TALLAS[i % 5], str((i * 97) % TOTAL_PRODUCTOS + 1)
        else:
            query, kind, size, expected = f"{CATEGORIAS[i % len(CATEGORIAS)]} {COLORES[i % len(COLORES)]} {i}", "normal", "", str((i * 97) % TOTAL_PRODUCTOS + 1)
        rows.append((i + 1, query, kind, size, expected))
    path.parent.mkdir(parents=True, exist_ok=True)
    with path.open("w", newline="", encoding="utf-8") as handle:
        writer = csv.writer(handle)
        writer.writerow(("pregunta_id", "consulta", "tipo", "talla", "esperados"))
        writer.writerows(rows)


def batches(values, size=200):
    for start in range(0, len(values), size):
        yield values[start:start + size]


def catalog_hash(count: int) -> str:
    digest = hashlib.sha256()
    for product_id in range(1, count + 1):
        digest.update(repr(producto(product_id)).encode("utf-8"))
    return digest.hexdigest()


def connect() -> oracledb.Connection:
    password = os.environ["ORACLE_PWD"]
    connection = oracledb.connect(user="sys", password=password, dsn="localhost:1502/iapdb", mode=oracledb.SYSDBA)
    connection.call_timeout = 120_000
    connection.cursor().execute("ALTER SESSION SET CURRENT_SCHEMA = BRISA_OWNER")
    return connection


def clear(connection: oracledb.Connection) -> None:
    cursor = connection.cursor()
    for table in ("PREGUNTAS_RELEVANTES", "PREGUNTAS_PRUEBA", "HISTORIAL_BUSQUEDAS", "PRODUCTOS_VEC", "TALLAS_STOCK", "SINONIMOS", "CLIENTES", "PRODUCTOS"):
        cursor.execute(f"DELETE FROM BRISA_OWNER.{table}")
    connection.commit()


def load(connection: oracledb.Connection, count: int, questions: list[tuple]) -> None:
    rng = random.Random(SEED)
    cursor = connection.cursor()
    products = [producto(i) for i in range(1, count + 1)]
    cursor.executemany("INSERT INTO BRISA_OWNER.productos (producto_id,nombre,descripcion,categoria,color,precio,texto_busqueda) VALUES (:1,:2,:3,:4,:5,:6,:7)", products, batcherrors=False)
    for group in batches(products):
        stock = [(row[0], size, rng.randrange(0, 25)) for row in group for size in TALLAS]
        cursor.executemany("INSERT INTO BRISA_OWNER.tallas_stock (producto_id,talla,stock) VALUES (:1,:2,:3)", stock)
        vectors = [(row[0],) for row in group]
        cursor.executemany("INSERT INTO BRISA_OWNER.productos_vec (producto_id) VALUES (:1)", vectors)
        connection.commit()
    cursor.executemany("INSERT INTO BRISA_OWNER.sinonimos (termino,equivalencias) VALUES (:1,:2)", list(SINONIMOS.items()))
    cursor.executemany("INSERT INTO BRISA_OWNER.preguntas_prueba (pregunta_id,consulta,tipo,talla,esperados) VALUES (:1,:2,:3,:4,:5)", questions)
    clients = [(i, f"Cliente sintético {i:04d}", f"cliente{i:04d}@example.invalid") for i in range(1, TOTAL_CLIENTES + 1)]
    cursor.executemany("INSERT INTO BRISA_OWNER.clientes (cliente_id,nombre,email) VALUES (:1,:2,:3)", clients)
    base = datetime.now(timezone.utc).replace(tzinfo=None) - timedelta(days=30)
    history = [(i, ((i - 1) % TOTAL_CLIENTES) + 1, base + timedelta(minutes=i), f"consulta sintetica {i % 200}", TALLAS[i % 5], i % 11, "S" if i % 11 == 0 else "N") for i in range(1, 10_001)]
    for group in batches(history):
        cursor.executemany("INSERT INTO BRISA_OWNER.historial_busquedas (busqueda_id,cliente_id,fecha_busqueda,texto_busqueda,talla,resultados,sin_resultados) VALUES (:1,:2,:3,:4,:5,:6,:7)", group)
        connection.commit()
    connection.commit()


def verify(connection: oracledb.Connection) -> None:
    cursor = connection.cursor()
    for table in ("PRODUCTOS", "TALLAS_STOCK", "SINONIMOS", "CLIENTES", "HISTORIAL_BUSQUEDAS", "PRODUCTOS_VEC", "PREGUNTAS_PRUEBA"):
        print(f"{table}={cursor.execute(f'SELECT COUNT(*) FROM BRISA_OWNER.{table}').fetchone()[0]}")


def main() -> None:
    parser = argparse.ArgumentParser()
    parser.add_argument("--porcentaje", type=float, default=100.0, choices=(1.0, 100.0))
    parser.add_argument("--cargar", action="store_true")
    parser.add_argument("--reiniciar", action="store_true", help="borra los datos de F2 antes de cargar")
    parser.add_argument("--verificar", action="store_true", help="muestra los recuentos de las tablas de F2")
    parser.add_argument("--preguntas", default="tests/preguntas.csv")
    args = parser.parse_args()
    random.seed(SEED)
    csv_questions(Path(args.preguntas))
    with Path(args.preguntas).open(encoding="utf-8", newline="") as handle:
        questions = [tuple(row) for row in csv.reader(handle)][1:]
        questions = [(int(row[0]), row[1], row[2], row[3] or None, row[4]) for row in questions]
    count = max(1, round(TOTAL_PRODUCTOS * args.porcentaje / 100))
    print(f"Semilla={SEED}; productos={count}; preguntas=200; catalog_hash={catalog_hash(count)}")
    if args.cargar:
        with connect() as connection:
            if args.reiniciar:
                clear(connection)
            load(connection, count, questions)
            print("Carga completada con COMMIT por lote")
    if args.verificar:
        with connect() as connection:
            verify(connection)


if __name__ == "__main__":
    main()
