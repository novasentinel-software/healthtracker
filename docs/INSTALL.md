# Installing Health Tracker

Health Tracker runs as one Docker container on a machine in your home — a
Mac mini, a NAS, a small Linux server. Your data never leaves that machine.

```sh
git clone https://github.com/novasentinel-software/healthtracker.git health-tracker
cd health-tracker
./install.sh
```

That repository is the installer package: the scripts and these guides,
no source. `install.sh` downloads the published image of that release and
checks its signature before starting it. (Maintainers with access to the
source repository can install from a checkout of it instead, which builds
the image on the machine.)

That is the whole installation. The rest of this page explains the choices
`install.sh` asks about, how to put the app behind HTTPS, and where things
live. Updating later is one click in **Settings → Updates**, or `./update.sh`
— see [UPGRADING.md](UPGRADING.md).

## Requirements

| | Minimum | Notes |
| --- | --- | --- |
| Docker | Engine 24+, Compose v2 | Docker Desktop, OrbStack, or Docker on Linux. `docker compose` (with a space). |
| CPU | 64-bit ARM or x86 | Apple Silicon, Raspberry Pi 5, Intel/AMD. |
| Memory | 1 GB for the container | ~130 MB idle; ~0.5 GB while importing a large Apple Health export. |
| Disk | 1.5 GB + data | Image ~0.5 GB. Data ~1 GB per million health records (a full multi-year Apple Health history is ~2 GB), plus room for one more copy of it during an upgrade. |
| Optional | An AI | For reading lab reports and the assistant: a server of your own (LM Studio, Ollama), a provider with your key, or Apple's model on a Mac. The app works without any. |

## What install.sh does

1. Checks Docker is installed and running.
2. Creates `.env` from `.env.example` with **freshly generated secrets**
   (`MASTER_ENCRYPTION_KEY`, `SESSION_SECRET`, `BACKUP_PASSPHRASE`), readable
   only by you (mode 600). If `.env` already exists it is left untouched —
   re-running the installer can never replace the key of an installation.
3. Pulls the published image named in `.env` (`HT_IMAGE`) and checks its
   signature — made by the release workflow, exactly as every update is
   checked ([UPGRADING.md](UPGRADING.md#image-signatures)); an unsigned or
   tampered image is removed and nothing starts. From a source checkout
   (no `HT_IMAGE`) it builds the image instead. Then it starts it and waits
   until it reports healthy.
4. Offers to turn on **updates from Settings** (`scripts/updater.sh install`;
   `--no-updater` skips it): a small service on this machine that looks for
   a new version once a day and installs one when an administrator presses
   *Update now* — see [UPGRADING.md](UPGRADING.md#updates-from-settings).

> **Back up `.env` now** — to a password manager or another safe place.
> The encryption key and the backup passphrase cannot be recovered: without
> them neither the data nor the backups can be read. The app refuses to start
> with a key other than the one its database was created with, so a lost key
> cannot silently turn into unreadable data either.

Non-interactive (e.g. from a provisioning script):

```sh
./install.sh --yes --mode proxy --proxy-remote --port 3000 --tz Europe/Lisbon
./install.sh --help
```

## Choosing how it is reached

| Mode | When | What it sets |
| --- | --- | --- |
| `local` | Used **only in this computer's browser**. | Listens on `127.0.0.1`: nothing else on the network reaches it. |
| `iphone` | This computer's browser, **and the iPhone app at home**. | Listens on the LAN, but gives the network the sync and nothing else (`HT_LAN_SYNC_ONLY`): sign-in, pages and records answer only on this computer. The sync is encrypted with the household's key, so it needs no HTTPS. Sets `HT_SYNC_URL`, the address in the pairing code. |
| `proxy` + `here` | A reverse proxy (Nginx Proxy Manager, Caddy, Traefik) on the **same** machine terminates HTTPS. | Listens on `127.0.0.1` only; secure cookies; trusts the proxy's `X-Forwarded-For`. |
| `proxy` + `remote` | The reverse proxy is **another** machine on the LAN. | Same, but listens on the LAN so the proxy can reach it. |
| `lan` | Trying it out over plain HTTP. | Listens on the LAN, non-secure cookies, no automatic iPhone sync restriction. Not for real data: logins travel unencrypted. |

Using it in the browser of **another** device needs HTTPS (`proxy`): over plain
HTTP, passwords would cross the network in clear text. The iPhone app does
not need it.

**Only the iPhone app, no computer:** nothing on this page is needed. The app
keeps everything on the phone, and can join a computer later (below).

### Changing it later

Nothing is installed again, and no data is lost:

| From | To | How |
| --- | --- | --- |
| Computer only | + iPhone | `./install.sh --change-mode --mode iphone`, then **Settings → Administration → Household devices → Make a pairing code**, and scan it in the app. Behind HTTPS already: only the pairing. |
| iPhone only | + computer | Install in `iphone` mode, create the account, and scan the pairing code in the app (**Settings → Household**). The phone's records go to the computer, if it has no patients yet; when both have some, the app refuses rather than mix two families' records. |
| Both | Computer only | Remove the phone in *Household devices*, then `--change-mode --mode local`. |
| Both | iPhone only | **Leave the household** in the app: it keeps its copy. The samples of heart rate, steps and sleep are only on the computer; the phone has the daily figures. |
| Any | Browsers on other devices | `./install.sh --change-mode --mode proxy`, and a reverse proxy (below). |

`--change-mode` rewrites only the lines of `.env` about access, keeps them as
they were in `.env.before-change-<date>`, and restarts the app on the same
image.

## Reverse proxy

Point the proxy at `http://<this machine>:<HT_PORT>` (default 3000). Three
settings are required, or large Apple Health imports fail:

```nginx
# The export.xml import uploads the file as one request — a real one is
# ~750 MB. nginx's default limit is 1 MB.
client_max_body_size 2g;
# Stream the upload to the app instead of buffering it on the proxy's disk.
proxy_request_buffering off;
# The upload itself can take minutes.
proxy_read_timeout 1800s;
proxy_send_timeout 1800s;
```

**Nginx Proxy Manager:** add a Proxy Host with scheme `http`, the machine's
address and port, *Block Common Exploits* on, an SSL certificate with *Force
SSL* and *HTTP/2*, and the block above in the *Advanced* tab. WebSockets are
not needed.

**Caddy:**

```caddy
health.example.org {
  request_body { max_size 2GB }
  reverse_proxy 127.0.0.1:3000 {
    flush_interval -1
    transport http { read_timeout 30m write_timeout 30m }
  }
}
```

The app reads the client address from the **last** `X-Forwarded-For` entry —
the one your proxy appended — so a client cannot pretend to be on the LAN by
sending the header itself.

## First account

Open the address. A new installation has no accounts and no default
password: it shows **Welcome to Health Tracker**, and the first account you
create becomes the **administrator** — with a password, or with Google if it
is configured (below). Everyone else (the other parent, a
grandparent) creates their own account from **Create account** on the sign-in
page, or an administrator creates one for them under **Admin**. Children are
not accounts: they are patients inside a parent's account, shared with the
other parent from **Clinical Profile → Sharing**.

Accounts are for adults (18+). Creating one means accepting the Terms of Use
(`/terms`). The privacy notice (`/privacy`) explains that the data stays on
the installation and that Novasentinel never receives it; there is nothing to
consent to.

## Email (optional)

With an SMTP server configured, new accounts receive a confirmation link and
must open it before using the app. Without one, nothing is sent and nothing is
asked. Any SMTP server works — for a family, your own Gmail with an
[app password](https://myaccount.google.com/apppasswords) is enough:

```
SMTP_URL=smtps://you@gmail.com:the-app-password@smtp.gmail.com:465
MAIL_FROM="Health Tracker <you@gmail.com>"
# Required with SMTP_URL: how the browser reaches the app. The links in the
# emails point here.
APP_URL=https://health.example.org
```

The emails never contain health data. Accounts created before mail was set up
are asked to confirm their address the next time they sign in.

Mail also turns on **"Forgot your password?"** on the sign-in page: a
single-use link, valid for an hour, sent only to an address the account has
confirmed. Without mail, an administrator resets passwords (Administration).

## Continue with Google (optional)

The button appears once both variables below are set. They come from an OAuth
client in **your own** Google Cloud project (free):

1. <https://console.cloud.google.com/> → create a project (e.g. "Health
   Tracker").
2. **APIs & Services → OAuth consent screen**: user type **External**, app name,
   your email; scopes: the default `openid`, `email`, `profile` only. While the
   app is in *Testing*, add the family's Google addresses as test users (or
   publish it — these basic scopes need no Google review).
3. **APIs & Services → Credentials → Create credentials → OAuth client ID**,
   type **Web application**. Under *Authorised redirect URIs* add the address
   people use followed by `/api/auth/google/callback`, e.g.
   `http://localhost:3000/api/auth/google/callback` or
   `https://health.example.org/api/auth/google/callback`.
4. Put the client ID and secret in `.env` and restart (`docker compose up -d`):

```
GOOGLE_CLIENT_ID=1234567890-abc.apps.googleusercontent.com
GOOGLE_CLIENT_SECRET=GOCSPX-...
# Only if the redirect URI must differ from the address in the browser:
# GOOGLE_REDIRECT_URI=https://health.example.org/api/auth/google/callback
```

The app sends Google the address the browser used (`http://localhost:3100`
when Docker maps port 3100), or what the reverse proxy reports with
`TRUST_PROXY=true` — register exactly that. Google accepts only
`http://localhost…` or an **https** address on a public
domain as redirect: on a bare LAN address such as `http://192.168.1.10:3000`
it refuses the sign-in. Use the reverse proxy above (or Tailscale's https
names) to offer Google to the rest of the household. A Google sign-in joins
an existing account only if that account's email was confirmed; otherwise the
person is asked to sign in with the password instead.

**Accounts that existed before (a username, no email — like the first admin of
an installation made before 0.2.0):** sign in as usual, then **Settings →
Sign-in methods → Connect Google**. From then on "Continue with Google" opens
that same account, with its patients. Signing in with Google *before*
connecting it would create a separate, empty account.

## AI (optional)

On the first visit the administrator is asked which AI to use. Nothing is
chosen beforehand, nothing is sent to any model until they answer, and the
answer can be changed at any time in **Settings → Integrations → Artificial
intelligence** (in the iPhone app, **Settings → AI**), in any direction:

| Choice | What it means |
| --- | --- |
| **My own AI server** | LM Studio, Ollama or any OpenAI-compatible server, on this computer or at home. The data stays home. |
| **An online provider, with my key** | OpenAI, Anthropic, Google, Mistral, OpenRouter or another. You pay the provider, and the health data sent to it leaves home, under its rules; the app asks for a yes first and says so while it is in use. |
| **Apple Intelligence** | On the iPhone, the model in iOS; nothing to install, works offline. On a Mac with macOS 27, see below. |
| **No AI** | The assistant and everything that needs a model is hidden; documents are kept and filled in by hand. |

A computer and an iPhone each have their own choice.

### Apple's model on a Mac

The app runs in a container, which cannot reach the model itself, so macOS's
own `fm serve` answers for it, on this Mac only (`127.0.0.1:1976`):

1. Turn on Apple Intelligence in System Settings.
2. Read and accept Apple's terms for the command: `sudo fm license`.
3. `./install.sh --apple-ai on` (starts it at every login; `off` removes it, `status` checks it).
4. In the app, choose **Apple Intelligence on this Mac**.

It is a small model: good for short questions and simple documents, and it
can still word an answer badly over correct figures. For long or scanned lab
reports use a larger one.

### A server of your own

Lab-report reading (PDFs, scans, photos), the assistant and the dashboard
insight use any OpenAI-compatible server, reached by the **server** only —
the browser never talks to it.

| Where the AI server runs | `LOCAL_AI_URL` | `LOCAL_AI_KEY` |
| --- | --- | --- |
| Same machine as the container | `http://host.docker.internal:1234/v1` (LM Studio) or `:11434/v1` (Ollama) | empty |
| Another machine, behind an authenticated proxy | `https://ai.example.org/v1` | the proxy's token |

Set `LOCAL_AI_MODEL` to a model the server lists (`GET /v1/models`); it must
read images for photos and scanned PDFs (e.g. `google/gemma-4-26b-a4b-qat`).
Behind a gateway that offers profiles of that one model (each with its own
temperature, reasoning and instructions), `LOCAL_AI_MODEL_EXTRACTION` and
`LOCAL_AI_MODEL_ANALYSIS` name the profile for reading documents and for the
dashboard insight; left unset, every call asks for `LOCAL_AI_MODEL`. They are
read from `.env` only. `LOCAL_AI_KEY_BATCH` is the key for the work done at
night (correlations and patterns, docs/PATTERNS.md) — the same server and
model, so a gateway can give that work low priority; left unset, it is
`LOCAL_AI_KEY`.
Never expose an AI server's port on the LAN without authentication — most
have none of their own.

An administrator can replace these three values later in **Settings →
Artificial intelligence**, without touching `.env`: the replacement is kept in
the database, wins over `.env` from then on (updates keep it), and "Restore
.env" removes it. Every user sees the values in use, the key masked. The app
uses that one server and that one model for everything — the assistant, the
overview's insight and reading documents. A hosted provider (OpenAI,
Anthropic, OpenRouter…) can be chosen there too, after a warning that the
family's health data will then leave home; the assistant and the document
upload say so for as long as it is in use.

## Where things live

| What | Inside the container | On the host, by default |
| --- | --- | --- |
| Database, uploaded documents | `/data` | Docker volume `health-tracker_data` |
| Encrypted backups | `/data/backups` | Docker volume `health-tracker_backups` |
| Configuration and secrets | — | `.env` next to `compose.yaml` |

To keep data or backups on a particular disk, set host paths in `.env`
(owned by uid 1000, the app's user) before the first start:

```sh
HT_DATA=/srv/health-tracker/data
HT_BACKUPS=/mnt/nas/health-tracker-backups
```

The image itself holds no data. Removing or replacing it — which is what an
update does — never touches `/data`. Only `docker compose down -v` (with
`-v`) deletes the volumes: never run that unless you mean it.

## Backups and restore

The app writes an encrypted backup (database **and** documents, AES-256-GCM)
every `BACKUP_INTERVAL_HOURS` (default 24), keeping `BACKUP_RETAIN` (default
7). Status, *Back up now* and downloads are under **Admin → Backups**. The
files are useless without `BACKUP_PASSPHRASE`, so they are safe on a NAS or a
cloud drive. Point `HT_BACKUPS` at another disk so they survive this one. If
the backups start to fail (a full disk, a drive that is not there),
administrators see it on every page and are notified.

Restoring (the restore tool is plain Node and ships in the image, so it works
even when the app does not start):

```sh
docker compose stop app
docker compose run --rm --no-deps --entrypoint sh app -c '
  node scripts/restore-backup.mjs /data/backups/health-tracker-YYYYMMDD-HHMMSS.htbak /tmp/restore &&
  cp /tmp/restore/db/health.db /data/db/health.db &&
  rm -f /data/db/health.db-wal /data/db/health.db-shm &&
  cp -a /tmp/restore/storage/uploads/. /data/storage/uploads/'
docker compose start app
```

A backup from an older version is brought up to date on start, like any
upgrade. It must be restored with the installation's original
`MASTER_ENCRYPTION_KEY`.

If this installation syncs with another (below), leave `/data/sync-epoch`
where it is: it is how the app notices that its database went back in time,
and both devices then catch up in full on their own.

## Two devices in one household

A second installation — another computer at home — can hold a full copy of
the records and stay in step with this one (Settings → Household devices;
how it works: [SYNC.md](SYNC.md)). This installation is the *meeting point*:
the other one calls it every five minutes, so it must reach this one's
address on the home network — the host's name or IP and the mapped port, e.g.
`http://192.168.1.20:3100`, never `localhost`; the `iphone` mode sets this up. Nothing needs opening to the
internet, and nothing should: if a reverse proxy publishes the app, keep
`/api/sync/*` off it. A second *computer* must not have patients yet
when it joins (an iPhone may, if this one has none); each keeps its own `MASTER_ENCRYPTION_KEY` and backups.

## Keeping it running

`restart: unless-stopped` brings the container back after Docker restarts. On
a Mac used as a server, also: automatic login for the account running Docker
(Docker Desktop and OrbStack only start with a session), sleep disabled
(`sudo pmset -a sleep 0`), and Docker set to start on login.

## Medication reminders

Reminders are delivered through [ntfy](https://ntfy.sh). Run your own ntfy
server on the LAN to keep them in the house, then add a channel in
**Settings → Medication reminders** with its topic URL and press *Test*.
Messages say only that a dose is due unless you allow names per channel.

## Automatic iPhone sync

See [APPLE-HEALTH-SYNC.md](APPLE-HEALTH-SYNC.md).

## Troubleshooting

| Symptom | Cause |
| --- | --- |
| `docker compose logs app` shows `[startup] ERROR: …` | The startup check refused, with the reason and the fix on the next line — e.g. a missing secret, a key that does not match the database, too little disk for an upgrade's safety copy, or a database from a newer version. Nothing was changed. |
| Login does nothing, page reloads | `COOKIE_SECURE=true` but the app is reached over plain HTTP. Use the HTTPS address, or set it to `false` for testing. |
| The iPhone says it cannot reach the computer | The installation is in `local` mode (`./install.sh --change-mode --mode iphone`), the two are on different networks, the computer's firewall blocks the port, or the app was refused the local network (iPhone Settings → Privacy → Local Network). |
| Another device's browser gets *403* | `iphone` mode gives the network only the sync. For browsers elsewhere: `--change-mode --mode proxy`. |
| Import of `export.xml` fails at a few MB | The reverse proxy's body size limit (see above). |
| `health: starting` for a long time after an upgrade | A migration and its safety copy on a large database take a minute or two. |
