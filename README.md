# Balena Cloud Apps
[![CI](https://github.com/b23prodtm/balena-cloud-apps/actions/workflows/ci.yml/badge.svg)](https://github.com/b23prodtm/balena-cloud-apps/actions/workflows/ci.yml)

Outil open-source, principalement en shell, pour préparer, construire et déployer des projets conteneurisés sur **balenaCloud / balenaOS** (Raspberry Pi, Intel NUC, etc.). Il fournit des commandes CLI installées dans le `PATH` par npm.

> **Sécurité d’abord :** plusieurs commandes modifient des fichiers, créent des commits, poussent des tags/images ou déploient. Lisez la section de la commande et ses limites avant usage. Chaque commande accepte `-h` ou `--help` en premier argument (pour `balena_deploy`, l’aide est aussi reconnue parmi les arguments). Les pages de manuel sont dans [`man/`](man/) et déclarées dans le champ `man` de `package.json` ; depuis un checkout, par exemple `man ./man/balena_deploy.1`.

## Installation

Prérequis selon les commandes utilisées : Bash, git, Docker/buildx, balena CLI, Python 3 pour `balena_prepare`, et un compte/authentification adaptés pour balenaCloud, Docker Hub ou git.

Dans un projet :

```bash
printf "%s\n" "nodeLinker: node-modules" | tee -a .yarnrc.yml
yarn add balena-cloud-apps
```

ou avec npm :

```bash
npm install balena-cloud-apps
```

Les binaires sont alors disponibles via `node_modules/.bin` (ou globalement si le paquet est installé globalement).

## Configuration d’un projet

Les templates utilisent des variables `%%NOM%%`, remplacées depuis `<arch>.env` et `common.env`. Ces fichiers `.env` sont **sourcés comme du shell** par `balena_deploy` : ne les utilisez qu’en confiance.

`common.env` définit notamment :

```env
BALENA_PROJECTS=(./service-web ./service-worker)
BALENA_PROJECTS_FLAGS=(BALENA_MACHINE_NAME)
```

Chaque architecture a son fichier, par exemple `armhf.env` :

```env
BALENA_ARCH=armhf
BALENA_MACHINE_NAME=raspberrypi3
IMG_TAG=latest
PRIMARY_HUB=moncompte/raspberrypi3
```

Architectures gérées par le filtre : `armhf`, `aarch64`, `x86_64`.

## Parcours usuels

### Bouton deploy one-click balenaCloud

Le bouton deploy lit le `docker-compose.yml` racine tel quel, sans filtre de substitution. Préparer puis vérifier :

```bash
balena_prepare . --no-commit
balena_check .
```

Sans `--no-commit`, `balena_prepare` committe les fichiers générés.

### Génération CLI par architecture, sans déployer

```bash
balena_deploy . armhf 3 0
balena_deploy . aarch64 --nobuild --exit
```

Attention : la génération écrase les fichiers par architecture et `docker-compose.yml`, et peut créer des commits automatiques. Travaillez sur un arbre git propre ou relisez le diff.

### Déploiement balenaCloud par CLI

```bash
balena login
balena_deploy . armhf 2 0
```

La commande demande de choisir une fleet. Vérifiez la fleet avant de confirmer.

### Build Docker local

```bash
docker_build . moncompte/monimage:latest armhf --load
docker_build . moncompte/monimage:latest aarch64 --push
```

Le contexte doit contenir `Dockerfile.<architecture saisie>`.

## Référence des commandes

### `auto_reboot`

Surveiller le redémarrage requis par dpkg et gérer le service associé.

```text
auto_reboot {start|stop|status|restart|install|uninstall}
auto_reboot -h|--help
```

**Description.** Service Debian/Ubuntu uniquement. `start` lance en arrière-plan une boucle qui attend `/run/reboot-required`, affiche le contenu éventuel de `/run/reboot-required.dpkgs`, puis exécute `reboot`. `install` copie le script vers `/etc/init.d/auto_reboot` et active le service systemd ; `uninstall` le désactive et supprime le fichier init. `status` lit `/run/auto_reboot.pid`.

**Options et arguments.** Aucune option hormis `-h`/`--help` en premier argument. Une action inconnue ou absente affiche l’usage historique.

**Comportement par défaut.** Configuration lue, si présents, dans `/etc/auto_reboot/auto_reboot.conf` puis `/usr/lib/systemd/system/auto_reboot.service.d/*.conf`. Ces fichiers sont sourcés comme du shell. Le répertoire de configuration et le répertoire systemd sont créés avant l’exécution de l’action.

**Exemples.**

```bash
sudo auto_reboot install
sudo auto_reboot start
auto_reboot status
```

**Effets de bord et limites.** Action système et potentiellement destructive : `start` peut redémarrer la machine sans confirmation dès que dpkg le demande. Droits root en pratique. Les fichiers de configuration sont du code shell et doivent être de confiance. `restart` suppose un PID valide ; `uninstall` ne supprime pas récursivement le répertoire systemd. Quand le script est invoqué directement sous le nom `auto_reboot.sh`, `install` cherche un frère nommé `auto_reboot` ; via le lien npm `auto_reboot`, ce nom existe.

**Code de sortie.** 0 en usage normal et pour une action inconnue ; 1 si `status` ne trouve pas le PID ; 3 hors Debian/Ubuntu. Les erreurs système peuvent interrompre le script (`set -eu`).

Manuel : [`man/auto_reboot.1`](man/auto_reboot.1).

### `balena_check`

Vérifier un compose racine comme le bouton deploy balenaCloud le lira.

```text
balena_check [projet|fichier-compose]
balena_check -h|--help
```

**Description.** Contrôle statique, sans substitution de template : placeholders `%%...%%`, valeurs `dockerfile:` non résolubles (`%%...%%` ou `Dockerfile.template`), blocs `secrets:`, ports interpolés `${...}` et absence de publication du port 80. Il ne parse pas le YAML et ne contacte pas balenaCloud.

**Options et arguments.** `projet` : répertoire contenant `docker-compose.yml`. `fichier-compose` : chemin direct. Seul le premier argument est utilisé ; les suivants sont ignorés.

**Comportement par défaut.** Sans argument, le répertoire courant (`.`) est utilisé.

**Exemples.**

```bash
balena_check
balena_check ./mon-projet
balena_check ./docker-compose.yml
```

**Effets de bord et limites.** Lecture seule. Les expressions régulières peuvent manquer des formes YAML inhabituelles ou signaler un texte en commentaire. Un résultat propre ne garantit ni le build ni le démarrage.

**Code de sortie.** 0 si aucun problème ; 1 si des problèmes sont trouvés ; 2 si la cible ou le compose est introuvable.

Manuel : [`man/balena_check.1`](man/balena_check.1).

### `balena_deploy`

Générer les fichiers par architecture et piloter build/déploiement balena ou Docker.

```text
balena_deploy <projet|fichier-du-projet> [architecture] [cible...] [--dry-run] [--no-ssh]
balena_deploy -h|--help
```

**Description.** Charge `<architecture>.env` et `common.env` (fichiers shell sourcés), substitue `%%BALENA_ARCH%%`, `%%BALENA_MACHINE_NAME%%` et les variables nommées par `BALENA_PROJECTS_FLAGS`, génère `docker-compose.<arch>`, copie ce compose vers `docker-compose.yml`, génère chaque `Dockerfile.<arch>` et `build.<arch>.sh`, lie les `.env`, commente/décommente les blocs cross-build/BuildKit/balena, puis exécute les cibles demandées dans l’ordre. Sans cible, il demande interactivement ; les cibles peuvent être enchaînées, par exemple `armhf 3 0`.

**Options et arguments.** Architectures : `1|arm32*|armv7l|armhf`, `2|arm64*|aarch64`, `3|amd64|x86_64|i386`. Cibles : `1|--local` (scan balena puis push vers l’appareil choisi), `2|--balena` (choix d’une fleet balena, ou repli `git push -uf balena branche:master`), `3|--nobuild` (génération seule), `4|--docker` (exécute `./build.<arch>.sh`), `5|--push` (`git push --recurse-submodules=on-demand`), `6|--build-deps` (images sous `deployment/images`), `0|--exit`. `--dry-run` affiche les commandes passées par `run_cmd`. `--no-ssh` évite ssh-agent/ssh-add.

**Comportement par défaut.** SSH activé par défaut : démarre ssh-agent si nécessaire et ajoute les clés privées trouvées sous `~/.ssh`. Architecture absente : question interactive, sauf `DEBIAN_FRONTEND=noninteractive` où `BALENA_ARCH` est relu dans `.env`. `BALENA_PROJECTS` définit les services ; `BALENA_PROJECTS_FLAGS` les variables substituées. `LOG` peut imposer le fichier journal.

**Exemples.**

```bash
balena_deploy . armhf 3 0
balena_deploy . aarch64 --nobuild --exit
balena_deploy . x86_64 --balena 0
balena_deploy --dry-run --no-ssh . armhf 3 0
```

**Effets de bord et limites.** Effets de bord importants : écrase les fichiers générés et `docker-compose.yml`, crée des liens `.env`/`common.env`, des fichiers `.sed` et sauvegardes `.x.old`, source les `.env` comme du shell, évalue les noms de flags, et `cross_build_start` fait `git commit -a` (tous les changements suivis) dans le projet et les sous-projets concernés. Les cibles local/balena/push/build-deps touchent le réseau et peuvent publier ou déployer ; le repli balena force le push. `--dry-run` n’est pas une simulation totale : journaux, `.sed`, redirections de génération et préparation SSH peuvent encore avoir lieu. Authentification balena/Docker/git requise selon la cible.

**Code de sortie.** 0 après `0|--exit` ou fin normale ; 1 pour usage/architecture/fichier d’architecture invalide ; autres codes propagés par les commandes (`set -Eeuo pipefail`), sauf erreurs explicitement tolérées.

Manuel : [`man/balena_deploy.1`](man/balena_deploy.1).

### `balena_prepare`

Préparer un projet pour le bouton deploy one-click de balenaCloud.

```text
balena_prepare [projet] [--no-commit]
balena_prepare -h|--help
```

**Description.** Pour armhf, aarch64 et x86_64, invoque `balena_deploy` afin de générer les fichiers par architecture. Si `docker-compose.template` existe, réécrit `docker-compose.yml` en retirant toutes les lignes `dockerfile:` et tous les blocs `secrets:` ; sinon conserve le compose existant. Lance ensuite `balena_check`. Par défaut, ajoute les compose/Dockerfile générés à l’index git et crée un commit s’il y a un changement.

**Options et arguments.** `projet` : répertoire cible. `--no-commit` : ne pas committer. Une option inconnue est rejetée. Si plusieurs répertoires sont donnés, le dernier gagne.

**Comportement par défaut.** Projet courant (`.`) et commit activé.

**Exemples.**

```bash
balena_prepare
balena_prepare ./mon-projet --no-commit
```

**Effets de bord et limites.** Modifie le projet et, sans `--no-commit`, crée un commit. Le retrait de `secrets:` change la sémantique : fournir les valeurs par variables de fleet/environnement. Les échecs des trois passes `balena_deploy` sont ignorés (`|| true`) ; seul `balena_check` décide du code final, donc vérifier les fichiers générés. Requiert `python3` et git pour le commit.

**Code de sortie.** 0 si `balena_check` passe ; 1 si des problèmes subsistent ; 2 pour usage/répertoire invalide ; autres erreurs propagées (`set -eu`).

Manuel : [`man/balena_prepare.1`](man/balena_prepare.1).

### `balena_secrets`

Lister, éditer ou transformer en fragments Dockerfile les secrets `.balena/secrets`.

```text
balena_secrets <projet> [-r|-e|-w] [-d <dossier>]
balena_secrets -h|--help
```

**Description.** Se place dans `<projet>` et lit les noms de fichiers de `.balena/secrets`. Sans option, affiche chaque secret masqué après ses trois premiers caractères. `-r` imprime un fragment `RUN --mount=type=secret,...` et des affectations lisant `/run/secrets/<nom>` ; `-e` ajoute `export` à ces affectations. `-w` demande pour chaque fichier s’il faut l’ouvrir dans `nano`.

**Options et arguments.** `-r`/`-R` : fragment de montage/lecture. `-e`/`-E` : même fragment avec `export`. `-w`/`-W` : édition interactive. `-d <dossier>`/`-D <dossier>` : change le dossier lu pour l’affichage final. `-h`/`--help` : aide. Les formes combinées commençant par ces lettres sont reconnues par motifs, par exemple `-re`.

**Comportement par défaut.** Dossier `.balena/secrets`, affichage masqué, aucun export.

**Exemples.**

```bash
balena_secrets .
balena_secrets . -r
balena_secrets . -e
balena_secrets . -w
```

**Effets de bord et limites.** Ne jamais committer les secrets. Même masqués, trois caractères sont divulgués à l’écran/journal. `-d` intervient après la collecte initiale des noms : il ne recharge pas la liste depuis le nouveau dossier, donc son usage est limité. `--mount`/`-m`, mentionnés dans l’ancien usage, ne sont pas implémentés. `-w` modifie les fichiers via `nano`. Le fragment généré doit être relu avant insertion dans un Dockerfile.

**Code de sortie.** 0 en usage normal et pour l’aide ; 1 si `.balena/secrets` est absent ou argument de lecture invalide ; autres erreurs propagées (`set -eu`).

Manuel : [`man/balena_secrets.1`](man/balena_secrets.1).

### `clone_project`

Copier le squelette deployment/env d’un projet balena dans le répertoire courant.

```text
clone_project <répertoire-parent>
clone_project -h|--help
```

**Description.** Vérifie `<répertoire-parent>/deployment`, copie ce dossier et les `*.env` du parent dans le répertoire courant, copie `docker-compose.yml` vers `docker-compose.template`, `Dockerfile` vers `Dockerfile.template`, puis copie `deploy.sh`. Tente ensuite `npm link balena-cloud-apps && npm update` si npm existe ; sinon tente `nvm install 19`.

**Options et arguments.** Un seul argument : le répertoire parent contenant `deployment/`, les `.env` et `deploy.sh`.

**Comportement par défaut.** Destination : répertoire courant. Aucune confirmation avant écrasement.

**Exemples.**

```bash
mkdir mon-projet && cd mon-projet
clone_project ../projet-modele
```

**Effets de bord et limites.** Écrase les fichiers de même nom dans le répertoire courant. Pas de `set -e` : une copie ou commande npm/nvm en échec n’arrête pas forcément la suite, donc vérifier le résultat. `npm link`/`npm update` et `nvm install` modifient l’environnement et peuvent utiliser le réseau. Le message historique parle de Node 19 ; ce n’est pas une garantie de compatibilité actuelle.

**Code de sortie.** 0 sans argument après affichage de l’usage et en fin normale ; 1 si `<parent>/deployment` est absent ; sinon souvent 0 malgré des erreurs intermédiaires.

Manuel : [`man/clone_project.1`](man/clone_project.1).

### `docker_build`

Construire une image Docker multi-architecture avec buildx.

```text
docker_build <contexte> <image[:tag]> <architecture> [-p|--push] [-l|--load] [-n|--dry-run]
docker_build -h|--help
```

**Description.** Mappe l’architecture vers une plateforme Docker, sélectionne ou crée le builder buildx `rootless-multiarch`, puis lance `docker buildx build --platform <plateforme> -f Dockerfile.<architecture> -t <image>:<tag> <contexte>`.

**Options et arguments.** Architectures : `amd64|x86_64` → `linux/amd64`, `arm64|aarch64` → `linux/arm64`, `armv7hf|armv7|armhf` → `linux/arm/v7`, `armv6|rpi` → `linux/arm/v6`. `-p|--push` pousse après build. `-l|--load` charge dans le daemon local. `-n|--dry-run` affiche la commande sans l’exécuter.

**Comportement par défaut.** Tag `latest` si absent. Sans `--push` ni `--load`, buildx peut ne produire qu’un cache de build. Builder `rootless-multiarch` créé/sélectionné automatiquement.

**Exemples.**

```bash
docker_build . moncompte/monimage:latest armhf
docker_build ./web moncompte/web:1.0 aarch64 --push
docker_build . monimage x86_64 --dry-run
```

**Effets de bord et limites.** Le nom de fichier est littéralement `Dockerfile.<architecture saisie>` : `amd64` cherche `Dockerfile.amd64`, pas `Dockerfile.x86_64` ; `arm64` cherche `Dockerfile.arm64`. Le parsing image/tag coupe au premier `:` et ne convient pas aux registres avec port ni aux digests. `--dry-run` inspecte/crée/sélectionne quand même le builder. `--push` publie et exige une authentification registry ; `--load` est limité aux builds mono-plateforme compatibles.

**Code de sortie.** 0 en succès/aide ; 1 pour usage, architecture ou option invalide ; sinon code de Docker/buildx propagé (`set -eu`).

Manuel : [`man/docker_build.1`](man/docker_build.1).

### `git_fix_issue`

Créer et basculer sur une branche `fix/issue-<numéro>`.

```text
git_fix_issue <numéro>
git_fix_issue -h|--help
```

**Description.** Source `init_functions` depuis le PATH, crée un journal, exécute `git branch fix/issue-<numéro>` puis `git checkout fix/issue-<numéro>` dans le dépôt courant.

**Options et arguments.** `<numéro>` : suffixe de branche, sans validation de format. `DEBUG` non nul affiche les arguments ; `LOG` peut imposer le journal.

**Comportement par défaut.** Branche créée depuis HEAD courant.

**Exemples.**

```bash
git_fix_issue 44
```

**Effets de bord et limites.** Modifie l’état git local. Si la branche existe ou si le checkout échoue, le script continue et peut annoncer une étape non réalisée ; vérifier `git branch --show-current`. Aucun commit, push ou lien GitHub n’est créé.

**Code de sortie.** 0 dans la plupart des cas, y compris numéro absent ou échec git toléré ; erreurs de sourcing possibles.

Manuel : [`man/git_fix_issue.1`](man/git_fix_issue.1).

### `git_fix_issue_close`

Quitter et supprimer de force une branche `fix/issue-<numéro>`, puis tirer la branche cible.

```text
git_fix_issue_close <numéro> <branche-cible>
git_fix_issue_close -h|--help
```

**Description.** Source `init_functions`, bascule sur `<branche-cible>`, supprime `fix/issue-<numéro>` avec `git branch -D`, puis exécute `git pull`.

**Options et arguments.** `<numéro>` : suffixe de la branche à supprimer. `<branche-cible>` : branche à rejoindre avant suppression. `DEBUG` et `LOG` comme `git_fix_issue`.

**Comportement par défaut.** Aucune branche cible par défaut : la fournir explicitement.

**Exemples.**

```bash
git_fix_issue_close 44 master
```

**Effets de bord et limites.** Destructif localement : `-D` supprime même une branche non mergée. `git pull` utilise le réseau et peut créer un merge/conflit. Les échecs git sont tolérés dans les messages ; vérifier branche, commits et état du dépôt. Ne ferme pas l’issue GitHub et ne supprime pas la branche distante.

**Code de sortie.** 0 dans la plupart des cas, y compris numéro absent ou échec git toléré ; erreurs de sourcing possibles.

Manuel : [`man/git_fix_issue_close.1`](man/git_fix_issue_close.1).

### `git_retag`

Recréer un tag local sur HEAD et pousser les tags.

```text
git_retag <tag>
git_retag -h|--help
```

**Description.** Exécute `git tag -d <tag>`, `git tag <tag>` sur HEAD, puis `git push --tags`. Si le push échoue, demande interactivement s’il faut forcer avec `git push --tags -f`.

**Options et arguments.** `<tag>` : nom exact, par exemple `v1.3.0`. Aucune option hormis l’aide.

**Comportement par défaut.** Tag recréé sur HEAD courant ; push de tous les tags locaux, pas seulement celui-ci.

**Exemples.**

```bash
git_retag v1.3.0
```

**Effets de bord et limites.** Destructif et réseau : déplace un tag existant et peut forcer tous les tags distants. Vérifier HEAD, remote et tags avant usage. Ne crée pas de GitHub Release et ne publie pas sur NPM.

**Code de sortie.** 0 sans argument après usage et en fin normale ; codes git propagés selon la dernière commande réussie/échouée.

Manuel : [`man/git_retag.1`](man/git_retag.1).

### `init_functions`

Bibliothèque shell de journalisation à sourcer ; aide si exécutée directement.

```text
. "$(command -v init_functions)"
init_functions -h|--help
```

**Description.** Définit `log_daemon_msg`, `log_progress_msg`, `log_success_msg`, `log_failure_msg`, `log_debug` et `new_log`. Utilise `systemd-cat` si le binaire et le socket journal existent, sinon un format horodaté sur stdout. `new_log` crée un fichier sous `/tmp/log/<script>/<date>.log` et affiche son chemin.

**Options et arguments.** Aucun argument fonctionnel en sourcing. `LOG_LEVEL=debug|info|warn|error` fixe le seuil ; `DEBUG=1` force `debug`. Exécutée directement avec `-h`/`--help`, affiche cette aide.

**Comportement par défaut.** Niveau `info`. Journal systemd si disponible, sinon stdout.

**Exemples.**

```bash
. "$(command -v init_functions)"
log_success_msg "terminé"
LOG="$(new_log)"
```

**Effets de bord et limites.** Ce n’est pas une commande métier : sourcer le fichier modifie l’environnement du shell appelant. Les arguments passés lors du sourcing par d’autres scripts ne sont pas interprétés. `new_log` ignore ses arguments et dérive le nom de `$0`.

**Code de sortie.** 0 en sourcing normal et pour l’aide directe ; `new_log` retourne 1 si le fichier journal ne peut pas être créé.

Manuel : [`man/init_functions.1`](man/init_functions.1).

### `post_install`

Initialiser le répertoire courant comme projet balena-cloud-apps.

```text
post_install
post_install -h|--help
```

**Description.** Rend l’arbre courant inscriptible (`chmod -R +w .`), exécute `npm init --yes`, `npm link balena-cloud-apps`, copie `node_modules/balena-cloud-apps/test/build/*.env` dans le répertoire courant, détecte les dossiers contenant `Dockerfile*`, réécrit `BALENA_PROJECTS` dans `common.env` (sauvegarde `common.env.old`) et affiche `common.env`.

**Options et arguments.** Aucun argument. `-h`/`--help` en premier argument affiche l’aide sans rien modifier.

**Comportement par défaut.** Répertoire courant, valeurs npm par défaut, projets détectés automatiquement.

**Exemples.**

```bash
cd mon-projet
post_install
```

**Effets de bord et limites.** Modifie permissions, `package.json`, liens npm et fichiers `.env` ; écrase les `.env` de même nom. Pas de `set -e` : vérifier chaque résultat. Suppose le paquet accessible via npm link et `common.env` copié. La détection peut inclure des dossiers non pertinents ou des doublons.

**Code de sortie.** 0 en fin normale, même si des étapes intermédiaires ont échoué ; vérifier les fichiers produits.

Manuel : [`man/post_install.1`](man/post_install.1).

### `update_templates`

Régénérer les templates pour armhf, x86_64 et aarch64, puis committer le compose racine.

```text
update_templates [projet]
update_templates -h|--help
```

**Description.** Pour chaque architecture `armhf`, `x86_64`, `aarch64`, appelle `balena_deploy <projet> <arch> 1 0 0` avec `0` sur stdin et sorties supprimées. Ajoute ensuite `<projet>/docker-compose.yml` à l’index git du répertoire courant et crée un commit `Updated Templates`.

**Options et arguments.** `projet` : répertoire cible, `.` par défaut.

**Comportement par défaut.** Trois architectures, commit git automatique du seul `docker-compose.yml`.

**Exemples.**

```bash
update_templates
update_templates ./mon-projet
```

**Effets de bord et limites.** La cible numérique `1` de `balena_deploy` est le mode local : génération, commits automatiques éventuels et scan/push local peuvent être tentés, malgré les sorties supprimées. Les échecs ne sont pas propagés proprement (pas de `set -e`) et les Dockerfile générés ne sont pas ajoutés par cette commande. Vérifier `git status`, les fichiers et le commit créé. Préférer `balena_prepare --no-commit` pour le bouton deploy, ou `balena_deploy <projet> <arch> 3 0` pour générer sans cible locale.

**Code de sortie.** Code de la dernière commande git en pratique ; peut être 0 malgré un échec de génération.

Manuel : [`man/update_templates.1`](man/update_templates.1).

## Publication et versions

Après fusion dans `master`, le workflow GitHub Actions `publish.yml` lance les tests, crée le tag `vX.Y.Z` et publie sur NPM en OIDC trusted publishing avec provenance. Si la PR modifie déjà `version` dans `package.json` (par exemple un incrément minor), cette version est publiée telle quelle ; sinon le workflow tente un incrément patch et le commit de bump.

Prérequis unique du propriétaire sur npmjs.com : déclarer le trusted publisher GitHub Actions du paquet `balena-cloud-apps` (utilisateur `b23prodtm`, dépôt `balena-cloud-apps`, workflow `publish.yml`). Sans cette déclaration, l’étape de publication échoue à l’authentification OIDC.

## Licence

Ce projet est un logiciel open-source sous **Apache License 2.0**.

- Identifiant SPDX : `Apache-2.0` (aussi déclaré dans `package.json`).
- Texte complet : [`LICENSE`](LICENSE).
- Attribution : [`NOTICE`](NOTICE).

Copyright Tiana Rakoto Arimanana. Licensed under the Apache License, Version 2.0 ; le logiciel est fourni « AS IS », sans garantie, dans les conditions du texte de licence.
