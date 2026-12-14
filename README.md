<p align="center">
  <img src="assets/banner.svg" alt="Health Tracker — your family's health record, on your own computer" width="100%">
</p>

<p align="center">
  <a href="#install"><img alt="Version 0.4.2" src="https://img.shields.io/badge/version-0.4.2-e53935?style=flat-square"></a>
  <img alt="Runs on macOS and Linux with Docker" src="https://img.shields.io/badge/runs%20on-macOS%20%C2%B7%20Linux-1f1f1f?style=flat-square">
  <img alt="Apple Silicon, Raspberry Pi 5, Intel and AMD" src="https://img.shields.io/badge/arm64%20%C2%B7%20amd64-1f1f1f?style=flat-square">
  <img alt="English and European Portuguese" src="https://img.shields.io/badge/languages-English%20%C2%B7%20Portugu%C3%AAs-1f1f1f?style=flat-square">
</p>

<p align="center">
  <b>Health Tracker</b> keeps your whole family's health in one private place —
  medication, test results, doctor's visits, vaccines, growth charts and years of
  Apple Health data — on a computer in your own home. No cloud, no third-party
  accounts, no one reading over your shoulder.
</p>

<p align="center">
  <a href="#install"><b>Install</b></a> ·
  <a href="#what-it-does"><b>What it does</b></a> ·
  <a href="#privacy"><b>Privacy</b></a> ·
  <a href="#em-português"><b>Em português</b></a>
</p>

<p align="center">
  <img src="assets/overview.png" alt="The Overview: shortcuts to record vitals, documents, visits and illnesses, an AI insight and patterns found in the data" width="100%">
</p>

## Why Health Tracker

Health information ends up everywhere: lab PDFs in an inbox, a prescription
photographed on a phone, a vaccination booklet in a drawer, a watch syncing to
a company's servers. When a doctor asks *"when did this start?"* or *"what are
you taking?"*, the answer is rarely at hand.

Health Tracker brings it together — for you, your partner, your children and
your parents — and keeps it where it belongs: with you.

- 🏠 **Yours, at home.** Runs on a Mac, a Linux box or a Raspberry Pi in your
  house. Your data never leaves it.
- 👨‍👩‍👧 **Made for families.** Several accounts, several people to look after,
  and records shared between two parents.
- 🔐 **Encrypted at rest.** Names, notes, medicines and documents are encrypted
  with AES-256-GCM before they touch the disk; backups are encrypted whole.
- 🤖 **AI that stays local.** Reads your lab reports and answers questions about
  your data with a model running on your own machine.

## What it does

<table>
  <tr>
    <td width="50%" valign="top">
      <h3>📈 Trends you can read</h3>
      Heart rate, HRV, blood pressure, weight, steps, sleep, glucose and more —
      with reference ranges and the change over the period. Millions of
      readings stay fast.
    </td>
    <td width="50%" valign="top">
      <h3>💊 Medication that keeps up</h3>
      Daily, temporary and as-needed medicines, doses logged in one tap,
      adherence over 30 days, stock that warns you before it runs out, and
      reminders on your phone.
    </td>
  </tr>
  <tr>
    <td colspan="2"><img src="assets/trends.png" alt="Charts of heart rate variability, resting heart rate, blood pressure, steps and weight over 30 days"></td>
  </tr>
  <tr>
    <td colspan="2"><img src="assets/medications.png" alt="Medication cards with schedule, stock and recent doses"></td>
  </tr>
  <tr>
    <td width="50%" valign="top">
      <h3>📄 Documents, read for you</h3>
      Upload a lab report, a prescription or a scan: the results and their
      reference ranges are extracted and charted, and a prescription becomes
      a list of medicines — always shown to you before anything is saved.
    </td>
    <td width="50%" valign="top">
      <h3>⌚ Apple Health and your watch</h3>
      Import years of Apple Health in one go, then let the iPhone send new
      readings every day with a ready-made Shortcut. Zepp/Amazfit, CSV and
      FHIR too — with duplicates removed across sources.
    </td>
  </tr>
  <tr>
    <td width="50%" valign="top">
      <h3>🆘 An emergency card</h3>
      Blood type, allergies, conditions, current medication and who to call,
      ready to print and keep in a wallet — and, in SOS mode, one tap
      from every page.
      <br><br>
      <img src="assets/emergency.png" alt="Emergency card with blood type, allergies, chronic conditions, current medication and emergency contacts">
    </td>
    <td width="50%" valign="top">
      <h3>🧒 Children's health</h3>
      Growth on the WHO curves, vaccines (including the Portuguese SNS 24
      booklet), well-child visits, illnesses with a symptom diary, and an
      asthma action plan.
      <br><br>
      <img src="assets/growth.png" alt="WHO growth curves for weight, height and BMI for age">
    </td>
  </tr>
  <tr>
    <td width="50%" valign="top">
      <h3>🩺 Ready for the doctor</h3>
      A report for the appointment — medication and adherence, measurements
      against their ranges, recent results and events — to print or save as
      PDF, plus a monthly summary and help preparing a visit.
    </td>
    <td width="50%" valign="top">
      <h3>📱 On your phone too</h3>
      Add it to your home screen and it opens full screen like an app, with
      the same records on every device in the house.
      <br><br>
      <p align="center"><img src="assets/phone.png" alt="Health Tracker on an iPhone" width="55%"></p>
    </td>
  </tr>
</table>

## Privacy

Health Tracker was built on one rule: **your health data is yours**.

- **No cloud.** Everything lives in a database on your computer. There is no
  Health Tracker server, no analytics, no tracking, nothing that phones home.
- **Encrypted.** Patients' names, medicines, notes and uploaded documents are
  encrypted with AES-256-GCM; the key stays in a file only you hold.
- **Backups you control.** Automatic, encrypted backups of the database and
  documents, with a restore that works on its own.
- **Local AI by default.** The assistant and document reading use a model on
  your own network (LM Studio or any OpenAI-compatible server). A hosted model
  can be chosen only by an administrator, after a clear privacy warning.
- **Your rights, built in.** Export everything, or erase a person and all
  their records, at any time.

## Install

You need [Docker](https://docs.docker.com/get-docker/) (Docker Desktop or
OrbStack on a Mac, Docker Engine on Linux). In a terminal:

```sh
git clone https://github.com/novasentinel-software/healthtracker.git health-tracker
cd health-tracker
./install.sh
```

The installer asks a few questions, creates fresh encryption keys, starts the
app and tells you where to open it. The first account you create becomes the
administrator.

> [!IMPORTANT]
> **Keep a copy of the `.env` file** in a password manager. It holds the keys
> to your data: without it, neither the data nor the backups can be read.

**Requirements:** a 64-bit computer (Apple Silicon, Raspberry Pi 5,
Intel/AMD), 1 GB of memory for the app and about 1.5 GB of disk plus your
data. Details, HTTPS behind a reverse proxy and setting up local AI are in
the [installation guide](docs/INSTALL.md).

### Updating

From **Settings → Updates**: the app checks once a day, shows what changed and
installs only when you confirm. It makes a full backup first, and if the new
version does not start, the previous one comes back by itself with your data
as it was. Without the update service: `./update.sh` in this folder.

Each release image is signed, and the updater refuses one that was not built
by the official release workflow. See [upgrading](docs/UPGRADING.md) and the
[changelog](CHANGELOG.md).

## Licence

Health Tracker is commercial software by **Novasentinel Software**. Every
feature is open for the first **7 days** after installing. After that, a
licence key unlocks adding new records and updates; without one, the app
stays readable — you can always see, export and back up everything you have
recorded. Your data is never held hostage.

For a licence or any question: **info@novasentinel.pt**.

---

## Em português

**O Health Tracker guarda a saúde de toda a família num só sítio privado** —
medicação, análises, consultas, vacinas, curvas de crescimento e anos de dados
do Apple Health — num computador da sua casa. Sem nuvem, sem contas em
servidores de terceiros.

- 🏠 **Em sua casa:** corre num Mac, num computador Linux ou num Raspberry Pi; os dados nunca saem dali.
- 👨‍👩‍👧 **Para a família:** várias contas, várias pessoas a cuidar, registos partilhados entre os pais.
- 🔐 **Encriptado:** nomes, notas, medicamentos e documentos cifrados com AES-256-GCM; backups cifrados por inteiro.
- 🤖 **IA local:** lê relatórios de análises e responde a perguntas com um modelo na sua própria rede.
- 📈 **Tendências**, 💊 **medicação e stock**, 📄 **documentos lidos automaticamente**,
  ⌚ **Apple Health e Zepp/Amazfit**, 🆘 **cartão de emergência**, 🧒 **saúde infantil**
  (curvas da OMS, boletim de vacinas do SNS 24) e 🩺 **relatório para a consulta**.
- A aplicação está em **português de Portugal** e em inglês; cada pessoa escolhe o seu idioma.

### Instalar

Precisa do Docker (Docker Desktop ou OrbStack no Mac, Docker Engine em Linux). Num terminal:

```sh
git clone https://github.com/novasentinel-software/healthtracker.git health-tracker
cd health-tracker
./install.sh
```

O instalador faz algumas perguntas, cria chaves novas e arranca a aplicação; a
primeira conta criada fica como administradora. **Guarde uma cópia do
ficheiro `.env`** num gestor de palavras-passe: sem ele não é possível ler os
dados nem os backups.

**Atualizar:** em **Definições → Atualizações** (com backup antes e reversão
automática se a versão nova não arrancar), ou `./update.sh` nesta pasta.

**Licença:** todas as funcionalidades ficam abertas nos primeiros 7 dias. Depois,
uma chave de licença permite continuar a acrescentar registos e receber
atualizações; sem ela, tudo o que registou continua visível e exportável.
Contacto: **info@novasentinel.pt**.

---

<p align="center">
  <img src="assets/logo.svg" alt="" width="40"><br>
  <sub>Version 0.4.2 · © Novasentinel Software · All rights reserved · Todos os direitos reservados</sub><br>
  <sub>The screenshots show an invented family; no real person's data.</sub>
</p>
