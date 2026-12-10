# Homelab services

Deploy each stack on its assigned Docker LXC. The shared Traefik instance runs in the `services` LXC at `192.168.1.65`, using the `proxy` Docker network and `https` entry point. For a LXC served by a different Docker daemon, use a Traefik file-provider upstream reachable from the ingress LXC and restrict that backend port to the ingress address.

## Authentik

Deploy [`authentik/docker-compose.yml`](authentik/docker-compose.yml) on `services`. The `local.patels.space` wildcard certificate already covers `auth.local.patels.space`. Add `auth` as a CNAME to `services.patels.local.` in the primary Technitium zone. Verify the same record from each DNS server before handing out the login URL.

```sh
dig @192.168.1.23 auth.local.patels.space A +noall +answer
dig @192.168.1.90 auth.local.patels.space A +noall +answer
```

Create a private `.env` from [`authentik/.env.example`](authentik/.env.example). Generate independent database and Authentik secrets, for example with `openssl rand -hex 32` and `openssl rand -hex 48`. Set `AUTHENTIK_TRUSTED_PROXY_CIDRS` to loopback and Traefik's address on `proxy` as a `/32`. Recheck that address when recreating Traefik. The server, worker, and PostgreSQL have no host port mappings, and the embedded outpost runs without a Docker socket mount.

```sh
docker compose config --quiet
docker compose up -d --wait
curl -fsS https://auth.local.patels.space/-/health/ready/
```

Complete the initial setup at `https://auth.local.patels.space/if/flow/initial-setup/`, or use the one-time bootstrap password hash on the worker. Restrict access to trusted clients while bootstrapping interactively. After bootstrap, remove the bootstrap value from `.env`, recreate the worker, and enroll MFA for the administrator. Keep an emergency account and verify recovery access before enforcing SSO on administrative applications. [Authentik install and recovery](https://docs.goauthentik.io/install-config/install/docker-compose/)

Back up the database, `/data` volume, and runtime secrets to encrypted storage on the NAS. A PostgreSQL dump can be created with `docker compose exec -T postgresql pg_dump -U authentik -d authentik -Fc`. Restrict permissions on the resulting file. Test restoring the database and file volume to a separate Compose project before relying on the backup.

## Protect Homer first

Apply [`authentik/blueprints/homer.yaml`](authentik/blueprints/homer.yaml) to create a single-application forward-auth provider and grant access to `authentik Admins` and `Homer users`. Assign the provider to the embedded outpost and verify its Authentik URL is `https://auth.local.patels.space`. Add regular dashboard users to `Homer users`. [Authentik Traefik integration](https://docs.goauthentik.io/add-secure-apps/providers/proxy/server_traefik/)

On a Compose release that supports `!reset`, apply the overlay to the existing Homer project using its current project directory and name.

```sh
docker compose -f docker-compose.yml -f compose.authentik.yml config --quiet
docker compose -f docker-compose.yml -f compose.authentik.yml up -d homer
```

Verify the outpost ping returns `204`, signed-out browsers reach Authentik, authorized users can load Homer, and denied users cannot. Verify `192.168.1.65:8080` is closed after removing the published port. Roll back Homer with its base Compose file if the callback or client checks fail.

## Bring other services into SSO

| Services | Authentication |
| --- | --- |
| Homer, Traefik dashboard, Technitium web consoles, Syncthing GUI, file server and OneKVM | Authentik forward auth for browser ingress. Confirm device or API clients before applying their routes. Keep management access available during recovery. |
| Immich, Paperless, Vaultwarden, Proxmox VE | Validate native OpenID Connect for the installed versions. Test client login and account mapping before enforcing SSO. Keep a recovery login for Proxmox and Vaultwarden. |
| Actual Budget, FreshRSS, Sure | Verify each installed release's SSO support and test its clients before selecting native SSO or forward auth. |
| Home Assistant | Keep native authentication on the Traefik route while evaluating a client-compatible SSO setup. Configure Home Assistant to trust the actual ingress source and test the Companion app, WebSocket API and integrations. |
| CastSponsorSkip, Technitium resolver ports, Syncthing synchronization and discovery, SSH | Keep native protocol access on the required interfaces. CastSponsorSkip uses LAN discovery. DNS stays available independently of Authentik. |

For each web app, verify DNS, HTTPS, access policy, API and mobile behavior, and whether any published port allows direct access around Traefik. Add its canonical URL to Homer. For native SSO candidates see [Paperless](https://docs.paperless-ngx.com/advanced_usage/), [Immich](https://docs.immich.app/administration/oauth/), [Vaultwarden](https://github.com/dani-garcia/vaultwarden/wiki/Enabling-SSO-support-using-OpenId-Connect), and [Proxmox VE](https://pve.proxmox.com/pve-docs/pveum.1.html). Check [Home Assistant proxy settings](https://www.home-assistant.io/integrations/http/#reverse-proxies) before editing its route.

The existing Proxmox browser hostnames resolve to Traefik. Use separate key-based SSH aliases to the management IPs `192.168.1.12` (compute), `192.168.1.9` (service), and `192.168.1.16` (storage). Verify each host's SSH fingerprint against its console before authorizing or using a key. Keep the three existing browser names pointed at Traefik.
