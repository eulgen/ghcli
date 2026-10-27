#!/usr/bin/env bash
# ==============================================================================
# commands/cmd_push.sh - Commande push intelligente
# Responsabilité : Push sécurisé, auto-configuration d'upstream, protection de branches.
# ==============================================================================

SHIP_ROOT="${SHIP_ROOT:-${GHCLI_ROOT:-$(cd -P "$(dirname "${BASH_SOURCE[0]}")/.." >/dev/null 2>&1 && pwd)}}"
# shellcheck source=lib/git_utils.sh
source "${SHIP_ROOT}/lib/git_utils.sh"

cmd_push() {
    ui_title "Publication vers le dépôt distant (Push)"

    if ! git_is_repo; then
        ui_error "Vous devez être dans un dépôt Git pour effectuer un push."
        return 1
    fi

    local current_branch
    current_branch="$(git_current_branch)"
    local remote_name
    remote_name="$(git_remote_name)"

    if [[ -z "$remote_name" ]]; then
        ui_error "Aucun dépôt distant (remote) n'est configuré."
        ui_info "Ajoutez un dépôt distant avec : git remote add origin <URL>"
        return 1
    fi

    ui_info "Branche courante : ${current_branch}"
    ui_info "Dépôt distant : ${remote_name}"

    # Protection des branches sensibles
    if [[ "$current_branch" =~ ^(main|master|production|prod|release)$ ]]; then
        ui_warn "ATTENTION : Vous êtes sur la branche protégée '${current_branch}'."
        if ! ui_confirm "Confirmez-vous le push direct sur cette branche ?" "N"; then
            ui_info "Push annulé par sécurité."
            return 0
        fi
    fi

    # Vérification de l'upstream
    if ! git_has_upstream "$current_branch"; then
        ui_warn "Aucune branche amont (upstream) n'est associée à '${current_branch}'."
        ui_info "Configuration automatique de l'upstream : git push -u ${remote_name} ${current_branch}"
        if git push -u "$remote_name" "$current_branch"; then
            ui_success "Push réussi et branche distante reliée avec succès !"
        else
            ui_error "Échec lors de la configuration de l'amont et du push."
            return 1
        fi
    else
        # Vérification si le remote a de l'avance
        local behind_count
        behind_count="$(git_check_remote_ahead "$current_branch")"
        if [[ "$behind_count" -gt 0 ]]; then
            ui_warn "Le serveur distant possède ${behind_count} commit(s) d'avance sur votre branche locale."
            if ! ui_confirm "Il est fortement recommandé de faire un pull avant. Continuer quand même ?" "N"; then
                ui_info "Push suspendu. Lancez 'ship sync' pour synchroniser votre branche."
                return 0
            fi
        fi

        ui_info "Envoi des commits vers ${remote_name}/${current_branch}..."
        if git push "$@"; then
            ui_success "Push effectué avec succès !"
        else
            ui_error "Échec du push. Vérifiez l'état de votre connexion et de votre branche."
            return 1
        fi
    fi
}
