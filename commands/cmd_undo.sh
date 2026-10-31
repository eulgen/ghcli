#!/usr/bin/env bash
# ==============================================================================
# commands/cmd_undo.sh - Annulation sécurisée du dernier commit
# Responsabilité : Annule le dernier commit tout en conservant les fichiers modifiés.
# ==============================================================================

SHIP_ROOT="${SHIP_ROOT:-${GHCLI_ROOT:-$(cd -P "$(dirname "${BASH_SOURCE[0]}")/.." >/dev/null 2>&1 && pwd)}}"
# shellcheck source=lib/git_utils.sh
source "${SHIP_ROOT}/lib/git_utils.sh"
# shellcheck source=lib/tracker.sh
source "${SHIP_ROOT}/lib/tracker.sh"

cmd_undo() {
    ui_title "Annulation du dernier commit (Undo)"

    if ! git_is_repo; then
        ui_error "Vous n'êtes pas dans un dépôt Git."
        return 1
    fi

    # Vérifier s'il y a un commit à annuler
    local last_hash last_msg
    last_hash="$(git log -1 --pretty=format:"%h" 2>/dev/null || true)"
    last_msg="$(git log -1 --pretty=format:"%s" 2>/dev/null || true)"

    if [[ -z "$last_hash" ]]; then
        ui_warn "Aucun commit présent dans ce dépôt."
        return 0
    fi

    echo -e "${COLOR_BOLD}Commit concerné :${COLOR_RESET}"
    echo -e "  • Identifiant : ${COLOR_YELLOW}${last_hash}${COLOR_RESET}"
    echo -e "  • Message     : ${COLOR_CYAN}${last_msg}${COLOR_RESET}"
    echo ""

    if ! ui_confirm "Voulez-vous annuler ce commit et garder les modifications dans votre espace de travail ?" "Y"; then
        ui_info "Opération annulée."
        return 0
    fi

    # Vérifier s'il s'agit du commit racine (unique commit)
    if git rev-parse --verify HEAD~1 >/dev/null 2>&1; then
        git reset --soft HEAD~1
    else
        git update-ref -d HEAD
    fi

    ui_success "Le commit a été annulé avec succès !"
    ui_info "Toutes les modifications sont conservées dans votre espace de travail (staged)."
    
    # Mettre à jour le journal de modifications ship
    tracker_update_status
}
