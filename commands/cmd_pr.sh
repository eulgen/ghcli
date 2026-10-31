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

# Rendu d'une boîte de prévisualisation élégante et épurée (cli-ux-design-system)
pr_render_preview_card() {
    local title="$1"
    local body="$2"
    local head_b="$3"
    local base_b="$4"

    local b_tl="╭" b_tr="╮" b_bl="╰" b_br="╯" b_v="│" b_h="─"
    if [[ ! "${LANG:-}" =~ UTF-8|utf-8 ]] && [[ ! "${LC_ALL:-}" =~ UTF-8|utf-8 ]]; then
        b_tl="+" b_tr="+" b_bl="+" b_br="+" b_v="|" b_h="-"
    fi

    echo ""
    echo -e "${COLOR_CYAN}${b_tl}${b_h}${b_h} [Aperçu de la Pull Request] ${COLOR_GRAY}(${head_b} -> ${base_b})${COLOR_CYAN} $(printf "${b_h}%.0s" $(seq 1 20))${b_tr}${COLOR_RESET}"
    echo -e "${COLOR_CYAN}${b_v}${COLOR_RESET}  ${COLOR_BOLD}Titre :${COLOR_RESET} ${COLOR_GREEN}${title}${COLOR_RESET}"
    echo -e "${COLOR_CYAN}${b_v}${COLOR_RESET}"
    echo -e "${COLOR_CYAN}${b_v}${COLOR_RESET}  ${COLOR_BOLD}Description :${COLOR_RESET}"

    while IFS= read -r line; do
        if [[ "$line" =~ ^##[[:space:]]+(.*)$ ]]; then
            echo -e "${COLOR_CYAN}${b_v}${COLOR_RESET}    ${COLOR_CYAN}${COLOR_BOLD}${BASH_REMATCH[1]}${COLOR_RESET}"
        elif [[ "$line" =~ ^-[[:space:]]+(.*)$ ]]; then
            echo -e "${COLOR_CYAN}${b_v}${COLOR_RESET}      ${COLOR_GRAY}•${COLOR_RESET} ${BASH_REMATCH[1]}"
        elif [[ -z "$line" ]]; then
            echo -e "${COLOR_CYAN}${b_v}${COLOR_RESET}"
        else
            echo -e "${COLOR_CYAN}${b_v}${COLOR_RESET}    ${line}"
        fi
    done <<< "$body"

    echo -e "${COLOR_CYAN}${b_bl}$(printf "${b_h}%.0s" $(seq 1 60))${b_br}${COLOR_RESET}"
    echo ""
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
        echo "$prs_raw" | jq -r '.[] | "  \u001b[38;5;42m#\(.number)\u001b[0m \u001b[1m\(.title)\u001b[0m \u001b[38;5;244m(\(.headRefName // .head.ref) -> \(.baseRefName // .base.ref))\u001b[0m\n    \u001b[38;5;75m\(.url // .html_url)\u001b[0m\n"'
    else
        echo "$prs_raw" | grep -E '"(number|title|html_url)"' | head -n 30
    fi
}

pr_create() {
    ui_title "Création de Pull Request GitHub"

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

    # Récupérer UNIQUEMENT les sujets des commits (aucun hash)
    local commit_subjects
    commit_subjects="$(git log "${base_branch}..${current_branch}" --pretty=format:"%s" 2>/dev/null || git log -5 --pretty=format:"%s" 2>/dev/null || echo "")"
    local diff_text
    diff_text="$(git diff "${base_branch}...${current_branch}" 2>/dev/null || echo "")"

    if [[ -z "$commit_subjects" ]]; then
        ui_warn "Aucun nouveau commit trouvé entre '${base_branch}' et '${current_branch}'."
        if ! ui_confirm "Continuer quand même la création de la PR ?" "N"; then
            return 0
        fi
    fi

    echo -e "  ${COLOR_GRAY}Branche source :${COLOR_RESET} ${COLOR_CYAN}${current_branch}${COLOR_RESET}"
    echo -e "  ${COLOR_GRAY}Branche cible  :${COLOR_RESET} ${COLOR_BLUE}${base_branch}${COLOR_RESET}"
    echo -e "  ${COLOR_GRAY}Modifications  :${COLOR_RESET}"
    while IFS= read -r subj; do
        [[ -n "$subj" ]] && echo -e "    ${COLOR_GRAY}•${COLOR_RESET} ${subj}"
    done <<< "$commit_subjects"
    echo ""

    ui_spinner_start "Analyse du diff et formulation de la Pull Request..."
    local pr_content
    pr_content="$(ai_generate_pr_description "$current_branch" "$base_branch" "$commit_subjects" "$diff_text")"
    ui_spinner_stop 0 "Pull Request prête"

    # Nettoyage strict des éventuels résidus d'émojis, hashes et sections superflues
    pr_content="$(echo "$pr_content" | sed -E 's/[[:cntrl:]]\[[0-9;]*m//g' | tr -d '📝🚀🧪🔗💡⚡🛡️🐛🔧✨🔥🎉📦📌')"
    # Supprimer la section Tests et validation si un modèle l'a quand même générée
    pr_content="$(echo "$pr_content" | awk '
        BEGIN { skip=0 }
        /^##[[:space:]]+(Tests|Validation)/ { skip=1; next }
        /^##[[:space:]]+/ && skip { skip=0 }
        !skip { print }
    ')"

    local pr_title
    pr_title="$(echo "$pr_content" | head -n 1 | sed -E 's/^[#[:space:]]+//')"
    local pr_body
    pr_body="$(echo "$pr_content" | tail -n +3)"

    # Rendu propre dans le terminal
    pr_render_preview_card "$pr_title" "$pr_body" "$current_branch" "$base_branch"

    local actions=(
        "Créer la Pull Request sur GitHub"
        "Modifier le titre avant création"
        "Ouvrir la page de création dans le navigateur"
        "Annuler"
    )

    local choice
    choice="$(ui_menu_select "Action à exécuter :" "${actions[@]}")" || return 0

    case "$choice" in
        0) # Création directe
            ui_spinner_start "Envoi de la Pull Request à GitHub..."
            local create_out
            create_out="$(github_create_pr "$pr_title" "$pr_body" "$current_branch" "$base_branch")"
            local ret=$?
            ui_spinner_stop "$ret" ""

            if [[ $ret -eq 0 && -n "$create_out" ]]; then
                ui_success "Pull Request créée avec succès."
                local pr_url
                pr_url="$(echo "$create_out" | grep -o 'https://github.com/[^ ]*' | head -n 1 || true)"
                if [[ -n "$pr_url" ]]; then
                    echo -e "  ${COLOR_BOLD}Lien :${COLOR_RESET} ${COLOR_CYAN}${pr_url}${COLOR_RESET}"
                fi
            else
                ui_warn "Impossible de soumettre via l'API. Ouverture dans le navigateur."
                pr_open_web "$current_branch"
            fi
            ;;
        1) # Modification du titre
            local new_title
            new_title="$(ui_prompt "Nouveau titre de la PR" "$pr_title")"
            [[ -n "$new_title" ]] && pr_title="$new_title"

            ui_spinner_start "Création de la PR sur GitHub..."
            github_create_pr "$pr_title" "$pr_body" "$current_branch" "$base_branch"
            ui_spinner_stop 0 "Pull Request créée."
            ;;
        2) # Web
            pr_open_web "$current_branch"
            ;;
        3) # Annuler
            ui_info "Création de la Pull Request annulée."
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
            pr_create
            ;;
    esac
}
