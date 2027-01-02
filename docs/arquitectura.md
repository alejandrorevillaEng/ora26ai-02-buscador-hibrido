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
            TXT[(Índice Oracle Text CONTEXT)]
          end
          subgraph TS2["BRISA_IA"]
            VEC[(PRODUCTOS_VEC · VECTOR)]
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
  P["Texto del cliente<br/>«pantalon vaquro azl»<br/>+ talla"] --> L["Léxica · Oracle Text<br/>CONTAINS fuzzy · hasta 200 candidatos"]
  P --> E["Embedding de la pregunta"] --> S["Semántica · HNSW<br/>VECTOR_DISTANCE coseno · 20 vecinos"]
  L --> X["Filtro de talla y stock > 0<br/>en cada lista"]
  S --> X
  X --> F["Fusión RRF<br/>Σ 1/(60 + puesto)"]
  F --> R["Top-10 + origen<br/>(léxico, semántico o ambos)"]
  L -. "si todas las palabras coinciden<br/>y hay stock: respuesta directa" .-> R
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

Definido por E048 en F2 (`sql/20_modelo.sql`), con los volúmenes cargados:

| Tabla | Tablespace | Filas | Clave |
|---|---|---|---|
| `PRODUCTOS` (nombre, descripción, categoría, color, precio) | BRISA_DATOS | 80.000 | `producto_id` |
| `TALLAS_STOCK` (producto, talla, stock) | BRISA_DATOS | 400.000 (5 tallas por producto) | (`producto_id`, `talla`) |
| `SINONIMOS` | BRISA_DATOS | 224 | `termino` |
| `CLIENTES` | BRISA_DATOS | 1.000 | `cliente_id` |
| `HISTORIAL_BUSQUEDAS` | BRISA_DATOS | 10.000 | `busqueda_id` |
| `PRODUCTOS_VEC` (`VECTOR(384, FLOAT32)`) | BRISA_IA | 80.000 | `producto_id` |
| `PREGUNTAS_PRUEBA` y relevantes | BRISA_DATOS | 200 | `pregunta_id` |

## Previsión de capacidad

> **Tamaños medidos** el 2027-01-02 en `oraia-02` (`dba_segments` y `v$vector_memory_pool`), con los 80.000 productos y los dos índices cargados. Sustituyen a la estimación de F3.

**Supuestos:**
- El catálogo crece un **2 % al mes**, y los datos y los índices crecen en la misma proporción.
- Hay **10.000 búsquedas al día** de unos 100 B cada una en el historial, que se purga a los **6 meses** (ADR-005). El historial se estabiliza en unos **180 MB**.

| Tablespace | Qué contiene | Medido |
|---|---|---|
| `BRISA_IA` | `PRODUCTOS_VEC` | 160 MB |
| `BRISA_DATOS` | `PRODUCTOS` y `TALLAS_STOCK` (31 MB), índice HNSW en disco (48 MB), índice Oracle Text (22 MB) y tablas pequeñas | 103 MB |
| `BRISA_IDX` | Índices B-tree | 51 MB |
| **Total en disco** | | **314 MB** (unos 494 MB con el historial lleno) |

**Cuándo se agotaría cada límite:**

| Límite | Capacidad | Aviso del 80 % | Se agota | Comentario |
|---|---|---|---|---|
| **Vector Pool** (224 MB útiles para el índice, de los 256M de `VECTOR_MEMORY_SIZE`) | 142 MB usados | mes 11 | **mes 23** | **Es el primer límite.** Las alertas de espacio no lo ven, así que `salud.sql` lo vigila en el apartado 8. Antes de agotarlo: subir el pool (hasta donde lo permitan los 2 GB de RAM) o bajar la dimensión del vector (ADR-002) |
| `BRISA_DATOS` (máx. 400 MB) | 103 MB + 180 MB de historial | mes 15 | mes 38 | **Segundo límite**, por el historial |
| `BRISA_IA` (máx. 400 MB) | 160 MB | mes 34 | mes 46 | |
| `BRISA_IDX` (máx. 150 MB) | 51 MB | mes 43 | mes 54 | |
| Solución < 1 GB (caso) | 314 MB + 180 MB de historial | | no se puede superar | Los máximos suman 950 MB (ADR-001): antes se llenaría un tablespace |
| 12 GB de Oracle Free | | | no se alcanza a este ritmo | |

**Conclusión para la dirección:** con este crecimiento, el disco no es el problema; lo es la **memoria del índice vectorial**. Con el pool actual hay margen para unos dos años. Pasado ese tiempo, o si el catálogo crece mucho más rápido, la edición Free (2 GB de RAM) se queda corta. Esto va como riesgo en el informe.
