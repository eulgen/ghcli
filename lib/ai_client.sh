#!/usr/bin/env bash
# ==============================================================================
# lib/ai_client.sh - Client API multi-fournisseurs (Antigravity, Gemini, OpenAI, Groq, Ollama, etc.)
# Responsabilité : Appels API IA / CLI agy, 5 tentatives de retry, bascule vers fallback.
# ==============================================================================

SHIP_ROOT="${SHIP_ROOT:-${GHCLI_ROOT:-$(cd -P "$(dirname "${BASH_SOURCE[0]}")/.." >/dev/null 2>&1 && pwd)}}"
# shellcheck source=lib/config.sh
source "${SHIP_ROOT}/lib/config.sh"
# shellcheck source=lib/ui.sh
source "${SHIP_ROOT}/lib/ui.sh"
# shellcheck source=lib/template.sh
source "${SHIP_ROOT}/lib/template.sh"

AI_MAX_RETRIES=5

ai_get_provider_defaults() {
    local provider="$1"
    local endpoint=""
    local default_model=""
    case "$provider" in
        antigravity)
            endpoint="cli://agy"
            default_model="gemini-3.8-flash-high"
            ;;
        gemini)
            endpoint="https://generativelanguage.googleapis.com/v1beta/openai/chat/completions"
            default_model="gemini-2.0-flash"
            ;;
        openai)
            endpoint="https://api.openai.com/v1/chat/completions"
            default_model="gpt-4o-mini"
            ;;
        groq)
            endpoint="https://api.groq.com/openai/v1/chat/completions"
            default_model="llama-3.3-70b-versatile"
            ;;
        deepseek)
            endpoint="https://api.deepseek.com/chat/completions"
            default_model="deepseek-chat"
            ;;
        mistral)
            endpoint="https://api.mistral.ai/v1/chat/completions"
            default_model="mistral-small-latest"
            ;;
        ollama)
            endpoint="http://localhost:11434/v1/chat/completions"
            default_model="llama3.2"
            ;;
        custom|*)
            endpoint="https://api.openai.com/v1/chat/completions"
            default_model="gpt-4o-mini"
            ;;
    esac
    echo "${endpoint}|${default_model}"
}

ai_get_provider() {
    local provider="${AI_PROVIDER:-}"
    if [[ -z "$provider" ]]; then
        provider="$(config_get "AI_PROVIDER")"
    fi
    if [[ -z "$provider" ]]; then
        local old_key
        old_key="$(config_get "OPENAI_API_KEY")"
        if command -v agy &>/dev/null || [[ -x "${HOME}/.local/bin/agy" ]]; then
            provider="antigravity"
        elif [[ -n "${GEMINI_API_KEY:-}" ]]; then
            provider="gemini"
        elif [[ -n "${OPENAI_API_KEY:-}" || -n "$old_key" ]]; then
            provider="openai"
        else
            provider="antigravity"
        fi
    fi
    echo "$provider"
}

ai_get_api_key() {
    local provider
    provider="$(ai_get_provider)"
    local key="${AI_API_KEY:-}"

    if [[ -z "$key" ]]; then
        if [[ "$provider" == "gemini" && -n "${GEMINI_API_KEY:-}" ]]; then
            key="$GEMINI_API_KEY"
        elif [[ "$provider" == "openai" && -n "${OPENAI_API_KEY:-}" ]]; then
            key="$OPENAI_API_KEY"
        else
            key="${OPENAI_API_KEY:-${GEMINI_API_KEY:-}}"
        fi
    fi

    if [[ -z "$key" ]]; then
        key="$(config_get "AI_API_KEY")"
    fi
    if [[ -z "$key" ]]; then
        key="$(config_get "OPENAI_API_KEY")"
    fi
    echo "$key"
}

ai_get_model() {
    local model="${AI_MODEL:-${OPENAI_MODEL:-}}"
    if [[ -z "$model" ]]; then
        model="$(config_get "AI_MODEL")"
    fi
    if [[ -z "$model" ]]; then
        model="$(config_get "OPENAI_MODEL")"
    fi
    if [[ -z "$model" ]]; then
        local provider
        provider="$(ai_get_provider)"
        local defaults
        defaults="$(ai_get_provider_defaults "$provider")"
        model="${defaults#*|}"
    fi
    echo "$model"
}

ai_get_endpoint() {
    local provider
    provider="$(ai_get_provider)"
    if [[ "$provider" == "antigravity" ]]; then
        echo "cli://agy"
        return 0
    fi

    local endpoint="${AI_ENDPOINT:-${OPENAI_BASE_URL:-}}"
    if [[ -z "$endpoint" ]]; then
        endpoint="$(config_get "AI_ENDPOINT")"
    fi

    if [[ -n "$endpoint" ]]; then
        if [[ "$endpoint" =~ /chat/completions$ ]]; then
            echo "$endpoint"
        else
            echo "${endpoint%/}/chat/completions"
        fi
        return 0
    fi

    local defaults
    defaults="$(ai_get_provider_defaults "$provider")"
    echo "${defaults%|*}"
}

ai_get_timeout() {
    local timeout_val="${AI_TIMEOUT:-}"
    if [[ -z "$timeout_val" ]]; then
        timeout_val="$(config_get "AI_TIMEOUT")"
    fi
    # Valeur par défaut : 90 secondes (1 min 30 s)
    if [[ -z "$timeout_val" || ! "$timeout_val" =~ ^[0-9]+$ || "$timeout_val" -le 0 ]]; then
        timeout_val=90
    fi
    echo "$timeout_val"
}

ai_build_payload() {
    local model="$1"
    local prompt="$2"
    local diff="$3"

    local system_prompt="Tu es un assistant expert Git. Tu génères des messages de commit concis et pertinents suivant scrupuleusement la convention Conventional Commits (ex: feat(scope): ..., fix(scope): ..., chore: ..., style: ...).
Règles strictes :
- Renvoie UNIQUEMENT les propositions de messages de commit, exactement un message par ligne.
- N'inclus JAMAIS de blocs de code markdown (pas de balises avec backticks triple).
- N'inclus JAMAIS de balises de réflexion comme <think>.
- Aucun numéro (pas de 1., 2.), aucune puce, aucun tiret devant le message.
- Aucun commentaire, explication ou texte d'introduction/conclusion."

    if command -v jq >/dev/null 2>&1; then
        jq -n \
            --arg model "$model" \
            --arg sys "$system_prompt" \
            --arg prompt "$prompt" \
            --arg diff "$diff" \
            '{
                model: $model,
                messages: [
                    {role: "system", content: $sys},
                    {role: "user", content: ($prompt + "\n\nDiff Git :\n" + $diff)}
                ],
                max_tokens: 120,
                temperature: 0.3
            }' 2>/dev/null
    elif command -v python3 >/dev/null 2>&1; then
        python3 -c '
import sys, json
model, sys_prompt, prompt, diff = sys.argv[1], sys.argv[2], sys.argv[3], sys.argv[4]
content = f"{prompt}\n\nDiff Git :\n{diff}"
payload = {
    "model": model,
    "messages": [
        {"role": "system", "content": sys_prompt},
        {"role": "user", "content": content}
    ],
    "max_tokens": 120,
    "temperature": 0.3
}
print(json.dumps(payload))
' "$model" "$system_prompt" "$prompt" "$diff" 2>/dev/null
    else
        local escaped_diff
        escaped_diff=$(echo "$diff" | sed -e 's/\\/\\\\/g' -e 's/"/\\"/g' | tr '\n' ' ')
        printf '{"model": "%s", "messages": [{"role": "system", "content": "Assistant Git"}, {"role": "user", "content": "%s\\n\\nDiff:\\n%s"}], "temperature": 0.3}\n' \
            "$model" "$prompt" "$escaped_diff"
    fi
}

ai_call_api_once() {
    local api_key="$1"
    local diff_content="$2"
    local model
    model="$(ai_get_model)"
    local endpoint
    endpoint="$(ai_get_endpoint)"
    local provider
    provider="$(ai_get_provider)"

    local timeout=15
    if [[ "$provider" == "ollama" ]]; then
        if [[ "$model" =~ (8b|7b|13b|14b|32b|70b) ]]; then
            timeout=120
        else
            timeout=45
        fi
    fi

    local prompt="Analyse ce diff Git et génère exactement 3 propositions de messages de commit au format Conventional Commits. Renvoie 3 lignes, sans markdown, sans puces ni numéros."
    local payload
    payload="$(ai_build_payload "$model" "$prompt" "${diff_content:0:4000}")"

    local auth_header=()
    if [[ -n "$api_key" ]]; then
        auth_header=(-H "Authorization: Bearer ${api_key}")
    fi

    curl -s -S --max-time "$timeout" -X POST "$endpoint" \
        -H "Content-Type: application/json" \
        "${auth_header[@]}" \
        -d "$payload" 2>/dev/null
}

ai_parse_choices() {
    local response="$1"
    local content=""
    if command -v jq >/dev/null 2>&1; then
        content=$(echo "$response" | jq -r '.choices[0].message.content // empty' 2>/dev/null || true)
    elif command -v python3 >/dev/null 2>&1; then
        content=$(echo "$response" | python3 -c 'import sys, json; data=json.load(sys.stdin); print(data["choices"][0]["message"]["content"])' 2>/dev/null || true)
    fi

    if [[ -z "$content" ]]; then
        content=$(echo "$response" | grep -o '"content": *"[^"]*"' | head -n 1 | sed 's/"content": *"//;s/"$//' | sed 's/\\n/\n/g')
    fi

    # Nettoyage des balises de réflexion <think>...</think> (courant sur modèles de raisonnement)
    content=$(echo "$content" | sed '/<think>/,/<\/think>/d')

    # Nettoyage des blocs de code markdown (ex: ```bash ... ```)
    content=$(echo "$content" | sed -E '/^[[:space:]]*```/d')

    # Nettoyage des numérotations et puces (ex: "1. feat: ...", "- feat: ...", "`feat: ...`")
    content=$(echo "$content" | sed -E 's/^[[:space:]]*[0-9]+[\.\)][[:space:]]*//; s/^[[:space:]]*[-*][[:space:]]*//; s/^`//; s/`$//; s/^[[:space:]]*//; s/[[:space:]]*$//')

    echo "$content"
}

ai_call_antigravity() {
    local diff_content="$1"
    local model="$2"

    local agy_bin="agy"
    if ! command -v "$agy_bin" &>/dev/null; then
        if [[ -x "${HOME}/.local/bin/agy" ]]; then
            agy_bin="${HOME}/.local/bin/agy"
        else
            return 1
        fi
    fi

    local prompt="Tu es un assistant expert Git. Analyse le diff Git suivant et génère exactement 3 propositions de messages de commit claires, concises et pertinentes selon la convention Conventional Commits (ex: feat(scope): ..., fix(scope): ..., chore: ...).

Diff Git :
${diff_content:0:4000}

Consignes strictes :
- Renvoie UNIQUEMENT les 3 messages de commit.
- Exactement un message par ligne (3 lignes au total).
- Aucun numéro (pas de 1., 2., 3.), aucune puce, aucun tiret devant le message.
- Aucun texte explicatif ni markdown."

    local output=""
    local timeout_sec
    timeout_sec="$(ai_get_timeout)"
    if command -v timeout &>/dev/null; then
        output=$(timeout "$timeout_sec" "$agy_bin" --disable-slash-commands --model "$model" -p "$prompt" 2>/dev/null | tr -d '\r' || true)
    else
        output=$("$agy_bin" --disable-slash-commands --model "$model" -p "$prompt" 2>/dev/null | tr -d '\r' || true)
    fi
    echo "$output"
}

ai_generate_commit_proposals() {
    local api_key
    api_key="$(ai_get_api_key)"
    local provider
    provider="$(ai_get_provider)"

    local diff_text
    diff_text="$(git_get_cached_diff)"
    if [[ -z "$diff_text" ]]; then
        template_generate_proposals
        return 0
    fi

    local model
    model="$(ai_get_model)"

    # Traitement dédié pour Google Antigravity (utilise agy local et abonnement sans clé API)
    if [[ "$provider" == "antigravity" ]]; then
        local agy_bin="agy"
        if ! command -v "$agy_bin" &>/dev/null && [[ ! -x "${HOME}/.local/bin/agy" ]]; then
            ui_warn "La commande 'agy' (Google Antigravity CLI) est introuvable."
            ui_info "Bascule automatique sur le moteur local par règles/modèles."
            template_generate_proposals
            return 0
        fi

        >&2 ui_info "Interrogation de Google Antigravity (${model}) pour générer 3 propositions..."
        local raw_agy
        raw_agy="$(ai_call_antigravity "$diff_text" "$model")"

        local cleaned_proposals=()
        if [[ -n "$raw_agy" ]]; then
            while IFS= read -r line; do
                local cleaned
                cleaned="$(echo "$line" | sed -E 's/^[[:space:]]*[0-9]+[\.\)][[:space:]]*//; s/^[[:space:]]*[-*][[:space:]]*//; s/^`//; s/`$//; s/^[[:space:]]*//; s/[[:space:]]*$//')"
                if [[ -n "$cleaned" && ! "$cleaned" =~ ^(Voici|Here|Suggestions|Commit|Note:) ]]; then
                    cleaned_proposals+=("$cleaned")
                fi
            done <<< "$raw_agy"
        fi

        if [[ ${#cleaned_proposals[@]} -ge 3 ]]; then
            >&2 ui_success "3 propositions générées par Google Antigravity :"
            printf "%s\n" "${cleaned_proposals[0]}" "${cleaned_proposals[1]}" "${cleaned_proposals[2]}"
            return 0
        elif [[ ${#cleaned_proposals[@]} -gt 0 ]]; then
            >&2 ui_success "${#cleaned_proposals[@]} proposition(s) générée(s) par Google Antigravity :"
            printf "%s\n" "${cleaned_proposals[@]}"
            return 0
        else
            >&2 ui_warn "Impossible d'obtenir une réponse d'Antigravity (vérifiez la connexion réseau)."
            >&2 ui_info "Bascule automatique sur le moteur local par règles/modèles."
            template_generate_proposals
            return 0
        fi
    fi

    if [[ -z "$api_key" && "$provider" != "ollama" ]]; then
        >&2 ui_info "Aucune clé d'API configurée pour le fournisseur '${provider}'. Utilisation du moteur de templates local."
        template_generate_proposals
        return 0
    fi

    >&2 ui_info "Interrogation de l'IA (${provider} / ${model}) pour générer 3 propositions..."

    local attempt=1
    local success=0
    local raw_output=""
    local cleaned_lines=()
    local last_error=""

    local max_retries="$AI_MAX_RETRIES"
    if [[ "$provider" == "ollama" ]]; then
        max_retries=2
    fi

    while [[ $attempt -le $max_retries ]]; do
        >&2 ui_info "Tentative ${attempt}/${max_retries} auprès de l'API (${provider})..."
        local response
        response="$(ai_call_api_once "$api_key" "$diff_text" || true)"

        if [[ -n "$response" ]] && ! echo "$response" | grep -q '"error":'; then
            raw_output="$(ai_parse_choices "$response")"
            if [[ -n "$raw_output" ]]; then
                mapfile -t cleaned_lines < <(echo "$raw_output" | sed '/^[[:space:]]*$/d')
                if [[ ${#cleaned_lines[@]} -gt 0 ]]; then
                    success=1
                    break
                fi
            fi
        else
            if [[ -n "$response" ]]; then
                last_error=$(echo "$response" | python3 -c 'import sys, json
try:
    err = json.load(sys.stdin).get("error", {})
    if isinstance(err, dict):
        print(err.get("message", json.dumps(err)))
    else:
        print(str(err))
except Exception:
    pass' 2>/dev/null || true)
            fi
        fi

        attempt=$((attempt + 1))
        sleep 1
    done

    if [[ $success -eq 1 ]]; then
        # Compléter si le modèle local a renvoyé moins de 3 lignes
        if [[ ${#cleaned_lines[@]} -lt 3 ]]; then
            local fallback_props=()
            mapfile -t fallback_props < <(template_generate_proposals 2>/dev/null || true)
            for fb in "${fallback_props[@]}"; do
                if [[ ${#cleaned_lines[@]} -ge 3 ]]; then
                    break
                fi
                if [[ -n "$fb" && "$fb" =~ ^[a-z]+(\([a-zA-Z0-9_-]+\))?: ]]; then
                    cleaned_lines+=("$fb")
                fi
            done
        fi

        >&2 ui_success "${#cleaned_lines[@]} proposition(s) générée(s) par l'IA :"
        printf "%s\n" "${cleaned_lines[@]:0:3}"
    else
        >&2 ui_warn "Impossible d'obtenir une réponse valide de l'IA après ${AI_MAX_RETRIES} requêtes."
        if [[ -n "$last_error" ]]; then
            >&2 ui_warn "Raison signalée par l'API : ${last_error}"
        fi
        >&2 ui_info "Bascule automatique sur le moteur local par règles/modèles."
        template_generate_proposals
    fi
}

# ------------------------------------------------------------------------------
# Moteur d'Inférence IA Générique (Antigravity CLI / OpenAI-compatible REST API)
# ------------------------------------------------------------------------------
# Usage : ai_generate_text <system_prompt> <user_prompt> [max_tokens: 800]
ai_generate_text() {
    local sys_prompt="$1"
    local user_prompt="$2"
    local max_tokens="${3:-800}"

    local provider
    provider="$(ai_get_provider)"
    local model
    model="$(ai_get_model)"

    # Mode Google Antigravity CLI (agy)
    if [[ "$provider" == "antigravity" ]]; then
        local agy_bin="agy"
        if ! command -v "$agy_bin" &>/dev/null && [[ -x "${HOME}/.local/bin/agy" ]]; then
            agy_bin="${HOME}/.local/bin/agy"
        fi

        if command -v "$agy_bin" &>/dev/null || [[ -x "$agy_bin" ]]; then
            local full_prompt="${sys_prompt}

Consigne utilisateur :
${user_prompt}"
            local res=""
            local timeout_sec
            timeout_sec="$(ai_get_timeout)"
            if command -v timeout &>/dev/null; then
                res="$(timeout "$timeout_sec" "$agy_bin" --disable-slash-commands --model "$model" -p "$full_prompt" 2>/dev/null | tr -d '\r' || true)"
            else
                res="$("$agy_bin" --disable-slash-commands --model "$model" -p "$full_prompt" 2>/dev/null | tr -d '\r' || true)"
            fi
            if [[ -n "$res" ]]; then
                echo "$res" | sed '/<think>/,/<\/think>/d'
                return 0
            fi
        fi
    fi

    # Mode API REST (OpenAI, Gemini, Groq, Mistral, DeepSeek, Ollama, Custom)
    local api_key
    api_key="$(ai_get_api_key)"
    local endpoint
    endpoint="$(ai_get_endpoint)"

    if [[ -z "$api_key" && "$provider" != "ollama" ]]; then
        return 1
    fi

    local payload
    if command -v jq >/dev/null 2>&1; then
        payload="$(jq -n \
            --arg m "$model" \
            --arg s "$sys_prompt" \
            --arg u "$user_prompt" \
            --argjson max "$max_tokens" \
            '{
                model: $m,
                messages: [
                    {role: "system", content: $s},
                    {role: "user", content: $u}
                ],
                max_tokens: $max,
                temperature: 0.4
            }')"
    elif command -v python3 >/dev/null 2>&1; then
        payload="$(python3 -c '
import sys, json
m, s, u, max_t = sys.argv[1], sys.argv[2], sys.argv[3], int(sys.argv[4])
print(json.dumps({
    "model": m,
    "messages": [
        {"role": "system", "content": s},
        {"role": "user", "content": u}
    ],
    "max_tokens": max_t,
    "temperature": 0.4
}))' "$model" "$sys_prompt" "$user_prompt" "$max_tokens" 2>/dev/null || true)"
    else
        return 1
    fi

    local auth_header=()
    if [[ -n "$api_key" ]]; then
        auth_header=(-H "Authorization: Bearer ${api_key}")
    fi

    local timeout=25
    [[ "$provider" == "ollama" ]] && timeout=60

    local resp
    resp="$(curl -s -S --max-time "$timeout" -X POST "$endpoint" \
        -H "Content-Type: application/json" \
        "${auth_header[@]}" \
        -d "$payload" 2>/dev/null || true)"

    local content=""
    if command -v jq >/dev/null 2>&1; then
        content=$(echo "$resp" | jq -r '.choices[0].message.content // empty' 2>/dev/null || true)
    elif command -v python3 >/dev/null 2>&1; then
        content=$(echo "$resp" | python3 -c 'import sys, json; data=json.load(sys.stdin); print(data["choices"][0]["message"]["content"])' 2>/dev/null || true)
    fi

    if [[ -n "$content" ]]; then
        echo "$content" | sed '/<think>/,/<\/think>/d'
        return 0
    fi

    return 1
}

# ------------------------------------------------------------------------------
# Générateur IA de Titre et Description de Pull Request
# ------------------------------------------------------------------------------
ai_generate_pr_description() {
    local branch="$1"
    local base_branch="$2"
    local commit_subjects="$3"
    local diff_text="$4"

    local sys_prompt="Tu es un ingénieur logiciel senior et reviewer Git expert. Ton rôle est de rédiger une Pull Request GitHub claire, rigoureuse et professionnelle, basée sur les commits et le diff fournis.
Règles strictes :
- N'inclus AUCUN émoji dans l'ensemble de la réponse (ni dans le titre, ni dans les sections).
- N'inclus AUCUN hash de commit (comme 'a1b2c3d'). Fais référence uniquement aux sujets et concepts techniques.
- Ligne 1 : Le titre de la PR, préfixé par une convention Conventional Commits sobre (ex: feat(auth): add OAuth2 provider support). Pas de formatage markdown sur cette première ligne.
- Ligne 2 : Vide.
- Ligne 3 et suivantes : Le corps de la Pull Request au format Markdown avec les sections :
  ## Contexte
  ## Changements apportés
  ## Références"

    local user_prompt="Branche source : ${branch}
Branche cible : ${base_branch}

Liste des modifications apportées :
${commit_subjects:0:1500}

Extrait du code modifié (diff) :
${diff_text:0:3000}"

    local output
    output="$(ai_generate_text "$sys_prompt" "$user_prompt" 1200 || true)"

    if [[ -z "$output" ]]; then
        # Fallback local propre sans hash ni emoji
        local first_subject
        first_subject="$(echo "$commit_subjects" | head -n 1)"
        [[ -z "$first_subject" ]] && first_subject="update branch ${branch}"

        local formatted_commits=""
        while IFS= read -r subj; do
            [[ -n "$subj" ]] && formatted_commits+="- ${subj}"$'\n'
        done <<< "$commit_subjects"

        cat <<EOF
${first_subject}

## Contexte
Pull Request initialisée via \`ship pr\`.

## Changements apportés
${formatted_commits}
## Références
- Branche : \`${branch}\`
EOF
        return 0
    fi

    echo "$output"
}

# ------------------------------------------------------------------------------
# Revue de Code IA Locale (ship review)
# ------------------------------------------------------------------------------
ai_review_diff() {
    local diff_text="$1"

    local sys_prompt="Tu es un Tech Lead exigeant et bienveillant. Analyse le diff Git suivant pour effectuer une revue de code avant commit ou merge.
Règles strictes :
- N'inclus AUCUN émoji. Adopte un ton technique, précis et sobre.
Structure ton retour avec ces rubriques Markdown :
### Sécurité et Risques (fuites d'identifiants, injections, régressions potentielles)
### Qualité et Performance (complexité, cas limites non gérés, dette technique)
### Suggestions d'amélioration et Tests
Si le code est irréprochable, confirme sobrement que les changements sont prêts pour validation."

    local user_prompt="Diff Git des modifications :
${diff_text:0:4500}"

    ai_generate_text "$sys_prompt" "$user_prompt" 1000
}

# ------------------------------------------------------------------------------
# Explication Pédagogique de Modifications (ship explain)
# ------------------------------------------------------------------------------
ai_explain_changes() {
    local context_info="$1"
    local diff_or_log="$2"

    local sys_prompt="Tu es un mentor développeur qui explique le code avec clarté, pédagogie et précision en français.
Explique ce que font ces modifications Git en 3 à 5 points clés faciles à comprendre, suivis de l'impact principal sur le projet."

    local user_prompt="Contexte : ${context_info}

Modifications :
${diff_or_log:0:4000}"

    ai_generate_text "$sys_prompt" "$user_prompt" 800
}

# ------------------------------------------------------------------------------
# Diagnostic d'Échec CI/CD (ship ci explain / fix)
# ------------------------------------------------------------------------------
ai_explain_ci_failure() {
    local workflow_name="$1"
    local error_log="$2"

    local sys_prompt="Tu es un expert DevOps et CI/CD GitHub Actions. Analyse les logs d'erreurs d'un workflow CI qui a échoué.
Donne :
1. **La cause exacte du plantage** (erreur de syntaxe, test unitaire défaillant, dépendance manquante, timeout, lint...).
2. **Le ou les fichiers concernés** avec la ligne si visible.
3. **La commande ou le correctif exact** à exécuter en local pour résoudre le problème."

    local user_prompt="Workflow concerné : ${workflow_name}

Extrait des logs d'erreurs :
${error_log:0:4000}"

    ai_generate_text "$sys_prompt" "$user_prompt" 900
}

# ------------------------------------------------------------------------------
# Générateur de Nom et Description de Repository GitHub
# ------------------------------------------------------------------------------
ai_generate_repo_metadata() {
    local project_files="$1"
    local sample_content="$2"

    local sys_prompt="Tu es un architecte logiciel expert. Analyse les fichiers d'un projet et suggère un nom de dépôt GitHub et une description professionnelle.
Règles strictes :
- N'inclus AUCUN émoji.
- Ligne 1 : Uniquement le nom du dépôt au format slug valide (ex: auth-service, dev-portal, image-resizer), en minuscules, tirets comme séparateurs. Pas d'espaces, pas de ponctuation superflue.
- Ligne 2 : Une description claire, professionnelle et concise d'une seule phrase (maximum 120 caractères)."

    local user_prompt="Fichiers du projet :
${project_files:0:1500}

Extrait du code ou readme :
${sample_content:0:2500}"

    ai_generate_text "$sys_prompt" "$user_prompt" 200
}

# ------------------------------------------------------------------------------
# Suggestion Intelligente de Tag Git & Message d'Annotation
# ------------------------------------------------------------------------------
ai_suggest_next_tags() {
    local last_tag="$1"
    local scheme="$2"
    local commits_log="$3"

    local sys_prompt="Tu es un ingénieur release manager senior et expert SemVer. Ton rôle est d'analyser les commits récents depuis le dernier tag et de recommander le prochain tag Git ainsi qu'une annotation concise.
Règles strictes :
- N'inclus AUCUN émoji.
- Ligne 1 : Le tag recommandé (ex: v1.3.0 ou 1.3.0 selon le schéma demandé).
- Ligne 2 : Une annotation concise d'une seule ligne résumant la release (max 80 caractères).
- Ligne 3 : Un tag alternatif (ex: version patch de secours ou pre-release candidate comme v1.3.0-rc.1)."

    local user_prompt="Dernier tag connu : ${last_tag:-aucun}
Schéma de tag du projet : ${scheme}

Commits réalisés depuis le dernier tag :
${commits_log:0:2000}"

    ai_generate_text "$sys_prompt" "$user_prompt" 250
}


