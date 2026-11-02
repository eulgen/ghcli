#!/usr/bin/env bash
# ==============================================================================
# lib/github.sh - Module d'intégration GitHub (CLI 'gh' + API REST fallback)
# Responsabilité : Détection auth, requêtes API GitHub, parsing et helpers.
# ==============================================================================

SHIP_ROOT="${SHIP_ROOT:-${GHCLI_ROOT:-$(cd -P "$(dirname "${BASH_SOURCE[0]}")/.." >/dev/null 2>&1 && pwd)}}"
# shellcheck source=lib/ui.sh
source "${SHIP_ROOT}/lib/ui.sh"
# shellcheck source=lib/config.sh
source "${SHIP_ROOT}/lib/config.sh"

GITHUB_API_BASE="https://api.github.com"

# Récupère l'URL remote 'origin'
github_get_remote_url() {
    git config --get remote.origin.url 2>/dev/null || true
}

# Extrait "owner/repo" depuis l'URL de remote
github_get_repo_slug() {
    local remote_url
    remote_url="$(github_get_remote_url)"
    if [[ -z "$remote_url" ]]; then
        echo ""
        return 1
    fi

    local slug=""
    if [[ "$remote_url" =~ github\.com[:/]([^/]+)/([^/.]+)(\.git)?$ ]]; then
        slug="${BASH_REMATCH[1]}/${BASH_REMATCH[2]}"
    fi
    echo "$slug"
}

# Détecte le token GitHub disponible
github_get_token() {
    # 1. Variable d'environnement prioritaire
    if [[ -n "${GITHUB_TOKEN:-}" ]]; then
        echo "$GITHUB_TOKEN"
        return 0
    fi
    if [[ -n "${GH_TOKEN:-}" ]]; then
        echo "$GH_TOKEN"
        return 0
    fi

    # 2. Token configuré dans ship
    local cfg_token
    cfg_token="$(config_get "GITHUB_TOKEN")"
    if [[ -n "$cfg_token" ]]; then
        echo "$cfg_token"
        return 0
    fi

    # 3. Récupération via GitHub CLI (gh auth token)
    if command -v gh >/dev/null 2>&1; then
        local gh_token
        gh_token="$(gh auth token 2>/dev/null || true)"
        if [[ -n "$gh_token" ]]; then
            echo "$gh_token"
            return 0
        fi
    fi

    echo ""
    return 1
}

# Vérifie si GitHub est accessible (authentifié ou public)
github_is_authenticated() {
    local token
    token="$(github_get_token || true)"
    if [[ -n "$token" ]]; then
        return 0
    fi
    if command -v gh >/dev/null 2>&1 && gh auth status >/dev/null 2>&1; then
        return 0
    fi
    return 1
}

# Effectue un appel API GitHub unifié
# Usage : github_api_request <METHOD> <ENDPOINT> [JSON_DATA]
github_api_request() {
    local method="${1:-GET}"
    local endpoint="${2#/}"
    local data="${3:-}"

    local token
    token="$(github_get_token || true)"

    # Priorité à l'outil officiel gh si présent et configuré
    if command -v gh >/dev/null 2>&1 && gh auth status >/dev/null 2>&1; then
        local gh_args=("$endpoint" -X "$method")
        if [[ -n "$data" && "$method" != "GET" ]]; then
            gh_args+=(-f "$data")
        fi
        gh api "${gh_args[@]}" 2>/dev/null && return 0
    fi

    # Fallback via curl
    local curl_headers=(
        -H "Accept: application/vnd.github.v3+json"
        -H "User-Agent: ship-cli"
    )

    if [[ -n "$token" ]]; then
        curl_headers+=(-H "Authorization: Bearer ${token}")
    fi

    local curl_cmd=(curl -s -S --max-time 15 -X "$method" "${curl_headers[@]}")

    if [[ -n "$data" && "$method" != "GET" ]]; then
        curl_cmd+=(-H "Content-Type: application/json" -d "$data")
    fi

    "${curl_cmd[@]}" "${GITHUB_API_BASE}/${endpoint}" 2>/dev/null
}

# Liste les issues ouvertes ou fermées
# Usage : github_list_issues [state: open|closed|all] [limit: 15]
github_list_issues() {
    local state="${1:-open}"
    local limit="${2:-15}"
    local slug
    slug="$(github_get_repo_slug)"
    [[ -z "$slug" ]] && return 1

    if command -v gh >/dev/null 2>&1; then
        gh issue list --state "$state" --limit "$limit" --json number,title,author,labels,updatedAt 2>/dev/null && return 0
    fi

    github_api_request GET "repos/${slug}/issues?state=${state}&per_page=${limit}"
}

# Détail d'une issue
github_get_issue() {
    local issue_num="$1"
    local slug
    slug="$(github_get_repo_slug)"
    [[ -z "$slug" ]] && return 1

    if command -v gh >/dev/null 2>&1; then
        gh issue view "$issue_num" --json number,title,body,author,state,labels 2>/dev/null && return 0
    fi

    github_api_request GET "repos/${slug}/issues/${issue_num}"
}

# Création d'une issue
github_create_issue() {
    local title="$1"
    local body="$2"
    local slug
    slug="$(github_get_repo_slug)"
    [[ -z "$slug" ]] && return 1

    if command -v gh >/dev/null 2>&1; then
        gh issue create --title "$title" --body "$body" 2>/dev/null && return 0
    fi

    local payload
    if command -v jq >/dev/null 2>&1; then
        payload="$(jq -n --arg t "$title" --arg b "$body" '{title: $t, body: $b}')"
    else
        local esc_title esc_body
        esc_title="$(echo "$title" | sed 's/"/\\"/g')"
        esc_body="$(echo "$body" | sed 's/"/\\"/g' | tr '\n' ' ')"
        payload="{\"title\": \"$esc_title\", \"body\": \"$esc_body\"}"
    fi

    github_api_request POST "repos/${slug}/issues" "$payload"
}

# Liste des Pull Requests
github_list_prs() {
    local state="${1:-open}"
    local limit="${2:-10}"
    local slug
    slug="$(github_get_repo_slug)"
    [[ -z "$slug" ]] && return 1

    if command -v gh >/dev/null 2>&1; then
        gh pr list --state "$state" --limit "$limit" --json number,title,headRefName,baseRefName,author,url 2>/dev/null && return 0
    fi

    github_api_request GET "repos/${slug}/pulls?state=${state}&per_page=${limit}"
}

# Création d'une Pull Request
github_create_pr() {
    local title="$1"
    local body="$2"
    local head_branch="$3"
    local base_branch="${4:-main}"
    local slug
    slug="$(github_get_repo_slug)"
    [[ -z "$slug" ]] && return 1

    if command -v gh >/dev/null 2>&1; then
        gh pr create --title "$title" --body "$body" --head "$head_branch" --base "$base_branch" 2>/dev/null && return 0
    fi

    local payload
    if command -v jq >/dev/null 2>&1; then
        payload="$(jq -n \
            --arg t "$title" \
            --arg b "$body" \
            --arg h "$head_branch" \
            --arg base "$base_branch" \
            '{title: $t, body: $b, head: $h, base: $base}')"
    else
        local esc_title esc_body
        esc_title="$(echo "$title" | sed 's/"/\\"/g')"
        esc_body="$(echo "$body" | sed 's/"/\\"/g' | tr '\n' ' ')"
        payload="{\"title\": \"$esc_title\", \"body\": \"$esc_body\", \"head\": \"$head_branch\", \"base\": \"$base_branch\"}"
    fi

    github_api_request POST "repos/${slug}/pulls" "$payload"
}

# Liste des GitHub Actions runs pour la branche courante
github_list_runs() {
    local branch="${1:-}"
    local limit="${2:-8}"
    local slug
    slug="$(github_get_repo_slug)"
    [[ -z "$slug" ]] && return 1

    if command -v gh >/dev/null 2>&1; then
        local gh_args=(run list --limit "$limit" --json databaseId,name,status,conclusion,headBranch,url,createdAt)
        if [[ -n "$branch" ]]; then
            gh_args+=(--branch "$branch")
        fi
        gh "${gh_args[@]}" 2>/dev/null && return 0
    fi

    local endpoint="repos/${slug}/actions/runs?per_page=${limit}"
    if [[ -n "$branch" ]]; then
        endpoint="${endpoint}&branch=${branch}"
    fi
    github_api_request GET "$endpoint"
}

# Récupère le log d'un job échoué
github_get_failed_job_log() {
    local run_id="$1"
    local slug
    slug="$(github_get_repo_slug)"
    [[ -z "$slug" ]] && return 1

    if command -v gh >/dev/null 2>&1; then
        gh run view "$run_id" --log-failed 2>/dev/null && return 0
    fi

    # Fallback API : lister les jobs du run
    local jobs_json
    jobs_json="$(github_api_request GET "repos/${slug}/actions/runs/${run_id}/jobs")"
    echo "$jobs_json"
}

# Création d'une release GitHub
github_create_release() {
    local tag="$1"
    local title="$2"
    local notes="$3"
    local slug
    slug="$(github_get_repo_slug)"
    [[ -z "$slug" ]] && return 1

    if command -v gh >/dev/null 2>&1; then
        gh release create "$tag" --title "$title" --notes "$notes" 2>/dev/null && return 0
    fi

    local payload
    if command -v jq >/dev/null 2>&1; then
        payload="$(jq -n \
            --arg t "$tag" \
            --arg name "$title" \
            --arg b "$notes" \
            '{tag_name: $t, name: $name, body: $b, draft: false, prerelease: false}')"
    else
        local esc_title esc_notes
        esc_title="$(echo "$title" | sed 's/"/\\"/g')"
        esc_notes="$(echo "$notes" | sed 's/"/\\"/g' | tr '\n' ' ')"
        payload="{\"tag_name\": \"$tag\", \"name\": \"$esc_title\", \"body\": \"$esc_notes\", \"draft\": false, \"prerelease\": false}"
    fi

    github_api_request POST "repos/${slug}/releases" "$payload"
}

# Création d'un repository GitHub
# Usage : github_create_repo <name> <description> <visibility: public|private>
github_create_repo() {
    local name="$1"
    local description="$2"
    local visibility="${3:-public}"
    local is_private=false
    [[ "$visibility" == "private" ]] && is_private=true

    if command -v gh >/dev/null 2>&1 && gh auth status >/dev/null 2>&1; then
        local gh_visibility="--public"
        [[ "$is_private" == true ]] && gh_visibility="--private"
        local gh_args=(repo create "$name" "$gh_visibility" --source=. --remote=origin)
        if [[ -n "$description" ]]; then
            gh_args+=(--description "$description")
        fi
        gh "${gh_args[@]}" 2>/dev/null && return 0
    fi

    # Fallback API REST GitHub (/user/repos)
    local payload
    if command -v jq >/dev/null 2>&1; then
        payload="$(jq -n \
            --arg n "$name" \
            --arg d "$description" \
            --argjson p "$is_private" \
            '{name: $n, description: $d, private: $p, auto_init: false}')"
    else
        local esc_name esc_desc
        esc_name="$(echo "$name" | sed 's/"/\\"/g')"
        esc_desc="$(echo "$description" | sed 's/"/\\"/g' | tr '\n' ' ')"
        payload="{\"name\": \"$esc_name\", \"description\": \"$esc_desc\", \"private\": $is_private, \"auto_init\": false}"
    fi

    github_api_request POST "user/repos" "$payload"
}


