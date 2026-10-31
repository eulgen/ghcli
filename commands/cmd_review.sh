#!/usr/bin/env bash
# ==============================================================================
# commands/cmd_review.sh - Contrôle Qualité & Revue IA avant Commit / Push
# Responsabilité : Détection de fuites de clés/debug, revue sémantique par l'IA.
# ==============================================================================

SHIP_ROOT="${SHIP_ROOT:-${GHCLI_ROOT:-$(cd -P "$(dirname "${BASH_SOURCE[0]}")/.." >/dev/null 2>&1 && pwd)}}"
# shellcheck source=lib/git_utils.sh
source "${SHIP_ROOT}/lib/git_utils.sh"
# shellcheck source=lib/ai_client.sh
source "${SHIP_ROOT}/lib/ai_client.sh"
# shellcheck source=lib/ui.sh
source "${SHIP_ROOT}/lib/ui.sh"

cmd_review() {
    ui_title "Contrôle Qualité & Pré-Revue de Code"

    if ! git_is_repo; then
        ui_error "Vous devez être dans un dépôt Git."
        return 1
    fi

    # Récupérer le diff staged en priorité, sinon unstaged
    local diff_text=""
    local diff_type="indexées (staged)"
    if git_has_staged; then
        diff_text="$(git_get_cached_diff 500)"
    else
        diff_type="de l'arbre de travail (non indexées)"
        diff_text="$(git diff --unified=3 2>/dev/null | head -n 500 || echo "")"
    fi

    if [[ -z "$diff_text" ]]; then
        ui_info "Aucune modification à analyser. Votre arbre de travail est propre."
        return 0
    fi

    echo -e "  ${COLOR_GRAY}Analyse des modifications ${diff_type}...${COLOR_RESET}"
    echo ""

    # 1. Scanner de sécurité local rapide
    local warnings_found=0

    # Détection de tokens / secrets
    if echo "$diff_text" | grep -iE '^\+[^+].*(ghp_[a-zA-Z0-9]{36}|AI_API_KEY|AKIA[0-9A-Z]{16}|bearer [a-zA-Z0-9_\-\.]{20,}|-----BEGIN PRIVATE KEY-----)' >/dev/null 2>&1; then
        ui_warn "Alerte Sécurité : Clé d'API, mot de passe ou jeton privé suspect détecté dans le diff !"
        warnings_found=$((warnings_found + 1))
    fi

    # Détection de résidus de debug
    if echo "$diff_text" | grep -iE '^\+[^+].*(console\.log|debugger;|print\(["'"'"']test|var_dump\(|binding\.pry|import pdb|pdb\.set_trace)' >/dev/null 2>&1; then
        ui_warn "Alerte Debug : Présence d'instructions de débogage temporaires (console.log / print / debugger)."
        warnings_found=$((warnings_found + 1))
    fi

    # Détection de fichiers sensibles indexés
    local sensitive_files
    sensitive_files="$(git diff --cached --name-only 2>/dev/null | grep -iE '(\.env$|\.pem$|\.key$|id_rsa|\.pfx$)' || true)"
    if [[ -n "$sensitive_files" ]]; then
        ui_error "Fichier sensible détecté dans les modifications indexées : ${sensitive_files}"
        warnings_found=$((warnings_found + 1))
    fi

    if [[ $warnings_found -eq 0 ]]; then
        ui_success "Contrôles locaux d'hygiène réussis (aucun secret ni reliquat de debug évident)."
    fi

    echo ""
    # 2. Analyse IA
    ui_spinner_start "L'IA examine l'architecture et les modifications..."
    local ai_report
    ai_report="$(ai_review_diff "$diff_text")"
    ui_spinner_stop 0 "Revue de code prête"

    echo ""
    echo -e "${COLOR_BOLD}${COLOR_CYAN}── Rapport de Revue de Code ───────────────────────────────────${COLOR_RESET}"
    if [[ -n "$ai_report" ]]; then
        echo -e "$ai_report"
    else
        echo -e "  ${COLOR_GREEN}✔ Aucun problème majeur détecté dans ce diff.${COLOR_RESET}"
    fi
    echo -e "${COLOR_BOLD}${COLOR_CYAN}────────────────────────────────────────────────────────────────${COLOR_RESET}"
    echo ""
}

