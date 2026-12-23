# Guion del vídeo de entrega

Duración objetivo: **15:00 minutos**. Se graba en dos bloques independientes:
primero habla Juan y después Alejandro. El editor puede insertar una
transición breve entre bloques, sin música ni voz superpuesta.

## Preparación común

- Grabar cámara y pantalla en 1080p si es posible.
- Ocultar `config/.env`, contraseñas, tokens, correos personales y terminales
  que muestren secretos.
- Usar capturas del repositorio en `main` (`57444e6`) y del material de
  evidencia; no ejecutar una restauración F9 durante la grabación.
- Mostrar siempre el nombre del archivo o pestaña antes de explicar una cifra.
- Cuando aparezca CA3, mostrar el resultado real y decir que no cumple.

## Bloque 1 · Juan · 7:30 minutos

### 0:00–0:35 · Presentación

**Pantalla:** cámara de Juan y portada del repositorio.

**Juan dice:**

> Somos Juan y Alejandro y presentamos el proyecto 02, un buscador híbrido
> para el catálogo de Moda Brisa. La solución combina búsqueda léxica y
> semántica dentro de Oracle AI Database 26ai. Vamos a enseñar el despliegue,
> la búsqueda, la seguridad, la concurrencia, la recuperación y los resultados
> de aceptación, incluyendo honestamente el criterio que no se cumple.

### 0:35–1:25 · Problema y objetivos

**Pantalla:** `docs/caso.md` o el informe, sección de objetivos.

**Juan dice:**

> El problema es que una búsqueda basada solo en palabras exactas falla con
> erratas, sinónimos y peticiones vagas. El objetivo es devolver diez productos
> relevantes, respetar talla y stock, registrar búsquedas sin resultados y
> proteger el historial. Los criterios de aceptación cubren calidad, latencia,
> stock, recuperación y mejora frente a la búsqueda léxica.

### 1:25–2:20 · Arquitectura

**Pantalla:** `docs/informe/arquitectura.svg`, después `docs/arquitectura.md`.

**Juan dice:**

> Todo se ejecuta dentro de Oracle. Oracle Text aporta la rama léxica, MiniLM
> multilingüe genera vectores de 384 dimensiones, HNSW busca vecinos y RRF
> fusiona los candidatos. La consulta aplica los filtros de talla y stock
> antes de devolver el top diez. La aplicación no accede directamente a las
> tablas: ejecuta el paquete de búsqueda mediante el rol mínimo.

### 2:20–3:35 · Despliegue reproducible

**Pantalla:** terminal, repositorio limpio, comandos preparados sin secretos.

**Juan dice:**

> El entorno se configura en `config/.env`, que no forma parte del repositorio.
> `scripts/desplegar.sh` levanta la base y aplica el esquema. Después
> `scripts/verificar.sh` comprueba el contenedor, la PDB, tablespaces, cuentas,
> paquete, índices, roles, auditoría y continuidad. La evidencia F1 conserva
> la ejecución inicial y la verificación final.

**Pantalla:** mostrar la salida guardada de `F1-entorno.txt`, no introducir
contraseñas en pantalla.

### 3:35–4:50 · Demostración funcional

**Pantalla:** `sql/40_busqueda.sql`, `docs/evidencias/F4/F4-ia.txt` y una
captura o terminal de una consulta de control.

**Juan dice:**

> La rama léxica tolera erratas mediante Oracle Text. La rama semántica permite
> encontrar sinónimos y peticiones vagas. El ranking combina ambas ramas y
> cada resultado conserva su origen. El filtro de stock y talla se aplica en
> la misma búsqueda, por lo que un producto agotado no se muestra.

### 4:50–6:00 · Calidad y aceptación funcional

**Pantalla:** informe, `docs/evidencias/F5/F5-rendimiento.txt`.

**Juan dice:**

> CA1 alcanza un recall@10 del 99,75 por ciento sobre 200 preguntas. CA2 tiene
> un cero por ciento de búsquedas sin resultados. CA4 devuelve cero productos
> inválidos; la comprobación documentada cubre 2289 comprobaciones. CA6 mejora
> 44,76 puntos frente a la línea léxica. Estos son resultados medidos, no una
> predicción.

### 6:00–7:30 · Seguridad y cierre del bloque de Juan

**Pantalla:** `tests/acceso.sh`, `docs/evidencias/F7/F7-acceso.txt` y
`F7-privilegios.txt`.

**Juan dice:**

> La aplicación solo tiene permiso para ejecutar el paquete. Catálogo,
> analista y operación tienen roles separados. El analista ve agregados y no
> el cliente identificado; Data Redaction oculta el identificador incluso ante
> un acceso accidental. Las pruebas de acceso documentan veinte casos, diez
> permitidos y diez denegados, además de auditoría y purga.

> Hasta aquí hemos visto el sistema y la calidad. Alejandro continúa con
> concurrencia, recuperación, la aceptación final y las limitaciones.

## Bloque 2 · Alejandro · 7:30 minutos

### 7:30–8:40 · Concurrencia

**Pantalla:** `docs/evidencias/F6/F6-carga-buscar.txt` y la gráfica
`F6-usuarios-p95.svg`.

**Alejandro dice:**

> La prueba de concurrencia usa 50 sesiones y un pool de cuatro conexiones.
> La actualización del catálogo se hace por lotes y READ COMMITTED evita
> bloqueos de fila. CA4 permanece en cero durante la carga. La espera principal
> observada es `resmgr:cpu quantum`, por lo que el cuello de botella no son
> bloqueos entre catálogo y búsquedas.

### 8:40–9:45 · CA3 con contexto completo

**Pantalla:** `docs/runbook-f9.md` y la entrada 33 de la bitácora.

**Alejandro dice:**

> CA3 no cumple el objetivo de p95 menor de 200 milisegundos. Conservamos tres
> cifras reales y diferenciadas: 767,1 milisegundos en `oraia-02`, 723,3
> milisegundos en la medición final de F6 con la búsqueda de F5, y 3327,9
> milisegundos en la aceptación reproducible de `oraia-02-prueba`. En esta
> última medición hubo 50 sesiones, pool de cuatro, 30,3 búsquedas por segundo,
> cero errores, cero bloqueos de fila, máximo de 4043,6 milisegundos y espera
> principal `resmgr:cpu quantum`. No ocultamos ni sustituimos ninguna cifra.

### 9:45–11:15 · Continuidad y recuperación

**Pantalla:** `docs/evidencias/F8/F8-simulacro.txt`, `F8-texto.txt` y
`docs/adr/ADR-006-continuidad.md`.

**Alejandro dice:**

> La estrategia usa ARCHIVELOG, RMAN diario, Data Pump y Flashback. La FRA
> final está dimensionada a 20 GB. CA5 pasa: reconstruir el índice tarda 3,09
> minutos y Flashback tarda 0,83 minutos; el recall queda en 99,75 por ciento.
> También se probó la pérdida del índice de texto y su reconstrucción. No
> confundimos estos tiempos con la aceptación completa de F9.

### 11:15–12:10 · F5 y TARGET ACCURACY

**Pantalla:** `docs/evidencias/F5/F5-rendimiento.txt` y ADR-003.

**Alejandro dice:**

> Se compararon los valores 90, 95 y 99 con una consulta reproducible: las
> tres configuraciones coincidieron en 200 de 200 vecinos. La configuración
> final queda en 95 y mantiene CA1 en 99,75 por ciento. El documento indica
> claramente que no se capturó una matriz de p95 aislada por cada valor; no
> presentamos esos tiempos como si existieran.

### 12:10–13:35 · Aceptación final

**Pantalla:** tabla del informe y `scripts/aceptacion.sh` o su salida guardada.

**Alejandro dice:**

> La aceptación final queda en cinco criterios PASS: CA1, CA2, CA4, CA5 y CA6.
> CA3 queda no conforme por los 3327,9 milisegundos. Por esa razón no se
> genera E09: el contrato exigía seis PASS y no vamos a crear una evidencia
> que contradiga el resultado real.

### 13:35–14:35 · Estado de la entrega

**Pantalla:** `README.md`, `docs/matriz.md`, ADR-003, ADR-006 y bitácora.

**Alejandro dice:**

> La matriz enlaza las evidencias reales, la bitácora conserva las entradas en
> orden, los ADR reflejan las decisiones finales y el informe distingue
> resultados, riesgos y límites. No se incluyen credenciales, E09 ni archivos
> privados. El código técnico está fusionado en `main` y esta entrega no
> modifica ese historial.

### 14:35–15:00 · Cierre conjunto

**Pantalla:** cámara de Alejandro y diapositiva final; insertar después el
enlace real del vídeo en `docs/video.md`.

**Alejandro dice:**

> El buscador mejora claramente la calidad, seguridad y recuperación, pero no
> cumple todavía la latencia bajo 50 clientes. Esa limitación queda medida y
> documentada.

**Juan dice, grabado como plano final o añadido por el editor:**

> Gracias por ver la entrega del proyecto 02.

## Lista de edición

- Duración final entre 14:00 y 16:00.
- Juan ocupa aproximadamente 7:30 y Alejandro aproximadamente 7:30.
- Recortar silencios, pero no eliminar la explicación de CA3.
- Comprobar que no aparecen contraseñas ni archivos `.env`.
- Añadir el enlace final en `docs/video.md` tras subir el vídeo.
