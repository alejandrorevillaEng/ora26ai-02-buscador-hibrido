# Runbook de recuperación · Proyecto 02

Procedimiento del ADR-006. Objetivos del caso: **RPO 24 h** (como mucho un día de datos perdido) y **RTO 1 h** (servicio de vuelta en menos de una hora, **incluidos el índice vectorial y el de Oracle Text**).

> **Estado:** borrador de F8 (primera parte). Los tiempos de los escenarios 1 y 2 se medirán en el simulacro, cuando existan los datos (F2) y los índices (F4).

## Qué protege a la base

| Mecanismo | Dónde | Para qué |
|---|---|---|
| ARCHIVELOG | Archivelogs en la FRA `/opt/oracle/oradata/fra` (volumen `oraia-02-data`) | Recuperar hasta el último cambio confirmado (RPO real de minutos) |
| Backup RMAN diario (`scripts/backup.sh`) | `fra/FREE/backupset` + autobackup del controlfile y del SPFILE | Restaurar datafiles, la PDB o la base entera |
| Retención de 7 días | Política de RMAN | Poder volver a cualquier punto de la última semana |
| Flashback Database (24 h) | `fra/FREE/flashback` | Volver atrás la PDB en minutos sin restaurar ficheros |
| Data Pump del esquema `BRISA_OWNER` | Release de GitHub (F9) | Copia lógica **fuera del portátil** |

> ⚠️ **Hallazgo de F8 (2026-12-08):** la imagen de Free ya venía en ARCHIVELOG, pero sin FRA, así que los archivelogs se escribían en `$ORACLE_HOME/dbs/arch`, **dentro del contenedor**. Si se recreaba el contenedor, se perdían. `sql/80_continuidad.sql` los lleva a la FRA, dentro del volumen.

## Comprobaciones diarias

```bash
bash scripts/backup.sh       # backup + borrar lo obsoleto + RESTORE DATABASE VALIDATE (unos 25 s con la base vacía)
bash scripts/verificar.sh    # incluye ARCHIVELOG, FRA y Flashback
bash scripts/salud.sh        # espacio y Vector Pool
```
En producción, `backup.sh` lo lanzaría `cron` todos los días a las 02:00.

## Escenario 1 · Pérdida del índice vectorial (el que se simula, CA5)

Síntoma: la búsqueda semántica falla o el recall cae de golpe. Por ejemplo, `ORA-51962` tras reiniciar sin Vector Pool, o un `DROP INDEX` por error.

**Camino A · Reconstruir el índice** (no se pierde ningún dato: los vectores siguen en la tabla):
```sql
-- como SYSDBA
ALTER SESSION SET CONTAINER = IAPDB;
ALTER SESSION SET CURRENT_SCHEMA = BRISA_OWNER;
-- la sentencia exacta, en sql/ de F4 (ADR-002)
CREATE VECTOR INDEX … ORGANIZATION INMEMORY NEIGHBOR GRAPH DISTANCE COSINE WITH TARGET ACCURACY 95;
```

**Camino B · Volver atrás la PDB** (si el daño es mayor que el índice):
```sql
-- como SYSDBA, en CDB$ROOT
ALTER PLUGGABLE DATABASE IAPDB CLOSE IMMEDIATE;
FLASHBACK PLUGGABLE DATABASE IAPDB TO TIMESTAMP (SYSTIMESTAMP - INTERVAL '15' MINUTE);
ALTER PLUGGABLE DATABASE IAPDB OPEN RESETLOGS;
```

Después de cualquiera de los dos: comprobar que el índice HNSW está en el Vector Pool (`salud.sh`, apartado 8) y **medir el recall@10 de F4: tiene que salir igual ±1 %**.

| Medida (simulacro de F8) | Camino A | Camino B |
|---|---|---|
| Tiempo hasta servicio | _pendiente_ | _pendiente_ |
| Datos perdidos (RPO real) | 0 | lo posterior al punto elegido |
| Recall@10 antes / después | _pendiente_ | _pendiente_ |

## Escenario 2 · Pérdida del índice de Oracle Text

```sql
ALTER INDEX brisa_owner.<índice_text> REBUILD;   -- o DROP + CREATE … INDEXTYPE IS CTXSYS.CONTEXT
```
Tiempo de reconstrucción: _pendiente (F8, con los 80.000 productos)_.

## Escenario 3 · Pérdida o corrupción de un datafile

```bash
docker exec -it oraia-02 rman target /
```
```
RMAN> ALTER PLUGGABLE DATABASE IAPDB CLOSE;
RMAN> RESTORE PLUGGABLE DATABASE IAPDB;
RMAN> RECOVER PLUGGABLE DATABASE IAPDB;
RMAN> ALTER PLUGGABLE DATABASE IAPDB OPEN;
```
En Free no hay `RECOVER TABLE`: para recuperar una sola tabla, Flashback Table (si está en la ventana de undo) o Data Pump.

## Escenario 4 · Se pierde el contenedor, pero no el volumen

```bash
docker rm -f oraia-02          # (el accidente)
bash scripts/desplegar.sh      # crea otro oraia-02 con el mismo volumen: datos, FRA y backups intactos
```

## Escenario 5 · Se pierde el portátil o el volumen

Los backups de RMAN están en el mismo volumen, así que **se pierden con él**. No se cumple la regla 3-2-1, y esto va como riesgo en el informe. La salida es la release de GitHub (F9): `bash scripts/desplegar.sh` en otra máquina + `restaurar.sh` con el volcado de Data Pump. RPO = la fecha de la última release.
