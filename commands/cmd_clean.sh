#!/usr/bin/env bash
# ==============================================================================
# commands/cmd_clean.sh - Nettoyage des branches locales déjà fusionnées
# Responsabilité : Détecte et supprime les branches locales devenues obsolètes.
# ==============================================================================

SHIP_ROOT="${SHIP_ROOT:-${GHCLI_ROOT:-$(cd -P "$(dirname "${BASH_SOURCE[0]}")/.." >/dev/null 2>&1 && pwd)}}"
# shellcheck source=lib/git_utils.sh
source "${SHIP_ROOT}/lib/git_utils.sh"

cmd_clean() {
    ui_title "Nettoyage des branches locales fusionnées (Clean)"

    if ! git_is_repo; then
        ui_error "Vous n'êtes pas dans un dépôt Git."
        return 1
    fi

    local current_branch
    current_branch="$(git_current_branch)"

    # Déterminer la branche principale (main ou master)
    local main_branch="main"
    if git rev-parse --verify master >/dev/null 2>&1; then
        main_branch="master"
    fi

    # Trouver les branches fusionnées dans la branche principale
    local merged_branches=()
    while IFS= read -r b; do
        b="$(echo "$b" | tr -d ' *')"
        if [[ -n "$b" && "$b" != "$main_branch" && "$b" != "$current_branch" && "$b" != "production" ]]; then
            merged_branches+=("$b")
        fi
    done < <(git branch --merged "$main_branch" 2>/dev/null)

    if [[ ${#merged_branches[@]} -eq 0 ]]; then
        ui_success "Aucune branche locale obsolète à nettoyer. Tout est propre !"
        return 0
    fi

    echo -e "${COLOR_BOLD}Branches locales déjà fusionnées dans '${main_branch}' :${COLOR_RESET}"
    for b in "${merged_branches[@]}"; do
        echo -e "  • ${COLOR_YELLOW}${b}${COLOR_RESET}"
    done
    echo ""

    if ui_confirm "Confirmez-vous la suppression de ces ${#merged_branches[@]} branche(s) locale(s) ?" "Y"; then
        for b in "${merged_branches[@]}"; do
            if git branch -d "$b"; then
                ui_success "Branche '${b}' supprimée."
            else
                ui_warn "Impossible de supprimer '${b}' sans forcer."
            fi
        done
        ui_divider
        ui_success "Nettoyage terminé avec succès !"
    else
        ui_info "Nettoyage annulé."
    fi
}
