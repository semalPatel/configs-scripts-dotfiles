# Personal sync on services

Keep both endpoints on the LAN and WireGuard. In the primary Technitium zone local.patels.space, add dav and obsidian as CNAMEs to services.patels.local. including the trailing dot. Verify each returns 192.168.1.65 from both resolvers and Android over the VPN. Use the existing Traefik wildcard certificate and HTTPS entry point. Keep browser SSO off the sync APIs. Ensure firewall policy limits access to trusted clients before starting.

On the services LXC create new credentials once in this directory. Use a separate password for each service. Install htpasswd and openssl first.

```sh
(
  set -eu
  umask 077
  set -C
  printf 'COUCHDB_PASSWORD=%s\n' "$(openssl rand -hex 32)" > .env
  test ! -e config/users
  htpasswd -Bc config/users personal
  chown 2999:2999 config/users
  chmod 600 config/users
)
chown 5984:5984 livesync.ini
docker compose config --quiet
docker compose up -d --wait
```

Keep the project directory and project name stable. Back up both named volumes, config, users and .env. Store live data on local storage included in LXC backups. Verify inclusion with docker volume inspect and pct config. Review the pinned image digests regularly. The CouchDB entrypoint needs the read-only INI owned by 5984:5984 to avoid a failed ownership change.

* Open https://dav.local.patels.space/ as personal. Create a calendar and address book. Import Google Contacts as vCard and Google Calendar as individual ICS files. In DAVx⁵ on Android add the base URL and credentials, select both collections and enable sync. Select the DAVx⁵ address book and calendar as defaults in the device apps. Test both directions, recurring dates and reminders before disabling Google sync. Keep the exports.
* Open https://obsidian.local.patels.space/_utils/ as syncadmin. Create a non-partitioned database named vault and a regular CouchDB user in _users. Restrict vault membership to that user in Permissions. Verify anonymous access to /vault is denied, the regular user can read and write vault and cannot modify server settings. Use the regular account in the Self-hosted LiveSync community plugin with the HTTPS base URL and database vault. Run the plugin’s configuration check. Enable end-to-end encryption and save the passphrase separately. Start with a backed-up copy of one vault and an empty vault on Android. Transfer settings privately, test edits and attachments both ways, and avoid a second sync engine on that vault.
* Publish the Homer config after testing. Its links open collection administration, Fauxton and Proxmox backup settings. Continue using the existing Homer Authentik overlay. DNS, NFS and backup transfers use native protocols outside the web proxy.

[Radicale](https://radicale.org/v3.html) · [LiveSync](https://github.com/vrtmrz/obsidian-livesync/blob/main/docs/setup_own_server.md) · [CouchDB security](https://docs.couchdb.org/en/stable/intro/security.html)
