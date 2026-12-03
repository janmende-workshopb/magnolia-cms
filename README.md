# Magnolia 6.4 CE on Amazon Lightsail – runbook

Production setup: **1 author + 2 publics + managed PostgreSQL (HA) + load balancer + CDN**, region `eu-central-1`.
You run every step from this folder in your own Terminal on the Mac, using your AWS CLI profile.
Each script asks before it creates anything that costs money or changes DNS (`ASSUME_YES=1` skips the questions).

```
Visitors -> Lightsail CDN (TLS, www) -> Lightsail LB (HTTP) -> public1 (AZ a) / public2 (AZ b)
Editors  -> author.<domain> (static IP, firewall: ADMIN_CIDRS, Caddy + Let's Encrypt) -> author
author --publish over private IPs--> public1, public2
author, public1, public2 -> Lightsail PostgreSQL (mgnl_author / mgnl_public1 / mgnl_public2, binaries in DB)
```

## Addresses

- **Without custom domains** (default, `HOSTED_ZONE_NAME`/`SITE_DOMAIN`/`AUTHOR_DOMAIN` empty):
  public site `https://<id>.cloudfront.net/` (printed by `65-cdn.sh`, also in `state/cdn.env`),
  author `https://<static-ip-with-dashes>.sslip.io/.magnolia/admincentral` (printed by `30-instances.sh`).
  Nothing is written to Route 53.
- **With custom domains:** set all three; the scripts create the certificate and the Route 53 records.
  You can switch later by filling them in and re-running `30-instances.sh`, `50-deploy-magnolia.sh author` and `65-cdn.sh`.

## Prerequisites (Mac)

- AWS CLI v2 with a profile that has Lightsail and Route 53 rights (`aws configure --profile magnolia`)
- Docker Desktop (running), `jq` (`brew install jq`)
- Optional: a public Route 53 hosted zone, if you want your own domain
- Internet access to `nexus.magnolia-cms.com` (Maven downloads during the image build)

## Steps

| # | Command | What it does | Time |
|---|---|---|---|
| 0 | `cp config.env.example config.env` and edit | Profile, domains, admin IPs, e-mail, sizes | 5 min |
| 1 | `scripts/00-preflight.sh` | Checks tools, AWS access, Route 53 zone; lists bundles + prices; downloads SSH key. Set `DB_BUNDLE`, re-run until clean | 5 min |
| 2 | `scripts/10-build-image.sh` | Builds the Magnolia image (linux/amd64) and exports it to `build/` | 10–20 min |
| 3 | `scripts/20-database.sh` | Creates the HA PostgreSQL | 15–30 min |
| 4 | `scripts/30-instances.sh` | 3 instances, auto snapshots, author static IP, firewalls, `author.` DNS record | 10 min |
| 5 | `scripts/40-create-databases.sh` | Roles + databases `mgnl_author`, `mgnl_public1`, `mgnl_public2` | 1 min |
| 6 | `scripts/50-deploy-magnolia.sh all` | Uploads the image, starts Magnolia on all three hosts + Caddy on the author | 20–60 min |
| 7 | Log in at `https://<author address>/.magnolia/admincentral` | **Change the `superuser` password** on the author right away | 5 min |
| 8 | `scripts/55-publishing-keys.sh` | Copies the author's publishing key pair to the publics | 2 min |
| 9 | `scripts/60-loadbalancer.sh` | Load balancer for the publics | 5 min |
| 10 | `scripts/65-cdn.sh` | Certificate, CDN distribution, `www.` DNS record | 20–40 min |
| 11 | `scripts/90-ops.sh` | E-mail alarms; shows backup status. Confirm the verification e-mail | 2 min |

Steps 3 and 2 can run in parallel in two Terminal windows.

## After the first start – checklist

- [ ] `superuser` password changed on **all three** instances. On the publics, AdminCentral is blocked for visitors, so reach it with an SSH tunnel: `ssh -i keys/lightsail-default-eu-central-1.pem -L 8081:localhost:8080 ubuntu@<public-ip>`, then open `http://localhost:8081/.magnolia/admincentral`
- [ ] In the author: **Publishing** shows the receivers `public1` and `public2`. They come from `/magnolia/light-modules/lightsail-config/decorations/publishing-core/config.yaml`, which `setenv.sh` generates. If they are missing, add them in the Configuration app under `publishing-core`
- [ ] Publish a test page; it shows on both publics and on the public site address (CDN TTL is 5 minutes for pages)
- [ ] `<public site>/.magnolia/admincentral` returns 403
- [ ] Alarm e-mail confirmed, snapshots listed by `90-ops.sh`
- [ ] Copy `secrets/` and `keys/` into your password manager. They are **not** in Git

## Backups – what lives where

- PostgreSQL (`mgnl-db`, daily backups): all content nodes, versions and binaries (`DbDataStore`).
- Instance disk `/srv/magnolia` (daily auto snapshots): Jackrabbit repository FileSystem (namespace + node-type registry), search index, logs, publishing key pair.
- A restore needs **both** from about the same time: DB snapshot + instance snapshot.

## Updates

```
scripts/10-build-image.sh            # new tag, e.g. 20261215-1030
scripts/50-deploy-magnolia.sh public1
scripts/50-deploy-magnolia.sh public2
scripts/50-deploy-magnolia.sh author # editor freeze; take a DB snapshot first
```
Take a DB snapshot before an update: `aws lightsail create-relational-database-snapshot --relational-database-name mgnl-db --relational-database-snapshot-name pre-update-$(date +%Y%m%d)`.

## Files

| Path | Purpose |
|---|---|
| `magnolia-project/` | Maven project: `workshop-module` (templates/components), `workshop-webapp` (WAR), local Docker Compose – see its README |
| `Dockerfile` | Builds the WAR; Tomcat 10.1 + Java 21 runtime; PostgreSQL JDBC driver |
| `docker/patch-webapp.sh` | Build time: Jackrabbit → JNDI PostgreSQL + `DbDataStore`; Magnolia paths under `/magnolia` |
| `docker/ROOT.xml` | Tomcat context: `jdbc/magnolia` pool; RewriteValve |
| `docker/setenv.sh` | Startup: role (author/public), heap, DB settings, publishing receivers, AdminCentral block on publics |
| `scripts/` | Provisioning and deployment (bash 3.2 compatible) |
| `config.env`, `secrets/`, `keys/`, `state/`, `build/` | Local only, git-ignored |

## Points to verify on the first run

These rest on Magnolia/Lightsail behaviour I could not test from here. The scripts stop with a clear message when they don't hold.

1. **Repo config in the WAR.** The image build expects `WEB-INF/config/repo-conf/jackrabbit-bundle-postgres-search.xml` with a `<DataSource name="magnolia">` block, and `WEB-INF/config/default/magnolia.properties`. The build fails loudly if either is missing.
2. **Publishing receivers decoration.** The receivers are generated as a light-module decoration of `publishing-core`. If 6.4 expects another structure, configure them once in the Configuration app.
3. **Publishing keys.** `55-publishing-keys.sh` copies the author's key-pair file to the publics. If publishing is rejected, follow the "Publishing keys" page of the Magnolia 6.4 docs.
4. **Health check.** `/health/` only proves Tomcat is up, not Magnolia. A public that is still starting can briefly get traffic.
5. **Private traffic.** Lightsail firewalls only filter public IPs. Publishing (author → public:8080) and LB → public:8080 use private IPs, so no ports are opened for them.

## E2E tests (Playwright)

`e2e/` holds Playwright tests for the local author + public (see `e2e/README.md`):
`cd e2e && npm install && npx playwright install chromium && npm run wait && npm test`.
CI: `ci/e2e.yml` is the GitHub Actions workflow - move it to `.github/workflows/e2e.yml` to activate it.
