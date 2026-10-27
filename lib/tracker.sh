#!/usr/bin/env bash
# ==============================================================================
# lib/tracker.sh - Gestionnaire du fichier de suivi des modifications
# Responsabilité : Enregistrer, lire et vider le journal des modifications locales.
# ==============================================================================

TRACKER_FILENAME=".ship_changes.log"
LEGACY_TRACKER_FILENAME=".ghcli_changes.log"

tracker_get_root() {
    if git rev-parse --is-inside-work-tree >/dev/null 2>&1; then
        git rev-parse --show-toplevel
    else
        pwd
    fi
}

tracker_file_path() {
    local root_dir
    root_dir="$(tracker_get_root)"
    echo "${root_dir}/${TRACKER_FILENAME}"
}

tracker_init() {
    local file
    file="$(tracker_file_path)"
    local root_dir
    root_dir="$(tracker_get_root)"
    local legacy_file="${root_dir}/${LEGACY_TRACKER_FILENAME}"

    if [[ ! -f "$file" ]]; then
        if [[ -f "$legacy_file" ]]; then
            mv "$legacy_file" "$file"
        else
            cat <<EOF > "$file"
# ==============================================================================
# ship - Journal de suivi des modifications en cours
# Ce fichier est automatiquement vidé après chaque commit réussi.
# ==============================================================================
[SESSION INITIALISÉE] $(date '+%Y-%m-%d %H:%M:%S')
EOF
        fi
    fi

    # Sécuriser dans le .gitignore pour ne pas versionner les fichiers temporaires
    local gitignore_file="${root_dir}/.gitignore"
    local ignored_entries=("${TRACKER_FILENAME}" "${LEGACY_TRACKER_FILENAME}" ".ship_watcher.pid" ".ghcli_watcher.pid")
    for entry in "${ignored_entries[@]}"; do
        if [[ -f "$gitignore_file" ]]; then
            if ! grep -q "^${entry}$" "$gitignore_file" 2>/dev/null; then
                echo "$entry" >> "$gitignore_file"
            fi
        else
            echo "$entry" > "$gitignore_file"
        fi
    done
}

tracker_update_status() {
    local file
    file="$(tracker_file_path)"
    
    if [[ ! -f "$file" ]]; then
        tracker_init
    fi

    {
        echo "------------------------------------------------------------"
        echo "[SNAPSHOT] $(date '+%Y-%m-%d %H:%M:%S')"
        echo "Modifications détectées :"
        git status --short 2>/dev/null || echo "Aucun changement git."
        echo "------------------------------------------------------------"
    } >> "$file"
}

tracker_read() {
    local file
    file="$(tracker_file_path)"
    if [[ -f "$file" ]]; then
        cat "$file"
    else
        echo "Aucun journal de suivi actif."
    fi
}

tracker_clear() {
    local file
    file="$(tracker_file_path)"
    if [[ -f "$file" ]]; then
        cat <<EOF > "$file"
# ==============================================================================
# ship - Journal de suivi des modifications en cours
# Ce fichier est automatiquement vidé après chaque commit réussi.
# ==============================================================================
[JOURNAL VIDÉ SUITE AU COMMIT] $(date '+%Y-%m-%d %H:%M:%S')
EOF
        ui_info "Le fichier de suivi '${TRACKER_FILENAME}' a été vidé avec succès."
    fi
}
