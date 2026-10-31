#!/usr/bin/env bash
# ==============================================================================
# .agents/scripts/safety_guard.sh - Hook PreToolUse de sécurité Git
# Responsabilité : Détecter et soumettre à confirmation les commandes destructrices
# ==============================================================================

input="$(cat)"

# Extraction basique du CommandLine depuis le JSON
command_line="$(echo "$input" | grep -o '"CommandLine"[[:space:]]*:[[:space:]]*"[^"]*"' | sed -E 's/"CommandLine"[[:space:]]*:[[:space:]]*"([^"]*)"/\1/' || echo "")"

if [[ "$command_line" =~ (git[[:space:]]+push[[:space:]]+.*--force|git[[:space:]]+push[[:space:]]+.*-f[[:space:]]|git[[:space:]]+reset[[:space:]]+--hard) ]]; then
    cat <<EOF
{
  "decision": "force_ask",
  "reason": "Attention : La commande demandée comporte une opération destructrice ($command_line)."
}
EOF
    exit 0
fi

cat <<EOF
{
  "decision": "allow"
}
EOF
exit 0
