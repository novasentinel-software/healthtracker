#!/usr/bin/env bash
# Health Tracker — the updater: what makes Settings → Updates work.
#
#   scripts/updater.sh install     start it now and whenever this computer starts
#   scripts/updater.sh uninstall   stop and remove it (update by hand: ./update.sh)
#   scripts/updater.sh status      whether it runs, and what it last found
#   scripts/updater.sh check       look for a new version now
#   scripts/updater.sh run         the service itself (what install starts)
#
# The app runs in a container and cannot replace its own container. This runs
# on the machine, as the person who installed it, and does what they would do
# by hand — ./update.sh — when an administrator presses "Update now". It also
# looks for a new version once a day (HT_UPDATE_CHECK_HOURS in .env; 0 = only
# when asked). Nothing is installed without that click.
#
# It talks to the app through files in the data volume's updates/ folder,
# reached with `docker compose exec` (no port, no password, no Docker socket
# inside any container):
#   agent.json    written here: alive when, how this copy updates, the
#                 releases found and when
#   changelog.md  written here: the newest release's CHANGELOG.md (git)
#   request       written by the app: action=check, or action=update with
#                 version= (and id=, backup=); taken and removed here
#   job.json      the update under way or the last one, and how it ended
#   job.log       that update's output
# A request can do two things: look, or install a release this script found
# itself that is newer than the one running. Whoever can write that file can
# ask for an official update, and nothing else. See docs/UPGRADING.md.
#
# Works with the bash 3.2 macOS ships.

# One function, called on the last line: an update replaces this file (git
# pull) while it runs, and bash must have read all of it first. After an
# update the service starts the new copy (exec, below).
main() {
set -euo pipefail
cd "$(dirname "$0")/.."
ROOT=$(pwd)
SELF="$ROOT/scripts/updater.sh"
STATE="$ROOT/.updater"
LABEL=app.health-tracker.updater
UNIT=health-tracker-updater
VERSION_RE='^(0|[1-9][0-9]*)\.(0|[1-9][0-9]*)\.(0|[1-9][0-9]*)(-[0-9A-Za-z-]+(\.[0-9A-Za-z-]+)*)?$'
ID_RE='^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$'
BACKUP_RE='^health-tracker-[0-9]{8}-[0-9]{6}\.htbak$'

say()  { printf '%s %s\n' "$(date '+%Y-%m-%d %H:%M:%S')" "$*"; }
warn() { printf 'warning: %s\n' "$*" >&2; }
die()  { printf 'error: %s\n' "$*" >&2; exit 1; }
now_iso() { date -u +%Y-%m-%dT%H:%M:%SZ; }
env_value() { [ -f .env ] && grep -E "^$1=" .env | tail -1 | cut -d= -f2- || true; }
json_or_null() { if [ -n "$1" ]; then printf '"%s"' "$1"; else printf null; fi; }

# How this copy gets new versions: a published image (HT_IMAGE) or this git
# checkout, built here — the same two ways ./update.sh knows.
mode() {
  if [ -n "$(env_value HT_IMAGE)" ]; then echo image
  elif [ -d .git ]; then echo git
  else echo none
  fi
}

check_hours() {
  local h
  h=$(env_value HT_UPDATE_CHECK_HOURS)
  case "$h" in ''|*[!0-9]*) echo 24 ;; *) echo "$h" ;; esac
}

# ─── Versions ──────────────────────────────────────────────────────────────
# A key that sorts like Semantic Versioning precedence under `LC_ALL=C sort`:
# numbers zero-padded, a release after its own pre-releases ("~" sorts after
# "-"), numeric pre-release parts before alphanumeric ones. The app orders
# them in TypeScript (services/updates.ts); updates.test.ts checks both agree.
verkey() {
  local v=$1 core pre="" key part a b c
  core=${v%%-*}
  [ "$core" = "$v" ] || pre=${v#*-}
  IFS=. read -r a b c <<<"$core"
  key=$(printf '%06d.%06d.%06d' "$((10#$a))" "$((10#$b))" "$((10#$c))")
  if [ -z "$pre" ]; then printf '%s~\n' "$key"; return; fi
  key="$key-"
  local IFS=.
  for part in $pre; do
    case "$part" in
      *[!0-9]*) key="$key$part." ;;
      *) key="$key$(printf '%06d' "$((10#$part))")." ;;
    esac
  done
  printf '%s\n' "$key"
}

# Versions on stdin, oldest first.
sort_versions() {
  local v
  while read -r v; do
    [ -n "$v" ] && printf '%s %s\n' "$(verkey "$v")" "$v"
  done | LC_ALL=C sort | cut -d' ' -f2
}

# newer A B: A is a later version than B.
newer() {
  local ka kb
  ka=$(verkey "$1"); kb=$(verkey "$2")
  [ "$ka" != "$kb" ] && [ "$(printf '%s\n%s\n' "$ka" "$kb" | LC_ALL=C sort | tail -1)" = "$ka" ]
}

# This machine's `docker login` for a registry, as base64 user:secret (the
# form config.json keeps it in), or nothing. From config.json itself or
# Docker's credential helper — the same login `docker compose pull` and
# update.sh's signature check use. Never kept in .env: the app reads .env.
registry_auth() {
  local reg=$1 cfg json helper auth="" out user secret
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
  printf '%s' "$auth"
}

# Release tags of a published image, from its registry (Docker Hub, GHCR or
# any other speaking the registry API). Anonymous first, as `docker pull` of
# a public image; then, if that is refused, with this machine's `docker
# login` — a private package, such as GHCR's until 0.5.0.
registry_versions() {
  local image=$1 name reg path url hdr body status auth realm service scope token login
  name=${image%%@*}
  case "${name##*/}" in *:*) name=${name%:*} ;; esac
  reg=${name%%/*}
  if [ "$reg" != "$name" ] && case "$reg" in *.*|*:*|localhost) true ;; *) false ;; esac; then
    path=${name#*/}
  else
    reg=registry-1.docker.io; path=$name
    case "$path" in */*) ;; *) path=library/$path ;; esac
  fi
  url="https://$reg/v2/$path/tags/list?n=1000"
  hdr=$(mktemp); body=$(mktemp)
  status=$(curl -sS --max-time 30 -D "$hdr" -o "$body" -w '%{http_code}' "$url" 2>/dev/null) || status=000
  if [ "$status" = 401 ]; then
    auth=$(tr -d '\r' < "$hdr" | grep -i '^www-authenticate:' | head -1 || true)
    realm=$(printf '%s' "$auth" | sed -n 's/.*realm="\([^"]*\)".*/\1/p')
    service=$(printf '%s' "$auth" | sed -n 's/.*service="\([^"]*\)".*/\1/p')
    scope=$(printf '%s' "$auth" | sed -n 's/.*scope="\([^"]*\)".*/\1/p')
    token=""
    if [ -n "$realm" ]; then
      token=$(curl -sS --max-time 30 -G "$realm" --data-urlencode "service=$service" --data-urlencode "scope=$scope" 2>/dev/null \
        | tr -d ' \n\r' | sed -n 's/.*"token":"\([^"]*\)".*/\1/p' || true)
    fi
    if [ -n "$token" ]; then
      status=$(curl -sS --max-time 30 -H "Authorization: Bearer $token" -o "$body" -w '%{http_code}' "$url" 2>/dev/null) || status=000
    fi
    if [ "$status" != 200 ] && [ -n "$realm" ] && [ "$reg" != registry-1.docker.io ]; then
      login=$(registry_auth "$reg")
      if [ -n "$login" ]; then
        # The login goes in a header, never on the command line (ps shows it).
        token=$(printf 'header = "Authorization: Basic %s"\n' "$login" \
          | curl -sS --max-time 30 -K - -G "$realm" --data-urlencode "service=$service" --data-urlencode "scope=$scope" 2>/dev/null \
          | tr -d ' \n\r' | sed -n 's/.*"token":"\([^"]*\)".*/\1/p' || true)
        if [ -n "$token" ]; then
          status=$(printf 'header = "Authorization: Bearer %s"\n' "$token" \
            | curl -sS --max-time 30 -K - -o "$body" -w '%{http_code}' "$url" 2>/dev/null) || status=000
        fi
      fi
    fi
  fi
  if [ "$status" != 200 ]; then rm -f "$hdr" "$body"; return 1; fi
  tr -d ' \n\r' < "$body" | sed -n 's/.*"tags":\[\([^]]*\)\].*/\1/p' | tr ',' '\n' | tr -d '"' | grep -E "$VERSION_RE" || true
  rm -f "$hdr" "$body"
}

# ─── The app's data folder ────────────────────────────────────────────────
app_running() { [ -n "$(docker compose ps -q --status running app 2>/dev/null)" ]; }
in_app() { docker compose exec -T app sh -c "$1"; }
running_version() {
  local v
  v=$(docker compose exec -T app node -p "require('./package.json').version" 2>/dev/null | tr -d '\r') || return 1
  printf '%s\n' "$v" | grep -E "$VERSION_RE"
}
# stdin → updates/<name>, replaced in one rename so the app never reads half.
put() {
  in_app "d=\"\$HT_DATA_DIR/updates\"; mkdir -p \"\$d\" && cat > \"\$d/.$1.tmp\" && mv \"\$d/.$1.tmp\" \"\$d/$1\""
}
# Waits up to $1 seconds for the app's request; prints it and removes it.
# Waiting inside the container answers a click within a second and costs one
# `sleep` a second, where polling from here would start a process each time.
take_request() {
  in_app "f=\"\$HT_DATA_DIR/updates/request\"; i=0; while [ ! -e \"\$f\" ] && [ \$i -lt $1 ]; do sleep 1; i=\$((i+1)); done; if [ -e \"\$f\" ]; then cat \"\$f\"; rm -f \"\$f\"; fi"
}
field() { printf '%s\n' "$2" | tr -d '\r' | sed -n "s/^$1=//p" | head -1; }

publish_agent() {
  local versions=""
  [ -s "$STATE/versions" ] && versions=$(sed 's/.*/"&"/' "$STATE/versions" | paste -s -d , -)
  printf '{"schema":1,"mode":"%s","seenAt":"%s","checkedAt":%s,"checkError":%s,"checkEveryHours":%s,"versions":[%s]}\n' \
    "$(mode)" "$(now_iso)" \
    "$(json_or_null "$(cat "$STATE/checked" 2>/dev/null || true)")" \
    "$(json_or_null "$(cat "$STATE/check_error" 2>/dev/null || true)")" \
    "$(check_hours)" "$versions" | put agent.json
}

# ─── Check ─────────────────────────────────────────────────────────────────
# The release notes for an installation on a published image, which has no
# git history to read them from: the CHANGELOG.md the release puts in the
# public installer repository (docs/DISTRIBUTION.md, "Releases").
# HT_CHANGELOG_URL in .env points elsewhere; an empty value turns it off.
DEFAULT_CHANGELOG_URL=https://raw.githubusercontent.com/novasentinel-software/healthtracker/main/CHANGELOG.md
changelog_url() {
  if [ -f .env ] && grep -qE '^HT_CHANGELOG_URL=' .env; then env_value HT_CHANGELOG_URL
  else echo "$DEFAULT_CHANGELOG_URL"
  fi
}

do_check() {
  local list="" err="" latest
  mkdir -p "$STATE"
  case "$(mode)" in
    git)
      if git fetch --tags --quiet 2>"$STATE/check.err"; then
        list=$(git tag -l 'v*' | sed 's/^v//')
      else
        err=unreachable
      fi ;;
    image)
      list=$(registry_versions "$(env_value HT_IMAGE)") || err=unreachable ;;
    *) err=unsupported ;;
  esac
  if [ -z "$err" ]; then
    printf '%s\n' "$list" | grep -E "$VERSION_RE" | sort_versions > "$STATE/versions.tmp" || true
    mv "$STATE/versions.tmp" "$STATE/versions"
    : > "$STATE/changelog.md"
    latest=$(tail -n 1 "$STATE/versions")
    if [ "$(mode)" = git ] && [ -n "$latest" ]; then
      git show "v$latest:CHANGELOG.md" > "$STATE/changelog.full" 2>/dev/null || true
      head -c 262144 "$STATE/changelog.full" > "$STATE/changelog.md" 2>/dev/null || true
      rm -f "$STATE/changelog.full"
    elif [ "$(mode)" = image ] && [ -n "$latest" ] && [ -n "$(changelog_url)" ]; then
      # Notes are a courtesy: without them Settings still offers the version.
      if curl -fsS --max-time 30 -o "$STATE/changelog.full" "$(changelog_url)" 2>/dev/null; then
        head -c 262144 "$STATE/changelog.full" > "$STATE/changelog.md" || true
      fi
      rm -f "$STATE/changelog.full"
    fi
    say "checked: newest release $([ -n "$latest" ] && echo "$latest" || echo none)"
  else
    say "check failed: $err"
  fi
  printf '%s' "$err" > "$STATE/check_error"
  now_iso > "$STATE/checked"
  date +%s > "$STATE/checked_epoch"
  if app_running; then
    put changelog.md < "$STATE/changelog.md" || true
    publish_agent || true
  fi
}

check_due() {
  local hours last
  hours=$(check_hours)
  [ "$hours" -gt 0 ] || return 1
  last=$(cat "$STATE/checked_epoch" 2>/dev/null || echo 0)
  case "$last" in ''|*[!0-9]*) last=0 ;; esac
  [ $(( $(date +%s) - last )) -ge $(( hours * 3600 )) ]
}

# ─── Update ────────────────────────────────────────────────────────────────
JOB_ID="" JOB_FROM="" JOB_TO="" JOB_BACKUP="" JOB_STARTED=""
job() { # phase outcome [error] [finishedAt]
  printf '{"id":"%s","from":"%s","to":"%s","backup":%s,"phase":"%s","outcome":"%s","error":%s,"startedAt":"%s","finishedAt":%s}\n' \
    "$JOB_ID" "$JOB_FROM" "$JOB_TO" "$(json_or_null "$JOB_BACKUP")" "$1" "$2" \
    "$(json_or_null "${3:-}")" "$JOB_STARTED" "$(json_or_null "${4:-}")" | put job.json
}

# What went wrong, as a code Settings explains in the reader's language.
failure_reason() {
  local log=$1
  if grep -q 'image signature:' "$log"; then echo unverified
  elif grep -q 'an update needs' "$log"; then echo no_space
  elif grep -q 'local changes' "$log"; then echo local_changes
  elif grep -q 'could not fast-forward' "$log"; then echo diverged
  elif grep -q 'did not start' "$log"; then echo did_not_start
  elif grep -q 'Docker is not running' "$log"; then echo docker_down
  else echo update_failed
  fi
}

do_update() {
  local target=$1 log="$STATE/update.log" events="$STATE/events" arg pid phase last="" rc outcome error="" esc
  JOB_ID=$2 JOB_BACKUP=$3 JOB_TO=$target JOB_STARTED=$(now_iso)
  JOB_FROM=$(running_version || echo unknown)

  # Only a release found by our own check, and only forward.
  if [ "$JOB_FROM" = unknown ] || ! grep -qxF "$target" "$STATE/versions" 2>/dev/null || ! newer "$target" "$JOB_FROM"; then
    say "refused an update to $target (installed: $JOB_FROM): not a newer release"
    job failed failed not_offered "$(now_iso)" || true
    return 1
  fi

  say "updating $JOB_FROM → $target"
  : > "$events"
  arg=$target
  [ "$(mode)" = git ] && arg="v$target"
  HT_UPDATE_EVENTS="$events" bash "$ROOT/update.sh" --to "$arg" > "$log" 2>&1 &
  pid=$!
  # Each step as it starts. While the container is being replaced there is
  # nobody to write to; the page says "restarting" by itself then.
  while kill -0 "$pid" 2>/dev/null; do
    phase=$(tail -n 1 "$events" 2>/dev/null || true)
    if [ -n "$phase" ] && [ "$phase" != "$last" ]; then
      job "$phase" running >/dev/null 2>&1 || true
      last=$phase
    fi
    sleep 2
  done
  rc=0
  wait "$pid" || rc=$?
  case $rc in
    0) outcome=succeeded ;;
    3) outcome=rolled_back; error=$(failure_reason "$log") ;;
    4) outcome=failed; error=rollback_failed ;;
    *) outcome=failed; error=$(failure_reason "$log") ;;
  esac
  say "update to $target: $outcome${error:+ ($error)}"

  # The outcome, once there is an app to tell (a few minutes at most).
  esc=$(printf '\033')
  for _ in $(seq 1 60); do
    if app_running && job "$(tail -n 1 "$events" 2>/dev/null || echo "done")" "$outcome" "$error" "$(now_iso)"; then
      sed "s/${esc}\[[0-9;]*m//g" "$log" | tail -n 200 | put job.log || true
      publish_agent || true
      return 0
    fi
    sleep 10
  done
}

# ─── Service ───────────────────────────────────────────────────────────────
run_loop() {
  local req action version id backup
  mkdir -p "$STATE"
  # Its own log, kept short: launchd and systemd append to it forever.
  if [ -f "$STATE/updater.log" ] && [ "$(wc -c < "$STATE/updater.log")" -gt 1048576 ]; then
    tail -n 500 "$STATE/updater.log" > "$STATE/updater.log.tmp" && cat "$STATE/updater.log.tmp" > "$STATE/updater.log"
    rm -f "$STATE/updater.log.tmp"
  fi
  say "watching $ROOT ($(mode)); checking every $(check_hours) h"
  while :; do
    if ! docker info >/dev/null 2>&1 || ! app_running; then sleep 30; continue; fi
    publish_agent >/dev/null 2>&1 || { sleep 30; continue; }
    if check_due; then do_check || true; fi
    req=$(take_request 120 2>/dev/null) || { sleep 10; continue; }
    [ -n "$req" ] || continue
    action=$(field action "$req")
    case "$action" in
      check)
        do_check || true ;;
      update)
        version=$(field version "$req"); id=$(field id "$req"); backup=$(field backup "$req")
        if printf '%s' "$version" | grep -Eq "$VERSION_RE" && printf '%s' "$id" | grep -Eq "$ID_RE" \
          && { [ -z "$backup" ] || printf '%s' "$backup" | grep -Eq "$BACKUP_RE"; }; then
          # An update may have brought a newer copy of this script.
          if do_update "$version" "$id" "$backup"; then exec bash "$SELF" run; fi
        else
          warn "ignored a malformed update request"
        fi ;;
      *) warn "ignored a request it does not understand" ;;
    esac
  done
}

xml_escape() { printf '%s' "$1" | sed -e 's/&/\&amp;/g' -e 's/</\&lt;/g' -e 's/>/\&gt;/g'; }

install_service() {
  [ -f .env ] || die "no .env here — install Health Tracker first (./install.sh)."
  [ "$(mode)" != none ] || die "this copy is neither a git checkout nor set to a published image (HT_IMAGE)."
  docker info >/dev/null 2>&1 || die "Docker is not running (or this user cannot use it)."
  command -v curl >/dev/null 2>&1 || [ "$(mode)" = git ] || die "curl is needed to look up new images."
  mkdir -p "$STATE"
  case "$(uname -s)" in
    Darwin)
      local plist="$HOME/Library/LaunchAgents/$LABEL.plist" domain
      domain="gui/$(id -u)"
      mkdir -p "$(dirname "$plist")"
      # A launchd agent of this user: it starts at login, as Docker Desktop
      # does, and launchd restarts it if it ever stops.
      cat > "$plist" <<EOF
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>Label</key><string>$LABEL</string>
  <key>ProgramArguments</key>
  <array><string>/bin/bash</string><string>$(xml_escape "$SELF")</string><string>run</string></array>
  <key>WorkingDirectory</key><string>$(xml_escape "$ROOT")</string>
  <key>EnvironmentVariables</key>
  <dict><key>PATH</key><string>$(xml_escape "$PATH")</string></dict>
  <key>RunAtLoad</key><true/>
  <key>KeepAlive</key><true/>
  <key>ThrottleInterval</key><integer>30</integer>
  <key>ProcessType</key><string>Background</string>
  <key>StandardOutPath</key><string>$(xml_escape "$STATE/updater.log")</string>
  <key>StandardErrorPath</key><string>$(xml_escape "$STATE/updater.log")</string>
</dict>
</plist>
EOF
      launchctl bootout "$domain/$LABEL" >/dev/null 2>&1 || true
      launchctl bootstrap "$domain" "$plist" || die "launchctl could not start $plist."
      ;;
    Linux)
      command -v systemctl >/dev/null 2>&1 || die "systemd is needed to run the updater as a service; or start '$SELF run' with your own supervisor."
      local unit_dir scope=--user
      if [ "$(id -u)" = 0 ]; then unit_dir=/etc/systemd/system; scope=""; else unit_dir="$HOME/.config/systemd/user"; fi
      mkdir -p "$unit_dir"
      cat > "$unit_dir/$UNIT.service" <<EOF
[Unit]
Description=Health Tracker updater (Settings → Updates)
After=network-online.target docker.service

[Service]
ExecStart=/bin/bash "$SELF" run
WorkingDirectory=$ROOT
Environment="PATH=$PATH"
Restart=always
RestartSec=30

[Install]
WantedBy=$([ "$(id -u)" = 0 ] && echo multi-user.target || echo default.target)
EOF
      # $scope unquoted on purpose: empty for root's system service.
      systemctl $scope daemon-reload
      systemctl $scope enable --now "$UNIT.service" >/dev/null
      # A user's services stop at logout unless it "lingers"; a server is
      # rarely logged in to.
      if [ "$(id -u)" != 0 ]; then
        loginctl enable-linger "$(id -un)" 2>/dev/null \
          || warn "could not keep the updater running after logout: run 'sudo loginctl enable-linger $(id -un)'."
      fi
      ;;
    *) die "the updater runs on macOS and Linux. Elsewhere, update with ./update.sh." ;;
  esac
  printf 'The updater is running. Settings → Updates now checks and installs new versions.\n'
  printf 'Its log: %s\n' "$STATE/updater.log"
}

uninstall_service() {
  case "$(uname -s)" in
    Darwin)
      launchctl bootout "gui/$(id -u)/$LABEL" >/dev/null 2>&1 || true
      rm -f "$HOME/Library/LaunchAgents/$LABEL.plist" ;;
    Linux)
      if [ "$(id -u)" = 0 ]; then
        systemctl disable --now "$UNIT.service" >/dev/null 2>&1 || true
        rm -f "/etc/systemd/system/$UNIT.service"; systemctl daemon-reload || true
      else
        systemctl --user disable --now "$UNIT.service" >/dev/null 2>&1 || true
        rm -f "$HOME/.config/systemd/user/$UNIT.service"; systemctl --user daemon-reload || true
      fi ;;
  esac
  # Settings stops offering the button.
  if app_running; then in_app 'rm -f "$HT_DATA_DIR/updates/agent.json"' || true; fi
  printf 'The updater is removed. Updates: ./update.sh\n'
}

show_status() {
  local running=no latest current
  case "$(uname -s)" in
    Darwin) launchctl print "gui/$(id -u)/$LABEL" >/dev/null 2>&1 && running=yes ;;
    Linux)
      if [ "$(id -u)" = 0 ]; then systemctl is-active --quiet "$UNIT.service" && running=yes
      else systemctl --user is-active --quiet "$UNIT.service" && running=yes; fi ;;
  esac
  latest=$(tail -n 1 "$STATE/versions" 2>/dev/null || true)
  current=$(running_version 2>/dev/null || echo "not running")
  printf 'Updater service: %s\nInstalls by:     %s\nInstalled:       %s\nNewest release:  %s\nLast check:      %s%s\n' \
    "$running" "$(mode)" "$current" "${latest:-unknown}" "$(cat "$STATE/checked" 2>/dev/null || echo never)" \
    "$( [ -s "$STATE/check_error" ] && echo " ($(cat "$STATE/check_error"))" || true)"
}

case "${1:-}" in
  install) install_service ;;
  uninstall) uninstall_service ;;
  status) show_status ;;
  check) do_check; show_status ;;
  run) run_loop ;;
  sort-versions) sort_versions ;;   # for the tests
  -h|--help|'') sed -n '2,8p' "$0" ;;
  *) echo "Unknown command: $1" >&2; sed -n '2,8p' "$0" >&2; exit 2 ;;
esac
}

main "$@"
