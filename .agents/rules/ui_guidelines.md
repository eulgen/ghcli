# Charte Graphique & Standards Visuels CLI (ship)

Ce document définit les règles visuelles et ergonomiques applicables à l'ensemble des scripts et commandes de `ship`. L'agent et les contributeurs doivent respecter ces directives à chaque modification d'affichage terminal.

---

## 1. Principes Fondamentaux de Design Terminal

1. **Hiérarchie Visuelle Claire** :
   - Tout flux commence par un en-tête épuré (`ui_title` ou `ui_header`).
   - L'information contextuelle (branche, remote, statut) est affichée avec une indentation de 2 espaces.
   - Les actions majeures se concluent par un message de statut explicite (`ui_success`, `ui_info`, `ui_warn`, `ui_error`).

2. **Palette Harmonieuse (Couleurs Sémantiques)** :
   - **Titre / Accent** : Cyan clair (`\033[1;36m`) ou Bleu néon (`\033[38;5;39m`).
   - **Succès** : Vert émeraude (`\033[1;32m` ou `\033[38;5;42m`).
   - **Avertissement** : Jaune doré / Ambre (`\033[1;33m` ou `\033[38;5;214m`).
   - **Erreur** : Rouge corail (`\033[1;31m` ou `\033[38;5;196m`).
   - **Détails / Métadonnées** : Gris atténué (`\033[0;90m` ou `\033[38;5;244m`).
   - **Mise en valeur** : Gras (`\033[1m`).

3. **Box-Drawing & Cadres Modernes** :
   - Préférer les bordures arrondies (`╭`, `╮`, `╰`, `╯`, `─`, `│`) aux caractères ASCII bruts (`+`, `-`, `|`).
   - Conserver un fallback ASCII propre automatique si `TERM` ou l'encodage ne supporte pas l'UTF-8.

---

## 2. Détection d'Environnement et Rendu Dégradé

1. **Support `NO_COLOR` (Standard international)** :
   - Si la variable d'environnement `NO_COLOR` est définie et non vide, désactiver immédiatement tous les codes d'échappement ANSI.
2. **Terminaux Non-Interactifs / Pipes CI/CD** :
   - Tester l'interactivité avec `[ -t 1 ]`.
   - Si la sortie standard est redirigée vers un pipe ou un fichier, désactiver les spinners, les animations de curseur et les séquences de réécriture de ligne (`\r\033[K`).
3. **Consoles Windows (cmd.exe / PowerShell ancien)** :
   - Détecter les terminaux restreints et substituer les glyphes Unicode complexes :
     - `✔` -> `[OK]`
     - `✖` -> `[ERR]`
     - `●` -> `*`
     - `➜` -> `>`

---

## 3. Composants Visuels Standards

### 3.1 Badges et Statuts
```text
  [OK]   Votre branche est à jour avec origin/main.
  [INFO] Synchronisation en cours...
  [WARN] Attention : Vous êtes sur une branche protégée.
  [ERR]  Impossible de contacter le serveur distant.
```

### 3.2 Listes de Sélection Interactive
- Afficher un curseur dynamique (`➜`) sur l'élément en cours de sélection.
- Mettre en surbrillance l'élément actif en inversé ou cyan gras.
- Afficher un rappel clair des touches : `(Utilisez ↑/↓ pour naviguer, Espace pour cocher, Entrée pour valider)`.

### 3.3 Spinners & Rétroaction Immédiate
- Toute opération réseau ou IA estimée à plus de 300 ms doit afficher un spinner non-bloquant (`⠋ ⠙ ⠹ ⠸ ⠼ ⠴ ⠦ ⠧ ⠇ ⠏`).
- Le curseur terminal doit être masqué au démarrage (`\033[?25l`) et systématiquement réaffiché à l'arrêt ou sur interruption (`\033[?25h`).
