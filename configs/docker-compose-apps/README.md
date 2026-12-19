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

Keep `homer/sw.js` alongside the base Compose file. The Authentik overlay replaces Homer's offline page cache so that a fresh navigation can complete sign-in before loading the dashboard configuration. If a browser still shows a cached configuration error after upgrading, visit `https://homer.local.patels.space/?refresh=1` once and complete sign-in.

Verify the outpost ping returns `204`, signed-out browsers reach Authentik, authorized users can load Homer, and denied users cannot. Verify `192.168.1.65:8080` is closed after removing the published port. Roll back Homer with its base Compose file if the callback or client checks fail.

## Authentication by service

| Services | Method and status |
| --- | --- |
| Homer, Traefik dashboard, One-KVM, Dufs | Authentik forward auth is active. `Homelab operators` grants dashboard and KVM access. `File server users` grants Dufs access. The Dufs LXC accepts port 5000 from Traefik and loopback. |
| Paperless, Sure, Vaultwarden | Native OpenID Connect and the existing sign-in are available during account migration. Access is assigned per application in Authentik. The Docker web ports are reachable through Traefik. |
| Proxmox VE | Each node has an `authentik` OpenID realm with independent client credentials and automatic account creation disabled. Create the authorized `username@authentik` account and assign its Proxmox ACLs before using that realm. Linux PAM remains available for recovery. |
| Immich | Native OAuth is enabled. Password login remains available, and OAuth auto-registration is disabled. Link the existing account in Immich User Settings, then test web and mobile login. |
| Actual Budget | Native OIDC is configured and restricted to `Actual Budget users`. The first OIDC user becomes the server owner. The existing password method remains enabled. |
| Technitium consoles | Both consoles use the same native OIDC issuer. New SSO accounts require the `Technitium admins` role, mapped to the local `Administrators` group. Local administrator access remains available at `http://192.168.1.23:5380/` and `http://192.168.1.90:5380/` on the LAN if Traefik or Authentik is unavailable. DNS resolution is independent of console authentication. |
| FreshRSS, Syncthing GUI | FreshRSS supports a trusted proxy's identity header with its current Nginx deployment. Locate the existing FreshRSS account data before changing its login, then verify reader APIs. Syncthing supports LDAP through an Authentik LDAP outpost. Test TLS, group access, and peer syncing before changing GUI auth. |
| Home Assistant | Keep native authentication on its Traefik route. Its supported providers have no native OpenID Connect option. Verify the Companion app and WebSocket API before adding any browser-only access policy. |
| CastSponsorSkip, Technitium DNS, Syncthing peer traffic, SSH | Use the services' native protocols on their required interfaces. DNS resolution and recovery access stay independent of Authentik. |

Apply [`management.yaml`](authentik/blueprints/management.yaml), [`applications-oidc.yaml`](authentik/blueprints/applications-oidc.yaml), and [`proxmox.yaml`](authentik/blueprints/proxmox.yaml) in Authentik. Keep the existing providers on the embedded outpost and attach the additional management proxy providers. Use each application's `compose.oidc.yml` overlay with a private `.oidc.env` holding runtime secrets. Preserve the existing Compose project name and directory so the service continues using its data. The overlays use both Technitium resolvers for OIDC discovery.

Add the day-to-day Authentik account to the required application groups. For Sure and Vaultwarden, set the administrator-managed `homelab_verified_email` attribute only after confirming that the user owns that address and that it matches the existing app account. The mapping checks that the verified address still matches the account's current email. For Paperless, sign in to the existing account and use **My Profile → Connect new social account** before hiding its regular login. [Paperless](https://integrations.goauthentik.io/documentation/paperless-ngx/), [Sure](https://github.com/we-promise/docs/blob/main/authentication/guide.mdx), [Vaultwarden](https://github.com/dani-garcia/vaultwarden/wiki/Enabling-SSO-support-using-OpenId-Connect)

The Dufs OpenRC service in [`dufs/`](dufs/) applies the allowlist after its Docker daemon starts. Install both files inside the Dufs LXC and enable `dufs-traefik-firewall` in the default runlevel. Verify the Traefik service can reach `/__dufs__/health` and that a direct request from a separate client to port 5000 is refused. [Docker container firewall rules](https://docs.docker.com/engine/network/firewall-iptables/)

For each web app, verify DNS, HTTPS, access policy, account linking and API or mobile login before removing its existing auth method. [Actual Budget](https://integrations.goauthentik.io/miscellaneous/actual-budget/), [Immich](https://docs.immich.app/administration/oauth/), [FreshRSS](https://freshrss.github.io/FreshRSS/en/admins/09_AccessControl.html), [Home Assistant](https://www.home-assistant.io/docs/authentication/providers)

The existing Proxmox browser hostnames resolve to Traefik. Use separate key-based SSH aliases to the management IPs `192.168.1.12` (compute), `192.168.1.9` (service), and `192.168.1.16` (storage). Verify each host's SSH fingerprint against its console before authorizing or using a key. Keep the three existing browser names pointed at Traefik.

## Personal sync and recovery

[Radicale and Obsidian LiveSync](personal-sync/README.md) run behind the services proxy. See [NAS recovery](../backups/README.md) for the proposed Proxmox and Docker schedules.
