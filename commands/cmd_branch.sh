#!/usr/bin/env bash
# ==============================================================================
# commands/cmd_branch.sh - Gestionnaire et sélecteur interactif de branches
# Responsabilité : Lister, basculer ou créer des branches rapidement.
# ==============================================================================

SHIP_ROOT="${SHIP_ROOT:-${GHCLI_ROOT:-$(cd -P "$(dirname "${BASH_SOURCE[0]}")/.." >/dev/null 2>&1 && pwd)}}"
# shellcheck source=lib/git_utils.sh
source "${SHIP_ROOT}/lib/git_utils.sh"

cmd_branch() {
    ui_title "Gestionnaire interactif de branches"

    if ! git_is_repo; then
        ui_error "Vous n'êtes pas dans un dépôt Git."
        return 1
    fi

    local current_branch
    current_branch="$(git_current_branch)"

    # Récupérer les branches locales (triées par date de dernier commit)
    local branches=()
    while IFS= read -r b; do
        b="$(echo "$b" | tr -d ' *')"
        [[ -n "$b" ]] && branches+=("$b")
    done < <(git for-each-ref --sort=-committerdate refs/heads/ --format='%(refname:short)')

    if [[ ${#branches[@]} -eq 0 ]]; then
        ui_warn "Aucune branche locale trouvée."
        return 0
    fi

    local menu_options=()
    for b in "${branches[@]}"; do
        if [[ "$b" == "$current_branch" ]]; then
            menu_options+=("${b} (branche courante)")
        else
            menu_options+=("${b}")
        fi
    done
    local create_idx=${#menu_options[@]}
    menu_options+=("[+] Créer une nouvelle branche...")
    local cancel_idx=${#menu_options[@]}
    menu_options+=("[q] Quitter")

    local choice_idx
    if ! choice_idx="$(ui_menu_select "Sélectionnez une branche :" "${menu_options[@]}")"; then
        ui_info "Action annulée."
        return 0
    fi

    if [[ "$choice_idx" -eq "$cancel_idx" ]]; then
        ui_info "Action annulée."
        return 0
    elif [[ "$choice_idx" -eq "$create_idx" ]]; then
        local new_bname
        new_bname="$(ui_prompt "Nom de la nouvelle branche (ex: feat/auth)")"
        if [[ -z "$new_bname" ]]; then
            ui_error "Nom de branche invalide."
            return 1
        fi
        if git checkout -b "$new_bname"; then
            ui_success "Nouvelle branche '${new_bname}' créée et activée !"
        else
            ui_error "Échec de création de la branche."
            return 1
        fi
    else
        local target_branch="${branches[$choice_idx]}"
        if [[ "$target_branch" == "$current_branch" ]]; then
            ui_info "Vous êtes déjà sur la branche '${target_branch}'."
        else
            if git checkout "$target_branch"; then
                ui_success "Bascule réussie sur '${target_branch}'."
            else
                ui_error "Impossible de basculer sur '${target_branch}'."
                return 1
            fi
        fi
    fi
}
