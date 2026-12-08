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
| F7 Seguridad | A | Modelo de F2 | Roles, 9 usuarios, vista, Redaction, auditoría, `acceso.sql` (20 pruebas), E07 | ADR-005 → aceptada |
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

> Se completa en F3 (A): el crecimiento al mes por tablespace y el mes en que se agotarían los 12 GB de Free y el límite de 1 GB del caso.
