#!/usr/bin/env bash
# ==============================================================================
# commands/cmd_repo.sh - Création et gestion de Repository GitHub
# Responsabilité : Initialiser un dépôt local et le publier sur GitHub avec IA.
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

repo_render_card() {
    local name="$1"
    local desc="$2"
    local visibility="$3"

    local b_tl="╭" b_tr="╮" b_bl="╰" b_br="╯" b_v="│" b_h="─"
    if [[ ! "${LANG:-}" =~ UTF-8|utf-8 ]] && [[ ! "${LC_ALL:-}" =~ UTF-8|utf-8 ]]; then
        b_tl="+" b_tr="+" b_bl="+" b_br="+" b_v="|" b_h="-"
    fi

    echo ""
    echo -e "${COLOR_CYAN}${b_tl}${b_h}${b_h} [Configuration du Nouveau Repository] $(printf "${b_h}%.0s" $(seq 1 20))${b_tr}${COLOR_RESET}"
    echo -e "${COLOR_CYAN}${b_v}${COLOR_RESET}  ${COLOR_BOLD}Nom         :${COLOR_RESET} ${COLOR_GREEN}${name}${COLOR_RESET}"
    echo -e "${COLOR_CYAN}${b_v}${COLOR_RESET}  ${COLOR_BOLD}Description :${COLOR_RESET} ${COLOR_GRAY}${desc:-Aucune description}${COLOR_RESET}"
    echo -e "${COLOR_CYAN}${b_v}${COLOR_RESET}  ${COLOR_BOLD}Visibilité  :${COLOR_RESET} ${COLOR_BLUE}${visibility}${COLOR_RESET}"
    echo -e "${COLOR_CYAN}${b_bl}$(printf "${b_h}%.0s" $(seq 1 60))${b_br}${COLOR_RESET}"
    echo ""
}

repo_create() {
    ui_title "Création d'un Repository GitHub"

    # 1. Vérification / initialisation du dépôt Git local
    if ! git_is_repo; then
        ui_info "Aucun dépôt Git local détecté dans ce répertoire."
        if ui_confirm "Souhaitez-vous initialiser un dépôt Git ici ('git init') ?" "Y"; then
            git init >/dev/null 2>&1
            ui_success "Dépôt Git local initialisé."
        else
            ui_error "Création annulée. Un dépôt Git local est requis."
            return 1
        fi
    fi

    # 2. Vérifier si un remote 'origin' existe déjà
    local existing_remote
    existing_remote="$(git config --get remote.origin.url || true)"
    if [[ -n "$existing_remote" ]]; then
        ui_warn "Un remote 'origin' est déjà configuré : ${existing_remote}"
        if ! ui_confirm "Continuer quand même et écraser ou configurer un nouveau dépôt ?" "N"; then
            return 0
        fi
    fi

    # 3. Récupérer le contexte du répertoire pour l'IA
    local dir_name
    dir_name="$(basename "$PWD" | tr '[:upper:]' '[:lower:]' | sed -E 's/[^a-z0-9_-]+/-/g')"

    local project_files
    project_files="$(find . -maxdepth 2 -not -path '*/.*' -not -path '*/node_modules*' -not -path '*/venv*' | head -n 30 || true)"

    local sample_content=""
    if [[ -f "README.md" ]]; then
        sample_content="$(head -n 25 README.md)"
    elif [[ -f "package.json" ]]; then
        sample_content="$(head -n 20 package.json)"
    elif [[ -f "pyproject.toml" ]]; then
        sample_content="$(head -n 20 pyproject.toml)"
    fi

    local repo_name="$dir_name"
    local repo_desc=""

    # 4. Génération IA
    ui_spinner_start "Analyse du projet et suggestion du nom et de la description..."
    local ai_output
    ai_output="$(ai_generate_repo_metadata "$project_files" "$sample_content")"
    ui_spinner_stop 0 ""

    if [[ -n "$ai_output" ]]; then
        local suggested_name
        suggested_name="$(echo "$ai_output" | head -n 1 | tr -d ' ' | tr '[:upper:]' '[:lower:]')"
        local suggested_desc
        suggested_desc="$(echo "$ai_output" | sed -n '2p')"

        [[ -n "$suggested_name" ]] && repo_name="$suggested_name"
        [[ -n "$suggested_desc" ]] && repo_desc="$suggested_desc"
    fi

    # 5. Sélection de la visibilité
    local visibility_options=("public" "private")
    local vis_choice
    vis_choice="$(ui_menu_select "Choisissez la visibilité du repository :" "${visibility_options[@]}")" || return 0
    local visibility="${visibility_options[$vis_choice]}"

    # Affichage de la carte d'aperçu
    repo_render_card "$repo_name" "$repo_desc" "$visibility"

    local options=(
        "Créer le repository sur GitHub avec ces paramètres"
        "Modifier le nom du repository"
        "Modifier la description"
        "Modifier à la fois le nom et la description"
        "Annuler"
    )

    local choice
    choice="$(ui_menu_select "Action à exécuter :" "${options[@]}")" || return 0

    case "$choice" in
        1)
            repo_name="$(ui_prompt "Nom du repository" "$repo_name")"
            ;;
        2)
            repo_desc="$(ui_prompt "Description du repository" "$repo_desc")"
            ;;
        3)
            repo_name="$(ui_prompt "Nom du repository" "$repo_name")"
            repo_desc="$(ui_prompt "Description du repository" "$repo_desc")"
            ;;
        4)
            ui_info "Création de repository annulée."
            return 0
            ;;
    esac

    # Nettoyage final du nom
    repo_name="$(echo "$repo_name" | tr '[:upper:]' '[:lower:]' | sed -E 's/[^a-z0-9_-]+/-/g')"

    # 6. Création sur GitHub
    ui_spinner_start "Création du repository '${repo_name}' sur GitHub..."
    local create_res
    create_res="$(github_create_repo "$repo_name" "$repo_desc" "$visibility")"
    local ret=$?
    ui_spinner_stop "$ret" ""

    if [[ $ret -ne 0 ]]; then
        ui_error "Échec de la création du repository sur GitHub."
        ui_info "Vérifiez vos autorisations ('gh auth status' ou variable GITHUB_TOKEN)."
        return 1
    fi

    ui_success "Repository GitHub '${repo_name}' créé avec succès !"

    # 7. Liaison du remote si non encore lié
    local current_remote
    current_remote="$(git config --get remote.origin.url || true)"
    if [[ -z "$current_remote" ]]; then
        local user_or_org
        user_or_org="$(github_get_repo_slug | cut -d/ -f1 2>/dev/null || echo "")"
        if [[ -z "$user_or_org" ]] && command -v gh >/dev/null 2>&1; then
            user_or_org="$(gh api user -q .login 2>/dev/null || echo "")"
        fi

        if [[ -n "$user_or_org" ]]; then
            git remote add origin "https://github.com/${user_or_org}/${repo_name}.git" 2>/dev/null || true
            ui_success "Remote 'origin' configuré sur https://github.com/${user_or_org}/${repo_name}.git"
        fi
    fi

    # 8. Proposition de premier push si des commits existent
    if git rev-parse --verify HEAD >/dev/null 2>&1; then
        local current_branch
        current_branch="$(git_current_branch)"
        if ui_confirm "Souhaitez-vous pousser la branche '${current_branch}' maintenant ?" "Y"; then
            git push -u origin "$current_branch" || ui_warn "Échec du push initial. Vous pourrez le faire avec 'ship push'."
        fi
    else
        ui_info "Astuce : Faites vos premiers ajouts puis lancez 'ship commit' et 'ship push'."
    fi
}

cmd_repo() {
    local subcmd="${1:-create}"
    shift || true

    case "$subcmd" in
        create|new|init)
            repo_create
            ;;
        *)
            repo_create
            ;;
    esac
}

