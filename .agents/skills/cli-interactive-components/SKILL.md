---
name: cli-interactive-components
description: >-
  Use this skill when building or improving interactive terminal components for ghcli, such as arrow-key navigation menus, non-blocking animated spinners, progress bars, and inline multi-select prompts in pure Bash.
---

# CLI Interactive Components (Pure Bash)

Ce skill documente l'implémentation de composants d'interface riches et interactifs pour un terminal moderne, sans dépendance externe lourde (ni `gum`, ni `dialog`), en pur Bash 4+.

---

## 1. Menu de Sélection par Touches Fléchées (↑ / ↓)

Permet à l'utilisateur de choisir un élément parmi une liste avec un surlignage dynamique au lieu de taper un numéro.

### Pattern d'implémentation :

```bash
# Usage : ui_menu_select "Choisissez un commit :" "${options[@]}"
# Retourne : l'index choisi (0-indexé) sur stdout
ui_menu_select() {
    local prompt="$1"
    shift
    local options=("$@")
    local selected=0
    local total=${#options[@]}

    # Masquer le curseur
    tput civis 2>/dev/null || printf "\033[?25l"
    # Restaurer le curseur quoi qu'il arrive
    trap 'tput cnorm 2>/dev/null || printf "\033[?25h"' RETURN EXIT INT TERM

    while true; do
        # 1. Afficher l'invite et les options
        echo -e "\033[1;36m${prompt}\033[0m"
        for i in "${!options[@]}"; do
            if [[ $i -eq $selected ]]; then
                echo -e "  \033[1;32m➜ \033[7m ${options[$i]} \033[0m"
            else
                echo -e "    \033[0;90m${options[$i]}\033[0m"
            fi
        done

        # 2. Lire une frappe (gestion des touches fléchées)
        local key=""
        IFS= read -rsn1 key 2>/dev/null
        if [[ "$key" == $'\x1b' ]]; then
            read -rsn2 -t 0.1 key2
            key+="$key2"
        fi

        case "$key" in
            $'\x1b[A'|[kK]) # Flèche Haut ou 'k'
                ((selected > 0)) && ((selected--)) || selected=$((total - 1))
                ;;
            $'\x1b[B'|[jJ]) # Flèche Bas ou 'j'
                ((selected < total - 1)) && ((selected++)) || selected=0
                ;;
            "") # Touche Entrée
                # Nettoyer l'affichage du menu
                tput cuu $((total + 1)) 2>/dev/null || true
                tput ed 2>/dev/null || true
                echo "$selected"
                return 0
                ;;
            $'\x1b'|[qQ]) # Échap ou 'q'
                tput cuu $((total + 1)) 2>/dev/null || true
                tput ed 2>/dev/null || true
                return 1
                ;;
        esac

        # Remonter le curseur pour réécrire au prochain tour
        tput cuu $((total + 1)) 2>/dev/null || printf "\033[%dA" "$((total + 1))"
    done
}
```

---

## 2. Spinner Non-Bloquant pour Opérations Asynchrones

Pour les appels IA (`curl`) ou les commandes réseau (`git fetch`), afficher un spinner animé.

### Pattern d'implémentation :

```bash
ui_spinner_start() {
    local message="${1:-Opération en cours...}"
    local spinner_chars=("⠋" "⠙" "⠹" "⠸" "⠼" "⠴" "⠦" "⠧" "⠇" "⠏")
    
    # Masquer le curseur
    printf "\033[?25l"
    
    (
        local i=0
        while true; do
            printf "\r\033[K \033[1;36m%s\033[0m \033[0;90m%s\033[0m" "${spinner_chars[i]}" "$message"
            i=$(( (i + 1) % ${#spinner_chars[@]} ))
            sleep 0.08
        done
    ) &
    SPINNER_PID=$!
}

ui_spinner_stop() {
    local status="${1:-0}"
    local final_message="${2:-}"
    
    if [[ -n "${SPINNER_PID:-}" ]] && kill -0 "$SPINNER_PID" 2>/dev/null; then
        kill "$SPINNER_PID" 2>/dev/null || true
        wait "$SPINNER_PID" 2>/dev/null || true
        unset SPINNER_PID
    fi
    
    # Rétablir le curseur
    printf "\r\033[K\033[?25h"
    
    if [[ -n "$final_message" ]]; then
        if [[ "$status" -eq 0 ]]; then
            echo -e " \033[1;32m✔\033[0m $final_message"
        else
            echo -e " \033[1;31m✖\033[0m $final_message"
        fi
    fi
}
```

---

## 3. Liste Multi-sélection à Cases à Cocher `[x]`

Pour `ghcli commit` (sélectionner plusieurs fichiers avec la barre d'espace) :

* **Touche `Espace`** : inverse l'état de l'élément sélectionné `[ ]` <-> `[x]`.
* **Touche `a`** : coche / décoche tous les éléments.
* **Touche `Entrée`** : valide la sélection.
