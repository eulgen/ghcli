#!/usr/bin/env bash
# ==============================================================================
# commands/cmd_doc.sh - Générateur de Documentation & Gestionnaire .gitignore
# Responsabilité : Schémas Mermaid, documentation d'architecture et .gitignore auto.
# ==============================================================================

SHIP_ROOT="${SHIP_ROOT:-${GHCLI_ROOT:-$(cd -P "$(dirname "${BASH_SOURCE[0]}")/.." >/dev/null 2>&1 && pwd)}}"
# shellcheck source=lib/git_utils.sh
source "${SHIP_ROOT}/lib/git_utils.sh"
# shellcheck source=lib/ai_client.sh
source "${SHIP_ROOT}/lib/ai_client.sh"
# shellcheck source=lib/ui.sh
source "${SHIP_ROOT}/lib/ui.sh"

doc_architecture() {
    ui_title "Génération de Diagramme d'Architecture (Mermaid)"

    if ! git_is_repo; then
        ui_error "Vous devez être dans un dépôt Git."
        return 1
    fi

    local file_tree
    file_tree="$(find . -maxdepth 3 -not -path '*/.*' -not -path '*/node_modules*' -not -path '*/venv*' | sort | head -n 40 || true)"

    ui_spinner_start "L'IA analyse la structure de votre projet..."
    local sys_prompt="Tu es un architecte logiciel senior. Analyse l'arborescence des fichiers d'un projet et génère :
1. Une brève description de l'architecture.
2. Un diagramme Mermaid valide de type 'flowchart TD' ou 'graph TD' représentant les composants clés et leurs interactions.
N'utilise que des blocs fenced mermaid valides."

    local user_prompt="Arborescence du projet :
${file_tree}"

    local mermaid_doc
    mermaid_doc="$(ai_generate_text "$sys_prompt" "$user_prompt" 800 || true)"
    ui_spinner_stop 0 "Diagramme d'architecture prêt"

    echo ""
    echo -e "${COLOR_BOLD}${COLOR_CYAN}── Architecture & Diagramme Mermaid ────────────────────────────${COLOR_RESET}"
    if [[ -n "$mermaid_doc" ]]; then
        echo -e "$mermaid_doc"
    else
        cat <<EOF
\`\`\`mermaid
flowchart TD
    Client["Utilisateur / Terminal"] --> CLI["bin/ship"]
    CLI --> Commands["commands/"]
    Commands --> Lib["lib/ (Git & GitHub API)"]
\`\`\`
EOF
    fi
    echo -e "${COLOR_BOLD}${COLOR_CYAN}────────────────────────────────────────────────────────────────${COLOR_RESET}"
    echo ""
}

doc_gitignore() {
    ui_title "Générateur Intelligent de .gitignore"

    local detected_stacks=()
    [[ -f "package.json" || -d "node_modules" ]] && detected_stacks+=("Node.js")
    [[ -f "requirements.txt" || -f "pyproject.toml" || -f "Pipfile" ]] && detected_stacks+=("Python")
    [[ -f "go.mod" ]] && detected_stacks+=("Go")
    [[ -f "Cargo.toml" ]] && detected_stacks+=("Rust")
    [[ -f "Dockerfile" || -f "docker-compose.yml" ]] && detected_stacks+=("Docker")
    detected_stacks+=("OS / IDE (Linux, macOS, Windows, VS Code, JetBrains)")

    echo -e "  ${COLOR_GRAY}Technologies détectées :${COLOR_RESET}"
    for s in "${detected_stacks[@]}"; do
        echo -e "    ${COLOR_GREEN}• ${s}${COLOR_RESET}"
    done
    echo ""

    local rules=()
    rules+=("# OS & Editeurs")
    rules+=(".DS_Store")
    rules+=("Thumbs.db")
    rules+=(".vscode/")
    rules+=(".idea/")
    rules+=("*.swp")
    rules+=("*.bak")
    rules+=("")
    rules+=("# Fichiers sensibles et logs ship")
    rules+=(".env")
    rules+=(".env.local")
    rules+=("*.log")
    rules+=(".ship_changes.log")
    rules+=("")

    for s in "${detected_stacks[@]}"; do
        case "$s" in
            "Node.js")
                rules+=("# Node.js")
                rules+=("node_modules/")
                rules+=("npm-debug.log*")
                rules+=("dist/")
                rules+=(".next/")
                rules+=("")
                ;;
            "Python")
                rules+=("# Python")
                rules+=("__pycache__/")
                rules+=("*.py[cod]")
                rules+=("venv/")
                rules+=(".venv/")
                rules+=("env/")
                rules+=(".pytest_cache/")
                rules+=("")
                ;;
            "Go")
                rules+=("# Go")
                rules+=("bin/")
                rules+=("*.exe")
                rules+=("")
                ;;
            "Rust")
                rules+=("# Rust")
                rules+=("target/")
                rules+=("")
                ;;
        esac
    done

    if [[ -f ".gitignore" ]]; then
        ui_info "Un fichier .gitignore existe déjà."
        if ui_confirm "Ajouter les règles manquantes à la fin de votre .gitignore ?" "Y"; then
            for r in "${rules[@]}"; do
                if [[ -n "$r" && ! "$r" =~ ^# ]] && grep -qxF "$r" .gitignore 2>/dev/null; then
                    continue
                fi
                echo "$r" >> .gitignore
            done
            ui_success ".gitignore mis à jour !"
        fi
    else
        if ui_confirm "Créer le fichier .gitignore maintenant ?" "Y"; then
            printf "%s\n" "${rules[@]}" > .gitignore
            ui_success "Fichier .gitignore créé avec succès !"
        fi
    fi
}

cmd_doc() {
    local subcmd="${1:-architecture}"
    shift || true

    case "$subcmd" in
        arch|architecture|mermaid)
            doc_architecture
            ;;
        gitignore|ignore)
            doc_gitignore
            ;;
        *)
            doc_architecture
            ;;
    esac
}

cmd_gitignore() {
    doc_gitignore "$@"
}

