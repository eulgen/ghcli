#!/usr/bin/env bash
# ==============================================================================
# commands/cmd_branch.sh - Gestionnaire et sélecteur interactif de branches
# Responsabilité : Lister, basculer ou créer des branches rapidement.
# ==============================================================================

GHCLI_ROOT="${GHCLI_ROOT:-$(cd -P "$(dirname "${BASH_SOURCE[0]}")/.." >/dev/null 2>&1 && pwd)}"
# shellcheck source=lib/git_utils.sh
source "${GHCLI_ROOT}/lib/git_utils.sh"

cmd_branch() {
    ui_title "Gestionnaire interactif de branches"

    if ! git_is_repo; then
        ui_error "Vous n'êtes pas dans un dépôt Git."
        return 1
    fi

    local current_branch
    current_branch="$(git_current_branch)"

    # Récupérer les branches locales (triées par date de dernier commit)
    local branches=()
    while IFS= read -r b; do
        b="$(echo "$b" | tr -d ' *')"
        [[ -n "$b" ]] && branches+=("$b")
    done < <(git for-each-ref --sort=-committerdate refs/heads/ --format='%(refname:short)')

    if [[ ${#branches[@]} -eq 0 ]]; then
        ui_warn "Aucune branche locale trouvée."
        return 0
    fi

    echo -e "${COLOR_BOLD}Branches disponibles :${COLOR_RESET}"
    for i in "${!branches[@]}"; do
        local bname="${branches[$i]}"
        local num=$((i + 1))
        if [[ "$bname" == "$current_branch" ]]; then
            echo -e "  ${COLOR_GREEN}* [${num}] ${bname} (courante)${COLOR_RESET}"
        else
            echo -e "    [${num}] ${bname}"
        fi
    done
    echo ""
    echo -e "    ${COLOR_CYAN}[n]${COLOR_RESET} Créer une nouvelle branche et basculer dessus"
    echo -e "    ${COLOR_CYAN}[q]${COLOR_RESET} Quitter"
    echo ""

    local choice
    choice="$(ui_prompt "Votre choix" "q")"

    case "$choice" in
        q|Q)
            ui_info "Action annulée."
            return 0
            ;;
        n|N)
            local new_bname
            new_bname="$(ui_prompt "Nom de la nouvelle branche (ex: feat/auth)")"
            if [[ -z "$new_bname" ]]; then
                ui_error "Nom de branche invalide."
                return 1
            fi
            if git checkout -b "$new_bname"; then
                ui_success "Nouvelle branche '${new_bname}' créée et activée !"
            else
                ui_error "Échec de création de la branche."
            fi
            ;;
        *)
            if [[ "$choice" =~ ^[0-9]+$ ]] && (( choice >= 1 && choice <= ${#branches[@]} )); then
                local target_branch="${branches[$((choice - 1))]}"
                if [[ "$target_branch" == "$current_branch" ]]; then
                    ui_info "Vous êtes déjà sur la branche '${target_branch}'."
                else
                    git checkout "$target_branch"
                    ui_success "Bascule réussie sur '${target_branch}'."
                fi
            else
                ui_error "Sélection invalide."
            fi
            ;;
    esac
}
