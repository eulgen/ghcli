#!/usr/bin/env bash
# ==============================================================================
# lib/template.sh - Moteur local de génération de messages de commit (Fallback)
# Responsabilité : Proposer 3 messages sémantiques basés sur l'analyse locale.
# ==============================================================================

SHIP_ROOT="${SHIP_ROOT:-${GHCLI_ROOT:-$(cd -P "$(dirname "${BASH_SOURCE[0]}")/.." >/dev/null 2>&1 && pwd)}}"
# shellcheck source=lib/git_utils.sh
source "${SHIP_ROOT}/lib/git_utils.sh"

template_detect_scope() {
    local staged_files
    staged_files="$(git diff --cached --name-only 2>/dev/null)"
    
    if [[ -z "$staged_files" ]]; then
        echo "core"
        return 0
    fi

    local first_dir
    first_dir="$(echo "$staged_files" | head -n 1 | cut -d'/' -f1)"

    case "$first_dir" in
        commands)   echo "commands" ;;
        lib)        echo "lib" ;;
        bin)        echo "cli" ;;
        test|tests) echo "test" ;;
        docs|doc)   echo "docs" ;;
        src)        echo "core" ;;
        *)
            local ext
            ext="$(echo "$staged_files" | head -n 1 | awk -F. '{if (NF>1) print $NF}')"
            if [[ "$ext" == "md" ]]; then
                echo "docs"
            elif [[ "$ext" =~ ^(json|yml|yaml|toml|env|config)$ ]]; then
                echo "config"
            else
                echo "app"
            fi
            ;;
    esac
}

template_detect_type() {
    local branch
    branch="$(git_current_branch)"
    local scope="$1"

    if [[ "$branch" =~ fix|bug|patch ]]; then
        echo "fix"
        return 0
    fi

    if [[ "$scope" == "docs" ]]; then
        echo "docs"
        return 0
    fi

    if [[ "$scope" == "test" ]]; then
        echo "test"
        return 0
    fi

    if [[ "$scope" == "config" ]]; then
        echo "chore"
        return 0
    fi

    # Par défaut, selon les ajouts ou modifications
    local status_summary
    status_summary="$(git diff --cached --name-status 2>/dev/null)"
    if echo "$status_summary" | grep -q "^A"; then
        echo "feat"
    else
        echo "refactor"
    fi
}

template_generate_proposals() {
    local branch
    branch="$(git_current_branch)"
    local scope
    scope="$(template_detect_scope)"
    local type
    type="$(template_detect_type "$scope")"

    local file_count
    file_count="$(git diff --cached --name-only 2>/dev/null | wc -l | tr -d ' ')"
    local sample_file
    sample_file="$(git diff --cached --name-only 2>/dev/null | head -n 1)"
    local base_sample
    base_sample="$(basename "$sample_file" 2>/dev/null || echo "files")"

    local prop1 prop2 prop3

    # Proposition 1 : Conventional Commit ciblé avec scope
    if [[ "$file_count" -le 1 ]]; then
        prop1="${type}(${scope}): update ${base_sample}"
    else
        prop1="${type}(${scope}): update ${scope} components and workflow"
    fi

    # Proposition 2 : Orientation fonctionnelle basée sur la branche ou l'action
    if [[ "$branch" != "main" && "$branch" != "master" ]]; then
        local clean_branch
        clean_branch="$(echo "$branch" | sed -E 's/^(feature|feat|fix|bugfix|hotfix)\///')"
        prop2="${type}: implement changes for ${clean_branch}"
    else
        prop2="${type}: apply updates across ${file_count} file(s)"
    fi

    # Proposition 3 : Synthèse générique / maintenance
    case "$type" in
        feat)     prop3="feat: add new functionality in ${scope}" ;;
        fix)      prop3="fix: resolve issues in ${scope} and stabilize logic" ;;
        docs)     prop3="docs: clarify and update documentation" ;;
        refactor) prop3="refactor: streamline implementation in ${scope}" ;;
        *)        prop3="chore: update project resources and dependencies" ;;
    esac

    # Retourne les 3 propositions séparées par un saut de ligne
    echo "$prop1"
    echo "$prop2"
    echo "$prop3"
}
