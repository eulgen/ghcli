# ghcli - Assistant Intelligent Git & GitHub

`ghcli` est un outil CLI complet et modulaire écrit en Bash pour accélérer, sécuriser et automatiser vos opérations Git et GitHub quotidiennes.

## 🚀 Fonctionnalités disponibles

* **`ghcli global`** : Installation automatique multi-OS (Linux, macOS, Windows Git Bash) dans le `PATH`.
* **`ghcli init`** : Initialisation du dépôt et du journal de session racine (`.ghcli_changes.log`).
* **`ghcli status`** : Tableau de bord visuel (branche, synchro remote ahead/behind, dernier commit, état de l'arbre).
* **`ghcli commit`** : Sélection interactive des fichiers, 3 suggestions de commit via OpenAI (avec 5 retries et basculement automatique sur le moteur local Conventional Commits), et réinitialisation automatique du journal de suivi.
* **`ghcli push`** : Détection automatique et liaison d'upstream (`-u`), protection des branches sensibles (`main`/`master`).
* **`ghcli sync`** *(ou `pull`)* : Smart pull avec sauvegarde temporaire (`stash`), pull avec rebase, puis restauration.
* **`ghcli undo`** : Annulation sécurisée du dernier commit sans perdre aucune ligne de travail (`reset --soft`).
* **`ghcli branch`** : Sélecteur et création interactive de branches locales.
* **`ghcli pr`** : Génération du lien de comparaison Pull Request GitHub ou création directe via GitHub CLI (`gh`).
* **`ghcli clean`** : Nettoyage et suppression automatique des branches locales déjà fusionnées.
* **`ghcli config`** : Configuration interactive de la clé OpenAI et du modèle (`ghcli config ai`).

## 📦 Installation rapide

```bash
./install.sh
```

## 🛠️ Utilisation quotidienne typique

```bash
# 1. Vérifier l'état global du dépôt
ghcli status

# 2. Enregistrer vos modifications avec suggestions IA
ghcli commit

# 3. Synchroniser la branche avec le serveur distant
ghcli sync

# 4. Publier vos commits (avec auto-upstream)
ghcli push
```
