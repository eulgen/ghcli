# Standards Techniques & Robustesse Shell (ship)

Ce document définit les règles d'architecture et de programmation en Bash pour `ship`. L'agent et les contributeurs doivent impérativement respecter ces normes lors de toute édition de code.

---

## 1. Directives de Base & Sécurité

1. **Prélude Obligatoire** :
   Chaque script exécutable doit commencer par :
   ```bash
   #!/usr/bin/env bash
   set -euo pipefail
   ```
   *Exception* : Les fichiers de bibliothèque sourcés (`lib/*.sh`) peuvent se passer de `set -euo pipefail` s'ils sont systématiquement exécutés dans un contexte sécurisé par l'appelant.

2. **Interdiction Formelle de `eval`** :
   - Ne jamais utiliser `eval` pour évaluer ou exécuter du code dynamique.
   - Utiliser des tableaux Bash (`array=("arg1" "arg2")`) et appeler la commande via `"${array[@]}"`.

3. **Quoting Strict et Systématique** :
   - Toujours quoter les variables pour éviter le *word splitting* et le *globbing* involontaire : `"$var"`, `"${array[@]}"`, `"$@"` (jamais `$*` ou `$@` sans quotes).
   - Utiliser `[[ ... ]]` pour les conditions au lieu de `[ ... ]`.

4. **Gestion des Fichiers Temporaires et Nettoyage (`trap`)** :
   - Tout fichier temporaire créé (`mktemp`) ou processus lancé en sous-marin doit être nettoyé via un `trap` :
   ```bash
   tmp_file="$(mktemp)"
   trap 'rm -f "$tmp_file"' EXIT INT TERM
   ```

---

## 2. Portabilité & Écosystème Multi-OS

1. **Compatibilité Bash** :
   - Le code doit s'exécuter correctement sur **Bash 4.0+** (Linux standard, WSL, Git Bash).
   - Pour assurer la compatibilité **macOS** (qui est en Bash 3.2 par défaut si Homebrew Bash n'est pas installé), éviter les tableaux associatifs globaux (`declare -A`) dans les modules critiques de démarrage, ou tester leur disponibilité.
2. **Gestion des Retours Chariot (CRLF)** :
   - Tous les fichiers `.sh` doivent impérativement être enregistrés avec des fins de ligne **LF**.
   - Nettoyer les sorties d'outils Windows (`tr -d '\r'`) avant parsing.
3. **Chemins et Résolution de Binaire** :
   - Toujours calculer le répertoire racine du projet de manière dynamique :
   ```bash
   GHCLI_ROOT="${GHCLI_ROOT:-$(cd -P "$(dirname "${BASH_SOURCE[0]}")/.." >/dev/null 2>&1 && pwd)}"
   ```

---

## 3. Gestion des Erreurs et Contrats d'Exécution

1. **Séparation des Flux (stdout vs stderr)** :
   - Les données utiles (retours de fonctions, valeurs calculées) vont sur `stdout` (`echo "$result"`).
   - Les messages de log, alertes et erreurs doivent être envoyés sur `stderr` (`>&2 echo "..."` ou via `ui_error`).
2. **Codes de Sortie Déterministes** :
   - `0` : Succès total de l'opération.
   - `1` : Erreur fonctionnelle ou validation échouée.
   - `2` : Erreur de syntaxe ou arguments de commande invalides.
3. **Validation Préalable (`shellcheck`)** :
   - Tout script ajouté ou modifié doit passer sans erreur ni avertissement critique sous `shellcheck`.
