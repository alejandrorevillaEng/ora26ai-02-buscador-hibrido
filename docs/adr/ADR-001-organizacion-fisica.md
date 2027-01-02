# ADR-001 · Organización física: tablespaces, cuotas, esquemas y cuentas

Estado: aceptado (2026-12-10; propuesto el 2026-12-08) · Autor: E054 · Revisor: E048 · Tema: T5 · Fase: F3

## Contexto

La solución vive entera en la PDB `IAPDB` de una Oracle AI Database 26ai Free: 2 CPU, 2 GB de RAM y 12 GB de datos. Además, el caso exige que **ocupe menos de 1 GB**. Hay tres tipos de datos con comportamientos distintos:

- **Negocio:** 80.000 productos, tallas y stock, 1.000 clientes y el historial de búsquedas. Crece con el catálogo y con el uso.
- **IA:** un vector por producto (≈ 80.000 × 384 dim × 4 B ≈ 123 MB) y el índice Oracle Text. Se regeneran a partir del negocio.
- **Índices** B-tree de las consultas y de los filtros (talla, stock).

También hay tres formas de acceder: el dueño de los objetos (solo despliegues), la aplicación del buscador (a diario) y la operación (monitorización y mantenimiento). Si todo estuviera en `USERS` con un único esquema, no se podría acotar quién llena qué ni aplicar el mínimo privilegio.

## Opciones

1. **Un tablespace y un esquema** (`USERS`, un usuario para todo).
2. **Tres tablespaces por tipo de dato y tres cuentas por función**, con cuotas.
3. Un tablespace por tabla.

## Decisión

**Opción 2.**

| Tablespace | Contenido | Tamaño inicial | Crecimiento | Máximo |
|---|---|---|---|---|
| `BRISA_DATOS` | Tablas de negocio e historial | 200 MB | AUTOEXTEND NEXT 50 MB | 400 MB |
| `BRISA_IA` | Vectores, índice vectorial (segmentos en disco) y tablas de Oracle Text | 200 MB | AUTOEXTEND NEXT 50 MB | 400 MB |
| `BRISA_IDX` | Índices B-tree | 100 MB | AUTOEXTEND NEXT 25 MB | 150 MB |

Los máximos suman **950 MB**, así que la propia base impide pasar del límite de 1 GB del caso, aunque fallen las alertas. Con la previsión de F3, el uso estable es de unos 230, 150 y 20 MB, con margen en los tres.

| Cuenta | Función | Privilegios | Cuotas |
|---|---|---|---|
| `BRISA_OWNER` | Dueña de todos los objetos | **Sin `CREATE SESSION`**: solo se usa al desplegar, con `ALTER SESSION SET CURRENT_SCHEMA` o un proxy desde la cuenta de despliegue | ilimitada en los 3 |
| `BRISA_APP` | Aplicación del buscador | `CREATE SESSION` y los roles por actor de ADR-005 (SELECT y EXECUTE concretos) | ninguna |
| `BRISA_OPS` | Operación | `CREATE SESSION`, `SELECT_CATALOG_ROLE` y ejecución de los jobs de mantenimiento | ninguna |

- **Vector Pool:** `VECTOR_MEMORY_SIZE = 256M` en el SPFILE, con reinicio. El índice HNSW vive en memoria: unos 123 MB de vectores más el grafo, con margen. Con 0, la creación falla con ORA-51962.
- **Mantenimiento automático** con `DBMS_SCHEDULER`: estadísticas del esquema cada noche y purga del historial con más de 6 meses (ADR-005).
- **Alerta de espacio** con `DBMS_SERVER_ALERT`: aviso al 80 % y crítico al 90 % por tablespace.

## Consecuencias

- \+ Cada tipo de dato tiene su límite: un fallo en la carga de vectores no llena el espacio del negocio.
- \+ El mínimo privilegio sale de la estructura: nadie se conecta como dueño de los objetos.
- \+ La previsión de capacidad se puede hacer por tablespace (en `arquitectura.md`, F3).
- − Con un máximo ajustado, un tablespace lleno da ORA-01653/ORA-01688 y la carga falla. Se acepta: antes salta la alerta del 80 %, y ampliar el máximo es una decisión consciente que hay que justificar frente al límite de 1 GB. (Revisión de E048 en el PR #13: la primera versión sumaba 1,5 GB.)
- − 256 MB de Vector Pool salen de una SGA pequeña (2 GB de RAM en total). Se comprobará en F5 que no empeora la caché de bloques.
- − Hay que dar privilegios a cada rol a mano (más trabajo en F7).
- − El índice de Oracle Text y la parte en disco del índice vectorial han quedado en `BRISA_DATOS`, no en `BRISA_IA`, porque `sql/30_ia.sql` no indica tablespace. Los vectores sí están en `BRISA_IA`. No se mueven: `BRISA_DATOS` usa 103 de 400 MB, y recrear los índices obligaría a repetir las pruebas.

## Cómo se comprueba

- `sql/10_tablespaces.sql` y `sql/15_cuentas.sql`, ejecutados por `desplegar.sh`.
- Evidencia E03 (F3): `DBA_TABLESPACES`, `DBA_TS_QUOTAS`, `DBA_USERS` y la salida de `salud.sql`.
- Que `BRISA_OWNER` no pueda conectarse (ORA-01017, porque es una cuenta solo de esquema creada con `NO AUTHENTICATION`) está en la E03 y entre las pruebas denegadas de `tests/acceso.sql` (F7).
- El tamaño total de los segmentos es menor de 1 GB (E02 y E03).
