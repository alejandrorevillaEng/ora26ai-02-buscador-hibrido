#!/usr/bin/env bash
# scripts/backup.sh: backup diario del ADR-006 y su validación.
#   1) RMAN: BACKUP DATABASE PLUS ARCHIVELOG (en la FRA, dentro del volumen)
#   2) borra lo que la política (7 días) ya no necesita
#   3) RESTORE DATABASE VALIDATE: lee el backup y comprueba que se podría restaurar, sin restaurar nada
# Uso: bash scripts/backup.sh
#      bash scripts/evidencia.sh F8-backup bash scripts/backup.sh   -> como evidencia
# En producción lo lanzaría cron una vez al día (por ejemplo, 0 2 * * * desde WSL).
set -euo pipefail
source "$(dirname "$0")/config.sh"
inicio=$(date +%s)
docker exec -i "$CONT" rman target / <<'RMAN'
BACKUP DATABASE PLUS ARCHIVELOG TAG 'DIARIO';
DELETE NOPROMPT OBSOLETE;
RESTORE DATABASE VALIDATE;
LIST BACKUP SUMMARY;
RMAN
echo "== Backup y validación en $(( $(date +%s) - inicio )) s"
