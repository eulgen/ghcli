---
name: cli-ux-design-system
description: >-
  Use this skill when designing, styling, or refactoring the visual presentation of ghcli, including ANSI/TrueColor palettes, rounded box-drawing, formatted tables, badges, and terminal theme consistency.
---

# CLI UX & Design System (ghcli)

Ce skill formalise la charte visuelle et les tokens de design utilisés dans l'ensemble des modules d'affichage de `ghcli` ([ui.sh](file:///home/eulgen/Documents/Projects/ghcli/lib/ui.sh), [cmd_status.sh](file:///home/eulgen/Documents/Projects/ghcli/commands/cmd_status.sh), etc.).

---

## 1. Tokens de Couleurs

| Rôle | Code ANSI | Teinte | Usage |
| :--- | :--- | :--- | :--- |
| **Brand Primary** | `\033[38;5;39m` | Cyan électrique | Titres principaux, logo, prompt |
| **Brand Secondary** | `\033[38;5;141m`| Lavande / Violet | IA, suggestions intelligentes |
| **Success** | `\033[38;5;42m`  | Vert menthe | Commit validé, push réussi |
| **Warning** | `\033[38;5;214m` | Ambre chaud | Branche protégée, remote en avance |
| **Danger** | `\033[38;5;196m`  | Rouge rubis | Échec de push, erreur réseau |
| **Muted Text** | `\033[38;5;244m` | Gris moyen | Hashes de commits, dates, hints |
| **Surface Dark** | `\033[48;5;236m`| Gris anthracite | Fond de surlignage de sélection |

---

## 2. Boîtes et Cadres Arrondis (*Rounded Box-Drawing*)

Utiliser les caractères Unicode UTF-8 pour créer des cartes et des encarts clairs :

```bash
ui_card() {
    local title="$1"
    local content="$2"
    local width=60

    echo -e "\033[38;5;39m╭─ ${title} $(printf '─%.0s' $(seq 1 $((width - ${#title} - 5))))╮\033[0m"
    while IFS= read -r line; do
        printf "\033[38;5;39m│\033[0m %-$((width - 4))s \033[38;5;39m│\033[0m\n" "$line"
    done <<< "$content"
    echo -e "\033[38;5;39m╰$(printf '─%.0s' $(seq 1 $((width - 2))))╯\033[0m"
}
```

---

## 3. Formatage Tabulaire Aligné

Pour `ghcli status` et les listes de branches, ne jamais afficher de colonnes décalées :

```bash
# Exemple de ligne alignée pour un commit :
printf "  \033[38;5;39m%s\033[0m  \033[1m%-45s\033[0m  \033[38;5;244m(%s)\033[0m\n" \
    "$commit_hash" "$commit_subject" "$commit_rel_date"
```

---

## 4. Règle de Dégradation Agréable (*Graceful Degradation*)

Toujours vérifier si le terminal supporte l'UTF-8 avant d'émettre des caractères étendus :
```bash
if [[ "${LANG:-}" =~ UTF-8|utf-8 ]] && [[ "${TERM:-}" != "dumb" ]]; then
    ICON_CHECK="✔"
    ICON_CROSS="✖"
    ICON_ARROW="➜"
    BORDER_TL="╭"
    BORDER_TR="╮"
    BORDER_BL="╰"
    BORDER_BR="╯"
else
    ICON_CHECK="[OK]"
    ICON_CROSS="[ERR]"
    ICON_ARROW=">"
    BORDER_TL="+"
    BORDER_TR="+"
    BORDER_BL="+"
    BORDER_BR="+"
fi
```
