# Coolify-native deploy (this fork)

This fork runs production as a Coolify **Docker Compose Application**
(`docker-compose.coolify.yml`), not through the install kit's `update.sh`.
It is only safe because the database is **Supabase Cloud**: the stack holds no
database, only the WhatsApp session volume.

Upstream (`docs/saas/coolify.md`) says never to deploy through Coolify's compose
resource. That rule protects two things, and both are covered here:

| Upstream risk | How this fork covers it |
|---|---|
| Database lives inside the CRM folder; a Coolify delete/cleanup erases it | Database is Supabase Cloud, outside the server |
| Coolify swaps the app without backup or schema update | `.github/workflows/deploy-coolify.yml` does backup → `supabase/baseline.sql` → Coolify deploy, and stops before Coolify if the database step fails |

## Flow

merge to `main` → CI publishes images (`main`, `latest`, `sha-xxxxxxx`) →
**Deploy (Coolify)** workflow:

1. `pg_dump`, encrypted with `BACKUP_PASSPHRASE`, kept 14 days as a workflow artifact
2. `supabase/baseline.sql` re-applied with the kit's own `reaplicar_baseline`
3. `APP_IMAGE`, `WORKER_IMAGE`, `SCHEDULER_IMAGE` set to `…:sha-xxxxxxx` in Coolify, Coolify deploys
4. checks `/` → 200 and `/app` → 307

**Auto Deploy must stay OFF in Coolify.** A Coolify-triggered deploy skips steps 1 and 2.

## Settings

- Repository secrets: `COOLIFY_DEPLOY_TOKEN` (Coolify API token, write + deploy),
  `SUPABASE_DB_URL` (Session pooler URL, the same as the VM `.env`), `BACKUP_PASSPHRASE`
- Repository variables: `COOLIFY_URL`, `COOLIFY_APP_UUID`, `APP_URL`
- Coolify Environment Variables: everything from the kit `.env`. Coolify passes them to `app` and `worker`

## Everyday

- Start / stop / restart / logs: in Coolify, on the application
- Rollback: in Coolify, set `APP_IMAGE`, `WORKER_IMAGE` and `SCHEDULER_IMAGE` to an
  earlier `sha-` tag, then Redeploy. The database is not rolled back; the baseline is additive.
- Deploy a specific commit: Actions → Deploy (Coolify) → Run workflow → sha
- Restore a backup: download the artifact, then
  `openssl enc -d -aes-256-cbc -pbkdf2 -pass pass:... -in db-….sql.gz.enc | gunzip > dump.sql`.
  Restoring goes into an EMPTY database only (same rule as the kit's `restore.sh`)

## Testing a second copy

Two workers on the same database send every message twice. To test a new copy
next to a running one, set `WORKER_REPLICAS=0`, `SCHEDULER_REPLICAS=0` and `WAHA_REPLICAS=0`.

## Status

Production moved to this flow on 2026-12-09. The old kit install on the VM is stopped (not deleted). Auto-deploy first exercised by merging this note.
