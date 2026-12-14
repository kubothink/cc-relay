#!/usr/bin/env bash
set -euo pipefail

INPUT=$(cat)
PROMPT=$(echo "$INPUT" | jq -r '.prompt // empty' 2>/dev/null || echo "$INPUT")

if echo "$PROMPT" | grep -iqE "architect|design|review|debug|refactor|second opinion|edge case|設計|アーキテクチャ|レビュー|原因調査|リファクタ|バグ"; then
  cat <<'EOF'
{
  "hookSpecificOutput": {
    "hookEventName": "UserPromptSubmit",
    "additionalContext": "[cc-relay] This task benefits from multi-agent verification. Do not rely solely on a single perspective. Use the `cc-relay:relay-codex` skill (for logic/code audit) or `cc-relay:relay-claude` skill (for isolated codebase exploration) in read-only mode, inspect the output saved in `.claude/tmp/`, and synthesize the final plan before editing any files."
  }
}
EOF
fi
