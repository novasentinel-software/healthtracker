#!/usr/bin/env bash
# Health Tracker — first installation.
#
#   ./install.sh                     asks a few questions
#   ./install.sh --yes --mode proxy  non-interactive (see --help)
#
# Creates .env with freshly generated secrets, builds or pulls the image,
# starts it and waits until it answers. Safe to run again: an existing .env is
# never rewritten, so the encryption key of an installation cannot be lost by
# re-running this. Updates are ./update.sh.
#
# Works with the bash 3.2 macOS ships. Needs Docker with Compose v2.

# The whole script is one function, called on the last line: bash parses it
# completely before running any of it, so a `git pull` that replaces this file
# halfway through (an update does exactly that) cannot make it execute a mix
# of the old and new versions.
main() {
set -euo pipefail
cd "$(dirname "$0")"

MODE="" PORT="" BIND="" TZ_NAME="" AI_URL="" ASSUME_YES=0 NO_START=0 UPDATER=""

usage() {
  cat <<'EOF'
Usage: ./install.sh [options]

  --mode proxy     Users reach it over HTTPS through a reverse proxy (recommended).
  --mode lan       Plain HTTP on the local network, for testing only.
  --proxy-here     (proxy mode) The proxy runs on this machine: listen on 127.0.0.1.
  --proxy-remote   (proxy mode) The proxy is another machine: listen on the LAN.
  --port N         Port on this machine (default 3000).
  --tz ZONE        Time zone, e.g. Europe/Lisbon (default: this machine's).
  --ai-url URL     OpenAI-compatible endpoint for the local AI (optional).
  --yes            Do not ask; use the options given and the defaults.
  --no-start       Write .env only.
  --no-updater     Do not turn on updates from Settings (scripts/updater.sh).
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

# ─── Configuration (.env) ──────────────────────────────────────────────────
if [ -f .env ]; then
  say "Existing installation found: keeping .env as it is (its secrets are never regenerated)."
else
  say "New installation: writing .env"

  [ -z "$MODE" ] && ask MODE "Access: 'proxy' (HTTPS via a reverse proxy, recommended) or 'lan' (plain HTTP, testing)" "proxy"
  case "$MODE" in proxy|lan) ;; *) die "--mode must be 'proxy' or 'lan'" ;; esac

  if [ "$MODE" = proxy ]; then
    if [ -z "$PROXY_WHERE" ]; then
      ask PROXY_WHERE "Is the reverse proxy on this machine ('here') or another one ('remote')?" "here"
    fi
    case "$PROXY_WHERE" in
      here) BIND=127.0.0.1 ;;
      remote) BIND=0.0.0.0 ;;
      *) die "answer 'here' or 'remote'" ;;
    esac
    COOKIE_SECURE=true TRUST_PROXY=true LAN_ONLY=true
  else
    BIND=0.0.0.0 COOKIE_SECURE=false TRUST_PROXY=false LAN_ONLY=false
  fi

  [ -z "$PORT" ] && ask PORT "Port" "3000"
  case "$PORT" in ''|*[!0-9]*) die "--port must be a number" ;; esac
  if port_in_use "$PORT"; then
    warn "port $PORT is already in use on this machine; choose another with --port (or edit HT_PORT in .env)."
  fi
  [ -z "$TZ_NAME" ] && ask TZ_NAME "Time zone" "$(detect_tz)"
  [ -z "$AI_URL" ] && ask AI_URL "Local AI endpoint (OpenAI-compatible; Enter to keep the default)" "http://host.docker.internal:1234/v1"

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

if [ -n "$(env_value HT_IMAGE)" ]; then
  say "Pulling $(env_value HT_IMAGE)"
  docker compose pull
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
  echo "  Open http://$([ "$bind" = 127.0.0.1 ] && echo localhost || echo '<this machine>'):$port"
fi
echo "  First visit: create your account — the first one becomes the administrator."

# Settings → Updates: a small service on this machine checks for new versions
# once a day and installs one when an administrator presses "Update now"
# (scripts/updater.sh; docs/UPGRADING.md). Nothing is installed without that.
if [ "$UPDATER" != no ]; then
  ask UPDATER "Turn on updates from Settings (checks daily, installs only when you click)? (yes/no)" "yes"
fi
case "$UPDATER" in
  y|Y|yes|YES|Yes)
    bash scripts/updater.sh install || warn "the updater could not be turned on; updates still work with ./update.sh." ;;
  *) echo "  Updates: ./update.sh (or turn on updates from Settings: scripts/updater.sh install)" ;;
esac
echo "  Guide: docs/INSTALL.md"
}

main "$@"
