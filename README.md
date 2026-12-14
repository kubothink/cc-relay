# cc-relay

Lightweight, zero-dependency **Claude Code** hooks and skills to relay subtasks to read-only sub-agents (**OpenAI Codex CLI**, isolated **Claude Code** instances, and other CLIs) with strict context isolation.

No background MCP servers. No heavy orchestration frameworks. Just install the Claude Code plugin.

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

1. Add this repository as a marketplace and install the plugin:

   ```bash
   claude plugin marketplace add kubothink/cc-relay
   claude plugin install cc-relay@cc-relay
   ```

   Or, inside Claude Code:

   ```text
   /plugin marketplace add kubothink/cc-relay
   /plugin install cc-relay@cc-relay
   ```

2. Ignore temporary relay logs in each project where you use it:

   ```bash
   echo ".claude/tmp/" >> .gitignore
   ```

3. Start `claude` and ask an architectural, debugging, or review question. `cc-relay` automatically prompts Claude Code to consult a read-only sub-agent before modifying code.

## How It Works

1. **Trigger:** You submit a prompt involving system design, refactoring, or root-cause debugging.
2. **Hint Injection:** `hooks/relay-hint.sh` matches the intent and attaches a `[cc-relay]` instruction to the turn context.
3. **Isolated Execution:** Claude Code invokes the `cc-relay:relay-codex` or `cc-relay:relay-claude` skill, running the sub-agent non-interactively and saving output to `.claude/tmp/`.
4. **Synthesis:** The parent Claude Code reads the summary, reconciles differing viewpoints, and applies verified changes.

## Local Development

Load the plugin straight from a working copy, without installing it:

```bash
claude --plugin-dir /path/to/cc-relay
```

Check the manifests before publishing:

```bash
claude plugin validate .
```

## Extending to Other CLIs

Duplicate `skills/relay-codex/SKILL.md` to add any non-interactive CLI tool—such as Gemini CLI (`gemini -p "<prompt>"`)—under the same read-only and `.claude/tmp/` isolation pattern.

## License

MIT
