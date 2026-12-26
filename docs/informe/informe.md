---
title: "Buscador híbrido del catálogo · Informe de entrega"
subtitle: "Proyecto 02 · E048 y E054"
date: "2026-12-12"
---

# 1. Resumen ejecutivo

Se ha construido un buscador híbrido dentro de Oracle AI Database 26ai Free.
Combina Oracle Text para coincidencias léxicas, embeddings MiniLM multilingües
de 384 dimensiones, un índice vectorial HNSW y fusión RRF. La consulta aplica
los filtros de talla y stock antes de devolver el top diez.

La solución mejora la calidad y la seguridad del buscador, pero el criterio de
latencia con 50 clientes no se cumple en la aceptación final. El problema de
partida era que el 18 % de las búsquedas de la tienda terminaban sin
resultados. Esta conclusión es deliberada: se conservan todas las mediciones,
incluidas las diferencias entre contenedores, y no se genera E09 porque faltan
seis PASS.

**Recomendación final.** Mantener el buscador por sus mejoras de calidad,
stock, seguridad y recuperación, pero no declarar CA3 conforme ni ocultar su
coste. Antes de producción debe abordarse la latencia bajo carga con un cambio
concreto, medido y revisado; mientras tanto, la edición Free y su límite de
CPU son un riesgo explícito.

## Resultado de aceptación

| Criterio | Objetivo | Resultado final | Estado |
|---|---:|---:|---|
| CA1 · Recall@10 | >= 90 % | 99,75 % | PASS |
| CA2 · Sin resultados | < 5 % | 0 % | PASS |
| CA3 · p95 con 50 sesiones | < 200 ms | 3327,9 ms | NO CONFORME |
| CA4 · stock y talla inválidos | 0 | 0 en 1797 comprobaciones AS OF SCN | PASS |
| CA5 · RTO y recall | <= 1 h, +/-1 % | 3,09 min / 0,83 min; recall 99,75 % | PASS |
| CA6 · mejora híbrida | >= 20 puntos | +44,76 puntos | PASS |

E09 no existe ni se genera porque la aceptación no termina con `6 PASS`.

# 2. Solución

La rama léxica usa Oracle Text y fuzzy acotado para erratas. La rama semántica
usa el modelo MiniLM multilingüe y HNSW. RRF fusiona candidatos léxicos y
semánticos. Los filtros de stock y talla evitan mostrar productos que no se
pueden comprar. Todo el acceso de la aplicación pasa por `BUSCADOR_API` y el
rol mínimo de cliente.

La arquitectura completa se muestra en
[arquitectura.svg](arquitectura.svg). El despliegue se realiza con
`scripts/desplegar.sh` y se comprueba con `scripts/verificar.sh`.

# 3. Calidad, concurrencia y seguridad

CA1 alcanza `99,75 %` sobre 200 preguntas y CA2 alcanza `0 %`. CA6 compara la
línea léxica (`54,63 %`) con la híbrida (`99,39 %`) y obtiene una mejora de
`44,76 puntos`.

CA4 devuelve cero productos inválidos en `1797 comprobaciones AS OF SCN`. La prueba de
concurrencia mantiene cero bloqueos de fila. La espera principal observada es
`resmgr:cpu quantum`, que identifica la CPU limitada de Oracle Free como el
cuello de botella de CA3.

En seguridad, los roles separan cliente, catálogo, analista y operación. Data
Redaction oculta `cliente_id`, el analista trabaja con agregados y Unified
Auditing registra lecturas, cambios de permisos e intentos fallidos. Las
pruebas de acceso documentan `20 PASS`.

# 4. Rendimiento y continuidad

La medición de CA3 debe leerse con contexto. Se conservan `767,1 ms` de
`oraia-02`, `723,3 ms` de la medición final de F6 con la búsqueda de F5 y
`3327,9 ms` de la aceptación reproducible en `oraia-02-prueba`. La última
ejecución tuvo 50 sesiones, pool de 4, `30,3 búsquedas/s`, 0 errores, 0
bloqueos de fila, máximo `4043,6 ms` y espera `resmgr:cpu quantum`.

La continuidad sí cumple CA5. La reconstrucción del índice tarda `3,09 min` y
Flashback tarda `0,83 min`; ambos conservan recall `99,75 %`. La FRA final es
de 20 GB y el procedimiento usa ARCHIVELOG, RMAN, Data Pump y Flashback.

F5 compara `TARGET ACCURACY` 90, 95 y 99 con una intersección `200/200` de
vecinos en una consulta reproducible. Se fija 95 y se conserva CA1 en 99,75 %.
No se afirma una matriz de p95 por configuración porque esos tiempos aislados
no fueron capturados.

# 5. Límites y cierre

CA3 permanece no conforme. No se cambia el umbral, no se oculta la medición de
767,1 ms y no se realiza otra optimización sin un cambio concreto, medido y
revisado. E09 queda pendiente y no se genera.

La trazabilidad está en [docs/matriz.md](../matriz.md), las decisiones en los
ADR y las salidas en `docs/evidencias/`. El vídeo de entrega debe cumplir los
requisitos de [docs/video.md](../video.md); el guion se entrega por separado.
