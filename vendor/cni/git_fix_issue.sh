#!/usr/bin/env bash

print_help() {
  cat <<'EOF_BALENA_HELP'
Usage :
git_fix_issue <numéro>
git_fix_issue -h|--help

Créer et basculer sur une branche `fix/issue-<numéro>`.

Description :
Source `init_functions` depuis le PATH, crée un journal, exécute `git branch fix/issue-<numéro>` puis `git checkout fix/issue-<numéro>` dans le dépôt courant.

Options et arguments :
`<numéro>` : suffixe de branche, sans validation de format. `DEBUG` non nul affiche les arguments ; `LOG` peut imposer le journal.

Comportement par défaut :
Branche créée depuis HEAD courant.

Exemples :
git_fix_issue 44

Effets de bord et limites :
Modifie l’état git local. Si la branche existe ou si le checkout échoue, le script continue et peut annoncer une étape non réalisée ; vérifier `git branch --show-current`. Aucun commit, push ou lien GitHub n’est créé.

Code de sortie :
0 dans la plupart des cas, y compris numéro absent ou échec git toléré ; erreurs de sourcing possibles.

Licence : Apache-2.0. Page de manuel : man/git_fix_issue.1
EOF_BALENA_HELP
}
case "${1:-}" in
  -h|--help)
    print_help
    exit 0
    ;;
esac
if [ -z "$1" ]; then
  echo "Missing argument issue number!"
else
  # shellcheck source=init_functions.sh
  . "$(command -v init_functions)" "${BASH_SOURCE[0]:-0}"
  [ "${DEBUG:-0}" != 0 ] && log_daemon_msg "passed args $*"

  printf "New issue fixture %s ...\n" "$1"
  LOG=${LOG:-"$(new_log)"}

  sleep 1

  if git branch fix/issue-"$1" >> "$LOG"; then
     printf "Branch created\n"
  fi
  printf "Jump on branch %s...\n" "fix/issue-$1"
  sleep 1
  if git checkout fix/issue-"$1" >> "$LOG"; then
     printf "Now fixing, add your files...\n"
  fi
fi
