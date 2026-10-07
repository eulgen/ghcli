#!/usr/bin/env bash
# ==============================================================================
# commands/cmd_global.sh - Commande d'installation globale dans le PATH de l'OS
# Responsabilité : Détecter l'OS (Linux, macOS, Windows Git Bash), lier ghcli.
# ==============================================================================

detect_target_bin_dir() {
    local os_type
    os_type="$(uname -s)"

    # Cas Windows (Git Bash / MINGW / MSYS / Cygwin)
    if [[ "$os_type" =~ MINGW|MSYS|CYGWIN ]]; then
        if [[ -d "$HOME/bin" ]]; then
            echo "$HOME/bin"
            return 0
        fi
        mkdir -p "$HOME/bin"
        echo "$HOME/bin"
        return 0
    fi

    # Cas Linux et macOS (Darwin)
    if [[ -d "$HOME/.local/bin" ]] || [[ ":$PATH:" == *":$HOME/.local/bin:"* ]]; then
        mkdir -p "$HOME/.local/bin"
        echo "$HOME/.local/bin"
        return 0
    fi

    # Si /usr/local/bin est accessible en écriture sans sudo
    if [[ -w "/usr/local/bin" ]]; then
        echo "/usr/local/bin"
        return 0
    fi

    # Par défaut, utiliser ~/.local/bin
    mkdir -p "$HOME/.local/bin"
    echo "$HOME/.local/bin"
}

add_to_shell_profile() {
    local bin_dir="$1"
    local shell_name
    shell_name="$(basename "${SHELL:-bash}")"
    local profile_file="$HOME/.bashrc"

    if [[ "$shell_name" == "zsh" ]]; then
        profile_file="$HOME/.zshrc"
    elif [[ -f "$HOME/.bash_profile" ]]; then
        profile_file="$HOME/.bash_profile"
    fi

    if ! grep -q "PATH=.*$bin_dir" "$profile_file" 2>/dev/null; then
        echo "" >> "$profile_file"
        echo "# Ajout du chemin pour ghcli" >> "$profile_file"
        echo "export PATH=\"\$PATH:$bin_dir\"" >> "$profile_file"
        ui_success "Chemin ajouté à ${profile_file}."
        ui_info "Veuillez exécuter : source ${profile_file} pour recharger votre terminal."
    fi
}

cmd_global() {
    ui_title "Installation globale de ghcli"
    
    local source_bin="${GHCLI_ROOT}/bin/ghcli"
    local target_dir
    target_dir="$(detect_target_bin_dir)"
    local target_link="${target_dir}/ghcli"

    ui_info "Système détecté : $(uname -s)"
    ui_info "Répertoire cible : ${target_dir}"

    mkdir -p "$target_dir"

    # Création du lien symbolique ou du script wrapper de relais
    if ln -sf "$source_bin" "$target_link" 2>/dev/null; then
        ui_success "Lien symbolique créé : ${target_link} -> ${source_bin}"
    else
        # Fallback pour environnements où ln -s échoue (ex: certains Windows)
        cat <<EOF > "$target_link"
#!/usr/bin/env bash
exec "$source_bin" "\$@"
EOF
        chmod +x "$target_link"
        ui_success "Relais exécutable créé : ${target_link}"
    fi

    # Vérification de la présence du dossier dans le PATH
    if [[ ":$PATH:" != *":$target_dir:"* ]]; then
        ui_warn "Le répertoire ${target_dir} n'est pas encore présent dans votre PATH actuel."
        if ui_confirm "Voulez-vous l'ajouter automatiquement à votre profil shell ?" "Y"; then
            add_to_shell_profile "$target_dir"
        else
            ui_info "Ajoutez manuellement la ligne suivante à votre .bashrc / .zshrc :"
            echo "export PATH=\"\$PATH:${target_dir}\""
        fi
    else
        ui_success "${target_dir} est déjà présent dans votre PATH."
    fi

    ui_divider
    ui_success "ghcli est maintenant accessible globalement !"
    ui_info "Testez la commande en tapant : ghcli --help"
}
