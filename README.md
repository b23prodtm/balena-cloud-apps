
# Balena Cloud Apps
[![CI](https://github.com/b23prodtm/balena-cloud-apps/actions/workflows/ci.yml/badge.svg)](https://github.com/b23prodtm/balena-cloud-apps/actions/workflows/ci.yml)

**Description**
Outil open-source en NodeJS pour faciliter le paramétrage et le déploiement de projets sur **Balena Cloud** (Raspberry Pi, Intel NUC, etc.). Ce module permet de packager des conteneurs pour des applications comme [balena-sound](https://github.com/balenalabs/balena-sound) ou [wifi-repeater](https://github.com/balenalabs-incubator/wifi-repeater).

---

## 📥 Installation

### Prérequis
- **[Balena-CLI](https://github.com/balena-io/balena-cli)** doit être installé sur la machine hôte.

### Installation du module
Dans votre projet, exécutez :
```bash
#!/usr/bin/env bash
cd application
printf "%s\n" "nodeLinker: node-modules" | tee -a .yarnrc.yml
yarn add balena-cloud-apps
```

---

## ⚙️ Configuration du projet

### 1. Variables de template
Les fichiers `Dockerfile.template` utilisent des variables au format `%%templates_var%%`, remplacées par les valeurs définies dans les fichiers `<arch>.env` (ex: `armhf.env`, `aarch64.env`, `x86_64.env`).

### 2. Initialisation des fichiers
Exécutez la commande suivante pour générer `package.json`, `common.env` et `<arch>.env` :
```bash
post_install
```
> ⚠️ **Note** : Cette commande analyse les sous-dossiers pour détecter les fichiers Docker et réinitialise les fichiers de configuration.

### 3. Configuration de l’environnement commun
Éditez le fichier **`common.env`** pour définir :
- Les chemins des projets Balena (`BALENA_PROJECTS`).
- Les flags spécifiques (`BALENA_PROJECTS_FLAGS`).

**Exemple :**
```env
# Chemins des projets Docker Compose
BALENA_PROJECTS=( MY/PATH MY/RELATIVE/PATH )
BALENA_PROJECTS_FLAGS=( BALENA_MACHINE_NAME MY_VARIABLE )
```

### 4. Définir les architectures
Créez un fichier par architecture (ex: `x86_64.env`) :
```env
BALENA_ARCH=x86_64
BALENA_MACHINE_NAME=intel-nuc
IMG_TAG=latest
PRIMARY_HUB=docker-hub-repo/container-service-image
```

---

## 🔨 Construction et déploiement

### 1. Authentification
Connectez-vous à Docker ou Balena :
```bash
docker login  # ou
balena login
```

### 2. Construction des dépendances
Utilisez la commande suivante pour construire les images Docker :
```bash
balena_deploy test/build/ 5
```
> ⚠️ **Choix de l’architecture** : Sélectionnez `ARM32`, `ARM64` ou `X86-64` (1, 2 ou 3).
> Les images sont poussées vers votre dépôt Docker (`$DOCKER_USER/<image>`).

### 3. Déploiement
- **Vers Balena Cloud** :
  ```bash
  balena_deploy .
  ```
- **En local** :
  ```bash
  docker_build . . <DOCKER_USER>/<IMAGE>:<TAG> <BALENA_ARCH>
  ```
- **Avec des arguments** :
  ```bash
  balena_deploy . x86_64 --nobuild --exit
  balena_deploy . armhf --balena
  ```

---

## 🔄 Mise à jour du projet après modifications

1. **Testez les modifications** :
   ```bash
   yarn test
   ```
   > Exécutez les tests locaux ou en CI pour valider les changements.

2. **Publication automatique** :
   > Après fusion d'une PR dans `master`, le workflow GitHub Actions
   > `.github/workflows/publish.yml` incrémente la version patch, crée le tag
   > `vX.Y.Z` et publie le paquet sur NPM en OIDC trusted publishing
   > (avec provenance). Tout échec de publication fait échouer le workflow.
   > Pour un incrément minor/major, modifiez `version` dans `package.json`
   > dans la PR : le workflow publiera alors cette version telle quelle.
   >
   > Prérequis unique (propriétaire du paquet, sur npmjs.com) : déclarer le
   > trusted publisher GitHub Actions du paquet `balena-cloud-apps`
   > (utilisateur `b23prodtm`, dépôt `balena-cloud-apps`, workflow
   > `publish.yml`). CircleCI n'est plus utilisé.

---
## 📜 Fonctions CLI
Toutes les commandes sont enregistrées dans `package.json` et disponibles dans le `PATH` après installation.

## Préparer un projet pour le bouton deploy balenaCloud

Le bouton deploy de balenaCloud lit le `docker-compose.yml` racine tel
quel, sans appliquer le filtre de substitution de balena-cloud-apps.
Deux commandes couvrent ce chemin :

- `balena_check [projet]` : vérifie le compose racine comme balenaCloud
  le lira (placeholders `%%...%%` restants, champ `dockerfile:` non
  résoluble, blocs `secrets:`, ports interpolés, absence de port 80).
- `balena_prepare [projet] [--no-commit]` : génère les
  `Dockerfile.armhf` / `Dockerfile.aarch64` / `Dockerfile.x86_64`,
  réécrit le compose racine sans `dockerfile:` ni `secrets:`, le valide
  avec `balena_check`, puis committe les fichiers générés.
