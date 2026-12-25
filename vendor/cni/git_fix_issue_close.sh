#!/usr/bin/env bash

print_help() {
  cat <<'EOF_BALENA_HELP'
Usage :
git_fix_issue_close <numéro> <branche-cible>
git_fix_issue_close -h|--help

Quitter et supprimer de force une branche `fix/issue-<numéro>`, puis tirer la branche cible.

Description :
Source `init_functions`, bascule sur `<branche-cible>`, supprime `fix/issue-<numéro>` avec `git branch -D`, puis exécute `git pull`.

Options et arguments :
`<numéro>` : suffixe de la branche à supprimer. `<branche-cible>` : branche à rejoindre avant suppression. `DEBUG` et `LOG` comme `git_fix_issue`.

Comportement par défaut :
Aucune branche cible par défaut : la fournir explicitement.

Exemples :
git_fix_issue_close 44 master

Effets de bord et limites :
Destructif localement : `-D` supprime même une branche non mergée. `git pull` utilise le réseau et peut créer un merge/conflit. Les échecs git sont tolérés dans les messages ; vérifier branche, commits et état du dépôt. Ne ferme pas l’issue GitHub et ne supprime pas la branche distante.

Code de sortie :
0 dans la plupart des cas, y compris numéro absent ou échec git toléré ; erreurs de sourcing possibles.

Licence : Apache-2.0. Page de manuel : man/git_fix_issue_close.1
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

  LOG=${LOG:-"$(new_log)"}
  
  printf "Close fixture %s ...\n" "$1"
  sleep 1
  if git checkout "$2" >> "$LOG"; then
    printf "Switched to %s\n" "$2"
  fi
  printf "Delete branch %s\n" "fix/issue-$1"
  sleep 1
  if git branch -D fix/issue-"$1" >> "$LOG"; then
    printf "Branch was deleted !\n"
  fi
  printf "Pulling recent changes...\n"
  sleep 1
  if git pull >> "$LOG"; then
    printf "Done.\n"
  fi
fi
