---
name: relay-codex
description: Relay architecture reviews, complex debugging, edge-case checks, or second-opinion audits to OpenAI Codex CLI in strict read-only mode with context isolation.
---

# Relay to Codex (Read-Only Sub-Agent)

Use this skill to obtain an independent technical audit or alternative implementation perspective from OpenAI Codex CLI without bloating the main context window or risking unintended file edits.

## Guardrails

1. **Strict Read-Only:** Always pass `--sandbox read-only` to `codex exec`. Only the parent agent modifies repository files.
2. **Context Isolation:** Redirect raw output to `.claude/tmp/relay_codex_<timestamp>.md` and extract only key takeaways.

## Execution Steps

1. Ensure the temporary directory exists:

   ```bash
   mkdir -p .claude/tmp
   ```

2. Run Codex CLI in non-interactive, read-only mode:

   ```bash
   OUT_FILE=".claude/tmp/relay_codex_$(date +%Y%m%d_%H%M%S).md"
   codex exec --sandbox read-only "<CONCISE_PROMPT_WITH_TARGET_FILES_AND_QUESTIONS>" > "$OUT_FILE" 2>&1
   echo "Saved to $OUT_FILE"
   ```

3. Read `$OUT_FILE`, compare Codex's analysis with your own, and resolve any discrepancies before applying changes.
