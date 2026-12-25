#!/usr/bin/env bash

print_help() {
  cat <<'EOF_BALENA_HELP'
Usage :
update_templates [projet]
update_templates -h|--help

Régénérer les templates pour armhf, x86_64 et aarch64, puis committer le compose racine.

Description :
Pour chaque architecture `armhf`, `x86_64`, `aarch64`, appelle `balena_deploy <projet> <arch> 1 0 0` avec `0` sur stdin et sorties supprimées. Ajoute ensuite `<projet>/docker-compose.yml` à l’index git du répertoire courant et crée un commit `Updated Templates`.

Options et arguments :
`projet` : répertoire cible, `.` par défaut.

Comportement par défaut :
Trois architectures, commit git automatique du seul `docker-compose.yml`.

Exemples :
update_templates
update_templates ./mon-projet

Effets de bord et limites :
La cible numérique `1` de `balena_deploy` est le mode local : génération, commits automatiques éventuels et scan/push local peuvent être tentés, malgré les sorties supprimées. Les échecs ne sont pas propagés proprement (pas de `set -e`) et les Dockerfile générés ne sont pas ajoutés par cette commande. Vérifier `git status`, les fichiers et le commit créé. Préférer `balena_prepare --no-commit` pour le bouton deploy, ou `balena_deploy <projet> <arch> 3 0` pour générer sans cible locale.

Code de sortie :
Code de la dernière commande git en pratique ; peut être 0 malgré un échec de génération.

Licence : Apache-2.0. Page de manuel : man/update_templates.1
EOF_BALENA_HELP
}
case "${1:-}" in
  -h|--help)
    print_help
    exit 0
    ;;
esac

if [ "$#" -gt 0 ]; then
  dir="$1"
else
  dir="."
fi

ARC=(armhf x86_64 aarch64)

# Loop through the array and echo each value
for arch in "${ARC[@]}"; do
  printf "Updating templates, %s \n" "$arch"
  echo "0" | balena_deploy "$dir" "$arch" 1 0 0 2> /dev/null > /dev/null	
done

git add "$dir"/docker-compose.yml
git commit -m "Updated Templates"
