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
MATERIALES = ("algodon", "lana", "lino", "denim", "seda", "punto", "cuero", "viscosa")
ESTILOS = ("casual", "urbano", "clasico", "minimalista", "deportivo", "elegante", "bohemio", "sastre")
OCASIONES = ("diario", "fiesta", "playa", "oficina", "boda", "viaje", "invierno", "verano")
ERRATAS = {"pantalon": "pantalon vaquro", "chaqueta": "chaqeta", "vestido": "vestdio", "camiseta": "camiseta"}


def sinonimos() -> dict[str, str]:
    groups = {
        "chaqueta": ("cazadora", "americana", "sobrecamisa", "prenda exterior"),
        "pantalon": ("pantalón", "vaquero", "jean", "chino"),
        "sudadera": ("jersey", "sueter", "sudadera con capucha", "prenda de punto"),
        "camiseta": ("tee", "top basico", "camiseta ligera", "remera"),
        "vestido": ("modelo de fiesta", "prenda de fiesta", "vestido largo", "vestido corto"),
        "abrigo": ("prenda de invierno", "gabán", "chaquetón", "anorak"),
        "camisa": ("blusa", "camisa formal", "prenda de oficina", "camisa ligera"),
        "falda": ("minifalda", "falda larga", "prenda femenina", "falda plisada"),
    }
    values = {}
    for category, terms in groups.items():
        for term in terms:
            values[term] = category
        for material in MATERIALES:
            values[f"{material} {category}"] = category
        for style in ESTILOS:
            values[f"{style} {category}"] = category
        for occasion in OCASIONES:
            values[f"{category} de {occasion}"] = category
    return values


def producto(producto_id: int) -> tuple:
    categoria = CATEGORIAS[(producto_id - 1) % len(CATEGORIAS)]
    color = COLORES[((producto_id - 1) // len(CATEGORIAS)) % len(COLORES)]
    material = MATERIALES[((producto_id - 1) // (len(CATEGORIAS) * len(COLORES))) % len(MATERIALES)]
    estilo = ESTILOS[((producto_id - 1) // (len(CATEGORIAS) * len(COLORES) * len(MATERIALES))) % len(ESTILOS)]
    ocasion = OCASIONES[((producto_id - 1) // (len(CATEGORIAS) * len(COLORES) * len(MATERIALES) * len(ESTILOS))) % len(OCASIONES)]
    nombre = f"{categoria.capitalize()} {color} Brisa {producto_id:05d}"
    descripcion = f"Prenda {categoria} de color {color}, de {material}, estilo {estilo}, para {ocasion} y colección Moda Brisa."
    texto = f"{nombre} {descripcion}"
    precio = round(15 + ((producto_id * 37) % 18500) / 100, 2)
    return producto_id, nombre, descripcion, categoria, color, precio, texto


def stock_value(producto_id: int, talla_index: int) -> int:
    return (producto_id * 17 + talla_index * 7) % 25


def relevant_ids(category: str | None, color: str | None, occasion: str | None, talla: str | None, count: int) -> list[int]:
    talla_index = TALLAS.index(talla) if talla else None
    result = []
    for product_id in range(1, count + 1):
        row = producto(product_id)
        if category and row[3] != category:
            continue
        if color and row[4] != color:
            continue
        if occasion and f"para {occasion}" not in row[2]:
            continue
        if talla_index is not None and stock_value(product_id, talla_index) == 0:
            continue
        result.append(product_id)
    return result


def csv_questions(path: Path, count: int) -> tuple[list[tuple], list[tuple]]:
    rows = []
    relevant = []
    fixed = [
        ("vestido rojo de fiesta", "normal", "", "vestido", "rojo", "fiesta"),
        ("pantalon vaquro azl", "errata", "M", "pantalon", "azul", None),
        ("cazadora", "sinonimo", "L", "chaqueta", None, None),
        ("camiseta", "limite", "", "camiseta", None, None),
        ("producto sin stock", "trampa", "S", None, None, "no existe"),
    ]
    for i in range(200):
        if i < len(fixed):
            query, kind, size, category, color, occasion = fixed[i]
        elif i < 45:
            color = COLORES[(i - 5) % len(COLORES)]
            query, kind, size, category, occasion = f"{ERRATAS['pantalon']} {color}", "errata", TALLAS[i % 5], "pantalon", None
        elif i < 85:
            color = COLORES[(i - 45) % len(COLORES)]
            query, kind, size, category, occasion = f"cazadora {color}", "sinonimo", TALLAS[i % 5], "chaqueta", None
        else:
            category = CATEGORIAS[(i - 85) % len(CATEGORIAS)]
            color = COLORES[((i - 85) // len(CATEGORIAS)) % len(COLORES)]
            occasion = OCASIONES[(i - 85) % len(OCASIONES)]
            query, kind, size = f"{category} {color} de {occasion}", "normal", TALLAS[i % 5] if i % 3 == 0 else ""
        ids = [] if kind == "trampa" else relevant_ids(category, color, occasion, size or None, count)
        expected = ",".join(str(product_id) for product_id in ids[:20]) or "0"
        rows.append((i + 1, query, kind, size, expected))
        relevant.extend((i + 1, product_id, max(1, 10 - rank)) for rank, product_id in enumerate(ids[:50]))
    path.parent.mkdir(parents=True, exist_ok=True)
    with path.open("w", newline="", encoding="utf-8") as handle:
        writer = csv.writer(handle)
        writer.writerow(("pregunta_id", "consulta", "tipo", "talla", "esperados"))
        writer.writerows(rows)
    return rows, relevant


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
    connection = oracledb.connect(
        user="sys",
        password=password,
        dsn=f"localhost:{os.getenv('PUERTO', '1502')}/iapdb",
        mode=oracledb.SYSDBA,
    )
    connection.call_timeout = 120_000
    connection.cursor().execute("ALTER SESSION SET CURRENT_SCHEMA = BRISA_OWNER")
    return connection


def clear(connection: oracledb.Connection) -> None:
    cursor = connection.cursor()
    for table in ("PREGUNTAS_RELEVANTES", "PREGUNTAS_PRUEBA", "HISTORIAL_BUSQUEDAS", "PRODUCTOS_VEC", "TALLAS_STOCK", "SINONIMOS", "CLIENTES", "PRODUCTOS"):
        cursor.execute(f"DELETE FROM BRISA_OWNER.{table}")
    connection.commit()


def load(connection: oracledb.Connection, count: int, questions: list[tuple], relevant: list[tuple]) -> None:
    cursor = connection.cursor()
    products = [producto(i) for i in range(1, count + 1)]
    cursor.executemany("INSERT INTO BRISA_OWNER.productos (producto_id,nombre,descripcion,categoria,color,precio,texto_busqueda) VALUES (:1,:2,:3,:4,:5,:6,:7)", products, batcherrors=False)
    for group in batches(products):
        stock = [(row[0], size, stock_value(row[0], talla_index)) for row in group for talla_index, size in enumerate(TALLAS)]
        cursor.executemany("INSERT INTO BRISA_OWNER.tallas_stock (producto_id,talla,stock) VALUES (:1,:2,:3)", stock)
        vectors = [(row[0],) for row in group]
        cursor.executemany("INSERT INTO BRISA_OWNER.productos_vec (producto_id) VALUES (:1)", vectors)
        connection.commit()
    cursor.executemany("INSERT INTO BRISA_OWNER.sinonimos (termino,equivalencias) VALUES (:1,:2)", list(sinonimos().items()))
    cursor.executemany("INSERT INTO BRISA_OWNER.preguntas_prueba (pregunta_id,consulta,tipo,talla,esperados) VALUES (:1,:2,:3,:4,:5)", questions)
    cursor.executemany("INSERT INTO BRISA_OWNER.preguntas_relevantes (pregunta_id,producto_id,relevancia) VALUES (:1,:2,:3)", relevant)
    clients = [(i, f"Cliente sintético {i:04d}", f"cliente{i:04d}@example.invalid") for i in range(1, TOTAL_CLIENTES + 1)]
    cursor.executemany("INSERT INTO BRISA_OWNER.clientes (cliente_id,nombre,email) VALUES (:1,:2,:3)", clients)
    base = datetime.now(timezone.utc).replace(tzinfo=None) - timedelta(days=30)
    history = [(i, ((i - 1) % TOTAL_CLIENTES) + 1, (base + timedelta(minutes=i)).date(), f"consulta sintetica {i % 200}", TALLAS[i % 5], i % 11, "S" if i % 11 == 0 else "N") for i in range(1, 10_001)]
    for group in batches(history):
        cursor.executemany("INSERT INTO BRISA_OWNER.historial_busquedas (busqueda_id,cliente_id,fecha_busqueda,texto_busqueda,talla,resultados,sin_resultados) VALUES (:1,:2,:3,:4,:5,:6,:7)", group)
        connection.commit()
    cursor.execute("BEGIN DBMS_STATS.GATHER_SCHEMA_STATS(ownname => 'BRISA_OWNER', options => 'GATHER AUTO'); END;")
    cursor.execute("BEGIN DBMS_SCHEDULER.RUN_JOB('BRISA_OPS.J_ESTADISTICAS', TRUE); END;")
    connection.commit()


def verify(connection: oracledb.Connection) -> None:
    cursor = connection.cursor()
    for table in ("PRODUCTOS", "TALLAS_STOCK", "SINONIMOS", "CLIENTES", "HISTORIAL_BUSQUEDAS", "PRODUCTOS_VEC", "PREGUNTAS_PRUEBA", "PREGUNTAS_RELEVANTES"):
        print(f"{table}={cursor.execute(f'SELECT COUNT(*) FROM BRISA_OWNER.{table}').fetchone()[0]}")
    print(f"TALLAS_STOCK_ZERO={cursor.execute('SELECT COUNT(*) FROM BRISA_OWNER.TALLAS_STOCK WHERE stock = 0').fetchone()[0]}")
    history_columns = "SELECT LISTAGG(column_name, ',') WITHIN GROUP (ORDER BY column_id) FROM dba_tab_columns WHERE owner = 'BRISA_OWNER' AND table_name = 'HISTORIAL_BUSQUEDAS' AND column_name IN ('CLIENTE_ID','FECHA_BUSQUEDA','TEXTO_BUSQUEDA','SIN_RESULTADOS')"
    primary_keys = "SELECT COUNT(*) FROM dba_indexes WHERE owner = 'BRISA_OWNER' AND index_name IN ('PK_PRODUCTOS','PK_TALLAS_STOCK','PK_SINONIMOS','PK_CLIENTES','PK_HISTORIAL','PK_PRODUCTOS_VEC','PK_PREGUNTAS','PK_RELEVANTES') AND tablespace_name = 'BRISA_IDX'"
    print(f"HISTORIAL_COLUMNS={cursor.execute(history_columns).fetchone()[0]}")
    print(f"PK_INDEX_TABLESPACES={cursor.execute(primary_keys).fetchone()[0]}")


def main() -> None:
    parser = argparse.ArgumentParser()
    parser.add_argument("--porcentaje", type=float, default=100.0, choices=(1.0, 100.0))
    parser.add_argument("--cargar", action="store_true")
    parser.add_argument("--reiniciar", action="store_true", help="borra los datos de F2 antes de cargar")
    parser.add_argument("--verificar", action="store_true", help="muestra los recuentos de las tablas de F2")
    parser.add_argument("--preguntas", default="tests/preguntas.csv")
    args = parser.parse_args()
    random.seed(SEED)
    questions, relevant = csv_questions(Path(args.preguntas), max(1, round(TOTAL_PRODUCTOS * args.porcentaje / 100)))
    count = max(1, round(TOTAL_PRODUCTOS * args.porcentaje / 100))
    print(f"Semilla={SEED}; productos={count}; preguntas=200; catalog_hash={catalog_hash(count)}")
    if args.cargar:
        with connect() as connection:
            if args.reiniciar:
                clear(connection)
            load(connection, count, questions, relevant)
            print("Carga completada con COMMIT por lote")
    if args.verificar:
        with connect() as connection:
            verify(connection)


if __name__ == "__main__":
    main()
