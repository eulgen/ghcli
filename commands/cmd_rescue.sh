#!/usr/bin/env bash
# ==============================================================================
# commands/cmd_rescue.sh - Machine à Remonter le Temps Git (Reflog Rescue)
# Responsabilité : Retrouver et restaurer des commits perdus ou des états passés.
# ==============================================================================

SHIP_ROOT="${SHIP_ROOT:-${GHCLI_ROOT:-$(cd -P "$(dirname "${BASH_SOURCE[0]}")/.." >/dev/null 2>&1 && pwd)}}"
# shellcheck source=lib/git_utils.sh
source "${SHIP_ROOT}/lib/git_utils.sh"
# shellcheck source=lib/ui.sh
source "${SHIP_ROOT}/lib/ui.sh"

cmd_rescue() {
    ui_title "Machine à Remonter le Temps Git (Reflog Rescue)"

    if ! git_is_repo; then
        ui_error "Vous devez être dans un dépôt Git."
        return 1
    fi

    # Récupérer les 15 dernières entrées du reflog
    local reflog_entries=()
    local reflog_hashes=()
    local count=0

    while IFS= read -r line; do
        [[ -z "$line" ]] && continue
        local hash action desc
        hash="$(echo "$line" | awk '{print $1}')"
        action="$(echo "$line" | cut -d' ' -f2-)"
        reflog_hashes+=("$hash")
        reflog_entries+=("${hash} - ${action}")
        count=$((count + 1))
        [[ $count -ge 15 ]] && break
    done < <(git reflog --date=relative --format="%h %gd: %gs (%cr)" 2>/dev/null)

    if [[ ${#reflog_entries[@]} -eq 0 ]]; then
        ui_info "Aucun historique dans le reflog disponible."
        return 0
    fi

    echo -e "  ${COLOR_GRAY}Sélectionnez l'état exact auquel vous souhaitez restaurer le dépôt :${COLOR_RESET}"
    echo ""

    local choice_idx
    if ! choice_idx="$(ui_menu_select "Choisissez l'état à restaurer :" "${reflog_entries[@]}")"; then
        ui_info "Opération de secours annulée."
        return 0
    fi

    local target_hash="${reflog_hashes[$choice_idx]}"
    local target_desc="${reflog_entries[$choice_idx]}"

    echo ""
    ui_warn "Vous avez choisi de restaurer l'état suivant :"
    echo -e "  ${COLOR_BOLD}${target_desc}${COLOR_RESET}"
    echo ""

    if ! ui_confirm "Confirmez-vous la restauration vers ce point ?" "N"; then
        ui_info "Restauration annulée."
        return 0
    fi

    # Créer une branche de sécurité par précaution
    local backup_branch="rescue-backup-$(date +%Y%m%d-%H%M%S)"
    git branch "$backup_branch" 2>/dev/null || true
    ui_info "Une branche de sauvegarde de l'état actuel a été créée : '${backup_branch}'"

    # Restauration
    if git reset --hard "$target_hash"; then
        ui_success "Le dépôt a été restauré avec succès à l'état [${target_hash}] !"
        echo -e "  ${COLOR_GRAY}Si besoin de revenir en arrière, basculez sur '${backup_branch}'.${COLOR_RESET}"
    else
        ui_error "Échec de la restauration vers ${target_hash}."
        return 1
    fi
}

