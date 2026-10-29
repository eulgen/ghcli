#!/usr/bin/env bash
# ==============================================================================
# commands/cmd_bisect.sh - Recherche Automatisée de Régression avec Diagnostic IA
# Responsabilité : Trouver le commit qui a cassé un test et expliquer la cause.
# ==============================================================================

SHIP_ROOT="${SHIP_ROOT:-${GHCLI_ROOT:-$(cd -P "$(dirname "${BASH_SOURCE[0]}")/.." >/dev/null 2>&1 && pwd)}}"
# shellcheck source=lib/git_utils.sh
source "${SHIP_ROOT}/lib/git_utils.sh"
# shellcheck source=lib/ai_client.sh
source "${SHIP_ROOT}/lib/ai_client.sh"
# shellcheck source=lib/ui.sh
source "${SHIP_ROOT}/lib/ui.sh"

cmd_bisect() {
    local test_command="${1:-}"

    if ! git_is_repo; then
        ui_error "Vous devez être dans un dépôt Git."
        return 1
    fi

    ui_title "Enquêteur de Régression Automatisé (Git Bisect + IA)"

    if [[ -z "$test_command" ]]; then
        test_command="$(ui_prompt "Commande de test qui échoue (ex: npm test, pytest, bash test.sh)")"
    fi
    [[ -z "$test_command" ]] && { ui_error "Commande de test requise."; return 1; }

    # Identifier le commit réputé fonctionnel (good)
    local last_tag
    last_tag="$(git describe --tags --abbrev=0 2>/dev/null || echo "")"
    local good_commit=""
    if [[ -n "$last_tag" ]]; then
        good_commit="$(ui_prompt "Commit ou tag où le test passait" "$last_tag")"
    else
        good_commit="$(ui_prompt "Commit ou hash où le test passait (ex: HEAD~10)")"
    fi
    [[ -z "$good_commit" ]] && { ui_error "Référence 'good' requise."; return 1; }

    echo ""
    ui_info "Lancement de la recherche dichotomique..."
    echo -e "  ${COLOR_GRAY}Commande de test :${COLOR_RESET} ${COLOR_BOLD}${test_command}${COLOR_RESET}"
    echo -e "  ${COLOR_GRAY}Plage            :${COLOR_RESET} ${good_commit} .. HEAD"
    echo ""

    # Nettoyage d'un éventuel bisect précédent
    git bisect reset >/dev/null 2>&1 || true

    git bisect start HEAD "$good_commit" >/dev/null 2>&1 || {
        ui_error "Impossible d'initialiser git bisect. Vérifiez les commits fournis."
        return 1
    }

    ui_spinner_start "Exécution des tests sur les commits intermédiaires..."
    local bisect_out
    bisect_out="$(git bisect run bash -c "$test_command" 2>&1 || true)"
    ui_spinner_stop 0 "Recherche terminée"

    # Extraction du commit fautif
    local culprit_hash=""
    culprit_hash="$(echo "$bisect_out" | grep -E '^[a-f0-9]+ is the first bad commit' | awk '{print $1}' || true)"

    if [[ -z "$culprit_hash" ]]; then
        # Tenter extraction alternative
        culprit_hash="$(git rev-parse --short HEAD 2>/dev/null || echo "")"
    fi

    # Réinitialisation du dépôt à l'état initial
    git bisect reset >/dev/null 2>&1 || true

    if [[ -z "$culprit_hash" ]]; then
        ui_warn "Impossible d'identifier avec certitude le commit fautif."
        echo "$bisect_out" | tail -n 15
        return 1
    fi

    ui_divider
    ui_error "Commit fautif identifié : ${culprit_hash}"
    local culprit_info
    culprit_info="$(git log -1 --pretty=format:"Auteur : %an <%ae>%nDate   : %cd%nSujet  : %s" "$culprit_hash" 2>/dev/null)"
    echo -e "${COLOR_YELLOW}${culprit_info}${COLOR_RESET}"
    echo ""

    local culprit_diff
    culprit_diff="$(git show --unified=3 "$culprit_hash" 2>/dev/null | head -n 400 || echo "")"

    ui_spinner_start "L'IA analyse le diff du commit fautif pour expliquer la régression..."
    local sys_prompt="Tu es un détective de bugs Git senior. Un développeur a lancé une recherche de régression qui a isolé ce commit responsable de la rupture d'un test.
Analyse le diff et explique :
1. **La cause exacte du bug** introduit par ce commit.
2. **La ligne ou fonction incriminée**.
3. **Le correctif recommandé** pour rétablir le test."

    local user_prompt="Commande de test défaillante : ${test_command}
Commit fautif : ${culprit_hash}

Diff du commit :
${culprit_diff:0:4000}"

    local analysis
    analysis="$(ai_generate_text "$sys_prompt" "$user_prompt" 800 || true)"
    ui_spinner_stop 0 "Diagnostic IA prêt"

    echo ""
    echo -e "${COLOR_BOLD}${COLOR_MAGENTA}── Diagnostic & Explication de la Régression ───────────────────${COLOR_RESET}"
    if [[ -n "$analysis" ]]; then
        echo -e "$analysis"
    else
        echo -e "  Consultez le diff avec : git show ${culprit_hash}"
    fi
    echo -e "${COLOR_BOLD}${COLOR_MAGENTA}────────────────────────────────────────────────────────────────${COLOR_RESET}"
    echo ""
}

