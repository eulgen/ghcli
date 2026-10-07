#!/usr/bin/env bash
# ==============================================================================
# install.sh - Script d'installation rapide pour ghcli
# Responsabilité : Lance l'installation globale via le binaire local.
# ==============================================================================

set -euo pipefail

SCRIPT_DIR="$(cd -P "$(dirname "${BASH_SOURCE[0]}")" >/dev/null 2>&1 && pwd)"
BIN_PATH="${SCRIPT_DIR}/bin/ghcli"

if [[ ! -f "$BIN_PATH" ]]; then
    echo "Erreur : binaire introuvable à l'emplacement $BIN_PATH" >&2
    exit 1
fi

chmod +x "$BIN_PATH"
exec "$BIN_PATH" global "$@"
