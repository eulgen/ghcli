#!/usr/bin/env bash
# ==============================================================================
# commands/cmd_config.sh - Commande de configuration interactive de ghcli
# Responsabilité : Configurer la clé API OpenAI, le modèle et les options IA.
# ==============================================================================

GHCLI_ROOT="${GHCLI_ROOT:-$(cd -P "$(dirname "${BASH_SOURCE[0]}")/.." >/dev/null 2>&1 && pwd)}"
# shellcheck source=lib/config.sh
source "${GHCLI_ROOT}/lib/config.sh"

cmd_config() {
    local action="${1:-menu}"

    case "$action" in
        ai|openai)
            ui_title "Configuration de l'Intelligence Artificielle"
            local current_key
            current_key="$(config_get "OPENAI_API_KEY")"
            local current_model
            current_model="$(config_get "OPENAI_MODEL" "gpt-4o-mini")"

            if [[ -n "$current_key" ]]; then
                local masked_key="${current_key:0:7}...${current_key: -4}"
                ui_info "Clé actuelle : ${masked_key}"
            else
                ui_info "Aucune clé enregistrée (mode règles locales actif)."
            fi
            ui_info "Modèle actuel : ${current_model}"
            echo ""

            echo -e "${COLOR_BOLD}Mise à jour de la clé API :${COLOR_RESET}"
            ui_info "Collez votre nouvelle clé OpenAI ou appuyez sur Entrée pour conserver l'actuelle :"
            local new_key
            new_key="$(ui_prompt_secret "Nouvelle clé API OpenAI")"

            if [[ -n "$new_key" ]]; then
                config_set "OPENAI_API_KEY" "$new_key"
                ui_success "Clé API mise à jour avec succès !"
            else
                ui_info "Clé API conservée sans modification."
            fi

            echo ""
            local new_model
            new_model="$(ui_prompt "Modèle IA à utiliser" "$current_model")"
            if [[ -n "$new_model" ]]; then
                config_set "OPENAI_MODEL" "$new_model"
                ui_success "Modèle défini sur : ${new_model}"
            fi

            ui_divider
            ui_success "Configuration IA mise à jour dans $(config_path)"
            ;;
        show)
            ui_title "Paramètres actuels de ghcli"
            local key
            key="$(config_get "OPENAI_API_KEY")"
            local model
            model="$(config_get "OPENAI_MODEL" "gpt-4o-mini")"
            if [[ -n "$key" ]]; then
                echo -e "  ${COLOR_BOLD}OPENAI_API_KEY :${COLOR_RESET} ${key:0:7}...${key: -4}"
            else
                echo -e "  ${COLOR_BOLD}OPENAI_API_KEY :${COLOR_RESET} (Non configurée - fallback local actif)"
            fi
            echo -e "  ${COLOR_BOLD}OPENAI_MODEL   :${COLOR_RESET} ${model}"
            echo -e "  ${COLOR_BOLD}Fichier config :${COLOR_RESET} $(config_path)"
            ;;
        unset-ai)
            config_unset "OPENAI_API_KEY"
            ui_success "Clé API OpenAI supprimée. Le mode local par règles est désormais actif."
            ;;
        *)
            ui_title "Menu de configuration ghcli"
            echo "Commandes disponibles :"
            echo "  ghcli config ai        -> Configurer ou modifier la clé et le modèle IA"
            echo "  ghcli config show      -> Afficher la configuration active"
            echo "  ghcli config unset-ai  -> Supprimer la clé et forcer le mode local"
            ;;
    esac
}
