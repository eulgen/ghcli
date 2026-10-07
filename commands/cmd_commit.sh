#!/usr/bin/env bash
# ==============================================================================
# commands/cmd_commit.sh - Commande de commit assisté et interactif
# Responsabilité : Sélection des fichiers, génération IA/fallback, vidage tracker.
# ==============================================================================

GHCLI_ROOT="${GHCLI_ROOT:-$(cd -P "$(dirname "${BASH_SOURCE[0]}")/.." >/dev/null 2>&1 && pwd)}"
# shellcheck source=lib/git_utils.sh
source "${GHCLI_ROOT}/lib/git_utils.sh"
# shellcheck source=lib/tracker.sh
source "${GHCLI_ROOT}/lib/tracker.sh"
# shellcheck source=lib/ai_client.sh
source "${GHCLI_ROOT}/lib/ai_client.sh"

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
    local file_statuses=()

    while IFS= read -r line; do
        [[ -z "$line" ]] && continue
        local status="${line:0:2}"
        local file="${line:3}"
        file_statuses+=("$status")
        file_paths+=("$file")
    done <<< "$raw_changes"

    # Si des fichiers non indexés existent, proposer la sélection
    if [[ ${#file_paths[@]} -gt 0 ]]; then
        echo -e "${COLOR_BOLD}Fichiers modifiés détectés :${COLOR_RESET}"
        for i in "${!file_paths[@]}"; do
            local num=$((i + 1))
            local st="${file_statuses[$i]}"
            echo -e "  ${COLOR_CYAN}[${num}]${COLOR_RESET} ${COLOR_YELLOW}${st}${COLOR_RESET} ${file_paths[$i]}"
        done
        echo ""

        local selection
        selection="$(ui_prompt "Entrez les numéros à commiter (ex: 1,3) ou [a] pour tout commiter / [q] pour annuler" "a")"

        case "$selection" in
            q|Q)
                ui_info "Opération annulée par l'utilisateur."
                return 0
                ;;
            a|A|all|ALL)
                git_stage_all
                ui_success "Tous les fichiers ont été indexés (git add -A)."
                ;;
            *)
                local selected_files=()
                IFS=',' read -ra ADDR <<< "$selection"
                for item in "${ADDR[@]}"; do
                    item="$(echo "$item" | tr -d ' ')"
                    if [[ "$item" =~ ^[0-9]+$ ]] && (( item >= 1 && item <= ${#file_paths[@]} )); then
                        selected_files+=("${file_paths[$((item - 1))]}")
                    fi
                done

                if [[ ${#selected_files[@]} -eq 0 ]]; then
                    ui_error "Aucun fichier valide sélectionné."
                    return 1
                fi
                git_stage_files "${selected_files[@]}"
                ui_success "${#selected_files[@]} fichier(s) indexé(s)."
                ;;
        esac
    fi

    if ! git_has_staged; then
        ui_warn "Aucun changement n'est indexé pour le commit."
        return 0
    fi

    # Génération des 3 propositions (IA avec fallback local)
    ui_title "Génération des messages de commit"
    local proposals_raw
    proposals_raw="$(ai_generate_commit_proposals)"

    local proposals=()
    while IFS= read -r prop; do
        [[ -n "$prop" ]] && proposals+=("$prop")
    done <<< "$proposals_raw"

    echo ""
    echo -e "${COLOR_BOLD}Choisissez une proposition :${COLOR_RESET}"
    for i in "${!proposals[@]}"; do
        if [[ $i -lt 3 ]]; then
            echo -e "  ${COLOR_CYAN}[$((i + 1))]${COLOR_RESET} ${proposals[$i]}"
        fi
    done
    echo -e "  ${COLOR_CYAN}[4]${COLOR_RESET} Saisir manuellement mon propre message de commit"
    echo -e "  ${COLOR_CYAN}[q]${COLOR_RESET} Annuler le commit"
    echo ""

    local choice
    choice="$(ui_prompt "Votre choix (1-4)" "1")"
    local commit_message=""

    case "$choice" in
        1|2|3)
            local idx=$((choice - 1))
            if [[ $idx -lt ${#proposals[@]} ]]; then
                commit_message="${proposals[$idx]}"
            else
                commit_message="${proposals[0]}"
            fi
            ;;
        4)
            commit_message="$(ui_prompt "Saisissez votre message de commit personnalisé")"
            if [[ -z "$commit_message" ]]; then
                ui_error "Message vide. Commit annulé."
                return 1
            fi
            ;;
        q|Q)
            ui_info "Commit annulé. Les fichiers restent indexés."
            return 0
            ;;
        *)
            ui_warn "Choix invalide. Utilisation de la proposition 1."
            commit_message="${proposals[0]}"
            ;;
    esac

    # Exécution du commit
    if git commit -m "$commit_message"; then
        ui_divider
        ui_success "Commit validé avec succès !"
        echo -e "  ${COLOR_BOLD}Message :${COLOR_RESET} ${commit_message}"
        
        # Vidage automatique du fichier de suivi à la racine
        tracker_clear

        ui_info "Pour envoyer vos modifications sur le serveur : 'ghcli push'"
    else
        ui_error "Échec du commit Git."
        return 1
    fi
}
