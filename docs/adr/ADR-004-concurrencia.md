# ADR-004 · Concurrencia: aislamiento, bloqueos y reparto del trabajo simultáneo

Estado: aceptado (2026-12-10; propuesto el 2026-12-08) · Autor: E054 · Revisor: E048 · Tema: T8 · Fase: F6

## Contexto

El caso exige **50 búsquedas simultáneas con p95 < 200 ms**. El escenario de conflicto es este: mientras 50 clientes buscan, el responsable de catálogo **actualiza el stock y el precio de 2.000 productos**. Las búsquedas no deben esperar a esa actualización ni ver un stock incoherente (por ejemplo, que salga un producto que ya no tiene stock, CA4).

Las búsquedas solo leen; la actualización escribe en las filas que esas mismas búsquedas filtran (`stock > 0`, talla).

## Opciones

1. **READ COMMITTED** (el modo por defecto de Oracle) con una actualización en **lotes pequeños**.
2. **SERIALIZABLE** para todas las transacciones.
3. READ COMMITTED con la actualización en **una sola transacción** de 2.000 filas.

## Decisión

**Opción 1.**

- **Búsquedas:** READ COMMITTED. Gracias a MVCC, cada consulta lee una imagen consistente a partir del undo: **quien lee no espera a quien escribe** y nunca ve cambios sin confirmar. Por eso un producto sin stock confirmado no aparece, y uno a medio actualizar sale con su valor anterior.
- **Actualización del catálogo:** en **lotes de 200 filas con COMMIT por lote**, recorridos **en orden de `producto_id`**:
  - Los bloqueos de fila duran poco y afectan a pocas filas, así que otra escritura (por ejemplo, un segundo operador de catálogo) espera muy poco.
  - Si dos procesos actualizan, los dos bloquean en el mismo orden y no se produce interbloqueo (ORA-00060).
  - Cada lote genera poco undo, lo que reduce el riesgo de ORA-01555 en las búsquedas largas.
- Si en algún momento hay una cola de trabajo (por ejemplo, para recalcular embeddings tras cambiar descripciones), se repartirá con `SELECT … FOR UPDATE SKIP LOCKED`.

## Por qué no las otras

- **SERIALIZABLE:** con escrituras a la vez da ORA-08177 («can't serialize access») y obliga a reintentar. Para las búsquedas no aporta nada, porque READ COMMITTED ya les da consistencia a nivel de sentencia.
- **Una transacción de 2.000 filas:** mantiene los bloqueos de fila hasta el final y genera mucho más undo. Las búsquedas no esperarían, pero otra escritura sí, y durante más tiempo.

## Consecuencias

- \+ Las búsquedas no se bloquean nunca por la actualización del catálogo.
- \+ Los bloqueos entre escritores son cortos y sin interbloqueos.
- − Durante la actualización, el catálogo está a medias entre lotes: unos productos ya tienen el precio nuevo y otros todavía no. Es aceptable, porque cada producto es coherente por sí mismo. Si un cambio tuviera que verse entero a la vez (por ejemplo, unas rebajas), habría que hacerlo en una transacción y en horas de poca carga.
- − Hay que medir el undo (`V$UNDOSTAT`) para dimensionar la retención.

## Cómo se comprueba

- `scripts/carga.sh` con 1, 25, 50 y más sesiones, hasta encontrar el punto de rotura del p95.
- Conflicto provocado a propósito: `carga.sh` con 50 sesiones y, a la vez, la actualización de los 2.000 productos. Se observa en `V$SESSION` (`BLOCKING_SESSION`, `EVENT`) que ninguna búsqueda queda bloqueada.
- Evidencia E06 y gráfica de usuarios frente a p95. `aceptacion.sh` → **CA3** (p95 < 200 ms con 50) y **CA4** (0 productos sin stock en los resultados).

## Medido en F6 (2026-12-09, modo provisional)

Con `scripts/carga.sh` en modo provisional (una consulta filtrada sin IA, mientras no existe `BUSCAR`), la E06 provisional (`docs/evidencias/F6/F6-carga-provisional.txt`) da:

- **0 sesiones esperando un bloqueo de fila** en todos los niveles, también con la actualización de 2.000 productos en marcha. El catálogo hizo sus 10 lotes sin esperar nunca, generó 0,52 MB de undo y no apareció ningún ORA-01555.
- **CA4:** 1.252 búsquedas con talla comprobadas con `AS OF SCN` y 0 productos sin stock. La actualización solo baja el stock a 0 (nunca lo sube), así que la comprobación no da falsos positivos.
- **El límite es la CPU.** El rendimiento máximo llega con ~10 sesiones (116 búsquedas/s). A partir de ahí solo crece la cola, y la espera principal es `resmgr:cpu quantum` (Oracle Free limita la base a 2 CPU).
- **Consecuencia para F4/F5 (ADR-003):** 50 sesiones buscando sin pausa con p95 < 200 ms suponen unas 250 búsquedas/s, es decir, **≤ 8 ms de CPU por búsqueda** con 2 CPU. Este presupuesto lo tiene que cumplir `BUSCAR`. La E06 definitiva, con CA3 y CA4, se repetirá con `--modo buscar`.

## Medido en F6 con `BUSCAR_HIBRIDA` (2026-12-09)

Con la búsqueda real de F4 (`BUSCADOR_API.BUSCAR_HIBRIDA`, tal como está en `main` antes de F5), llamada como `BRISA_APP` (primera versión de la E06, `docs/evidencias/F6/F6-carga-buscar.txt` en el commit `df6e8f1`):

| Sesiones | p50 | p95 | Búsquedas/s | Bloqueos de fila |
|---|---|---|---|---|
| 1 | 203 ms | 249 ms | 5,1 | 0 |
| 10 | 1.376 ms | 2.395 ms | 7,6 | 0 |
| 25 | 3.367 ms | 8.160 ms | 7,5 | 0 |
| 50 | 6.482 ms | 13.841 ms | 8,3 | 0 |
| 50 + catálogo (2.000 productos) | 7.198 ms | 12.634 ms | 7,3 | 0 |

- **La decisión de este ADR se cumple:** 0 búsquedas esperando por un bloqueo de fila y 0 esperas del catálogo. Los 10 lotes de 200 terminan, con 0,99 MB de undo y ningún ORA-01555. Los 2.000 productos actualizados son los que devuelven las búsquedas de prueba, así que el conflicto es real.
- **CA4 = 0:** 185 búsquedas con talla comprobadas `AS OF SCN` y 0 productos sin stock, aunque se dejaron sin stock 1.000 de esos productos durante la carga.
- **CA3 no se cumple, y no es por la concurrencia:** una búsqueda sola ya gasta unos 200 ms de CPU, frente a los 8 ms de presupuesto, y la base satura con unas 8 búsquedas/s (`resmgr:cpu quantum`). El embedding de la consulta (cliente Python) cuesta 12,6 ms de p50 y no está incluido.
- **Causa (diagnóstico para F5, `sql/diagnostico_f6.sql` y `docs/evidencias/F6/F6-diagnostico-filtro.txt`):** el filtro de talla y stock dentro de la búsqueda HNSW (`VECTOR INDEX HNSW SCAN IN-FILTER`) tarda entre 0,75 y 1,6 s. Pidiendo 200 vecinos sin filtro y filtrando después, tarda ~10 ms. Es la «sobrecaptura» que ya preveía `arquitectura.md`. Es seguro porque solo el 4 % de las tallas está sin stock. El Vector Pool usa 142 de 224 MB.
- **Siguiente paso:** F5 (ADR-003) cambia la rama semántica a sobrecaptura y filtro posterior, y `tests/ca3.sh` se repite sin tocar la herramienta.
- **Gráfica para el informe:** `docs/evidencias/F6/F6-usuarios-p95.svg` (sesiones frente a p50 y p95, con el objetivo de 0,2 s), generada con `scripts/grafica_carga.py` a partir de la E06.
- **Se acepta el ADR:** su decisión (READ COMMITTED, lotes de 200 ordenados por `producto_id`) cumple lo que tenía que garantizar, que es no bloquear la búsqueda y CA4. CA3 depende del coste de cada búsqueda (ADR-003, F5), no de la concurrencia.

## Medido en F6 con la búsqueda de F5 (2026-12-10)

Misma herramienta y mismas pruebas, con `BUSCAR_HIBRIDA` del PR #22: filtros fuera del HNSW (sobrecaptura de 200 vecinos) y ranking adaptativo (E06: `docs/evidencias/F6/F6-carga-buscar.txt`):

| Sesiones | p50 | p95 | Búsquedas/s | Bloqueos de fila |
|---|---|---|---|---|
| 1 | 6 ms | 88 ms | 42,7 | 0 |
| 10 | 26 ms | 799 ms | 70,0 | 0 |
| 25 | 158 ms | 1.323 ms | 66,5 | 0 |
| 50 | 373 ms | 3.516 ms | 56,8 | 0 |
| 50 + catálogo (2.000 productos) | 24 ms | 696 ms | 61,1 | 0 |
| `tests/ca3.sh` (50 sesiones, 30 s) | | **2.487 ms** | | |

- **La decisión de este ADR se sigue cumpliendo:** 0 bloqueos de fila y 0 esperas del catálogo. Los 10 lotes de 200 terminan en 6,9 s (antes 39,7 s), con 0,99 MB de undo y ningún ORA-01555.
- **CA4 = 0:** 1.130 búsquedas con talla comprobadas `AS OF SCN` (antes 185, porque ahora la base responde más búsquedas en el mismo tiempo) y 0 productos sin stock.
- **CA3 mejora de 13,8 s a 2,5 s, pero sigue sin cumplirse.** La base atiende unas 60–70 búsquedas/s, y 50 sesiones sin pausa con p95 < 200 ms necesitan unas 250. La espera principal sigue siendo `resmgr:cpu quantum`: la CPU, no los bloqueos.
- **Qué búsquedas cuestan (1 sesión, las 200 preguntas, la mejor de 3):** normales p50 4 ms, sinónimos 9 ms, **erratas 81 ms (p95 99 ms)**. Las 41 erratas son el 20 % de las preguntas, pero se llevan casi el 75 % de la CPU: son las que no tienen coincidencia exacta y pasan por fuzzy y por la rama semántica. La media es de 22 ms por búsqueda, y el presupuesto es de 8 ms.
- **Siguiente paso (F5, ADR-003):** bajar el coste del camino de las erratas. `tests/ca3.sh` se repite después sin tocar la herramienta.

## Medición con pool de 4 (2026-12-11)

Evidencia conservada: `docs/evidencias/F6/F6-carga-buscar-2026-12-11.txt`.

Se repitió CA3 sobre la búsqueda de F5 con **50 clientes**, **pool fijo de 4 conexiones** y **30 s**, generando la evidencia con scripts/evidencia.sh.

| Medición | p95 | Throughput | Errores | Espera principal |
|---|---:|---:|---:|---|
| Final documentada | **723,3 ms** | **168,3 búsquedas/s** | **0** | resmgr:cpu quantum |
| Repeticiones anteriores | **740,4–902,2 ms** | **140,6–147,2 búsquedas/s** | **0** | resmgr:cpu quantum |

**Resultado:** CA3 **no cumple** el objetivo de p95 < 200 ms. CA4 sí cumple: **0 productos sin stock**, 1.797 comprobaciones AS OF SCN y 0 bloqueos. Oracle tiene cpu_count=2; el cuello de botella observado es la CPU de Oracle Free, no un bloqueo de filas.

La cifra válida para esta ejecución es 723,3 ms. Las cifras antiguas de 157–178 ms no se reproducen y no se usan como evidencia final.

## Medición final: barrido completo con pool de 4 (2027-01-02)

Se repite todo con la búsqueda que está en `main` y el catálogo igual que lo crea `datos/generar.py`. Evidencia E06: `docs/evidencias/F6/F6-carga-buscar.txt` (30 s por nivel) y gráfica `F6-usuarios-p95.svg`. La latencia incluye la espera de una conexión libre del pool.

| Clientes | p50 | p95 | Búsquedas/s | Errores | Bloqueos de fila |
|---:|---:|---:|---:|---:|---:|
| 1 | 7,0 ms | 15,7 ms | 88,9 | 0 | 0 |
| 10 | 27,3 ms | 58,5 ms | 246,1 | 0 | 0 |
| 25 | 86,3 ms | 456,6 ms | 192,4 | 0 | 0 |
| 50 | 197,8 ms | 645,1 ms | 189,3 | 0 | 0 |
| 75 | 302,5 ms | 674,7 ms | 223,5 | 0 | 0 |
| `tests/ca3.sh` (50) | 187,3 ms | **599,3 ms** | 214,8 | 0 | 0 |

- **CA3 no cumple:** 599,3 ms frente a 200 ms. Repetido en el mismo barrido, el nivel de 50 dio 645,1 ms.
- **Punto de rotura:** entre 10 y 25 clientes. Con 10 se cumple el objetivo (58,5 ms) y con 25 ya no (456,6 ms). Desde 10 clientes, las búsquedas por segundo ya no crecen (190–246) y la espera principal es `resmgr:cpu quantum`: Oracle Free usa como máximo 2 CPU.
- **Por qué no basta:** 50 clientes sin pausa a unas 215 búsquedas/s suponen una espera media de 50 ÷ 215 ≈ 230 ms. Solo para que la media baje de 200 ms harían falta más de 250 búsquedas/s, y el p95 exige todavía más.
- **CA4 = 0:** 3.291 búsquedas comprobadas `AS OF SCN` mientras el catálogo actualizaba 2.000 productos, con 0 bloqueos de fila, 0,99 MB de undo y ningún ORA-01555. El p95 de esa prueba no sirve para CA3, porque cada cliente dedica parte del tiempo a las comprobaciones y busca menos.
- **Corrección propuesta:** bajar la CPU por búsqueda en las erratas, que eran las más caras en la medición por tipos del 2026-12-10, o usar una edición con más de 2 CPU. Después se repite `tests/ca3.sh`.
