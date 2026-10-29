#!/usr/bin/env bash
# ==============================================================================
# commands/cmd_pr.sh - Assistant augmenté de Pull Request GitHub
# Responsabilité : Création assistée par IA, listage et suivi des PRs GitHub.
# ==============================================================================

SHIP_ROOT="${SHIP_ROOT:-${GHCLI_ROOT:-$(cd -P "$(dirname "${BASH_SOURCE[0]}")/.." >/dev/null 2>&1 && pwd)}}"
# shellcheck source=lib/git_utils.sh
source "${SHIP_ROOT}/lib/git_utils.sh"
# shellcheck source=lib/github.sh
source "${SHIP_ROOT}/lib/github.sh"
# shellcheck source=lib/ai_client.sh
source "${SHIP_ROOT}/lib/ai_client.sh"
# shellcheck source=lib/ui.sh
source "${SHIP_ROOT}/lib/ui.sh"

pr_detect_base_branch() {
    local default_branch="main"
    if git rev-parse --verify master >/dev/null 2>&1 && ! git rev-parse --verify main >/dev/null 2>&1; then
        default_branch="master"
    fi
    echo "$default_branch"
}

pr_list() {
    ui_title "Pull Requests ouvertes sur GitHub"

    local slug
    slug="$(github_get_repo_slug)"
    if [[ -z "$slug" ]]; then
        ui_error "Impossible de déterminer le dépôt GitHub associé."
        return 1
    fi

    echo -e "  ${COLOR_GRAY}Dépôt :${COLOR_RESET} ${COLOR_CYAN}${slug}${COLOR_RESET}"
    echo ""

    ui_spinner_start "Récupération des Pull Requests..."
    local prs_raw
    prs_raw="$(github_list_prs "open" 10)"
    ui_spinner_stop 0 ""

    if [[ -z "$prs_raw" || "$prs_raw" == "[]" ]]; then
        ui_info "Aucune Pull Request ouverte sur ce dépôt."
        return 0
    fi

    if command -v jq >/dev/null 2>&1; then
        echo "$prs_raw" | jq -r '.[] | "  \u001b[38;5;42m#\(.number)\u001b[0m \u001b[1m\(.title)\u001b[0m \u001b[38;5;244m(\(.headRefName // .head.ref) \u2192 \(.baseRefName // .base.ref))\u001b[0m\n    \u001b[38;5;75m\(.url // .html_url)\u001b[0m\n"'
    else
        echo "$prs_raw" | grep -E '"(number|title|html_url)"' | head -n 30
    fi
}

pr_create() {
    ui_title "Création de Pull Request GitHub assistée par IA"

    if ! git_is_repo; then
        ui_error "Vous devez être dans un dépôt Git pour créer une PR."
        return 1
    fi

    local current_branch
    current_branch="$(git_current_branch)"
    local base_branch
    base_branch="$(pr_detect_base_branch)"

    if [[ "$current_branch" == "$base_branch" ]]; then
        ui_warn "Vous êtes actuellement sur la branche principale (${base_branch})."
        ui_error "Une Pull Request nécessite de travailler sur une branche de fonctionnalité dédiée."
        return 1
    fi

    # Vérification de l'amont (upstream)
    if ! git_has_upstream "$current_branch"; then
        ui_warn "La branche '${current_branch}' n'a pas encore été publiée sur le serveur distant."
        if ui_confirm "Souhaitez-vous publier la branche maintenant ('ship push') ?" "Y"; then
            git push -u origin "$current_branch" || {
                ui_error "Impossible de pousser la branche."
                return 1
            }
            ui_success "Branche publiée sur origin/${current_branch}."
        else
            ui_error "Publication annulée. La PR nécessite une branche distante."
            return 1
        fi
    fi

    # Récupérer l'historique des commits et le diff entre base et head
    local commit_logs
    commit_logs="$(git log "${base_branch}..${current_branch}" --oneline 2>/dev/null || git log -5 --oneline 2>/dev/null || echo "")"
    local diff_text
    diff_text="$(git diff "${base_branch}...${current_branch}" 2>/dev/null || echo "")"

    if [[ -z "$commit_logs" ]]; then
        ui_warn "Aucun commit de différence trouvé entre '${base_branch}' et '${current_branch}'."
        if ! ui_confirm "Continuer quand même la création de la PR ?" "N"; then
            return 0
        fi
    fi

    echo -e "  ${COLOR_GRAY}Branche source :${COLOR_RESET} ${COLOR_CYAN}${current_branch}${COLOR_RESET}"
    echo -e "  ${COLOR_GRAY}Branche cible  :${COLOR_RESET} ${COLOR_BLUE}${base_branch}${COLOR_RESET}"
    echo -e "  ${COLOR_GRAY}Commits inclus :${COLOR_RESET}"
    while IFS= read -r c; do
        [[ -n "$c" ]] && echo -e "    ${COLOR_GRAY}•${COLOR_RESET} ${c}"
    done <<< "$commit_logs"
    echo ""

    ui_spinner_start "L'IA analyse le diff et rédige le titre et la description de la PR..."
    local pr_content
    pr_content="$(ai_generate_pr_description "$current_branch" "$base_branch" "$commit_logs" "$diff_text")"
    ui_spinner_stop 0 "Description de la Pull Request générée"

    local pr_title
    pr_title="$(echo "$pr_content" | head -n 1)"
    local pr_body
    pr_body="$(echo "$pr_content" | tail -n +3)"

    echo ""
    echo -e "${COLOR_BOLD}${COLOR_CYAN}── Proposition de Pull Request ────────────────────────────────${COLOR_RESET}"
    echo -e "${COLOR_BOLD}Titre :${COLOR_RESET} ${COLOR_GREEN}${pr_title}${COLOR_RESET}"
    echo -e "${COLOR_BOLD}Description :${COLOR_RESET}"
    echo -e "${COLOR_GRAY}${pr_body}${COLOR_RESET}"
    echo -e "${COLOR_BOLD}${COLOR_CYAN}────────────────────────────────────────────────────────────────${COLOR_RESET}"
    echo ""

    local actions=(
        "Créer la Pull Request maintenant sur GitHub"
        "Modifier le titre manuellement avant création"
        "Ouvrir l'URL de création dans le navigateur Web"
        "Annuler"
    )

    local choice
    choice="$(ui_menu_select "Que souhaitez-vous faire ?" "${actions[@]}")" || return 0

    case "$choice" in
        0) # Créer directement
            ui_spinner_start "Création de la Pull Request sur GitHub..."
            local create_out
            create_out="$(github_create_pr "$pr_title" "$pr_body" "$current_branch" "$base_branch")"
            local ret=$?
            ui_spinner_stop "$ret" ""

            if [[ $ret -eq 0 && -n "$create_out" ]]; then
                ui_success "Pull Request créée avec succès !"
                local pr_url
                pr_url="$(echo "$create_out" | grep -o 'https://github.com/[^ ]*' | head -n 1 || true)"
                if [[ -n "$pr_url" ]]; then
                    echo -e "  ${COLOR_BOLD}Lien :${COLOR_RESET} ${COLOR_CYAN}${pr_url}${COLOR_RESET}"
                fi
            else
                ui_warn "Impossible de soumettre directement via l'API. Ouverture du lien de secours."
                pr_open_web "$current_branch"
            fi
            ;;
        1) # Modifier le titre
            local new_title
            new_title="$(ui_prompt "Nouveau titre de la PR" "$pr_title")"
            [[ -n "$new_title" ]] && pr_title="$new_title"

            ui_spinner_start "Création de la PR avec le titre modifié..."
            github_create_pr "$pr_title" "$pr_body" "$current_branch" "$base_branch"
            ui_spinner_stop 0 "Pull Request créée sur GitHub !"
            ;;
        2) # Ouvrir dans le navigateur
            pr_open_web "$current_branch"
            ;;
        3) # Annuler
            ui_info "Création de la PR annulée."
            return 0
            ;;
    esac
}

pr_open_web() {
    local branch="$1"
    local remote_url
    remote_url="$(github_get_remote_url)"
    local web_url="$remote_url"
    if [[ "$web_url" =~ ^git@github\.com:(.+)\.git$ ]]; then
        web_url="https://github.com/${BASH_REMATCH[1]}"
    elif [[ "$web_url" =~ ^https://github\.com/(.+)\.git$ ]]; then
        web_url="https://github.com/${BASH_REMATCH[1]}"
    fi

    local pr_url="${web_url}/compare/${branch}?expand=1"
    echo -e "  ${COLOR_BOLD}URL GitHub :${COLOR_RESET} ${COLOR_CYAN}${pr_url}${COLOR_RESET}"

    if command -v xdg-open >/dev/null 2>&1; then
        xdg-open "$pr_url" >/dev/null 2>&1 &
    elif command -v open >/dev/null 2>&1; then
        open "$pr_url"
    elif command -v start >/dev/null 2>&1; then
        start "$pr_url"
    fi
}

cmd_pr() {
    local subcmd="${1:-create}"
    case "$subcmd" in
        list|ls)
            pr_list
            ;;
        create|new)
            pr_create
            ;;
        open|web)
            local b
            b="$(git_current_branch)"
            pr_open_web "$b"
            ;;
        *)
            # Si passé avec des arguments directs, traiter comme création
            pr_create
            ;;
    esac
}
