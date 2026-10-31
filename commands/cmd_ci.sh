#!/usr/bin/env bash
# ==============================================================================
# commands/cmd_ci.sh - Surveillance et Diagnostic IA des CI/CD GitHub Actions
# Responsabilité : Suivi des builds, alertes, diagnostic des erreurs CI avec l'IA.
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

ci_status() {
    ui_title "Statut des GitHub Actions (CI/CD)"

    local current_branch
    current_branch="$(git_current_branch 2>/dev/null || echo "")"
    local slug
    slug="$(github_get_repo_slug)"

    if [[ -z "$slug" ]]; then
        ui_error "Dépôt GitHub introuvable."
        return 1
    fi

    echo -e "  ${COLOR_GRAY}Dépôt  :${COLOR_RESET} ${COLOR_CYAN}${slug}${COLOR_RESET}"
    echo -e "  ${COLOR_GRAY}Branche:${COLOR_RESET} ${COLOR_BOLD}${current_branch}${COLOR_RESET}"
    echo ""

    ui_spinner_start "Récupération des workflows GitHub Actions..."
    local runs_raw
    runs_raw="$(github_list_runs "$current_branch" 6)"
    ui_spinner_stop 0 ""

    if [[ -z "$runs_raw" || "$runs_raw" == "[]" ]]; then
        ui_info "Aucun workflow GitHub Actions trouvé pour la branche '${current_branch}'."
        return 0
    fi

    if command -v jq >/dev/null 2>&1; then
        echo "$runs_raw" | jq -r '.[] | 
            (if .conclusion == "success" then "\u001b[38;5;42m[✔ SUCCÈS]\u001b[0m"
             elif .conclusion == "failure" then "\u001b[38;5;196m[✘ ÉCHEC]\u001b[0m"
             elif .status == "in_progress" then "\u001b[38;5;214m[⏳ EN COURS]\u001b[0m"
             elif .status == "queued" then "\u001b[38;5;244m[⌛ EN ATTENTE]\u001b[0m"
             else "\u001b[38;5;75m[\(.status // "INCONNU")]\u001b[0m" end) +
            " \u001b[1m\(.name // "Workflow")\u001b[0m \u001b[38;5;244m(\(.databaseId // .id // ""))\u001b[0m\n   \u001b[38;5;244mBranche: \(.headBranch // .head_branch // "") | URL: \u001b[38;5;75m\(.url // .html_url // "")\u001b[0m\n"'
    else
        echo "$runs_raw" | head -n 30
    fi

    echo ""
    echo -e "  ${COLOR_GRAY}Commandes disponibles :${COLOR_RESET}"
    echo -e "    ${COLOR_CYAN}ship ci watch${COLOR_RESET}    - Suivre l'exécution en temps réel"
    echo -e "    ${COLOR_CYAN}ship ci explain${COLOR_RESET}  - Analyser l'échec d'un workflow avec l'IA"
}

ci_watch() {
    ui_title "Surveillance en direct de la CI"
    local current_branch
    current_branch="$(git_current_branch 2>/dev/null || echo "")"

    if command -v gh >/dev/null 2>&1; then
        ui_info "Lancement du suivi en temps réel via gh run watch..."
        gh run watch || true
        return 0
    fi

    ui_spinner_start "Surveillance du dernier run GitHub Actions..."
    local finished=0
    local count=0
    while [[ $finished -eq 0 && $count -lt 30 ]]; do
        sleep 5
        local runs
        runs="$(github_list_runs "$current_branch" 1)"
        if echo "$runs" | grep -q '"conclusion": *"success"'; then
            finished=1
            ui_spinner_stop 0 "Le workflow CI s'est terminé avec SUCCÈS [✔]"
            return 0
        elif echo "$runs" | grep -q '"conclusion": *"failure"'; then
            finished=1
            ui_spinner_stop 1 "Le workflow CI a ÉCHOUÉ [✘]"
            echo ""
            ui_warn "Lancez 'ship ci explain' pour que l'IA analyse l'erreur."
            return 1
        fi
        count=$((count + 1))
    done

    ui_spinner_stop 0 "Temps d'attente dépassé ou run toujours en cours."
}

ci_explain() {
    ui_title "Diagnostic IA de l'échec CI/CD"

    local current_branch
    current_branch="$(git_current_branch 2>/dev/null || echo "")"
    local run_id="${1:-}"

    if [[ -z "$run_id" ]]; then
        ui_spinner_start "Recherche du dernier workflow ayant échoué..."
        local runs
        runs="$(github_list_runs "$current_branch" 5)"
        ui_spinner_stop 0 ""

        if command -v jq >/dev/null 2>&1; then
            run_id="$(echo "$runs" | jq -r '[.[] | select(.conclusion == "failure")][0].databaseId // [.[] | select(.conclusion == "failure")][0].id // empty' 2>/dev/null || true)"
        fi
    fi

    if [[ -z "$run_id" ]]; then
        ui_info "Aucun workflow en échec détecté récemment pour '${current_branch}'."
        return 0
    fi

    ui_info "Analyse du run échoué ID : ${run_id}"

    ui_spinner_start "Téléchargement des logs d'erreurs depuis GitHub..."
    local error_logs
    error_logs="$(github_get_failed_job_log "$run_id")"
    ui_spinner_stop 0 ""

    if [[ -z "$error_logs" ]]; then
        ui_error "Impossible de récupérer les logs d'erreurs pour ce run."
        return 1
    fi

    echo -e "${COLOR_GRAY}Extrait des logs d'erreur (500 premiers caractères) :${COLOR_RESET}"
    echo -e "${COLOR_RED}${error_logs:0:500}${COLOR_RESET}"
    echo ""

    ui_spinner_start "L'IA analyse le crash et élabore la solution..."
    local ai_diagnosis
    ai_diagnosis="$(ai_explain_ci_failure "GitHub Actions Run #${run_id}" "$error_logs")"
    ui_spinner_stop 0 "Diagnostic prêt"

    echo ""
    echo -e "${COLOR_BOLD}${COLOR_MAGENTA}── Diagnostic & Solution IA ────────────────────────────────────${COLOR_RESET}"
    echo -e "$ai_diagnosis"
    echo -e "${COLOR_BOLD}${COLOR_MAGENTA}────────────────────────────────────────────────────────────────${COLOR_RESET}"
    echo ""
}

cmd_ci() {
    local subcmd="${1:-status}"
    shift || true

    case "$subcmd" in
        status|list)
            ci_status
            ;;
        watch)
            ci_watch
            ;;
        explain|fix|debug)
            ci_explain "${1:-}"
            ;;
        *)
            ci_status
            ;;
    esac
}

