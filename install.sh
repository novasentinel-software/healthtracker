#!/usr/bin/env bash
# Health Tracker — first installation.
#
#   ./install.sh                     asks a few questions
#   ./install.sh --yes --mode proxy  non-interactive (see --help)
#   ./install.sh --change-mode       later: how it is reached, same data
#   ./install.sh --apple-ai on       later: Apple's model on this Mac
#
# Creates .env with freshly generated secrets, builds or pulls the image,
# starts it and waits until it answers. Safe to run again: an existing .env is
# never rewritten, so the encryption key of an installation cannot be lost by
# re-running this (--change-mode touches only the lines about access, and
# keeps them as they were). Updates are ./update.sh.
#
# Works with the bash 3.2 macOS ships. Needs Docker with Compose v2.

# The whole script is one function, called on the last line: bash parses it
# completely before running any of it, so a `git pull` that replaces this file
# halfway through (an update does exactly that) cannot make it execute a mix
# of the old and new versions.
main() {
set -euo pipefail
cd "$(dirname "$0")"

MODE="" PORT="" BIND="" TZ_NAME="" AI_URL="" ASSUME_YES=0 NO_START=0 UPDATER="" CHANGE_MODE=0 APPLE_AI=""

usage() {
  cat <<'EOF'
Usage: ./install.sh [options]

  --mode local     Used only in this computer's own browser.
  --mode iphone    The same, and the iPhone app syncs with it on the home network.
  --mode proxy     Used from any device, over HTTPS through a reverse proxy
                   (the default with --yes).
  --mode lan       Plain HTTP on the local network, for testing only.
  --proxy-here     (proxy mode) The proxy runs on this machine: listen on 127.0.0.1.
  --proxy-remote   (proxy mode) The proxy is another machine: listen on the LAN.
  --port N         Port on this machine (default 3000).
  --tz ZONE        Time zone, e.g. Europe/Lisbon (default: this machine's).
  --ai-url URL     Address of your own AI server, offered when the app asks which
                   AI to use (optional; the app also asks for it itself).
  --yes            Do not ask; use the options given and the defaults.
  --no-start       Write .env only.
  --no-updater     Do not turn on updates from Settings (scripts/updater.sh).

On an existing installation:
  --change-mode    Change how it is reached (with --mode, or it asks). The data,
                   the secrets and everything else in .env stay as they are.
  --apple-ai on|off|status
                   Let the app use Apple's model on this Mac (macOS 27 or later).
EOF
}

PROXY_WHERE=""
while [ $# -gt 0 ]; do
  case "$1" in
    --mode) MODE="$2"; shift 2 ;;
    --proxy-here) PROXY_WHERE=here; shift ;;
    --proxy-remote) PROXY_WHERE=remote; shift ;;
    --port) PORT="$2"; shift 2 ;;
    --tz) TZ_NAME="$2"; shift 2 ;;
    --ai-url) AI_URL="$2"; shift 2 ;;
    --yes|-y) ASSUME_YES=1; shift ;;
    --no-start) NO_START=1; shift ;;
    --no-updater) UPDATER=no; shift ;;
    --change-mode) CHANGE_MODE=1; shift ;;
    --apple-ai)
      # Another option after it is not its value.
      case "${2:-}" in ''|-*) APPLE_AI=status; shift ;; *) APPLE_AI="$2"; shift 2 ;; esac ;;
    -h|--help) usage; exit 0 ;;
    *) echo "Unknown option: $1" >&2; usage; exit 2 ;;
  esac
done

say()  { printf '\033[1m==>\033[0m %s\n' "$*"; }
warn() { printf '\033[33mwarning:\033[0m %s\n' "$*" >&2; }
die()  { printf '\033[31merror:\033[0m %s\n' "$*" >&2; exit 1; }

ask() { # ask VAR "question" default
  local __var="$1" __q="$2" __def="$3" __ans=""
  if [ "$ASSUME_YES" = 1 ] || [ ! -t 0 ]; then
    __ans="$__def"
  else
    printf '%s [%s]: ' "$__q" "$__def"
    read -r __ans || true
    [ -z "$__ans" ] && __ans="$__def"
  fi
  eval "$__var=\$__ans"
}

# ─── Apple's model on this Mac ─────────────────────────────────────────────
# macOS 27 has a command, `fm`, that serves Apple's on-device model over
# HTTP. The app's container cannot reach the model itself, so `fm serve`
# answers for it on this Mac's loopback address: other machines cannot reach
# it, and the app asks it only for the model that runs on the Mac
# (services/appleModel.ts). Accepting Apple's terms for the command is the
# person's to do; this never does it for them.
apple_ai() {
  local label=app.health-tracker.apple-ai port=1976 plist fm status
  plist="$HOME/Library/LaunchAgents/$label.plist"
  [ "$(uname -s)" = Darwin ] || die "Apple's model needs a Mac."
  case "$1" in
    off)
      launchctl bootout "gui/$(id -u)/$label" 2>/dev/null || true
      rm -f "$plist"
      say "Apple's model is no longer served on this Mac. In Settings → Integrations, choose another AI, or none."
      return 0 ;;
    on|status) ;;
    *) die "--apple-ai takes on, off or status" ;;
  esac
  fm=$(command -v fm || true)
  [ -n "$fm" ] || die "this Mac has no 'fm' command: it comes with macOS 27."
  if [ "$1" = on ]; then
    status=$("$fm" license --status 2>&1 || true)
    case "$status" in
      *[Nn]ot\ agreed*|*NOT\ AGREED*) die "Apple's terms for the 'fm' command have not been accepted on this Mac. Read and accept them with 'sudo fm license', then run this again." ;;
    esac
    mkdir -p "$HOME/Library/LaunchAgents"
    cat > "$plist" <<EOF
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>Label</key><string>$label</string>
  <key>ProgramArguments</key>
  <array><string>$fm</string><string>serve</string><string>--host</string><string>127.0.0.1</string><string>--port</string><string>$port</string></array>
  <key>RunAtLoad</key><true/>
  <key>KeepAlive</key><true/>
  <key>ThrottleInterval</key><integer>30</integer>
</dict>
</plist>
EOF
    launchctl bootout "gui/$(id -u)/$label" 2>/dev/null || true
    launchctl bootstrap "gui/$(id -u)" "$plist" || die "macOS did not start the service."
    sleep 2
  fi
  if curl -fsS --max-time 5 "http://127.0.0.1:$port/v1/models" >/dev/null 2>&1; then
    say "Apple's model answers on this Mac. In Health Tracker: Settings → Integrations → Artificial intelligence → Apple Intelligence on this Mac."
  else
    warn "nothing answers on 127.0.0.1:$port yet. Is Apple Intelligence turned on in System Settings, and were Apple's terms accepted ('fm license --status')?"
    return 1
  fi
}
if [ -n "$APPLE_AI" ]; then apple_ai "$APPLE_AI"; exit $?; fi

# ─── Prerequisites ─────────────────────────────────────────────────────────
command -v docker >/dev/null 2>&1 || die "Docker is not installed. See https://docs.docker.com/get-docker/"
docker compose version >/dev/null 2>&1 || die "Docker Compose v2 is required ('docker compose', not 'docker-compose')."
docker info >/dev/null 2>&1 || die "Docker is installed but not running. Start it and run this again."

random_secret() {
  if command -v openssl >/dev/null 2>&1; then
    openssl rand -base64 48 | tr -d '\n'
  else
    head -c 48 /dev/urandom | base64 | tr -d '\n'
  fi
}

detect_tz() {
  local tz=""
  if [ -L /etc/localtime ]; then
    tz=$(readlink /etc/localtime | sed 's#.*zoneinfo/##')
  elif [ -f /etc/timezone ]; then
    tz=$(cat /etc/timezone)
  fi
  [ -n "$tz" ] && echo "$tz" || echo "UTC"
}

port_in_use() {
  if command -v lsof >/dev/null 2>&1; then
    lsof -nP -iTCP:"$1" -sTCP:LISTEN >/dev/null 2>&1
  elif command -v ss >/dev/null 2>&1; then
    ss -ltn "sport = :$1" 2>/dev/null | grep -q LISTEN
  else
    return 1
  fi
}

# ─── How it is reached ─────────────────────────────────────────────────────
# Sets the lines of .env about access from $MODE; asked for when not given.
choose_mode() { # choose_mode default
  if [ -z "$MODE" ]; then
    if [ "$ASSUME_YES" != 1 ] && [ -t 0 ]; then
      cat <<'EOF'
How will Health Tracker be used? (You can change this later: ./install.sh --change-mode)
  local    only in this computer's browser
  iphone   in this computer's browser, and in the iPhone app at home
  proxy    from any browser, over HTTPS (you have a reverse proxy)
EOF
    fi
    ask MODE "local, iphone or proxy" "$1"
  fi
  COOKIE_SECURE=false TRUST_PROXY=false LAN_ONLY=false SYNC_ONLY=false
  case "$MODE" in
    local) BIND=127.0.0.1 ;;
    # The network gets the sync and nothing else: it is sealed with the
    # household's key, a sign-in over plain HTTP is not (src/backend/lanAccess.ts).
    iphone) BIND=0.0.0.0 SYNC_ONLY=true ;;
    lan) BIND=0.0.0.0 ;;
    proxy)
      if [ -z "$PROXY_WHERE" ]; then
        ask PROXY_WHERE "Is the reverse proxy on this machine ('here') or another one ('remote')?" "here"
      fi
      case "$PROXY_WHERE" in
        here) BIND=127.0.0.1 ;;
        remote) BIND=0.0.0.0 ;;
        *) die "answer 'here' or 'remote'" ;;
      esac
      COOKIE_SECURE=true TRUST_PROXY=true LAN_ONLY=true ;;
    *) die "--mode must be 'local', 'iphone', 'proxy' or 'lan'" ;;
  esac
}

# This computer's address for an iPhone on the same network. A Mac's name
# ending in .local keeps working when the router hands out another address.
lan_address() {
  local name=""
  if [ "$(uname -s)" = Darwin ]; then
    name=$(scutil --get LocalHostName 2>/dev/null || true)
    [ -z "$name" ] || { echo "$name.local"; return; }
    ipconfig getifaddr en0 2>/dev/null || true
  elif command -v ip >/dev/null 2>&1; then
    ip -4 route get 1.1.1.1 2>/dev/null | sed -n 's/.* src \([0-9.]*\).*/\1/p' | head -1
  else
    hostname -I 2>/dev/null | cut -d' ' -f1
  fi
}

# KEY=VALUE in .env: its line replaced, or added when there is none.
set_env() {
  ( umask 077; awk -v k="$1" -v v="$2" '
      index($0, k "=") == 1 { if (!done) print k "=" v; done = 1; next } { print }
      END { if (!done) print k "=" v }' .env > .env.tmp )
  chmod 600 .env.tmp
  mv .env.tmp .env
}

# The pairing address the app puts in an iPhone's code (Settings → Integrations).
write_sync_settings() { # write_sync_settings port
  local host=""
  set_env HT_LAN_SYNC_ONLY "$SYNC_ONLY"
  if [ "$MODE" = iphone ]; then
    host=$(lan_address)
    [ -n "$host" ] || warn "could not tell this computer's address on the network; type it in Settings → Integrations when pairing the iPhone."
  fi
  set_env HT_SYNC_URL "${host:+http://$host:$1}"
}

if [ "$CHANGE_MODE" = 1 ]; then
  [ -f .env ] || die "there is no installation here to change; run ./install.sh first."
  # Nobody to ask: a default here would take an installation off its proxy without a word.
  if [ -z "$MODE" ] && { [ "$ASSUME_YES" = 1 ] || [ ! -t 0 ]; }; then
    die "say which with --mode local, iphone or proxy."
  fi
  choose_mode "local"
  copy=".env.before-change-$(date +%Y%m%d-%H%M%S)"
  # Only the lines this changes: a second file with the secrets would be one more to lose.
  grep -E '^(HT_BIND|HT_PORT|COOKIE_SECURE|TRUST_PROXY|HEALTH_INGEST_LAN_ONLY|HT_LAN_SYNC_ONLY|HT_SYNC_URL)=' .env > "$copy" || true
  say "Changing how it is reached to '$MODE' (the lines as they were: $copy)."
  [ -z "$PORT" ] || set_env HT_PORT "$PORT"
  set_env HT_BIND "$BIND"
  set_env COOKIE_SECURE "$COOKIE_SECURE"
  set_env TRUST_PROXY "$TRUST_PROXY"
  set_env HEALTH_INGEST_LAN_ONLY "$LAN_ONLY"
  port=$(grep -E '^HT_PORT=' .env | tail -1 | cut -d= -f2- || true)
  write_sync_settings "${port:-3000}"
  UPDATER=${UPDATER:-keep}
fi

# ─── Configuration (.env) ──────────────────────────────────────────────────
if [ "$CHANGE_MODE" = 1 ]; then
  :
elif [ -f .env ]; then
  say "Existing installation found: keeping .env as it is (its secrets are never regenerated)."
else
  say "New installation: writing .env"

  # With --yes, as always: behind a reverse proxy.
  choose_mode "$([ "$ASSUME_YES" = 1 ] || [ ! -t 0 ] && echo proxy || echo local)"

  [ -z "$PORT" ] && ask PORT "Port" "3000"
  case "$PORT" in ''|*[!0-9]*) die "--port must be a number" ;; esac
  if port_in_use "$PORT"; then
    warn "port $PORT is already in use on this machine; choose another with --port (or edit HT_PORT in .env)."
  fi
  [ -z "$TZ_NAME" ] && ask TZ_NAME "Time zone" "$(detect_tz)"
  # Which AI to use, or none, is asked by the app itself, on the first visit.
  AI_URL=${AI_URL:-http://host.docker.internal:1234/v1}

  # What a person typed goes into a sed replacement: '&' there means "the
  # matched text" and '|' ends it, so an AI address with a query string
  # (…?a=1&b=2) used to come out mangled.
  sed_escape() { printf '%s' "$1" | sed -e 's/[\\|&]/\\&/g'; }
  TZ_NAME=$(sed_escape "$TZ_NAME")
  AI_URL=$(sed_escape "$AI_URL")

  umask 077
  sed \
    -e "s|^MASTER_ENCRYPTION_KEY=.*|MASTER_ENCRYPTION_KEY=$(random_secret)|" \
    -e "s|^SESSION_SECRET=.*|SESSION_SECRET=$(random_secret)|" \
    -e "s|^BACKUP_PASSPHRASE=.*|BACKUP_PASSPHRASE=$(random_secret)|" \
    -e "s|^HT_PORT=.*|HT_PORT=$PORT|" \
    -e "s|^HT_BIND=.*|HT_BIND=$BIND|" \
    -e "s|^COOKIE_SECURE=.*|COOKIE_SECURE=$COOKIE_SECURE|" \
    -e "s|^TRUST_PROXY=.*|TRUST_PROXY=$TRUST_PROXY|" \
    -e "s|^HEALTH_INGEST_LAN_ONLY=.*|HEALTH_INGEST_LAN_ONLY=$LAN_ONLY|" \
    -e "s|^TZ=.*|TZ=$TZ_NAME|" \
    -e "s|^LOCAL_AI_URL=.*|LOCAL_AI_URL=$AI_URL|" \
    .env.example > .env.tmp
  mv .env.tmp .env
  write_sync_settings "$PORT"
  # The installer package (docs/DISTRIBUTION.md, "Releases") names the
  # published image this installation runs; a source checkout has no
  # release.env and builds its own.
  if [ -f release.env ]; then
    img=$(sed -n 's/^HT_IMAGE=//p' release.env | head -1)
    if [ -n "$img" ]; then
      if grep -qE '^HT_IMAGE=' .env; then
        awk -v v="$img" '/^HT_IMAGE=/ { print "HT_IMAGE=" v; next } { print }' .env > .env.tmp && mv .env.tmp .env
      else
        printf 'HT_IMAGE=%s\n' "$img" >> .env
      fi
    fi
  fi
  chmod 600 .env
  say ".env written (permissions 600)."
  printf '\n\033[1mIMPORTANT:\033[0m keep a copy of %s/.env somewhere safe (a password manager).\n' "$(pwd)"
  printf '  MASTER_ENCRYPTION_KEY and BACKUP_PASSPHRASE cannot be recovered, and without them\n'
  printf '  neither the data nor the backups can be read.\n\n'
fi

[ "$NO_START" = 1 ] && { say "Done (not started: --no-start)."; exit 0; }

# ─── Start ─────────────────────────────────────────────────────────────────
env_value() { grep -E "^$1=" .env | tail -1 | cut -d= -f2-; }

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


if [ "$CHANGE_MODE" = 1 ]; then
  # The image that is running, with the new settings: nothing to download.
  :
elif [ -n "$(env_value HT_IMAGE)" ]; then
  say "Pulling $(env_value HT_IMAGE)"
  docker compose pull app
  # The first installation is checked like every update (docs/UPGRADING.md,
  # "Image signatures"): an image the release workflow did not sign never
  # starts here, and is not kept.
  if [ "$(env_value HT_VERIFY_IMAGE)" = off ]; then
    say "HT_VERIFY_IMAGE=off: starting $(env_value HT_IMAGE) WITHOUT checking its signature."
  elif ! verify_image "$(env_value HT_IMAGE)"; then
    docker image rm "$(env_value HT_IMAGE)" >/dev/null 2>&1 || true
    die "the image's signature is not valid, so nothing was started (docs/UPGRADING.md, \"Image signatures\"). .env is kept: run ./install.sh again once a valid release is published."
  fi
else
  say "Building the image from this checkout (a few minutes the first time)"
  docker compose build
fi

say "Starting"
docker compose up -d

say "Waiting for it to answer"
cid=$(docker compose ps -q app)
status=starting
for _ in $(seq 1 90); do
  # State and restart count first: a container in a restart loop keeps
  # reporting its health as "starting", so health alone would wait out the
  # whole timeout before saying anything.
  read -r state restarts health <<<"$(docker inspect -f '{{.State.Status}} {{.RestartCount}} {{if .State.Health}}{{.State.Health.Status}}{{end}}' "$cid" 2>/dev/null || echo missing 0)"
  if [ "$state" = exited ] || [ "$state" = dead ] || [ "$state" = missing ] || [ "${restarts:-0}" -gt 0 ]; then
    docker compose logs --tail 40 app >&2 || true
    die "the app stopped while starting (see the log above)."
  fi
  if [ "$health" = healthy ]; then status=healthy; break; fi
  sleep 2
done
[ "$status" = healthy ] || { docker compose logs --tail 40 app >&2 || true; die "the app did not become healthy in 3 minutes (see the log above)."; }

port=$(env_value HT_PORT); bind=$(env_value HT_BIND)
version=$(docker compose exec -T app node -p "require('./package.json').version" 2>/dev/null || echo "?")
say "Health Tracker $version is running."
if [ "$(env_value COOKIE_SECURE)" = true ]; then
  echo "  Point your HTTPS reverse proxy at http://$([ "$bind" = 127.0.0.1 ] && echo 127.0.0.1 || echo '<this machine>'):$port"
  echo "  (large Apple Health uploads: see docs/INSTALL.md, 'Reverse proxy')."
else
  echo "  Open http://$([ "$bind" = 127.0.0.1 ] || [ "$(env_value HT_LAN_SYNC_ONLY)" = true ] && echo localhost || echo '<this machine>'):$port"
fi
if [ -n "$(env_value HT_SYNC_URL)" ]; then
  echo "  iPhone: in Settings → Integrations → Household devices, make a pairing code and scan it in the app."
fi
if [ "$CHANGE_MODE" = 1 ]; then
  echo "  Your data and accounts are as they were; you may have to sign in again."
else
  echo "  First visit: create your account — the first one becomes the administrator."
fi

# Settings → Updates: a small service on this machine checks for new versions
# once a day and installs one when an administrator presses "Update now"
# (scripts/updater.sh; docs/UPGRADING.md). Nothing is installed without that.
if [ "$UPDATER" != no ] && [ "$UPDATER" != keep ]; then
  ask UPDATER "Turn on updates from Settings (checks daily, installs only when you click)? (yes/no)" "yes"
fi
case "$UPDATER" in
  keep) ;;
  y|Y|yes|YES|Yes)
    bash scripts/updater.sh install || warn "the updater could not be turned on; updates still work with ./update.sh." ;;
  *) echo "  Updates: ./update.sh (or turn on updates from Settings: scripts/updater.sh install)" ;;
esac
echo "  Guide: docs/INSTALL.md"
}

main "$@"
