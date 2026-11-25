# ship — Code. Commit. Ship with confidence.

`ship` est un assistant CLI moderne, rapide et modulaire conçu pour accélérer, sécuriser et démultiplier vos opérations **Git** et **GitHub** quotidiennes sous **Linux**, **macOS** et **Windows**.

---

## Fonctionnalités Principales & Super-Pouvoirs (v2.1.0)

### IA, Productivité & Documentation
* **`ship commit`** : Sélection interactive des fichiers, génération de 3 propositions de commit sémantiques par IA (Google Antigravity via `agy`, Gemini, OpenAI, Groq, Ollama...) avec 5 retries et fallback local Conventional Commits.
* **`ship review`** : Contrôle qualité et sécurité avant commit ou push. Détecte les fuites de clés/tokens, résidus de debug (`console.log`, `debugger`, `print`) et fournit une revue architecturale IA de votre diff.
* **`ship explain [ref]`** : Explication pédagogique et limpide en français de vos modifications locales ou d'un commit spécifique.
* **`ship standup [yesterday|week]`** *(alias: `ship recap`)* : Génère un compte-rendu de Daily Standup structuré en Markdown prêt à copier sur Slack ou Teams.
* **`ship doc [architecture|gitignore]`** : Analyse la structure de votre projet et génère des diagrammes **Mermaid** d'architecture valides ou configure automatiquement le `.gitignore` adapté aux technologies détectées.

### Intégration GitHub Directe & CI/CD
* **`ship repo [create]`** : Création d'un repository sur GitHub assistée par IA (suggestion intelligente du nom et de la description, ou saisie manuelle), choix de visibilité, configuration automatique de `origin` et proposition de premier push.
* **`ship pr [create|list|web]`** : Assistant complet de Pull Request. Analyse vos commits et votre diff, génère le titre et la description structurée en Markdown via l'IA, et crée la PR directement sur GitHub ou via le navigateur.
* **`ship issue [list|start|create]`** : Workflow de développement guidé par les tickets GitHub. Permet de choisir une issue et crée automatiquement la branche de travail normalisée (ex: `feat/42-mon-ticket`).
* **`ship ci [status|watch|explain]`** : Surveillance en direct des workflows GitHub Actions. En cas d'échec d'un build, `ship ci explain` analyse les logs d'erreurs avec l'IA et formule le diagnostic et la commande exacte de correction.
* **`ship release`** : Analyse automatique des commits SemVer, génération du `CHANGELOG.md`, création du tag Git et publication de la GitHub Release.
* **`ship tag [suggest|list|push|create|delete]`** : Reconnaissance automatique du schéma de versionnement, suggestion intelligente du prochain tag par IA avec annotation, listing interactif et synchronisation distante en un clic.

### Ergonomie Git, Worktrees & Enquêtes
* **`ship hotfix <nom>`** & **`ship worktree`** : Ouvre instantanément un espace de travail isolé dans un dossier temporaire pour corriger un bug sur `main` sans toucher à vos fichiers ou votre branche en cours. Permet aussi de tester une PR en local sans risque (`ship worktree try <pr>`).
* **`ship bisect <cmd_test>`** : Git bisect automatisé. Recherche le commit qui casse vos tests et l'IA vous explique la cause exacte du bug et le correctif à appliquer.
* **`ship stack [branch|sync]`** : Empilement de petites branches/PRs interdépendantes (Stacked PRs) et synchronisation en cascade (rebase automatique).
* **`ship switch [branche]`** : Commutation intelligente de branche avec auto-stash contextuel et restauration automatique à votre retour.
* **`ship resolve`** : Résolution assistée des conflits de fusion fichier par fichier (garder ours, theirs, éditeur ou fusion assistée par IA).
* **`ship rescue`** : Machine à remonter le temps Git basée sur le `reflog` pour restaurer un état passé sans risque (avec sauvegarde préalable automatique).
* **`ship doctor [--fix]`** *(alias: `ship audit`)* : Bilan de santé du dépôt (taille `.git`, gros fichiers binaires, intégrité, suppression automatique des branches mortes).
* **`ship status`** : Tableau de bord visuel instantané (branche, avance/retard remote, dernier commit, état de l'arbre et watcher).
* **`ship sync`** *(ou `pull`)* : Smart pull avec auto-stash, rebase et restauration sans conflit.
* **`ship push`** : Détection et liaison d'upstream (`-u`), protection contre les push accidentels sur branches sensibles (`main`, `master`).
* **`ship undo`** : Annulation sécurisée du dernier commit sans perdre aucune ligne (`reset --soft`).
* **`ship branch`** : Sélecteur et création interactive de branches Git.
* **`ship clean`** : Suppression automatique des branches locales déjà fusionnées.
* **`ship watch`** : Surveillance continue en arrière-plan des modifications avec mise à jour en direct du journal `.ship_changes.log`.
* **`ship config`** : Gestion des réglages IA (fournisseur Google Antigravity/Gemini/OpenAI/Groq/Ollama/Custom, clé API, modèle, timeout de réflexion configurable avec 90s par défaut).
* **`ship global`** : Installation permanente et universelle dans votre `PATH`.
* **`ship help [cmd]`** : Aide détaillée avec description des rôles et exemples concrets.

---

## Installation Multi-OS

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

## Cycle de travail type

```bash
# 1. Travailler sur une issue
ship issue start 42

# 2. Daily Standup matinal
ship standup

# 3. Traiter une urgence sans abandonner votre tâche en cours
ship hotfix fix-critical-auth

# 4. Enquêter sur une régression de test
ship bisect "npm test"

# 5. Contrôle qualité et commit assisté
ship review
ship commit

# 6. Vérifier la santé du dépôt et nettoyer
ship doctor --fix
```
