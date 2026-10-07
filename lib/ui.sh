#!/usr/bin/env bash
# ==============================================================================
# lib/ui.sh - Module d'interface utilisateur et d'accessibilité visuelle
# Responsabilité : Couleurs ANSI, messages typés, invites et séparateurs.
# ==============================================================================

# Vérification du support des couleurs (TTY et respect de NO_COLOR)
if [[ -t 1 ]] && [[ -z "${NO_COLOR:-}" ]]; then
    COLOR_RESET="\033[0m"
    COLOR_BOLD="\033[1m"
    COLOR_DIM="\033[2m"
    COLOR_RED="\033[31m"
    COLOR_GREEN="\033[32m"
    COLOR_YELLOW="\033[33m"
    COLOR_BLUE="\033[34m"
    COLOR_MAGENTA="\033[35m"
    COLOR_CYAN="\033[36m"
    COLOR_GRAY="\033[90m"
else
    COLOR_RESET=""
    COLOR_BOLD=""
    COLOR_DIM=""
    COLOR_RED=""
    COLOR_GREEN=""
    COLOR_YELLOW=""
    COLOR_BLUE=""
    COLOR_MAGENTA=""
    COLOR_CYAN=""
    COLOR_GRAY=""
fi

ui_banner() {
    echo -e "${COLOR_CYAN}${COLOR_BOLD}=== ghcli :: Assistant Git & GitHub ===${COLOR_RESET}" >&2
}

ui_info() {
    local msg="$1"
    echo -e "${COLOR_BLUE}[INFO]${COLOR_RESET} ${msg}" >&2
}

ui_success() {
    local msg="$1"
    echo -e "${COLOR_GREEN}[✔]${COLOR_RESET} ${msg}" >&2
}

ui_warn() {
    local msg="$1"
    echo -e "${COLOR_YELLOW}[!]${COLOR_RESET} ${msg}" >&2
}

ui_error() {
    local msg="$1"
    echo -e "${COLOR_RED}${COLOR_BOLD}[✘] Erreur :${COLOR_RESET} ${msg}" >&2
}

ui_title() {
    local title="$1"
    echo "" >&2
    echo -e "${COLOR_BOLD}${COLOR_CYAN}▶ ${title}${COLOR_RESET}" >&2
    ui_divider
}

ui_divider() {
    echo -e "${COLOR_GRAY}────────────────────────────────────────────${COLOR_RESET}" >&2
}

ui_prompt() {
    local prompt_text="$1"
    local default_val="${2:-}"
    local answer=""

    if [[ -n "$default_val" ]]; then
        echo -ne "${COLOR_BOLD}${prompt_text}${COLOR_RESET} ${COLOR_GRAY}(Défaut: ${default_val})${COLOR_RESET}: " >&2
    else
        echo -ne "${COLOR_BOLD}${prompt_text}${COLOR_RESET}: " >&2
    fi

    read -r answer || true
    if [[ -z "$answer" ]] && [[ -n "$default_val" ]]; then
        echo "$default_val"
    else
        echo "$answer"
    fi
}

ui_prompt_secret() {
    local prompt_text="$1"
    local secret_val=""
    echo -ne "${COLOR_BOLD}${prompt_text}${COLOR_RESET}: " >&2
    read -r -s secret_val || true
    echo "" >&2
    echo "$secret_val"
}

ui_confirm() {
    local prompt_text="$1"
    local default_choice="${2:-Y}"
    local choice=""

    if [[ "$default_choice" =~ ^[Yy]$ ]]; then
        echo -ne "${COLOR_BOLD}${prompt_text} [O/n]${COLOR_RESET} " >&2
    else
        echo -ne "${COLOR_BOLD}${prompt_text} [o/N]${COLOR_RESET} " >&2
    fi

    read -r choice || true
    choice="${choice:-$default_choice}"

    if [[ "$choice" =~ ^[OoYy]$ ]]; then
        return 0
    else
        return 1
    fi
}
