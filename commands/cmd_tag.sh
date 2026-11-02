#!/usr/bin/env bash
# ==============================================================================
# commands/cmd_tag.sh - Gestionnaire Avancé de Tags Git (Reconnaissance & Suggestions)
# Responsabilité : Détecter, proposer avec l'IA, lister, créer, pousser et supprimer des tags.
# ==============================================================================

SHIP_ROOT="${SHIP_ROOT:-${GHCLI_ROOT:-$(cd -P "$(dirname "${BASH_SOURCE[0]}")/.." >/dev/null 2>&1 && pwd)}}"
# shellcheck source=lib/git_utils.sh
source "${SHIP_ROOT}/lib/git_utils.sh"
# shellcheck source=lib/ai_client.sh
source "${SHIP_ROOT}/lib/ai_client.sh"
# shellcheck source=lib/ui.sh
source "${SHIP_ROOT}/lib/ui.sh"

parse_semver() {
    local v="${1#v}"
    local core="${v%%-*}"
    local major=0 minor=0 patch=0
    local re_full='^([0-9]+)\.([0-9]+)\.([0-9]+)'
    local re_short='^([0-9]+)\.([0-9]+)'

    if [[ "$core" =~ $re_full ]]; then
        major="${BASH_REMATCH[1]}"
        minor="${BASH_REMATCH[2]}"
        patch="${BASH_REMATCH[3]}"
    elif [[ "$core" =~ $re_short ]]; then
        major="${BASH_REMATCH[1]}"
        minor="${BASH_REMATCH[2]}"
        patch=0
    fi
    echo "${major} ${minor} ${patch}"
}

# Calcul heuristique SemVer local pur
compute_next_semver() {
    local last_tag="$1"
    local scheme="$2"
    local commits="$3"

    local bump="patch"
    local has_feat=0
    local has_breaking=0

    local re_breaking='(BREAKING[[:space:]]CHANGE|!:)'
    local re_feat='^feat(\([a-zA-Z0-9_-]+\))?:'

    while IFS= read -r c; do
        [[ -z "$c" ]] && continue
        if [[ "$c" =~ $re_breaking ]]; then
            has_breaking=1
            break
        elif [[ "$c" =~ $re_feat ]]; then
            has_feat=1
        fi
    done <<< "$commits"

    if [[ $has_breaking -eq 1 ]]; then
        bump="major"
    elif [[ $has_feat -eq 1 ]]; then
        bump="minor"
    fi

    local major=0 minor=1 patch=0
    if [[ -n "$last_tag" ]]; then
        read -r major minor patch < <(parse_semver "$last_tag")
        case "$bump" in
            major) major=$((major + 1)); minor=0; patch=0 ;;
            minor) minor=$((minor + 1)); patch=0 ;;
            patch) patch=$((patch + 1)) ;;
        esac
    else
        major=1; minor=0; patch=0
    fi

    local prefix="v"
    [[ "$scheme" == "raw-semver" ]] && prefix=""

    echo "${prefix}${major}.${minor}.${patch}|${bump}"
}

# Rendu de la boîte visuelle de tag (cli-ux-design-system)
tag_render_card() {
    local last_tag="$1"
    local scheme="$2"
    local pending_count="$3"
    local suggested_tag="$4"
    local annotation="$5"

    local b_tl="╭" b_tr="╮" b_bl="╰" b_br="╯" b_v="│" b_h="─"
    if [[ ! "${LANG:-}" =~ UTF-8|utf-8 ]] && [[ ! "${LC_ALL:-}" =~ UTF-8|utf-8 ]]; then
        b_tl="+" b_tr="+" b_bl="+" b_br="+" b_v="|" b_h="-"
    fi

    local display_last="$last_tag"
    [[ -z "$display_last" ]] && display_last="Aucun - premiere version"

    echo ""
    echo -e "${COLOR_CYAN}${b_tl}${b_h}${b_h} [Analyse et Reconnaissance des Tags] $(printf "${b_h}%.0s" $(seq 1 19))${b_tr}${COLOR_RESET}"
    echo -e "${COLOR_CYAN}${b_v}${COLOR_RESET}  ${COLOR_BOLD}Dernier tag détecté :${COLOR_RESET} ${COLOR_YELLOW}${display_last}${COLOR_RESET}"
    echo -e "${COLOR_CYAN}${b_v}${COLOR_RESET}  ${COLOR_BOLD}Schéma détecté      :${COLOR_RESET} ${COLOR_BLUE}${scheme}${COLOR_RESET}"
    echo -e "${COLOR_CYAN}${b_v}${COLOR_RESET}  ${COLOR_BOLD}Commits en attente  :${COLOR_RESET} ${COLOR_MAGENTA}${pending_count} commit(s)${COLOR_RESET}"
    echo -e "${COLOR_CYAN}${b_v}${COLOR_RESET}"
    echo -e "${COLOR_CYAN}${b_v}${COLOR_RESET}  ${COLOR_BOLD}Prochain tag suggéré:${COLOR_RESET} ${COLOR_GREEN}${COLOR_BOLD}${suggested_tag}${COLOR_RESET}"
    if [[ -n "$annotation" ]]; then
        echo -e "${COLOR_CYAN}${b_v}${COLOR_RESET}  ${COLOR_BOLD}Annotation          :${COLOR_RESET} ${COLOR_GRAY}${annotation}${COLOR_RESET}"
    fi
    echo -e "${COLOR_CYAN}${b_bl}$(printf "${b_h}%.0s" $(seq 1 60))${b_br}${COLOR_RESET}"
    echo ""
}

tag_list() {
    ui_title "Tags du Dépôt Git"

    if ! git_is_repo; then
        ui_error "Vous devez être dans un dépôt Git."
        return 1
    fi

    local total_count
    total_count="$(git_get_tags_count)"

    if [[ "$total_count" -eq 0 ]]; then
        ui_info "Aucun tag créé sur ce dépôt."
        echo -e "  ${COLOR_GRAY}Créez votre premier tag avec :${COLOR_RESET} ${COLOR_CYAN}ship tag suggest${COLOR_RESET} ou ${COLOR_CYAN}ship tag create${COLOR_RESET}"
        return 0
    fi

    local latest_tag
    latest_tag="$(git_get_latest_tag)"
    local scheme
    scheme="$(git_detect_tag_scheme)"

    echo -e "  ${COLOR_GRAY}Total :${COLOR_RESET} ${COLOR_BOLD}${total_count}${COLOR_RESET} tag(s)  •  ${COLOR_GRAY}Actuel :${COLOR_RESET} ${COLOR_GREEN}${latest_tag}${COLOR_RESET}  •  ${COLOR_GRAY}Schéma :${COLOR_RESET} ${COLOR_CYAN}${scheme}${COLOR_RESET}"
    echo ""

    local raw_tags
    raw_tags="$(git_get_tags_list 15)"

    printf "  ${COLOR_BOLD}%-22s %-20s %s${COLOR_RESET}\n" "TAG" "DATE" "ANNOTATION / SUJET"
    ui_divider
    while IFS='|' read -r t_name t_date t_subj; do
        [[ -z "$t_name" ]] && continue
        local color="${COLOR_GRAY}"
        local mark=" "
        if [[ "$t_name" == "$latest_tag" ]]; then
            color="${COLOR_GREEN}${COLOR_BOLD}"
            mark="➜"
        fi
        local display_subj="$t_subj"
        [[ -z "$display_subj" ]] && display_subj="Aucune annotation"
        printf "  ${mark} %b%-20s%b ${COLOR_BLUE}%-20s${COLOR_RESET} ${COLOR_GRAY}%s${COLOR_RESET}\n" \
            "$color" "$t_name" "${COLOR_RESET}" "$t_date" "$display_subj"
    done <<< "$raw_tags"

    if [[ "$total_count" -gt 15 ]]; then
        echo -e "\n  ${COLOR_GRAY}... et $((total_count - 15)) autre(s) tag(s) plus ancien(s).${COLOR_RESET}"
    fi

    echo ""
    echo -e "  ${COLOR_GRAY}Astuce : Proposez le prochain tag avec :${COLOR_RESET} ${COLOR_CYAN}ship tag suggest${COLOR_RESET}"
}

tag_suggest_and_create() {
    ui_title "Reconnaissance et Suggestion Automatique de Tags"

    if ! git_is_repo; then
        ui_error "Vous devez être dans un dépôt Git."
        return 1
    fi

    local last_tag
    last_tag="$(git_get_latest_tag)"
    local scheme
    scheme="$(git_detect_tag_scheme)"

    local commits_raw
    commits_raw="$(git_commits_since_tag "$last_tag")"
    local commit_count=0
    if [[ -n "$commits_raw" ]]; then
        commit_count="$(echo "$commits_raw" | wc -l | tr -d ' ')"
    fi

    if [[ "$commit_count" -eq 0 && -n "$last_tag" ]]; then
        ui_warn "Aucun nouveau commit détecté depuis le tag '${last_tag}'."
        if ! ui_confirm "Continuer quand même et poser un nouveau tag ?" "N"; then
            return 0
        fi
    fi

    # 1. Calcul local par défaut (SemVer pur)
    local local_calc
    local_calc="$(compute_next_semver "$last_tag" "$scheme" "$commits_raw")"
    local suggested_tag="${local_calc%|*}"
    local bump_type="${local_calc#*|}"
    local annotation="Release ${suggested_tag} - ${bump_type}"
    local alt_tag=""

    # 2. Consultation de l'IA (si disponible)
    ui_spinner_start "Analyse des modifications et formulation du tag optimal..."
    local ai_res
    ai_res="$(ai_suggest_next_tags "$last_tag" "$scheme" "$commits_raw" || true)"
    ui_spinner_stop 0 ""

    local re_valid_tag='^v?[0-9]+\.[0-9]+'
    if [[ -n "$ai_res" ]]; then
        local ai_tag ai_ann ai_alt
        ai_tag="$(echo "$ai_res" | sed -n '1p')"
        ai_ann="$(echo "$ai_res" | sed -n '2p')"
        ai_alt="$(echo "$ai_res" | sed -n '3p')"

        # Nettoyage par substitution Bash pure (sans tr ni quotes imbriqués)
        local clean_tag="${ai_tag//[^a-zA-Z0-9._-]/}"
        if [[ -n "$clean_tag" && "$clean_tag" =~ $re_valid_tag ]]; then
            suggested_tag="$clean_tag"
        fi

        if [[ -n "$ai_ann" ]]; then
            annotation="$ai_ann"
        fi

        local clean_alt="${ai_alt//[^a-zA-Z0-9._-]/}"
        if [[ -n "$clean_alt" && "$clean_alt" =~ $re_valid_tag ]]; then
            alt_tag="$clean_alt"
        fi
    fi

    # Rendu propre dans le terminal
    tag_render_card "$last_tag" "$scheme" "$commit_count" "$suggested_tag" "$annotation"

    # Menu de choix
    local actions=()
    actions+=("Appliquer le tag suggéré [${suggested_tag}]")
    if [[ -n "$alt_tag" && "$alt_tag" != "$suggested_tag" ]]; then
        actions+=("Appliquer le tag alternatif [${alt_tag}]")
    fi
    actions+=("Saisir manuellement le nom du tag")
    actions+=("Modifier uniquement l'annotation")
    actions+=("Annuler")

    local choice
    choice="$(ui_menu_select "Comment souhaitez-vous procéder ?" "${actions[@]}")" || return 0

    local selected_action="${actions[$choice]}"
    if [[ "$selected_action" == *"Appliquer le tag suggéré"* ]]; then
        : # Conserver suggested_tag
    elif [[ "$selected_action" == *"Appliquer le tag alternatif"* ]]; then
        suggested_tag="$alt_tag"
    elif [[ "$selected_action" == *"Saisir manuellement"* ]]; then
        local custom_t
        custom_t="$(ui_prompt "Nom du tag personnalisé" "$suggested_tag")"
        [[ -n "$custom_t" ]] && suggested_tag="$custom_t"
    elif [[ "$selected_action" == *"Modifier uniquement"* ]]; then
        local custom_ann
        custom_ann="$(ui_prompt "Nouvelle annotation" "$annotation")"
        [[ -n "$custom_ann" ]] && annotation="$custom_ann"
    else
        ui_info "Création de tag annulée."
        return 0
    fi

    # Création du tag
    ui_spinner_start "Création du tag Git '${suggested_tag}'..."
    if git tag -a "$suggested_tag" -m "$annotation" 2>/dev/null; then
        ui_spinner_stop 0 "Tag '${suggested_tag}' créé avec succès !"
    else
        ui_spinner_stop 1 "Échec de création du tag (il existe peut-être déjà)."
        return 1
    fi

    # Envoi optionnel vers le remote
    local remote_name
    remote_name="$(git_remote_name)"
    if [[ -n "$remote_name" ]]; then
        echo ""
        if ui_confirm "Publier immédiatement le tag vers '${remote_name}' ?" "Y"; then
            ui_spinner_start "Publication du tag vers '${remote_name}'..."
            if git push "$remote_name" "$suggested_tag" >/dev/null 2>&1; then
                ui_spinner_stop 0 "Tag '${suggested_tag}' publié sur ${remote_name} !"
            else
                ui_spinner_stop 1 "Impossible de pousser le tag vers ${remote_name}."
            fi
        fi
    fi
}

tag_create_manual() {
    local tag_name="${1:-}"

    if ! git_is_repo; then
        ui_error "Vous devez être dans un dépôt Git."
        return 1
    fi

    if [[ -z "$tag_name" ]]; then
        local last_tag
        last_tag="$(git_get_latest_tag)"
        tag_name="$(ui_prompt "Nom du tag à créer" "$last_tag")"
    fi
    if [[ -z "$tag_name" ]]; then
        ui_error "Nom de tag requis."
        return 1
    fi

    local annotation
    annotation="$(ui_prompt "Message d'annotation du tag" "Release ${tag_name}")"

    if git tag -a "$tag_name" -m "$annotation" 2>/dev/null; then
        ui_success "Tag '${tag_name}' créé avec succès."
        local remote_name
        remote_name="$(git_remote_name)"
        if [[ -n "$remote_name" ]] && ui_confirm "Pousser le tag vers ${remote_name} ?" "Y"; then
            git push "$remote_name" "$tag_name" || ui_warn "Échec du push vers ${remote_name}."
        fi
    else
        ui_error "Échec de la création du tag."
        return 1
    fi
}

tag_push() {
    local tag_name="${1:-}"

    if ! git_is_repo; then
        ui_error "Vous devez être dans un dépôt Git."
        return 1
    fi

    local remote_name
    remote_name="$(git_remote_name)"
    if [[ -z "$remote_name" ]]; then
        ui_error "Aucun remote configuré."
        return 1
    fi

    if [[ -z "$tag_name" ]]; then
        local latest_tag
        latest_tag="$(git_get_latest_tag)"
        local options=()
        options+=("Pousser le dernier tag [${latest_tag}]")
        options+=("Pousser TOUS les tags locaux [--tags]")
        options+=("Saisir un nom de tag spécifique")

        local choice
        choice="$(ui_menu_select "Que souhaitez-vous pousser vers ${remote_name} ?" "${options[@]}")" || return 0
        case "$choice" in
            0) tag_name="$latest_tag" ;;
            1)
                ui_spinner_start "Envoi de tous les tags vers ${remote_name}..."
                git push "$remote_name" --tags >/dev/null 2>&1
                ui_spinner_stop $? "Tous les tags ont été synchronisés."
                return 0
                ;;
            2) tag_name="$(ui_prompt "Nom du tag à pousser")" ;;
        esac
    fi

    if [[ -z "$tag_name" ]]; then
        ui_error "Nom de tag requis."
        return 1
    fi

    ui_spinner_start "Envoi du tag '${tag_name}' vers ${remote_name}..."
    if git push "$remote_name" "$tag_name" >/dev/null 2>&1; then
        ui_spinner_stop 0 "Tag '${tag_name}' envoyé avec succès."
    else
        ui_spinner_stop 1 "Impossible de pousser le tag '${tag_name}'."
        return 1
    fi
}

tag_delete() {
    local tag_name="${1:-}"

    if ! git_is_repo; then
        ui_error "Vous devez être dans un dépôt Git."
        return 1
    fi

    if [[ -z "$tag_name" ]]; then
        local tags_raw
        tags_raw="$(git_get_tags_list 10)"
        local options=()
        while IFS='|' read -r t_n t_d t_s; do
            [[ -n "$t_n" ]] && options+=("${t_n} - ${t_d}")
        done <<< "$tags_raw"

        if [[ ${#options[@]} -eq 0 ]]; then
            ui_info "Aucun tag à supprimer."
            return 0
        fi

        local choice
        choice="$(ui_menu_select "Choisissez le tag à supprimer :" "${options[@]}")" || return 0
        tag_name="$(echo "${options[$choice]}" | awk '{print $1}')"
    fi

    if ! ui_confirm "Confirmez-vous la suppression du tag '${tag_name}' ?" "N"; then
        ui_info "Suppression annulée."
        return 0
    fi

    # Suppression locale
    if git tag -d "$tag_name" >/dev/null 2>&1; then
        ui_success "Tag '${tag_name}' supprimé localement."
    else
        ui_error "Impossible de supprimer le tag localement."
        return 1
    fi

    # Proposition de suppression sur origin
    local remote_name
    remote_name="$(git_remote_name)"
    if [[ -n "$remote_name" ]] && ui_confirm "Supprimer également le tag sur le serveur '${remote_name}' ?" "Y"; then
        ui_spinner_start "Suppression du tag sur ${remote_name}..."
        git push "$remote_name" --delete "$tag_name" >/dev/null 2>&1
        ui_spinner_stop $? "Tag supprimé du remote."
    fi
}

cmd_tag() {
    local subcmd="${1:-list}"
    shift || true

    case "$subcmd" in
        list|ls)
            tag_list
            ;;
        suggest|next|auto)
            tag_suggest_and_create
            ;;
        create|new|add)
            tag_create_manual "${1:-}"
            ;;
        push)
            tag_push "${1:-}"
            ;;
        delete|rm|remove)
            tag_delete "${1:-}"
            ;;
        *)
            tag_list
            ;;
    esac
}
