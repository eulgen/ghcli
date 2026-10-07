#!/usr/bin/env bash
# ==============================================================================
# commands/cmd_global.sh - Commande d'installation globale dans le PATH de l'OS
# Responsabilité : Détecter l'OS (Linux, macOS, Windows Git Bash), lier ghcli.
# ==============================================================================

detect_target_bin_dir() {
    local os_type
    os_type="$(uname -s)"

    # 1. Cas Windows (Git Bash / MINGW / MSYS / Cygwin)
    if [[ "$os_type" =~ MINGW|MSYS|CYGWIN|Windows_NT ]]; then
        if [[ -d "$HOME/bin" ]]; then
            echo "$HOME/bin"
            return 0
        fi
        mkdir -p "$HOME/bin"
        echo "$HOME/bin"
        return 0
    fi

    # 2. Cas macOS (Darwin)
    if [[ "$os_type" == "Darwin" ]]; then
        if [[ -w "/usr/local/bin" ]]; then
            echo "/usr/local/bin"
            return 0
        fi
        mkdir -p "$HOME/.local/bin"
        echo "$HOME/.local/bin"
        return 0
    fi

    # 3. Cas Linux & BSD
    if [[ -d "$HOME/.local/bin" ]] || [[ ":$PATH:" == *":$HOME/.local/bin:"* ]]; then
        mkdir -p "$HOME/.local/bin"
        echo "$HOME/.local/bin"
        return 0
    fi

    if [[ -w "/usr/local/bin" ]]; then
        echo "/usr/local/bin"
        return 0
    fi

    mkdir -p "$HOME/.local/bin"
    echo "$HOME/.local/bin"
}

add_to_shell_profile() {
    local bin_dir="$1"
    local os_type
    os_type="$(uname -s)"
    local profile_file="$HOME/.bashrc"

    # Sur macOS, zsh est le shell par défaut
    if [[ "$os_type" == "Darwin" ]]; then
        profile_file="$HOME/.zshrc"
    elif [[ "${SHELL:-}" =~ zsh ]]; then
        profile_file="$HOME/.zshrc"
    elif [[ -f "$HOME/.bash_profile" ]]; then
        profile_file="$HOME/.bash_profile"
    fi

    touch "$profile_file"
    if ! grep -q "PATH=.*$bin_dir" "$profile_file" 2>/dev/null; then
        echo "" >> "$profile_file"
        echo "# Ajout du répertoire binaire pour ghcli" >> "$profile_file"
        echo "export PATH=\"\$PATH:$bin_dir\"" >> "$profile_file"
        ui_success "Chemin ajouté à ${profile_file}."
        ui_info "Exécutez : source ${profile_file} pour recharger votre shell."
    fi
}

create_windows_cmd_wrapper() {
    local target_dir="$1"
    local source_bin="$2"
    local cmd_file="${target_dir}/ghcli.cmd"

    cat <<'EOF' > "$cmd_file"
@echo off
where bash >nul 2>&1
if %ERRORLEVEL% equ 0 (
    bash "%~dp0ghcli" %*
) else if exist "C:\Program Files\Git\bin\bash.exe" (
    "C:\Program Files\Git\bin\bash.exe" "%~dp0ghcli" %*
) else (
    echo [✘] Erreur : Git Bash est requis pour executer ghcli sous Windows.
    echo Installez Git for Windows depuis https://gitforwindows.org/
    exit /b 1
)
EOF
    chmod +x "$cmd_file" 2>/dev/null || true
    ui_success "Relais Windows CMD/PowerShell créé : ${cmd_file}"
}

cmd_global() {
    ui_title "Installation globale de ghcli (Multi-OS)"

    local os_type
    os_type="$(uname -s)"
    local source_bin="${GHCLI_ROOT}/bin/ghcli"
    local target_dir
    target_dir="$(detect_target_bin_dir)"
    local target_link="${target_dir}/ghcli"

    ui_info "Système d'exploitation : ${os_type}"
    ui_info "Répertoire d'installation : ${target_dir}"

    mkdir -p "$target_dir"

    # Création du lien symbolique ou du script de relais pour Unix / Git Bash
    if ln -sf "$source_bin" "$target_link" 2>/dev/null; then
        ui_success "Lien symbolique créé : ${target_link} -> ${source_bin}"
    else
        cat <<EOF > "$target_link"
#!/usr/bin/env bash
exec "$source_bin" "\$@"
EOF
        chmod +x "$target_link"
        ui_success "Relais exécutable créé : ${target_link}"
    fi

    # Si environnement Windows : générer également le relais .cmd pour CMD & PowerShell
    if [[ "$os_type" =~ MINGW|MSYS|CYGWIN|Windows_NT ]]; then
        create_windows_cmd_wrapper "$target_dir" "$source_bin"
    fi

    # Vérification et ajout au PATH dans le profil shell
    if [[ ":$PATH:" != *":$target_dir:"* ]]; then
        ui_warn "Le dossier ${target_dir} n'est pas encore dans votre PATH."
        if ui_confirm "L'ajouter automatiquement à votre profil shell ?" "Y"; then
            add_to_shell_profile "$target_dir"
        else
            ui_info "Ajoutez manuellement : export PATH=\"\$PATH:${target_dir}\""
        fi
    else
        ui_success "Le dossier ${target_dir} est déjà présent dans votre PATH."
    fi

    ui_divider
    ui_success "ghcli est maintenant accessible globalement !"
    ui_info "Testez la commande en tapant : ghcli help"
}
