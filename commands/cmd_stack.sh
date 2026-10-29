#!/usr/bin/env bash
# ==============================================================================
# commands/cmd_stack.sh - Empilement & Synchronisation de PRs (Stacked Diffs)
# Responsabilité : Gérer des chaînes de branches dépendantes et rebase en cascade.
# ==============================================================================

SHIP_ROOT="${SHIP_ROOT:-${GHCLI_ROOT:-$(cd -P "$(dirname "${BASH_SOURCE[0]}")/.." >/dev/null 2>&1 && pwd)}}"
# shellcheck source=lib/git_utils.sh
source "${SHIP_ROOT}/lib/git_utils.sh"
# shellcheck source=lib/ui.sh
source "${SHIP_ROOT}/lib/ui.sh"

STACK_FILE=".git/ship_stacks.tsv"

stack_record_parent() {
    local child="$1"
    local parent="$2"
    mkdir -p .git
    # Nettoyer l'ancienne entrée pour ce child s'il existait
    if [[ -f "$STACK_FILE" ]]; then
        grep -v "^${child}[[:space:]]" "$STACK_FILE" > "${STACK_FILE}.tmp" || true
        mv "${STACK_FILE}.tmp" "$STACK_FILE"
    fi
    echo -e "${child}\t${parent}" >> "$STACK_FILE"
}

stack_get_parent() {
    local child="$1"
    [[ -f "$STACK_FILE" ]] || return 1
    grep "^${child}[[:space:]]" "$STACK_FILE" | cut -f2 || true
}

stack_list() {
    ui_title "Chaîne des Branches Empilées (Stacked Diffs)"

    if [[ ! -f "$STACK_FILE" || ! -s "$STACK_FILE" ]]; then
        ui_info "Aucune stack de branches enregistrée."
        echo -e "  ${COLOR_GRAY}Créez une branche empilée avec :${COLOR_RESET} ${COLOR_CYAN}ship stack branch <nom>${COLOR_RESET}"
        return 0
    fi

    local current
    current="$(git_current_branch)"

    echo -e "${COLOR_GRAY}Arbre des dépendances :${COLOR_RESET}"
    echo ""

    while IFS=$'\t' read -r child parent; do
        [[ -z "$child" ]] && continue
        local active_marker="  "
        local color="${COLOR_GRAY}"
        if [[ "$child" == "$current" ]]; then
            active_marker="${COLOR_GREEN}➜ ${COLOR_RESET}"
            color="${COLOR_CYAN}${COLOR_BOLD}"
        fi
        echo -e "${active_marker}${COLOR_BLUE}${parent}${COLOR_RESET} ──▶ ${color}${child}${COLOR_RESET}"
    done < "$STACK_FILE"
    echo ""
}

stack_branch() {
    local branch_name="${1:-}"

    if ! git_is_repo; then
        ui_error "Vous devez être dans un dépôt Git."
        return 1
    fi

    local parent
    parent="$(git_current_branch)"

    if [[ -z "$branch_name" ]]; then
        branch_name="$(ui_prompt "Nom de la nouvelle branche empilée (au-dessus de ${parent})")"
    fi
    [[ -z "$branch_name" ]] && { ui_error "Nom requis."; return 1; }

    ui_spinner_start "Création de la branche empilée '${branch_name}' depuis '${parent}'..."
    git checkout -b "$branch_name" >/dev/null 2>&1
    local ret=$?
    ui_spinner_stop "$ret" ""

    if [[ $ret -eq 0 ]]; then
        stack_record_parent "$branch_name" "$parent"
        ui_success "Branche '${branch_name}' empilée sur '${parent}' !"
    else
        ui_error "Impossible de créer la branche '${branch_name}'."
        return 1
    fi
}

stack_sync() {
    ui_title "Synchronisation en Cascade de la Stack (Rebase)"

    if [[ ! -f "$STACK_FILE" || ! -s "$STACK_FILE" ]]; then
        ui_info "Aucune stack enregistrée."
        return 0
    fi

    local initial_branch
    initial_branch="$(git_current_branch)"

    ui_info "Propagation des modifications le long de la chaîne..."
    while IFS=$'\t' read -r child parent; do
        [[ -z "$child" ]] && continue
        echo -e "  ${COLOR_GRAY}Rebase de${COLOR_RESET} ${COLOR_CYAN}${child}${COLOR_RESET} ${COLOR_GRAY}sur${COLOR_RESET} ${COLOR_BLUE}${parent}${COLOR_RESET}..."
        git checkout "$child" >/dev/null 2>&1
        if ! git rebase "$parent" >/dev/null 2>&1; then
            ui_error "Conflit survenu lors du rebase de '${child}' sur '${parent}'."
            ui_info "Résolvez les conflits puis lancez 'git rebase --continue' ou 'ship resolve'."
            return 1
        fi
        ui_success "Branche '${child}' à jour."
    done < "$STACK_FILE"

    git checkout "$initial_branch" >/dev/null 2>&1
    ui_success "Toute la stack est parfaitement synchronisée !"
}

cmd_stack() {
    local subcmd="${1:-list}"
    shift || true

    case "$subcmd" in
        list|ls|status)
            stack_list
            ;;
        branch|create|add)
            stack_branch "${1:-}"
            ;;
        sync|rebase)
            stack_sync
            ;;
        *)
            stack_list
            ;;
    esac
}

