# ora26ai-02-buscador-hibrido

Buscador híbrido del catálogo de Moda Brisa sobre Oracle AI Database 26ai Free.
Combina Oracle Text, embeddings MiniLM multilingües, búsqueda vectorial HNSW y
fusión RRF dentro de la base de datos. El despliegue es reproducible con
`scripts/desplegar.sh` y se comprueba con `scripts/verificar.sh`.

## Uso rápido

```bash
cp config/.env.example config/.env
# completar config/.env sin subirlo a Git
bash scripts/desplegar.sh
bash scripts/verificar.sh
```

La carga de datos y la aceptación se ejecutan según el entorno seleccionado en
`config/.env`. No ejecutar restauraciones sobre producción: `scripts/restaurar.sh`
requiere seleccionar explícitamente el contenedor de prueba.

## Entrega

- [Informe](docs/informe/informe.md)
- [Informe PDF](docs/informe/informe.pdf)
- [Matriz de trazabilidad](docs/matriz.md)
- [Guion del vídeo](docs/guion-video.md)
- [Plantilla y requisitos del vídeo](docs/video.md)
- [Arquitectura](docs/arquitectura.md)
- [ADR-003: rendimiento](docs/adr/ADR-003-rendimiento.md)
- [ADR-006: continuidad](docs/adr/ADR-006-continuidad.md)
- [Runbook F9](docs/runbook-f9.md)

## Resultado de aceptación

CA1, CA2, CA4, CA5 y CA6 pasan. CA3 queda no conforme: el p95 reproducible
final en `oraia-02-prueba` fue `3327,9 ms` frente al objetivo de `<200 ms`.
E09 no se genera porque la aceptación no termina con `6 PASS`.
