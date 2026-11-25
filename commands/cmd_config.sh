#!/usr/bin/env bash
# ==============================================================================
# commands/cmd_config.sh - Commande de configuration interactive de ship
# Responsabilité : Configurer le fournisseur d'IA (Gemini, OpenAI, etc.), clé et options.
# ==============================================================================

SHIP_ROOT="${SHIP_ROOT:-${GHCLI_ROOT:-$(cd -P "$(dirname "${BASH_SOURCE[0]}")/.." >/dev/null 2>&1 && pwd)}}"
# shellcheck source=lib/config.sh
source "${SHIP_ROOT}/lib/config.sh"

# shellcheck source=lib/ai_client.sh
source "${SHIP_ROOT}/lib/ai_client.sh"

cmd_config() {
    local action="${1:-menu}"

    case "$action" in
        ai|openai|gemini)
            ui_title "Configuration du Fournisseur d'Intelligence Artificielle"
            local current_provider
            current_provider="$(ai_get_provider)"
            local current_key
            current_key="$(ai_get_api_key)"
            local current_model
            current_model="$(ai_get_model)"
            local current_endpoint
            current_endpoint="$(ai_get_endpoint)"
            local current_timeout
            current_timeout="$(ai_get_timeout)"

            if [[ -n "$current_key" ]]; then
                local masked_key="${current_key:0:7}...${current_key: -4}"
                ui_info "Fournisseur actuel : ${COLOR_BOLD}${current_provider}${COLOR_RESET}"
                ui_info "Clé actuelle       : ${masked_key}"
                ui_info "Modèle actuel      : ${current_model}"
                ui_info "Timeout actuel     : ${current_timeout}s"
            else
                ui_info "Fournisseur actuel : ${COLOR_BOLD}${current_provider}${COLOR_RESET}"
                ui_info "Modèle actuel      : ${current_model}"
                ui_info "Timeout actuel     : ${current_timeout}s"
            fi
            echo ""

            echo -e "${COLOR_BOLD}Sélectionnez un fournisseur d'IA :${COLOR_RESET}"
            echo "  1) Google Antigravity (Recommandé - abonnement payant Antigravity via agy, sans clé API)"
            echo "  2) Google Gemini       (Clé API Gemini standard)"
            echo "  3) OpenAI              (gpt-4o-mini, gpt-4o)"
            echo "  4) Groq                (Llama 3.3, ultra-rapide)"
            echo "  5) DeepSeek            (deepseek-chat)"
            echo "  6) Mistral AI          (mistral-small-latest)"
            echo "  7) Ollama              (Local, aucune clé requise)"
            echo "  8) Personnalisé        (N'importe quel endpoint compatible OpenAI)"
            echo ""

            local default_choice="1"
            case "$current_provider" in
                antigravity) default_choice="1" ;;
                gemini) default_choice="2" ;;
                openai) default_choice="3" ;;
                groq) default_choice="4" ;;
                deepseek) default_choice="5" ;;
                mistral) default_choice="6" ;;
                ollama) default_choice="7" ;;
                custom) default_choice="8" ;;
            esac

            local choice
            choice="$(ui_prompt "Fournisseur [1-8]" "$default_choice")"

            local selected_provider="antigravity"
            case "$choice" in
                1|antigravity|Antigravity|agy) selected_provider="antigravity" ;;
                2|gemini|Gemini) selected_provider="gemini" ;;
                3|openai|OpenAI) selected_provider="openai" ;;
                4|groq|Groq) selected_provider="groq" ;;
                5|deepseek|DeepSeek) selected_provider="deepseek" ;;
                6|mistral|Mistral) selected_provider="mistral" ;;
                7|ollama|Ollama) selected_provider="ollama" ;;
                8|custom|personnalise|Personnalise) selected_provider="custom" ;;
                *) selected_provider="antigravity" ;;
            esac

            local defaults
            defaults="$(ai_get_provider_defaults "$selected_provider")"
            local default_endpoint="${defaults%|*}"
            local default_model="${defaults#*|}"

            local new_endpoint="$default_endpoint"
            if [[ "$selected_provider" == "custom" ]]; then
                echo ""
                new_endpoint="$(ui_prompt "URL complète de l'endpoint (/v1/chat/completions)" "${current_endpoint:-$default_endpoint}")"
            fi

            echo ""
            local new_key=""
            if [[ "$selected_provider" == "antigravity" ]]; then
                ui_info "Google Antigravity utilise votre session connectée via la CLI 'agy'. Aucune clé API requise."
                new_key=""
            elif [[ "$selected_provider" == "ollama" ]]; then
                ui_info "Ollama ne nécessite pas de clé d'API par défaut."
                new_key="$(ui_prompt_secret "Clé API (Optionnelle, Entrée pour laisser vide)")"
            else
                local prompt_label="Nouvelle clé API pour ${selected_provider}"
                if [[ "$selected_provider" == "gemini" ]]; then
                    prompt_label="Clé API Google Gemini (ex: AIzaSy...)"
                elif [[ "$selected_provider" == "openai" ]]; then
                    prompt_label="Clé API OpenAI (ex: sk-...)"
                fi
                ui_info "Collez votre clé API ou appuyez sur Entrée pour conserver l'actuelle :"
                new_key="$(ui_prompt_secret "$prompt_label")"
                if [[ -z "$new_key" && -n "$current_key" ]]; then
                    new_key="$current_key"
                    ui_info "Clé API existante conservée."
                fi
            fi

            echo ""
            local new_model
            local suggest_model="$default_model"
            if [[ "$selected_provider" == "$current_provider" && -n "$current_model" ]]; then
                suggest_model="$current_model"
            fi
            new_model="$(ui_prompt "Modèle IA à utiliser" "$suggest_model")"

            local current_timeout
            current_timeout="$(config_get "AI_TIMEOUT" "90")"
            local new_timeout
            new_timeout="$(ui_prompt "Temps de réflexion max en secondes" "$current_timeout")"
            if ! [[ "$new_timeout" =~ ^[0-9]+$ ]] || [[ "$new_timeout" -le 0 ]]; then
                ui_warning "Valeur invalide, conservation de 90s."
                new_timeout="90"
            fi

            config_set "AI_PROVIDER" "$selected_provider"
            config_set "AI_ENDPOINT" "$new_endpoint"
            config_set "AI_MODEL" "$new_model"
            config_set "AI_API_KEY" "$new_key"
            config_set "AI_TIMEOUT" "$new_timeout"
            # Synchronisation pour rétrocompatibilité
            config_set "OPENAI_API_KEY" "$new_key"
            config_set "OPENAI_MODEL" "$new_model"

            echo ""
            ui_divider
            ui_success "Configuration IA mise à jour dans $(config_path)"
            ui_info "Fournisseur : ${selected_provider}"
            ui_info "Modèle      : ${new_model}"
            ui_info "Endpoint    : ${new_endpoint}"
            ui_info "Timeout     : ${new_timeout}s"
            ;;
        show)
            ui_title "Paramètres actuels de ship"
            local provider
            provider="$(ai_get_provider)"
            local key
            key="$(ai_get_api_key)"
            local model
            model="$(ai_get_model)"
            local endpoint
            endpoint="$(ai_get_endpoint)"
            local timeout_val
            timeout_val="$(ai_get_timeout)"

            echo -e "  ${COLOR_BOLD}AI_PROVIDER    :${COLOR_RESET} ${provider}"
            if [[ "$provider" == "antigravity" ]]; then
                echo -e "  ${COLOR_BOLD}AI_API_KEY     :${COLOR_RESET} (Non requise - abonnement Antigravity actif via agy)"
            elif [[ -n "$key" ]]; then
                echo -e "  ${COLOR_BOLD}AI_API_KEY     :${COLOR_RESET} ${key:0:7}...${key: -4}"
            elif [[ "$provider" == "ollama" ]]; then
                echo -e "  ${COLOR_BOLD}AI_API_KEY     :${COLOR_RESET} (Non requise pour Ollama)"
            else
                echo -e "  ${COLOR_BOLD}AI_API_KEY     :${COLOR_RESET} (Non configurée - fallback local actif)"
            fi
            echo -e "  ${COLOR_BOLD}AI_MODEL       :${COLOR_RESET} ${model}"
            echo -e "  ${COLOR_BOLD}AI_ENDPOINT    :${COLOR_RESET} ${endpoint}"
            echo -e "  ${COLOR_BOLD}AI_TIMEOUT     :${COLOR_RESET} ${timeout_val}s (délai de réflexion max)"
            echo -e "  ${COLOR_BOLD}Fichier config :${COLOR_RESET} $(config_path)"
            ;;
        unset-ai)
            config_unset "AI_PROVIDER"
            config_unset "AI_API_KEY"
            config_unset "AI_MODEL"
            config_unset "AI_ENDPOINT"
            config_unset "OPENAI_API_KEY"
            config_unset "OPENAI_MODEL"
            config_unset "AI_TIMEOUT"
            ui_success "Configuration IA réinitialisée. Le mode local par règles est désormais actif."
            ;;
        timeout)
            local new_timeout="${2:-}"
            if [[ -z "$new_timeout" ]]; then
                local current_timeout
                current_timeout="$(ai_get_timeout)"
                new_timeout="$(ui_prompt "Délai de réflexion max en secondes" "$current_timeout")"
            fi
            if ! [[ "$new_timeout" =~ ^[0-9]+$ ]] || [[ "$new_timeout" -le 0 ]]; then
                ui_error "Délai invalide : '$new_timeout'. Doit être un entier positif (ex: 90)."
                return 1
            fi
            config_set "AI_TIMEOUT" "$new_timeout"
            ui_success "Délai de réflexion IA défini à : ${new_timeout}s"
            ;;
        *)
            ui_title "Menu de configuration ship"
            echo "Commandes disponibles :"
            echo "  ship config ai         -> Configurer le fournisseur (Antigravity, Gemini, OpenAI...), la clé, le modèle et le timeout"
            echo "  ship config timeout 90 -> Définir directement le délai de réflexion IA en secondes"
            echo "  ship config show       -> Afficher la configuration active"
            echo "  ship config unset-ai   -> Supprimer la clé et forcer le mode local"
            ;;
    esac
}
