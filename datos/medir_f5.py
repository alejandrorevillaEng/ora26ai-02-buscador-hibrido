#!/usr/bin/env python3
"""Measure one critical F5 search, including latency, reads and its plan."""

from __future__ import annotations

import argparse
import array
import os
import statistics
import time

from buscar import cargar_modelo, conectar, generar_embedding, buscar


QUERY = "pantalon vaquro azl"
SIZE = "M"


def reads(connection) -> int:
    cursor = connection.cursor()
    cursor.execute(
        """
        SELECT m.value
          FROM v$mystat m
          JOIN v$statname n ON n.statistic# = m.statistic#
         WHERE n.name = 'session logical reads'
        """
    )
    return int(cursor.fetchone()[0])


def run(connection, embedding, count: int) -> tuple[list[float], int]:
    timings: list[float] = []
    before = reads(connection)
    for _ in range(count):
        started = time.perf_counter_ns()
        buscar(connection, QUERY, SIZE, embedding)
        timings.append((time.perf_counter_ns() - started) / 1_000_000)
    return timings, reads(connection) - before


def percentile(values: list[float], fraction: float) -> float:
    return statistics.quantiles(values, n=100, method="inclusive")[int(fraction * 100) - 1]


def plan(connection) -> None:
    cursor = connection.cursor()
    cursor.execute("ALTER SESSION SET STATISTICS_LEVEL = ALL")
    buscar(connection, QUERY, SIZE, CURRENT_EMBEDDING)
    cursor.execute(
        """
        SELECT sql_id, child_number
          FROM v$sql
         WHERE UPPER(sql_text) LIKE '%CANDIDATOS_LEXICOS%'
           AND UPPER(sql_text) NOT LIKE '%FROM V$SQL%'
         ORDER BY last_active_time DESC
         FETCH FIRST 1 ROW ONLY
        """
    )
    row = cursor.fetchone()
    if not row:
        print("PLAN no localizado: no apareció SQL con CANDIDATOS_LEXICOS en V$SQL")
        return
    sql_id, child_number = row
    print(f"PLAN sql_id={sql_id} child_number={child_number}")
    cursor.execute(
        "SELECT plan_table_output FROM TABLE(DBMS_XPLAN.DISPLAY_CURSOR(:1, :2, 'ALLSTATS LAST'))",
        [sql_id, child_number],
    )
    for line, in cursor:
        print(line)


def main() -> None:
    parser = argparse.ArgumentParser()
    parser.add_argument("--usuario", default="sys")
    parser.add_argument("--variable-password", default="ORACLE_PWD")
    args = parser.parse_args()

    global CURRENT_EMBEDDING
    model = cargar_modelo()
    CURRENT_EMBEDDING = generar_embedding(model, QUERY)
    connection = conectar(args.usuario, args.variable_password)
    try:
        for _ in range(5):
            buscar(connection, QUERY, SIZE, CURRENT_EMBEDDING)
        warm, warm_reads = run(connection, CURRENT_EMBEDDING, 100)
        connection.cursor().execute("ALTER SYSTEM FLUSH BUFFER_CACHE")
        cold, cold_reads = run(connection, CURRENT_EMBEDDING, 100)
        print(f"query={QUERY!r} talla={SIZE}")
        print(f"warm_p50_ms={statistics.median(warm):.3f}")
        print(f"warm_p95_ms={percentile(warm, 0.95):.3f}")
        print(f"warm_logical_reads_total={warm_reads}")
        print(f"warm_logical_reads_per_search={warm_reads / 100:.3f}")
        print(f"cold_p50_ms={statistics.median(cold):.3f}")
        print(f"cold_p95_ms={percentile(cold, 0.95):.3f}")
        print(f"cold_logical_reads_total={cold_reads}")
        print(f"cold_logical_reads_per_search={cold_reads / 100:.3f}")
        plan(connection)
    finally:
        connection.close()


if __name__ == "__main__":
    main()
