#!/usr/bin/env bash
# Health Tracker — update to a new version. The data is kept.
#
#   ./update.sh                 latest version of this checkout's branch
#   ./update.sh --to v0.2.0     a specific release (a tag; with HT_IMAGE, the image tag)
#
# What happens, and why the data is safe (docs/UPGRADING.md):
#  - the new image is built (or pulled) while the current one keeps running;
#  - the container is replaced; the data volumes are not touched;
#  - on start, pending schema migrations run with a safety copy of the
#    database first; a migration that fails is rolled back, leaving the
#    database exactly as the previous version left it;
#  - if the new version does not start, the previous one is put back by
#    itself — its code, its image and, if it was migrated, the database as
#    it was just before (exit status 3; 4 if even that failed).
# Never run `docker compose down -v`: -v deletes the data volumes.

# The whole script is one function, called on the last line: bash parses it
# completely before running any of it, so a `git pull` that replaces this file
# halfway through (an update does exactly that) cannot make it execute a mix
# of the old and new versions.
main() {
set -euo pipefail
cd "$(dirname "$0")"

TARGET=""
while [ $# -gt 0 ]; do
  case "$1" in
    --to) TARGET="$2"; shift 2 ;;
    -h|--help) sed -n '2,17p' "$0"; exit 0 ;;
    *) echo "Unknown option: $1" >&2; exit 2 ;;
  esac
done

say()  { printf '\033[1m==>\033[0m %s\n' "$*"; }
die()  { printf '\033[31merror:\033[0m %s\n' "$*" >&2; exit 1; }
# Progress for scripts/updater.sh (the Settings button): one word per step,
# appended to the file it names. Nothing when run by hand.
event() { [ -z "${HT_UPDATE_EVENTS:-}" ] || echo "$1" >> "$HT_UPDATE_EVENTS"; }

[ -f .env ] || die "no .env here — this is not an installed copy. Run ./install.sh first."
docker info >/dev/null 2>&1 || die "Docker is not running."

# Empty, not a failure, when the key is absent: it is assigned below, where
# `set -e` would otherwise stop the script on a missing HT_IMAGE.
env_value() { grep -E "^$1=" .env | tail -1 | cut -d= -f2- || true; }

# Free space where Docker keeps images and volumes, in GB. Read from inside a
# container (the app's own image, already here) because on macOS and Windows
# that disk is Docker Desktop's virtual one, not the host's.
docker_free_gb() {
  { docker compose run --rm --no-deps -T --entrypoint df app -Pk /data 2>/dev/null || true; } \
    | awk 'NR==2 { printf "%d", $4 / 1048576 }'
}

# A build needs room for its build stage (all dependencies and the compiled
# app, ~3 GB) and the new image (~0.5 GB). Running out half-way left a new
# image that could not open its own database ("disk I/O error"), and the
# running app shares that disk. Old build cache is the usual culprit and is
# safe to drop — it only makes the next build slower. Volumes (the data) are
# never touched.
# A download needs far less: the new image (~0.6 GB) beside the running one,
# and room for the database's safety copy when the new version migrates.
# Without this check a pull on a nearly full disk failed half-way, or left
# the new version unable to write its safety copy.
NEED_GB=6 NEED_GB_PULL=2
ensure_build_space() { # [GB needed]
  local free NEED_GB=${1:-$NEED_GB}
  free=$(docker_free_gb)
  [ -n "$free" ] || return 0   # cannot tell; carry on as before
  if [ "$free" -lt "$NEED_GB" ]; then
    say "Only ${free} GB free for Docker; removing old build cache"
    docker builder prune -af >/dev/null 2>&1 || true
    free=$(docker_free_gb)
  fi
  if [ -n "$free" ] && [ "$free" -lt "$NEED_GB" ]; then
    die "Docker has only ${free} GB free and an update needs ${NEED_GB} GB. Nothing was changed. Free space (Docker Desktop: Settings → Resources → disk size; or remove unused images) and run ./update.sh again."
  fi
}

# Waits for the container to answer its health check. Fails at once if it
# stops or restarts: a container in a restart loop keeps reporting its health
# as "starting", so health alone would wait out the whole timeout.
wait_healthy() {
  local cid state restarts health
  cid=$(docker compose ps -q app)
  for _ in $(seq 1 150); do
    read -r state restarts health <<<"$(docker inspect -f '{{.State.Status}} {{.RestartCount}} {{if .State.Health}}{{.State.Health.Status}}{{end}}' "$cid" 2>/dev/null || echo missing 0)"
    if [ "$state" = exited ] || [ "$state" = dead ] || [ "$state" = missing ] || [ "${restarts:-0}" -gt 0 ]; then
      docker compose logs --tail 40 app >&2 || true
      return 1
    fi
    [ "$health" = healthy ] && return 0
    sleep 2
  done
  docker compose logs --tail 40 app >&2 || true
  return 1
}

# The database's safety copies (scripts/db-migrate.mjs writes one before
# migrating). Listed through a throwaway container, which works whether the
# app is running or not.
safety_copies() {
  docker compose run --rm --no-deps -T --entrypoint sh app -c 'ls "$HT_DATA_DIR/db"' 2>/dev/null \
    | grep -E '^pre-migration-[0-9]{8}-[0-9]{6}\.db$' || true
}

# HT_IMAGE with another tag, written over the HT_IMAGE line only. The rest of
# .env (the secrets) is copied as it is; the new file replaces the old one in
# a single rename, so .env is never left half-written.
set_env_image() {
  ( umask 077; awk -v v="$1" '/^HT_IMAGE=/ { print "HT_IMAGE=" v; next } { print }' .env > .env.update-tmp )
  chmod 600 .env.update-tmp
  mv .env.update-tmp .env
}

current=$(docker compose exec -T app node -p "require('./package.json').version" 2>/dev/null || echo "not running")
say "Installed: $current"
event prepare

# ─── What to go back to ────────────────────────────────────────────────────
# Everything an update changes is noted before it changes it, so a failure at
# any step puts back the version that was running instead of leaving the
# installation half-way: the code (git) or HT_IMAGE (.env), the image itself,
# and — only if the new version migrated it — the database, from the safety
# copy taken just before.
#
# The image is kept under a tag of its own (<repository>:pre-update), not by
# its id: a build moves health-tracker:local to the new image, and with
# Docker Desktop's containerd image store the id `docker compose images`
# reports is a manifest digest `docker tag` does not accept.
# The image the app runs, as compose.yaml resolves it (HT_IMAGE, else the
# local build's name).
image_ref() {
  local i
  i=$(docker compose config --images app 2>/dev/null | head -1 || true)
  [ -n "$i" ] || i=$(env_value HT_IMAGE)
  echo "${i:-health-tracker:local}"
}

# An installation that runs a published image has no checkout to pull: its
# own files (this script, the updater, compose.yaml…) come out of the image
# they belong to, /app/installer (Dockerfile), once that image has proved it
# starts. Never .env, never data. Not in a source checkout (a Dockerfile
# here), whose files are its own.
INSTALLER_FILES="install.sh update.sh compose.yaml .env.example CHANGELOG.md scripts/updater.sh docs/INSTALL.md docs/UPGRADING.md"
refresh_installer_files() {
  local image=$1 tmp f
  [ ! -f Dockerfile ] || return 0
  tmp=$(mktemp -d)
  if ! docker run --rm --entrypoint tar "$image" -C /app/installer -cf - . 2>/dev/null | tar -xf - -C "$tmp" 2>/dev/null; then
    rm -rf "$tmp"
    say "This version's image carries no installation files; the scripts here stay as they are."
    return 0
  fi
  for f in $INSTALLER_FILES; do
    [ -s "$tmp/$f" ] || continue
    mkdir -p "$(dirname "$f")"
    cp "$tmp/$f" "$f.new" && mv "$f.new" "$f"
  done
  chmod +x install.sh update.sh scripts/updater.sh 2>/dev/null || true
  # release.env names the image a new .env would run (install.sh): the
  # version now installed, not the one first downloaded.
  if [ -f release.env ]; then
    ( umask 022; printf 'HT_IMAGE=%s\n' "$image" > release.env.new ) && mv release.env.new release.env
  fi
  rm -rf "$tmp"
  say "Installation files updated from the new version."
}
# >>> image signature — the same block in install.sh and update.sh >>>
# (src/backend/__tests__/installerPackage.test.ts keeps the two identical:
# a shared file would not reach installations whose older update.sh
# refreshes only the files it knows.)
image_repo() { local r=${1%%@*}; case "${r##*/}" in *:*) r=${r%:*} ;; esac; echo "$r"; }
# ─── Signature of a published image ────────────────────────────────────────
# Every published image is signed by the release workflow with cosign,
# keyless (docs/DISTRIBUTION.md, "Image signatures"). Before the new image
# replaces the running one, its signature must say it was built by that
# workflow, in that repository, for that version's tag — so an image pushed
# to the registry by anyone else, or another version under this tag, is
# never installed.
#
# cosign runs from its own image, pinned by digest, in a container with no
# privileges and a read-only filesystem: nothing is installed on the
# machine. It needs the network (the registry, and Sigstore's trust root).
# HT_VERIFY_IMAGE=off in .env skips the check — only for an image you built
# and published yourself.
COSIGN_IMAGE=ghcr.io/sigstore/cosign/cosign@sha256:7d08ec40d6f6fd9ced81a498c367ee6d4dd90d73218f58a791f78661bdbef769 # v3.1.6
SIGNER_WORKFLOW=https://github.com/novasentinel-software/health-tracker/.github/workflows/release.yml
SIGNER_ISSUER=https://token.actions.githubusercontent.com

# A copy of this machine's login to the registry, for cosign to read a
# private image's signature (the GHCR package is private until 0.5.0). Prints
# a folder holding only that login, or nothing when there is none — a public
# image needs none. From config.json itself, or Docker's credential helper.
registry_login_dir() {
  local reg=$1 cfg json helper auth="" out user secret dir
  cfg="${DOCKER_CONFIG:-$HOME/.docker}/config.json"
  [ -f "$cfg" ] || return 0
  json=$(tr -d ' \n\r\t' < "$cfg")
  auth=$(printf '%s' "$json" | sed -n "s/.*\"$reg\":{\"auth\":\"\([^\"]*\)\".*/\1/p" | head -1)
  if [ -z "$auth" ]; then
    helper=$(printf '%s' "$json" | sed -n "s/.*\"credHelpers\":{[^}]*\"$reg\":\"\([^\"]*\)\".*/\1/p")
    [ -n "$helper" ] || helper=$(printf '%s' "$json" | sed -n 's/.*"credsStore":"\([^"]*\)".*/\1/p')
    [ -n "$helper" ] && command -v "docker-credential-$helper" >/dev/null 2>&1 || return 0
    out=$(printf '%s' "$reg" | "docker-credential-$helper" get 2>/dev/null | tr -d ' \n\r\t') || return 0
    user=$(printf '%s' "$out" | sed -n 's/.*"Username":"\([^"]*\)".*/\1/p')
    secret=$(printf '%s' "$out" | sed -n 's/.*"Secret":"\([^"]*\)".*/\1/p')
    [ -n "$user" ] && [ -n "$secret" ] || return 0
    auth=$(printf '%s:%s' "$user" "$secret" | base64 | tr -d '\n')
  fi
  [ -n "$auth" ] || return 0
  dir=$(mktemp -d)
  ( umask 077; printf '{"auths":{"%s":{"auth":"%s"}}}\n' "$reg" "$auth" > "$dir/config.json" )
  echo "$dir"
}

# verify_image <image:tag>, after it was pulled: checks the digest this
# machine now holds under that tag — the image that would run — not
# whatever the registry says later.
verify_image() {
  local ref=$1 repo tag="" digest reg login rc=0 identity mount=()
  repo=$(image_repo "$ref")
  case "${ref##*/}" in *:*) tag=${ref##*:} ;; esac
  digest=$(docker image inspect --format '{{range .RepoDigests}}{{println .}}{{end}}' "$ref" 2>/dev/null \
    | grep -F "$repo@sha256:" | head -1 | sed 's/.*@//')
  [ -n "$digest" ] || { echo "image signature: cannot tell which image $ref is (no registry digest)" >&2; return 1; }
  # A version's own tag: the signature must come from that tag's run.
  # "latest" (or any other name): from any release tag.
  case "$tag" in
    [0-9]*.[0-9]*.[0-9]*) identity=(--certificate-identity "$SIGNER_WORKFLOW@refs/tags/v$tag") ;;
    *) identity=(--certificate-identity-regexp "^$(printf '%s' "$SIGNER_WORKFLOW" | sed 's/[.]/\\./g')@refs/tags/v[0-9]") ;;
  esac
  # A login is looked up only for a registry named by its host (ghcr.io…).
  reg=${repo%%/*}
  login=""
  case "$reg" in *.*|*:*|localhost) [ "$reg" = "$repo" ] || login=$(registry_login_dir "$reg") ;; esac
  [ -z "$login" ] || mount=(-v "$login:/login:ro" -e DOCKER_CONFIG=/login)
  say "Checking the signature of $repo@$digest"
  docker run --rm --read-only --tmpfs /tmp --cap-drop ALL --security-opt no-new-privileges \
    -u "$(id -u):$(id -g)" -e HOME=/tmp \
    ${mount[@]+"${mount[@]}"} \
    "$COSIGN_IMAGE" verify "${identity[@]}" --certificate-oidc-issuer "$SIGNER_ISSUER" \
    "$repo@$digest" > /dev/null || rc=$?
  [ -z "$login" ] || rm -rf "$login"
  if [ "$rc" != 0 ]; then
    echo "image signature: $repo@$digest is not signed by the Health Tracker release workflow" >&2
    return 1
  fi
  say "Signature valid: built by the release workflow${tag:+ ($tag)}."
}
# <<< image signature <<<

prev_ref=$(image_ref)
prev_env_image=$(env_value HT_IMAGE)
keep_ref="$(image_repo "$prev_ref"):pre-update"
have_prev=0
if docker image inspect "$prev_ref" >/dev/null 2>&1; then
  docker tag "$prev_ref" "$keep_ref" && have_prev=1
fi
prev_commit="" prev_branch=""
if [ -z "$prev_env_image" ] && [ -d .git ]; then
  prev_commit=$(git rev-parse HEAD)
  prev_branch=$(git symbolic-ref -q --short HEAD || true)
fi
copies_before=$(safety_copies)
replaced=0 rolling_back=0

rollback() {
  event rollback
  say "The update did not complete; putting back $current"
  if [ -n "$prev_commit" ] && [ "$(git rev-parse HEAD)" != "$prev_commit" ]; then
    if [ -n "$prev_branch" ]; then
      git checkout --quiet "$prev_branch"
      git reset --quiet --keep "$prev_commit"
    else
      git checkout --quiet "$prev_commit"
    fi
  fi
  if [ -n "$prev_env_image" ] && [ "$(env_value HT_IMAGE)" != "$prev_env_image" ]; then
    set_env_image "$prev_env_image"
  fi
  # Before the container was replaced the old version never stopped: putting
  # the code back is all there is to undo.
  [ "$replaced" = 1 ] || return 0
  [ "$have_prev" = 1 ] || return 1
  docker compose stop app >/dev/null 2>&1 || true
  docker tag "$keep_ref" "$prev_ref"
  local copy
  copy=$(safety_copies | grep -vxF -f <(printf '%s\n' "$copies_before") | sort | tail -1 || true)
  if [ -n "$copy" ]; then
    say "Restoring the database from $copy (taken just before the new version changed it)"
    docker compose run --rm --no-deps -T --entrypoint sh app -c \
      "cd \"\$HT_DATA_DIR/db\" && cp '$copy' health.db.restoring && mv health.db.restoring health.db && rm -f health.db-wal health.db-shm"
  fi
  docker compose up -d
  wait_healthy
}

# Exit status: 0 updated; 1 failed before anything was replaced (nothing
# changed); 3 failed and the previous version is back; 4 failed and putting
# it back failed too (docs/UPGRADING.md, "Rolling back" by hand).
on_exit() {
  local status=$1
  [ "$status" = 0 ] || [ "$rolling_back" = 1 ] || {
    rolling_back=1
    trap - EXIT
    set +e
    # A standalone subshell, not an `if` condition: bash ignores `set -e`
    # inside a condition, so a failed step would go unnoticed there.
    (set -e; rollback)
    # shellcheck disable=SC2181
    if [ $? = 0 ]; then
      docker image rm "$keep_ref" >/dev/null 2>&1 || true
      if [ "$replaced" = 1 ]; then
        say "Back on $current. Your data is as it was before the update."
        event rolled_back
        exit 3
      fi
      event failed
      exit "$status"
    fi
    printf '\033[31merror:\033[0m %s\n' "could not put the previous version back (its image is kept as $keep_ref); see docs/UPGRADING.md, 'Rolling back'." >&2
    event rollback_failed
    exit 4
  }
}
trap 'on_exit $?' EXIT

# ─── New version ───────────────────────────────────────────────────────────
if [ -n "$prev_env_image" ]; then
  if [ -n "$TARGET" ]; then
    case "$prev_env_image" in *@*) die "HT_IMAGE is pinned by digest; edit it in .env to choose a version." ;; esac
    set_env_image "$(image_repo "$prev_env_image"):${TARGET#v}"
  fi
  ensure_build_space "$NEED_GB_PULL"
  event download
  say "Pulling $(env_value HT_IMAGE)"
  # Only the app: an installation may add services of its own whose images
  # are local (a firewall beside it, say), which no registry has.
  docker compose pull app
  event verify_signature
  if [ "$(env_value HT_VERIFY_IMAGE)" = off ]; then
    say "HT_VERIFY_IMAGE=off: installing $(env_value HT_IMAGE) WITHOUT checking its signature."
  elif ! verify_image "$(env_value HT_IMAGE)"; then
    # The tag now names the image that failed (always so for "latest"): put
    # the running image back under it, so no later `docker compose up` can
    # start the unverified one, and drop it.
    new_ref=$(env_value HT_IMAGE)
    if [ "$new_ref" != "$prev_ref" ]; then docker image rm "$new_ref" >/dev/null 2>&1 || true; fi
    if [ "$have_prev" = 1 ]; then docker tag "$keep_ref" "$prev_ref"; fi
    die "the new image's signature is not valid, so nothing was installed (docs/UPGRADING.md, \"Image signatures\")."
  fi
else
  [ -d .git ] || die "this copy is not a git checkout; set HT_IMAGE in .env to use published images."
  git diff --quiet && git diff --cached --quiet || die "this checkout has local changes; commit or stash them first."
  event download
  git fetch --tags --quiet
  if [ -n "$TARGET" ]; then
    git checkout --quiet "$TARGET"
  else
    # After an `--to <tag>` (or a rollback) HEAD is detached; "latest" means
    # the remote's default branch again.
    if ! git symbolic-ref -q HEAD >/dev/null; then
      branch=$(git rev-parse --abbrev-ref origin/HEAD 2>/dev/null | sed 's#^origin/##')
      git checkout --quiet "${branch:-main}"
    fi
    git pull --ff-only --quiet || die "could not fast-forward; this checkout has diverged from its remote."
  fi
  ensure_build_space
  event build
  say "Building $(sed -n 's/.*"version": *"\([^"]*\)".*/\1/p' package.json | head -1)"
  docker compose build
fi

event restart
say "Restarting on the new version (migrations run automatically)"
replaced=1
docker compose up -d

event verify
wait_healthy || die "the new version did not start (see above)."

new=$(docker compose exec -T app node -p "require('./package.json').version" 2>/dev/null || echo "?")
say "Updated: $current → $new"
# After the version is up and answering: a failure here leaves the new
# version running with the old scripts, which still work.
if [ -n "$prev_env_image" ]; then
  refresh_installer_files "$(env_value HT_IMAGE)" || say "Could not copy the installation files from the new version; the scripts here stay as they are."
fi
event "done"
# The previous version's image is no longer needed: dropping its tag lets it go.
docker image rm "$keep_ref" >/dev/null 2>&1 || true
docker image prune -f --filter "label=org.opencontainers.image.title=Health Tracker" >/dev/null 2>&1 || true
}

main "$@"
