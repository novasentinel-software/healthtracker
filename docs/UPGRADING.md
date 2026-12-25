# Upgrading

**Settings → Updates** (administrators): *Check for updates* and *Update
now* — see [Updates from Settings](#updates-from-settings). By hand:

```sh
./update.sh                # the latest release of your branch
./update.sh --to v0.2.0    # a specific release
```

With a published image (`HT_IMAGE` in `.env`), `./update.sh --to 0.2.0`
changes the image's tag in `.env` (that line only) and pulls it; or edit the
tag yourself and run `./update.sh`.

## Updates from Settings

The way a computer updates itself: it looks for a new version once a day,
Settings (and a dot on *Settings* in the menu) says when there is one, with
what is new, and one click installs it. Nothing is ever installed without
that click.

**What *Update now* does**, in order:

1. Refuses while an Apple Health or Zepp import is running (the restart
   would cut it off).
2. Writes a **full encrypted backup** — database and documents — like
   *Back up now* (`/data/backups`). If it fails, nothing else happens.
3. Builds or downloads the new version while the current one keeps running.
   A downloaded image must carry a valid signature from the release
   workflow, or nothing is installed ("Image signatures" below).
4. Replaces the container; the new version migrates the database with its
   own safety copy first (below).
5. Waits for the new version to answer. **If it does not start, the
   previous one is put back by itself**: its code or image, and — if the new
   version had already changed it — the database as it was a moment before.
   Settings then says so, with the log.

The app is unavailable for about a minute (5–15 minutes when this computer
builds the image from the source, as a git checkout does). The page follows
the update and reloads itself on the new version.

**Turning it on.** The app lives in a container, and a container cannot
replace itself. A small service on the same computer does it — the
*updater*, `scripts/updater.sh` — as the person who installed the app,
doing exactly what `./update.sh` does. `install.sh` offers to turn it on;
for an existing installation, once, in its folder:

```sh
scripts/updater.sh install     # also: status, check, uninstall
```

It runs as a launchd agent on macOS (from login, like Docker Desktop) and a
systemd service on Linux. Its log is `.updater/updater.log`. How often it
looks is `HT_UPDATE_CHECK_HOURS` in `.env` (default 24; 0 = only when asked).
Without it, Settings shows the version and says to use `./update.sh`.

**Published images.** An installation made from the installer package
(docs/DISTRIBUTION.md, "Releasing") runs `HT_IMAGE` from the registry and
has no git checkout. The updater lists the image's tags (anonymously; if the
registry refuses, with this computer's `docker login` — how a private
package, such as GHCR's until 0.5.0, is read), reads the notes
from the installer repository's `CHANGELOG.md` (`HT_CHANGELOG_URL` in
`.env` to point elsewhere, empty to go without), and installs exactly as
above. After a good update, `update.sh` copies the installation's own files
(`install.sh`, `update.sh`, `compose.yaml`, `.env.example`,
`scripts/updater.sh`, `CHANGELOG.md`) out of the new image — never `.env`,
never data, and never in a source checkout.

### Image signatures

On a published image, `update.sh` checks the new image's **signature** after
downloading it and before it replaces the running one (2026-12-12), and
`install.sh` checks the first one the same way before starting it
(2026-12-15). Every
release is signed by the release workflow with Sigstore's cosign, keyless
(docs/DISTRIBUTION.md, "Image signatures"); the check accepts only a
signature made by `novasentinel-software/health-tracker`'s `release.yml`
for that version's own tag (`v0.4.3` for `:0.4.3`; any release tag for
`:latest`). It checks the digest this computer just downloaded — the image
that would run — so an image pushed to the registry by anyone else, or
another version relabelled with this tag, is never installed.

If the signature is missing or wrong, **nothing changes**: the running
version stays, `.env` stays, the downloaded image is removed (for `:latest`,
the tag is put back on the running image so no later restart picks it up),
and Settings says the new version has no valid signature. That is either a
tampered image or a release that failed to sign: wait for a fixed release,
or tell the maintainer.

cosign runs from its own image, pinned by digest, in a container with no
privileges and a read-only filesystem — nothing is installed on the
computer. It needs the network: the registry, and Sigstore's public trust
root. While the GHCR package is private (until 0.5.0) it uses a copy of this
computer's registry login, in a temporary file only it reads, removed
afterwards.

`HT_VERIFY_IMAGE=off` in `.env` skips the check, with a warning in the log.
Only for an image you built and published yourself; never to get past a
failed check on an official release. Releases before 0.4.2 were not signed:
going back to one by hand (`./update.sh --to 0.4.1`) needs that setting.

**Updated from outside the app.** Where the installation gets new versions
another way — an image built on another computer and sent to this one, as
the maintainer's home install on the Mac mini does (B-129) — set
`HT_UPDATES=external` in its environment. Settings then shows the running
version and says it is updated outside the app, with no buttons, and the
files a former updater left in `<data>/updates/` are not read: without the
setting, an install moved to another computer with its data would report
its old updater as offline forever.

**Which version is offered:** the newest release later than the installed
one. An installation on a pre-release (`0.4.1-rc.11`) is offered newer
pre-releases and releases; one on a release is offered releases only. A step
that may need something from you (another major version, or before 1.0
another minor one) is marked, so the notes are read first.

**Why it is built this way** (decided 2026-10-26):

- *A service on the host, not a container with the Docker socket.* One-click
  updaters for Docker apps (Watchtower, Portainer and the like) usually mount
  `/var/run/docker.sock` into a container, which is root on the host for
  anything that gets into it. Here no container gets more than it had: the
  app and the updater talk only through files in the data volume's
  `updates/` folder, read and written with `docker compose exec`. The worst
  a compromised app can do is ask for an official release the updater found
  itself and that is newer than the running one — it re-checks both.
- *The same path as by hand.* The updater runs `./update.sh`, so the
  guarantees on this page are the same for a click and for a terminal, and
  there is one place to fix.
- *The app never phones home.* The check is made by the updater on the
  host (`git fetch` of the installation's own repository, or the image
  registry's tag list), not by the app: the app has no telemetry and makes no
  request of its own about updates.
- *A daily check*, as macOS and Sparkle do by default; a check costs one
  small request.

The macOS app (planned, [DISTRIBUTION.md](DISTRIBUTION.md)) will update
through Sparkle, with the same rule: replace the app, keep the data.

## What is preserved, and why

An update replaces **the application only**. Everything that is yours lives
outside the image and is never touched by one:

| Kept | Where |
| --- | --- |
| Records, documents, accounts, settings | the data volume (`/data`) |
| Backups | the backups volume (`/data/backups`) |
| Configuration and secrets | `.env` |

When the new version starts, it brings the database up to date before
serving a single request (`scripts/db-migrate.mjs`):

1. **Checks.** Configuration present; the encryption key is the one this
   database was created with; the database is not from a *newer* version;
   SQLite's integrity check passes. Any failure stops the start with the
   reason in `docker compose logs app` — and nothing is changed.
2. **Safety copy.** If there is anything to migrate, a consistent copy of the
   database is written first (`/data/db/pre-migration-<time>.db`; the two
   newest are kept). If the disk cannot hold it, the update stops before
   touching anything.
3. **Migrations.** Each schema change is a versioned SQL file shipped with the
   release, applied once, in order, inside its own transaction, with
   referential integrity checked before it commits. A migration that fails
   is rolled back completely: the database is exactly as the previous version
   left it.

Migrations only ever move forward and are written to keep existing data: a
release does not drop a column that holds data without first moving that data
somewhere the new version reads.

## Versions

Releases follow [Semantic Versioning](https://semver.org): `MAJOR.MINOR.PATCH`.

- **PATCH** (1.0.**1**) — fixes. No schema changes.
- **MINOR** (1.**1**.0) — features; may add tables or columns. Safe to apply
  directly from any earlier 1.x.
- **MAJOR** (**2**.0.0) — may need something from you; the release notes in
  [CHANGELOG.md](../CHANGELOG.md) say what, before you update.

**Before 1.0** (0.x, the current series) a MINOR release (0.**2**.0) may also
need something from you, and the release notes say so. The data guarantees
above — migrations, safety copy, downgrade refusal — apply to 0.x as well.
**1.0.0 is the public launch**; until then every release, including
pre-releases (`0.3.0-rc.1`), stays in 0.x.

You can skip versions: migrations from every release in between are applied
in order. The installed version is shown in **Settings → Updates** and at
the bottom of Settings.

## Rolling back

**An update that fails is undone by itself.** If the new version does not
start, `./update.sh` (and so *Update now*) puts the previous code or image
back, restores the database from the safety copy the new version took — if
it took one — and starts the previous version again (exit status 3). Only
if that fails too (exit status 4; the previous image is kept as
`<image>:pre-update`) is the procedure below needed.

Downgrading a *working* update is not supported in place: a database
migrated by a newer version is refused by an older one (it would not
understand it). To go back by hand:

```sh
docker compose stop app
# put back the copy taken just before the upgrade
docker compose run --rm --no-deps --entrypoint sh app -c '
  cp /data/db/pre-migration-YYYYMMDD-HHMMSS.db /data/db/health.db &&
  rm -f /data/db/health.db-wal /data/db/health.db-shm'
git checkout v0.1.0          # or set HT_IMAGE back to the old tag
docker compose up -d --build
```

Anything recorded between the upgrade and the rollback is lost, which is why
it is a last resort. A release that only fixes bugs never needs it.

## Before a major upgrade

- Read the release notes.
- **Admin → Backups → Back up now**, and keep the file somewhere off the
  machine.
- Make sure the disk has room for one more copy of the database.
