# Caso 02 · Buscador semántico del catálogo con búsqueda híbrida

Proyecto 02 · Moda Brisa (retail) · Certificación 1Z0-184
Estudiante A (plataforma, concurrencia y continuidad): E054 · Estudiante B (datos, IA y rendimiento): E048

## El problema

Moda Brisa vende moda online con un catálogo de **80.000 productos**. El buscador actual es un `LIKE` sobre el nombre, y el **18 % de las búsquedas termina sin resultados**. Cada búsqueda sin resultados es una venta que probablemente se pierde. Hay tres causas:

- **Sinónimos:** el cliente escribe «cazadora» y el producto se llama «chaqueta».
- **Erratas:** «pantalon vaquro».
- **Búsquedas vagas:** «algo para una boda en verano», donde no coincide ninguna palabra del nombre.

## Qué se construye

Un buscador híbrido dentro de Oracle AI Database 26ai Free:

- **parte léxica** con Oracle Text (`CONTEXT` + `fuzzy`), para las erratas y las coincidencias exactas;
- **parte semántica** con vectores e índice HNSW, para los sinónimos y las búsquedas vagas;
- **fusión** de las dos listas con **RRF** (k = 60, top-50 de cada lado);
- **filtros de talla y de stock > 0 en la misma consulta**, para no enseñar nunca algo que no se puede comprar.

## Actores

| Actor | Puede | No puede |
|---|---|---|
| Cliente web | Buscar y filtrar | Ver el historial de otros clientes |
| Responsable de catálogo | Mantener productos y sinónimos | Ver el historial de búsquedas identificado |
| Analista de marketing | Ver las búsquedas agregadas sin resultados | Saber qué buscó cada cliente |

## Requisitos funcionales

- **RF1:** devolver los 10 productos más relevantes, ordenados.
- **RF2:** tolerar erratas y sinónimos.
- **RF3:** filtrar por talla y stock.
- **RF4:** registrar las búsquedas sin resultados.
- **RF5:** indicar si cada producto llegó por la parte léxica, la semántica o las dos.

## Cifras que mandan

| Requisito | Cifra | Tema | Fase |
|---|---|---|---|
| Usuarios a la vez | 50 búsquedas | T8 | F6 |
| Respuesta | < 200 ms p95 | T6 | F5 |
| Calidad | recall@10 ≥ 90 % y «sin resultados» < 5 % | T10 | F4 |
| Volumen | 80.000 productos | T5 | F2–F3 |
| Confidencialidad | historial de búsquedas | T7 | F7 |
| Continuidad | RPO 24 h / RTO 1 h | T9 | F8 |
| Normativa | RGPD | T7 | F7 |

## Restricciones

- Oracle Free: 2 CPU, 2 GB de RAM y 12 GB de datos. **La solución ocupa menos de 1 GB.**
- Solo datos sintéticos, generados con semilla fija.
- Sin nube ni servicios de pago: todo corre en el portátil (WSL 2 + Docker).
- Contenedor propio (`oraia-02`, puerto 1502), distinto del de los labs, y toda la solución en la PDB `IAPDB`.

## Datos mínimos

- 80.000 productos, 1.000 clientes con historial y 200 consultas de prueba con sus productos relevantes (40 con erratas y 40 con sinónimos).
- Casos que tienen que estar:
  - **normal:** «vestido rojo de fiesta»;
  - **límite:** «camiseta» con 9.000 coincidencias, o un filtro que deja solo 3 productos;
  - **trampa:** «pantalon vaquro azl», «cazadora», o un producto sin stock que no debe salir.

## Criterios de aceptación

| CA | Qué | Umbral |
|---|---|---|
| CA1 | Recall@10 | ≥ 90 % en 200 consultas |
| CA2 | Búsquedas sin resultados | < 5 % (hoy 18 %) |
| CA3 | p95 con 50 búsquedas a la vez | < 200 ms |
| CA4 | Productos sin stock o sin la talla pedida en los resultados | 0 en 50 consultas con filtro |
| CA5 | Restaurar tras perder el índice vectorial | RTO ≤ 1 h, recall igual (±1 %) |
| CA6 | Híbrida frente a solo léxica | ≥ +20 puntos de recall en erratas y sinónimos |

## Preguntas abiertas y dónde se responden

| Pregunta | Dónde |
|---|---|
| ¿Qué texto se vectoriza? | ADR-002 (B) |
| ¿Qué peso tiene lo léxico y qué peso lo semántico en la fusión? | ADR-002 (B), medido en F4 |
| ¿Filtrar antes o después de la búsqueda vectorial? | ADR-002 / ADR-003 (B), medido en F4–F5 |
| ¿Cuánto se puede bajar la precisión objetivo del índice sin romper el recall@10? | ADR-003 (B), medido en F5 |

## Aclaraciones del equipo

- El repositorio es público para poder proteger `main` sin GitHub Pro (ver la entrada 1 de `docs/bitacora/u10-ia.md`). Las contraseñas solo están en `config/.env`, que no se sube.
- El historial de búsquedas se guarda 6 meses y la auditoría 90 días (ADR-005).
