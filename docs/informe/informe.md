---
title: "Buscador híbrido del catálogo"
subtitle: "Informe para la dirección de Moda Brisa"
date: "2027-01-02"
---

# 1. Resumen ejecutivo

**El problema.** El 18 % de las búsquedas de la tienda termina sin resultados, porque el buscador actual solo encuentra palabras idénticas al nombre del producto. Quien escribe «cazadora» o «pantalon vaquro» no encuentra nada, aunque el producto exista. Cada búsqueda vacía es una venta que se puede perder.

**La solución.** Un buscador nuevo, dentro de la propia base de datos, que busca **por palabras** (tolera erratas y conoce sinónimos) y **por significado**, con inteligencia artificial. Solo devuelve productos con stock en la talla pedida.

**El resultado.** Cumple cinco de los seis criterios de aceptación:

| | Criterio | Objetivo | Resultado | Estado |
|---|---|---|---|---|
| CA1 | Acierto de los 10 primeros resultados | ≥ 90 % | **99,75 %** | **Cumple** |
| CA2 | Búsquedas sin resultados | < 5 % | **0 %** | **Cumple** |
| CA3 | Tiempo con 50 clientes a la vez (95 % de las búsquedas) | < 200 ms | **599 ms** y 3.328 ms en la instalación limpia | **No cumple** |
| CA4 | Productos sin stock o sin la talla pedida | 0 | **0** | **Cumple** |
| CA5 | Recuperación tras perder el índice de IA | ≤ 60 min, mismo acierto | **3,09 min**, mismo acierto | **Cumple** |
| CA6 | Mejora frente a buscar solo por palabras | ≥ +20 puntos | **+44,76 puntos** | **Cumple** |

**Los riesgos.** El buscador es lento con muchos clientes a la vez, las copias de seguridad están en el mismo equipo y las pruebas usan datos inventados.

**Recomendación.** Seguir adelante, pero **no pasarlo todavía a producción**. Antes hay que resolver la velocidad con muchos clientes, sacar las copias del equipo y repetir la prueba de acierto con búsquedas reales.

# 2. La solución

Cuando un cliente escribe «pantalon vaquro azul» y elige la talla M:

1. La búsqueda **por palabras** reconoce las que existen en el catálogo, cambia los sinónimos conocidos y busca palabras parecidas para la errata.
2. Si con eso encuentra productos, los devuelve directamente. Es el camino más rápido.
3. Si no basta, la búsqueda **por significado** convierte la frase en una lista de números que representa su sentido y busca los productos más cercanos.
4. Las dos listas se **fusionan**, y cada producto indica si llegó por palabras, por significado o por las dos.
5. En todos los casos se **descartan los productos sin stock** en la talla pedida.

![Cómo funciona el buscador](buscador-simplificado.svg)

**Dónde funciona.** En un portátil, sin servicios en la nube ni licencias de pago. Con 80.000 productos ocupa 314 MB, por debajo del límite de 1 GB.

**Qué no hace.** No recomienda productos según el cliente ni incluye la página web de la tienda. Tampoco avisa de que no hay una coincidencia clara: ante una búsqueda sin sentido, muestra lo más parecido.

**Para quién es:**

| Persona | Puede | No puede |
|---|---|---|
| Cliente web | Buscar | Ver tablas ni el historial de otros clientes |
| Responsable de catálogo | Mantener productos, stock y sinónimos | Ver el historial de búsquedas |
| Analista de marketing | Ver qué búsquedas fallan, agrupadas | Saber qué buscó cada cliente |

# 3. Resultados

## 3.1 Calidad de la búsqueda

La prueba usa 200 preguntas con respuesta conocida. El buscador acierta 1.985 de los 1.990 productos esperados: un 98,78 % en las erratas y un 100 % en las búsquedas normales y los sinónimos.

Para saber qué aporta la solución completa, se compara con una búsqueda solo por palabras en las preguntas con erratas y sinónimos. Esta acierta un 54,63 % y el buscador nuevo un 99,39 %: **44,76 puntos más**. La mejora en los sinónimos viene de la lista de sinónimos, así que conviene mantenerla al día.

En las 200 preguntas, buscar solo por palabras acierta un 81,31 % y buscar solo por significado, un 57,84 %. La solución completa llega al 99,75 %. Sus cinco fallos salen de una misma búsqueda, «pantalon vaquro azl»: la búsqueda por significado añadió cinco pantalones beige en lugar de azules.

## 3.2 Muchos clientes a la vez

Se midió el buscador con 1, 10, 25, 50 y 75 clientes buscando sin pausa. En la gráfica, p50 es el tiempo de una búsqueda típica y p95, el que no supera el 95 % de las búsquedas.

![Tiempo de búsqueda según los clientes a la vez](../evidencias/F6/F6-usuarios-p95.svg)

- **Con 10 clientes va rápido:** el 95 % de las búsquedas tarda menos de 59 ms.
- **Entre 10 y 25 clientes deja de cumplir:** con 25 sube a 457 ms, y con 50 la prueba de CA3 da 599 ms.
- **La causa es la capacidad de cálculo.** La edición gratuita de Oracle usa como máximo 2 procesadores. Atiende unas 200 búsquedas por segundo y el resto espera su turno.
- **Con un solo cliente se ha mejorado mucho.** En una búsqueda con erratas, el p95 bajó de 251 a 82 ms sin perder acierto. Aun así, no basta para 50 clientes a la vez.
- **El resultado varía entre instalaciones.** En la instalación limpia de prueba del 12 de diciembre, la misma prueba dio 3.328 ms. No se ha confirmado el motivo de esa diferencia.

Mientras 50 clientes buscaban, se actualizaron 2.000 productos. En 3.291 búsquedas comprobadas **no apareció ningún producto sin stock**, y ninguna búsqueda quedó bloqueada.

## 3.3 Averías y recuperación

| Avería | Cómo se recupera | Tiempo | Datos perdidos |
|---|---|---|---|
| Se pierde el índice de IA | Se reconstruye | 0,71 y 3,09 min | Ninguno |
| Se pierde el índice de IA | Se vuelve a un punto anterior | 0,10 y 0,83 min | Los cambios hechos desde ese punto |
| Se pierde el índice de palabras | Se reconstruye | 0,06 min | Ninguno |

Donde hay dos tiempos, el primero es del simulacro y el segundo, de la instalación limpia de prueba. El acierto queda igual después de recuperar (99,75 %). Se recomienda **reconstruir**, porque no pierde datos.

## 3.4 Seguridad y privacidad

- El **historial de búsquedas** es el dato personal más delicado. Se guarda aparte y se borra a los 6 meses.
- Si alguien recibiera acceso por error, vería **oculto** el identificador del cliente.
- Quedan **registrados** los accesos al historial, los cambios de permisos y los intentos de entrada fallidos, durante 90 días.
- Se comprobó con **20 pruebas de acceso**, 10 que deben funcionar y 10 que deben fallar. Las 20 dieron el resultado esperado.

# 4. Riesgos y límites

| Riesgo | Qué puede pasar | Qué proponemos |
|---|---|---|
| **Crecimiento** | La edición gratuita usa como máximo 2 procesadores. Con 25 clientes o más, el buscador supera el objetivo | Reducir el coste de las erratas. Si no basta, pasar a una edición de pago |
| **Memoria del índice de IA** | Usa 142 de 224 MB. Con un 2 % más de productos al mes, se llena en unos dos años | Vigilarla y ampliarla antes |
| **Copias en el mismo equipo** | Si se pierde el equipo, se pierden la base y sus copias | Guardar una copia fuera |
| **Seguridad residual** | Un cliente puede escribir datos personales en la búsqueda, y el texto se guarda 6 meses | Avisar en la web y revisar el plazo |
| **Dependencias** | Depende de Oracle, de un modelo de IA externo y de la lista de sinónimos | Fijar las versiones y nombrar a una persona responsable de la lista |
| **Datos inventados** | El acierto puede ser menor con clientes reales | Repetir la prueba con búsquedas reales |

# 5. Siguientes pasos

Con dos semanas más de trabajo haríamos esto, por orden:

| Paso | Qué necesitamos |
|---|---|
| 1. Reducir el coste de las erratas y repetir la prueba con 50 clientes | Un equipo de pruebas parecido al de producción |
| 2. Medir el acierto con búsquedas de la tienda | Una muestra de búsquedas sin datos personales |
| 3. Registrar las búsquedas desde la web. La base ya las guarda, también las que no dan resultados, pero solo se ha probado con la herramienta de consola | Conectar la web con el buscador |
| 4. Programar la copia diaria y llevar una fuera | Un almacenamiento externo |

Si el primer paso no alcanza el objetivo, la dirección tendría que decidir si paga una edición con más procesadores.

# Anexo técnico

| Tema | Decisión | Documento | Evidencia |
|---|---|---|---|
| Organización física | 3 tablespaces con tope; dueño de los objetos sin inicio de sesión | ADR-001 | `F3-operacion.txt` |
| Búsqueda híbrida | Oracle Text con fuzzy, MiniLM de 384 dimensiones, HNSW y fusión RRF (k = 60) | ADR-002 | `F4-ia.txt`, `F4-variantes.txt`, `F4-rf4.txt` |
| Rendimiento | `TARGET ACCURACY` 95 y filtro posterior a la búsqueda vectorial | ADR-003 | `F5-rendimiento.txt`, `F5-antes-despues.txt` |
| Concurrencia | READ COMMITTED, lotes de 200 y pool de 4 conexiones | ADR-004 | `F6-carga-buscar.txt` |
| Seguridad | Rol por actor, Data Redaction y auditoría unificada | ADR-005 | `F7-acceso.txt`, `F7-privilegios.txt` |
| Continuidad | ARCHIVELOG, RMAN, Flashback y Data Pump | ADR-006 | `F8-simulacro.txt`, `F8-texto.txt` |

**Origen de las cifras.** CA3 y CA4: `oraia-02`, 2 de enero de 2027 (`F6-carga-buscar.txt`). CA5: los 3,09 y 0,83 min son de la aceptación en `oraia-02-prueba` del 12 de diciembre de 2026 (bitácora, entrada 33), y los 0,71 y 0,10 min, del simulacro en `oraia-02` (`F8-simulacro.txt`). Los 3.328 ms de CA3 son también de la entrada 33. La comparación de variantes y la mejora con un solo cliente se midieron en `oraia-02-prueba` el 2 de enero de 2027 (`F4-variantes.txt` y `F5-antes-despues.txt`).

**Enlaces:**

- Repositorio: <https://github.com/alejandrorevillaEng/ora26ai-02-buscador-hibrido>
- Matriz de trazabilidad: <https://github.com/alejandrorevillaEng/ora26ai-02-buscador-hibrido/blob/main/docs/matriz.md>
- Decisiones (ADR): <https://github.com/alejandrorevillaEng/ora26ai-02-buscador-hibrido/tree/main/docs/adr>
- Vídeo: [PENDIENTE: pegar el enlace]
- Release v1.0: [PENDIENTE: publicar]

**Cómo se comprueba.** `bash scripts/aceptacion.sh` ejecuta los seis criterios.
