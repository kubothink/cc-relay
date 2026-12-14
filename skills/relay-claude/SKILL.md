---
name: relay-claude
description: Relay deep codebase exploration or independent hypothesis verification to an isolated, read-only Claude Code sub-agent.
---

# Relay to Claude (Isolated Read-Only Sub-Agent)

Use this skill when exploring large areas of the repository or verifying a hypothesis independently while keeping the parent session's context clean.

## Guardrails

1. **Strict Read-Only & Recursion Guard:** Restrict available built-in tools strictly to `Read,Glob,Grep` via `--tools`, and drop all MCP servers with `--strict-mcp-config` (`--tools` alone does not remove MCP tools). This prevents file modifications, external side effects, and recursive sub-agent spawning.
2. **Context Isolation:** Write output to `.claude/tmp/relay_claude_<timestamp>.md` and summarize only verified findings.

## Execution Steps

1. Ensure the temporary directory exists and is ignored by Git (a `.gitignore` with `*` inside it hides the whole directory without touching the project's own `.gitignore`):

   ```bash
   mkdir -p .claude/tmp && { [ -f .claude/tmp/.gitignore ] || echo '*' > .claude/tmp/.gitignore; }
   ```

2. Run Claude Code in non-interactive print mode (`-p`) with restricted tools:

   ```bash
   OUT_FILE=".claude/tmp/relay_claude_$(date +%Y%m%d_%H%M%S).md"
   claude -p "<CONCISE_INVESTIGATION_PROMPT>" --tools "Read,Glob,Grep" --strict-mcp-config > "$OUT_FILE" 2>&1
   echo "Saved to $OUT_FILE"
   ```

3. Read `$OUT_FILE` and incorporate the findings into your final plan.
