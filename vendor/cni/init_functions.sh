#!/usr/bin/env bash
# Portable logging library with systemd autodetect

if [ "${BASH_SOURCE[0]:-$0}" = "$0" ]; then
  case "${1:-}" in
    -h|--help)
      cat <<'EOF_BALENA_HELP'
Usage :
. "$(command -v init_functions)"
init_functions -h|--help

Bibliothèque shell de journalisation à sourcer ; aide si exécutée directement.

Description :
Définit `log_daemon_msg`, `log_progress_msg`, `log_success_msg`, `log_failure_msg`, `log_debug` et `new_log`. Utilise `systemd-cat` si le binaire et le socket journal existent, sinon un format horodaté sur stdout. `new_log` crée un fichier sous `/tmp/log/<script>/<date>.log` et affiche son chemin.

Options et arguments :
Aucun argument fonctionnel en sourcing. `LOG_LEVEL=debug|info|warn|error` fixe le seuil ; `DEBUG=1` force `debug`. Exécutée directement avec `-h`/`--help`, affiche cette aide.

Comportement par défaut :
Niveau `info`. Journal systemd si disponible, sinon stdout.

Exemples :
. "$(command -v init_functions)"
log_success_msg "terminé"
LOG="$(new_log)"

Effets de bord et limites :
Ce n’est pas une commande métier : sourcer le fichier modifie l’environnement du shell appelant. Les arguments passés lors du sourcing par d’autres scripts ne sont pas interprétés. `new_log` ignore ses arguments et dérive le nom de `$0`.

Code de sortie :
0 en sourcing normal et pour l’aide directe ; `new_log` retourne 1 si le fichier journal ne peut pas être créé.

Licence : Apache-2.0. Page de manuel : man/init_functions.1
EOF_BALENA_HELP
      exit 0
      ;;
  esac
fi

# ---------------------------------------------------------------------------
# LOG LEVELS
# ---------------------------------------------------------------------------

LOG_LEVEL="${LOG_LEVEL:-info}"

# If DEBUG=1, force log level to debug
if [ "${DEBUG:-0}" = "1" ]; then
    LOG_LEVEL="debug"
fi

# Map log levels to numeric values
__log_level_num() {
    case "$1" in
        debug) echo 0 ;;
        info)  echo 1 ;;
        warn)  echo 2 ;;
        error) echo 3 ;;
        *)     echo 1 ;; # default to info
    esac
}

CURRENT_LEVEL_NUM="$(__log_level_num "$LOG_LEVEL")"

# ---------------------------------------------------------------------------
# SYSTEMD DETECTION
# ---------------------------------------------------------------------------

# Use systemd only if binary exists and journal socket is available
if command -v systemd-cat >/dev/null 2>&1 && [ -S /run/systemd/journal/socket ]; then
    __USE_SYSTEMD=1
else
    __USE_SYSTEMD=0
fi

# ---------------------------------------------------------------------------
# CORE LOGGER
# ---------------------------------------------------------------------------

__log() {
    local level="$1"; shift
    local msg="$*"

    local level_num
    level_num="$(__log_level_num "$level")"

    # Skip messages below current log level
    if [ "$level_num" -lt "$CURRENT_LEVEL_NUM" ]; then
        return 0
    fi

    if [ "$__USE_SYSTEMD" -eq 1 ]; then
        # systemd logging
        # Normalize level for systemd and send message via stdin
        case "$level" in
            warn) sd_level=warning ;;
            error) sd_level=err ;;
            *) sd_level="$level" ;;
        esac
        printf "%s\n" "$msg" | systemd-cat --priority="$sd_level" --identifier="$(basename "$0")"
    else
        # portable fallback
        printf "[%s] %s: %s\n" "$(date +%H:%M:%S)" "$level" "$msg"
    fi
}

# ---------------------------------------------------------------------------
# PUBLIC API (backward compatible)
# ---------------------------------------------------------------------------

log_daemon_msg()   { __log info  "$*"; }
log_progress_msg() { __log info  "$*"; }
log_success_msg()  { __log info  "$*"; echo "[SUCCESS] $*"; }
log_failure_msg()  { __log error "$*"; echo "[FAILURE] $*"; }

# Debug logging
log_debug() { __log debug "$*"; }

# ---------------------------------------------------------------------------
# LOG FILE SUPPORT (optional)
# ---------------------------------------------------------------------------

new_log() {
    local script_name
    script_name="$(basename "$0")"

    LOG="/tmp/log/${script_name#.*}/$(date +%Y%m%d_%H%M%S).log"
    mkdir -p "$(dirname "$LOG")"

    touch "$LOG" || {
        __log error "Failed to create log file: $LOG"
        return 1
    }
    # return file path
    printf "%s\n" "$LOG"
}
