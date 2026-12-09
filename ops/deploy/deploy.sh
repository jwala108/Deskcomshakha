#!/usr/bin/env bash
set -euo pipefail
umask 077

: "${CRM_CHECKOUT:?Set CRM_CHECKOUT to the existing checkout containing the private .env}"
: "${CRM_CA:?Set CRM_CA to the verified Supabase root certificate file}"
state=${CRM_DEPLOY_STATE:-/var/lib/deskcomshakha-deploy}
repo=jwala108/Deskcomshakha
project=deskcomshakha
health_url=http://127.0.0.1:3000/api/v1/health

[[ -f "$CRM_CHECKOUT/.env" && -f "$CRM_CA" ]]
mkdir -p "$state/releases"
exec 9>"$state/lock"
flock -n 9 || exit 0

valid_revision() { [[ "$1" =~ ^[0-9a-f]{40}$ ]]; }
record() { printf '%s\n' "$2" > "$state/$1.new"; mv -f -- "$state/$1.new" "$state/$1"; }
revision_from() {
  local rev
  read -r rev < "$state/$1"
  valid_revision "$rev"
  printf '%s\n' "$rev"
}

record_revisions() {
  printf '%s\n' "$1" "$2" > "$state/revisions.new"
  mv -f -- "$state/revisions.new" "$state/revisions"
}

compose() {
  local rev=$1
  shift
  local dir="$state/releases/$rev"
  APP_VERSION="$rev" SUPABASE_SSL_ROOT_CERT="$CRM_CA" LOCAL_ENV_FILE=.env docker compose \
    --project-name "$project" --project-directory "$CRM_CHECKOUT" --env-file "$CRM_CHECKOUT/.env" \
    -f "$dir/docker-compose.local.yml" -f "$dir/docker-compose.supabase-ca.yml" \
    -f "$dir/compose.private.yml" "$@"
}

healthy() {
  curl --fail --silent --show-error --max-time 15 "$health_url" |
    python3 -c 'import json,sys; r=json.load(sys.stdin); d=r.get("data",r); assert d["status"]=="healthy" and d["version"]==sys.argv[1]; assert all(d["checks"][s]["status"]=="ok" for s in ("supabase","redis","waha"))' "$1"
}

activate() {
  local rev=$1
  local attempt
  compose "$rev" config --format json |
    python3 -c 'import json,sys; services=json.load(sys.stdin)["services"]; assert all(port.get("host_ip")=="127.0.0.1" for service in services.values() for port in service.get("ports",[]))' || return 1
  compose "$rev" up -d --no-build --pull never --remove-orphans --wait --wait-timeout 260 || return 1
  for attempt in {1..8}; do
    if healthy "$rev"; then return 0; fi
    sleep 5
  done
  return 1
}

fetch_asset() {
  curl --fail --silent --show-error --location --proto '=https' --proto-redir '=https' \
    --connect-timeout 12 --retry 2 --max-time 900 --output "$3" \
    "https://github.com/$repo/releases/download/deploy-$1/$2"
}

stage_release() {
  local rev=$1
  local temp="$state/staging"
  install -d -m 0700 "$temp"
  fetch_asset "$rev" SHA256SUMS "$temp/SHA256SUMS" || return 1
  local asset sum actual
  for asset in compose-config.tar.gz app.tar.gz worker.tar.gz scheduler.tar.gz; do
    sum=$(awk -v file="$asset" '$2==file {print $1}' "$temp/SHA256SUMS")
    [[ "$sum" =~ ^[0-9a-f]{64}$ ]] || return 1
    fetch_asset "$rev" "$asset" "$temp/$asset" || return 1
    actual=$(sha256sum "$temp/$asset")
    [[ "${actual%% *}" == "$sum" ]] || return 1
    if [[ "$asset" != compose-config.tar.gz ]]; then
      docker load --input "$temp/$asset" || return 1
    fi
    if [[ "$asset" != compose-config.tar.gz ]]; then rm -f -- "$temp/$asset"; fi
  done
  local dir="$state/releases/$rev"
  install -d -m 0700 "$dir"
  local yaml
  for yaml in docker-compose.local.yml docker-compose.supabase-ca.yml; do
    tar -xOzf "$temp/compose-config.tar.gz" "$yaml" > "$dir/$yaml" || return 1
  done
  tar -xOzf "$temp/compose-config.tar.gz" ops/deploy/compose.private.yml > "$dir/compose.private.yml" || return 1
  rm -f -- "$temp/compose-config.tar.gz" "$temp/SHA256SUMS"
  for asset in app worker scheduler; do
    docker image inspect "deskcomshakha-$asset:$rev" >/dev/null || return 1
  done
  compose "$rev" pull --policy missing waha redis srh || return 1
}

if [[ "${1:-}" == init ]]; then
  initial=${2:?Pass the currently running Git SHA}
  valid_revision "$initial"
  [[ ! -e "$state/revisions" && ! -e "$state/current" ]]
  healthy "$initial"
  install -d -m 0700 "$state/releases/$initial"
  install -m 0600 "$CRM_CHECKOUT/docker-compose.local.yml" "$state/releases/$initial/"
  install -m 0600 "$CRM_CHECKOUT/docker-compose.supabase-ca.yml" "$state/releases/$initial/"
  install -m 0600 "${CRM_INITIAL_OVERLAY:?Set CRM_INITIAL_OVERLAY to the existing private Compose overlay}" \
    "$state/releases/$initial/compose.private.yml"
  record_revisions "$initial" ""
  printf 'Registered the existing healthy release %s.\n' "$initial"
  exit 0
fi

# Import the registration made by the initial release of this deploy script.
if [[ ! -e "$state/revisions" ]]; then
  current=$(revision_from current)
  previous=""
  if [[ -f "$state/previous" ]]; then previous=$(revision_from previous); fi
  record_revisions "$current" "$previous"
fi
mapfile -t releases < "$state/revisions"
current=${releases[0]}
previous=${releases[1]:-}
valid_revision "$current"
[[ -z "$previous" ]] || valid_revision "$previous"

if [[ -e "$state/pending" ]]; then
  pending=$(revision_from pending)
  if [[ "$pending" != "$current" ]]; then
    activate "$current"
    record failed "$pending"
  fi
  rm -f -- "$state/pending"
fi

case "${1:-check}" in
  rollback)
    valid_revision "$previous"
    : > "$state/hold"
    record pending "$previous"
    if activate "$previous"; then
      record_revisions "$previous" "$current"
      rm -f -- "$state/pending"
      printf 'Rolled back to %s. Automatic updates are paused.\n' "$previous"
    else
      activate "$current"
      rm -f -- "$state/pending"
      exit 1
    fi
    exit 0
    ;;
  resume) rm -f -- "$state/hold" "$state/failed" ;;
  check) [[ ! -e "$state/hold" ]] || exit 0 ;;
  *) printf 'Usage: %s [check|init SHA|rollback|resume]\n' "$0" >&2; exit 2 ;;
esac

head_line=$(git ls-remote --exit-code "https://github.com/$repo.git" refs/heads/main)
candidate=${head_line%%[[:space:]]*}
valid_revision "$candidate"
[[ "$candidate" != "$current" ]] || exit 0
if [[ -f "$state/failed" ]] && [[ "$(revision_from failed)" == "$candidate" ]]; then exit 0; fi

# The release becomes visible only after the test/build workflow publishes it.
status=$(curl --silent --show-error --location --proto '=https' --proto-redir '=https' \
  --connect-timeout 12 --max-time 30 --output /dev/null --write-out '%{http_code}' \
  --head "https://github.com/$repo/releases/download/deploy-$candidate/SHA256SUMS")
if [[ "$status" == 404 ]]; then exit 0; fi
[[ "$status" == 200 ]]

stage_release "$candidate"
# A newer main commit makes this release stale before any active service changes.
latest_line=$(git ls-remote --exit-code "https://github.com/$repo.git" refs/heads/main)
[[ "${latest_line%%[[:space:]]*}" == "$candidate" ]] || exit 0

record pending "$candidate"
if activate "$candidate"; then
  record_revisions "$candidate" "$current"
  rm -f -- "$state/pending" "$state/failed"
  printf 'Deployed %s and verified its health.\n' "$candidate"
  # Keep the active and rollback images. Restrict cleanup to these project image names.
  while read -r repository image_rev; do
    case "$repository" in deskcomshakha-app|deskcomshakha-worker|deskcomshakha-scheduler) ;; *) continue ;; esac
    if valid_revision "$image_rev" && [[ "$image_rev" != "$candidate" && "$image_rev" != "$current" ]]; then
      docker image rm "$repository:$image_rev" >/dev/null || true
    fi
  done < <(docker image ls --format '{{.Repository}} {{.Tag}}')
else
  activate "$current"
  record failed "$candidate"
  rm -f -- "$state/pending"
  printf 'Release %s failed its health checks; restored %s.\n' "$candidate" "$current" >&2
  exit 1
fi
