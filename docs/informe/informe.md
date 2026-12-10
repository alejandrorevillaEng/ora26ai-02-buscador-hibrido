---
title: "Buscador híbrido del catálogo · Informe para la dirección de Moda Brisa"
subtitle: "Proyecto 02 · E054 (plataforma, concurrencia y continuidad) · E048 (datos, IA y rendimiento)"
date: "BORRADOR · 2026-12-10"
---

> **Borrador.** Las cifras marcadas con ⏳ son provisionales o están pendientes de F5 (rendimiento y ajuste del ranking) y de F9 (restauración en limpio). Se cierran antes de la entrega del 17 de enero de 2027.

# 1. Resumen ejecutivo

**El problema.** Hoy, el 18 % de las búsquedas de la tienda termina sin resultados, porque el buscador solo encuentra palabras idénticas al nombre del producto. Un cliente que escribe «cazadora», «pantalon vaquro» o «algo para una boda» no encuentra nada, aunque el producto exista. Cada búsqueda vacía es una venta que probablemente se pierde.

**Qué hemos construido.** Un buscador nuevo dentro de la propia base de datos (Oracle AI Database 26ai, edición gratuita) que combina dos formas de buscar:

- una **por palabras**, que tolera erratas;
- una **por significado**, con inteligencia artificial, que entiende sinónimos y peticiones vagas.

Las dos listas se fusionan en un único top-10, y **nunca se enseña un producto que no esté disponible en la talla pedida**.

**Resultado frente a los criterios de aceptación:**

| | Criterio | Objetivo | Resultado | Estado |
|---|---|---|---|---|
| CA1 | Acierto de los 10 primeros resultados (recall@10) | ≥ 90 % | 99,6 % ⏳ (erratas 98,1 %, sinónimos 100 %) | Cumple (provisional) |
| CA2 | Búsquedas sin resultados | < 5 % (hoy 18 %) | 0 % ⏳ | Cumple (provisional) |
| CA3 | Tiempo de respuesta con 50 clientes a la vez (p95) | < 0,2 s | 13,8 s | **No cumple todavía**: causa localizada, arreglo en F5 |
| CA4 | Productos sin stock o sin la talla en los resultados | 0 | **0** | **Cumple** |
| CA5 | Recuperación tras perder el índice de IA | ≤ 1 h, mismo acierto | **0,7 min**, mismo acierto | **Cumple** |
| CA6 | Mejora frente a buscar solo por palabras | ≥ +20 puntos | ⏳ | Pendiente (F5) |

**Recomendación.** Seguir adelante con el buscador híbrido. Ya resuelve lo más caro del problema actual: **elimina las búsquedas vacías** y, en la prueba, **acierta en el 99,6 % de las búsquedas**, también con erratas y sinónimos. Es seguro (cumple el RGPD sobre el historial de búsquedas) y se recupera de su peor avería en menos de un minuto. Antes de ponerlo en producción queda una cosa, con el diagnóstico ya hecho: la **velocidad con muchos clientes a la vez** (CA3). Y conviene confirmar el acierto con búsquedas reales de clientes.

# 2. La solución, en una página

**Cómo responde a una búsqueda.** Cuando un cliente escribe «pantalon vaquro azl» en la talla M:

1. La búsqueda **por palabras** (Oracle Text) corrige la errata y encuentra los productos cuyo texto se parece.
2. La búsqueda **por significado** convierte la frase en un vector, es decir, en una lista de números que representa su sentido (modelo MiniLM multilingüe de 384 dimensiones), y busca los productos con el sentido más cercano usando un índice especializado (HNSW).
3. Las dos listas se **fusionan** (método RRF). Un producto que aparece arriba en las dos sube, y cada resultado indica si llegó por palabras, por significado o por las dos.
4. Antes de devolverlos, se **descartan los que no tienen stock** en la talla pedida.

**Dónde vive.** Todo corre en un único contenedor en un portátil, dentro de la base de datos. No hay servicios en la nube ni costes de licencia: la edición Free de Oracle es gratuita. La solución completa ocupa **menos de 1 GB** y se despliega desde cero con un solo comando (`scripts/desplegar.sh`).

**Quién puede hacer qué** (cada actor tiene su propio rol y solo los permisos que necesita):

| Actor | Puede | No puede |
|---|---|---|
| Cliente web (a través de la aplicación) | Buscar | Ver ninguna tabla; solo ejecuta la búsqueda |
| Responsable de catálogo | Mantener productos, stock y sinónimos | Ver el historial de búsquedas |
| Analista de marketing | Ver qué búsquedas fallan, agregadas | Saber qué buscó cada cliente |

# 3. Resultados

## 3.1 Calidad de la búsqueda (CA1, CA2 y CA6) ⏳

Medida sobre 200 búsquedas de prueba (normales, con erratas, con sinónimos y búsquedas trampa), comprobando si cada resultado cumple lo pedido (tipo de prenda, color, ocasión y stock).

- **Búsquedas sin resultados: 0 %**, frente al 18 % actual. Es el cambio de mayor impacto en ventas.
- **Acierto global: 99,6 %** (objetivo 90 %): erratas 98,1 %, búsquedas normales 100 % y sinónimos 100 %.
- **Cómo se llegó:** la primera versión acertaba el 71,2 %. Ampliar la búsqueda con la tabla de sinónimos del catálogo la subió al 79,4 %, y ajustar el orden de los resultados (dar prioridad a las palabras cuando coinciden exactamente y mantener la fusión para erratas y peticiones vagas) la llevó al 99,6 %.
- **Con cautela:** las búsquedas de prueba y la regla que decide si un resultado es correcto salen de los mismos atributos con los que se generó el catálogo. Una cifra tan alta hay que confirmarla con búsquedas reales.

## 3.2 Muchos clientes a la vez (CA3 y CA4)

Se simularon 1, 10, 25 y 50 clientes buscando sin pausa. En la prueba más dura, el responsable de catálogo cambiaba a la vez el precio de 2.000 productos y dejaba 1.000 sin stock.

![Tiempo de búsqueda según las sesiones a la vez](../evidencias/F6/F6-usuarios-p95.svg)

- **Nadie se bloquea:** con el catálogo actualizándose, ningún cliente esperó por el responsable de catálogo, ni al revés. El diseño de concurrencia funciona (ADR-004).
- **Nunca se enseña un producto agotado (CA4 = 0),** ni siquiera mientras se agotan en plena búsqueda.
- **Pero cada búsqueda es demasiado lenta:** una sola tarda unos 0,2 s, y con 50 a la vez la base de datos (2 procesadores en la edición gratuita) hace cola y el 95 % de las búsquedas tarda hasta 13,8 s.
- **Causa encontrada:** el filtro de talla y stock se aplica **dentro** de la búsqueda por significado, lo que la hace 100 veces más lenta. Aplicándolo **después**, esa parte pasa de 0,75–1,6 s a unos 10 ms. El cambio está en curso (F5).

## 3.3 Averías y recuperación (CA5)

Se provocaron a propósito las dos averías más probables y se cronometró la vuelta al servicio:

| Avería | Qué nota el cliente | Recuperación | Datos perdidos |
|---|---|---|---|
| Se pierde el índice de IA (HNSW) | **Nada:** el buscador sigue respondiendo, algo más lento | **0,7 min** reconstruyéndolo (0,14 min volviendo atrás la base) | Ninguno |
| Se pierde el índice de palabras | **El buscador deja de funcionar** | **0,06 min** (3 s) | Ninguno |

El objetivo era recuperarse en menos de 1 hora sin perder más de 24 h de datos. Con copias diarias, más el registro continuo de cambios, la pérdida real sería de **minutos, no de horas**. Además, se puede volver atrás la base completa a cualquier momento de las últimas 24 h.

## 3.4 Seguridad y privacidad (RGPD)

- El **historial de búsquedas** es el único dato personal. Solo lo ve operación. Incluso si alguien recibiera acceso por error, el identificador del cliente le saldría **oculto** (Data Redaction).
- El analista trabaja con **datos agregados**, sin saber quién buscó qué.
- Se **audita** cada lectura del historial, cada cambio de permisos y cada intento de entrar con una contraseña errónea. Los registros se guardan 90 días.
- El historial se **borra solo a los 6 meses**.
- Se ha **comprobado** con 20 pruebas de acceso (20/20) y con una captura de los permisos que usa realmente cada actor: la aplicación solo usa «ejecutar la búsqueda».

# 4. Riesgos y límites

| Riesgo | Impacto | Qué hacemos |
|---|---|---|
| **Velocidad con carga** (CA3 no cumple hoy) | Con muchos clientes a la vez, las búsquedas tardan segundos | Causa localizada y arreglo en F5. Si no basta, la edición gratuita (2 procesadores) es el techo y habría que pasar a una de pago |
| **Copias en el mismo portátil** | Si se pierde el portátil, se pierden la base y sus copias (no se cumple la regla 3-2-1) | Copia lógica publicada fuera (release de GitHub, F9). En producción, copias en otro sitio |
| **Memoria del índice de IA** | El índice usa 142 MB de los 224 MB reservados; con un crecimiento del 2 % mensual, se llena en unos 2 años | Vigilado por `salud.sh`. Antes de llenarse: más memoria o un modelo de vectores más pequeño |
| **Datos sintéticos** | Las cifras de acierto salen de productos y búsquedas generados, no de clientes reales | Repetir la medida con búsquedas reales antes de dar el resultado por bueno |
| **Registro de búsquedas sin resultados (RF4)** ⏳ | La búsqueda todavía no guarda las búsquedas fallidas, así que el analista no tendría datos | Pendiente de añadir a la búsqueda (F5/F9) |

# 5. Siguientes pasos

1. **F5 · Velocidad:** filtrar talla y stock después de la búsqueda por significado y repetir la prueba de 50 clientes. Objetivo: 95 % de las búsquedas en menos de 0,2 s.
2. **F5 · Mejora frente a buscar solo por palabras (CA6):** medirla con el ajuste de orden ya aplicado.
3. **Registrar las búsquedas sin resultados** (RF4), para que marketing vea qué piden los clientes y no encuentran.
4. **F9 · Restauración en limpio:** comprobar que, desde la copia publicada, otra persona levanta el sistema completo en otro equipo.
5. **Antes de producción:** copias fuera del portátil y una prueba con búsquedas reales de la tienda.

# Anexo técnico

| Tema | Decisión | Documento | Evidencia |
|---|---|---|---|
| Organización física | 3 tablespaces con máximo (950 MB < 1 GB), dueño de los objetos sin sesión, estadísticas y alertas | ADR-001 | E03: `F3-operacion.txt` · `verificar.sh` |
| Búsqueda híbrida | Oracle Text fuzzy + HNSW (MiniLM 384, coseno) + RRF k = 60, top-50 por lado | ADR-002 | E04: `F4-ia.txt` |
| Rendimiento | Sobrecaptura y filtro posterior, `TARGET ACCURACY` elegido midiendo ⏳ | ADR-003 | E05 ⏳ |
| Concurrencia | READ COMMITTED; el catálogo actualiza en lotes de 200 por orden de `producto_id` | ADR-004 | E06: `F6-carga-buscar.txt`, `F6-diagnostico-filtro.txt` |
| Seguridad | Roles por actor, Data Redaction, vista de agregados, auditoría unificada, purga a 6 meses | ADR-005 | E07: `F7-acceso.txt`, `F7-privilegios.txt` |
| Continuidad | ARCHIVELOG, RMAN diario (7 días), Flashback 24 h, Data Pump | ADR-006 | E08: `F8-simulacro.txt`, `F8-texto.txt` · runbook |

**Cómo se comprueba todo:** `bash scripts/aceptacion.sh` ejecuta los seis criterios (`tests/ca1.sh` … `tests/ca6.sh`) y da PASS o FAIL en cada uno.
