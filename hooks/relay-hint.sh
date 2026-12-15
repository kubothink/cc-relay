#!/usr/bin/env bash
set -euo pipefail

INPUT=$(cat)
PROMPT=$(echo "$INPUT" | jq -r '.prompt // empty' 2>/dev/null || echo "$INPUT")
CWD=$(echo "$INPUT" | jq -r '.cwd // empty' 2>/dev/null || true)

# A conductor folder (set up by the conductor-init skill) delegates code work to
# worker sessions, so it must not be told to relay reviews itself.
if [ -n "$CWD" ] && [ -e "$CWD/.cc-relay-conductor" ]; then
  exit 0
fi

# English keywords must start at a word boundary so that "preview" or "redesign"
# do not match, while suffixes such as "reviewing" or "architecture" still do.
# The boundary is ASCII-only so that a keyword right after Japanese text still matches.
EN_KEYWORDS='(^|[^a-zA-Z0-9_])(architect|design|review|debug|refactor|second opinion|edge case)'
JA_KEYWORDS='設計|アーキテクチャ|レビュー|原因調査|リファクタ|バグ'

if echo "$PROMPT" | grep -iqE "${EN_KEYWORDS}|${JA_KEYWORDS}"; then
  cat <<'EOF'
{
  "hookSpecificOutput": {
    "hookEventName": "UserPromptSubmit",
    "additionalContext": "[cc-relay] This task benefits from multi-agent verification. Do not rely solely on a single perspective. Use the `cc-relay:relay-codex` skill (for logic/code audit) or `cc-relay:relay-claude` skill (for isolated codebase exploration) in read-only mode, inspect the output saved in `.claude/tmp/`, and synthesize the final plan before editing any files."
  }
}
EOF
fi
