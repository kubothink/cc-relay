---
name: relay-codex
description: Relay architecture reviews, complex debugging, edge-case checks, or second-opinion audits to OpenAI Codex CLI in strict read-only mode with context isolation.
---

# Relay to Codex (Read-Only Sub-Agent)

Use this skill to obtain an independent technical audit or alternative implementation perspective from OpenAI Codex CLI without bloating the main context window or risking unintended file edits.

## Guardrails

1. **Strict Read-Only:** Always pass `--sandbox read-only` to `codex exec`. Only the parent agent modifies repository files.
2. **Context Isolation:** Save only Codex's final answer to `<repo root>/.claude/tmp/relay_codex_<timestamp>.md` via `--output-last-message`. The raw session log (prompt echo, tool calls, warnings) goes to a separate `.log` file that you read only when the run fails.

## Execution Steps

1. Run the following as **one** Bash command (shell variables do not carry over between separate commands). It works from the repository root even if your session sits in a subdirectory, keeps output in `<repo root>/.claude/tmp/` (hidden from Git by a `.gitignore` with `*` inside it, so the project's own `.gitignore` is untouched), and deletes relay output older than 7 days (`CC_RELAY_TMP_RETENTION_DAYS` overrides). Write file paths in the prompt relative to the repository root.

   ```bash
   ROOT="$(git rev-parse --show-toplevel 2>/dev/null || pwd)"
   TMP_DIR="$ROOT/.claude/tmp"
   mkdir -p "$TMP_DIR" && { [ -f "$TMP_DIR/.gitignore" ] || echo '*' > "$TMP_DIR/.gitignore"; }
   find "$TMP_DIR" -maxdepth 1 -type f -name 'relay_*' -mtime +"${CC_RELAY_TMP_RETENTION_DAYS:-7}" -delete 2>/dev/null
   OUT_FILE="$TMP_DIR/relay_codex_$(date +%Y%m%d_%H%M%S).md"
   LOG_FILE="${OUT_FILE%.md}.log"
   (cd "$ROOT" && codex exec --sandbox read-only --output-last-message "$OUT_FILE" \
     "<CONCISE_PROMPT_WITH_TARGET_FILES_AND_QUESTIONS>" > "$LOG_FILE" 2>&1 </dev/null)
   echo "exit=$? answer=$OUT_FILE log=$LOG_FILE"
   ```

2. Read `$OUT_FILE`, compare Codex's analysis with your own, and resolve any discrepancies before applying changes. If the exit code is non-zero or `$OUT_FILE` is missing or empty, read the last lines of `$LOG_FILE` to find the error instead.
