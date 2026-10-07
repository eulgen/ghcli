# ghcli - Assistant Intelligent Git & GitHub

`ghcli` est un outil CLI modulaire en Bash conçu pour accélérer et fiabiliser vos opérations Git quotidiennes (commits conventionnels assistés par IA, push intelligent avec auto-upstream, et suivi de session).

## 🚀 Fonctionnalités principales

* **Installation globale (`ghcli global`)** : Détection automatique de l'OS (Linux, macOS, Windows Git Bash) et ajout direct dans le `PATH`.
* **Initialisation de projet (`ghcli init`)** : Création d'un journal de suivi local (`.ghcli_changes.log`) automatiquement ignoré par Git.
* **Commit interactif & IA (`ghcli commit`)** :
  * Sélection interactive des fichiers à indexer (par numéros ou tous `[a]`).
  * Génération de 3 propositions de messages au format *Conventional Commits* via l'API OpenAI.
  * **Résilience** : 5 tentatives en cas d'erreur de l'API, avec basculement automatique sur un moteur local d'analyse sémantique.
  * Saisie manuelle personnalisée si souhaité.
  * Vidage et réinitialisation automatique du journal de modifications suite au commit.
* **Push intelligent (`ghcli push`)** :
  * Détection automatique de l'amont : configure `git push -u origin <branche>` si l'upstream n'existe pas.
  * Protection contre les pushs accidentels sur les branches protégées (`main`, `master`, `production`).
  * Avertissement si le serveur distant a des commits d'avance.
* **Configuration interactive (`ghcli config`)** :
  * `ghcli config ai` : Met à jour la clé API ou le modèle IA (`gpt-4o-mini`, `gpt-4o`, etc.).
  * `ghcli config show` : Visualise la configuration active.
  * `ghcli config unset-ai` : Supprime la clé et force le moteur de templates local.

## 📦 Installation rapide

```bash
# Rendre exécutable et installer globalement
./install.sh
```

## 🛠️ Utilisation quotidienne

```bash
# 1. Dans votre projet Git
ghcli init

# 2. Après vos modifications de code
ghcli commit

# 3. Pour publier sur le serveur distant
ghcli push
```
