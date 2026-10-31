#!/usr/bin/env bash
# ==============================================================================
# commands/cmd_standup.sh - Compagnon Daily Standup & Rétrospective Développeur
# Responsabilité : Synthétiser les commits, PRs et branches pour les standups.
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

cmd_standup() {
    local period="${1:-yesterday}"
    local since_flag="yesterday"

    case "$period" in
        today) since_flag="midnight" ;;
        yesterday) since_flag="yesterday.midnight" ;;
        week|monday) since_flag="last monday" ;;
        *) since_flag="$period" ;;
    esac

    ui_title "Génération du Daily Standup (depuis : ${period})"

    if ! git_is_repo; then
        ui_error "Vous devez être dans un dépôt Git."
        return 1
    fi

    local user_email user_name
    user_email="$(git config user.email 2>/dev/null || echo "")"
    user_name="$(git config user.name 2>/dev/null || echo "")"
    local author_query="${user_email:-${user_name}}"

    ui_spinner_start "Analyse de vos commits et de l'activité locale..."
    local commits_raw
    if [[ -n "$author_query" ]]; then
        commits_raw="$(git log --author="$author_query" --since="$since_flag" --oneline 2>/dev/null || true)"
    fi
    if [[ -z "$commits_raw" ]]; then
        commits_raw="$(git log --since="$since_flag" --oneline -n 10 2>/dev/null || true)"
    fi

    local current_branch
    current_branch="$(git_current_branch)"
    local status_counts
    status_counts="$(git_get_counts)"
    ui_spinner_stop 0 ""

    # Contexte pour l'IA
    local context_input="Commits récents réalisés par le développeur :
${commits_raw:-Aucun commit enregistré sur cette période}

Branche active en cours : ${current_branch}
Fichiers en cours de modification (staged/unstaged/untracked) : ${status_counts}"

    ui_spinner_start "L'IA rédige votre compte-rendu de Daily Standup..."
    local sys_prompt="Tu es un assistant de productivité pour développeurs. Génère un compte-rendu de Daily Standup court, dynamique et prêt à être envoyé sur Slack ou Teams.
Règles strictes :
- N'inclus AUCUN émoji.
- N'inclus AUCUN hash de commit.
Format en Markdown :
**Réalisé récemment :**
- [Puces synthétiques décrivant les tâches accomplies]
**En cours aujourd'hui :**
- [Ce qui est en cours en se basant sur la branche active et les modifications]
**Bloquants / Dépendances :**
- Aucun (ou points d'attention éventuels)"

    local report
    report="$(ai_generate_text "$sys_prompt" "$context_input" 600 || true)"
    ui_spinner_stop 0 "Daily Standup généré"

    echo ""
    echo -e "${COLOR_BOLD}${COLOR_CYAN}── Votre Daily Standup ─────────────────────────────────────────${COLOR_RESET}"
    if [[ -n "$report" ]]; then
        echo -e "$report"
    else
        # Fallback local
        cat <<EOF
**Réalisé récemment :**
${commits_raw:-  - Revue et maintenance du code}

**En cours aujourd'hui :**
  - Avancement sur la branche \`${current_branch}\`

 **Bloquants / Dépendances :**
  - Aucun
EOF
    fi
    echo -e "${COLOR_BOLD}${COLOR_CYAN}────────────────────────────────────────────────────────────────${COLOR_RESET}"
    echo ""
    ui_info "Prêt à être copié dans votre canal Slack / Teams !"
}

