# ADR-004 · Concurrencia: aislamiento, bloqueos y reparto del trabajo simultáneo

Estado: propuesta (2026-12-08) · Autor: E054 · Revisor: E048 · Tema: T8 · Fase: F6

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
