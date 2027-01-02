# F9 · Restauracion en limpio y release

## Exportacion

Desde la raiz del repositorio, con `config/.env` configurado:

```bash
bash scripts/exportar.sh release/f9
cd release/f9 && sha256sum -c SHA256SUMS && cd ../..
```

El directorio `release/f9` contiene el dump, el log y sus hashes. El dump no se sube a Git; se adjunta a la release de GitHub.

## Restauracion en un contenedor nuevo

1. Preparar una copia de `config/.env` en la maquina destino sin incluirla en Git.
2. Antes de ejecutar cualquier script, seleccionar explícitamente el entorno limpio:

   ```bash
   export CONT=oraia-02-prueba VOLUMEN=oraia-02-prueba-data PUERTO=1503
   ```

3. Levantar un contenedor limpio con `scripts/desplegar.sh` y confirmar `scripts/verificar.sh`.
4. Ejecutar `scripts/restaurar.sh release/f9/brisa_owner_f9.dmp`.
5. Ejecutar `scripts/desplegar.sh` de nuevo si es necesario para recompilar el paquete, recrear índices y reaplicar los permisos de F7.
6. Comprobar `scripts/verificar.sh` y ejecutar `tests/acceso.sh` para verificar permisos, Redaction y auditoría después de `TABLE_EXISTS_ACTION=REPLACE`.
7. Ejecutar `scripts/aceptacion.sh` y conservar su salida. En esta entrega el
   resultado reproducible es `5 PASS` y CA3 no conforme; E09 se genera
   igualmente, dejando CA3 documentado como no conforme. Los scripts `tests/ca3.sh` y `tests/ca4.sh` llegan
   con F6 (PR #21), que debe estar fusionado antes de cerrar F9.
8. Desde la raíz del repositorio, comprobar los hashes con `cd release/f9 && sha256sum -c SHA256SUMS && cd ../..`.
9. Guardar la salida con `scripts/evidencia.sh F9-restauracion ...` y comparar recuentos con E02 y E04.

## Medicion de restauracion

En `oraia-02-prueba` (puerto `1503`), con el dump de `153706496` bytes y sin completar fases manualmente:

- El job Data Pump termino correctamente en `6 min 43 s`.
- La reconstruccion de `IX_PRODUCTOS_HNSW` tardo `111 s`.
- La reconstruccion del indice Oracle Text tardo `82 s`.
- El tiempo total del script, incluida la copia y la preparacion, fue `596,32 s`.
- Se importaron `80.000` productos, `80.000` vectores, `400.000` filas de stock y `10.000` historiales.

La aceptación final reproducible se ejecutó en `oraia-02-prueba`: CA1, CA2, CA4, CA5 y CA6 pasan; CA3 queda no conforme con `3327,9 ms` frente al objetivo `<200 ms`. La medición previa de `oraia-02` fue `767,1 ms` y se conserva sin sustituirla. En CA3: 50 sesiones, pool de 4, throughput `30,3 búsquedas/s`, errores `0`, bloqueos de fila `0`, espera principal `resmgr:cpu quantum` y máximo `4043,6 ms`. Aunque no haya `6 PASS`, esta medición se incluye en E09 y CA3 queda explícitamente no conforme.

El cierre de F9 no incluye otra optimización de CA3 sin un cambio concreto, medido y revisado.

## Release

La release debe incluir el tag `v1.0`, el código del repositorio, `SHA256SUMS`, el dump Data Pump y la evidencia E09 con los seis criterios y su estado real, incluidos los criterios no conformes. No debe incluir `config/.env`, `login.sql`, contraseñas ni cachés de Python.
