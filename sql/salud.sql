-- sql/salud.sql: resumen del estado del servicio (ADR-001, F3).
-- Uso: bash scripts/salud.sh   (lo ejecuta como SYSDBA dentro de IAPDB)
SET LINESIZE 160 PAGESIZE 100 FEEDBACK OFF TRIMSPOOL ON
ALTER SESSION SET CONTAINER = IAPDB;
COLUMN tablespace_name FORMAT A12
COLUMN username        FORMAT A12
COLUMN job             FORMAT A28
COLUMN estado          FORMAT A10
COLUMN object_name     FORMAT A12
COLUMN reason          FORMAT A60

PROMPT == 1. Espacio por tablespace (uso sobre el máximo de autoextend)
SELECT m.tablespace_name,
       ROUND(m.used_space * t.block_size / 1048576)       AS usado_mb,
       ROUND(m.tablespace_size * t.block_size / 1048576)  AS maximo_mb,
       ROUND(m.used_percent, 1)                            AS pct
  FROM dba_tablespace_usage_metrics m
  JOIN dba_tablespaces t ON t.tablespace_name = m.tablespace_name
 ORDER BY m.tablespace_name;

PROMPT == 2. Tamaño total de la solución (segmentos de BRISA_OWNER, límite 1 GB)
SELECT NVL(ROUND(SUM(bytes) / 1048576), 0) AS mb_solucion FROM dba_segments WHERE owner = 'BRISA_OWNER';

PROMPT == 3. Cuentas y cuotas
SELECT u.username, u.account_status AS estado, u.authentication_type AS autent,
       NVL(q.tablespace_name, '-') AS tablespace_name,
       CASE WHEN q.max_bytes IS NULL THEN 'sin cuota' WHEN q.max_bytes = -1 THEN 'ilimitada'
            ELSE ROUND(q.max_bytes / 1048576) || ' MB' END AS cuota
  FROM dba_users u LEFT JOIN dba_ts_quotas q ON q.username = u.username
 WHERE u.username LIKE 'BRISA\_%' ESCAPE '\'
 ORDER BY u.username, q.tablespace_name;

PROMPT == 4. Sesiones abiertas por usuario
SELECT NVL(username, '(fondo)') AS username, status AS estado, COUNT(*) AS sesiones
  FROM v$session GROUP BY username, status ORDER BY 1;

PROMPT == 5. Jobs de mantenimiento y su última ejecución
SELECT j.owner || '.' || j.job_name AS job, j.enabled, j.state AS estado,
       TO_CHAR(j.next_run_date, 'YYYY-MM-DD HH24:MI') AS proxima,
       (SELECT MAX(d.status || ' ' || TO_CHAR(d.actual_start_date, 'YYYY-MM-DD HH24:MI'))
          FROM dba_scheduler_job_run_details d
         WHERE d.owner = j.owner AND d.job_name = j.job_name
           AND d.actual_start_date = (SELECT MAX(actual_start_date) FROM dba_scheduler_job_run_details
                                       WHERE owner = j.owner AND job_name = j.job_name)) AS ultima
  FROM dba_scheduler_jobs j WHERE j.owner = 'BRISA_OPS';

PROMPT == 6. Umbrales de alerta de espacio
COLUMN aviso   FORMAT A8
COLUMN critico FORMAT A8
COLUMN cuota   FORMAT A10
SELECT object_name, warning_operator AS op, warning_value || ' %' AS aviso, critical_value || ' %' AS critico
  FROM dba_thresholds WHERE metrics_name = 'Tablespace Space Usage' AND object_name LIKE 'BRISA\_%' ESCAPE '\';

PROMPT == 7. Alertas activas
SELECT object_name, reason FROM dba_outstanding_alerts;

PROMPT == 8. Vector Pool (memoria del índice HNSW)
SELECT pool, ROUND(alloc_bytes / 1048576) AS asignado_mb, ROUND(used_bytes / 1048576) AS usado_mb FROM v$vector_memory_pool;
EXIT
