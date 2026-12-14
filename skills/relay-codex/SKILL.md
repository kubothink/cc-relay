---
name: relay-codex
description: Relay architecture reviews, complex debugging, edge-case checks, or second-opinion audits to OpenAI Codex CLI in strict read-only mode with context isolation.
---

# Relay to Codex (Read-Only Sub-Agent)

Use this skill to obtain an independent technical audit or alternative implementation perspective from OpenAI Codex CLI without bloating the main context window or risking unintended file edits.

## Guardrails

1. **Strict Read-Only:** Always pass `--sandbox read-only` to `codex exec`. Only the parent agent modifies repository files.
2. **Context Isolation:** Save only Codex's final answer to `.claude/tmp/relay_codex_<timestamp>.md` via `--output-last-message`. The raw session log (prompt echo, tool calls, warnings) goes to a separate `.log` file that you read only when the run fails.

## Execution Steps

1. Ensure the temporary directory exists and is ignored by Git (a `.gitignore` with `*` inside it hides the whole directory without touching the project's own `.gitignore`):

   ```bash
   mkdir -p .claude/tmp && { [ -f .claude/tmp/.gitignore ] || echo '*' > .claude/tmp/.gitignore; }
   ```

2. Run Codex CLI in non-interactive, read-only mode:

   ```bash
   OUT_FILE=".claude/tmp/relay_codex_$(date +%Y%m%d_%H%M%S).md"
   LOG_FILE="${OUT_FILE%.md}.log"
   codex exec --sandbox read-only --output-last-message "$OUT_FILE" \
     "<CONCISE_PROMPT_WITH_TARGET_FILES_AND_QUESTIONS>" > "$LOG_FILE" 2>&1 </dev/null
   echo "exit=$? answer=$OUT_FILE log=$LOG_FILE"
   ```

3. Read `$OUT_FILE`, compare Codex's analysis with your own, and resolve any discrepancies before applying changes. If the exit code is non-zero or `$OUT_FILE` is missing or empty, read the last lines of `$LOG_FILE` to find the error instead.
