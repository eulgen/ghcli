#!/usr/bin/env bash
# ==============================================================================
# commands/cmd_explain.sh - Explication Pédagogique Assistée par IA
# Responsabilité : Expliquer en français limpide le diff en cours ou un commit passé.
# ==============================================================================

SHIP_ROOT="${SHIP_ROOT:-${GHCLI_ROOT:-$(cd -P "$(dirname "${BASH_SOURCE[0]}")/.." >/dev/null 2>&1 && pwd)}}"
# shellcheck source=lib/git_utils.sh
source "${SHIP_ROOT}/lib/git_utils.sh"
# shellcheck source=lib/ai_client.sh
source "${SHIP_ROOT}/lib/ai_client.sh"
# shellcheck source=lib/ui.sh
source "${SHIP_ROOT}/lib/ui.sh"

cmd_explain() {
    local target="${1:-}"

    if ! git_is_repo; then
        ui_error "Vous devez être dans un dépôt Git."
        return 1
    fi

    local context_label=""
    local diff_content=""

    if [[ -n "$target" ]]; then
        # Cible = commit hash ou référence Git
        if ! git rev-parse --verify "$target" >/dev/null 2>&1; then
            ui_error "Référence de commit invalide : '$target'"
            return 1
        fi
        local commit_header
        commit_header="$(git log -1 --pretty=format:"Commit %h par %an (%cr) : %s" "$target" 2>/dev/null)"
        context_label="$commit_header"
        diff_content="$(git show --unified=3 "$target" 2>/dev/null | head -n 450 || echo "")"
    else
        # Cible = modifications locales en cours
        context_label="Modifications locales de l'arbre de travail"
        if git_has_staged; then
            diff_content="$(git_get_cached_diff 450)"
        else
            diff_content="$(git diff --unified=3 2>/dev/null | head -n 450 || echo "")"
        fi
    fi

    if [[ -z "$diff_content" ]]; then
        ui_info "Aucune modification à expliquer."
        return 0
    fi

    ui_title "Explication des changements"
    echo -e "  ${COLOR_GRAY}Sujet :${COLOR_RESET} ${COLOR_BOLD}${context_label}${COLOR_RESET}"
    echo ""

    ui_spinner_start "L'IA analyse le code et formule l'explication..."
    local explanation
    explanation="$(ai_explain_changes "$context_label" "$diff_content")"
    ui_spinner_stop 0 "Explication prête"

    echo ""
    echo -e "${COLOR_BOLD}${COLOR_CYAN}── Résumé des Changements ──────────────────────────────────────${COLOR_RESET}"
    if [[ -n "$explanation" ]]; then
        echo -e "$explanation"
    else
        echo -e "  ${COLOR_YELLOW}Impossible de générer l'explication IA pour le moment.${COLOR_RESET}"
    fi
    echo -e "${COLOR_BOLD}${COLOR_CYAN}────────────────────────────────────────────────────────────────${COLOR_RESET}"
    echo ""
}

