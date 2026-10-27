# ship — Code. Commit. Ship with confidence.

`ship` est un assistant CLI moderne, rapide et modulaire conçu pour accélérer, sécuriser et automatiser vos opérations Git et GitHub quotidiennes sous **Linux**, **macOS** et **Windows**.

---

## 🚀 Fonctionnalités principales

* **`ship global`** : Installation permanente et universelle dans votre `PATH` (avec alias de transition `ghcli`).
* **`ship init`** : Initialisation du projet et démarrage du journal de session (`.ship_changes.log`).
* **`ship status`** : Tableau de bord visuel instantané (branche, avance/retard remote, dernier commit, état de l'arbre).
* **`ship commit`** : Sélection interactive, 3 propositions générées par IA (Google Antigravity via `agy`, Gemini, OpenAI, Groq, Ollama...) avec 5 retries, fallback local Conventional Commits et vidage automatique du journal.
* **`ship push`** : Détection et liaison d'upstream (`-u`), protection contre les push accidentels sur branches sensibles (`main`, `master`, `production`).
* **`ship sync`** *(ou `pull`)* : Smart pull avec auto-stash, rebase et restauration sans conflit.
* **`ship undo`** : Annulation sécurisée du dernier commit sans perdre aucune ligne (`reset --soft`).
* **`ship branch`** : Sélecteur et création interactive de branches Git.
* **`ship pr`** : Création immédiate de Pull Request via GitHub CLI (`gh`) ou lien navigateur direct.
* **`ship clean`** : Suppression automatique des branches locales déjà fusionnées.
* **`ship watch`** : Surveillance continue en arrière-plan des modifications avec mise à jour en direct du journal.
* **`ship config`** : Gestion des réglages IA (fournisseur Google Antigravity/Gemini/OpenAI/Groq/Ollama/Custom, clé API, modèle).
* **`ship help [cmd]`** : Aide détaillée avec description des rôles et exemples concrets.

---

## 📦 Installation Multi-OS

### Linux & macOS
```bash
./install.sh
# ou après clonage manuel :
./bin/ship global
```

### Windows
* **Via Git Bash :**
  ```bash
  ./install.sh
  ```
* **Via PowerShell (pour CMD & PowerShell) :**
  ```powershell
  powershell -ExecutionPolicy Bypass -File .\install.ps1
  ```

---

## 🛠️ Cycle de travail type

```bash
# 1. Consulter l'aide globale ou l'aide d'une commande
ship help
ship help commit

# 2. Workflow au quotidien
ship status        # Voir l'état du dépôt
ship commit        # Stager et commiter avec suggestions IA
ship sync          # Récupérer les modifications distantes sans conflit
ship push          # Publier en toute sécurité
ship pr            # Ouvrir la Pull Request sur GitHub
```

> **Note de compatibilité :** Pour faciliter la transition, la commande `ghcli` reste reconnue et redirige automatiquement vers `ship`.
