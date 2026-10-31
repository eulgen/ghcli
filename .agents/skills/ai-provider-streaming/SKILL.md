---
name: ai-provider-streaming
description: >-
  Use this skill when modifying, optimizing, or debugging AI commit message generation in ghcli, including prompt engineering, diff token management, LLM provider routing (Antigravity/agy, Gemini, OpenAI, Groq, Ollama), and local fallback heuristics.
---

# AI Provider Orchestration & Streaming (ghcli)

Ce skill détaille les bonnes pratiques pour l'intégration de modèles d'IA dans un outil CLI en Bash, notamment au sein de [lib/ai_client.sh](file:///home/eulgen/Documents/Projects/ghcli/lib/ai_client.sh).

---

## 1. Gestion des Diffs Volumineux (Budget de Tokens)

Un piège fréquent est d'envoyer un `git diff` de plusieurs milliers de lignes qui sature le contexte ou ralentit la réponse :

```bash
# Troncature intelligente du diff pour l'IA
git_get_optimized_diff() {
    local max_lines=400
    local raw_diff
    raw_diff="$(git diff --cached --stat)"
    echo "Summary of changes:"
    echo "$raw_diff"
    echo ""
    echo "Detailed patch (truncated to first $max_lines lines):"
    git diff --cached --unified=3 | head -n "$max_lines"
}
```

---

## 2. Prompt System pour Conventional Commits

Pour obtenir systématiquement 3 propositions précises sans bavardage du modèle :

```text
Tu es un expert Git. Génère exactement 3 propositions distinctes de messages de commit selon la spécification Conventional Commits (<type>(<scope>): <description>).
Règles strictes :
- Types autorisés : feat, fix, docs, style, refactor, perf, test, chore, build, ci.
- Maximum 72 caractères par ligne.
- Ne renvoie rien d'autre que les 3 propositions, une par ligne, sans numérotation ni markdown.
```

---

## 3. Parsing Robuste des Réponses HTTP / JSON en Pur Bash

Éviter les plantages si `jq` n'est pas installé sur le poste de l'utilisateur :

```bash
# Extraction de contenu JSON avec fallback sed/grep si jq est absent
extract_json_field() {
    local json="$1"
    local field="$2"
    if command -v jq >/dev/null 2>&1; then
        echo "$json" | jq -r "$field" 2>/dev/null || echo ""
    else
        # Extraction regex minimale
        echo "$json" | grep -o "\"${field}\"[[:space:]]*:[[:space:]]*\"[^\"]*\"" | head -n 1 | sed -E "s/\"${field}\"[[:space:]]*:[[:space:]]*\"([^\"]*)\"/\1/"
    fi
}
```
