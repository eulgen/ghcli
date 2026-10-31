#!/usr/bin/env bash
# ==============================================================================
# lib/watcher_daemon.sh - Démon d'arrière-plan pour la surveillance en temps réel
# Responsabilité : Surveille les modifications de fichiers et met à jour le journal.
# ==============================================================================

set -u

PROJECT_DIR="${1:-}"
if [[ -z "$PROJECT_DIR" || ! -d "$PROJECT_DIR" ]]; then
    exit 1
fi

cd "$PROJECT_DIR" || exit 1

PID_FILE="${PROJECT_DIR}/.ship_watcher.pid"
LOG_FILE="${PROJECT_DIR}/.ship_changes.log"

echo "$$" > "$PID_FILE"

cleanup() {
    if [[ -f "$PID_FILE" ]] && [[ "$(cat "$PID_FILE" 2>/dev/null)" == "$$" ]]; then
        rm -f "$PID_FILE"
    fi
    exit 0
}

trap cleanup SIGTERM SIGINT SIGHUP

last_status="__INIT__"

while true; do
    # 1. Vérifier si le dépôt Git est toujours valide
    if ! git rev-parse --is-inside-work-tree >/dev/null 2>&1; then
        exit 0
    fi

    # 2. Vérifier si un autre processus a pris le relais ou si le fichier PID a disparu
    if [[ -f "$PID_FILE" ]]; then
        current_pid="$(cat "$PID_FILE" 2>/dev/null || echo "")"
        if [[ "$current_pid" != "$$" ]]; then
            exit 0
        fi
    else
        exit 0
    fi

    # 3. Récupérer l'état des modifications (déterministe via porcelain=v2)
    current_status="$(git status --porcelain=v2 -uall 2>/dev/null || echo "")"

    if [[ "$current_status" != "$last_status" ]]; then
        if [[ -n "$current_status" ]]; then
            cat <<EOF > "$LOG_FILE"
# ==============================================================================
# ship - Journal de suivi des modifications en cours (En direct)
# Ce fichier est automatiquement mis à jour en temps réel par le watcher.
# Il est automatiquement vidé après chaque commit réussi.
# ==============================================================================
[EN DIRECT] $(date '+%Y-%m-%d %H:%M:%S')

Modifications détectées :
$current_status
EOF
        else
            # Arbre propre : si le fichier ne contient pas déjà la confirmation de commit, l'indiquer
            if [[ ! -f "$LOG_FILE" ]] || ! grep -q "JOURNAL VIDÉ SUITE AU COMMIT" "$LOG_FILE" 2>/dev/null; then
                cat <<EOF > "$LOG_FILE"
# ==============================================================================
# ship - Journal de suivi des modifications en cours
# Ce fichier est automatiquement vidé après chaque commit réussi.
# ==============================================================================
[AUCUNE MODIFICATION] $(date '+%Y-%m-%d %H:%M:%S')
EOF
            fi
        fi
        last_status="$current_status"
    fi

    # 4. Attente intelligente : inotifywait si disponible, sinon temporisation de 1.5s
    if command -v inotifywait >/dev/null 2>&1; then
        inotifywait -qq -t 2 -e modify,create,delete,move -r \
            --exclude "(\.git|\.ship_changes\.log|\.ship_watcher\.pid|\.ghcli_changes\.log|\.ghcli_watcher\.pid)" \
            "$PROJECT_DIR" 2>/dev/null || true
    else
        sleep 1.5
    fi
done
