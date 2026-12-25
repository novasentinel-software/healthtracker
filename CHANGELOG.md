# Changelog

All notable changes. Versions follow [Semantic Versioning](https://semver.org);
upgrading is described in [docs/UPGRADING.md](docs/UPGRADING.md).

## [0.4.3] — 2026-12-25

### Changes
- **You choose the AI when setting up, or none.** Your own server, an online
  provider with your key, Apple's model (on the iPhone, or on a Mac with
  macOS 27: `./install.sh --apple-ai on`), or no AI. Nothing is chosen
  beforehand and nothing is sent to any model until you answer. Settings
  changes it later in any direction; without AI, what needs it is hidden and
  documents are filled in by hand. Existing installations are not asked and
  stay as they are.
- **Three ways to install, and changing between them.** `install.sh` offers
  this computer only, this computer with the iPhone app, or HTTPS through a
  reverse proxy. `./install.sh --change-mode` switches later with the same
  data. In the iPhone mode the home network reaches the encrypted sync and
  nothing else.
- **An iPhone used on its own can join a computer later** and bring its
  records, when the computer has no patients yet.
- **The pairing code is also shown as a QR code**, with this computer's
  address already filled in.
- **An iPhone app** (`apps/ios`; not published yet). It works on its own,
  with everything encrypted on the phone and no account, or joins the
  family's installation with a code and syncs both ways. It has the five
  sections of the web app: doses and reminders, history and documents (read
  with the camera and Apple's on-device model, without a network), charts,
  Apple Health, the clinical profile and the emergency card, vaccines,
  growth, cycle, asthma, visit preparation, PDF reports, encrypted backups,
  widgets, Siri and Shortcuts, Face ID. In a household it also sends the
  computer Apple Health's steps, heart rate and sleep, reading by reading:
  with the app, the Apple Health Shortcut is no longer needed. Its screens
  are the web app's own, as a phone's browser shows them, and always dark.
- **Apple Health: choose the zip the iPhone makes, as it is.** The person
  had to open it and pick `export.xml` out of a folder that also holds
  `export_cda.xml`. The app now finds the export inside the zip — whatever
  the iPhone's language named it — and reads it without unpacking it to the
  disk. The upload is a fraction of the size, too. The `export.xml` on its
  own still works, and a zip that is damaged, incomplete or something else
  is refused with words that say what to do.
- **No consent to processing health data, and a privacy notice that says
  why.** Signing up asked for explicit consent (GDPR art. 9) as if someone
  processed the data, but Novasentinel receives nothing: the app runs on the
  family's own equipment, with no telemetry, and the licence is checked
  offline. Accepting the Terms of Use is now the only box; "Privacy" (no
  longer a "Privacy Policy" to accept) explains that the data stays home,
  lists the only ways anything leaves the installation, and that a family's
  own use is outside the GDPR. Every account is asked once to accept the
  updated terms.

### Fixes
- **The key of one AI provider is no longer sent to another server** when
  only the address was changed.
- **A limit printed alone ("< 190") is no longer read as both ends of the
  range.** A smaller model gave 190 as the lowest and the highest, so every
  other value was marked. The sign in the document now says which end it is;
  when it does not say, no range is kept.
- **A reminder is no longer lost to a network that dropped for a minute.**
  Each dose is announced once, and a phone's notification service that did
  not answer just then was never tried again: nobody was told of that dose.
  It is now tried again for up to six hours, and only while the dose has
  not been logged. The same goes for low stock, vaccines and screenings,
  and the monthly summary.
- **Backups that stop working are no longer silent.** A full disk or an
  unplugged drive left one line in the server's log. Administrators now see
  it on every page, with the reason and the date of the last backup, and
  after three failed hourly attempts get a notification.
- **Every error is explained in the reader's language.** About thirty of
  the server's errors had no translation: an English reader got a generic
  message where a Portuguese one read the reason.
- **An Apple Health file cut short is no longer called a finished import.**
  A copy that stopped half-way read well up to the cut, and the readings
  after it were missing with nothing to say so. The import now ends by
  saying the file is incomplete, keeps what it held, and importing the whole
  file adds the rest.
- **Importing from Apple Health writes far less to the disk.** A large
  `export.xml` wrote over 20 times what it kept, wearing the SSD for
  nothing. A 2.1-million-reading import now writes 13 GB instead of 34, and
  takes about 40% less time.
- **"Back" on the Terms and Privacy pages works in Safari.** Opened from
  the sign-up form in a tab of its own, the button did nothing in Safari or
  in the app added to the Dock or Home Screen. It now always leaves the
  page: back to where it came from, or to the app.
- **Checking for updates works with a private image.** The updater asked
  the registry for the list of versions without signing in, so with the
  image still private (until 0.5.0) Settings could never find one. When the
  registry refuses, it now signs in with the computer's `docker login`, as
  the download itself already did.
- **An update no longer fails on an installation with services of its own.**
  It downloaded every image in the compose file, so a service added beside
  the app with a locally built image (a firewall, say) stopped it at "pull
  access denied"; it now downloads only the app's.
- **A new installation gets the version it was published with.** The
  installer package for 0.4.2 kept 0.4.1's `release.env` (a copy compared
  files by size and time, and the two were alike), so installing from it
  installed 0.4.1, to be updated straight away.
- **The update page no longer waits forever after an update that brings new
  terms.** It reloads once the new version answers, but a version with new
  Terms of Use refused it everything until they were accepted, so the page
  stayed on "restarting" although the update had succeeded. The update's
  status is now readable before accepting (administrators only), and the
  page also reloads when the new version asks for sign-in or the terms. The
  update from 0.4.2 benefits too: it is the new version that answers.
- **The installation guide pointed at the private source repository.**
  `docs/INSTALL.md`, which ships with the installer, said to clone
  `health-tracker`, which nobody outside can; it is `healthtracker`.

### Security
- **The first installation checks the image's signature, as every update
  does.** `install.sh` started whatever the registry served under the
  release's tag; it now verifies the cosign signature of the release
  workflow first, and starts nothing (and keeps no image) when it is missing
  or wrong. `HT_VERIFY_IMAGE=off` skips it, for an image built by hand.

### Installation
- **An update checks the disk before downloading** (2 GB free on Docker's
  disk), as it already did before building: a download on a nearly full
  disk could stop half-way or leave the new version without room for the
  database's safety copy.
- **Updates also refresh the guides and `release.env`** of an installation
  from the installer package, which kept the ones it was first installed
  with.
- **A release battery** (`release-test/`, docs/DISTRIBUTION.md): a new
  installation and an update from the previous release, the way a customer
  makes them, run before every release.

## [0.4.2] — 2026-12-14

### Security
- **Hono 4.13.24 and Next.js 16.5.1.** Hono's router could skip middleware
  registered for every path on some paths (GHSA-h7mg-cq63-vhpq) — the way
  the app's sign-in check is attached — and Next.js fixes several cache
  and image-optimisation advisories. `npm audit` reports none left.
- **Every published image is signed, and installations check it before
  installing.** The release workflow signs each image with Sigstore's
  cosign; an update (from Settings or `./update.sh`) installs a downloaded
  image only if its signature was made by the release workflow for that
  version, and otherwise changes nothing and says why. Details:
  docs/UPGRADING.md, "Image signatures". Starts with the update *from*
  0.4.2: the update to 0.4.2 still runs 0.4.1's scripts.

### Licence
- **A licence key is personal.** It carries the buyer's email beside the
  name, and Settings shows both with a line saying the licence may not be
  shared. Neither appears on exports or PDFs, which go to doctors.
- **A key can be revoked.** A revoked key counts as no key: the rest of the
  trial, then read-only — never in the way of a person's own data — and
  entering one is refused.
- **The Terms of Use have a section on the licence** (7, "The licence"):
  one installation, one household, personal, not to be shared, transferred,
  resold or published. Every account is asked to accept the Terms again
  after the update.
- **About Health Tracker** — from the sign-in screen and the foot of
  Settings: the version, who makes the app (Novasentinel Software,
  info@novasentinel.pt), the copyright, the licence in short, and the notices
  of the open-source software it is built with. The Terms and the Privacy
  Policy now say who makes the app, and that it receives none of your data.

### Fixes
- **Deleting a patient no longer freezes the app.** A patient with years of
  Apple Health readings has millions of them, and deleting them all at once
  left the app unresponsive for minutes, for everyone in the house. They
  now go in small batches, and the app keeps answering in between.
- **Leaving the import page and coming back no longer cuts the upload.**
  The History's "Import" button reloaded the page, and the browser aborted
  the file being sent ("Falha no upload: aborted"). The app's links no
  longer reload the page, and while a file is still being sent, reloading
  or closing the tab asks first.
- **A tetanus booster given off the usual ages is no longer shown overdue.**
  The next tetanus and diphtheria (Td) dose is now counted from the last
  one and the age it was given at, as the DGS's Livro Azul sets out
  (cap. "Tétano", Quadro n.º 6): 15 years later for a dose at 10–17, 20
  years for 18–44, at 65 for 45–55, and 10 years from 56. Before, a dose at
  20 made the app ask for the 25-year one — overdue for years — while the
  SNS 24 record put the next dose 20 years later.
- **Coming of age names the person.** The card showed "{patient}" where the
  name went after its first mention, and the question on accepting a record
  did the same; its field is now the app's own, as tall as the button
  beside it.
- **Your own record is no longer offered to hand over at 18.** Tick "This
  record is about me" on the profile — or "This is my own record" on the
  card — and the coming-of-age card goes away; a record received at 18 is
  marked so on its own.
- **History: the active patient's badge lines up with the buttons beside
  it**, at the same height.
- **Every page uses the same width.** Settings, Import health data and the
  dose calculator kept a narrow column of their own on a wide screen; they
  now fill the page like the rest, and Settings lays its cards out side by
  side. The report, visit preparation and emergency card stay page-width,
  since they are made to be printed.

## [0.4.1] — 2026-12-11

Release candidates: 0.4.1-rc.1, 0.4.1-rc.2, 0.4.1-rc.3 (2026-10-20), 0.4.1-rc.4, 0.4.1-rc.5, 0.4.1-rc.6 (2026-10-21), 0.4.1-rc.7, 0.4.1-rc.8 (2026-10-22), 0.4.1-rc.9, 0.4.1-rc.10 (2026-10-24), 0.4.1-rc.11 (2026-10-25), 0.4.1-rc.12 (2026-10-26), 0.4.1-rc.13 (2026-10-31), 0.4.1-rc.14 (2026-11-01), 0.4.1-rc.15 (2026-11-07), 0.4.1-rc.16 (2026-11-27), 0.4.1-rc.17, 0.4.1-rc.18 (2026-11-28), 0.4.1-rc.19, 0.4.1-rc.20, 0.4.1-rc.21, 0.4.1-rc.22 (2026-11-29), 0.4.1-rc.23, 0.4.1-rc.24, 0.4.1-rc.25, 0.4.1-rc.26 (2026-12-04), 0.4.1-rc.27 (2026-12-05), 0.4.1-rc.28 (2026-12-09), 0.4.1-rc.29, 0.4.1-rc.30, 0.4.1-rc.31, 0.4.1-rc.32 (2026-12-10), 0.4.1-rc.33 (2026-12-11).

### Household devices (sync)
- **Keep the family's records on two devices at home** (Settings → Household
  devices, administrators): make a pairing code on the device that holds the
  records and paste it on a new installation. It receives a full copy —
  documents included — and from then on changes go both ways, every five
  minutes or with "Sync now". Each device keeps its own copy, readable
  without the other; everything between them is encrypted with a key only
  your devices share. The new installation must have no patients yet; its
  own set-up account gives way to your household account with the same
  email. Reminders are sent once, by the device that holds the records.
  Forgetting a lost device changes the household key, so it can no longer
  sync. Restoring a backup on either device is noticed, and both catch up in
  full. This is the groundwork for the iPhone app. See
  [docs/SYNC.md](docs/SYNC.md).
- **Edits on two devices are merged, field by field.** One parent changes a
  medicine's dose on the computer while the other renames it elsewhere:
  both changes stay. An allergy added on one device and a vaccine on the
  other: both in the profile. Questions for a visit written on each: all
  of them. A dose logged on each device takes two from the stock. When the
  same field was changed differently on both, the newer change is kept and
  the other is shown in Settings → "Changed on two devices", to put back
  in one click if it was the right one.

### History
- **Workouts.** A new History tab lists each workout once — the activity,
  when, the device, duration, distance, energy and average heart rate — and
  opens to its heart-rate line. A run that reached the app from Apple
  Health and from the watch's own file is one workout. Workouts stored
  before are grouped by themselves. A workout is deleted whole, from the
  list, and importing the same file again does not bring it back.
- **Import a workout file (FIT)** — from Garmin Connect, Zepp's export (one
  file per workout) or a Strava original: the session and the heart rate
  recorded during it, except in hours the phone already brought heart rate
  for. The route (GPS) is never kept. See [docs/WORKOUTS.md](docs/WORKOUTS.md).
- **Illnesses as episodes.** A new kind, *Illness*, with its first day and
  either its last day or "still going on"; an ER visit can also last (an
  admission). Ongoing ones are marked, and end in one click ("Ended today").
  The report for the doctor includes an illness that began before its period
  but lasted into it.
- **Record them from a chat.** Connect an AI agent you use on Telegram,
  WhatsApp or Signal — Hermes, OpenClaw or any other that speaks MCP — in
  Settings → Integrations, and tell it "my son has had an ear infection since
  Monday, on amoxicillin": it records the illness in his History, and closes
  it when you say he is better. The agent sees only names and ages and can
  only record, list and close events; entries it wrote are marked "via
  assistant". See [docs/ASSISTANT.md](docs/ASSISTANT.md) — including what
  leaves your home when you use a chat.
- **Ask the agent about the record, if you choose.** Tick *Can ask about
  the health record* under a connected agent and it can answer "has Tom's
  cholesterol gone up?", "what did April's ultrasound say?", "how did I
  sleep this month?" or "is he allergic to any antibiotic?" — answered by
  this app's own assistant, so the agent and the app's assistant panel give
  the same answer to the same question. Off for every agent until you turn
  it on, including those already connected; the page says first where the
  answers go.
- **Prescriptions.** Upload a prescription and it is kept in History under
  its own kind, *Prescriptions*, with the prescriber, the place and every
  medicine as printed. The patient's copy of a Portuguese electronic
  prescription (*Guia de Tratamento*, the same format for every PEM
  prescription) is read exactly, without the AI. Other prescriptions, such
  as a photo of a paper one, go to the local AI. Each medicine becomes a
  medication with its dose, how often, and the start and end of the
  treatment ("durante 3 meses" from 10 August ends on 9 November). You
  review and can change all of it before saving. A medicine already in the
  list is left unticked, and a treatment that has already ended is kept as
  history, without reminders. The consultation it was written in is
  recorded too, unless History already has an event on that day. Deleting
  the document keeps the medications and their doses. The pharmacy's
  dispensing codes are never read out of the document.

### Menstrual cycle and pregnancy
- **For female patients only** (the clinical profile's sex), from age 8: a
  card in the clinical profile records each day's flow, symptoms and a note,
  shows the periods and the day of the cycle, and estimates the next period
  with its usual range once two cycles are recorded. Apple Health's
  menstrual data is read alongside. A pregnancy shows its weeks, trimester
  and due date (from the last period, or the date the doctor gave). There is
  deliberately no fertile window: it is not a contraceptive method.

### Imaging (DICOM)
- **Upload imaging studies** (.dcm) to History: the title, date and kind are
  filled in from the file itself, the images are shown in the page, and the
  original is kept to open in a DICOM viewer. No AI reads it.
- **Nearly every study a hospital CD carries is shown**: uncompressed, JPEG
  (including lossless and 12-bit), JPEG-LS, JPEG 2000 and RLE, grey or
  colour, and palette-coloured ultrasound. A file with several images — an
  ultrasound clip, a series in one file — gets a slider to go through them,
  and any image can be enlarged. Video studies (MPEG) are kept and
  downloadable, without a preview.

### Medications
- **Doses and measurements from a chat.** The connected AI agent can now
  also log a dose ("gave him the paracetamol just now", or a dose skipped)
  and record a vital sign — temperature, blood pressure, heart rate, weight,
  height, glucose, oxygen saturation, breathing rate. A dose moves the next
  reminder and the stock exactly as the button in the app does; telling it
  twice logs it once. Doses it logged are marked "via assistant" on the
  card. It still cannot delete anything.
- A **start date** for a medication, and each card shows where it came from
  ("Prescription of 10/08/2026") and since when it has been taken. Adherence
  still counts only from the day a medication was added: doses before that
  were never asked for.

### Clinical profile
- **Import a vaccination record** (Patients → clinical profile → Vaccines).
  The SNS 24 *Boletim de vacinas* PDF is read exactly, without the AI: every
  dose with its date and number ("2/3"). A photo or scan of a paper booklet
  goes to the local AI. You review the list before anything is saved;
  vaccines already in the profile are marked and not added twice, and doses
  still due are shown apart and never recorded as given. A copy of the
  record can be kept in History (once, even if you import it again).

### Clinical records (HL7 FHIR)
- **Current medication from a patient summary**: the profile's FHIR import
  now also proposes the medicines being taken (MedicationStatement and
  MedicationRequest that are active and not yet over), with the dose, how
  often, "when needed" and the end of a course. Ticked ones are added to
  Medications; those already there are shown as such.
- **Import a FHIR file** from a hospital, a lab or another health app
  (Sync → choose the .json): each report goes into the History with its
  results under it, in the results table with the lab's reference ranges,
  and searchable. The person the file belongs to is shown before importing.
  Importing the same file twice adds nothing.
- **A patient summary into the clinical profile** (profile → Import from a
  FHIR file): the blood group, active allergies and conditions and the
  vaccines given are proposed, each ticked unless already there; nothing
  is saved until you confirm.

### Zepp (Amazfit)
- **Nightly sleep totals are kept** even for nights Apple Health already has:
  Apple Health holds sleep as stages minute by minute, the Zepp export as
  hours per night, so nothing is counted twice — and the "Sleep (total)"
  chart no longer has gaps on the nights the phone synced.
- **Import a Zepp data export** (Sync → Zepp): the zip exactly as Zepp
  e-mails it, with its password — the app opens the encrypted archive
  itself — or the unpacked folder. Heart rate, steps, distance, energy,
  sleep with its stages, workouts, and the Zepp scale's body composition
  (body fat, body water, bone and muscle mass, basal metabolism, visceral
  fat — new in the app).
- **Nothing twice.** A phone with Zepp already sends most of this to Apple
  Health; what Apple Health already received from the same watch is left
  out, and counted ("already came through Apple Health"). What it never
  received — the scale, nights and days that did not sync — comes in.
- A Zepp, Amazfit, Polar, Suunto or Coros watch now counts as a wearable
  when it is first seen, so its steps take precedence over the phone's.

### Growth curves
- A child's profile shows **weight, height, BMI and head circumference on
  the WHO growth curves** (P3 to P97), with the percentile of each
  measurement — the curves of the Portuguese child health booklet. Exact
  WHO tables and method (birth to 5 years, then to 19), checked against the
  WHO's own software. *Record vitals* now has height and head
  circumference, so they can be typed in.

### Children's health
- **Child-health check-ups and dental cheques** beside the vaccines: the
  DGS surveillance visits (first week to 15/18 years) and the dental cheques
  at 7, 10 and 13, from the official documents. You mark each one done; the
  one due is reminded, like a vaccine.
- **Infections and antibiotics by school year**: illnesses, emergency visits
  and antibiotic courses per year, to take to the paediatrician. Antibiotics
  are recognised by their substance, and you can correct any medicine.
- **Asthma**: the reliever inhaler's uses week by week, and the action plan
  the doctor gave, zone by zone, as you write it down.
- **Coming of age**: at 18, the record can be handed to the young person's
  own account. Nothing moves until they accept; the parent keeps caregiver
  access, which they can remove. See [docs/CHILD-HEALTH.md](docs/CHILD-HEALTH.md).

### Vaccines and screenings
- The clinical profile shows **the next vaccine of the national schedule**
  (PNV, DGS, October 2025 version) from the vaccination record, and the
  **DGS cancer screenings** for the person's age and sex — mammography
  every 2 years from 45 to 74, the HPV test every 5 years from 30 to 69,
  faecal occult blood every 2 years from 50 to 74 — with when each is due
  and a link to the official source. A reminder is sent through the
  notification channels once for each, during the day, to the owner and
  the caregivers.
- Nothing is invented for an adult whose childhood record was never
  imported, and catch-up schedules, risk groups and exclusions are left to
  the health centre (the page says so).

### Search
- **Search the whole History** from the box above the documents: by
  title, notes, what a PDF document says (a doctor's or a hospital's name,
  a test), the results read from it, or a prescription's medicines — in
  every period at once, with the passage where it matched. Accents and
  capitals do not matter. Documents already stored are read for it in the
  background after the update.
- The assistant can **search the documents** too, and cites the one it
  answers from by its title and date.

### Monthly summary
- On the 1st of each month, **a short summary of each patient's month**
  through your notification channel: medication taken (adherence, and how
  often an as-needed medicine was used), illnesses and visits, new
  documents, the measurements a family follows (blood pressure, weight and
  its change, highest temperature, steps a day…) and lab results out of
  range. In each reader's language, from the same figures as the report
  for the doctor. Off unless you tick *Monthly summary* on a channel in
  Settings — it is all health data. Read-only shares can receive it too.

### Visit preparation
- **Prepare a visit** (Report for the doctor → Prepare a visit): pick the
  appointment day and the page gathers what changed since the last
  consultation (or the last 90 days) — illnesses with their symptoms and
  highest temperature, results out of range, medication started or
  stopped, doses not logged, new documents — with the family's questions,
  kept for that appointment and shared with whoever shares the patient.
  Print it or save it as PDF. *Summarise with AI* adds a short summary
  written only from those facts.

### Illness diary
- An illness in History has a **symptom diary**: what was felt, how badly,
  where, and the mood, at a given moment — on one timeline with the
  temperatures taken and the SOS doses given during the episode, with the
  highest temperature at the top. A temperature, a dose and a symptom can
  be recorded together, in one go, for the same moment.
- The symptoms are stored encrypted, go with the episode when it is
  deleted, and are part of the data export (RGPD).

### Sharing
- A patient can be shared **read-only** (a grandparent, a babysitter):
  they see everything and change nothing, and every page says so. The
  other parent stays a *caregiver*, as before.
- A share can have an **end date**; after it, it grants nothing (the owner
  still sees it, marked expired, to remove or renew). Dose reminders go
  only to caregivers with a share in force.
- An AI agent connected through MCP lists only the patients it may record
  for.

### Export
- **Patient summary (IPS)**: Report for the doctor → Export downloads the
  International Patient Summary, the European format (HL7 FHIR) a doctor's
  system or another health app can import — medication, allergies,
  conditions, vaccines, the latest results and vital signs. Checked with the
  official HL7 validator.
- **CSV** of the medication, the results, or every measurement, laid out
  for a spreadsheet in the account language (";" and decimal commas in
  Portuguese). The measurements file can be imported back.
- Each export is written to the system log.

### Emergency card
- A **QR code** on the card holds its essentials as text — name, age,
  blood type, allergies, who to call, conditions, medication, notes — so
  any phone camera reads it with no internet and no link to this server.
  Long lists are shortened, the least important last, so the code stays
  small enough to scan from a printed wallet card.

### Results table and charts
- Values line up under their dates, with less empty space; dates run from
  newest (left) to oldest.
- The unit of a result can be corrected in the review before saving.
- Rows that are probably the same test under two unit spellings
  ("x10^9/L" and "x10 / L") are suggested for merging; any row can also be
  merged into another by hand.
- Charts have axes — values with their unit, dates placed by time — and
  the reference range as dashed lines; values outside it are highlighted.

### History
- The whole upload area opens the file picker, not just its button.
- The page's buttons share one size and say what they do: "Import Apple
  Health or CSV", "Add a visit or note", "Upload documents", "Report for
  the doctor".

### Documents
- A **scanned PDF longer than four pages** is read whole (up to 20 pages),
  one page at a time, and the results of all of them are put together —
  it used to stop at page four. A page that cannot be read does not lose
  the others. Reading one page at a time takes about twice as long, but
  four at once mixed up the columns of a real lung function test.
- **What the AI read is checked against the document.** Each result is
  looked up in the document itself — its text, or for a scan or a photo
  what OCR (Tesseract, run on the installation) reads in the same picture:
  the value under the right column (never a previous result, a limit, a
  predicted value or the after-bronchodilator column unless named so), its
  unit and its reference range. The date too. Whatever is not found is
  marked in the review, with the document beside it, and **Save waits for
  "I compared it"**. Measured on six real documents (lab reports, an ECG, a
  scanned lung function test): 91% of results read right, and none marked
  as confirmed that was wrong — nine were before.
- A text PDF's pages are told apart from scanned ones page by page, so a
  typed cover page no longer hides the scanned results behind it.
- The release image is about 90 MB larger (the OCR engine and its
  Portuguese data).
- **A profile gateway can be asked for a profile per task.** With one model
  behind a gateway that offers profiles of it, `LOCAL_AI_MODEL_EXTRACTION`
  (reading documents) and `LOCAL_AI_MODEL_ANALYSIS` (the dashboard insight) in
  `.env` name the profile for each; the assistant keeps `LOCAL_AI_MODEL`.
  Unset, nothing changes. The insight waits up to five minutes, since an
  analysis profile may reason first.
- An **out-of-range arrow printed beside a result** ("↑ 7.2") no longer
  ends up in the value, where it left the result without a number to chart:
  the AI is told to leave it out, and the value is read without it.

### Results
- **Heading out of range**: a result still inside its range but moving
  steadily towards an edge (three values each further the same way, by a
  meaningful step, crossing within a year at that rate) is marked *rising*
  or *falling*, with when it would cross — in the results table and in the
  visit preparation.
- **What is this?** Clicking a parameter's name explains, in plain words,
  what it measures and what high or low values generally mean — written
  once by the installation's AI and kept, marked as general information.
- Urine results no longer land in the blood rows. A reading takes a known
  parameter only when its unit and kind of value fit: "Hemoglobina: Ausente"
  (dipstick) and "Leucócitos <15 /µL" (sediment) are kept as reported and
  shown under **Urine**, not beside the blood haemoglobin and leukocytes
  with the blood ranges.
- A result from a document whose value is impossible for the parameter its
  name matched is kept as reported instead of being refused — it was being
  lost.
- Results already stored are re-filed in the background shortly after
  start: the urine ones moved off the blood rows, and an older "Hemoglobina
  (Hgb)" joined "Hemoglobina" in one row. Nothing needs importing again.

### Readings (charts)
- **See, correct and delete the readings behind a chart.** Every chart has
  "View readings": the series' measurements one by one — date, value,
  device — newest first, highest or lowest first, or only those outside the
  reference range. Clicking a point on a chart opens the readings around it,
  highest first. A wrong value can be corrected, or deleted; a deleted
  reading does **not** come back when the same Apple Health export is
  imported again (a database migration adds the list of deleted readings).

### Overview and charts
- **Patterns, worked out at night.** Each night the app looks at the last
  120 days of each patient's day-to-day series — sleep, resting heart rate,
  HRV, steps, blood pressure, glucose, weight… — and keeps what stands out:
  series that move together ("after a longer night than usual, the resting
  heart rate the next morning is lower"), what differs at weekends, and what
  has changed in the last two weeks. Plain statistics, tested and
  conservative; the AI model only puts them into words, with the batch key
  (`LOCAL_AI_KEY_BATCH`, optional) so a home gateway can give the model to
  people first, and never with a hosted provider. They appear on the
  Overview after the AI's observation when something stood out, and the
  assistant (and an agent through `ask_health_tracker`) answers "what
  patterns do you see?" from them. See [docs/PATTERNS.md](docs/PATTERNS.md).
- **Charts by condition**: with a chronic condition in the clinical
  profile — diabetes, high blood pressure, high cholesterol, kidney disease,
  asthma or COPD, thyroid disease, heart failure, obesity, anaemia — the
  charts offer a "By condition" button, named as you wrote it, that selects
  what is followed for it (for diabetes: glucose, HbA1c, weight, blood
  pressure, kidney function). It only groups what you already have; it does
  not set targets or say how often to measure.
- The overview opens on the **clinical trends**; the adherence rate and the
  upcoming doses follow them.
- Trends and the History's charts have two tabs: **Health & activity**
  (watch, vitals, sleep, body) and **Lab tests & exams** (results from
  documents). The lab tab shows every result whatever the period chosen —
  a 7-day view of tests done twice a year was always empty.
- **Groups of metrics** beside "Select metrics" pick several at once:
  Heart, Vital signs, Daily activity, Training & sport, Mobility, Sleep,
  Body; for lab results, the panels (Blood count, Biochemistry, Lipids…).
- The History opens on **Charts**, then Results, then Documents. Saving a
  document still shows it among the documents.
- **Shortcuts to record**, side by side on the overview, each saying what
  it does: record vital signs, upload documents, record a consultation, an
  emergency or an illness, and the report for the doctor. Each form opens
  right there, over the overview, already set to that kind — the same form
  as in the History.
- The overview's order, on every screen: the shortcuts, the AI's
  observation, the clinical trends, what is running low, recent documents and
  events, adherence, and last the doses and the SOS cabinet.
- History now comes before Medications, in the tab bar and the sidebar.
- The forms are even on the iPhone: date fields no longer run past the
  right edge nor centre their text, "Still going on" is a normal checkbox,
  Cancel is a button the size of Save, and a form written by hand says what
  it records ("Record an illness"), with an example that fits and no empty
  "File" field.
- The assistant's button in the top bar says "AI" beside its icon, and
  sits beside SOS at the same size; the bell is as tall as both.
- **Things side by side are the same size**, everywhere: a patient's card
  actions, the report's period beside its buttons, the assistant's input
  beside Send, Cancel beside Save. Checked on every page by the test suite.
- **"Sync iPhone data"**: a ready-made iPhone Shortcut, "Health Tracker",
  sends the last 2 days of every kind of Apple Health reading this app
  knows — steps, distance, energy, heart rate, blood oxygen, blood pressure,
  glucose, temperature, weight, sleep and more, including what Zepp or
  Strava write there — in one tap, from a button on the import page (or a
  daily automation). It asks for the token and the address when added.
  The server turns the phone's units and words (metres, "Essencial") into
  the export's, so a later full export lands on the same rows.
- **The iPhone Shortcut no longer stops on a kind the phone never
  logged** ("No Samples Found" for Resting Energy or Exercise Minutes on a
  phone with a Zepp watch): it first asks the app which kinds to fetch and
  skips the rest. By default these are the kinds the patient already has
  from Apple Health, plus steps and distance; "Data types" beside each
  token on the import page changes the list for that iPhone. Values the
  phone already sends in the export's unit are kept exactly as sent. The
  Shortcut file must be added again.
- **Active and resting energy, exercise minutes and blood oxygen now reach
  the app from the iPhone**: the Shortcut asked for them by the Health
  app's names, and Shortcuts knows them by others ("Active Calories",
  "Oxygen Saturation"…). Each sync now sends the last 2 days instead of 7:
  a week of a Zepp watch was too much for the phone. Add the new Shortcut
  file again.
- **Days covered by both the iPhone Shortcut and a full export now count
  every step.** An hour whose first readings came by the Shortcut and the
  rest only in a later export counted only one part (700 steps showed as
  400): the phone was two devices, one per path. It is now one device
  whichever way its readings came, and data already stored is put right
  at the next sync. A distance, energy or other value the Shortcut
  converted is also recognised in the export despite its last decimals,
  instead of being stored twice. Removing the Shortcut's readings on the
  Sync page keeps the devices the export's readings still use.
- **"Print / PDF" works in the app added to the iPhone's Home Screen**,
  which cannot print a page: on a phone or tablet the report for the
  doctor, the visit preparation and the emergency card (QR code included)
  are made into a PDF and open the share sheet — Print, Save to Files,
  Mail, Messages. A computer still prints the page as before.
- *Prepare a visit*: the day has its own row on a phone, with "Summarise
  with AI" and "Print / PDF" side by side below it.

### Assistant
- **Blood pressure said the Portuguese way.** "12/7" or "12,5/8" — in
  centimetres of mercury, as doctors here say it — is stored as 120/70 or
  125/80 mmHg, from the *Record vitals* form and from a connected AI agent.
- **A height or weight far from the last one is checked first.** A voice
  assistant once heard "extensões 12 sete" for "tensões 12/7" and recorded
  a height of 127 cm. Now an agent's reading of an adult's height more than
  3 cm off the last, or a weight more than 10 % off, is not stored: the
  agent is asked to confirm it with you, and stores it only then.
- **The assistant looks things up.** It can now consult any of your data
  for the question asked: any measurement over any period (by day, week,
  month or year), the individual readings, lab results, the history and its
  notes, medication and adherence, the clinical profile. "How was my heart
  over the last year?" is answered from the year, month by month — it used
  to see only the last 30 days and said it had no data. A simple question
  is answered in a few seconds, a year's analysis in about twenty: the model
  no longer "thinks" out of sight before answering, asks for everything it
  needs at once, and keeps the answer to the size of the question. The
  answer appears as it is written, and until then the assistant says what
  it is looking up ("Looking up: Resting heart rate, HRV…").
- **The overview's AI insight is written when you ask for it** ("Generate
  insight"; in Portuguese now "Observação da IA"), no longer each time the
  page opens — the model is not kept busy, nor (on a hosted service) sent
  the data, for an insight nobody asked for. Each one is on a different
  subject (heart, sleep, activity, lab results, medication…), never
  repeating the last few; "Another" asks for one more. Nothing is cached,
  so a reading you delete is gone from the next insight. If the model does
  not answer, the card says so and offers to try again.

### AI server
- **Settings → Artificial intelligence** shows the server, model and key
  (masked) the app uses, and where they come from. An administrator can
  replace them — the change takes precedence over `.env` and survives
  updates; "Restore .env" undoes it — test the connection and pick the model
  from the server's list. One server and one model for everything: the
  assistant, the insight and reading documents. The old per-browser fields,
  which could send the assistant to a different server, are gone.
- A **hosted provider** (OpenAI, Anthropic, OpenRouter…) can be chosen, after
  a warning that the family's health data will leave home; while it is in
  use, the assistant and the document upload say so.
- While the AI works, a steady indicator — a turning glyph, a changing
  phrase, the seconds so far — instead of a pulsing line that pushed long
  text out of the insight card.

### Accounts
- **Forgot your password?** With email configured, the sign-in page sends
  a link to choose a new password — only to an address the account has
  confirmed, valid once for an hour. Using it signs the account out on
  every device. The page answers the same whether or not an account
  exists. Without email, an administrator still resets it.

### Imports
- **The import page has one tab per source** — Apple Health, the automatic
  iPhone sync, Zepp, a workout (.fit), a spreadsheet or FHIR file — each
  with its own steps and its Import button right beside the file. The
  Apple Health tab says which file to choose from the exported folder
  (export.xml, or exportação.xml on an iPhone in Portuguese) and recognises
  it by what it holds: export_cda.xml, which has no measurements, and the
  .zip itself are refused with words that say which file to pick. Data
  sources and previous imports sit collapsed at the bottom.
- **The import page fits both screens**: the sources are tiles of one
  size — a row of five on a computer, a row that scrolls sideways on a
  phone — instead of a pill that wrapped into two or three uneven rows.
  Each source's file goes in one wide area to tap (or, on a computer, to
  drop the file on) that shows the chosen file and turns red when it is
  the wrong one, instead of the browser's own "Choose File" control.
- **On an iPhone, the Health app's export.xml can be picked again**: the
  file picker showed it but a tap on it did nothing, because the page asked
  for "XML files" and iOS greyed it out. Any file can now be chosen, and
  the page says in words when it is the wrong one. On a phone, the steps
  say how to open the .zip in the Files app.
- **How an import ended is said once**: a notification and the import
  page's panel. The red or green bar no longer stays across the top of
  every page after an import, and a finished import — a failure from days
  ago — no longer comes back each time the import page is opened. The bar
  only shows an import still running, on the other pages.
- **The better device wins for the same measurement**: when two devices
  report the same weighing or reading, the one higher in your device order
  (Sync → devices) replaces the other. Hand entries and documents are never
  replaced.
- **The automatic iPhone sync needs no paid app**: it is an iOS Shortcut
  (Sync shows the steps); the Health Auto Export option is gone.
- **Lab results from a CSV file**: a file with a reference column
  ("12–16", "< 5") or ref. low / ref. high columns is read as lab results,
  like a report — they appear in History → Results with their ranges. The
  results CSV the app exports imports back this way.
- The end of an Apple Health import says, apart from plain duplicates, how
  many measurements had already arrived from another source (stored once)
  and how many existing records gained the device they were missing.
- The import page, its notifications and the progress banner follow the
  account language throughout.

### Security
- A review of the whole code (2026-10-24) closed these:
  - Signing in with an address that has no account no longer answers faster
    than a wrong password, which let anyone find out who has an account.
  - The plain-language explanation of a lab test is shared by every account;
    one account could slip instructions into it (through the unit) and have
    the AI's answer shown to everyone else. Now each explanation is kept per
    exact question.
  - Trying out a new AI address in Settings no longer sends it the key of
    the AI server in use.
  - Another page open in the same browser — another app on `localhost`, a
    sibling subdomain — can no longer have it send a change with your
    session (nor sign you in to an account of its own). Only the app's own
    pages can.
  - From "Changed on two devices", an account can no longer put back its own
    role, status or confirmed address — only an administrator can.
  - An upload's size limit is enforced on the bytes that arrive, not on what
    the browser declares; a damaged Apple Health file can no longer fill the
    server's memory; installations that never paired a second device refuse
    device-to-device requests before reading them.
- **Uploaded documents are encrypted on disk** — the PDFs and photos
  themselves, not only their titles and notes, with the installation's
  encryption key. Anyone with the disk or a copy of the data volume can no
  longer open a lab report. Documents already stored are encrypted in the
  background after the update, each one checked before it replaces the
  original; they stay viewable throughout.

### Imports
- Running stride length (written by Zepp into Apple Health) is now a known
  measurement, and readings already imported under a name the app learns
  later are filed under it automatically. The sleep goal in an Apple Health
  export is no longer imported as if it were a measurement.

### Settings and the overview
- **Settings shows one category at a time** — Account, Preferences,
  Integrations, Privacy and, for administrators, Administration — as tabs,
  instead of one long page to scroll through. The address keeps the tab
  (`/settings#privacy`), and old links to a card (`#sync`, `#ai`) open the
  tab that holds it.
- Pointing at a card no longer covers it in a grey veil that left it and
  its contents looking washed out; only its border lightens.
- **Charts show exactly the period selected.** Lab tests were charted over
  all time whatever the period, so "Month" showed a year of results. Each
  chart tab now has its own period: lab tests & exams open on *All* (and
  the button says so), health & activity on a week (overview) or a window
  that fits the data (History → Charts); choosing a period on a tab shows
  only that period there, and the other tab keeps its own. Pages open on
  these defaults each time. "View readings" opens on the chart's period
  too, instead of every reading.
- While another period's data is loading, the charts say so ("Loading the
  data for the chosen period…") and the previous ones are dimmed, instead
  of looking like the new ones until they are replaced.

### On the phone
- **Laid out like an iPhone app** (phones and tablets, in the browser): the
  five sections are a tab bar at the bottom, within reach of the thumb, and
  the top bar holds the patient — tap it to switch, manage patients or sign
  out — beside SOS, the assistant and notifications. It replaces the menu
  button and side drawer. Clear of the notch and the home indicator. The
  computer's layout is unchanged.
- Medications starts with the list, the new-prescription form opens on a
  tap; the History's actions take a row instead of half the screen; chart
  selectors and the Settings sections scroll sideways.
- Dialogs and confirmations rise from the bottom, messages appear at the
  top, and the assistant opens full screen.
- Safari no longer zooms in whenever a field is tapped.
- **Add to Home Screen** in Safari opens the app full screen, with its own
  icon and without Safari's bars.
- Fixes: the chosen kind in *Record vital signs* is highlighted again, and
  the app uses the system font (the web font was never allowed to load).
- **Added to the Home Screen, the app starts below the clock**, on a black
  status bar: iOS dimmed and blurred the strip under the clock, a grey veil
  across the top bar. To see the change, remove the app's icon from the
  Home Screen and add it again from Safari.
- Fixes: added to the Home Screen, the assistant's header no longer sits
  under the clock (its new-conversation and close buttons were out of
  reach), and its box for typing keeps clear of the home indicator. Other
  phone adjustments that never took effect now do: the size of page titles
  and of the buttons beside them, the History's tabs across the width, the
  Medications cards, and buttons no longer stay highlighted after a tap.

### Installation
- **Licence**: a new installation has a 7-day trial; after that, without
  a licence key, it is read-only — everything can still be seen, exported
  and deleted, backups and accounts keep working, and a dose can always be
  logged. A key is entered in Settings → Administration → Licence and is
  checked on the computer itself, without contacting any server; it says
  until when it brings updates. An installation that already exists starts
  its trial with this version. See [docs/LICENSING.md](docs/LICENSING.md).
- **Installed from a published image, updated from Settings as before**:
  each release is built from its tag and published for Intel and ARM
  computers, with a small installer package for people without access to
  the code. An installation made from it checks for updates daily or on
  request, shows what changed and installs only when confirmed, with a
  backup first and an automatic rollback; its own scripts are updated with
  each new version.
- **Installations updated outside the app say so**: with
  `HT_UPDATES=external` (an image built elsewhere and sent to the
  computer), Settings → Updates shows the running version and that it is
  updated outside the app, instead of waiting for an update service that
  will never run there. An installation moved to another computer with
  its data no longer reports its old updater as offline.
- **The image is less than half the size** (1.17 GB → about 0.5 GB): it
  now carries only the files the server actually loads. Updates download
  faster and take less disk; nothing changes in `.env` or the data.
- **Ready for the iPhone app** (no change to how you install or update):
  the rules the app follows — imports, daily totals, medication schedules,
  the assistant's summary, sync — now live in a shared package that the
  iPhone app will run unchanged on its own database. Checked by running
  them on two different database engines with identical results.
- **Updates from Settings** (administrators): Settings → Updates shows the
  installed version, looks for a new one once a day by itself, and *Check
  for updates* looks now; a dot on *Settings* in the menu says one is out,
  with what is new. *Update now* makes a full encrypted backup first, then
  downloads or builds the new version and restarts — about a minute — and
  the page reloads itself on it. Nothing is installed without that click.
  Turn it on once with `scripts/updater.sh install` (new installations are
  asked by `install.sh`); without it, `./update.sh` works as before. See
  [docs/UPGRADING.md](docs/UPGRADING.md#updates-from-settings).
- **A failed update undoes itself.** If a new version does not start,
  `./update.sh` puts the previous one back — its code or image and, if the
  new version had changed it, the database as it was just before — and
  starts it again. It used to stop with the app down and a page of manual
  steps.
- `./update.sh --to <version>` now also works with a published image
  (`HT_IMAGE`): it changes the image's tag in `.env`, that line only.

### Fixes
- **An update whose backup failed says why.** Settings → Updates showed the
  log of an earlier update under it, which explained nothing; it now shows
  the backup's own error, and a full disk is named as such.
- From the same review:
  - **Deleting the "manual / older" import** on the import page no longer
    removes the results read from your documents along with it.
  - **Logging a forgotten dose afterwards** ("I took it yesterday") no longer
    moves the next dose into the past; it still counts against the stock.
  - **Correcting a medicine's name** no longer shifts its dose times nor
    repeats the low-stock reminder; a course that starts later stays due on
    its first day when you edit it.
  - **Editing a document's title** no longer resets the time of its results
    (a hospital FHIR report kept one per result); changing its date moves
    them with it.
  - **The privacy export** contains the clinical profile (allergies,
    conditions, vaccines…) readable, not encrypted.
  - **A report for a past period** — and the monthly summary — no longer
    lists a medicine you only added afterwards.
  - **A new document entered just after midnight** in summer time is dated
    today, not yesterday (the same for a kept vaccination record and the
    assistant's idea of "today").
  - An Apple Health or Zepp import still uploading is no longer shown as
    "interrupted" on another tab or device, and the clean-up in Maintenance
    can no longer remove a document being saved at that moment.
  - An ended pregnancy cannot be reopened while another one is ongoing.
  - Settings → Privacy: the data summary is in your language, and the note no
    longer says data never leaves the device (a paired device holds a copy,
    and an administrator may choose a hosted AI). The document-analysis
    notice says the same.
  - Installing with an AI address that has a query string (`?a=1&b=2`) no
    longer writes it mangled into `.env`.
  - **Error messages are in your language.** They came from the server in
    Portuguese whatever the account's language; a form the server refused
    could even show "[object Object]".
  - **Steps per day are right on both sides of a clock change.** Charts cut
    every day with today's offset, so after a change each day of the other
    season lost its first or last hour of steps to the next.
- Medications: saving a change no longer blanks the page with "Loading"
  while the list is read again, and switching patients quickly can no
  longer leave the previous patient's list on screen. The same guard
  applies to a series' readings.
- Percentages stored by Apple Health as fractions (oxygen saturation, body
  fat) are shown as 87 %, not 0.87 % — in the charts, the report and what
  the AI is told. The dashboard insight had reported a saturation of
  "0.87 %".
- Results table: long parameter names wrap instead of running under the
  reference column. A value flagged against the range printed on *its own*
  report — which may differ from the current one shown in the column — now
  shows that range under it, so "7.5 ▲" beside "3.7–9.2" is no longer a
  puzzle.
- Form fields line up: drop-downs have the same height as the date and text
  fields beside them (Safari drew them smaller).
- Chart dates over a short window no longer run into each other.
- **Import a prescription** from Medications: it opens the History's upload,
  where the prescription is read and kept. The upload area now says it takes
  prescriptions as well as results and reports.

## [0.4.0] — 2026-10-20

### Navigation
- Five sections instead of twelve: **Overview, Patients, Medications,
  History, Settings**.
  - **Patients** opens each person's clinical profile, sharing and emergency
    card inside their card (the separate "Clinical Profile" page is gone).
  - **Medications** has the dose calculator as a tab ("Calculators" is gone).
  - **History** gains a **Charts** tab (the former "Metrics" page), and
    import and the report for the doctor as buttons ("Sync", "Metrics" and
    "Report" left the menu).
  - **Settings** is grouped into Account (sign-in methods and password),
    Preferences, Integrations (local AI, import & sync), Privacy and — for
    administrators — Administration. Members no longer go to "Account" in
    the menu to change their password.
  - The AI assistant stays one click away on every page ("Ask AI"), with its
    full-screen view; it no longer has a menu entry of its own.
- Old addresses (/profile, /metrics, /tools) lead to their new place.
- The name at the bottom of the menu opens your account settings, and the
  notification bell sits beside it (bell · account · sign out). The top bar
  that held only the bell is gone, so nothing floats over a page as it
  scrolls; on a phone a dot on the menu button says there is something new.

## [0.3.0] — 2026-10-20

### History
- Two views. **Documents**: grouped by kind — lab tests & exams, reports,
  consultations, emergencies, other — each a compact, collapsible list with
  the number of results a document produced. **Results**: one table per
  panel (blood count, biochemistry, lipids, thyroid, allergy tests, urine,
  lung function, ECG, vitals, body), a row per parameter, a column per date,
  the reference range beside it and ▲/▼ on values outside it, with search.
- Device data (Apple Health and the like) is no longer interleaved here — it
  is on the Metrics page. Lab results are no longer labelled "Smartwatch".
- The same parameter under two spellings ("Hemoglobina" / "Hemoglobina
  (Hgb)") is one row, and resolves to the same catalogue entry everywhere.

### Documents
- Each file's SHA-256 is shown on import and stored. A file already in the
  record — same content, any name — is recognised before it is analysed:
  skip it or import it anyway.

### Interface
- The notification bell no longer floats over a page's own sticky toolbar
  when scrolling: the top bar has a background, and the history's toolbar
  sits below it.

### Upgrading from 0.2.x
- `./update.sh`. One additive migration. Documents already stored are
  hashed in the background shortly after start.

## [0.2.5] — 2026-10-20

### Documents
- Uploading several documents at once stores each with its own title, date
  and results. After one was saved, its form stayed on screen while the next
  was being read, and saving again stored the first document's data against
  the next file. The analysing screen now shows which file of how many, and
  a file can be skipped.
- Lab reports with historical columns are read correctly: the date of
  collection and this report's own results, not the previous ones printed
  beside them. Titles name the document, not the patient; percentages and
  absolute counts are both kept; ranges such as "3.400-9.600" are read as
  3.4–9.6.
- Scanned documents no longer fail with "invalid JSON".

## [0.2.4] — 2026-10-20

### Security
- Next.js 16.4.2 (a critical advisory), Hono 4.13.13 (several high) and
  updated transitive packages: no known vulnerabilities left in the
  production dependencies.

### Interface
- The language picker is a two-segment control, **English | Português**,
  everywhere it appears — sign-in, sidebar, Settings, Terms and Privacy.
- On a phone, the open menu covers the notification bell instead of showing
  it on top.

### Fixes
- Sign-up on an installation without email no longer logs an error.

## [0.2.3] — 2026-10-20

### Fixes
- "Continue with Google" failed with `redirect_uri_mismatch` on Docker
  installations that map another port (e.g. 3100): the app sent Google the
  container's own port (3000). It now sends the address the browser used.
- Email confirmation needs `APP_URL` as well as `SMTP_URL`, so a link in an
  email can never take its address from a forged request header.

### Updates
- `./update.sh` checks that Docker has room for the new image (4 GB) before
  building, clearing old build cache if needed, and stops with a clear message
  if there is still not enough. A full disk used to leave a new version that
  could not open its database.
- On start, a full disk is reported as such instead of "disk I/O error".

## [0.2.2] — 2026-10-20

### Accounts
- The set-up screen of a new installation offers "Continue with Google" too:
  the first account can be a Google one, and becomes the administrator.

## [0.2.1] — 2026-10-20

### Accounts
- **Settings → Sign-in methods**: see how the account signs in, and connect
  or disconnect Google. An account made with a username (such as the first
  administrator of an earlier installation) has no email, so "Continue with
  Google" on the sign-in page created a second, empty account for it;
  connecting from Settings joins Google to the account you are signed in to.
  Google cannot be disconnected from an account without a password.

## [0.2.0] — 2026-10-20

### Upgrading from 0.1.0
- `./update.sh`. One additive migration runs on start (a safety copy of the
  database is made first).
- Every existing account is asked to accept the Terms of Use and the Privacy
  Policy on its next sign-in, before anything else.
- Nothing to add to `.env`. Optional: `GOOGLE_CLIENT_ID` / `GOOGLE_CLIENT_SECRET`
  for "Continue with Google", `SMTP_URL` / `MAIL_FROM` / `APP_URL` for email
  confirmation (docs/INSTALL.md).

### Accounts
- Create an account from the sign-in page: name, email, password, date of
  birth (18+), the Terms of Use and Privacy Policy, and explicit consent to
  processing health data. The first account on a new installation becomes
  its administrator — there is no `admin` / `admin` any more.
- Sign in with your email or your username.
- "Continue with Google", once an installation configures its own Google
  client (docs/INSTALL.md).
- Email confirmation, once an installation configures an SMTP server.
- Terms of Use and Privacy Policy pages. Existing accounts are asked to
  accept them on their next sign-in.
- Share a patient with another account by its email.

### Interface
- The language picker sits inside the sign-in card, and the sidebar uses
  the same picker as Settings.
- Pages adapt to phones held either way and to short laptop screens: page
  titles and their buttons wrap instead of squeezing, all sidebar links fit
  a 900 px-high screen, the floating "Ask AI" button no longer covers the
  last button on a page, and the assistant stays usable in landscape.
- A new account with no patients is shown how to add the first one.
- A proper browser-tab and home-screen icon.

## [0.1.0] — 2026-10-20

The first version installed with a stable upgrade path. Installations made
before it (with `drizzle-kit push`) are adopted automatically on first start.

### Installation and upgrades
- `./install.sh` (generated secrets, guided choices) and `./update.sh`.
- `compose.yaml` at the repository root; all data in one volume (`/data`)
  plus one for backups; the image holds no state.
- Versioned, forward-only schema migrations with a safety copy before each
  upgrade, a transaction per migration, and refusal of downgrades.
- The app refuses to start with an encryption key that does not match its
  database, or with missing secrets.
- `GET /api/health`; the version is shown in Settings.

### Health data
- One ingest pipeline for every source (Apple Health export and automatic
  sync, CSV/JSON, manual entry, lab reports) with a canonical metric
  catalogue, unit conversion, and cross-source deduplication.
- Steps, distance and energy as daily totals, with overlapping devices
  (iPhone and Apple Watch) resolved by a reorderable priority.
- Scanned PDFs and iPhone (HEIC) photos are read by the local AI.

### Security
- The LAN-only check for automatic sync reads the address the reverse proxy
  appended, not one a client can send.
