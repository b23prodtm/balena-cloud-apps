#!/usr/bin/env bash

print_help() {
  cat <<'EOF_BALENA_HELP'
Usage :
auto_reboot {start|stop|status|restart|install|uninstall}
auto_reboot -h|--help

Surveiller le redémarrage requis par dpkg et gérer le service associé.

Description :
Service Debian/Ubuntu uniquement. `start` lance en arrière-plan une boucle qui attend `/run/reboot-required`, affiche le contenu éventuel de `/run/reboot-required.dpkgs`, puis exécute `reboot`. `install` copie le script vers `/etc/init.d/auto_reboot` et active le service systemd ; `uninstall` le désactive et supprime le fichier init. `status` lit `/run/auto_reboot.pid`.

Options et arguments :
Aucune option hormis `-h`/`--help` en premier argument. Une action inconnue ou absente affiche l’usage historique.

Comportement par défaut :
Configuration lue, si présents, dans `/etc/auto_reboot/auto_reboot.conf` puis `/usr/lib/systemd/system/auto_reboot.service.d/*.conf`. Ces fichiers sont sourcés comme du shell. Le répertoire de configuration et le répertoire systemd sont créés avant l’exécution de l’action.

Exemples :
sudo auto_reboot install
sudo auto_reboot start
auto_reboot status

Effets de bord et limites :
Action système et potentiellement destructive : `start` peut redémarrer la machine sans confirmation dès que dpkg le demande. Droits root en pratique. Les fichiers de configuration sont du code shell et doivent être de confiance. `restart` suppose un PID valide ; `uninstall` ne supprime pas récursivement le répertoire systemd. Quand le script est invoqué directement sous le nom `auto_reboot.sh`, `install` cherche un frère nommé `auto_reboot` ; via le lien npm `auto_reboot`, ce nom existe.

Code de sortie :
0 en usage normal et pour une action inconnue ; 1 si `status` ne trouve pas le PID ; 3 hors Debian/Ubuntu. Les erreurs système peuvent interrompre le script (`set -eu`).

Licence : Apache-2.0. Page de manuel : man/auto_reboot.1
EOF_BALENA_HELP
}
case "${1:-}" in
  -h|--help)
    print_help
    exit 0
    ;;
esac

### BEGIN INIT INFO
# Provides:          Auto_Reboot
# Required-Start:
# Required-Stop:
# Should-Start:
# Default-Start:     2 3 4 5
# Default-Stop:
# Short-Description: Auto Reboot Service
# Description:       Check if the system dpkg need a restart and send corresponding signal.
### END INIT INFO

set -eu
# Support Debian/Ubuntu only
if [ ! -f /etc/os-release ]; then
    printf "%s\n" "This script only made for Debian and Ubuntu linux" >&2
    exit 3
fi
# shellcheck disable=SC1091
. /etc/os-release || true
if [ "${ID:-}" != "debian" ] && [ "${ID:-}" != "ubuntu" ]; then
    printf "%s\n" "This script only made for Debian and Ubuntu linux" >&2
    exit 3
fi

PATH=/usr/local/sbin:/usr/local/bin:/sbin:/bin:/usr/sbin:/usr/bin
SVC_NAME=auto_reboot
DAEMON_CF="/etc/$SVC_NAME/$SVC_NAME.conf"
DAEMON_SVC="/usr/lib/systemd/system/$SVC_NAME.service.d/"
# shellcheck disable=SC1091
. /lib/lsb/init-functions

[ -f "$DAEMON_CF" ] || mkdir -p "$(dirname "$DAEMON_CF")"
[ -f "$DAEMON_CF" ] || touch "$DAEMON_CF"
[ -d "$DAEMON_SVC" ] || mkdir -p "$DAEMON_SVC"

banner=( "" "[services.d] $DAEMON_SVC" "" ); log_daemon_msg "%s\n" "${banner[@]}"

DAEMON_CF="$DAEMON_CF $(find "$DAEMON_SVC" -name "*.conf")"
for cnf in $DAEMON_CF; do
  # shellcheck disable=SC1090
  . "$cnf"
done
[ -z "${scriptsd:-}" ] && scriptsd="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
usage=("" \
"Usage: $0 {start|stop|status|restart|install|uninstall}" \
"" \
"Definition: Silently reboot when the system claims:" \
"            *** System restart required ***" \
"")
function install() {
  cp -f "${scriptsd}/$SVC_NAME" "/etc/init.d/$SVC_NAME"
  chmod +x "/etc/init.d/$SVC_NAME"
  systemctl enable "$SVC_NAME"
}
function uninstall() {
  systemctl disable "$SVC_NAME"
  rm -f "/etc/init.d/$SVC_NAME" "$DAEMON_SVC"
}
function start() {
  bash -c "while [ ! -f /run/reboot-required ]; do sleep 30; done; cat /run/reboot-required.dpkgs 2> /dev/null; reboot" &
  echo $! > "/run/$SVC_NAME.pid"
}
function stop() {
  kill "$(cat "/run/$SVC_NAME.pid")"
  rm "/run/$SVC_NAME.pid"
}
function status() {
  if [ -e "/run/$SVC_NAME.pid" ]; then
    echo "$SVC_NAME is running, pid=$(cat "/run/$SVC_NAME.pid")"
  else
    echo "$SVC_NAME is NOT running"
    exit 1
  fi
}
case "$1" in
    start)
       start
       ;;
    stop)
       stop
       ;;
    restart)
       stop
       start
       ;;
    status)
# code to check status of app comes here
# example: status program_name
       status
       ;;
    install)
       install
       ;;
    uninstall)
       uninstall
       ;;
    *)
       printf "%s\n" "${usage[@]}"
       ;;
esac
exit 0
