#!/usr/bin/env bash
# ==============================================================================
# .agents/scripts/lint_bash.sh - Hook PostToolUse pour validation immédiate
# Responsabilité : Vérification syntaxique (bash -n) et qualité (shellcheck)
# ==============================================================================

# Lire l'entrée stdin pour satisfaire le contrat de hook
cat > /dev/null

REPO_ROOT="$(cd -P "$(dirname "${BASH_SOURCE[0]}")/../.." >/dev/null 2>&1 && pwd)"
ERRORS_FOUND=0

# 1. Vérification syntaxique stricte avec bash -n
while IFS= read -r script_file; do
    [[ -z "$script_file" ]] && continue
    if ! bash -n "$script_file" 2>&1; then
        echo "[HOOK LINT ERROR] Erreur de syntaxe dans : $script_file" >&2
        ERRORS_FOUND=1
    fi
done < <(find "${REPO_ROOT}/bin" "${REPO_ROOT}/lib" "${REPO_ROOT}/commands" -maxdepth 1 -type f 2>/dev/null)

# 2. Vérification shellcheck si disponible (niveau warning / error)
if command -v shellcheck >/dev/null 2>&1; then
    while IFS= read -r script_file; do
        [[ -z "$script_file" ]] && continue
        if ! shellcheck -S warning "$script_file" 2>&1; then
            echo "[HOOK SHELLCHECK WARNING] Avertissements dans : $script_file" >&2
        fi
    done < <(find "${REPO_ROOT}/bin" "${REPO_ROOT}/lib" "${REPO_ROOT}/commands" -maxdepth 1 -type f 2>/dev/null)
fi

# Contrat PostToolUse : toujours renvoyer un objet JSON vide sur stdout
echo "{}"

if [[ "$ERRORS_FOUND" -ne 0 ]]; then
    exit 1
fi
exit 0
