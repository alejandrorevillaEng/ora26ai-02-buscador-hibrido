# F9 · Restauracion en limpio y release

## Exportacion

Desde la raiz del repositorio, con `config/.env` configurado:

```bash
bash scripts/exportar.sh release/f9
sha256sum -c release/f9/SHA256SUMS
```

El directorio `release/f9` contiene el dump, el log y sus hashes. El dump no se sube a Git; se adjunta a la release de GitHub.

## Restauracion en un contenedor nuevo

1. Preparar una copia de `config/.env` en la maquina destino sin incluirla en Git.
2. Levantar un contenedor limpio con `scripts/desplegar.sh` y confirmar `scripts/verificar.sh`.
3. Copiar el dump a la ruta de Data Pump del contenedor destino.
4. Crear el directorio Oracle `BRISA_EXPORT` y conceder `READ, WRITE` a `SYSTEM`.
5. Ejecutar `impdp` con `schemas=BRISA_OWNER`, `DIRECTORY=BRISA_EXPORT`, `DUMPFILE=brisa_owner_f9.dmp`, `TABLE_EXISTS_ACTION=REPLACE` y `EXCLUDE=STATISTICS`.
6. Ejecutar `scripts/desplegar.sh` de nuevo si es necesario para recompilar el paquete, recrear índices y reaplicar los permisos de F7.
7. Comprobar `scripts/verificar.sh` y ejecutar `tests/acceso.sh` para verificar permisos, Redaction y auditoría después de `TABLE_EXISTS_ACTION=REPLACE`.
8. Ejecutar `tests/ca1.sh`, `tests/ca2.sh`, `tests/ca3.sh`, `tests/ca4.sh`, `tests/ca5.sh` y `tests/ca6.sh`.
9. Guardar la salida con `scripts/evidencia.sh F9-restauracion ...` y comparar recuentos con E02 y E04.

## Release

La release debe incluir el tag `v1.0`, el código del repositorio, `SHA256SUMS`, el dump Data Pump y la evidencia E09. No debe incluir `config/.env`, `login.sql`, contraseñas ni cachés de Python.
