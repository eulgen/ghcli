# ghcli - Assistant Intelligent Git & GitHub

`ghcli` est un outil CLI complet et modulaire conçu pour accélérer, sécuriser et automatiser vos opérations Git et GitHub quotidiennes sous **Linux**, **macOS** et **Windows**.

## 🚀 Fonctionnalités principales

* **`ghcli global`** : Installation permanente et universelle dans le `PATH`.
* **`ghcli init`** : Initialisation du projet et du journal de session racine (`.ghcli_changes.log`).
* **`ghcli status`** : Tableau de bord visuel (branche, avance/retard remote, dernier commit, modifications).
* **`ghcli commit`** : Sélection interactive, 3 propositions via IA (Google Antigravity via agy, Gemini, OpenAI, Groq, Ollama...) avec 5 retries et fallback local Conventional Commits et vidage automatique du journal.
* **`ghcli push`** : Détection et liaison d'upstream (`-u`), protection des branches sensibles.
* **`ghcli sync`** *(ou `pull`)* : Smart pull avec auto-stash, rebase et restauration sans conflit.
* **`ghcli undo`** : Annulation sécurisée du dernier commit sans perdre aucune ligne (`reset --soft`).
* **`ghcli branch`** : Sélecteur et création interactive de branches Git.
* **`ghcli pr`** : Lien de Pull Request GitHub ou création directe via GitHub CLI (`gh`).
* **`ghcli clean`** : Suppression automatique des branches locales déjà fusionnées.
* **`ghcli watch`** : Surveillance continue en arrière-plan des modifications avec mise à jour en direct de `.ghcli_changes.log`.
* **`ghcli config`** : Gestion des réglages IA (fournisseur Google Antigravity/Gemini/OpenAI/Groq/Ollama/Custom, clé API, modèle).
* **`ghcli help [cmd]`** : Aide détaillée avec description des rôles et exemples concrets.

## 📦 Installation Multi-OS

### Linux & macOS
```bash
./install.sh
# ou après clonage :
./bin/ghcli global
```

### Windows
* **Via Git Bash :**
  ```bash
  ./install.sh
  ```
* **Via PowerShell (pour utilisation dans CMD & PowerShell) :**
  ```powershell
  powershell -ExecutionPolicy Bypass -File .\install.ps1
  ```

## 🛠️ Exemples d'utilisation

```bash
# Consulter l'aide globale ou l'aide d'une commande
ghcli help
ghcli help commit

# Cycle de travail type
ghcli init          # Démarrer le suivi dans le projet
ghcli status        # Voir l'état du dépôt
ghcli commit        # Commiter avec propositions IA
ghcli sync          # Synchroniser avec le serveur
ghcli push          # Pousser vers GitHub
```
