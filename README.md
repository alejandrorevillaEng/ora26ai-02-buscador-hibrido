# ora26ai-02-buscador-hibrido

Buscador híbrido del catálogo de Moda Brisa sobre Oracle AI Database 26ai Free.
Combina Oracle Text, embeddings MiniLM multilingües, búsqueda vectorial HNSW y
fusión RRF dentro de la base de datos.

| Rol | Alumno | Código | Fases |
|---|---|---|---|
| A | Alejandro Revilla Blanco | E054 | F1 entorno, F3 operación, F6 concurrencia, F7 seguridad, F8 continuidad |
| B | Juan Francisco Navarro Cruz | E048 | F2 datos, F4 solución de IA, F5 rendimiento, F9 release |

## Requisitos

- Docker y Bash (probado en WSL 2 con Ubuntu 24.04).
- Python 3.12, con el entorno en `~/.venv-abd`, que es donde lo buscan los scripts.

## Puesta en marcha desde cero

Todo se ejecuta desde la raíz del repositorio.

1. **Configuración.** Copiar la plantilla y rellenarla. `config/.env` no se sube a Git.

   ```bash
   cp config/.env.example config/.env
   ```

2. **Entorno de Python.**

   ```bash
   python3 -m venv ~/.venv-abd
   ~/.venv-abd/bin/pip install -r requirements.txt
   ```

3. **Primer despliegue.** Crea el contenedor, la PDB, las cuentas, el modelo, la API y los permisos.
   Los índices de texto y vectorial quedan pendientes (`PEND`) hasta que haya datos.

   ```bash
   bash scripts/desplegar.sh
   ```

4. **Datos y embeddings.** `--reiniciar` borra los datos anteriores: usarlo solo en una instalación nueva.

   ```bash
   set -a; source config/.env; set +a
   ~/.venv-abd/bin/python datos/generar.py --porcentaje 100 --cargar --reiniciar --verificar
   ~/.venv-abd/bin/python datos/embeddings.py
   ```

5. **Segundo despliegue.** Con los 80.000 embeddings cargados, crea los dos índices.

   ```bash
   bash scripts/desplegar.sh
   bash scripts/verificar.sh
   ```

## Pruebas

```bash
bash tests/acceso.sh           # 20 pruebas de acceso (F7)
bash scripts/aceptacion.sh     # los 6 criterios de aceptación
```

`aceptacion.sh` mide los criterios de verdad. CA5 borra el índice vectorial y hace Flashback de la
PDB, así que no debe haber nadie más escribiendo en ella.

Para restaurar en otro contenedor, seguir el [runbook de F9](docs/runbook-f9.md).
`scripts/restaurar.sh` exige elegir el contenedor de prueba de forma explícita.

## Resultado de aceptación

**5 de 6 criterios.** CA1, CA2, CA4, CA5 y CA6 pasan. CA3 no cumple el objetivo de p95 `< 200 ms`
con 50 búsquedas a la vez:

| Medición de CA3 | Contenedor | p95 |
|---|---|---|
| Carga final de F6 | `oraia-02` | `599,3 ms` |
| Instalación limpia de F9 | `oraia-02-prueba` | `3.327,9 ms` |

La causa y el análisis están en el [ADR-004](docs/adr/ADR-004-concurrencia.md).

## Documentación

- [Informe para la dirección](docs/informe/informe.md) ([PDF](docs/informe/informe.pdf))
- [Caso y criterios de aceptación](docs/caso.md)
- [Matriz de trazabilidad](docs/matriz.md)
- [Arquitectura y mapa del proceso](docs/arquitectura.md)
- Decisiones: [ADR-001](docs/adr/ADR-001-organizacion-fisica.md), [ADR-002](docs/adr/ADR-002-solucion-ia.md), [ADR-003](docs/adr/ADR-003-rendimiento.md), [ADR-004](docs/adr/ADR-004-concurrencia.md), [ADR-005](docs/adr/ADR-005-seguridad.md) y [ADR-006](docs/adr/ADR-006-continuidad.md)
- [Evidencias por fase](docs/evidencias/)
- [Vídeo](docs/video.md)
- [Uso de IA](docs/bitacora/u10-ia.md)
