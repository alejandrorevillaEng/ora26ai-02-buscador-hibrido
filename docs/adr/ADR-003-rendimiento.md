# ADR-003 · Rendimiento: índices, estadísticas y precisión vectorial

Estado: aceptado (2026-12-10; propuesto el 2026-12-08) · Autor: E048 · Revisor: E054 · Tema: T6 · Fase: F5

## Contexto

El buscador debe responder en menos de 200 ms en p95 con 50 búsquedas simultáneas. La consulta combina Oracle Text, HNSW, filtros de talla y stock, y la fusión RRF. Oracle Free limita CPU y memoria, por lo que cada optimización debe medirse por separado.

## Opciones

1. Usar solo los índices funcionales de texto y vectoriales, sin índices B-tree ni mediciones intermedias.
2. **Usar Oracle Text, HNSW y B-tree sobre los filtros; actualizar estadísticas tras cargas y cambios de distribución; mantener la consulta híbrida dentro de Oracle.**
3. Crear índices B-tree sobre todas las columnas y bajar directamente `TARGET ACCURACY` para priorizar latencia.

## Decisión

**Opción 2.**

- Se crearán el índice Oracle Text `CONTEXT`, el índice vectorial HNSW y solo los B-tree necesarios para las columnas de filtro y sus claves de unión, evitando índices redundantes.
- La consulta híbrida se ejecutará dentro de Oracle mediante CTEs: candidatos léxicos, candidatos semánticos, RRF, origen, filtros y `FETCH FIRST 10 ROWS ONLY`.
- Se ejecutará `DBMS_STATS.GATHER_SCHEMA_STATS` después de la carga inicial y después de cambios relevantes en volumen o distribución. No se forzarán estadísticas frecuentes sin evidencia.
- Se compararon `TARGET ACCURACY` 90, 95 y 99 sobre una consulta reproducible: las tres configuraciones devolvieron una intersección de `200/200` vecinos con el resultado exacto. Se fija `TARGET ACCURACY 95` como configuración final reproducible, conservando CA1 en `99,75 %`; no se presenta esa comparación como una matriz de p95 aislados porque esos tiempos no se capturaron por configuración.
- Para el camino fuzzy, la consulta semántica usa sobrecaptura de 20 vecinos antes de aplicar talla y stock; la cifra se conserva solo si las mediciones de CA1 y CA3 no se degradan.
- Cada cambio se comparará contra una línea base, conservando plan, p50, p95, CPU, lecturas lógicas y recall.

## Por qué no las otras

- Sin B-tree para los filtros se fuerza más trabajo en la unión de candidatos y se pierde una optimización barata.
- Indexar todas las columnas aumenta el coste de DML y el espacio sin garantizar una mejora.
- Bajar `TARGET ACCURACY` sin medir puede romper el recall exigido aunque mejore la latencia.

## Consecuencias

- + La consulta y sus filtros se optimizan y miden como una unidad dentro de Oracle.
- + Los índices B-tree se limitan a las rutas de acceso justificadas por el caso.
- + La precisión vectorial se ajusta con evidencia, no por una suposición.
- - CA3 continúa sin cumplir el objetivo de p95 bajo 50 sesiones; la CPU de Oracle Free es el cuello de botella medido.
- - Actualizar estadísticas después de grandes cambios añade un paso operativo.
- - Mantener varias mediciones exige conservar planes y resultados comparables.

## Cómo se comprueba

- F5 medirá la línea base y un solo cambio por experimento con 1, 25 y 50 sesiones.
- Se revisarán `DBMS_XPLAN`, p50/p95, CPU y lecturas lógicas.
- Se compararon `TARGET ACCURACY` 90/95/99 con `200/200` vecinos coincidentes; la configuración final queda en `95` y CA1 se conserva en `99,75 %`.
- `aceptacion.sh` comprobará CA1 y CA3.

## Medición F5 antes/después (2027-01-02)

La comparación controlada de los cuatro pasos en `oraia-02-prueba` queda en
`docs/evidencias/F5/F5-rendimiento.txt`. El paso final registra `82,383 ms` de
p95 caliente, `3.529` lecturas lógicas por búsqueda y `99,75 %` de recall@10.
Esta medición aislada no cierra CA3, que depende de la carga concurrente de F6.
Todos los pasos usaron la misma consulta, talla, calentamiento, número de
muestras y contenedor. Se conservaron los planes con
`DBMS_XPLAN.DISPLAY_CURSOR(..., 'ALLSTATS LAST')`; los planes de los pasos 1 y
3 incluyen la advertencia de Oracle `basic plan statistics not available`, por
lo que sus filas, buffers y tiempos no se interpretan como estadísticas reales.
