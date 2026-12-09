"""scripts/carga.py: prueba de concurrencia del ADR-004 (F6).

Lanza N sesiones que buscan a la vez durante unos segundos y mide la latencia de cada búsqueda
(p50, p95, máximo y búsquedas por segundo). Con --conflicto, a la vez el responsable de catálogo
actualiza 2.000 productos en lotes de 200 con COMMIT, en orden de producto_id, y se comprueba:
  - CA4: ninguna búsqueda con filtro de talla devuelve un producto sin stock en esa talla;
  - que ninguna búsqueda queda bloqueada (muestreo de V$SESSION.BLOCKING_SESSION);
  - el undo generado (undo change vector size) y si aparece algún ORA-01555.
Al terminar, el catálogo vuelve exactamente a sus valores originales.

Modos de búsqueda:
  provisional  consulta filtrada sobre PRODUCTOS y TALLAS_STOCK, como CATALOGO1. Sirve para probar la
               herramienta mientras no existe el buscador de F4. NO es la medida de CA3.
  buscar       el procedimiento BUSCAR de F4, como BRISA_APP (la cuenta real de la aplicación).
               La llamada está en SQL_BUSCAR: hay que ajustarla a la firma que defina F4.

Uso (desde la raíz del repositorio, mejor con scripts/carga.sh):
  python scripts/carga.py --modo provisional --sesiones 1,10,25,50 --segundos 15
  python scripts/carga.py --modo provisional --sesiones 50 --segundos 30 --conflicto
La última línea de la salida es el p95 (ms) del último nivel: así la puede usar tests/ca3.sh.
"""
from __future__ import annotations

import argparse
import collections
import csv
import os
import random
import statistics
import threading
import time
from pathlib import Path

import oracledb

DSN = f"localhost:{os.environ.get('PUERTO', '1502')}/iapdb"
LOTE = 200                 # ADR-004: filas por COMMIT
PRODUCTOS_A_ACTUALIZAR = 2000
TALLAS = ("XS", "S", "M", "L", "XL")

# Modo provisional: mismo filtro que exige RF3 (talla pedida y stock > 0), sin la parte de IA.
SQL_PROVISIONAL = """
SELECT p.producto_id
  FROM brisa_owner.productos p
 WHERE p.categoria = :categoria AND p.color = :color
   AND (:talla IS NULL OR EXISTS (SELECT 1 FROM brisa_owner.tallas_stock t
                                   WHERE t.producto_id = p.producto_id AND t.talla = :talla AND t.stock > 0))
 ORDER BY p.producto_id
 FETCH FIRST 10 ROWS ONLY"""

# Modo buscar (F4). AJUSTAR a la firma real de BUSCAR cuando exista. Se espera que devuelva un cursor
# cuya primera columna sea producto_id.
SQL_BUSCAR = "BEGIN :cur := brisa_owner.buscar(:texto, :talla); END;"


def conectar(usuario: str, clave: str, sysdba: bool = False) -> oracledb.Connection:
    modo = oracledb.AUTH_MODE_SYSDBA if sysdba else oracledb.AUTH_MODE_DEFAULT
    return oracledb.connect(user=usuario, password=clave, dsn=DSN, mode=modo)


def leer_preguntas(ruta: Path) -> list[dict]:
    with ruta.open(encoding="utf-8") as f:
        return [fila for fila in csv.DictReader(f) if fila["tipo"] != "trampa"]


def percentil(valores: list[float], p: float) -> float:
    if not valores:
        return float("nan")
    orden = sorted(valores)
    k = max(0, min(len(orden) - 1, round(p / 100 * len(orden) + 0.5) - 1))
    return orden[k]


class Buscador(threading.Thread):
    """Una sesión de cliente: busca sin parar hasta que se le diga que pare."""

    def __init__(self, args, preguntas, fin: threading.Event, verificador):
        super().__init__(daemon=True)
        self.args, self.preguntas, self.fin, self.verificador = args, preguntas, fin, verificador
        self.latencias: list[float] = []
        self.errores: list[str] = []
        self.rng = random.Random()

    def run(self):
        try:
            if self.args.modo == "buscar":
                con = conectar("brisa_app", os.environ["BRISA_APP_PWD"])
            else:
                con = conectar("catalogo1", os.environ["PRUEBAS_PWD"])
            cur = con.cursor()
            while not self.fin.is_set():
                q = self.rng.choice(self.preguntas)
                talla = q["talla"] or None
                scn = self.verificador.scn() if (self.args.conflicto and talla) else None
                t0 = time.perf_counter()
                ids = self.buscar(con, cur, q, talla)
                self.latencias.append((time.perf_counter() - t0) * 1000)
                if scn and ids:
                    self.verificador.comprobar(ids, talla, scn)
            con.close()
        except Exception as e:  # noqa: BLE001 — se informa en el resumen
            self.errores.append(str(e).splitlines()[0])

    def buscar(self, con, cur, q, talla):
        if self.args.modo == "buscar":
            ref = con.cursor()
            cur.execute(SQL_BUSCAR, cur=ref, texto=q["consulta"], talla=talla)
            return [fila[0] for fila in ref.fetchall()]
        palabras = q["consulta"].split()
        categoria = palabras[0] if palabras[0] in ("camiseta", "pantalon", "vestido", "chaqueta",
                                                   "falda", "abrigo", "sudadera", "camisa") else "chaqueta"
        color = next((p for p in palabras if p in ("rojo", "azul", "negro", "verde", "blanco", "beige",
                                                   "gris", "rosa")), "azul")
        cur.execute(SQL_PROVISIONAL, categoria=categoria, color=color, talla=talla)
        return [fila[0] for fila in cur.fetchall()]


class Verificador:
    """CA4: comprueba con una consulta AS OF SCN que cada producto devuelto tenía stock en la talla
    pedida al empezar la búsqueda. Como la actualización solo baja stock a 0 (nunca lo sube), si ya
    era 0 entonces, también lo era cuando se ejecutó la búsqueda: es un fallo real, no un falso positivo."""

    def __init__(self):
        self.con = conectar("sys", os.environ["ORACLE_PWD"], sysdba=True)
        self.lock = threading.Lock()
        self.comprobadas = 0
        self.violaciones: list[tuple] = []

    def scn(self) -> int:
        with self.lock:
            return self.con.cursor().execute(
                "SELECT current_scn FROM v$database").fetchone()[0]

    def comprobar(self, ids, talla, scn):
        marcas = ",".join(f":{i + 2}" for i in range(len(ids)))   # :1 es la talla
        sql = (f"SELECT producto_id FROM brisa_owner.tallas_stock AS OF SCN {int(scn)} "
               f"WHERE talla = :1 AND stock = 0 AND producto_id IN ({marcas})")
        with self.lock:
            malos = self.con.cursor().execute(sql, [talla, *ids]).fetchall()
            self.comprobadas += 1
            self.violaciones.extend((talla, m[0]) for m in malos)


class Catalogo(threading.Thread):
    """El responsable de catálogo: 2.000 productos, lotes de 200 con COMMIT, en orden de producto_id.
    Cambia el precio de todos y deja a 0 el stock de una talla en la mitad. Guarda los valores
    originales para restaurarlos al final."""

    def __init__(self):
        super().__init__(daemon=True)
        self.lotes = 0
        self.segundos = 0.0
        self.originales_precio: list[tuple] = []
        self.originales_stock: list[tuple] = []
        self.error = ""

    def run(self):
        try:
            con = conectar("catalogo2", os.environ["PRUEBAS_PWD"])
            cur = con.cursor()
            ids = [r[0] for r in cur.execute(
                "SELECT producto_id FROM brisa_owner.productos ORDER BY producto_id "
                "FETCH FIRST :n ROWS ONLY", n=PRODUCTOS_A_ACTUALIZAR)]
            t0 = time.perf_counter()
            for i in range(0, len(ids), LOTE):
                lote = ids[i:i + LOTE]
                marcas = ",".join(f":{k + 1}" for k in range(len(lote)))
                self.originales_precio += cur.execute(
                    f"SELECT precio, producto_id FROM brisa_owner.productos WHERE producto_id IN ({marcas})", lote).fetchall()
                cur.execute(f"UPDATE brisa_owner.productos SET precio = precio * 0.9 WHERE producto_id IN ({marcas})", lote)
                mitad = [p for p in lote if p % 2 == 0]
                for p in mitad:
                    talla = TALLAS[p % 5]
                    self.originales_stock += cur.execute(
                        "SELECT stock, producto_id, talla FROM brisa_owner.tallas_stock WHERE producto_id = :p AND talla = :t",
                        p=p, t=talla).fetchall()
                cur.executemany("UPDATE brisa_owner.tallas_stock SET stock = 0 WHERE producto_id = :1 AND talla = :2",
                                [(p, TALLAS[p % 5]) for p in mitad])
                con.commit()
                self.lotes += 1
                time.sleep(0.2)   # un operador real no actualiza en bucle cerrado
            self.segundos = time.perf_counter() - t0
            con.close()
        except Exception as e:  # noqa: BLE001
            self.error = str(e).splitlines()[0]

    def restaurar(self):
        con = conectar("catalogo2", os.environ["PRUEBAS_PWD"])
        cur = con.cursor()
        for i in range(0, len(self.originales_precio), LOTE):
            cur.executemany("UPDATE brisa_owner.productos SET precio = :1 WHERE producto_id = :2",
                            self.originales_precio[i:i + LOTE])
            con.commit()
        for i in range(0, len(self.originales_stock), LOTE):
            cur.executemany("UPDATE brisa_owner.tallas_stock SET stock = :1 WHERE producto_id = :2 AND talla = :3",
                            self.originales_stock[i:i + LOTE])
            con.commit()
        con.close()


def vigilar_bloqueos(fin: threading.Event, muestras: list):
    """Cada 0,5 s cuenta las sesiones esperando un bloqueo de FILA (enq: TX - row lock contention),
    que es lo que estudia ADR-004. Otras esperas también rellenan BLOCKING_SESSION (cursores, latches)
    pero no son bloqueos entre transacciones; esas se resumen aparte como «espera principal»."""
    con = conectar("sys", os.environ["ORACLE_PWD"], sysdba=True)
    cur = con.cursor()
    while not fin.is_set():
        fila = cur.execute("""
            SELECT COUNT(CASE WHEN username IN ('BRISA_APP','CATALOGO1') AND event LIKE 'enq: TX%' THEN 1 END),
                   COUNT(CASE WHEN username = 'CATALOGO2' AND event LIKE 'enq: TX%' THEN 1 END),
                   MAX(CASE WHEN username IN ('BRISA_APP','CATALOGO1') AND state = 'WAITING'
                             AND wait_class <> 'Idle' THEN event END)
              FROM v$session""").fetchone()
        muestras.append(fila)
        time.sleep(0.5)
    con.close()


def undo() -> tuple:
    """Undo generado (estadística acumulada del PDB; se resta antes y después) y ORA-01555 registrados."""
    con = conectar("sys", os.environ["ORACLE_PWD"], sysdba=True)
    fila = con.cursor().execute("""
        SELECT (SELECT value FROM v$con_sysstat
                 WHERE name = 'undo change vector size' AND con_id = SYS_CONTEXT('USERENV', 'CON_ID')),
               (SELECT NVL(SUM(ssolderrcnt), 0) FROM v$undostat)
          FROM dual""").fetchone()
    con.close()
    return fila


def nivel(args, preguntas, sesiones: int) -> dict:
    fin = threading.Event()
    verificador = Verificador() if args.conflicto else None
    buscadores = [Buscador(args, preguntas, fin, verificador) for _ in range(sesiones)]
    catalogo = Catalogo() if args.conflicto else None
    muestras: list = []
    vigia = threading.Thread(target=vigilar_bloqueos, args=(fin, muestras), daemon=True)
    undo_antes = undo() if args.conflicto else None
    vigia.start()
    for b in buscadores:
        b.start()
    time.sleep(1)                     # que todas las sesiones estén conectadas
    if catalogo:
        catalogo.start()
    time.sleep(args.segundos)
    if catalogo:
        catalogo.join()               # que termine los 2.000 productos aunque pase del tiempo
    fin.set()
    for b in buscadores:
        b.join()
    vigia.join()
    lat = [x for b in buscadores for x in b.latencias]
    errores = [e for b in buscadores for e in b.errores]
    r = {
        "sesiones": sesiones, "busquedas": len(lat),
        "p50": percentil(lat, 50), "p95": percentil(lat, 95), "max": max(lat) if lat else float("nan"),
        "por_seg": len(lat) / args.segundos, "errores": errores,
        "bloqueadas_max": max((m[0] for m in muestras), default=0),
        "catalogo_bloqueado_max": max((m[1] for m in muestras), default=0),
        "espera": (lambda c: c.most_common(1)[0][0] if c else "CPU")(
            collections.Counter(m[2] for m in muestras if m[2])),
    }
    if catalogo:
        r["catalogo"] = catalogo
        r["ca4_comprobadas"] = verificador.comprobadas
        r["ca4_violaciones"] = verificador.violaciones
        despues = undo()
        r["undo"] = ((despues[0] - undo_antes[0]) / 1048576, despues[1] - undo_antes[1])
        catalogo.restaurar()
    return r


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--modo", choices=("provisional", "buscar"), default="provisional")
    ap.add_argument("--sesiones", default="1,10,25,50")
    ap.add_argument("--segundos", type=int, default=15)
    ap.add_argument("--conflicto", action="store_true", help="actualizar el catálogo a la vez (ADR-004)")
    ap.add_argument("--preguntas", default="tests/preguntas.csv")
    args = ap.parse_args()
    preguntas = leer_preguntas(Path(args.preguntas))

    print(f"Modo {args.modo}{' (PROVISIONAL: no es la medida de CA3)' if args.modo == 'provisional' else ''}; "
          f"{args.segundos} s por nivel; conflicto con el catálogo: {'sí' if args.conflicto else 'no'}")
    print(f"{'sesiones':>8} {'búsquedas':>9} {'p50 ms':>8} {'p95 ms':>8} {'máx ms':>8} {'búsq/s':>7} "
          f"{'bloq. fila':>10} {'errores':>7}  espera principal")
    ultimo = None
    for n in [int(x) for x in args.sesiones.split(",")]:
        r = nivel(args, preguntas, n)
        print(f"{r['sesiones']:>8} {r['busquedas']:>9} {r['p50']:>8.1f} {r['p95']:>8.1f} {r['max']:>8.1f} "
              f"{r['por_seg']:>7.1f} {r['bloqueadas_max']:>10} {len(r['errores']):>7}  {r['espera']}")
        for e in sorted(set(r["errores"]))[:3]:
            print(f"         error: {e}")
        if args.conflicto:
            c = r["catalogo"]
            print(f"  Catálogo: {c.lotes} lotes de {LOTE} en {c.segundos:.1f} s {('ERROR ' + c.error) if c.error else ''}"
                  f"; esperas del catálogo por bloqueo (máx. a la vez): {r['catalogo_bloqueado_max']}")
            print(f"  Undo generado: {r['undo'][0]:.2f} MB; ORA-01555 (snapshot too old) nuevos: {r['undo'][1]}")
            print(f"  CA4: {r['ca4_comprobadas']} búsquedas con talla comprobadas AS OF SCN; "
                  f"productos sin stock devueltos: {len(r['ca4_violaciones'])}")
            print("  Catálogo restaurado a sus valores originales")
        ultimo = r
    print(f"{ultimo['p95']:.1f}")


if __name__ == "__main__":
    main()
