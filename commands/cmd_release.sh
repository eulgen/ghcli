#!/usr/bin/env bash
# ==============================================================================
# commands/cmd_release.sh - Automatisation des Releases SemVer & GitHub
# Responsabilité : Détection SemVer, génération de changelog, tag et GitHub release.
# ==============================================================================

SHIP_ROOT="${SHIP_ROOT:-${GHCLI_ROOT:-$(cd -P "$(dirname "${BASH_SOURCE[0]}")/.." >/dev/null 2>&1 && pwd)}}"
# shellcheck source=lib/git_utils.sh
source "${SHIP_ROOT}/lib/git_utils.sh"
# shellcheck source=lib/github.sh
source "${SHIP_ROOT}/lib/github.sh"
# shellcheck source=lib/ui.sh
source "${SHIP_ROOT}/lib/ui.sh"

parse_version() {
    local v="${1#v}"
    local major=0 minor=0 patch=0
    if [[ "$v" =~ ^([0-9]+)\.([0-9]+)\.([0-9]+) ]]; then
        major="${BASH_REMATCH[1]}"
        minor="${BASH_REMATCH[2]}"
        patch="${BASH_REMATCH[3]}"
    fi
    echo "${major} ${minor} ${patch}"
}

cmd_release() {
    ui_title "Création & Publication d'une Release (SemVer)"

    if ! git_is_repo; then
        ui_error "Vous devez être dans un dépôt Git."
        return 1
    fi

    local last_tag
    last_tag="$(git describe --tags --abbrev=0 2>/dev/null || echo "")"

    local commit_range="HEAD"
    if [[ -n "$last_tag" ]]; then
        commit_range="${last_tag}..HEAD"
        ui_info "Dernier tag détecté : ${COLOR_BOLD}${last_tag}${COLOR_RESET}"
    else
        ui_info "Aucun tag Git existant détecté (première release)."
    fi

    local commits=()
    while IFS= read -r c; do
        [[ -n "$c" ]] && commits+=("$c")
    done < <(git log "$commit_range" --oneline 2>/dev/null)

    if [[ ${#commits[@]} -eq 0 ]]; then
        ui_warn "Aucun nouveau commit depuis le tag '${last_tag}'."
        return 0
    fi

    # Analyse SemVer automatique
    local bump="patch"
    local has_feat=0
    local has_breaking=0
    local re_breaking='(BREAKING[[:space:]]CHANGE|!:)'
    local re_feat='^[a-f0-9]+[[:space:]]+feat'

    for c in "${commits[@]}"; do
        if [[ "$c" =~ $re_breaking ]]; then
            has_breaking=1
            break
        elif [[ "$c" =~ $re_feat ]]; then
            has_feat=1
        fi
    done

    if [[ $has_breaking -eq 1 ]]; then
        bump="major"
    elif [[ $has_feat -eq 1 ]]; then
        bump="minor"
    fi

    local major minor patch
    if [[ -n "$last_tag" ]]; then
        read -r major minor patch < <(parse_version "$last_tag")
        case "$bump" in
            major) major=$((major + 1)); minor=0; patch=0 ;;
            minor) minor=$((minor + 1)); patch=0 ;;
            patch) patch=$((patch + 1)) ;;
        esac
    else
        major=1; minor=0; patch=0
    fi

    local proposed_tag="v${major}.${minor}.${patch}"

    echo ""
    echo -e "  ${COLOR_GRAY}Évolution suggérée :${COLOR_RESET} ${COLOR_BOLD}${bump}${COLOR_RESET}"
    echo -e "  ${COLOR_GRAY}Nouveau tag proposé :${COLOR_RESET} ${COLOR_GREEN}${COLOR_BOLD}${proposed_tag}${COLOR_RESET}"
    echo ""

    local tag_input
    tag_input="$(ui_prompt "Confirmer ou saisir le nom du tag" "$proposed_tag")"
    [[ -n "$tag_input" ]] && proposed_tag="$tag_input"

    # Construction du changelog
    local feats=()
    local fixes=()
    local others=()

    for c in "${commits[@]}"; do
        local msg="${c#* }"
        if [[ "$msg" =~ ^feat ]]; then
            feats+=("- ${msg}")
        elif [[ "$msg" =~ ^fix ]]; then
            fixes+=("- ${msg}")
        else
            others+=("- ${msg}")
        fi
    done

    local release_notes="## Quoi de neuf dans ${proposed_tag} ?"$'\n\n'
    if [[ ${#feats[@]} -gt 0 ]]; then
        release_notes+="### Fonctionnalités"$'\n'
        for f in "${feats[@]}"; do release_notes+="${f}"$'\n'; done
        release_notes+=$'\n'
    fi
    if [[ ${#fixes[@]} -gt 0 ]]; then
        release_notes+="### Correctifs"$'\n'
        for fx in "${fixes[@]}"; do release_notes+="${fx}"$'\n'; done
        release_notes+=$'\n'
    fi
    if [[ ${#others[@]} -gt 0 ]]; then
        release_notes+="### Autres améliorations"$'\n'
        for o in "${others[@]}"; do release_notes+="${o}"$'\n'; done
        release_notes+=$'\n'
    fi

    echo ""
    echo -e "${COLOR_BOLD}${COLOR_CYAN}── Notes de Release ───────────────────────────────────────────${COLOR_RESET}"
    echo "$release_notes"
    echo -e "${COLOR_BOLD}${COLOR_CYAN}────────────────────────────────────────────────────────────────${COLOR_RESET}"
    echo ""

    if ! ui_confirm "Créer le tag '${proposed_tag}' et publier la release ?" "Y"; then
        ui_info "Publication annulée."
        return 0
    fi

    # Création du tag Git
    if git tag -a "$proposed_tag" -m "Release ${proposed_tag}" 2>/dev/null; then
        ui_success "Tag local '${proposed_tag}' créé avec succès."
    else
        ui_error "Échec de la création du tag local."
        return 1
    fi

    # Push du tag
    if ui_confirm "Pousser le tag vers 'origin' ?" "Y"; then
        git push origin "$proposed_tag" || ui_warn "Impossible de pousser le tag vers origin."
    fi

    # Publication GitHub
    if ui_confirm "Publier la GitHub Release correspondante ?" "Y"; then
        ui_spinner_start "Création de la release sur GitHub..."
        github_create_release "$proposed_tag" "Release ${proposed_tag}" "$release_notes"
        local ret=$?
        ui_spinner_stop "$ret" ""
        if [[ $ret -eq 0 ]]; then
            ui_success "GitHub Release publiée avec succès !"
        else
            ui_warn "Impossible de publier la release sur GitHub automatiquement."
        fi
    fi
}

