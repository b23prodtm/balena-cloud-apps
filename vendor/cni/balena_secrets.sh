#!/bin/bash

set -eu
TOPDIR=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)

# Usage
usage() {
  cat <<'EOF_BALENA_HELP'
Usage :
balena_secrets <projet> [-r|-e|-w] [-d <dossier>]
balena_secrets -h|--help

Lister, éditer ou transformer en fragments Dockerfile les secrets `.balena/secrets`.

Description :
Se place dans `<projet>` et lit les noms de fichiers de `.balena/secrets`. Sans option, affiche chaque secret masqué après ses trois premiers caractères. `-r` imprime un fragment `RUN --mount=type=secret,...` et des affectations lisant `/run/secrets/<nom>` ; `-e` ajoute `export` à ces affectations. `-w` demande pour chaque fichier s’il faut l’ouvrir dans `nano`.

Options et arguments :
`-r`/`-R` : fragment de montage/lecture. `-e`/`-E` : même fragment avec `export`. `-w`/`-W` : édition interactive. `-d <dossier>`/`-D <dossier>` : change le dossier lu pour l’affichage final. `-h`/`--help` : aide. Les formes combinées commençant par ces lettres sont reconnues par motifs, par exemple `-re`.

Comportement par défaut :
Dossier `.balena/secrets`, affichage masqué, aucun export.

Exemples :
balena_secrets .
balena_secrets . -r
balena_secrets . -e
balena_secrets . -w

Effets de bord et limites :
Ne jamais committer les secrets. Même masqués, trois caractères sont divulgués à l’écran/journal. `-d` intervient après la collecte initiale des noms : il ne recharge pas la liste depuis le nouveau dossier, donc son usage est limité. `--mount`/`-m`, mentionnés dans l’ancien usage, ne sont pas implémentés. `-w` modifie les fichiers via `nano`. Le fragment généré doit être relu avant insertion dans un Dockerfile.

Code de sortie :
0 en usage normal et pour l’aide ; 1 si `.balena/secrets` est absent ou argument de lecture invalide ; autres erreurs propagées (`set -eu`).

Licence : Apache-2.0. Page de manuel : man/balena_secrets.1
EOF_BALENA_HELP
  exit 0
}

case "${1:-}" in
  -h|--help) usage ;;
esac

if [ "$#" -lt 1 ]; then
  usage
else
  cd "$1" || usage
  shift
fi

# Define the directory containing the secrets
SECRETS_DIR=".balena/secrets"

# Check if the secrets directory exists
if [[ ! -d "$SECRETS_DIR" ]]; then
    echo "Secrets directory not found!"
    exit 1
fi


# Array of secret files (basenames only) without using ls
secrets=()
for _f in "$SECRETS_DIR"/*; do
  [ -e "$_f" ] || continue
  secrets+=("$(basename "$_f")")
done

# Function to display current secrets
display_secrets() {
    echo "Current secrets:"
    for secret in "${secrets[@]}"; do
        echo "$secret: $(cut -c 1-3 "$SECRETS_DIR/$secret")****"
    done
    echo
}

# Function to edit a specific secret file
edit_secret() {
    local secret_file="$1"
    echo "Editing $secret_file..."
    nano "$secret_file"  # You can replace 'nano' with your preferred text editor
}

# prompt user input
prompt_user_input() {
  # Prompt user to edit each secret file
  for secret in "${secrets[@]}"; do
      read -r -p "Do you want to edit the secret file for $secret? (y/n): " choice
      if [[ "$choice" == "y" || "$choice" == "Y" ]]; then
          edit_secret "$SECRETS_DIR/$secret"
          echo "$secret file updated."
      else
          echo "No changes made to $secret file."
      fi
  done
}

# Read secrets from SECRETS_DIR and write to the output the cli
#   options: 
#      -x echo secrets (3 letters***)
#      -e export secrets
#      <directory> change directory for reading secrets
read_secrets() {
  exp=""; sep=""
  while [ "$#" -gt 0 ]; do case "$1" in
    -[rR]*);;
    -[eE]*)
      exp="export "
      ;;
    -[hH]*)
      usage
      ;;
    *)
      printf "%s\n" "$0 Wrong Argument: $1"
      exit 1
      ;;
  esac; shift; done
  printf "%s" "RUN " 
  for secret in "${secrets[@]}"; do
    printf "%s \\\\\n" "--mount=type=secret,id=${secret#*secret_}"
  done
  printf "%s\n" "### BALENA BEGIN"
  printf "%s \\\\\n" "# RUN"   
  printf "%s\n" "### BALENA END"
  for secret in "${secrets[@]}"; do
    secret=${secret#*secret_}
    printf "%s%s%s=\$(cat %s) \\\\\n" "$sep" "$exp" "${secret^^}" "/run/secrets/${secret}"
    sep="&& "
  done
}

# prints secrets VARIABLES="$(cat /run/secret/***)"
mount=""
while [ "$#" -gt 0 ]; do case "$1" in
  -[eERr]*)
    read_secrets "$@"
    exit 0
    ;;
  -[wW]*)
    prompt_user_input
    ;;
  -[dD]*)
    SECRETS_DIR=$2
    shift
    ;;
  -[hH]*|--help*)
    usage
    ;;
  *)
    printf "%s\n" "Wrong argument: $1"
    usage
    ;;
esac; shift; done

# Display current secrets
display_secrets
