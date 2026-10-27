#!/usr/bin/env bash
# ==============================================================================
# commands/cmd_status.sh - Tableau de bord visuel de l'état du dépôt
# Responsabilité : Synthèse claire de la branche, de l'amont et de l'arbre Git.
# ==============================================================================

SHIP_ROOT="${SHIP_ROOT:-${GHCLI_ROOT:-$(cd -P "$(dirname "${BASH_SOURCE[0]}")/.." >/dev/null 2>&1 && pwd)}}"
# shellcheck source=lib/git_utils.sh
source "${SHIP_ROOT}/lib/git_utils.sh"
# shellcheck source=lib/tracker.sh
source "${SHIP_ROOT}/lib/tracker.sh"
# shellcheck source=lib/watcher.sh
source "${SHIP_ROOT}/lib/watcher.sh"

cmd_status() {
    if ! git_is_repo; then
        ui_error "Vous n'êtes pas dans un dépôt Git."
        return 1
    fi

    # Détection des symboles : privilégier UTF-8 si supporté par l'environnement
    local b_tl="╭" b_bl="╰" b_v="│" b_ml="├"
    local dot="●"
    if [[ ! "${LANG:-}" =~ UTF-8|utf-8 ]] && [[ ! "${LC_ALL:-}" =~ UTF-8|utf-8 ]]; then
        b_tl="+"
        b_bl="+"
        b_v="|"
        b_ml="+"
        dot="*"
    fi

    local border="${COLOR_CYAN}"
    local divider="${COLOR_GRAY}"

    local current_branch
    current_branch="$(git_current_branch)"
    local remote_name
    remote_name="$(git_remote_name)"

    echo ""
    echo -e "${border}${b_tl}──${COLOR_BOLD} ship status ${border}──────────────────────────────────────────────────${COLOR_RESET}"

    # 1. Branche & Amont
    echo -e "${border}${b_v}${COLOR_RESET}  ${COLOR_BOLD}Branche${COLOR_RESET}    : ${COLOR_CYAN}${COLOR_BOLD}${current_branch}${COLOR_RESET}"

    if [[ -n "$remote_name" ]] && git_has_upstream "$current_branch"; then
        local ahead behind
        read -r ahead behind < <(git_get_sync_status "$current_branch")
        local sync_badge=""
        if [[ "$ahead" -eq 0 && "$behind" -eq 0 ]]; then
            sync_badge="${COLOR_GREEN}[✔ À jour]${COLOR_RESET}"
        elif [[ "$ahead" -gt 0 && "$behind" -eq 0 ]]; then
            sync_badge="${COLOR_BLUE}[↑ ${ahead} en avance]${COLOR_RESET}"
        elif [[ "$behind" -gt 0 && "$ahead" -eq 0 ]]; then
            sync_badge="${COLOR_YELLOW}[↓ ${behind} en retard - faites 'ship sync']${COLOR_RESET}"
        else
            sync_badge="${COLOR_YELLOW}[↑ ${ahead} | ↓ ${behind} divergent]${COLOR_RESET}"
        fi
        echo -e "${border}${b_v}${COLOR_RESET}  ${COLOR_BOLD}Amont${COLOR_RESET}      : ${COLOR_BLUE}${remote_name}/${current_branch}${COLOR_RESET}  ${sync_badge}"
    else
        echo -e "${border}${b_v}${COLOR_RESET}  ${COLOR_BOLD}Amont${COLOR_RESET}      : ${COLOR_GRAY}(Aucun amont relié - 'ship push' le configurera)${COLOR_RESET}"
    fi

    # Dernier commit
    local last_commit_log
    last_commit_log="$(git log -1 --pretty=format:"%h - %s (%cr) <%an>" 2>/dev/null || echo "Aucun commit dans ce dépôt")"
    echo -e "${border}${b_v}${COLOR_RESET}  ${COLOR_BOLD}Dernier${COLOR_RESET}    : ${COLOR_GRAY}${last_commit_log}${COLOR_RESET}"

    # 2. Arbre de travail
    echo -e "${divider}${b_ml}── ${COLOR_BOLD}Arbre de travail${COLOR_RESET} ${divider}────────────────────────────────────────────${COLOR_RESET}"

    local staged_count unstaged_count untracked_count
    read -r staged_count unstaged_count untracked_count < <(git_get_counts)

    if [[ "$staged_count" -eq 0 && "$unstaged_count" -eq 0 && "$untracked_count" -eq 0 ]]; then
        echo -e "${border}${b_v}${COLOR_RESET}  ${COLOR_GREEN}✔ Arbre de travail propre, aucune modification en attente.${COLOR_RESET}"
    else
        echo -e "${border}${b_v}${COLOR_RESET}  ${COLOR_GREEN}${dot} ${staged_count} indexé(s)${COLOR_RESET}  •  ${COLOR_YELLOW}${dot} ${unstaged_count} modifié(s)${COLOR_RESET}  •  ${COLOR_RED}${dot} ${untracked_count} non-suivi(s)${COLOR_RESET}"
        echo -e "${border}${b_v}${COLOR_RESET}  ${COLOR_GRAY}Aperçu des modifications :${COLOR_RESET}"

        local count=0
        local max_preview=5
        while IFS= read -r line; do
            [[ -z "$line" ]] && continue
            count=$((count + 1))
            if [[ $count -le $max_preview ]]; then
                local st="${line:0:2}"
                local file="${line:3}"
                local st_color="${COLOR_YELLOW}"
                if [[ "$st" == "??" ]]; then
                    st_color="${COLOR_RED}"
                elif [[ "${st:0:1}" != " " ]]; then
                    st_color="${COLOR_GREEN}"
                fi
                echo -e "${border}${b_v}${COLOR_RESET}    ${st_color}${st}${COLOR_RESET}  ${file}"
            fi
        done < <(git_get_changes_list)

        if [[ $count -gt $max_preview ]]; then
            echo -e "${border}${b_v}${COLOR_RESET}    ${COLOR_GRAY}... et $((count - max_preview)) autre(s) fichier(s)${COLOR_RESET}"
        fi
    fi

    # 3. Session & Surveillance
    echo -e "${divider}${b_ml}── ${COLOR_BOLD}Session & Surveillance${COLOR_RESET} ${divider}──────────────────────────────────────${COLOR_RESET}"

    local tracker_file
    tracker_file="$(tracker_file_path)"
    local tracker_info="Inactif"
    if [[ -f "$tracker_file" ]]; then
        local log_lines
        log_lines="$(wc -l < "$tracker_file" | tr -d ' ')"
        tracker_info="${COLOR_CYAN}$(basename "$tracker_file")${COLOR_RESET} (${log_lines} lignes)"
    fi
    echo -e "${border}${b_v}${COLOR_RESET}  ${COLOR_GRAY}Journal local :${COLOR_RESET} ${tracker_info}"

    if watcher_is_running; then
        local w_pid
        w_pid="$(watcher_get_pid)"
        echo -e "${border}${b_v}${COLOR_RESET}  ${COLOR_GRAY}Watcher       :${COLOR_RESET} ${COLOR_GREEN}Actif (PID: ${w_pid})${COLOR_RESET}"
    else
        echo -e "${border}${b_v}${COLOR_RESET}  ${COLOR_GRAY}Watcher       :${COLOR_RESET} ${COLOR_YELLOW}Inactif${COLOR_RESET} ${COLOR_GRAY}(lancez 'ship watch start')${COLOR_RESET}"
    fi

    # Clôture du cadre
    echo -e "${border}${b_bl}────────────────────────────────────────────────────────────────${COLOR_RESET}"
    echo ""

    # Conseil contextuel intelligent
    if [[ "$staged_count" -gt 0 || "$unstaged_count" -gt 0 || "$untracked_count" -gt 0 ]]; then
        echo -e "  ${COLOR_BLUE}💡 Conseil :${COLOR_RESET} Lancez '${COLOR_BOLD}ship commit${COLOR_RESET}' pour enregistrer vos modifications."
    elif [[ -n "$remote_name" ]] && git_has_upstream "$current_branch"; then
        local a b
        read -r a b < <(git_get_sync_status "$current_branch")
        if [[ "$a" -gt 0 ]]; then
            echo -e "  ${COLOR_BLUE}💡 Conseil :${COLOR_RESET} Lancez '${COLOR_BOLD}ship push${COLOR_RESET}' pour publier vos commits sur ${remote_name}."
        elif [[ "$b" -gt 0 ]]; then
            echo -e "  ${COLOR_BLUE}💡 Conseil :${COLOR_RESET} Lancez '${COLOR_BOLD}ship sync${COLOR_RESET}' pour intégrer les commits distants."
        else
            echo -e "  ${COLOR_GREEN}✨ Votre dépôt est parfaitement à jour et synchronisé.${COLOR_RESET}"
        fi
    else
        echo -e "  ${COLOR_GREEN}✨ Votre arbre de travail est propre.${COLOR_RESET}"
    fi
    echo ""
}
