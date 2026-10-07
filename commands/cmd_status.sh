#!/usr/bin/env bash
# ==============================================================================
# commands/cmd_status.sh - Tableau de bord visuel de l'état du dépôt
# Responsabilité : Synthèse claire de la branche, de l'amont et de l'arbre Git.
# ==============================================================================

GHCLI_ROOT="${GHCLI_ROOT:-$(cd -P "$(dirname "${BASH_SOURCE[0]}")/.." >/dev/null 2>&1 && pwd)}"
# shellcheck source=lib/git_utils.sh
source "${GHCLI_ROOT}/lib/git_utils.sh"
# shellcheck source=lib/tracker.sh
source "${GHCLI_ROOT}/lib/tracker.sh"
# shellcheck source=lib/watcher.sh
source "${GHCLI_ROOT}/lib/watcher.sh"

cmd_status() {
    ui_title "Tableau de bord Git (Status)"

    if ! git_is_repo; then
        ui_error "Vous n'êtes pas dans un dépôt Git."
        return 1
    fi

    local current_branch
    current_branch="$(git_current_branch)"
    local remote_name
    remote_name="$(git_remote_name)"

    echo -e "  ${COLOR_BOLD}Branche active :${COLOR_RESET}   ${COLOR_CYAN}${current_branch}${COLOR_RESET}"
    echo -e "  ${COLOR_BOLD}Dépôt distant  :${COLOR_RESET}   ${COLOR_MAGENTA}${remote_name:-Aucun}${COLOR_RESET}"

    # Synchronisation / Écart avec le remote
    if [[ -n "$remote_name" ]] && git_has_upstream "$current_branch"; then
        local upstream="${current_branch}@{u}"
        local ahead behind
        ahead="$(git rev-list --count "${upstream}..${current_branch}" 2>/dev/null || echo 0)"
        behind="$(git rev-list --count "${current_branch}..${upstream}" 2>/dev/null || echo 0)"
        echo -e "  ${COLOR_BOLD}État de synchro:${COLOR_RESET}   Avance: ${COLOR_GREEN}${ahead}${COLOR_RESET} commit(s) | Retard: ${COLOR_YELLOW}${behind}${COLOR_RESET} commit(s)"
    else
        echo -e "  ${COLOR_BOLD}État de synchro:${COLOR_RESET}   ${COLOR_YELLOW}Pas de branche distante associée (upstream non défini)${COLOR_RESET}"
    fi

    # Dernier commit
    local last_commit_log
    last_commit_log="$(git log -1 --pretty=format:"%h - %s (%cr) <%an>" 2>/dev/null || echo "Aucun commit")"
    echo -e "  ${COLOR_BOLD}Dernier commit :${COLOR_RESET}   ${COLOR_GRAY}${last_commit_log}${COLOR_RESET}"

    ui_divider

    # Décompte des fichiers modifiés
    local staged_count unstaged_count untracked_count
    staged_count="$(git diff --cached --name-only 2>/dev/null | wc -l | tr -d ' ')"
    unstaged_count="$(git diff --name-only 2>/dev/null | wc -l | tr -d ' ')"
    untracked_count="$(git ls-files --others --exclude-standard 2>/dev/null | wc -l | tr -d ' ')"

    echo -e "${COLOR_BOLD}État de l'arbre de travail :${COLOR_RESET}"
    echo -e "  • Fichiers indexés (staged)       : ${COLOR_GREEN}${staged_count}${COLOR_RESET}"
    echo -e "  • Fichiers modifiés (unstaged)     : ${COLOR_YELLOW}${unstaged_count}${COLOR_RESET}"
    echo -e "  • Fichiers non suivis (untracked) : ${COLOR_RED}${untracked_count}${COLOR_RESET}"

    # Fichier de suivi ghcli
    local tracker_file
    tracker_file="$(tracker_file_path)"
    if [[ -f "$tracker_file" ]]; then
        local log_lines
        log_lines="$(wc -l < "$tracker_file" | tr -d ' ')"
        echo -e "  • Journal de suivi ghcli           : ${COLOR_CYAN}$(basename "$tracker_file")${COLOR_RESET} (${log_lines} lignes)"
    fi

    if watcher_is_running; then
        local w_pid
        w_pid="$(watcher_get_pid)"
        echo -e "  • Surveillance continue (watcher)  : ${COLOR_GREEN}Actif${COLOR_RESET} (PID: ${w_pid})"
    else
        echo -e "  • Surveillance continue (watcher)  : ${COLOR_YELLOW}Inactif${COLOR_RESET} (lancez 'ghcli init' ou 'ghcli watch start')"
    fi

    echo ""
    if [[ "$staged_count" -gt 0 || "$unstaged_count" -gt 0 || "$untracked_count" -gt 0 ]]; then
        ui_info "Pour enregistrer ces modifications : lancez 'ghcli commit'"
    else
        ui_success "L'arbre de travail est propre, aucun changement en attente."
    fi
}
