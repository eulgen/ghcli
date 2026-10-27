#!/usr/bin/env bash
# ==============================================================================
# commands/cmd_watch.sh - Commande de contrôle du démon de surveillance
# Responsabilité : Démarrage, arrêt, redémarrage et affichage du statut.
# ==============================================================================

SHIP_ROOT="${SHIP_ROOT:-${GHCLI_ROOT:-$(cd -P "$(dirname "${BASH_SOURCE[0]}")/.." >/dev/null 2>&1 && pwd)}}"
# shellcheck source=lib/ui.sh
source "${SHIP_ROOT}/lib/ui.sh"
# shellcheck source=lib/watcher.sh
source "${SHIP_ROOT}/lib/watcher.sh"
# shellcheck source=lib/tracker.sh
source "${SHIP_ROOT}/lib/tracker.sh"

cmd_watch() {
    local action="${1:-status}"

    case "$action" in
        start)
            ui_title "Démarrage de la surveillance continue"
            watcher_start
            ;;
        stop)
            ui_title "Arrêt de la surveillance continue"
            watcher_stop
            ;;
        restart)
            ui_title "Redémarrage de la surveillance continue"
            watcher_restart
            ;;
        status|"")
            ui_title "Statut de la surveillance continue"
            watcher_status
            ;;
        log)
            ui_title "Contenu du journal de suivi"
            tracker_read
            ;;
        *)
            ui_error "Action inconnue pour watch : '$action'"
            echo "Usage: ship watch [start|stop|restart|status|log]"
            return 1
            ;;
    esac
}
