#!/bin/bash
# Stage application exports inside LXC 102 for the subsequent Proxmox snapshot.
set -euo pipefail
umask 077
exec 9>/run/export-homelab-databases.lock
flock -n 9
install -d -m 700 /var/backups/homelab
cd /var/backups/homelab
for container in authentik-postgresql-1 paperless-db-1 immich_postgres sure-db-1; do
    docker exec "$container" sh -ec 'pg_dump -Fc -U "$POSTGRES_USER" -d "$POSTGRES_DB"' > "$container.dump.tmp"
    docker exec -i "$container" pg_restore -l < "$container.dump.tmp" >/dev/null
    mv "$container.dump.tmp" "$container.dump"
done
python3 - <<'PY'
import os, sqlite3
source = '/root/configs-scripts-dotfiles/configs/docker-compose-apps/vaultwarden/vw-data/db.sqlite3'
with sqlite3.connect('file:' + source + '?mode=ro', uri=True) as src, sqlite3.connect('vaultwarden.tmp') as db:
    src.backup(db)
    if db.execute('pragma integrity_check').fetchone() != ('ok',):
        raise RuntimeError('Vaultwarden database integrity check failed')
db.close()
os.replace('vaultwarden.tmp', 'vaultwarden.sqlite3')
PY
date -Is > last-success
