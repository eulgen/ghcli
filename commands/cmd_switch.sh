#!/usr/bin/env bash
# ==============================================================================
# commands/cmd_switch.sh - Commutation Fluide de Branches avec Auto-Stash
# Responsabilité : Changer de branche sans friction en préservant le travail en cours.
# ==============================================================================

SHIP_ROOT="${SHIP_ROOT:-${GHCLI_ROOT:-$(cd -P "$(dirname "${BASH_SOURCE[0]}")/.." >/dev/null 2>&1 && pwd)}}"
# shellcheck source=lib/git_utils.sh
source "${SHIP_ROOT}/lib/git_utils.sh"
# shellcheck source=lib/ui.sh
source "${SHIP_ROOT}/lib/ui.sh"

cmd_switch() {
    local target_branch="${1:-}"

    if ! git_is_repo; then
        ui_error "Vous devez être dans un dépôt Git."
        return 1
    fi

    local current_branch
    current_branch="$(git_current_branch)"

    if [[ -z "$target_branch" ]]; then
        ui_title "Changer de branche Git (Smart Switch)"

        local branches=()
        while IFS= read -r b; do
            b="$(echo "$b" | tr -d ' *')"
            [[ -n "$b" && "$b" != "$current_branch" ]] && branches+=("$b")
        done < <(git branch --sort=-committerdate 2>/dev/null)

        if [[ ${#branches[@]} -eq 0 ]]; then
            ui_info "Aucune autre branche locale disponible."
            return 0
        fi

        local choice_idx
        if ! choice_idx="$(ui_menu_select "Sélectionnez la branche de destination :" "${branches[@]}")"; then
            ui_info "Changement de branche annulé."
            return 0
        fi
        target_branch="${branches[$choice_idx]}"
    fi

    if [[ "$target_branch" == "$current_branch" ]]; then
        ui_info "Vous êtes déjà sur la branche '${target_branch}'."
        return 0
    fi

    # Vérification des modifications non commitées
    local has_changes=0
    if git_has_staged || git_has_unstaged; then
        has_changes=1
    fi

    local stash_name="ship-switch-${current_branch}"
    if [[ $has_changes -eq 1 ]]; then
        ui_info "Modifications en cours détectées. Sauvegarde automatique dans le stash..."
        git stash push -u -m "$stash_name" >/dev/null 2>&1 || git stash push -m "$stash_name" >/dev/null 2>&1
        ui_success "Modifications de '${current_branch}' mises de côté en toute sécurité."
    fi

    # Bascule sur la branche cible
    ui_info "Bascule vers '${target_branch}'..."
    if git checkout "$target_branch" 2>/dev/null || git switch "$target_branch" 2>/dev/null; then
        ui_success "Vous êtes maintenant sur la branche '${target_branch}'."
    else
        ui_error "Impossible de basculer sur la branche '${target_branch}'."
        # Restaurer le stash si on avait stashed
        if [[ $has_changes -eq 1 ]]; then
            git stash pop >/dev/null 2>&1 || true
        fi
        return 1
    fi

    # Vérifier si la branche cible a un stash sauvegardé précédemment par ship-switch
    local target_stash="ship-switch-${target_branch}"
    local stash_index
    stash_index="$(git stash list 2>/dev/null | grep -F "$target_stash" | head -n 1 | cut -d: -f1 || true)"

    if [[ -n "$stash_index" ]]; then
        echo ""
        if ui_confirm "Un travail en cours sauvegardé pour '${target_branch}' a été trouvé (${stash_index}). Souhaitez-vous le restaurer ?" "Y"; then
            if git stash pop "$stash_index" >/dev/null 2>&1; then
                ui_success "Modifications restaurées avec succès sur '${target_branch}' !"
            else
                ui_warn "Attention : Des conflits sont survenus lors de la réapplication du stash."
            fi
        fi
    fi
}

