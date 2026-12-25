#!/usr/bin/env bash

print_help() {
  cat <<'EOF_BALENA_HELP'
Usage :
clone_project <répertoire-parent>
clone_project -h|--help

Copier le squelette deployment/env d’un projet balena dans le répertoire courant.

Description :
Vérifie `<répertoire-parent>/deployment`, copie ce dossier et les `*.env` du parent dans le répertoire courant, copie `docker-compose.yml` vers `docker-compose.template`, `Dockerfile` vers `Dockerfile.template`, puis copie `deploy.sh`. Tente ensuite `npm link balena-cloud-apps && npm update` si npm existe ; sinon tente `nvm install 19`.

Options et arguments :
Un seul argument : le répertoire parent contenant `deployment/`, les `.env` et `deploy.sh`.

Comportement par défaut :
Destination : répertoire courant. Aucune confirmation avant écrasement.

Exemples :
mkdir mon-projet && cd mon-projet
clone_project ../projet-modele

Effets de bord et limites :
Écrase les fichiers de même nom dans le répertoire courant. Pas de `set -e` : une copie ou commande npm/nvm en échec n’arrête pas forcément la suite, donc vérifier le résultat. `npm link`/`npm update` et `nvm install` modifient l’environnement et peuvent utiliser le réseau. Le message historique parle de Node 19 ; ce n’est pas une garantie de compatibilité actuelle.

Code de sortie :
0 sans argument après affichage de l’usage et en fin normale ; 1 si `<parent>/deployment` est absent ; sinon souvent 0 malgré des erreurs intermédiaires.

Licence : Apache-2.0. Page de manuel : man/clone_project.1
EOF_BALENA_HELP
}
case "${1:-}" in
  -h|--help)
    print_help
    exit 0
    ;;
esac

[ "$#" = 0 ] && printf "Usage: %s <up-directory-path>\n" "$0" && exit 0
PACKAGE_DIR="$1"

[ ! -d "$PACKAGE_DIR/deployment" ] && { printf "Directory not found %s/deployment!\n" "$PACKAGE_DIR" >&2; exit 1; }
printf "Extracting the Balena Cloud project files in %s...\n" "$(pwd)/deployment"
sleep 1
cp -Rv "$PACKAGE_DIR"/deployment .

cp -v "$PACKAGE_DIR"/*.env .

printf "Templating Docker and Compositing files...\n"
sleep 1
cp -v docker-compose.yml docker-compose.template
cp -v Dockerfile Dockerfile.template

printf "Copying deploy.sh file...\n"
sleep 1
cp -v "$PACKAGE_DIR"/deploy.sh .

printf "Processing files done.\n"

printf "Installing dependency balena-cloud-apps must be installed in version 19 !!\n"
sleep 1
if command -v npm >/dev/null 2>&1; then
  npm link balena-cloud-apps && npm update
else
  printf "NPMJS node not found,\n"
  sleep 1
  nvm install 19
fi

printf "You're ready to use balena-cloud-apps on this project, run ./deploy.sh !\n"
