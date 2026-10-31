---
name: git-plumbing-optimizer
description: >-
  Use this skill when optimizing or writing Git queries in ghcli using low-level plumbing commands (porcelain=v2, rev-parse, diff-index, merge-base) for maximum execution speed, deterministic outputs, and locale independence.
---

# Git Plumbing & Performance Optimizer (ghcli)

Ce skill recense les commandes Git de bas niveau (*plumbing*) à privilégier au lieu des commandes utilisateur (*porcelain*) dans [lib/git_utils.sh](file:///home/eulgen/Documents/Projects/ghcli/lib/git_utils.sh).

---

## 1. Pourquoi Privilégier le Plumbing ?

1. **Indépendance vis-à-vis de la langue (`LC_ALL=C`)** :
   Les commandes de haut niveau (`git status`, `git branch`) changent de texte selon la locale de l'OS de l'utilisateur (français, anglais, etc.).
2. **Performance x3 à x5** :
   Les commandes de plomberie évitent le formatage et les calculs cosmétiques superflus.
3. **Stabilité des contrats d'API** :
   Le format machine est garanti stable à travers toutes les versions de Git.

---

## 2. Équivalences & Recettes Clés

| Opération | ❌ Porcelain (Déconseillé) | ✔️ Plumbing (Recommandé) |
| :--- | :--- | :--- |
| **Branche courante** | `git branch \| grep '*'` | `git symbolic-ref --short HEAD 2>/dev/null \|\| git rev-parse --short HEAD` |
| **Dépôt valide ?** | `git status >/dev/null` | `git rev-parse --is-inside-work-tree >/dev/null 2>&1` |
| **Changements indexés ?** | `git status \| grep -i "changes to be committed"` | `! git diff-index --quiet --cached HEAD -- 2>/dev/null` |
| **Changements non-indexés ?** | `git status \| grep -i "changes not staged"` | `! git diff-files --quiet -- 2>/dev/null` |
| **Fichiers non suivis ?** | `git status --short \| grep '??'` | `[[ -n "$(git ls-files --others --exclude-standard)" ]]` |
| **Retard par rapport au remote** | `git status \| grep "behind"` | `git rev-list --count HEAD..@{u} 2>/dev/null \|\| echo "0"` |
| **Avance sur le remote** | `git status \| grep "ahead"` | `git rev-list --count @{u}..HEAD 2>/dev/null \|\| echo "0"` |
| **Branche upstream configurée ?** | `git status` | `git rev-parse --abbrev-ref --symbolic-full-name @{u} >/dev/null 2>&1` |

---

## 3. Parsing Fiable de l'État : `git status --porcelain=v2`

Pour parser les fichiers modifiés et leurs statuts de manière infaillible :

```bash
git_parse_status_v2() {
    # Format porcelain v2 :
    # 1 <XY> <sub> <mH> <mI> <mW> <hH> <hI> <path>
    # ? <path> (non-suivi)
    git status --porcelain=v2 | while IFS= read -r line; do
        local type="${line:0:1}"
        case "$type" in
            1) # Fichier suivi modifié
                local xy="${line:2:2}"
                local path="${line:113}"
                echo "MODIFIED|$xy|$path"
                ;;
            \?) # Fichier untracked
                local path="${line:2}"
                echo "UNTRACKED|??|$path"
                ;;
        esac
    done
}
```
