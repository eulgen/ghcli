#!/usr/bin/env bash
# ==============================================================================
# commands/cmd_sync.sh - Synchronisation intelligente avec la branche distante
# Responsabilité : Pull avec rebase et gestion automatique du stash.
# ==============================================================================

SHIP_ROOT="${SHIP_ROOT:-${GHCLI_ROOT:-$(cd -P "$(dirname "${BASH_SOURCE[0]}")/.." >/dev/null 2>&1 && pwd)}}"
# shellcheck source=lib/git_utils.sh
source "${SHIP_ROOT}/lib/git_utils.sh"

cmd_sync() {
    ui_title "Synchronisation de la branche (Smart Pull)"

    if ! git_is_repo; then
        ui_error "Vous n'êtes pas dans un dépôt Git."
        return 1
    fi

    local current_branch
    current_branch="$(git_current_branch)"
    local remote_name
    remote_name="$(git_remote_name)"

    if [[ -z "$remote_name" ]]; then
        ui_error "Aucun dépôt distant configuré. Impossible de synchroniser."
        return 1
    fi

    ui_info "Branche : ${current_branch} | Dépôt : ${remote_name}"

    # Détection des changements non commités
    local has_local_changes=0
    if ! git diff --quiet || ! git diff --cached --quiet || [[ -n "$(git ls-files --others --exclude-standard)" ]]; then
        has_local_changes=1
        ui_warn "Modifications locales détectées. Sauvegarde temporaire avec 'git stash'..."
        git stash push -u -m "ship-sync-autostash-$(date +%s)"
    fi

    ui_info "Récupération et réalignement avec 'git pull --rebase'..."
    if git pull --rebase "$remote_name" "$current_branch"; then
        ui_success "Synchronisation réussie avec la branche distante !"
    else
        ui_error "Un conflit est survenu lors du rebase."
        ui_info "Résolvez les conflits, puis tapez 'git rebase --continue' ou 'git rebase --abort'."
        return 1
    fi

    # Restauration du stash si des modifications locales existaient
    if [[ "$has_local_changes" -eq 1 ]]; then
        ui_info "Restauration de vos modifications locales ('git stash pop')..."
        if git stash pop; then
            ui_success "Vos modifications locales ont été restaurées avec succès."
        else
            ui_warn "Conflit lors de la restauration du stash. Vos changements sont conservés dans le stash list."
        fi
    fi

    ui_divider
    ui_success "Votre branche est parfaitement à jour !"
}
