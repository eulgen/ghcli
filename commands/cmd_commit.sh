#!/usr/bin/env bash
# ==============================================================================
# commands/cmd_commit.sh - Commande de commit assisté et interactif
# Responsabilité : Sélection des fichiers, génération IA/fallback, vidage tracker.
# ==============================================================================

SHIP_ROOT="${SHIP_ROOT:-${GHCLI_ROOT:-$(cd -P "$(dirname "${BASH_SOURCE[0]}")/.." >/dev/null 2>&1 && pwd)}}"
# shellcheck source=lib/git_utils.sh
source "${SHIP_ROOT}/lib/git_utils.sh"
# shellcheck source=lib/tracker.sh
source "${SHIP_ROOT}/lib/tracker.sh"
# shellcheck source=lib/ai_client.sh
source "${SHIP_ROOT}/lib/ai_client.sh"

cmd_commit() {
    ui_title "Assistant de commit interactif"

    if ! git_is_repo; then
        ui_error "Vous devez être dans un dépôt Git pour commiter."
        return 1
    fi

    # Mettre à jour le journal de suivi
    tracker_update_status

    # Récupération de la liste des modifications
    local raw_changes
    raw_changes="$(git_get_changes_list)"

    if [[ -z "$raw_changes" ]] && ! git_has_staged; then
        ui_info "Aucune modification détectée dans l'arbre de travail."
        return 0
    fi

    local file_paths=()
    local file_display_items=()

    while IFS= read -r line; do
        [[ -z "$line" ]] && continue
        local status="${line:0:2}"
        local file="${line:3}"
        file_paths+=("$file")
        file_display_items+=("${status}  ${file}")
    done <<< "$raw_changes"

    # Si des fichiers non indexés existent, proposer la sélection interactive
    if [[ ${#file_paths[@]} -gt 0 ]]; then
        local selected_indices_raw
        if ! selected_indices_raw="$(ui_multi_select "Fichiers modifiés à indexer" "${file_display_items[@]}")"; then
            ui_info "Opération annulée par l'utilisateur."
            return 0
        fi

        local selected_indices=()
        while IFS= read -r idx; do
            [[ -n "$idx" ]] && selected_indices+=("$idx")
        done <<< "$selected_indices_raw"

        if [[ ${#selected_indices[@]} -eq 0 ]] && ! git_has_staged; then
            ui_warn "Aucun fichier sélectionné et aucun changement indexé."
            return 0
        fi

        if [[ ${#selected_indices[@]} -eq ${#file_paths[@]} ]]; then
            git_stage_all
            ui_success "Tous les fichiers ont été indexés (git add -A)."
        elif [[ ${#selected_indices[@]} -gt 0 ]]; then
            local to_stage=()
            for idx in "${selected_indices[@]}"; do
                to_stage+=("${file_paths[$idx]}")
            done
            git_stage_files "${to_stage[@]}"
            ui_success "${#to_stage[@]} fichier(s) indexé(s)."
        fi
    fi

    if ! git_has_staged; then
        ui_warn "Aucun changement n'est indexé pour le commit."
        return 0
    fi

    # Génération des 3 propositions (IA avec spinner dynamique)
    ui_spinner_start "Analyse du diff et génération des propositions IA..."
    local proposals_raw
    proposals_raw="$(ai_generate_commit_proposals)"
    ui_spinner_stop 0 "Propositions de commit prêtes"

    local proposals=()
    while IFS= read -r prop; do
        [[ -n "$prop" ]] && proposals+=("$prop")
    done <<< "$proposals_raw"

    if [[ ${#proposals[@]} -eq 0 ]]; then
        ui_warn "Impossible de générer des propositions automatiques."
        proposals+=("chore: update project files")
    fi

    # Construction des options du menu fléché
    local menu_options=()
    for prop in "${proposals[@]}"; do
        menu_options+=("$prop")
    done
    local manual_idx=${#menu_options[@]}
    menu_options+=("[m] Saisir manuellement mon propre message")
    local cancel_idx=${#menu_options[@]}
    menu_options+=("[q] Annuler le commit")

    echo ""
    local choice_idx
    if ! choice_idx="$(ui_menu_select "Sélectionnez votre message de commit :" "${menu_options[@]}")"; then
        ui_info "Commit annulé. Les fichiers restent indexés."
        return 0
    fi

    local commit_message=""

    if [[ "$choice_idx" -eq "$cancel_idx" ]]; then
        ui_info "Commit annulé. Les fichiers restent indexés."
        return 0
    elif [[ "$choice_idx" -eq "$manual_idx" ]]; then
        commit_message="$(ui_prompt "Saisissez votre message de commit personnalisé")"
        if [[ -z "$commit_message" ]]; then
            ui_error "Message vide. Commit annulé."
            return 1
        fi
    else
        commit_message="${menu_options[$choice_idx]}"
    fi

    # Exécution du commit
    if git commit -m "$commit_message"; then
        ui_divider
        ui_success "Commit validé avec succès !"
        echo -e "  ${COLOR_BOLD}Message :${COLOR_RESET} ${commit_message}"
        
        # Vidage automatique du fichier de suivi à la racine
        tracker_clear

        ui_info "Pour envoyer vos modifications sur le serveur : 'ship push'"
    else
        ui_error "Échec du commit Git."
        return 1
    fi
}
