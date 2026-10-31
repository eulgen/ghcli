#!/usr/bin/env bash
# ==============================================================================
# commands/cmd_worktree.sh - Gestion Avancée des Worktrees & Hotfix Isolés
# Responsabilité : Naviguer, créer des worktrees et isoler les hotfixes d'urgence.
# ==============================================================================

SHIP_ROOT="${SHIP_ROOT:-${GHCLI_ROOT:-$(cd -P "$(dirname "${BASH_SOURCE[0]}")/.." >/dev/null 2>&1 && pwd)}}"
# shellcheck source=lib/git_utils.sh
source "${SHIP_ROOT}/lib/git_utils.sh"
# shellcheck source=lib/github.sh
source "${SHIP_ROOT}/lib/github.sh"
# shellcheck source=lib/ui.sh
source "${SHIP_ROOT}/lib/ui.sh"

worktree_list() {
    ui_title "Worktrees Git Actifs"

    if ! git_is_repo; then
        ui_error "Vous devez être dans un dépôt Git."
        return 1
    fi

    local raw_list
    raw_list="$(git worktree list 2>/dev/null || true)"

    if [[ -z "$raw_list" ]]; then
        ui_info "Aucun worktree actif."
        return 0
    fi

    echo -e "${COLOR_GRAY}Chemin | Hash | Branche${COLOR_RESET}"
    ui_divider
    while IFS= read -r line; do
        [[ -z "$line" ]] && continue
        local path hash branch
        path="$(echo "$line" | awk '{print $1}')"
        hash="$(echo "$line" | awk '{print $2}')"
        branch="$(echo "$line" | cut -d' ' -f3- | tr -d '[]')"
        echo -e "  ${COLOR_CYAN}${path}${COLOR_RESET}  ${COLOR_GRAY}[${hash}]${COLOR_RESET}  ${COLOR_GREEN}${branch}${COLOR_RESET}"
    done <<< "$raw_list"
    echo ""
}

worktree_add() {
    local target_branch="${1:-}"
    local path="${2:-}"

    if ! git_is_repo; then
        ui_error "Vous devez être dans un dépôt Git."
        return 1
    fi

    if [[ -z "$target_branch" ]]; then
        target_branch="$(ui_prompt "Nom de la branche pour le worktree")"
    fi
    [[ -z "$target_branch" ]] && { ui_error "Branche requise."; return 1; }

    if [[ -z "$path" ]]; then
        local safe_name
        safe_name="$(echo "$target_branch" | sed -E 's/[^a-zA-Z0-9_-]+/-/g')"
        path="../worktree-${safe_name}"
    fi

    ui_spinner_start "Création du worktree sur '${path}' pour la branche '${target_branch}'..."
    if git rev-parse --verify "$target_branch" >/dev/null 2>&1; then
        git worktree add "$path" "$target_branch" >/dev/null 2>&1
    else
        git worktree add -b "$target_branch" "$path" >/dev/null 2>&1
    fi
    local ret=$?
    ui_spinner_stop "$ret" ""

    if [[ $ret -eq 0 ]]; then
        ui_success "Worktree créé avec succès dans : ${path}"
        echo -e "  ${COLOR_GRAY}Pour y accéder :${COLOR_RESET} ${COLOR_BOLD}cd ${path}${COLOR_RESET}"
    else
        ui_error "Échec de la création du worktree."
        return 1
    fi
}

worktree_remove() {
    local path="${1:-}"

    if [[ -z "$path" ]]; then
        local w_list=()
        while IFS= read -r line; do
            local p
            p="$(echo "$line" | awk '{print $1}')"
            [[ -n "$p" ]] && w_list+=("$p")
        done < <(git worktree list 2>/dev/null)

        if [[ ${#w_list[@]} -le 1 ]]; then
            ui_info "Aucun worktree secondaire à supprimer."
            return 0
        fi

        local choice
        choice="$(ui_menu_select "Choisissez le worktree à supprimer :" "${w_list[@]:1}")" || return 0
        path="${w_list[$((choice + 1))]}"
    fi

    if ui_confirm "Confirmez-vous la suppression du worktree '${path}' ?" "N"; then
        if git worktree remove "$path" 2>/dev/null || git worktree remove --force "$path" 2>/dev/null; then
            ui_success "Worktree supprimé avec succès."
        else
            ui_error "Impossible de supprimer le worktree."
            return 1
        fi
    fi
}

hotfix_start() {
    local name="${1:-}"

    if ! git_is_repo; then
        ui_error "Vous devez être dans un dépôt Git."
        return 1
    fi

    if [[ -z "$name" ]]; then
        name="$(ui_prompt "Nom du bugfix / hotfix (ex: auth-crash)")"
    fi
    [[ -z "$name" ]] && { ui_error "Nom requis."; return 1; }

    local clean_name
    clean_name="$(echo "$name" | sed -E 's/[^a-zA-Z0-9_-]+/-/g')"
    local branch="hotfix/${clean_name}"
    local tmp_dir
    tmp_dir="$(mktemp -d -t ship-hotfix-XXXXXX)"

    local base_branch="main"
    git rev-parse --verify master >/dev/null 2>&1 && ! git rev-parse --verify main >/dev/null 2>&1 && base_branch="master"

    ui_title "Lancement d'un Hotfix Isolé : ${branch}"
    echo -e "  ${COLOR_GRAY}Base     :${COLOR_RESET} ${COLOR_CYAN}${base_branch}${COLOR_RESET}"
    echo -e "  ${COLOR_GRAY}Dossier  :${COLOR_RESET} ${COLOR_MAGENTA}${tmp_dir}${COLOR_RESET}"
    echo ""

    ui_spinner_start "Création du worktree temporaire..."
    git worktree add -b "$branch" "$tmp_dir" "$base_branch" >/dev/null 2>&1
    local ret=$?
    ui_spinner_stop "$ret" ""

    if [[ $ret -ne 0 ]]; then
        ui_error "Impossible de créer le worktree de hotfix."
        rm -rf "$tmp_dir"
        return 1
    fi

    ui_success "Environnement de hotfix isolé prêt !"
    echo -e "  ${COLOR_BOLD}Votre session courante n'est PAS modifiée.${COLOR_RESET}"
    echo ""
    echo -e "  Pour travailler dans ce hotfix :"
    echo -e "    ${COLOR_CYAN}cd ${tmp_dir}${COLOR_RESET}"
    echo -e "    ${COLOR_GRAY}# Corrigez le bug, puis :${COLOR_RESET}"
    echo -e "    ${COLOR_CYAN}ship commit && ship push && ship pr${COLOR_RESET}"
    echo ""
    echo -e "  Une fois terminé, nettoyez le worktree avec :"
    echo -e "    ${COLOR_YELLOW}git worktree remove ${tmp_dir}${COLOR_RESET}"
}

try_pr() {
    local pr_num="${1:-}"
    if [[ -z "$pr_num" ]]; then
        pr_num="$(ui_prompt "Numéro de la Pull Request à tester")"
    fi
    [[ -z "$pr_num" ]] && { ui_error "Numéro requis."; return 1; }

    ui_title "Test Isolé de la Pull Request #${pr_num}"
    local tmp_dir
    tmp_dir="$(mktemp -d -t "ship-pr-${pr_num}-XXXXXX")"

    ui_spinner_start "Récupération de la PR #${pr_num} depuis GitHub..."
    if command -v gh >/dev/null 2>&1; then
        gh pr checkout "$pr_num" -b "pr-try-${pr_num}" >/dev/null 2>&1 || true
    else
        git fetch origin "pull/${pr_num}/head:pr-try-${pr_num}" >/dev/null 2>&1 || true
    fi
    git worktree add "$tmp_dir" "pr-try-${pr_num}" >/dev/null 2>&1
    local ret=$?
    ui_spinner_stop "$ret" ""

    if [[ $ret -eq 0 ]]; then
        ui_success "La PR #${pr_num} a été déployée dans un worktree isolé :"
        echo -e "  ${COLOR_CYAN}cd ${tmp_dir}${COLOR_RESET}"
        echo -e "  ${COLOR_GRAY}Testez sans risquer de salir votre dépôt courant.${COLOR_RESET}"
    else
        ui_error "Impossible de préparer la PR #${pr_num}."
        rm -rf "$tmp_dir"
        return 1
    fi
}

cmd_worktree() {
    local subcmd="${1:-list}"
    shift || true

    case "$subcmd" in
        list|ls)
            worktree_list
            ;;
        add|new)
            worktree_add "${1:-}" "${2:-}"
            ;;
        remove|rm|delete)
            worktree_remove "${1:-}"
            ;;
        hotfix)
            hotfix_start "${1:-}"
            ;;
        try|pr)
            try_pr "${1:-}"
            ;;
        *)
            worktree_list
            ;;
    esac
}

cmd_hotfix() {
    hotfix_start "$@"
}

