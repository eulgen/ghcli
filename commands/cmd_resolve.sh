#!/usr/bin/env bash
# ==============================================================================
# commands/cmd_resolve.sh - Assistant Interactif de Résolution des Conflits Git
# Responsabilité : Détecter les fichiers en conflit, guider le choix (ours/theirs/IA).
# ==============================================================================

SHIP_ROOT="${SHIP_ROOT:-${GHCLI_ROOT:-$(cd -P "$(dirname "${BASH_SOURCE[0]}")/.." >/dev/null 2>&1 && pwd)}}"
# shellcheck source=lib/git_utils.sh
source "${SHIP_ROOT}/lib/git_utils.sh"
# shellcheck source=lib/ai_client.sh
source "${SHIP_ROOT}/lib/ai_client.sh"
# shellcheck source=lib/ui.sh
source "${SHIP_ROOT}/lib/ui.sh"

cmd_resolve() {
    ui_title "Assistant de Résolution des Conflits de Fusion"

    if ! git_is_repo; then
        ui_error "Vous devez être dans un dépôt Git."
        return 1
    fi

    local conflicted_files=()
    while IFS= read -r file; do
        [[ -n "$file" ]] && conflicted_files+=("$file")
    done < <(git diff --name-only --diff-filter=U 2>/dev/null)

    if [[ ${#conflicted_files[@]} -eq 0 ]]; then
        ui_success "Aucun conflit de fusion détecté dans votre dépôt !"
        return 0
    fi

    echo -e "  ${COLOR_YELLOW}[!] ${#conflicted_files[@]} fichier(s) en état de conflit détecté(s) :${COLOR_RESET}"
    for f in "${conflicted_files[@]}"; do
        echo -e "    ${COLOR_RED}• ${f}${COLOR_RESET}"
    done
    echo ""

    for file in "${conflicted_files[@]}"; do
        ui_divider
        echo -e "${COLOR_BOLD}Résolution de :${COLOR_RESET} ${COLOR_CYAN}${file}${COLOR_RESET}"

        local options=(
            "Conserver NOTRE version (ours / current)"
            "Conserver LEUR version (theirs / incoming)"
            "Ouvrir le fichier dans votre éditeur (\$EDITOR)"
            "Résolution assistée par IA"
            "Passer ce fichier pour le moment"
        )

        local choice
        choice="$(ui_menu_select "Comment souhaitez-vous résoudre ${file} ?" "${options[@]}")" || continue

        case "$choice" in
            0) # Ours
                git checkout --ours -- "$file"
                git add "$file"
                ui_success "Version locale (ours) retenue pour ${file}."
                ;;
            1) # Theirs
                git checkout --theirs -- "$file"
                git add "$file"
                ui_success "Version distante (theirs) retenue pour ${file}."
                ;;
            2) # Editeur
                local editor="${EDITOR:-${VISUAL:-nano}}"
                command -v "$editor" >/dev/null 2>&1 || editor="nano"
                "$editor" "$file"
                if ui_confirm "Le conflit est-il résolu dans ${file} ?" "Y"; then
                    git add "$file"
                    ui_success "${file} marqué comme résolu et indexé."
                fi
                ;;
            3) # IA
                ui_spinner_start "L'IA analyse les blocs <<<<<<< et >>>>>>> pour fusionner proprement..."
                local content
                content="$(cat "$file" 2>/dev/null || echo "")"
                local sys_prompt="Tu es un résolveur de conflits Git expert. Reçois le fichier avec des marqueurs <<<<<<<, =======, >>>>>>> et renvoie UNIQUEMENT le code résolu final en intégrant intelligemment les deux modifications sans aucun marqueur de conflit, sans balises markdown."
                local resolved
                resolved="$(ai_generate_text "$sys_prompt" "${content:0:4000}" 1500 || true)"
                ui_spinner_stop 0 ""

                if [[ -n "$resolved" && ! "$resolved" =~ "<<<<<<<" ]]; then
                    echo "$resolved" > "$file"
                    git add "$file"
                    ui_success "Conflit fusionné par IA et indexé pour ${file} !"
                else
                    ui_warn "Impossible de résoudre automatiquement. Ouverture manuelle recommandée."
                fi
                ;;
            4) # Passer
                ui_info "Fichier ignoré pour l'instant."
                ;;
        esac
    done

    # Vérification restante
    local remaining
    remaining="$(git diff --name-only --diff-filter=U 2>/dev/null | wc -l | tr -d ' ')"
    if [[ "$remaining" -eq 0 ]]; then
        ui_divider
        ui_success "Tous les conflits ont été résolus !"
        if [[ -d ".git/rebase-merge" || -d ".git/rebase-apply" ]]; then
            ui_info "Pour poursuivre le rebase : 'git rebase --continue'"
        elif [[ -f ".git/MERGE_HEAD" ]]; then
            ui_info "Pour finaliser la fusion : 'ship commit'"
        fi
    else
        ui_warn "Il reste ${remaining} fichier(s) en conflit à régler."
    fi
}

