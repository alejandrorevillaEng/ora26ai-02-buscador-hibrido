# Datos de F2

`generar.py` crea datos sintéticos deterministas con `random.seed(42)` y no guarda contraseñas ni credenciales.

## Uso

Desde la raíz del repositorio y con `config/.env` cargado:

```bash
set -a; source config/.env; set +a
python3 datos/generar.py --porcentaje 1 --cargar
python3 datos/generar.py --porcentaje 100 --cargar --reiniciar
```

La primera ejecución carga 800 productos para verificar el modelo y la conexión. La segunda carga los 80.000 productos, cinco tallas por producto, 1.000 clientes, 10.000 búsquedas, 224 sinónimos, 200 preguntas y sus relaciones de relevancia. La carga usa `executemany()` y `COMMIT` por lote de 200 filas, como exige ADR-004.

Los vectores se crean como filas vacías en F2; F4 calcula e inserta los embeddings de 384 dimensiones. `productos_vec` conserva la relación con `productos` para poder regenerarlos. Las preguntas calculan sus relevantes por categoría, color, ocasión y stock disponible, y los guardan en `PREGUNTAS_RELEVANTES`.

El generador produce siempre el mismo catálogo, stock y preguntas para una misma semilla. Las fechas del historial se basan en la hora de ejecución y no forman parte del hash del catálogo.
