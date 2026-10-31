#!/usr/bin/env bash
# ==============================================================================
# commands/cmd_init.sh - Initialisation de ship dans un projet
# Responsabilité : Initialiser Git si nécessaire, créer le journal de suivi.
# ==============================================================================

SHIP_ROOT="${SHIP_ROOT:-${GHCLI_ROOT:-$(cd -P "$(dirname "${BASH_SOURCE[0]}")/.." >/dev/null 2>&1 && pwd)}}"
# shellcheck source=lib/tracker.sh
source "${SHIP_ROOT}/lib/tracker.sh"
# shellcheck source=lib/watcher.sh
source "${SHIP_ROOT}/lib/watcher.sh"

cmd_init() {
    ui_title "Initialisation de ship dans le projet"

    # Vérification de la présence d'un dépôt Git
    if ! git rev-parse --is-inside-work-tree >/dev/null 2>&1; then
        ui_warn "Ce répertoire n'est pas encore un dépôt Git."
        if ui_confirm "Souhaitez-vous exécuter 'git init' maintenant ?" "Y"; then
            git init
            ui_success "Dépôt Git initialisé avec succès."
        else
            ui_error "ship nécessite un dépôt Git valide pour fonctionner."
            return 1
        fi
    fi

    local root_dir
    root_dir="$(tracker_get_root)"
    ui_info "Racine du projet identifiée : ${root_dir}"

    # Initialisation du fichier de suivi
    tracker_init
    tracker_update_status

    local tracker_file
    tracker_file="$(tracker_file_path)"

    ui_success "Fichier de suivi créé à la racine : $(basename "$tracker_file")"

    # Démarrage de la surveillance en temps réel en arrière-plan
    watcher_start

    ui_divider
    ui_success "Initialisation terminée ! Vous pouvez maintenant modifier vos fichiers et utiliser 'ship commit'."
}
