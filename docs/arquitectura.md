# Arquitectura y mapa del proceso

## Diagrama de arquitectura

```mermaid
flowchart TB
  subgraph PC["Portátil · WSL 2 + Docker"]
    subgraph C["Contenedor oraia-02 · puerto 1502 → 1521 · volumen oraia-02-data"]
      subgraph CDB["CDB FREE · 26ai Free"]
        subgraph PDB["PDB IAPDB · servicio iapdb"]
          subgraph TS1["BRISA_DATOS"]
            PROD[(PRODUCTOS · TALLAS_STOCK · SINONIMOS)]
            CLI[(CLIENTES)]
            HIST[(HISTORIAL_BUSQUEDAS)]
          end
          subgraph TS2["BRISA_IA"]
            VEC[(PRODUCTOS_VEC · VECTOR)]
            TXT[(Índice Oracle Text CONTEXT)]
          end
          subgraph TS3["BRISA_IDX"]
            IDX[(Índices B-tree)]
          end
          HNSW{{Índice HNSW en Vector Pool}}
          VAGR[[V_BUSQUEDAS_AGREGADAS]]
          AUD[(UNIFIED_AUDIT_TRAIL)]
        end
      end
    end
    RMAN[/RMAN + archivelogs · Data Pump/]
  end

  Cliente((Cliente web)) -- ROL_CLIENTE --> Q[Procedimiento de búsqueda híbrida]
  Catalogo((Responsable de catálogo)) -- ROL_CATALOGO --> PROD
  Analista((Analista de marketing)) -- ROL_ANALISTA --> VAGR

  Q --> TXT
  Q --> HNSW
  HNSW --- VEC
  Q -- filtros talla/stock --> PROD
  Q -- registra --> HIST
  HIST -- agregado --> VAGR
  HIST -. Data Redaction cliente_id .- HIST
  HIST -. auditoría SELECT .-> AUD
  PDB -. backup diario .-> RMAN
```

**Dónde está cada control de seguridad (ADR-005):**
- roles por actor en las flechas de entrada;
- Data Redaction sobre `HISTORIAL_BUSQUEDAS.cliente_id`;
- vista de agregados para el analista;
- auditoría unificada de los SELECT sobre el historial, del DDL y de los inicios de sesión fallidos;
- `BRISA_OWNER` sin `CREATE SESSION` (ADR-001).

## Flujo de la IA: de la pregunta a la respuesta

```mermaid
flowchart LR
  P["Texto del cliente<br/>«pantalon vaquro azl»<br/>+ talla"] --> L["Léxica · Oracle Text<br/>CONTAINS fuzzy · top-50"]
  P --> E["Embedding de la pregunta"] --> S["Semántica · HNSW<br/>VECTOR_DISTANCE coseno · top-50"]
  L --> F["Fusión RRF<br/>Σ 1/(60 + puesto)"]
  S --> F
  F --> X["Filtros en la misma consulta<br/>talla y stock > 0<br/>sobrecaptura si son selectivos"]
  X --> R["Top-10 + origen<br/>(léxico, semántico o ambos)"]
  R --> H["Historial<br/>(marca sin resultados)"]
```

El detalle (nombre + descripción, MiniLM multilingüe de 384 dimensiones y filtros adaptativos) lo decide **ADR-002 (B)**; el ajuste de índices, estadísticas y `TARGET ACCURACY` lo concreta **ADR-003 (B)**.

## Mapa del proceso

| Fase | Quién | Entra | Sale | Decisiones |
|---|---|---|---|---|
| Diseño | A + B | Enunciado del caso | `caso.md`, matriz, arquitectura, ADR-001 a 006 «propuesta» | Todas en borrador |
| F1 Entorno | A | Imagen de los labs | Repositorio, `oraia-02`, `IAPDB`, `desplegar.sh`, `verificar.sh`, `evidencia.sh`, E01 | Imagen por digest, `FILE_NAME_CONVERT`, repositorio público |
| F2 Datos | B | Modelo de datos | `20_modelo.sql`, `generar.py` (semilla 42), 80.000 productos, `preguntas.csv`, E02 | Tablas, tipos, casos trampa |
| F3 Operación | A | ADR-001 | Tablespaces, cuentas, job, alerta, `salud.sql`, `VECTOR_MEMORY_SIZE`, previsión, E03 | ADR-001 → aceptada |
| F4 Solución de IA | B | Datos de F2 y Vector Pool de F3 | Embeddings, HNSW, CONTEXT, consulta híbrida, recall de 3 variantes, E04 | ADR-002 → aceptada |
| F5 Rendimiento | B | Consulta de F4 | Línea base y cambios uno a uno, p50/p95, planes, E05 | ADR-003 → aceptada |
| F6 Concurrencia | A | Consulta de F4 y datos de F2 | `carga.sh`, p95 por nivel, conflicto resuelto, E06 | ADR-004 → aceptada |
| F7 Seguridad | A | Modelo de F2 | Roles, 9 usuarios, vista, Redaction, auditoría, `tests/acceso.sh` (20 pruebas), E07 | ADR-005 → aceptada |
| F8 Continuidad | A | Índices de F4 | ARCHIVELOG, RMAN, runbook, simulacro cronometrado, E08 | ADR-006 → aceptada |
| F9 Release | B (+A) | Todo lo anterior | `expdp` + SHA256SUMS, restauración en `oraia-02-prueba`, tag v1.0, E09 | Qué va en la release |
| Aceptación | A + B | Todo | `aceptacion.sh` (CA1–CA6), informe, vídeo | Recomendación a la dirección |

## Modelo de datos

> **(B)** Lo define E048 en F2 (`sql/20_modelo.sql`). Primera propuesta, para la revisión:

| Tabla | Tablespace | Volumen previsto | Clave |
|---|---|---|---|
| `PRODUCTOS` (nombre, descripción, categoría, color, precio) | BRISA_DATOS | 80.000 | `producto_id` |
| `TALLAS_STOCK` (producto, talla, stock) | BRISA_DATOS | unas 400.000 (≈ 5 tallas por producto) | (`producto_id`, `talla`) |
| `SINONIMOS` | BRISA_DATOS | cientos | `termino` |
| `CLIENTES` | BRISA_DATOS | 1.000 | `cliente_id` |
| `HISTORIAL_BUSQUEDAS` | BRISA_DATOS | decenas de miles | `busqueda_id` |
| `PRODUCTOS_VEC` (`VECTOR(384, FLOAT32)`) | BRISA_IA | 80.000 (≈ 123 MB) | `producto_id` |
| `PREGUNTAS_PRUEBA` y relevantes | BRISA_DATOS | 200 | `pregunta_id` |

## Previsión de capacidad

> **Estimación de F3 (2026-12-08), hecha antes de cargar los datos.** Cuando exista la E02 (F2), se sustituye por los tamaños medidos en `dba_segments`.

**Supuestos:**
- El catálogo crece un **2 % al mes**: unos 1.600 productos nuevos.
- Hay **10.000 búsquedas al día** de unos 100 B cada una en el historial, que se purga a los **6 meses** (ADR-005).
- Los vectores son `VECTOR(384, FLOAT32)` = 1.536 B por producto.

| Segmento | Tablespace | Tamaño inicial | Crecimiento al mes |
|---|---|---|---|
| `PRODUCTOS` (~350 B por fila) | BRISA_DATOS | ~35 MB | +0,7 MB |
| `TALLAS_STOCK` (~400.000 filas) | BRISA_DATOS | ~15 MB | +0,3 MB |
| `CLIENTES`, `SINONIMOS`, preguntas | BRISA_DATOS | < 2 MB | ~0 |
| `HISTORIAL_BUSQUEDAS` | BRISA_DATOS | 0 | +30 MB; se estabiliza en **~180 MB** por la purga de 6 meses |
| `PRODUCTOS_VEC` | BRISA_IA | ~135 MB | +2,7 MB |
| Índice Oracle Text | BRISA_IA | ~15 MB | +0,3 MB |
| Índices B-tree | BRISA_IDX | ~20 MB | +0,4 MB |
| **Total en disco** | | **~220 MB** (~400 MB con el historial lleno, desde el mes 6) | **~+4,4 MB** a partir del mes 6 |

**Cuándo se agotaría cada límite:**

| Límite | Capacidad | Mes en que se agota | Comentario |
|---|---|---|---|
| **Vector Pool** (`VECTOR_MEMORY_SIZE` 256M) | El HNSW ocupa ~1,3 veces los vectores: ~160 MB hoy, +3,5 MB/mes | **unos 27 meses** | **Es el primer límite.** Las alertas de espacio no lo ven, así que `salud.sql` lo vigila en el apartado 8. Antes de agotarlo: subir el pool (hasta donde lo permitan los 2 GB de RAM) o bajar la dimensión del vector (ADR-002) |
| Solución < 1 GB (caso) | ~400 MB estable, +4,4 MB/mes | no se puede superar | Los máximos suman 950 MB (ADR-001), así que antes se llenaría `BRISA_IA`. Holgado gracias a la purga del historial |
| `BRISA_IA` (máx. 400 MB) | ~150 MB, +3 MB/mes | unos 83 meses (7 años) | **Segundo límite.** La alerta del 80 % salta en el mes ~57 |
| `BRISA_DATOS` (máx. 400 MB) | ~230 MB estable, +1 MB/mes | unos 170 meses (14 años) | La alerta del 80 % salta en el mes ~90 |
| `BRISA_IDX` (máx. 150 MB) | ~20 MB, +0,4 MB/mes | más de 25 años | |
| 12 GB de Oracle Free | | no se alcanza a este ritmo | |

**Conclusión para la dirección:** con este crecimiento, el disco no es el problema; lo es la **memoria del índice vectorial**. Con el pool actual hay margen para unos dos años. Pasado ese tiempo, o si el catálogo crece mucho más rápido, la edición Free (2 GB de RAM) se queda corta. Esto va como riesgo en el informe.
