#!/usr/bin/env bash

print_help() {
  cat <<'EOF_BALENA_HELP'
Usage :
post_install
post_install -h|--help

Initialiser le répertoire courant comme projet balena-cloud-apps.

Description :
Rend l’arbre courant inscriptible (`chmod -R +w .`), exécute `npm init --yes`, `npm link balena-cloud-apps`, copie `node_modules/balena-cloud-apps/test/build/*.env` dans le répertoire courant, détecte les dossiers contenant `Dockerfile*`, réécrit `BALENA_PROJECTS` dans `common.env` (sauvegarde `common.env.old`) et affiche `common.env`.

Options et arguments :
Aucun argument. `-h`/`--help` en premier argument affiche l’aide sans rien modifier.

Comportement par défaut :
Répertoire courant, valeurs npm par défaut, projets détectés automatiquement.

Exemples :
cd mon-projet
post_install

Effets de bord et limites :
Modifie permissions, `package.json`, liens npm et fichiers `.env` ; écrase les `.env` de même nom. Pas de `set -e` : vérifier chaque résultat. Suppose le paquet accessible via npm link et `common.env` copié. La détection peut inclure des dossiers non pertinents ou des doublons.

Code de sortie :
0 en fin normale, même si des étapes intermédiaires ont échoué ; vérifier les fichiers produits.

Licence : Apache-2.0. Page de manuel : man/post_install.1
EOF_BALENA_HELP
}
case "${1:-}" in
  -h|--help)
    print_help
    exit 0
    ;;
esac
chmod -R +w .
npm init --yes
npm link balena-cloud-apps
cp node_modules/balena-cloud-apps/test/build/*.env .
read -r -a BALENA_PROJECTS < <(find . -name "Dockerfile*" | awk -F"/Dockerfile" '{ print $1 }' | uniq | xargs)
printf "Found %s BALENA_PROJECTS(" "${#BALENA_PROJECTS}"
printf "%s " "${BALENA_PROJECTS[@]}"
printf " )\n"
sed -i.old -E -e "s#(BALENA_PROJECTS)=(.*))#\\1=\( ${BALENA_PROJECTS[*]} \) \#\\2#" common.env
cat common.env
printf "Ready to <( balena_deploy . \n"
