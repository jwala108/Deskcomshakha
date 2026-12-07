# Deskcomshakha deployment and VPS migration

Deskcomshakha runs with Docker Compose on an amd64 Linux VPS. The app, worker, scheduler, Redis, Redis HTTP bridge, and WAHA use the Compose project `deskcomshakha`. Google Cloud provides the current VPS and IP. The CRM database, authentication, and attachments stay in the existing hosted Supabase project when moving to Hostinger.

The private setup binds the CRM to port 3000 on loopback. Users connect over SSH forwarding. WAHA calls the CRM over the internal Docker network. Public webhooks and OAuth integrations need a stable HTTPS URL and corresponding provider callback settings.

## What to keep

| Item | Location or purpose |
| --- | --- |
| Source and deployment config | This repository. Keep the same Git revision and images for the first start on the new host. |
| Runtime credentials | `.env` in the deployment checkout, with mode `0600`. Preserve Supabase credentials, encryption keys, WAHA keys, and internal tokens. |
| Supabase CA | The verified certificate referenced by `CRM_CA` in the host configuration. |
| Persistent WAHA state | Named volumes `deskcomshakha_waha-data` and `deskcomshakha_waha-media`. |
| Release state | `/var/lib/deskcomshakha-deploy`, including the current and previous revisions and their Compose files. Retain both sets of images or their release URLs, plus each release’s three Compose snapshots under `releases/<commit>`. The initial live commit predates the portable overlay, so include its registered snapshot in the backup. |
| Hosted data | Supabase Postgres, Auth, and Storage. Keep independent backups and secure records of provider settings and credentials. |

## Automatic deployment and rollback

GitHub Actions tests and builds each revision of `main` on hosted runners and publishes a release named `deploy-<commit>` after all jobs pass. The VPS timer checks for the current `main` commit over HTTPS. It verifies the asset checksums, deploys with Compose, and checks the running version plus Supabase, Redis, and WAHA health. It restores the previous healthy revision on failure. Production secrets stay on the VPS. The timer needs HTTPS egress to GitHub.

Set the host-specific absolute paths in `/etc/deskcomshakha/deploy.conf`.

~~~text
CRM_CHECKOUT=/home/deploy/Deskcomshakha
CRM_CA=/home/deploy/.local/share/deskcomshakha/supabase-ca.crt
CRM_INITIAL_OVERLAY=/home/deploy/Deskcomshakha/ops/deploy/compose.private.yml
~~~

Install the deployment files from the verified repository checkout. Register the current healthy revision as the rollback baseline before enabling the timer. For the initialization command, make the three shell variables match the local config and set `REV` to the running commit's full SHA.

~~~bash
sudo install -d -m 0755 /usr/local/lib/deskcomshakha
sudo install -m 0755 ops/deploy/deploy.sh /usr/local/lib/deskcomshakha/deploy.sh
sudo install -m 0644 ops/deploy/deskcomshakha-deploy.{service,timer} /etc/systemd/system/
sudo systemctl daemon-reload
sudo env CRM_CHECKOUT="$CRM_CHECKOUT" CRM_CA="$CRM_CA" \
  CRM_INITIAL_OVERLAY="$CRM_INITIAL_OVERLAY" /usr/local/lib/deskcomshakha/deploy.sh init "$REV"
sudo systemctl enable --now deskcomshakha-deploy.timer
sudo journalctl -u deskcomshakha-deploy.service -n 100 --no-pager
~~~

Once there is a previous revision, run the same script with the same environment and the `rollback` argument to switch back and pause automatic updates. Run it with `resume` after reviewing the failure. Image rollback leaves Supabase data in place. When a release requires database migrations, back up the database and apply a compatible schema change before activating the app.

## Backup before cutover

1. Record the current and previous revisions, image IDs, volumes, and application callback URLs. Export any images without published artifacts using `docker save`.
2. Put the existing `.env`, CA certificate, and release state in an encrypted off-server backup. Verify you can recover the decryption key and secret files.
3. Back up Supabase roles, schema, and data using the [Supabase backup and restore procedure](https://supabase.com/docs/guides/platform/migrating-within-supabase/backup-restore). Back up Storage bucket objects separately. Retain the Auth settings and external provider credentials securely. Test database restore in an isolated project. The normal VPS move below keeps the same hosted project.
4. Stop the deployment timer and wait for any in-progress deployment to finish. Drain background jobs, then stop the source stack with the Compose files from the running revision. Keep it stopped through cutover so only one set of workers and WhatsApp sessions can write. Set `BACKUP` and `CRM_CHECKOUT` to private absolute paths, `CRM_CA` to the current certificate, and `REV` to the running commit.

~~~bash
(
set -euo pipefail
sudo systemctl stop deskcomshakha-deploy.timer
if systemctl is-active --quiet deskcomshakha-deploy.service; then
  printf 'Wait for the active deployment to finish before archiving.\n' >&2
  exit 1
fi
RELEASE_DIR="/var/lib/deskcomshakha-deploy/releases/$REV"
sudo env "APP_VERSION=$REV" "SUPABASE_SSL_ROOT_CERT=$CRM_CA" LOCAL_ENV_FILE=.env \
  docker compose -p deskcomshakha --project-directory "$CRM_CHECKOUT" \
  --env-file "$CRM_CHECKOUT/.env" -f "$RELEASE_DIR/docker-compose.local.yml" \
  -f "$RELEASE_DIR/docker-compose.supabase-ca.yml" -f "$RELEASE_DIR/compose.private.yml" stop
umask 077
mkdir -p "$BACKUP"
for volume in deskcomshakha_waha-data deskcomshakha_waha-media; do
  sudo docker volume inspect "$volume" >/dev/null
  sudo docker run --rm \
    --mount "type=volume,src=$volume,dst=/source,readonly" \
    alpine:3.20 tar -C /source -czf - . > "$BACKUP/$volume.tar.gz"
  gzip -t "$BACKUP/$volume.tar.gz"
done
(cd "$BACKUP" && sha256sum deskcomshakha_waha-{data,media}.tar.gz > WAHA-SHA256SUMS)
)
~~~

Transfer the archives and configuration over SSH or through encrypted storage. Keep a second encrypted copy off both hosts.

## Restore and cut over on Hostinger

1. Provision an amd64 Linux VPS with Docker Engine and current Docker Compose. Clone this repository. Restore the saved deployment state, or at minimum the exact three Compose snapshots for the running Git revision. Load the three images from the verified release or the source export. Load the previous revision’s images as well if you are preserving rollback state. Pull the WAHA, Redis, and Redis HTTP bridge images named by those snapshots.
2. Transfer `.env` and the Supabase CA. Keep `.env` at mode `0600`. Retain the Supabase URLs, credentials, same Compose project name, and internal WAHA hostnames.
3. Verify the backup checksums. Restore the WAHA archives into new empty volumes using the same names.

~~~bash
(
set -euo pipefail
(cd "$BACKUP" && sha256sum -c WAHA-SHA256SUMS)
for volume in deskcomshakha_waha-data deskcomshakha_waha-media; do
  if sudo docker volume inspect "$volume" >/dev/null 2>&1; then
    printf 'Destination volume exists: %s\n' "$volume" >&2
    exit 1
  fi
done
for volume in deskcomshakha_waha-data deskcomshakha_waha-media; do
  sudo docker volume create "$volume"
  sudo docker run --rm -i \
    --mount "type=volume,src=$volume,dst=/restore" \
    alpine:3.20 tar -C /restore -xzf - < "$BACKUP/$volume.tar.gz"
done
)
~~~

4. Keep the source stopped. Set `REV` to the restored SHA and `CRM_CA` to the destination certificate path. Set `RELEASE_DIR` to the directory with the three restored Compose snapshots for `REV`. Start Compose from the target checkout using those snapshots.

~~~bash
sudo env "APP_VERSION=$REV" "SUPABASE_SSL_ROOT_CERT=$CRM_CA" LOCAL_ENV_FILE=.env \
  docker compose -p deskcomshakha --project-directory "$PWD" --env-file .env \
  -f "$RELEASE_DIR/docker-compose.local.yml" -f "$RELEASE_DIR/docker-compose.supabase-ca.yml" \
  -f "$RELEASE_DIR/compose.private.yml" up -d --no-build --pull never --wait
curl -fsS http://127.0.0.1:3000/api/v1/health
~~~

5. Verify SSH forwarding, admin login, an existing record and attachment, background jobs, WhatsApp session status, and one controlled inbound and outbound message. If pairing was lost, scan a fresh QR code. Keep the old workers and WhatsApp bridge stopped.
6. If there is a public domain, update DNS and TLS after the new host is ready. Update application URLs, Supabase Auth redirects, and callback allowlists as needed. Verify Meta, OAuth, payment, and other public callbacks with the provider.
7. If you restored the saved deployment state and both image sets, verify its current revision matches the healthy release and enable the timer. If you are starting with empty deployment state, run `init` first with the restored Compose overlay and the matching base files, then enable the timer. Keep the old VPS inactive during the rollback window.

## Roll back the VPS move

Stop the Hostinger stack and its deploy timer before starting the source. Archive any WhatsApp session or media writes made on Hostinger and reconcile them before restarting the source stack. Both hosts use the same Supabase project, so the source can read the latest database data. Restore DNS and callback settings if they changed. Check health, login, background jobs, and messaging again. Retain cutover backups until the rollback window closes.
