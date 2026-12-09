# Matriz de trazabilidad

Requisito → decisión → tema → fase → evidencia. Se completa fase a fase: al final, ninguna fila puede tener la evidencia vacía.
Las filas marcadas con **(B)** las cierra E048 en su ADR o su fase.

## Cifras del caso

| Requisito | Decisión | Tema | Fase | ADR | Evidencia |
|---|---|---|---|---|---|
| 50 búsquedas simultáneas | READ COMMITTED (con MVCC quien lee no espera), y actualización del catálogo en lotes de 200 con COMMIT, ordenados por id | T8 | F6 | ADR-004 | `evidencias/F6/…` |
| Respuesta < 200 ms (p95) | (B) Índices HNSW, CONTEXT y B-tree de filtros; estadísticas tras cambios relevantes; consulta híbrida dentro de Oracle y `TARGET ACCURACY` elegido entre 90/95/99 mediante medición | T6 | F5 | ADR-003 | `evidencias/F5/…` |
| Recall@10 ≥ 90 % y «sin resultados» < 5 % | (B) Nombre + descripción vectorizados con MiniLM multilingüe de 384 dimensiones; Oracle Text `fuzzy` + HNSW + RRF equilibrado (k = 60, top-50 de cada lado) | T10 | F4 | ADR-002 | `evidencias/F4/…` |
| 80.000 productos | (B) Generador con semilla 42, carga por lotes y estadísticas. Espacio en 3 tablespaces con máximo y alerta al 80/90 % | T5 | F2–F3 | ADR-001 | `evidencias/F2/F2-datos.txt`, `evidencias/F3/F3-operacion.txt` |
| Solución < 1 GB | Máximo por tablespace, alerta de espacio y previsión de crecimiento en `arquitectura.md` | T5 | F2–F3 | ADR-001 | `evidencias/F2/F2-datos.txt`, `evidencias/F3/F3-operacion.txt` |
| Confidencialidad del historial | Historial en una tabla aparte, vista de agregados para el analista, Data Redaction sobre `cliente_id` y un rol mínimo por actor | T7 | F7 | ADR-005 | `evidencias/F7/…` |
| RGPD | Retención del historial de 6 meses con purga automática, y auditoría unificada de los accesos al historial (90 días) | T7 | F7 | ADR-005 | `evidencias/F7/…` |
| RPO 24 h / RTO 1 h | ARCHIVELOG, RMAN completo diario + archivelogs, Data Pump y simulacro cronometrado de pérdida del índice vectorial | T9 | F8 | ADR-006 | `evidencias/F8/…` |
| Entorno reproducible | `desplegar.sh` levanta todo desde cero, `verificar.sh` lo comprueba, y la imagen va fijada por digest | T5 | F1 | — | `evidencias/F1/F1-entorno.txt` ✅ |

## Requisitos funcionales

| Requisito | Decisión | Tema | Fase | ADR | Evidencia |
|---|---|---|---|---|---|
| RF1 · 10 productos ordenados por relevancia | (B) Puntuación RRF y `FETCH FIRST 10 ROWS ONLY` | T10 | F4 | ADR-002 | `evidencias/F4/…` |
| RF2 · Erratas y sinónimos | (B) `fuzzy` de Oracle Text para las erratas y embeddings para los sinónimos | T10 | F4 | ADR-002 | `evidencias/F4/…` |
| RF3 · Filtro de talla y stock | (B) Filtros en la misma consulta híbrida, normalmente después de RRF, con sobrecaptura o filtrado previo cuando el filtro sea muy selectivo | T6/T10 | F4–F5 | ADR-002/003 | `evidencias/F4/…` |
| RF4 · Registrar las búsquedas sin resultados | Insertar en `HISTORIAL_BUSQUEDAS` con una marca de «sin resultados», y el analista lo ve agregado | T7/T10 | F4/F7 | ADR-005 | `evidencias/F7/…` |
| RF5 · Origen de cada resultado (léxico, semántico o ambos) | (B) Columna de origen calculada en la fusión RRF | T10 | F4 | ADR-002 | `evidencias/F4/…` |

## Criterios de aceptación

| CA | Decisión | Tema | Fase | ADR | Evidencia |
|---|---|---|---|---|---|
| CA1 · Recall@10 ≥ 90 % | (B) Búsqueda híbrida medida sobre las 200 consultas | T10 | F4 | ADR-002 | `aceptacion.sh` |
| CA2 · Sin resultados < 5 % | (B) La semántica siempre devuelve vecinos y la léxica con `fuzzy` recupera las erratas | T10 | F4 | ADR-002 | `aceptacion.sh` |
| CA3 · p95 < 200 ms con 50 | Índices (B) + READ COMMITTED y lotes cortos (A) | T6/T8 | F5–F6 | ADR-003/004 | `aceptacion.sh` |
| CA4 · 0 productos sin stock o sin la talla pedida | Filtro en la consulta (B) y lectura consistente con MVCC durante la actualización (A) | T8/T10 | F4/F6 | ADR-002/004 | `aceptacion.sh` |
| CA5 · RTO ≤ 1 h y recall ±1 % | Simulacro cronometrado: reconstruir frente a restaurar | T9 | F8 | ADR-006 | `aceptacion.sh` |
| CA6 · +20 puntos frente a solo léxica | (B) Comparar las variantes léxica, semántica e híbrida en erratas y sinónimos | T10 | F4 | ADR-002 | `aceptacion.sh` |
