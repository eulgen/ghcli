#!/usr/bin/env bash
# ==============================================================================
# commands/cmd_doctor.sh - Checkup de Santé & Optimisation du Dépôt Git
# Responsabilité : Détecter les gros fichiers, branches orphelines, santé Git/GitHub.
# ==============================================================================

SHIP_ROOT="${SHIP_ROOT:-${GHCLI_ROOT:-$(cd -P "$(dirname "${BASH_SOURCE[0]}")/.." >/dev/null 2>&1 && pwd)}}"
# shellcheck source=lib/git_utils.sh
source "${SHIP_ROOT}/lib/git_utils.sh"
# shellcheck source=lib/github.sh
source "${SHIP_ROOT}/lib/github.sh"
# shellcheck source=lib/watcher.sh
source "${SHIP_ROOT}/lib/watcher.sh"
# shellcheck source=lib/ui.sh
source "${SHIP_ROOT}/lib/ui.sh"

cmd_doctor() {
    local auto_fix=0
    [[ "${1:-}" == "--fix" || "${1:-}" == "-f" ]] && auto_fix=1

    ui_title "Checkup de Santé & Diagnostic du Dépôt (ship doctor)"

    if ! git_is_repo; then
        ui_error "Vous devez être dans un dépôt Git."
        return 1
    fi

    local issues_count=0

    # 1. Taille du dossier .git
    local git_dir_size="Inconnue"
    if [[ -d ".git" ]]; then
        git_dir_size="$(du -sh .git 2>/dev/null | cut -f1 || echo "N/A")"
    fi
    echo -e "  ${COLOR_GRAY}• Taille de la base .git       :${COLOR_RESET} ${COLOR_CYAN}${git_dir_size}${COLOR_RESET}"

    # 2. Recherche de gros fichiers (> 10 Mo) dans l'arbre de travail
    local large_files=()
    while IFS= read -r f; do
        [[ -n "$f" ]] && large_files+=("$f")
    done < <(find . -not -path '*/.*' -size +10M 2>/dev/null || true)

    if [[ ${#large_files[@]} -gt 0 ]]; then
        echo -e "  ${COLOR_YELLOW}• Gros fichiers détectés (>10Mo) :${COLOR_RESET} ${COLOR_RED}${large_files[*]}${COLOR_RESET} (Recommandation: Git LFS)"
        issues_count=$((issues_count + 1))
    else
        echo -e "  ${COLOR_GREEN}• Fichiers volumineux          :${COLOR_RESET} [✔] Aucun fichier > 10 Mo"
    fi

    # 3. Branches locales orphelines (dont le remote a disparu)
    local gone_branches=()
    git fetch --prune >/dev/null 2>&1 || true
    while IFS= read -r b; do
        [[ -n "$b" ]] && gone_branches+=("$b")
    done < <(git branch -vv 2>/dev/null | grep ': gone]' | awk '{print $1}' | tr -d '*+' || true)

    if [[ ${#gone_branches[@]} -gt 0 ]]; then
        echo -e "  ${COLOR_YELLOW}• Branches orphelines (gone)   :${COLOR_RESET} ${COLOR_YELLOW}${#gone_branches[@]} branche(s) morte(s) restante(s)${COLOR_RESET}"
        issues_count=$((issues_count + 1))
    else
        echo -e "  ${COLOR_GREEN}• Branches orphelines (gone)   :${COLOR_RESET} [✔] Propre (aucune branche morte)"
    fi

    # 4. Vérification Authentification GitHub
    if github_is_authenticated; then
        echo -e "  ${COLOR_GREEN}• Connexion GitHub             :${COLOR_RESET} [✔] Authentifié"
    else
        echo -e "  ${COLOR_YELLOW}• Connexion GitHub             :${COLOR_RESET} [!] Non configuré ou déconnecté ('gh auth login' ou GITHUB_TOKEN)"
    fi

    # 5. Démon de surveillance (Watcher)
    if watcher_is_running; then
        local w_pid
        w_pid="$(watcher_get_pid)"
        echo -e "  ${COLOR_GREEN}• Watcher en arrière-plan      :${COLOR_RESET} [✔] Actif (PID: ${w_pid})"
    else
        echo -e "  ${COLOR_GRAY}• Watcher en arrière-plan      :${COLOR_RESET} Inactif (facultatif)"
    fi

    # 6. Intégrité Git (fsck)
    if git fsck --quick >/dev/null 2>&1; then
        echo -e "  ${COLOR_GREEN}• Intégrité des objets Git     :${COLOR_RESET} [✔] Aucun objet corrompu"
    else
        echo -e "  ${COLOR_RED}• Intégrité des objets Git     :${COLOR_RESET} [✘] Anomalie détectée"
        issues_count=$((issues_count + 1))
    fi

    echo ""
    ui_divider

    if [[ $issues_count -eq 0 ]]; then
        ui_success "Félicitations ! Votre dépôt Git est en parfaite santé."
        return 0
    fi

    ui_warn "${issues_count} optimisation(s) ou problème(s) détecté(s)."

    if [[ $auto_fix -eq 1 ]] || ui_confirm "Souhaitez-vous lancer la réparation automatique (--fix) ?" "Y"; then
        ui_spinner_start "Nettoyage et optimisation en cours..."

        # Supprimer les branches orphelines
        if [[ ${#gone_branches[@]} -gt 0 ]]; then
            for gb in "${gone_branches[@]}"; do
                git branch -D "$gb" >/dev/null 2>&1 || true
            done
        fi

        # Garbage collection & compression
        git gc --auto --quiet 2>/dev/null || true
        ui_spinner_stop 0 "Réparation et optimisation terminées !"
        ui_success "Dépôt nettoyé et compacté avec succès."
    fi
}

