# Scheduled recovery

Both standalone Proxmox hosts use Pacific time. PBS uses UTC. Both retention policies keep 7 daily, 4 weekly and 3 monthly backups. The old disabled job on patels1 points to local storage. Leave it disabled.

| Host | Time | Storage |
| --- | --- | --- |
| services LXC 102 | 00:15 | /var/backups/homelab inside the guest for the next snapshot |
| pve3 (192.168.1.16) | 01:15 | nas-local-guests on /tank/backups/pve3 |
| patels1 (192.168.1.9) | 02:00 | pbs-guests on 192.168.1.19, datastore guests |

## Proxmox Backup Server

NAS host pve3 runs PBS in unprivileged Debian 13 LXC 102 with nesting, 2 cores, 6 GiB RAM and a 16 GiB OS volume. This guest ID is independent of patels1 LXC 102. The official pbs-no-subscription repository supplies proxmox-backup-server. Access https://pbs.local.patels.space via Traefik. The backend and direct backup connection use 192.168.1.19:8007. The LXC uses static 192.168.1.19/24 with gateway 192.168.1.1. Keep that address outside the dynamic pool. Both the Traefik file provider and PVE storage need updates after an address change.

The mirrored pool has a dedicated tank/pbs dataset with 2 TiB quota, atime on, relatime on and ownership 100034:100034. LXC mp0 maps it to /mnt/pbs as backup:backup. It is excluded from guest backups. Preserve this dataset when restoring the PBS appliance and reattach the same path and permissions. Never initialize over an existing chunk store. Check the certificate fingerprint from the PBS console after recovery. The PVE client pins the fingerprint and uses a DatastoreBackup token scoped to guests. The operator account uses the PBS realm.

The patels1 job selects all guests including future guests. It covers VM 100 and CTs 101, 102 and 103. PBS handles pruning daily at 13:00 UTC, garbage collection at 06:00 UTC and verification on Saturdays at 17:00 UTC, rechecking verified snapshots after 30 days. Monitor snapshot age and free space. Restore to isolated test IDs before a production recovery. PBS deduplication is local to this NAS. This deployment has no client-side encryption. Store an independent encrypted copy off site.

## Native archive storage

The NAS host uses local zstd archives for all its guests, including the PBS appliance. The service node retains nas-guests as a fallback NFS target for manual backups. The NAS uses tank/backups. Its LXC 100 passes through /tank/backups/patels1 to /srv/backups using mp3. The NFS export in /etc/exports.d/backups.exports restricts clients to 192.168.1.9, requires a real mount and maps access to uid and gid 65534. The NAS host uses the local dataset directly so it can back up the NFS guest independently. Both machines reuse guest IDs and must have separate archive directories. Existing ZFS snapshots can retain deleted archives after pruning. Monitor zpool capacity and job notifications. Guest archives on this dataset are unencrypted. Keep a separate encrypted offsite copy.

On LXC 102 install export-databases.sh as /usr/local/sbin/export-homelab-databases (0700) and export-databases.cron as /etc/cron.d/export-homelab-databases (0644). Check /var/backups/homelab/last-success after 00:15. PostgreSQL exports use pg_dump and pg_restore listing. Vaultwarden uses the SQLite backup API and integrity check. Other local Docker volumes, Compose files and runtime secrets are captured with the guest root disk. Restore to an isolated, unused guest ID before extracting files. Test imports into separate databases.

Proxmox excludes bind mounts. The files and photos datasets have separate local ZFS snapshots. Media on /mnt/media and hypervisor configuration need independent protection. Recovery after loss of the entire NAS requires another copy. Check the mount with findmnt /mnt/pve/nas-guests and verify jobs with pvesh get /cluster/backup. Use the Proxmox web consoles via Homer to restore.

[Proxmox backup documentation](https://github.com/proxmox/pve-docs/blob/master/vzdump.adoc)
