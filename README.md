# Health Tracker — instalação

Registos de saúde da família, guardados no seu próprio computador: sem nuvem,
sem contas em servidores de terceiros. Esta página tem só o que é preciso para
instalar e atualizar a aplicação; a aplicação em si vem numa imagem Docker
(`ghcr.io/novasentinel-software/health-tracker`).

Versão atual: **0.4.1**

## Instalar

Precisa do Docker (Docker Desktop ou OrbStack no Mac, Docker Engine em Linux).
Num terminal:

```sh
git clone https://github.com/novasentinel-software/health-tracker-install.git health-tracker
cd health-tracker
./install.sh
```

O instalador faz algumas perguntas, cria o ficheiro `.env` com chaves novas
e arranca a aplicação. **Guarde uma cópia do `.env`** num gestor de
palavras-passe: sem ele não é possível ler os dados nem os backups.

## Atualizar

Em **Definições → Atualizações**: a aplicação procura versões novas uma vez por
dia (ou quando carrega em "Procurar atualizações"), mostra o que mudou e só
instala quando confirma. Antes de instalar faz um backup completo; se a versão
nova não arrancar, a anterior volta sozinha, com os dados como estavam.

Sem o serviço de atualizações, no terminal, nesta pasta: `./update.sh`.

Mais pormenores (em inglês): [docs/INSTALL.md](docs/INSTALL.md) ·
[docs/UPGRADING.md](docs/UPGRADING.md) · [CHANGELOG.md](CHANGELOG.md)

---

# Health Tracker — installation

Your family's health records, kept on your own computer. Install with
`./install.sh` (Docker required); update from Settings → Updates, which
checks daily, shows what changed and installs only when you confirm — with a
backup first and an automatic rollback.

Todos os direitos reservados. All rights reserved.
