#!/usr/bin/env bash

print_help() {
  cat <<'EOF_BALENA_HELP'
Usage :
git_retag <tag>
git_retag -h|--help

Recréer un tag local sur HEAD et pousser les tags.

Description :
Exécute `git tag -d <tag>`, `git tag <tag>` sur HEAD, puis `git push --tags`. Si le push échoue, demande interactivement s’il faut forcer avec `git push --tags -f`.

Options et arguments :
`<tag>` : nom exact, par exemple `v1.3.0`. Aucune option hormis l’aide.

Comportement par défaut :
Tag recréé sur HEAD courant ; push de tous les tags locaux, pas seulement celui-ci.

Exemples :
git_retag v1.3.0

Effets de bord et limites :
Destructif et réseau : déplace un tag existant et peut forcer tous les tags distants. Vérifier HEAD, remote et tags avant usage. Ne crée pas de GitHub Release et ne publie pas sur NPM.

Code de sortie :
0 sans argument après usage et en fin normale ; codes git propagés selon la dernière commande réussie/échouée.

Licence : Apache-2.0. Page de manuel : man/git_retag.1
EOF_BALENA_HELP
}
case "${1:-}" in
  -h|--help)
    print_help
    exit 0
    ;;
esac
if [ -z "$1" ]; then echo "Usage: $0 <v0.0.0>"; exit; fi
git tag -d "$1"
git tag "$1"
git push --tags || while true; do
  read -rp "git push --tags -f(orce) ? [y/n]" force
  case $force in
    Y|y) git push --tags -f; break;;
    N|n) break;;
    *);;
  esac
  sleep 1
done
