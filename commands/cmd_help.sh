#!/usr/bin/env bash
# ==============================================================================
# commands/cmd_help.sh - Aide détaillée et contextualisée pour ship
# Responsabilité : Afficher la documentation complète, les rôles et les exemples.
# ==============================================================================

SHIP_ROOT="${SHIP_ROOT:-${GHCLI_ROOT:-$(cd -P "$(dirname "${BASH_SOURCE[0]}")/.." >/dev/null 2>&1 && pwd)}}"
# shellcheck source=lib/ui.sh
source "${SHIP_ROOT}/lib/ui.sh"

show_specific_help() {
    local target="$1"
    case "$target" in
        global|install)
            ui_title "Aide : ship global"
            echo -e "  ${COLOR_BOLD}Rôle :${COLOR_RESET} Installe ship (et son alias de transition ghcli) de manière permanente dans le PATH."
            echo -e "  ${COLOR_BOLD}Multi-OS :${COLOR_RESET} Supporte Linux (~/.local/bin), macOS (~/.zshrc) et Windows (Git Bash + CMD/PowerShell)."
            echo -e "  ${COLOR_BOLD}Exemple :${COLOR_RESET} ship global"
            ;;
        init)
            ui_title "Aide : ship init"
            echo -e "  ${COLOR_BOLD}Rôle :${COLOR_RESET} Initialise ship dans le projet courant. Crée un journal local"
            echo -e "         de suivi (.ship_changes.log) automatiquement ignoré par Git."
            echo -e "  ${COLOR_BOLD}Exemple :${COLOR_RESET} cd mon-projet && ship init"
            ;;
        status)
            ui_title "Aide : ship status"
            echo -e "  ${COLOR_BOLD}Rôle :${COLOR_RESET} Affiche un tableau de bord complet (branche active, retard/avance"
            echo -e "         sur le remote, décompte précis des fichiers indexés/modifiés, dernier commit)."
            echo -e "  ${COLOR_BOLD}Exemple :${COLOR_RESET} ship status"
            ;;
        commit)
            ui_title "Aide : ship commit"
            echo -e "  ${COLOR_BOLD}Rôle :${COLOR_RESET} Sélection interactive des fichiers à commiter, génération de 3"
            echo -e "         propositions sémantiques par IA (Google Antigravity via agy, Gemini, OpenAI, etc. avec 5 retries et fallback local),"
            echo -e "         option de saisie manuelle et vidage automatique du journal de suivi."
            echo -e "  ${COLOR_BOLD}Exemples :${COLOR_RESET}"
            echo -e "    ship commit            # Ouvre le sélecteur interactif"
            ;;
        push)
            ui_title "Aide : ship push"
            echo -e "  ${COLOR_BOLD}Rôle :${COLOR_RESET} Pousse les commits vers le dépôt distant."
            echo -e "         • Détecte et configure automatiquement l'amont (git push -u origin <branche>)."
            echo -e "         • Bloque et demande confirmation si la branche est sensible (main, master)."
            echo -e "         • Avertit si le serveur distant a de nouveaux commits d'avance."
            echo -e "  ${COLOR_BOLD}Exemple :${COLOR_RESET} ship push"
            ;;
        sync|pull)
            ui_title "Aide : ship sync"
            echo -e "  ${COLOR_BOLD}Rôle :${COLOR_RESET} Synchronisation intelligente (smart-pull)."
            echo -e "         Met vos modifications locales en stash temporaire, effectue un 'git pull --rebase',"
            echo -e "         puis réapplique automatiquement votre stash sans perte de code."
            echo -e "  ${COLOR_BOLD}Exemple :${COLOR_RESET} ship sync"
            ;;
        undo)
            ui_title "Aide : ship undo"
            echo -e "  ${COLOR_BOLD}Rôle :${COLOR_RESET} Annule le dernier commit sans perdre aucune ligne de travail"
            echo -e "         (équivalent sécurisé à git reset --soft HEAD~1)."
            echo -e "  ${COLOR_BOLD}Exemple :${COLOR_RESET} ship undo"
            ;;
        branch)
            ui_title "Aide : ship branch"
            echo -e "  ${COLOR_BOLD}Rôle :${COLOR_RESET} Sélecteur interactif de branches classées par activité récente."
            echo -e "         Permet de basculer instantanément ou de créer une nouvelle branche."
            echo -e "  ${COLOR_BOLD}Exemple :${COLOR_RESET} ship branch"
            ;;
        pr)
            ui_title "Aide : ship pr"
            echo -e "  ${COLOR_BOLD}Rôle :${COLOR_RESET} Détecte le remote GitHub et génère le lien de Pull Request"
            echo -e "         pour l'ouvrir dans votre navigateur ou via 'gh pr create'."
            echo -e "  ${COLOR_BOLD}Exemple :${COLOR_RESET} ship pr"
            ;;
        clean)
            ui_title "Aide : ship clean"
            echo -e "  ${COLOR_BOLD}Rôle :${COLOR_RESET} Détecte et supprime automatiquement les branches locales déjà"
            echo -e "         fusionnées dans la branche principale (main/master)."
            echo -e "  ${COLOR_BOLD}Exemple :${COLOR_RESET} ship clean"
            ;;
        watch)
            ui_title "Aide : ship watch"
            echo -e "  ${COLOR_BOLD}Rôle :${COLOR_RESET} Gère le démon de surveillance continue en arrière-plan."
            echo -e "         Enregistre automatiquement en direct les modifications dans .ship_changes.log."
            echo -e "  ${COLOR_BOLD}Sous-commandes :${COLOR_RESET}"
            echo -e "    ship watch status     # Vérifie l'état d'activité du watcher"
            echo -e "    ship watch start      # Démarre la surveillance en arrière-plan"
            echo -e "    ship watch stop       # Arrête la surveillance en arrière-plan"
            echo -e "    ship watch restart    # Redémarre la surveillance"
            echo -e "    ship watch log        # Affiche le contenu actuel du journal"
            ;;
        config)
            ui_title "Aide : ship config"
            echo -e "  ${COLOR_BOLD}Rôle :${COLOR_RESET} Gère les paramètres persistants de ship (~/.config/ship/config)."
            echo -e "  ${COLOR_BOLD}Sous-commandes :${COLOR_RESET}"
            echo -e "    ship config ai        # Configure le fournisseur d'IA (Antigravity, Gemini, OpenAI, etc.), la clé et le modèle"
            echo -e "    ship config show      # Affiche les valeurs actives"
            echo -e "    ship config unset-ai  # Supprime la clé et force le moteur local"
            ;;
        *)
            ui_error "Commande inconnue : '$target'"
            echo "Tapez 'ship help' pour afficher la liste de toutes les commandes."
            ;;
    esac
}

cmd_help() {
    local target="${1:-}"

    if [[ -n "$target" ]]; then
        show_specific_help "$target"
        return 0
    fi

    ui_banner
    echo ""
    echo -e "${COLOR_BOLD}UTILISATION GÉNÉRALE :${COLOR_RESET}"
    echo "  ship <commande> [options]"
    echo "  ship help <commande>    (ex: ship help commit)"
    echo ""
    echo -e "${COLOR_BOLD}RÉPERTOIRE DES COMMANDES & RÔLES :${COLOR_RESET}"
    echo -e "  ${COLOR_CYAN}global${COLOR_RESET}     Installe ship dans le PATH de l'OS (Linux, macOS, Windows)"
    echo -e "  ${COLOR_CYAN}init${COLOR_RESET}       Initialise le projet et le journal de suivi des modifications"
    echo -e "  ${COLOR_CYAN}status${COLOR_RESET}     Affiche le tableau de bord visuel et complet de l'état du dépôt"
    echo -e "  ${COLOR_CYAN}commit${COLOR_RESET}     Sélecteur de fichiers, génération IA / fallback et vidage du journal"
    echo -e "  ${COLOR_CYAN}push${COLOR_RESET}       Publication sécurisée avec configuration automatique de l'amont (-u)"
    echo -e "  ${COLOR_CYAN}sync${COLOR_RESET}       Smart pull avec auto-stash et rebase (alias: ship pull)"
    echo -e "  ${COLOR_CYAN}undo${COLOR_RESET}       Annule le dernier commit sans perdre vos modifications"
    echo -e "  ${COLOR_CYAN}branch${COLOR_RESET}     Sélecteur et créateur interactif de branches Git"
    echo -e "  ${COLOR_CYAN}pr${COLOR_RESET}         Génère ou ouvre directement la Pull Request sur GitHub"
    echo -e "  ${COLOR_CYAN}clean${COLOR_RESET}      Nettoie et supprime les branches locales déjà fusionnées"
    echo -e "  ${COLOR_CYAN}watch${COLOR_RESET}      Gère la surveillance continue en direct des modifications"
    echo -e "  ${COLOR_CYAN}config${COLOR_RESET}     Gère les paramètres de l'IA (fournisseur Antigravity/Gemini/OpenAI, modèle)"
    echo -e "  ${COLOR_CYAN}help${COLOR_RESET}       Affiche cette aide détaillée ou l'aide d'une commande"
    echo -e "  ${COLOR_CYAN}version${COLOR_RESET}    Affiche la version installée"
    echo ""
    echo -e "${COLOR_BOLD}EXEMPLES DE WORKFLOWS CONCRETS :${COLOR_RESET}"
    echo -e "  ${COLOR_BOLD}1. Démarrer un projet :${COLOR_RESET}"
    echo "     ship init"
    echo ""
    echo -e "  ${COLOR_BOLD}2. Modifier du code et commiter proprement :${COLOR_RESET}"
    echo "     ship commit"
    echo ""
    echo -e "  ${COLOR_BOLD}3. Récupérer le travail des collègues sans conflits :${COLOR_RESET}"
    echo "     ship sync"
    echo ""
    echo -e "  ${COLOR_BOLD}4. Publier votre branche vers GitHub :${COLOR_RESET}"
    echo "     ship push"
    echo ""
    echo -e "  ${COLOR_BOLD}5. Créer la Pull Request :${COLOR_RESET}"
    echo "     ship pr"
}
