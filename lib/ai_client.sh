#!/usr/bin/env bash
# ==============================================================================
# lib/ai_client.sh - Client API OpenAI pour la génération de messages de commit
# Responsabilité : Appels API OpenAI, 5 tentatives de retry, bascule vers fallback.
# ==============================================================================

GHCLI_ROOT="${GHCLI_ROOT:-$(cd -P "$(dirname "${BASH_SOURCE[0]}")/.." >/dev/null 2>&1 && pwd)}"
# shellcheck source=lib/config.sh
source "${GHCLI_ROOT}/lib/config.sh"
# shellcheck source=lib/template.sh
source "${GHCLI_ROOT}/lib/template.sh"

AI_MAX_RETRIES=5
OPENAI_ENDPOINT="https://api.openai.com/v1/chat/completions"

ai_get_api_key() {
    local key="${OPENAI_API_KEY:-}"
    if [[ -z "$key" ]]; then
        key="$(config_get "OPENAI_API_KEY")"
    fi
    echo "$key"
}

ai_get_model() {
    local model="${OPENAI_MODEL:-}"
    if [[ -z "$model" ]]; then
        model="$(config_get "OPENAI_MODEL" "gpt-4o-mini")"
    fi
    echo "$model"
}

ai_build_payload() {
    local model="$1"
    local prompt="$2"
    local diff="$3"

    if command -v python3 >/dev/null 2>&1; then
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
        echo "{\"model\": \"${model}\", \"messages\": [{\"role\": \"system\", \"content\": \"Tu es un assistant expert Git.\"}, {\"role\": \"user\", \"content\": \"${prompt}\\\\n\\\\nDiff:\\\\n${escaped_diff}\"}], \"temperature\": 0.7}"
    fi
}

ai_call_api_once() {
    local api_key="$1"
    local diff_content="$2"
    local model
    model="$(ai_get_model)"

    local prompt="Génère exactement 3 messages de commit Git clairs et concis suivant le format Conventional Commits basés sur ce diff. Renvoie UNIQUEMENT les 3 messages, un par ligne, sans puces ni numéros ni explications."
    local payload
    payload="$(ai_build_payload "$model" "$prompt" "${diff_content:0:4000}")"

    curl -s -S --max-time 12 -X POST "$OPENAI_ENDPOINT" \
        -H "Content-Type: application/json" \
        -H "Authorization: Bearer ${api_key}" \
        -d "$payload" 2>/dev/null
}

ai_parse_choices() {
    local response="$1"
    local content=""
    if command -v python3 >/dev/null 2>&1; then
        content=$(echo "$response" | python3 -c 'import sys, json; data=json.load(sys.stdin); print(data["choices"][0]["message"]["content"])' 2>/dev/null || true)
    fi

    if [[ -z "$content" ]]; then
        content=$(echo "$response" | grep -o '"content": *"[^"]*"' | head -n 1 | sed 's/"content": *"//;s/"$//' | sed 's/\\n/\n/g')
    fi
    echo "$content"
}

ai_generate_commit_proposals() {
    local api_key
    api_key="$(ai_get_api_key)"

    if [[ -z "$api_key" ]]; then
        ui_info "Aucune clé OpenAI détectée. Utilisation du moteur de templates local."
        template_generate_proposals
        return 0
    fi

    local diff_text
    diff_text="$(git_get_cached_diff)"
    if [[ -z "$diff_text" ]]; then
        template_generate_proposals
        return 0
    fi

    local model
    model="$(ai_get_model)"
    ui_info "Interrogation de l'IA (${model}) pour générer 3 propositions..."

    local attempt=1
    local success=0
    local raw_output=""
    local cleaned_lines=()
    local last_error=""

    while [[ $attempt -le $AI_MAX_RETRIES ]]; do
        ui_info "Tentative ${attempt}/${AI_MAX_RETRIES} auprès de l'API OpenAI..."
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
                last_error=$(echo "$response" | python3 -c 'import sys, json; print(json.load(sys.stdin).get("error", {}).get("message", ""))' 2>/dev/null || true)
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
            ui_warn "Raison signalée par OpenAI : ${last_error}"
        fi
        ui_info "Bascule automatique sur le moteur local par règles/modèles."
        template_generate_proposals
    fi
}
