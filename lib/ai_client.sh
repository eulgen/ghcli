#!/usr/bin/env bash
# ==============================================================================
# lib/ai_client.sh - Client API multi-fournisseurs (Antigravity, Gemini, OpenAI, Groq, Ollama, etc.)
# Responsabilité : Appels API IA / CLI agy, 5 tentatives de retry, bascule vers fallback.
# ==============================================================================

SHIP_ROOT="${SHIP_ROOT:-${GHCLI_ROOT:-$(cd -P "$(dirname "${BASH_SOURCE[0]}")/.." >/dev/null 2>&1 && pwd)}}"
# shellcheck source=lib/config.sh
source "${SHIP_ROOT}/lib/config.sh"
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

ai_build_payload() {
    local model="$1"
    local prompt="$2"
    local diff="$3"

    if command -v jq >/dev/null 2>&1; then
        jq -n \
            --arg model "$model" \
            --arg prompt "$prompt" \
            --arg diff "$diff" \
            '{
                model: $model,
                messages: [
                    {role: "system", content: "Tu es un assistant expert Git."},
                    {role: "user", content: ($prompt + "\n\nDiff:\n" + $diff)}
                ],
                temperature: 0.7
            }' 2>/dev/null
    elif command -v python3 >/dev/null 2>&1; then
        python3 -c '
import sys, json
model, prompt, diff = sys.argv[1], sys.argv[2], sys.argv[3]
content = f"{prompt}\n\nDiff:\n{diff}"
payload = {
    "model": model,
    "messages": [
        {"role": "system", "content": "Tu es un assistant expert Git."},
        {"role": "user", "content": content}
    ],
    "temperature": 0.7
}
print(json.dumps(payload))
' "$model" "$prompt" "$diff" 2>/dev/null
    else
        local escaped_diff
        escaped_diff=$(echo "$diff" | sed -e 's/\\/\\\\/g' -e 's/"/\\"/g' | tr '\n' ' ')
        printf '{"model": "%s", "messages": [{"role": "system", "content": "Tu es un assistant expert Git."}, {"role": "user", "content": "%s\\n\\nDiff:\\n%s"}], "temperature": 0.7}\n' \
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

    local prompt="Génère exactement 3 messages de commit Git clairs et concis suivant le format Conventional Commits basés sur ce diff. Renvoie UNIQUEMENT les 3 messages, un par ligne, sans puces ni numéros ni explications."
    local payload
    payload="$(ai_build_payload "$model" "$prompt" "${diff_content:0:4000}")"

    local auth_header=()
    if [[ -n "$api_key" ]]; then
        auth_header=(-H "Authorization: Bearer ${api_key}")
    fi

    curl -s -S --max-time 12 -X POST "$endpoint" \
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
    if command -v timeout &>/dev/null; then
        output=$(timeout 25 "$agy_bin" --model "$model" -p "$prompt" 2>/dev/null || true)
    else
        output=$("$agy_bin" --model "$model" -p "$prompt" 2>/dev/null || true)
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

        ui_info "Interrogation de Google Antigravity (${model}) pour générer 3 propositions..."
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
            ui_success "3 propositions générées par Google Antigravity :"
            printf "%s\n" "${cleaned_proposals[0]}" "${cleaned_proposals[1]}" "${cleaned_proposals[2]}"
            return 0
        elif [[ ${#cleaned_proposals[@]} -gt 0 ]]; then
            ui_success "${#cleaned_proposals[@]} proposition(s) générée(s) par Google Antigravity :"
            printf "%s\n" "${cleaned_proposals[@]}"
            return 0
        else
            ui_warn "Impossible d'obtenir une réponse d'Antigravity (vérifiez la connexion réseau)."
            ui_info "Bascule automatique sur le moteur local par règles/modèles."
            template_generate_proposals
            return 0
        fi
    fi

    if [[ -z "$api_key" && "$provider" != "ollama" ]]; then
        ui_info "Aucune clé d'API configurée pour le fournisseur '${provider}'. Utilisation du moteur de templates local."
        template_generate_proposals
        return 0
    fi

    ui_info "Interrogation de l'IA (${provider} / ${model}) pour générer 3 propositions..."

    local attempt=1
    local success=0
    local raw_output=""
    local cleaned_lines=()
    local last_error=""

    while [[ $attempt -le $AI_MAX_RETRIES ]]; do
        ui_info "Tentative ${attempt}/${AI_MAX_RETRIES} auprès de l'API (${provider})..."
        local response
        response="$(ai_call_api_once "$api_key" "$diff_text" || true)"

        if [[ -n "$response" ]] && ! echo "$response" | grep -q '"error":'; then
            raw_output="$(ai_parse_choices "$response")"
            if [[ -n "$raw_output" ]]; then
                mapfile -t cleaned_lines < <(echo "$raw_output" | sed '/^[[:space:]]*$/d' | head -n 3)
                if [[ ${#cleaned_lines[@]} -ge 3 ]]; then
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
        ui_success "3 propositions générées par l'IA :"
        printf "%s\n" "${cleaned_lines[@]}"
    else
        ui_warn "Impossible d'obtenir une réponse valide de l'IA après ${AI_MAX_RETRIES} requêtes."
        if [[ -n "$last_error" ]]; then
            ui_warn "Raison signalée par l'API : ${last_error}"
        fi
        ui_info "Bascule automatique sur le moteur local par règles/modèles."
        template_generate_proposals
    fi
}
