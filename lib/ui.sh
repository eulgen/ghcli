#!/usr/bin/env bash
# ==============================================================================
# lib/ui.sh - Module d'interface utilisateur et d'accessibilité visuelle
# Responsabilité : Couleurs, bannières, spinners et menus interactifs au clavier.
# ==============================================================================

# Vérification du support des couleurs (TTY et respect de NO_COLOR)
if [[ -t 1 || -t 2 ]] && [[ -z "${NO_COLOR:-}" ]] && [[ "${TERM:-}" != "dumb" ]]; then
    COLOR_RESET="\033[0m"
    COLOR_BOLD="\033[1m"
    COLOR_DIM="\033[2m"
    COLOR_INVERSE="\033[7m"

    # Palette sémantique moderne (ANSI 256 avec fallback propre)
    COLOR_CYAN="\033[38;5;39m"       # Titres et accents
    COLOR_MAGENTA="\033[38;5;141m"   # IA et spinners
    COLOR_GREEN="\033[38;5;42m"      # Succès
    COLOR_YELLOW="\033[38;5;214m"    # Avertissement
    COLOR_RED="\033[38;5;196m"       # Erreur
    COLOR_BLUE="\033[38;5;75m"       # Info
    COLOR_GRAY="\033[38;5;244m"      # Métadonnées / Muted
else
    COLOR_RESET=""
    COLOR_BOLD=""
    COLOR_DIM=""
    COLOR_INVERSE=""

    COLOR_CYAN=""
    COLOR_MAGENTA=""
    COLOR_GREEN=""
    COLOR_YELLOW=""
    COLOR_RED=""
    COLOR_BLUE=""
    COLOR_GRAY=""
fi

export COLOR_RESET COLOR_BOLD COLOR_DIM COLOR_INVERSE
export COLOR_CYAN COLOR_MAGENTA COLOR_GREEN COLOR_YELLOW COLOR_RED COLOR_BLUE COLOR_GRAY

# ------------------------------------------------------------------------------
# Bannières & Statuts
# ------------------------------------------------------------------------------

ui_banner() {
    echo -e "${COLOR_CYAN}${COLOR_BOLD}=== ship :: Code. Commit. Ship with confidence. ===${COLOR_RESET}" >&2
}

ui_info() {
    local msg="$1"
    echo -e "  ${COLOR_BLUE}[INFO]${COLOR_RESET} ${msg}" >&2
}

ui_success() {
    local msg="$1"
    echo -e "  ${COLOR_GREEN}[✔]${COLOR_RESET} ${msg}" >&2
}

ui_warn() {
    local msg="$1"
    echo -e "  ${COLOR_YELLOW}[!]${COLOR_RESET} ${msg}" >&2
}

ui_error() {
    local msg="$1"
    echo -e "  ${COLOR_RED}${COLOR_BOLD}[✘] Erreur :${COLOR_RESET} ${msg}" >&2
}

ui_title() {
    local title="$1"
    echo "" >&2
    echo -e "${COLOR_BOLD}${COLOR_CYAN}▶ ${title}${COLOR_RESET}" >&2
    ui_divider
}

ui_divider() {
    echo -e "${COLOR_GRAY}────────────────────────────────────────────────────────────${COLOR_RESET}" >&2
}

# ------------------------------------------------------------------------------
# Prompts & Confirmations standards
# ------------------------------------------------------------------------------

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

# ------------------------------------------------------------------------------
# Contrôle du Curseur & Spinner Dynamique
# ------------------------------------------------------------------------------

ui_cursor_hide() {
    if [[ -t 2 ]] && [[ "${TERM:-}" != "dumb" ]]; then
        printf "\033[?25l" >&2
    fi
}

ui_cursor_show() {
    if [[ -t 2 ]] && [[ "${TERM:-}" != "dumb" ]]; then
        printf "\033[?25h" >&2
    fi
}

UI_SPINNER_PID=""

ui_spinner_start() {
    local message="${1:-Opération en cours...}"

    # Détection non-interactif : message simple sans animation
    if [[ ! -t 2 ]] || [[ -n "${NO_COLOR:-}" ]] || [[ "${TERM:-}" == "dumb" ]]; then
        echo -e "${COLOR_BLUE}[...]${COLOR_RESET} ${message}" >&2
        return 0
    fi

    ui_cursor_hide

    (
        local frames=("⠋" "⠙" "⠹" "⠸" "⠼" "⠴" "⠦" "⠧" "⠇" "⠏")
        local idx=0
        while true; do
            printf "\r\033[2K  %b%s%b %b%s%b" \
                "${COLOR_MAGENTA}" "${frames[$idx]}" "${COLOR_RESET}" \
                "${COLOR_GRAY}" "${message}" "${COLOR_RESET}" >&2
            idx=$(( (idx + 1) % ${#frames[@]} ))
            sleep 0.08
        done
    ) &
    UI_SPINNER_PID=$!
}

ui_spinner_stop() {
    local exit_code="${1:-0}"
    local final_message="${2:-}"

    if [[ -n "${UI_SPINNER_PID:-}" ]] && kill -0 "$UI_SPINNER_PID" 2>/dev/null; then
        kill "$UI_SPINNER_PID" 2>/dev/null || true
        wait "$UI_SPINNER_PID" 2>/dev/null || true
        UI_SPINNER_PID=""
    fi

    if [[ -t 2 ]] && [[ "${TERM:-}" != "dumb" ]]; then
        printf "\r\033[2K" >&2
        ui_cursor_show
    fi

    if [[ -n "$final_message" ]]; then
        if [[ "$exit_code" -eq 0 ]]; then
            echo -e "  ${COLOR_GREEN}[✔]${COLOR_RESET} ${final_message}" >&2
        else
            echo -e "  ${COLOR_RED}[✘]${COLOR_RESET} ${final_message}" >&2
        fi
    fi
}

# ------------------------------------------------------------------------------
# Menu Interactif Fléché (↑ / ↓)
# ------------------------------------------------------------------------------
# Usage : choice_idx="$(ui_menu_select "Titre du menu" "${options[@]}")"
# Retourne l'index sélectionné (0-indexé) sur stdout, ou code 1 si annulé.
# ------------------------------------------------------------------------------
ui_menu_select() {
    local prompt="$1"
    shift
    local options=("$@")
    local total=${#options[@]}
    local selected=0

    # Repli automatique si l'environnement n'est pas un terminal interactif
    if [[ ! -t 0 ]] || [[ ! -t 1 ]] || [[ ! -e /dev/tty ]]; then
        echo -e "${COLOR_CYAN}${prompt}${COLOR_RESET}" >&2
        for i in "${!options[@]}"; do
            echo -e "  $((i + 1))) ${options[$i]}" >&2
        done
        local num
        num="$(ui_prompt "Votre choix (1-$total)" "1")"
        if [[ "$num" =~ ^[0-9]+$ ]] && (( num >= 1 && num <= total )); then
            echo "$((num - 1))"
            return 0
        fi
        return 1
    fi

    ui_cursor_hide
    trap 'ui_cursor_show' RETURN EXIT INT TERM

    local rendered=0
    while true; do
        if [[ $rendered -eq 1 ]]; then
            printf "\033[%dA" "$((total + 2))" >&2
        fi

        printf "\033[2K%b%s%b %b(↑/↓: naviguer, Entrée: valider, q: quitter)%b\n" \
            "${COLOR_BOLD}${COLOR_CYAN}" "${prompt}" "${COLOR_RESET}" \
            "${COLOR_GRAY}" "${COLOR_RESET}" >&2

        for i in "${!options[@]}"; do
            if [[ $i -eq $selected ]]; then
                printf "\033[2K  %b➜%b %b %s %b\n" \
                    "${COLOR_GREEN}${COLOR_BOLD}" "${COLOR_RESET}" \
                    "${COLOR_INVERSE}" "${options[$i]}" "${COLOR_RESET}" >&2
            else
                printf "\033[2K    %b%s%b\n" \
                    "${COLOR_GRAY}" "${options[$i]}" "${COLOR_RESET}" >&2
            fi
        done
        printf "\033[2K\n" >&2
        rendered=1

        # Lecture de la touche au clavier
        local key=""
        IFS= read -rsn1 key < /dev/tty 2>/dev/null || key=""
        if [[ "$key" == $'\x1b' ]]; then
            local next_char=""
            read -rsn2 -t 0.1 next_char < /dev/tty 2>/dev/null || true
            key+="$next_char"
        fi

        case "$key" in
            $'\x1b[A'|[kK]) # Flèche Haut ou k
                ((selected > 0)) && ((selected--)) || selected=$((total - 1))
                ;;
            $'\x1b[B'|[jJ]) # Flèche Bas ou j
                ((selected < total - 1)) && selected=$((selected + 1)) || selected=0
                ;;
            ""|$'\n') # Touche Entrée
                # Nettoyage propre de l'affichage du menu
                printf "\033[%dA" "$((total + 2))" >&2
                for ((j=0; j<total+2; j++)); do
                    printf "\033[2K\033[1B" >&2
                done
                printf "\033[%dA" "$((total + 2))" >&2
                ui_cursor_show
                echo "$selected"
                return 0
                ;;
            $'\x1b'|[qQ]) # Échap ou q
                printf "\033[%dA" "$((total + 2))" >&2
                for ((j=0; j<total+2; j++)); do
                    printf "\033[2K\033[1B" >&2
                done
                printf "\033[%dA" "$((total + 2))" >&2
                ui_cursor_show
                return 1
                ;;
        esac
    done
}

# ------------------------------------------------------------------------------
# Sélection Multiple Interactive à Cases à Cocher [x]
# ------------------------------------------------------------------------------
# Usage : selected_indices="$(ui_multi_select "Titre" "${items[@]}")"
# Retourne les indices cochés (séparés par des espaces) sur stdout.
# ------------------------------------------------------------------------------
ui_multi_select() {
    local prompt="$1"
    shift
    local items=("$@")
    local total=${#items[@]}
    local current=0

    # Tableau d'états : par défaut, tous cochés (1)
    local checked=()
    for ((i=0; i<total; i++)); do
        checked+=(1)
    done

    # Repli non-interactif
    if [[ ! -t 0 ]] || [[ ! -t 1 ]] || [[ ! -e /dev/tty ]]; then
        echo -e "${COLOR_CYAN}${prompt}${COLOR_RESET}" >&2
        for i in "${!items[@]}"; do
            echo -e "  [$((i + 1))] ${items[$i]}" >&2
        done
        local ans
        ans="$(ui_prompt "Entrez les numéros à indexer (ex: 1,3) ou [a] pour tout / [q] pour annuler" "a")"
        case "$ans" in
            q|Q) return 1 ;;
            a|A|all|ALL)
                for ((i=0; i<total; i++)); do echo "$i"; done
                return 0
                ;;
            *)
                IFS=',' read -ra ADDR <<< "$ans"
                for item in "${ADDR[@]}"; do
                    item="$(echo "$item" | tr -d ' ')"
                    if [[ "$item" =~ ^[0-9]+$ ]] && (( item >= 1 && item <= total )); then
                        echo "$((item - 1))"
                    fi
                done
                return 0
                ;;
        esac
    fi

    ui_cursor_hide
    trap 'ui_cursor_show' RETURN EXIT INT TERM

    local rendered=0
    while true; do
        if [[ $rendered -eq 1 ]]; then
            printf "\033[%dA" "$((total + 2))" >&2
        fi

        printf "\033[2K%b%s%b %b(Espace: cocher, a: tout, Entrée: valider, q: quitter)%b\n" \
            "${COLOR_BOLD}${COLOR_CYAN}" "${prompt}" "${COLOR_RESET}" \
            "${COLOR_GRAY}" "${COLOR_RESET}" >&2

        for i in "${!items[@]}"; do
            local mark=" "
            local mark_color="${COLOR_GRAY}"
            if [[ ${checked[$i]} -eq 1 ]]; then
                mark="✔"
                mark_color="${COLOR_GREEN}${COLOR_BOLD}"
            fi

            if [[ $i -eq $current ]]; then
                printf "\033[2K  %b➜%b [%b%s%b] %b %s %b\n" \
                    "${COLOR_GREEN}${COLOR_BOLD}" "${COLOR_RESET}" \
                    "${mark_color}" "${mark}" "${COLOR_RESET}" \
                    "${COLOR_INVERSE}" "${items[$i]}" "${COLOR_RESET}" >&2
            else
                printf "\033[2K    [%b%s%b] %b%s%b\n" \
                    "${mark_color}" "${mark}" "${COLOR_RESET}" \
                    "${COLOR_GRAY}" "${items[$i]}" "${COLOR_RESET}" >&2
            fi
        done
        printf "\033[2K\n" >&2
        rendered=1

        # Lecture de la frappe
        local key=""
        IFS= read -rsn1 key < /dev/tty 2>/dev/null || key=""
        if [[ "$key" == $'\x1b' ]]; then
            local next_char=""
            read -rsn2 -t 0.1 next_char < /dev/tty 2>/dev/null || true
            key+="$next_char"
        fi

        case "$key" in
            $'\x1b[A'|[kK]) # Haut
                ((current > 0)) && ((current--)) || current=$((total - 1))
                ;;
            $'\x1b[B'|[jJ]) # Bas
                ((current < total - 1)) && current=$((current + 1)) || current=0
                ;;
            " ") # Barre d'espace : bascule case à cocher
                if [[ ${checked[$current]} -eq 1 ]]; then
                    checked[$current]=0
                else
                    checked[$current]=1
                fi
                ;;
            [aA]) # Tout cocher / décocher
                local all_checked=1
                for ((i=0; i<total; i++)); do
                    if [[ ${checked[$i]} -eq 0 ]]; then
                        all_checked=0
                        break
                    fi
                done
                local new_val=1
                [[ $all_checked -eq 1 ]] && new_val=0
                for ((i=0; i<total; i++)); do
                    checked[$i]=$new_val
                done
                ;;
            ""|$'\n') # Entrée : validation
                printf "\033[%dA" "$((total + 2))" >&2
                for ((j=0; j<total+2; j++)); do
                    printf "\033[2K\033[1B" >&2
                done
                printf "\033[%dA" "$((total + 2))" >&2
                ui_cursor_show

                for i in "${!checked[@]}"; do
                    if [[ ${checked[$i]} -eq 1 ]]; then
                        echo "$i"
                    fi
                done
                return 0
                ;;
            $'\x1b'|[qQ]) # Quitter
                printf "\033[%dA" "$((total + 2))" >&2
                for ((j=0; j<total+2; j++)); do
                    printf "\033[2K\033[1B" >&2
                done
                printf "\033[%dA" "$((total + 2))" >&2
                ui_cursor_show
                return 1
                ;;
        esac
    done
}
