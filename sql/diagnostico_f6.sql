-- sql/diagnostico_f6.sql: dónde gasta el tiempo BUSCAR_HIBRIDA (F6 → F5). Como SYSDBA, dentro de IAPDB.
-- Compara la rama semántica con el filtro de talla y stock DENTRO del HNSW (como en sql/40_busqueda.sql)
-- con la misma rama filtrando DESPUÉS de pedir 200 vecinos. Uso: sysdba < sql/diagnostico_f6.sql
SET TIMING ON FEEDBACK OFF HEADING OFF LINESIZE 200
ALTER SESSION SET CONTAINER = IAPDB;
ALTER SESSION SET CURRENT_SCHEMA = BRISA_OWNER;
VARIABLE e VECTOR
-- vector de consulta: el de un producto real (un vestido rojo), para no depender del cliente Python
EXEC SELECT embedding INTO :e FROM productos_vec WHERE producto_id = 7300
PROMPT == semántica sin filtro x3
SELECT COUNT(*) FROM (SELECT v.producto_id FROM productos_vec v ORDER BY VECTOR_DISTANCE(v.embedding, :e, COSINE) FETCH APPROX FIRST 50 ROWS ONLY);
SELECT COUNT(*) FROM (SELECT v.producto_id FROM productos_vec v ORDER BY VECTOR_DISTANCE(v.embedding, :e, COSINE) FETCH APPROX FIRST 50 ROWS ONLY);
SELECT COUNT(*) FROM (SELECT v.producto_id FROM productos_vec v ORDER BY VECTOR_DISTANCE(v.embedding, :e, COSINE) FETCH APPROX FIRST 50 ROWS ONLY);
PROMPT == semántica con talla L dentro del HNSW (como en 40_busqueda.sql) x2
SELECT COUNT(*) FROM (SELECT v.producto_id FROM productos_vec v WHERE EXISTS (SELECT 1 FROM tallas_stock s WHERE s.producto_id=v.producto_id AND s.talla='L' AND s.stock>0) ORDER BY VECTOR_DISTANCE(v.embedding, :e, COSINE), v.producto_id FETCH APPROX FIRST 50 ROWS ONLY);
SELECT COUNT(*) FROM (SELECT v.producto_id FROM productos_vec v WHERE EXISTS (SELECT 1 FROM tallas_stock s WHERE s.producto_id=v.producto_id AND s.talla='L' AND s.stock>0) ORDER BY VECTOR_DISTANCE(v.embedding, :e, COSINE), v.producto_id FETCH APPROX FIRST 50 ROWS ONLY);
PROMPT == semántica con filtro hecho DESPUÉS (top-200 sin filtro y luego talla) x2
SELECT COUNT(*) FROM (SELECT x.producto_id FROM (SELECT v.producto_id, VECTOR_DISTANCE(v.embedding, :e, COSINE) d FROM productos_vec v ORDER BY d FETCH APPROX FIRST 200 ROWS ONLY) x WHERE EXISTS (SELECT 1 FROM tallas_stock s WHERE s.producto_id=x.producto_id AND s.talla='L' AND s.stock>0) ORDER BY x.d FETCH FIRST 50 ROWS ONLY);
SELECT COUNT(*) FROM (SELECT x.producto_id FROM (SELECT v.producto_id, VECTOR_DISTANCE(v.embedding, :e, COSINE) d FROM productos_vec v ORDER BY d FETCH APPROX FIRST 200 ROWS ONLY) x WHERE EXISTS (SELECT 1 FROM tallas_stock s WHERE s.producto_id=x.producto_id AND s.talla='L' AND s.stock>0) ORDER BY x.d FETCH FIRST 50 ROWS ONLY);
PROMPT == BUSCAR_HIBRIDA completa: talla L y sin talla (cada una: abrir el cursor y leerlo)
SET AUTOPRINT OFF
VARIABLE c REFCURSOR
EXEC :c := buscador_api.buscar_hibrida('vestido rojo de fiesta', 'L', :e)
PRINT c
EXEC :c := buscador_api.buscar_hibrida('vestido rojo de fiesta', NULL, :e)
PRINT c
PROMPT == Vector Pool
SELECT pool, ROUND(alloc_bytes/1048576) alloc_mb, ROUND(used_bytes/1048576) used_mb FROM v$vector_memory_pool;
EXIT
