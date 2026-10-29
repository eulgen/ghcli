#!/usr/bin/env bash
# ==============================================================================
# commands/cmd_issue.sh - Workflow GitHub Issue-Driven Development
# Responsabilité : Lister les issues, créer des branches rattachées, créer des issues.
# ==============================================================================

SHIP_ROOT="${SHIP_ROOT:-${GHCLI_ROOT:-$(cd -P "$(dirname "${BASH_SOURCE[0]}")/.." >/dev/null 2>&1 && pwd)}}"
# shellcheck source=lib/git_utils.sh
source "${SHIP_ROOT}/lib/git_utils.sh"
# shellcheck source=lib/github.sh
source "${SHIP_ROOT}/lib/github.sh"
# shellcheck source=lib/ui.sh
source "${SHIP_ROOT}/lib/ui.sh"

slugify() {
    local text="$1"
    # Nettoyage, minuscules, suppression des accents et caractères spéciaux
    echo "$text" | tr '[:upper:]' '[:lower:]' | \
        sed -E 's/[^a-z0-9]+/-/g' | \
        sed -E 's/^-+|-+$//g' | \
        cut -c 1-35
}

issue_list() {
    ui_title "Issues GitHub du projet"

    local slug
    slug="$(github_get_repo_slug)"
    if [[ -z "$slug" ]]; then
        ui_error "Dépôt GitHub introuvable depuis la configuration Git."
        return 1
    fi

    ui_spinner_start "Récupération des issues ouvertes..."
    local raw_issues
    raw_issues="$(github_list_issues "open" 15)"
    ui_spinner_stop 0 ""

    if [[ -z "$raw_issues" || "$raw_issues" == "[]" ]]; then
        ui_info "Aucune issue ouverte trouvée sur ${slug}."
        return 0
    fi

    if command -v jq >/dev/null 2>&1; then
        echo "$raw_issues" | jq -r '.[] | "  \u001b[38;5;214m#\(.number)\u001b[0m \u001b[1m\(.title)\u001b[0m \u001b[38;5;244m(par \(.author.login // .user.login // "inconnu"))\u001b[0m"'
    else
        echo "$raw_issues" | grep -E '"(number|title)"' | head -n 30
    fi

    echo ""
    echo -e "  ${COLOR_GRAY}Astuce : Démarrez une issue avec :${COLOR_RESET} ${COLOR_CYAN}ship issue start <numéro>${COLOR_RESET}"
}

issue_start() {
    local issue_num="${1:-}"

    if ! git_is_repo; then
        ui_error "Vous devez être dans un dépôt Git."
        return 1
    fi

    # Si aucun numéro spécifié, proposer un menu interactif des issues
    if [[ -z "$issue_num" ]]; then
        ui_spinner_start "Chargement des issues ouvertes..."
        local raw_issues
        raw_issues="$(github_list_issues "open" 10)"
        ui_spinner_stop 0 ""

        if [[ -z "$raw_issues" || "$raw_issues" == "[]" ]]; then
            ui_warn "Aucune issue ouverte disponible."
            issue_num="$(ui_prompt "Entrez manuellement le numéro de l'issue")"
        elif command -v jq >/dev/null 2>&1; then
            local options=()
            local numbers=()
            while IFS= read -r line; do
                [[ -z "$line" ]] && continue
                local num title
                num="$(echo "$line" | cut -f1)"
                title="$(echo "$line" | cut -f2)"
                numbers+=("$num")
                options+=("#${num} - ${title}")
            done < <(echo "$raw_issues" | jq -r '.[] | "\(.number)\t\(.title)"')

            if [[ ${#options[@]} -eq 0 ]]; then
                issue_num="$(ui_prompt "Entrez le numéro de l'issue")"
            else
                local choice
                choice="$(ui_menu_select "Choisissez l'issue sur laquelle travailler :" "${options[@]}")" || return 0
                issue_num="${numbers[$choice]}"
            fi
        else
            issue_num="$(ui_prompt "Numéro de l'issue GitHub")"
        fi
    fi

    if [[ -z "$issue_num" || ! "$issue_num" =~ ^[0-9]+$ ]]; then
        ui_error "Numéro d'issue invalide : '$issue_num'"
        return 1
    fi

    ui_spinner_start "Récupération des détails de l'issue #${issue_num}..."
    local issue_data
    issue_data="$(github_get_issue "$issue_num")"
    ui_spinner_stop 0 ""

    local title="issue-${issue_num}"
    if command -v jq >/dev/null 2>&1 && [[ -n "$issue_data" ]]; then
        local fetched_title
        fetched_title="$(echo "$issue_data" | jq -r '.title // empty' 2>/dev/null || true)"
        [[ -n "$fetched_title" ]] && title="$fetched_title"
    fi

    local slug_title
    slug_title="$(slugify "$title")"

    # Choix du type de branche
    local branch_types=("feat" "fix" "refactor" "chore")
    local type_choice
    type_choice="$(ui_menu_select "Type de tâche pour l'issue #${issue_num} (${title}) :" "${branch_types[@]}")" || return 0
    local branch_prefix="${branch_types[$type_choice]}"

    local branch_name="${branch_prefix}/${issue_num}-${slug_title}"

    ui_title "Démarrage de la branche : ${branch_name}"

    if git rev-parse --verify "$branch_name" >/dev/null 2>&1; then
        ui_info "La branche '${branch_name}' existe déjà. Bascule dessus..."
        git checkout "$branch_name"
    else
        ui_info "Création de la branche à partir de la branche actuelle..."
        git checkout -b "$branch_name"
    fi

    ui_success "Vous êtes maintenant sur la branche '${branch_name}' !"
    echo -e "  ${COLOR_GRAY}Lors de votre PR, référencez :${COLOR_RESET} ${COLOR_CYAN}Closes #${issue_num}${COLOR_RESET}"
}

issue_create() {
    ui_title "Créer une nouvelle issue GitHub"

    local title
    title="$(ui_prompt "Titre de l'issue")"
    if [[ -z "$title" ]]; then
        ui_error "Le titre ne peut pas être vide."
        return 1
    fi

    local body
    body="$(ui_prompt "Description détaillée (laisser vide pour passer)")"

    ui_spinner_start "Publication de l'issue sur GitHub..."
    local out
    out="$(github_create_issue "$title" "$body")"
    local ret=$?
    ui_spinner_stop "$ret" ""

    if [[ $ret -eq 0 ]]; then
        ui_success "Issue créée avec succès !"
    else
        ui_error "Échec de la création de l'issue."
    fi
}

cmd_issue() {
    local subcmd="${1:-list}"
    shift || true

    case "$subcmd" in
        list|ls)
            issue_list
            ;;
        start|work)
            issue_start "${1:-}"
            ;;
        create|new)
            issue_create
            ;;
        *)
            if [[ "$subcmd" =~ ^[0-9]+$ ]]; then
                issue_start "$subcmd"
            else
                issue_list
            fi
            ;;
    esac
}

