#!/usr/bin/env bash
# ==============================================================================
# lib/git_utils.sh - Fonctions utilitaires Git
# Responsabilité : Abstraction et wrappers fiables pour les commandes Git.
# ==============================================================================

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

# Renvoie les fichiers modifiés / non suivis sous la forme : STATUT FICHIER
git_get_changes_list() {
    git status --porcelain -uall 2>/dev/null
}

git_has_staged() {
    ! git diff --cached --quiet 2>/dev/null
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

git_get_cached_diff() {
    git diff --cached
}

git_has_upstream() {
    local branch="$1"
    git rev-parse --verify --symbolic-full-name "${branch}@{u}" >/dev/null 2>&1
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
        if [[ "$behind" -gt 0 ]]; then
            echo "$behind"
            return 0
        fi
    fi
    echo 0
}
