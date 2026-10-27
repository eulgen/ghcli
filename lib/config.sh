#!/usr/bin/env bash
# ==============================================================================
# lib/config.sh - Gestion de la configuration persistante de ship
# Responsabilité : Lecture, écriture et gestion sécurisée des clés de config.
# ==============================================================================

SHIP_CONFIG_DIR="${XDG_CONFIG_HOME:-$HOME/.config}/ship"
SHIP_CONFIG_FILE="${SHIP_CONFIG_DIR}/config"

# Rétrocompatibilité ghcli
GHCLI_LEGACY_CONFIG="${XDG_CONFIG_HOME:-$HOME/.config}/ghcli/config"

config_init() {
    if [[ ! -d "$SHIP_CONFIG_DIR" ]]; then
        mkdir -p "$SHIP_CONFIG_DIR"
        chmod 700 "$SHIP_CONFIG_DIR" 2>/dev/null || true
    fi

    if [[ ! -f "$SHIP_CONFIG_FILE" ]]; then
        if [[ -f "$GHCLI_LEGACY_CONFIG" ]]; then
            cp "$GHCLI_LEGACY_CONFIG" "$SHIP_CONFIG_FILE"
        else
            touch "$SHIP_CONFIG_FILE"
        fi
        chmod 600 "$SHIP_CONFIG_FILE" 2>/dev/null || true
    fi
}

config_get() {
    local key="$1"
    local default_val="${2:-}"

    config_init

    if [[ ! -f "$SHIP_CONFIG_FILE" ]]; then
        echo "$default_val"
        return 0
    fi

    local val
    val=$(grep -E "^${key}=" "$SHIP_CONFIG_FILE" 2>/dev/null | head -n 1 | cut -d'=' -f2-)
    if [[ -n "$val" ]]; then
        echo "$val"
    else
        echo "$default_val"
    fi
}

config_set() {
    local key="$1"
    local value="$2"

    config_init

    if grep -q -E "^${key}=" "$SHIP_CONFIG_FILE" 2>/dev/null; then
        # Remplacer la valeur existante
        local escaped_val
        escaped_val=$(echo "$value" | sed -e 's/[\/&]/\\&/g')
        sed -i.bak -e "s/^${key}=.*/${key}=${escaped_val}/" "$SHIP_CONFIG_FILE" && rm -f "${SHIP_CONFIG_FILE}.bak"
    else
        # Ajouter la nouvelle clé
        echo "${key}=${value}" >> "$SHIP_CONFIG_FILE"
    fi
}

config_unset() {
    local key="$1"
    config_init
    if grep -q -E "^${key}=" "$SHIP_CONFIG_FILE" 2>/dev/null; then
        sed -i.bak -e "/^${key}=/d" "$SHIP_CONFIG_FILE" && rm -f "${SHIP_CONFIG_FILE}.bak"
    fi
}

config_path() {
    echo "$SHIP_CONFIG_FILE"
}
