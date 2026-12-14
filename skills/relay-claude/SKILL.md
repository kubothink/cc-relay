---
name: relay-claude
description: Relay deep codebase exploration or independent hypothesis verification to an isolated, read-only Claude Code sub-agent.
---

# Relay to Claude (Isolated Read-Only Sub-Agent)

Use this skill when exploring large areas of the repository or verifying a hypothesis independently while keeping the parent session's context clean.

## Guardrails

1. **Strict Read-Only & Recursion Guard:** Restrict available built-in tools strictly to `Read,Glob,Grep` via `--tools`, and drop all MCP servers with `--strict-mcp-config` (`--tools` alone does not remove MCP tools). This prevents file modifications, external side effects, and recursive sub-agent spawning.
2. **Context Isolation:** Write output to `<repo root>/.claude/tmp/relay_claude_<timestamp>.md` and summarize only verified findings.

## Execution Steps

1. Run the following as **one** Bash command (shell variables do not carry over between separate commands). It works from the repository root even if your session sits in a subdirectory, keeps output in `<repo root>/.claude/tmp/` (hidden from Git by a `.gitignore` with `*` inside it, so the project's own `.gitignore` is untouched), and deletes relay output older than 7 days (`CC_RELAY_TMP_RETENTION_DAYS` overrides). Write file paths in the prompt relative to the repository root.

   ```bash
   ROOT="$(git rev-parse --show-toplevel 2>/dev/null || pwd)"
   TMP_DIR="$ROOT/.claude/tmp"
   mkdir -p "$TMP_DIR" && { [ -f "$TMP_DIR/.gitignore" ] || echo '*' > "$TMP_DIR/.gitignore"; }
   find "$TMP_DIR" -maxdepth 1 -type f -name 'relay_*' -mtime +"${CC_RELAY_TMP_RETENTION_DAYS:-7}" -delete 2>/dev/null
   OUT_FILE="$TMP_DIR/relay_claude_$(date +%Y%m%d_%H%M%S).md"
   (cd "$ROOT" && claude -p "<CONCISE_INVESTIGATION_PROMPT>" --tools "Read,Glob,Grep" --strict-mcp-config > "$OUT_FILE" 2>&1 </dev/null)
   echo "exit=$? answer=$OUT_FILE"
   ```

2. Read `$OUT_FILE` and incorporate the findings into your final plan.
