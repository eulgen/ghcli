#!/usr/bin/env bash
# ==============================================================================
# lib/git_utils.sh - Fonctions utilitaires Git (Optimisé Plumbing de bas niveau)
# Responsabilité : Abstraction et wrappers haute-performance pour les requêtes Git.
# ==============================================================================

# Forcer l'indépendance de la locale pour garantir des sorties déterministes
export LC_ALL=C

git_is_repo() {
    git rev-parse --is-inside-work-tree >/dev/null 2>&1
}

git_current_branch() {
    local branch
    branch="$(git symbolic-ref --short HEAD 2>/dev/null || git rev-parse --short HEAD 2>/dev/null || echo "")"
    if [[ -z "$branch" ]]; then
        echo "main"
    else
        echo "$branch"
    fi
}

# Parsing déterministe haute performance basé sur 'git status --porcelain=v2'
# Renvoie les lignes au format : "XY chemin/du/fichier"
git_get_changes_list() {
    while IFS= read -r line; do
        [[ -z "$line" ]] && continue
        local type="${line:0:1}"
        case "$type" in
            1)
                # 1 <XY> <sub> <mH> <mI> <mW> <hH> <hI> <path>
                local xy="${line:2:2}"
                # Remplacer les points par des espaces pour la compatibilité conventionnelle
                xy="${xy//./ }"
                local path
                path="$(echo "$line" | cut -d' ' -f9-)"
                echo "${xy} ${path}"
                ;;
            2)
                # 2 <XY> <sub> <mH> <mI> <mW> <hH> <hI> <X><score> <path><tab><origPath>
                local xy="${line:2:2}"
                xy="${xy//./ }"
                local path
                path="$(echo "$line" | cut -d' ' -f10- | cut -f1)"
                echo "${xy} ${path}"
                ;;
            u)
                # u <XY> ... <path> (conflit de fusion)
                local path
                path="$(echo "$line" | cut -d' ' -f11-)"
                echo "UU ${path}"
                ;;
            \?)
                # ? <path> (non-suivi)
                local path
                path="$(echo "$line" | cut -d' ' -f2-)"
                echo "?? ${path}"
                ;;
        esac
    done < <(git status --porcelain=v2 -uall 2>/dev/null)
}

# Récupération en une seule passe des compteurs (staged unstaged untracked)
git_get_counts() {
    local staged=0 unstaged=0 untracked=0
    while IFS= read -r line; do
        [[ -z "$line" ]] && continue
        local type="${line:0:1}"
        case "$type" in
            1|2)
                local x="${line:2:1}"
                local y="${line:3:1}"
                [[ "$x" != "." ]] && staged=$((staged + 1))
                [[ "$y" != "." ]] && unstaged=$((unstaged + 1))
                ;;
            u)
                unstaged=$((unstaged + 1))
                ;;
            \?)
                untracked=$((untracked + 1))
                ;;
        esac
    done < <(git status --porcelain=v2 -uall 2>/dev/null)
    echo "${staged} ${unstaged} ${untracked}"
}

git_has_staged() {
    if git rev-parse --verify HEAD >/dev/null 2>&1; then
        ! git diff-index --cached --quiet HEAD -- 2>/dev/null
    else
        ! git diff --cached --quiet 2>/dev/null
    fi
}

git_has_unstaged() {
    ! git diff-files --quiet 2>/dev/null
}

git_has_untracked() {
    [[ -n "$(git ls-files --others --exclude-standard 2>/dev/null | head -n 1)" ]]
}

git_stage_all() {
    git add -A
}

git_stage_files() {
    local files=("$@")
    if [[ ${#files[@]} -gt 0 ]]; then
        git add -- "${files[@]}"
    fi
}

# Diff indexé optimisé pour les LLM avec gestion stricte du budget de tokens
git_get_cached_diff() {
    local max_lines="${1:-350}"
    local exclusions=(
        ":^*.lock"
        ":^*lock.yaml"
        ":^*lock.json"
        ":^*.min.js"
        ":^*.min.css"
        ":^*.map"
    )

    if ! git_has_staged; then
        echo ""
        return 0
    fi

    local total_lines
    total_lines="$(git diff --cached --unified=3 "${exclusions[@]}" 2>/dev/null | wc -l | tr -d ' ')"

    if [[ "$total_lines" -gt "$max_lines" ]]; then
        echo "# Résumé des modifications indexées :"
        git diff --cached --stat "${exclusions[@]}" 2>/dev/null
        echo ""
        echo "# Extrait du patch (limité aux ${max_lines} premières lignes) :"
        git diff --cached --unified=3 "${exclusions[@]}" 2>/dev/null | head -n "$max_lines"
        echo ""
        echo "# [... Diff tronqué pour préserver le budget de tokens. Total des lignes : ${total_lines} ...]"
    else
        git diff --cached --unified=3 "${exclusions[@]}" 2>/dev/null
    fi
}

git_has_upstream() {
    local branch="$1"
    git rev-parse --verify --symbolic-full-name "${branch}@{u}" >/dev/null 2>&1
}

git_get_sync_status() {
    local branch="$1"
    local upstream
    upstream="$(git rev-parse --abbrev-ref "${branch}@{u}" 2>/dev/null || true)"
    if [[ -z "$upstream" ]]; then
        echo "0 0"
        return 0
    fi
    local ahead behind
    ahead="$(git rev-list --count "${upstream}..${branch}" 2>/dev/null || echo 0)"
    behind="$(git rev-list --count "${branch}..${upstream}" 2>/dev/null || echo 0)"
    echo "${ahead} ${behind}"
}

git_remote_name() {
    local remotes
    remotes="$(git remote 2>/dev/null)"
    if echo "$remotes" | grep -q "^origin$"; then
        echo "origin"
    else
        echo "$remotes" | head -n 1
    fi
}

git_check_remote_ahead() {
    local branch="$1"
    local upstream
    upstream="$(git rev-parse --abbrev-ref "${branch}@{u}" 2>/dev/null || true)"
    if [[ -n "$upstream" ]]; then
        git fetch --quiet 2>/dev/null || true
        local behind
        behind="$(git rev-list --count "${branch}..${upstream}" 2>/dev/null || echo 0)"
        echo "$behind"
        return 0
    fi
    echo 0
}

# ------------------------------------------------------------------------------
# Helpers Dédiés aux Tags (Plumbing & Performance)
# ------------------------------------------------------------------------------

# Récupère le dernier tag reachable ou le plus récent
git_get_latest_tag() {
    local tag
    tag="$(git describe --tags --abbrev=0 2>/dev/null || true)"
    if [[ -z "$tag" ]]; then
        # Fallback sur le tag le plus récent dans le reflog des tags
        tag="$(git for-each-ref --sort=-creatordate --count=1 --format='%(refname:short)' refs/tags 2>/dev/null || true)"
    fi
    echo "$tag"
}

# Liste des tags avec date relative et sujet (format: tag|relative_date|subject)
git_get_tags_list() {
    local limit="${1:-20}"
    git for-each-ref --sort=-creatordate --count="$limit" \
        --format='%(refname:short)|%(creatordate:relative)|%(subject)' refs/tags 2>/dev/null || true
}

# Nombre de tags existants
git_get_tags_count() {
    git for-each-ref --format='%(refname:short)' refs/tags 2>/dev/null | wc -l | tr -d ' '
}

# Liste des commits depuis un tag (ou depuis le début si aucun tag)
git_commits_since_tag() {
    local tag="$1"
    if [[ -n "$tag" ]] && git rev-parse --verify "refs/tags/${tag}" >/dev/null 2>&1; then
        git log "${tag}..HEAD" --pretty=format:"%s" 2>/dev/null || true
    else
        git log -30 --pretty=format:"%s" 2>/dev/null || true
    fi
}

# Détecte le schéma de versionnement utilisé dans le repo
# Retourne : "v-prefix" (ex: v1.0.0), "raw-semver" (ex: 1.0.0), ou "calver" (ex: 2026.11)
git_detect_tag_scheme() {
    local last_tag
    last_tag="$(git_get_latest_tag)"
    if [[ -z "$last_tag" ]]; then
        echo "v-prefix"
        return 0
    fi

    if [[ "$last_tag" =~ ^v[0-9]+\.[0-9]+ ]]; then
        echo "v-prefix"
    elif [[ "$last_tag" =~ ^[0-9]{4}\.[0-9]{2} ]]; then
        echo "calver"
    elif [[ "$last_tag" =~ ^[0-9]+\.[0-9]+ ]]; then
        echo "raw-semver"
    else
        echo "v-prefix"
    fi
}

