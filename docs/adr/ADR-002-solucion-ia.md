# ADR-002 · Solución de IA: embeddings, búsqueda híbrida y fusión

Estado: aceptado (2026-12-10; propuesto el 2026-12-08) · Autor: E048 · Revisor: E054 · Tema: T10 · Fase: F4

## Contexto

El catálogo contiene 80.000 productos y el buscador debe resolver coincidencias exactas, erratas, sinónimos y consultas vagas. La solución combina Oracle Text y búsqueda vectorial en Oracle AI Database 26ai Free. Debe devolver 10 productos, respetar talla y stock, y alcanzar recall@10 >= 90 % con menos de un 5 % de búsquedas sin resultados.

## Opciones

1. Vectorizar solo el nombre, usar embeddings de 300 dimensiones, índice HNSW y fusionar con pesos manuales.
2. **Vectorizar nombre y descripción concatenados, usar embeddings multilingües de 384 dimensiones, índice HNSW y RRF con peso igual.**
3. Mantener vectores separados para nombre y descripción, usar IVF y fusionar fuera de Oracle.

## Decisión

**Opción 2.**

- El texto del producto será `nombre || ' ' || descripcion`.
- Se usará `paraphrase-multilingual-MiniLM-L12-v2`, con salida de 384 dimensiones y tipo `FLOAT32`, compatible con `PRODUCTOS_VEC (VECTOR(384, FLOAT32))`.
- La pregunta se vectorizará con el mismo modelo.
- La búsqueda léxica usa Oracle Text `CONTEXT` y fuzzy selectivo: solo aplica fuzzy a palabras que no están en el vocabulario. Obtiene hasta 200 candidatos antes de filtros y conserva como máximo 50 por rama; la rama semántica usa HNSW con hasta 20 vecinos.
- La fusión se hará en Oracle con Reciprocal Rank Fusion equilibrado:
  `SUM(1 / (60 + puesto))`.
- La columna de origen indicará `lexico`, `semantico` o `ambos` según la pertenencia de cada producto a las listas.
- La fusión es adaptativa: si se reconocen todas las palabras y la consulta léxica devuelve resultados, se devuelve la rama léxica directamente; la expansión de `SINONIMOS` se aplica solo en esta solución híbrida. Si faltan palabras o no hay resultados léxicos, se usa fuzzy selectivo y RRF con la rama semántica.
- Los filtros de talla y `stock > 0` se aplican antes de la fusión en ambas ramas. La consulta léxica obtiene hasta 200 candidatos para conservar hasta 50 tras el filtro; la semántica obtiene hasta 20 vecinos HNSW y también filtra antes de fusionar.
- Se devolverán los 10 primeros resultados y se registrará si la búsqueda quedó sin resultados.
- Para CA1, un producto relevante es el que cumple la regla de `datos/generar.py`: categoría, color y ocasión de la pregunta, y `stock > 0` para la talla solicitada. Los 20 IDs del CSV son una muestra, no el universo relevante. Se medirá `recall@10` como la suma de relevantes recuperados en el top-10 dividida entre la suma de `min(10, total de relevantes)`; las trampas sin relevantes no cuentan en CA1.
- La calidad se validará también con consultas nuevas no usadas para ajustar el ranking; las 200 preguntas de F2 son una medida reproducible del caso, no una prueba independiente de generalización.
- CA6 comparará la rama léxica sobre la consulta original, sin expansión de `SINONIMOS`, frente a la híbrida adaptativa; la expansión pertenece a la solución híbrida y no a la línea base.
- RF4 se separa de la búsqueda porque el contrato de `BUSCAR_HIBRIDA` no recibe cliente: `BUSCADOR_API.REGISTRAR_BUSQUEDA` recibe `cliente_id`, texto, talla y número de resultados, y registra `sin_resultados` mediante una secuencia del dueño. La aplicación solo necesita `EXECUTE` sobre el paquete.

## Por qué no las otras

- Solo el nombre pierde contexto en consultas vagas; 300 dimensiones no encajan con el modelo de datos previsto.
- Dos vectores e IVF aumentan el almacenamiento, el ajuste y la complejidad operativa sin una necesidad demostrada.
- La fusión fuera de Oracle añade tráfico y hace más difícil medir el plan completo y garantizar los filtros de compra.

## Consecuencias

- + La descripción aporta contexto semántico para búsquedas vagas; la expansión de sinónimos la resuelve la tabla `SINONIMOS`.
- + HNSW y 384 dimensiones mantienen el diseño previsto y permiten medir recall y latencia de forma reproducible.
- + RRF no necesita calibrar escalas incompatibles entre Oracle Text y distancia vectorial.
- - Los embeddings requieren generar y almacenar unos 123 MB más el índice HNSW.
- - La sobrecaptura para filtros selectivos puede aumentar el coste de algunas consultas.
- - La calidad final y el comportamiento de los filtros deben validarse con las 200 consultas de prueba.

## Cómo se comprueba

- F4 comparará solo léxica, solo semántica e híbrida sobre las 200 consultas.
- Se medirán recall@10, porcentaje sin resultados, origen de cada resultado y CA6.
- F4/F5 compararán filtros posteriores con la estrategia de sobrecaptura en casos normales, límite y trampa.
- `aceptacion.sh` comprobará CA1, CA2, CA4 y CA6.

## Medición F4 de variantes (2027-01-02)

La evidencia reproducible de las tres variantes sobre las 200 preguntas está en
`docs/evidencias/F4/F4-variantes.txt`. El denominador de recall es `1990`
productos objetivo (`199` preguntas no trampa por 10 posiciones); la trampa no
aporta objetivos.

| Variante | Recall total | Normales | Erratas | Sinónimos | Sin resultados |
|---|---:|---:|---:|---:|---:|
| Solo léxica | 81,31 % (`1618/1990`) | 100,00 % | 100,00 % | 9,27 % | 1,00 % (`2/200`) |
| Solo semántica | 57,84 % (`1151/1990`) | 62,41 % | 97,56 % | 6,59 % | 0,00 % |
| Híbrida | 99,75 % (`1985/1990`) | 100,00 % | 98,78 % | 100,00 % | 0,00 % |

La híbrida coincide con CA1: `1985/1990 = 99,75 %`. Sus cinco fallos son
productos `7146`, `7594`, `72426`, `3306` y `6378`, todos devueltos por la
rama `semantico` en la consulta errata `pantalon vaquro azl` con talla `M`.
Oracle Text reconoce `azl` como azul, pero descarta `vaquro` por no encontrarlo;
RRF incorpora los vecinos HNSW beige y cinco falsos positivos de color
desplazan candidatos léxicos azules. La evidencia lista el origen, la
descripción y el top-10 devuelto para cada uno.

La comparación refleja el código desplegado, con una salvedad explícita: la
variante léxica es la línea base de CA6, fuzzy en todas las palabras, sin
`SINONIMOS` y sin el límite de 200 candidatos del paquete. En la híbrida, la
tabla `SINONIMOS` explica la mejora en sinónimos (`9,27 %` léxica,
`6,59 %` semántica y `100,00 %` híbrida), no los embeddings. La rama híbrida
aplica fuzzy solo a palabras desconocidas, devuelve léxica directamente si hay
resultados reconocidos y, en otro caso, filtra hasta 50 candidatos léxicos y
20 vecinos HNSW antes de fusionar con RRF.

## RF4 · registro de búsquedas

`datos/buscar.py` registra solo cuando `main()` recibe `--cliente`; la función
reutilizable `buscar()` no registra para no contaminar las pruebas de carga.
La evidencia `docs/evidencias/F4/F4-rf4.txt` muestra una búsqueda con
resultados y otra sin resultados, ambas con `cliente_id=1`, reflejadas en
`V_BUSQUEDAS_AGREGADAS` como `veces=2` y `veces_sin_resultados=1`.
