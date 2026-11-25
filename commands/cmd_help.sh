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
            echo -e "  ${COLOR_BOLD}Rôle :${COLOR_RESET} Assistant complet de Pull Request avec génération IA du titre et de la description."
            echo -e "  ${COLOR_BOLD}Sous-commandes :${COLOR_RESET}"
            echo -e "    ship pr create       # Analyse les commits, le diff et génère une PR complète"
            echo -e "    ship pr list         # Liste les Pull Requests ouvertes sur GitHub"
            echo -e "    ship pr web          # Ouvre l'interface GitHub dans votre navigateur"
            echo -e "  ${COLOR_BOLD}Exemple :${COLOR_RESET} ship pr"
            ;;
        issue)
            ui_title "Aide : ship issue"
            echo -e "  ${COLOR_BOLD}Rôle :${COLOR_RESET} Intégration GitHub Issues pour un développement guidé par les tickets."
            echo -e "  ${COLOR_BOLD}Sous-commandes :${COLOR_RESET}"
            echo -e "    ship issue list             # Sélecteur des issues GitHub ouvertes"
            echo -e "    ship issue start [numéro]   # Crée et bascule sur la branche normalisée (ex: feat/42-mon-issue)"
            echo -e "    ship issue create           # Crée une nouvelle issue depuis le terminal"
            echo -e "  ${COLOR_BOLD}Exemple :${COLOR_RESET} ship issue start 42"
            ;;
        ci)
            ui_title "Aide : ship ci"
            echo -e "  ${COLOR_BOLD}Rôle :${COLOR_RESET} Surveillance et diagnostic IA des workflows GitHub Actions."
            echo -e "  ${COLOR_BOLD}Sous-commandes :${COLOR_RESET}"
            echo -e "    ship ci status       # Statut des derniers builds pour la branche"
            echo -e "    ship ci watch        # Suivi en direct du build jusqu'à complétion"
            echo -e "    ship ci explain      # Analyse IA des logs d'erreurs d'un workflow échoué avec correctif"
            echo -e "  ${COLOR_BOLD}Exemple :${COLOR_RESET} ship ci explain"
            ;;
        review)
            ui_title "Aide : ship review"
            echo -e "  ${COLOR_BOLD}Rôle :${COLOR_RESET} Revue de code locale et scanner de sécurité avant de commiter ou pousser."
            echo -e "         • Détecte les fuites de secrets, clés d'API et résidus de debug (console.log...)."
            echo -e "         • Génère une revue de code architecturale et qualitative via l'IA."
            echo -e "  ${COLOR_BOLD}Exemple :${COLOR_RESET} ship review"
            ;;
        resolve)
            ui_title "Aide : ship resolve"
            echo -e "  ${COLOR_BOLD}Rôle :${COLOR_RESET} Assistant interactif de résolution des conflits Git."
            echo -e "         Guide fichier par fichier : ours (local), theirs (distant), éditeur ou fusion IA."
            echo -e "  ${COLOR_BOLD}Exemple :${COLOR_RESET} ship resolve"
            ;;
        rescue)
            ui_title "Aide : ship rescue"
            echo -e "  ${COLOR_BOLD}Rôle :${COLOR_RESET} Machine à remonter le temps Git basée sur le reflog."
            echo -e "         Permet de retrouver et restaurer un commit perdu ou un état passé en toute sécurité."
            echo -e "  ${COLOR_BOLD}Exemple :${COLOR_RESET} ship rescue"
            ;;
        switch)
            ui_title "Aide : ship switch"
            echo -e "  ${COLOR_BOLD}Rôle :${COLOR_RESET} Changement fluide de branche avec sauvegarde automatique du travail"
            echo -e "         en cours (auto-stash contextuel) et restauration automatique au retour."
            echo -e "  ${COLOR_BOLD}Exemple :${COLOR_RESET} ship switch"
            ;;
        explain)
            ui_title "Aide : ship explain"
            echo -e "  ${COLOR_BOLD}Rôle :${COLOR_RESET} Explication pédagogique en français clair du diff actuel ou d'un commit."
            echo -e "  ${COLOR_BOLD}Exemples :${COLOR_RESET}"
            echo -e "    ship explain          # Explique les modifications en cours dans l'arbre"
            echo -e "    ship explain abc1234  # Explique l'impact d'un commit spécifique"
            ;;
        tag)
            ui_title "Aide : ship tag"
            echo -e "  ${COLOR_BOLD}Rôle :${COLOR_RESET} Système complet de gestion, reconnaissance et suggestion automatique de tags."
            echo -e "  ${COLOR_BOLD}Sous-commandes :${COLOR_RESET}"
            echo -e "    ship tag list                # Explorateur interactif des tags existants"
            echo -e "    ship tag suggest             # Reconnaît le schéma et suggère le prochain tag avec l'IA"
            echo -e "    ship tag create [nom]        # Crée un tag léger ou annoté manuellement"
            echo -e "    ship tag push [nom]          # Pousse un ou tous les tags vers le serveur distant"
            echo -e "    ship tag delete [nom]        # Supprime un tag localement et sur le serveur"
            echo -e "  ${COLOR_BOLD}Exemple :${COLOR_RESET} ship tag suggest"
            ;;
        repo)
            ui_title "Aide : ship repo"
            echo -e "  ${COLOR_BOLD}Rôle :${COLOR_RESET} Crée un nouveau repository sur GitHub et le relie au projet local."
            echo -e "         • Analyse le projet via l'IA pour suggérer le nom et la description adaptés."
            echo -e "         • Permet la saisie ou modification manuelle avant création."
            echo -e "         • Configure automatiquement le remote 'origin' et propose le premier push."
            echo -e "  ${COLOR_BOLD}Exemple :${COLOR_RESET} ship repo"
            ;;
        release)
            ui_title "Aide : ship release"
            echo -e "  ${COLOR_BOLD}Rôle :${COLOR_RESET} Automatisation des releases SemVer (major/minor/patch),"
            echo -e "         génération du changelog structuré, création du tag Git et release GitHub."
            echo -e "  ${COLOR_BOLD}Exemple :${COLOR_RESET} ship release"
            ;;
        worktree|hotfix)
            ui_title "Aide : ship worktree / ship hotfix"
            echo -e "  ${COLOR_BOLD}Rôle :${COLOR_RESET} Gestion instantanée de répertoires de travail indépendants."
            echo -e "  ${COLOR_BOLD}Sous-commandes :${COLOR_RESET}"
            echo -e "    ship worktree list           # Liste les worktrees actifs"
            echo -e "    ship worktree add [branche]  # Crée un nouveau worktree"
            echo -e "    ship hotfix <nom>            # Isole un correctif urgent depuis main dans un dossier temporaire"
            echo -e "    ship worktree try <pr_num>   # Déploie et teste une PR dans un dossier isolé"
            echo -e "  ${COLOR_BOLD}Exemple :${COLOR_RESET} ship hotfix fix-login"
            ;;
        standup|recap)
            ui_title "Aide : ship standup"
            echo -e "  ${COLOR_BOLD}Rôle :${COLOR_RESET} Génère un compte-rendu synthétique de Daily Standup prêt pour Slack/Teams."
            echo -e "  ${COLOR_BOLD}Options :${COLOR_RESET}"
            echo -e "    ship standup                 # Synthèse depuis hier"
            echo -e "    ship standup week            # Synthèse hebdomadaire (depuis lundi)"
            echo -e "  ${COLOR_BOLD}Exemple :${COLOR_RESET} ship standup"
            ;;
        bisect)
            ui_title "Aide : ship bisect"
            echo -e "  ${COLOR_BOLD}Rôle :${COLOR_RESET} Recherche dichotomique automatisée de bug + Diagnostic IA du commit fautif."
            echo -e "  ${COLOR_BOLD}Exemple :${COLOR_RESET} ship bisect \"npm test\""
            ;;
        stack)
            ui_title "Aide : ship stack"
            echo -e "  ${COLOR_BOLD}Rôle :${COLOR_RESET} Gestion des branches empilées (Stacked PRs)."
            echo -e "  ${COLOR_BOLD}Sous-commandes :${COLOR_RESET}"
            echo -e "    ship stack list              # Visualise l'arbre des branches dépendantes"
            echo -e "    ship stack branch <nom>      # Empile une nouvelle branche sur la branche active"
            echo -e "    ship stack sync              # Rebase en cascade toutes les branches de la stack"
            echo -e "  ${COLOR_BOLD}Exemple :${COLOR_RESET} ship stack branch feat/step-2"
            ;;
        doc|gitignore)
            ui_title "Aide : ship doc / ship gitignore"
            echo -e "  ${COLOR_BOLD}Rôle :${COLOR_RESET} Génération de documentation technique et .gitignore adapté."
            echo -e "  ${COLOR_BOLD}Sous-commandes :${COLOR_RESET}"
            echo -e "    ship doc                     # Génère un diagramme Mermaid de l'architecture"
            echo -e "    ship gitignore               # Détecte le stack et configure .gitignore"
            echo -e "  ${COLOR_BOLD}Exemple :${COLOR_RESET} ship gitignore"
            ;;
        doctor|audit)
            ui_title "Aide : ship doctor"
            echo -e "  ${COLOR_BOLD}Rôle :${COLOR_RESET} Checkup de santé et d'hygiène du dépôt Git."
            echo -e "         Analyse la taille du .git, gros fichiers >10Mo, branches mortes et intégrité."
            echo -e "  ${COLOR_BOLD}Option :${COLOR_RESET}"
            echo -e "    ship doctor --fix            # Nettoie automatiquement les branches mortes et compacte le dépôt"
            echo -e "  ${COLOR_BOLD}Exemple :${COLOR_RESET} ship doctor --fix"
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
            echo -e "    ship config ai         # Configure le fournisseur d'IA (Antigravity, Gemini, OpenAI, etc.), le modèle et le timeout"
            echo -e "    ship config timeout 90 # Définit le délai de réflexion max en secondes (défaut: 90s = 1min30)"
            echo -e "    ship config show       # Affiche les valeurs actives"
            echo -e "    ship config unset-ai   # Supprime la clé et force le moteur local"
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
    echo -e "  ${COLOR_CYAN}switch${COLOR_RESET}     Changement de branche avec auto-stash intelligent"
    echo -e "  ${COLOR_CYAN}pr${COLOR_RESET}         Création assistée par IA et gestion des Pull Requests GitHub"
    echo -e "  ${COLOR_CYAN}issue${COLOR_RESET}      Workflow de développement rattaché aux tickets GitHub"
    echo -e "  ${COLOR_CYAN}ci${COLOR_RESET}         Surveillance des GitHub Actions et diagnostic IA des échecs"
    echo -e "  ${COLOR_CYAN}review${COLOR_RESET}     Revue de code locale IA et scanner préventif de fuites"
    echo -e "  ${COLOR_CYAN}resolve${COLOR_RESET}    Assistant de résolution interactif des conflits de fusion"
    echo -e "  ${COLOR_CYAN}rescue${COLOR_RESET}     Machine à remonter le temps pour restaurer un état passé (reflog)"
    echo -e "  ${COLOR_CYAN}explain${COLOR_RESET}    Explication pédagogique en français du diff ou d'un commit"
    echo -e "  ${COLOR_CYAN}release${COLOR_RESET}    Automatisation des releases SemVer, changelog et publication"
    echo -e "  ${COLOR_CYAN}tag${COLOR_RESET}        Reconnaissance automatique et suggestion intelligente de tags Git"
    echo -e "  ${COLOR_CYAN}repo${COLOR_RESET}       Création de repository GitHub assistée par IA et liaison automatique"
    echo -e "  ${COLOR_CYAN}worktree${COLOR_RESET}   Gestion de répertoires de travail isolés et hotfixes (alias: ship hotfix)"
    echo -e "  ${COLOR_CYAN}standup${COLOR_RESET}    Génération du compte-rendu Daily Standup prêt pour Slack (alias: ship recap)"
    echo -e "  ${COLOR_CYAN}bisect${COLOR_RESET}     Recherche de régression automatisée + explication IA du commit fautif"
    echo -e "  ${COLOR_CYAN}stack${COLOR_RESET}      Gestion des branches empilées (Stacked PRs) et rebase en cascade"
    echo -e "  ${COLOR_CYAN}doc${COLOR_RESET}        Générateur de schémas d'architecture Mermaid et .gitignore adapté"
    echo -e "  ${COLOR_CYAN}doctor${COLOR_RESET}     Bilan de santé du dépôt, nettoyage des branches orphelines (alias: ship audit)"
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
