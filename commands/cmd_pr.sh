#!/usr/bin/env bash
# ==============================================================================
# commands/cmd_pr.sh - Assistant de création de Pull Request GitHub
# Responsabilité : Déterminer l'URL GitHub et ouvrir la PR dans le navigateur ou via gh.
# ==============================================================================

SHIP_ROOT="${SHIP_ROOT:-${GHCLI_ROOT:-$(cd -P "$(dirname "${BASH_SOURCE[0]}")/.." >/dev/null 2>&1 && pwd)}}"
# shellcheck source=lib/git_utils.sh
source "${SHIP_ROOT}/lib/git_utils.sh"

cmd_pr() {
    ui_title "Création de Pull Request GitHub"

    if ! git_is_repo; then
        ui_error "Vous n'êtes pas dans un dépôt Git."
        return 1
    fi

    local current_branch
    current_branch="$(git_current_branch)"
    local remote_url
    remote_url="$(git config --get remote.origin.url || true)"

    if [[ -z "$remote_url" ]]; then
        ui_error "Aucun remote 'origin' n'est configuré."
        return 1
    fi

    # Normalisation de l'URL GitHub (SSH -> HTTPS)
    local web_url="$remote_url"
    if [[ "$web_url" =~ ^git@github\.com:(.+)\.git$ ]]; then
        web_url="https://github.com/${BASH_REMATCH[1]}"
    elif [[ "$web_url" =~ ^https://github\.com/(.+)\.git$ ]]; then
        web_url="https://github.com/${BASH_REMATCH[1]}"
    fi

    local pr_url="${web_url}/compare/${current_branch}?expand=1"

    # Vérification de l'outil officiel gh
    if command -v gh >/dev/null 2>&1; then
        if ui_confirm "L'outil GitHub CLI ('gh') est détecté. Souhaitez-vous lancer 'gh pr create' ?" "Y"; then
            gh pr create --web || gh pr create
            return 0
        fi
    fi

    echo ""
    echo -e "${COLOR_BOLD}Lien direct pour créer la Pull Request :${COLOR_RESET}"
    echo -e "  ${COLOR_CYAN}${pr_url}${COLOR_RESET}"
    echo ""

    if ui_confirm "Souhaitez-vous ouvrir ce lien dans votre navigateur ?" "Y"; then
        if command -v xdg-open >/dev/null 2>&1; then
            xdg-open "$pr_url" >/dev/null 2>&1 &
        elif command -v open >/dev/null 2>&1; then
            open "$pr_url"
        elif command -v start >/dev/null 2>&1; then
            start "$pr_url"
        else
            ui_warn "Impossible de détecter le navigateur. Veuillez copier le lien ci-dessus."
        fi
    fi
}
