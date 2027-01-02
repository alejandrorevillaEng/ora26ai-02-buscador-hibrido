# Matriz de trazabilidad

Requisito → decisión → tema → fase → evidencia. Se completa fase a fase: al final, ninguna fila puede tener la evidencia vacía.
Las filas marcadas con **(B)** las cierra E048 en su ADR o su fase.

## Cifras del caso

| Requisito | Decisión | Tema | Fase | ADR | Evidencia |
|---|---|---|---|---|---|
| 50 búsquedas simultáneas | READ COMMITTED (con MVCC quien lee no espera), y actualización del catálogo en lotes de 200 con COMMIT, ordenados por id | T8 | F6 | ADR-004 | `evidencias/F6/F6-carga-buscar.txt`, `evidencias/F6/F6-diagnostico-filtro.txt` |
| Respuesta < 200 ms (p95) | (B) Índices HNSW, CONTEXT y B-tree de filtros; estadísticas tras cambios relevantes; consulta híbrida dentro de Oracle y `TARGET ACCURACY` 95 | T6 | F5 | ADR-003 | `evidencias/F5/F5-antes-despues.txt`, `evidencias/F6/F6-carga-buscar.txt` |
| Recall@10 ≥ 90 % y «sin resultados» < 5 % | (B) Nombre + descripción vectorizados con MiniLM multilingüe de 384 dimensiones; Oracle Text `fuzzy` + HNSW + RRF equilibrado (k = 60). La rama léxica obtiene hasta 200 candidatos y la semántica hasta 20; tras filtrar quedan como máximo 50 por rama | T10 | F4 | ADR-002 | `evidencias/F4/F4-variantes.txt` |
| 80.000 productos | (B) Generador con semilla 42, carga por lotes y estadísticas. Espacio en 3 tablespaces con máximo y alerta al 80/90 % | T5 | F2–F3 | ADR-001 | `evidencias/F2/F2-datos.txt`, `evidencias/F3/F3-operacion.txt` |
| Solución < 1 GB | Máximo por tablespace, alerta de espacio y previsión de crecimiento en `arquitectura.md` | T5 | F2–F3 | ADR-001 | `evidencias/F2/F2-datos.txt`, `evidencias/F3/F3-operacion.txt` |
| Confidencialidad del historial | Historial en una tabla aparte, vista de agregados para el analista, Data Redaction sobre `cliente_id` y un rol mínimo por actor | T7 | F7 | ADR-005 | `evidencias/F7/F7-acceso.txt`, `evidencias/F7/F7-privilegios.txt` |
| RGPD | Retención del historial de 6 meses con purga automática, y auditoría unificada de los accesos al historial (90 días) | T7 | F7 | ADR-005 | `evidencias/F7/F7-acceso.txt`, `evidencias/F7/F7-privilegios.txt` |
| RPO 24 h / RTO 1 h | ARCHIVELOG, RMAN completo diario + archivelogs, Data Pump y simulacro cronometrado de pérdida del índice vectorial | T9 | F8 | ADR-006 | `evidencias/F8/F8-simulacro.txt`, `evidencias/F8/F8-texto.txt` |
| Entorno reproducible | `desplegar.sh` levanta todo desde cero, `verificar.sh` lo comprueba, y la imagen va fijada por digest | T5 | F1 | — | `evidencias/F1/F1-entorno.txt` ✅ |

## Requisitos funcionales

| Requisito | Decisión | Tema | Fase | ADR | Evidencia |
|---|---|---|---|---|---|
| RF1 · 10 productos ordenados por relevancia | (B) Puntuación RRF y `FETCH FIRST 10 ROWS ONLY` | T10 | F4 | ADR-002 | `evidencias/F4/F4-ia.txt` |
| RF2 · Erratas y sinónimos | (B) `fuzzy` de Oracle Text para las erratas; la tabla `SINONIMOS` resuelve los sinónimos antes de elegir la rama | T10 | F4 | ADR-002 | `evidencias/F4/F4-variantes.txt` |
| RF3 · Filtro de talla y stock | (B) Se obtienen hasta 200 candidatos léxicos y 20 semánticos; talla y stock se filtran antes de RRF, dejando como máximo 50 candidatos por rama | T6/T10 | F4–F5 | ADR-002/003 | `evidencias/F4/F4-variantes.txt`, `evidencias/F6/F6-carga-buscar.txt`, `evidencias/F6/F6-diagnostico-filtro.txt` |
| RF4 · Registrar las búsquedas sin resultados | Insertar en `HISTORIAL_BUSQUEDAS` con una marca de «sin resultados», y el analista lo ve agregado | T7/T10 | F4/F7 | ADR-005 | `evidencias/F4/F4-rf4.txt`, `evidencias/F7/F7-acceso.txt` |
| RF5 · Origen de cada resultado (léxico, semántico o ambos) | (B) Columna de origen calculada en la fusión RRF | T10 | F4 | ADR-002 | `evidencias/F4/F4-ia.txt` |

## Criterios de aceptación

| CA | Decisión | Tema | Fase | ADR | Evidencia |
|---|---|---|---|---|---|
| CA1 · Recall@10 ≥ 90 % | (B) Búsqueda híbrida medida sobre las 200 consultas | T10 | F4 | ADR-002 | `evidencias/F4/F4-variantes.txt` |
| CA2 · Sin resultados < 5 % | (B) La semántica devuelve vecinos y la léxica con `fuzzy` recupera las erratas | T10 | F4 | ADR-002 | `evidencias/F4/F4-variantes.txt` |
| CA3 · p95 < 200 ms con 50 | Índices (B) + READ COMMITTED y lotes cortos (A); el objetivo no se cumple en la medición final | T6/T8 | F5–F6 | ADR-003/004 | `evidencias/F5/F5-rendimiento.txt`, `evidencias/F6/F6-carga-buscar.txt` |
| CA4 · 0 productos sin stock o sin la talla pedida | Filtro en la consulta (B) y lectura consistente con MVCC durante la actualización (A) | T8/T10 | F4/F6 | ADR-002/004 | `evidencias/F6/F6-carga-buscar.txt` |
| CA5 · RTO ≤ 1 h y recall ±1 % | Simulacro cronometrado: reconstruir frente a restaurar | T9 | F8 | ADR-006 | `evidencias/F8/F8-simulacro.txt` |
| CA6 · +20 puntos frente a solo léxica | (B) Comparar las variantes léxica, semántica e híbrida en erratas y sinónimos | T10 | F4 | ADR-002 | `evidencias/F4/F4-variantes.txt` |
