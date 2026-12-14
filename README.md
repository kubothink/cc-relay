# cc-relay

Lightweight, zero-dependency **Claude Code** hooks and skills to relay subtasks to read-only sub-agents (**OpenAI Codex CLI**, isolated **Claude Code** instances, and other CLIs) with strict context isolation.

No background MCP servers. No heavy orchestration frameworks. Just drop `.claude/` into your project.

## Why cc-relay?

Running long-lived CLI sub-agents over MCP can cause timeouts, hanging processes, and context bloat when raw logs flood the parent session. `cc-relay` uses Claude Code's native **Hooks** and **Skills** to solve this with three design rules:

1. **Event-Driven Relay (`UserPromptSubmit` Hook):** Detects architecture, debugging, and code-review prompts and injects a system hint reminding the parent agent to request a second opinion.
2. **Read-Only Guardrails:** Sub-agents run in strict read-only mode (`codex exec --sandbox read-only` or `claude -p --tools "Read,Glob,Grep" --strict-mcp-config`). Only the parent Claude Code session edits files, avoiding merge conflicts and race conditions.
3. **Context Isolation:** Sub-agent outputs are written to `.claude/tmp/` instead of streaming verbose logs into the main conversation window.

## Prerequisites

- [Claude Code CLI](https://docs.anthropic.com/en/docs/claude-code) (`claude`)
- [OpenAI Codex CLI](https://github.com/openai/codex) (`codex`)
- `jq` (for parsing hook JSON payloads)

## Quick Start

1. Copy `.claude/` into your repository root (or `~/.claude/` for global availability):

   ```bash
   cp -r .claude /path/to/your-project/
   chmod +x /path/to/your-project/.claude/hooks/relay-hint.sh
   ```

2. Ignore temporary relay logs in Git:

   ```bash
   echo ".claude/tmp/" >> /path/to/your-project/.gitignore
   ```

3. Start `claude` and ask an architectural, debugging, or review question. `cc-relay` automatically prompts Claude Code to consult a read-only sub-agent before modifying code.

## How It Works

1. **Trigger:** You submit a prompt involving system design, refactoring, or root-cause debugging.
2. **Hint Injection:** `.claude/hooks/relay-hint.sh` matches the intent and attaches a `[cc-relay]` instruction to the turn context.
3. **Isolated Execution:** Claude Code invokes the `relay-codex` or `relay-claude` skill, running the sub-agent non-interactively and saving output to `.claude/tmp/`.
4. **Synthesis:** The parent Claude Code reads the summary, reconciles differing viewpoints, and applies verified changes.

## Extending to Other CLIs

Duplicate `.claude/skills/relay-codex/SKILL.md` to add any non-interactive CLI tool—such as Gemini CLI (`gemini -p "<prompt>"`)—under the same read-only and `.claude/tmp/` isolation pattern.

## License

MIT
