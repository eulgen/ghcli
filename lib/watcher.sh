#!/usr/bin/env bash
# ==============================================================================
# lib/watcher.sh - Gestion et contrôle du démon de surveillance continue
# Responsabilité : Démarrage, arrêt, statut et cycle de vie du watcher.
# ==============================================================================

SHIP_ROOT="${SHIP_ROOT:-${GHCLI_ROOT:-$(cd -P "$(dirname "${BASH_SOURCE[0]}")/.." >/dev/null 2>&1 && pwd)}}"
# shellcheck source=lib/tracker.sh
source "${SHIP_ROOT}/lib/tracker.sh"
# shellcheck source=lib/ui.sh
source "${SHIP_ROOT}/lib/ui.sh"

WATCHER_PID_FILENAME=".ship_watcher.pid"

watcher_pid_file() {
    local root_dir
    root_dir="$(tracker_get_root)"
    echo "${root_dir}/${WATCHER_PID_FILENAME}"
}

watcher_get_pid() {
    local pid_file
    pid_file="$(watcher_pid_file)"
    if [[ -f "$pid_file" ]]; then
        local pid
        pid="$(tr -d ' ' < "$pid_file" 2>/dev/null || echo "")"
        if [[ -n "$pid" ]] && kill -0 "$pid" 2>/dev/null; then
            echo "$pid"
            return 0
        else
            # Nettoyage d'un PID obsolète ou tué
            rm -f "$pid_file" 2>/dev/null || true
        fi
    fi
    echo ""
}

watcher_is_running() {
    local pid
    pid="$(watcher_get_pid)"
    [[ -n "$pid" ]]
}

watcher_start() {
    local root_dir
    root_dir="$(tracker_get_root)"

    if ! git_is_repo 2>/dev/null && ! git -C "$root_dir" rev-parse --is-inside-work-tree >/dev/null 2>&1; then
        ui_error "Impossible de démarrer la surveillance : ce répertoire n'est pas un dépôt Git."
        return 1
    fi

    if watcher_is_running; then
        local existing_pid
        existing_pid="$(watcher_get_pid)"
        ui_info "La surveillance continue est déjà active (PID: ${existing_pid})."
        return 0
    fi

    local daemon_script="${SHIP_ROOT}/lib/watcher_daemon.sh"
    if [[ ! -f "$daemon_script" ]]; then
        ui_error "Script du démon introuvable : ${daemon_script}"
        return 1
    fi

    chmod +x "$daemon_script" 2>/dev/null || true

    # Lancement détaché en arrière-plan (setsid sous Linux ou nohup en repli)
    if command -v setsid >/dev/null 2>&1; then
        setsid -f bash "$daemon_script" "$root_dir" >/dev/null 2>&1 < /dev/null
    else
        nohup bash "$daemon_script" "$root_dir" >/dev/null 2>&1 < /dev/null &
        local new_pid=$!
        disown "$new_pid" 2>/dev/null || true
    fi

    sleep 0.3

    if watcher_is_running; then
        local pid
        pid="$(watcher_get_pid)"
        ui_success "Surveillance continue activée en arrière-plan (PID: ${pid})."
        ui_info "Toute modification de fichier sera directement consignée dans '${TRACKER_FILENAME}'."
        return 0
    else
        ui_warn "Le démon de surveillance n'a pas pu démarrer."
        return 1
    fi
}

watcher_stop() {
    local pid
    pid="$(watcher_get_pid)"

    if [[ -z "$pid" ]]; then
        ui_info "Aucun démon de surveillance n'est actuellement actif."
        rm -f "$(watcher_pid_file)" 2>/dev/null || true
        return 0
    fi

    kill "$pid" 2>/dev/null || true

    local count=0
    while kill -0 "$pid" 2>/dev/null && [[ $count -lt 10 ]]; do
        sleep 0.1
        count=$((count + 1))
    done

    if kill -0 "$pid" 2>/dev/null; then
        kill -9 "$pid" 2>/dev/null || true
    fi

    rm -f "$(watcher_pid_file)" 2>/dev/null || true
    ui_success "Surveillance continue arrêtée avec succès (PID: ${pid})."
}

watcher_restart() {
    ui_info "Redémarrage de la surveillance continue..."
    watcher_stop
    sleep 0.2
    watcher_start
}

watcher_status() {
    local pid
    pid="$(watcher_get_pid)"

    if [[ -n "$pid" ]]; then
        ui_success "Le watcher est ACTIF (PID: ${pid})."
        echo -e "  • Fichier journal : ${COLOR_CYAN}$(tracker_file_path)${COLOR_RESET}"
        echo -e "  • Processus PID   : ${COLOR_GREEN}${pid}${COLOR_RESET}"
        if command -v inotifywait >/dev/null 2>&1; then
            echo -e "  • Moteur          : ${COLOR_BLUE}Événements noyau Linux (inotifywait)${COLOR_RESET}"
        else
            echo -e "  • Moteur          : ${COLOR_BLUE}Vérification dynamique périodique (1.5s)${COLOR_RESET}"
        fi
    else
        ui_warn "Le watcher est INACTIF."
        echo "Pour lancer la surveillance : 'ship watch start' ou 'ship init'"
    fi
}
