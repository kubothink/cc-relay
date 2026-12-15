# cc-relay

English | [日本語](README.ja.md)

Lightweight, minimal-dependency **Claude Code** hooks and skills for handing work between agents, while keeping each agent's context small:

- **Relay:** hand a subtask to a read-only sub-agent (**OpenAI Codex CLI** or an isolated **Claude Code** instance) and get back only its answer.
- **Review gate (opt-in):** have Codex audit your changes before Claude ends a turn.
- **Conductor (experimental):** talk to one Claude Code session that delegates to a worker session in each project and tracks them in a ledger.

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

2. Start `claude` and ask an architectural, debugging, or review question. `cc-relay` automatically prompts Claude Code to consult a read-only sub-agent before modifying code.

## How It Works

1. **Trigger:** You submit a prompt involving system design, refactoring, or root-cause debugging.
2. **Hint Injection:** `hooks/relay-hint.sh` matches the intent and attaches a `[cc-relay]` instruction to the turn context.
3. **Isolated Execution:** Claude Code invokes the `cc-relay:relay-codex` or `cc-relay:relay-claude` skill, running the sub-agent non-interactively and saving output to `.claude/tmp/`.
4. **Synthesis:** The parent Claude Code reads the summary, reconciles differing viewpoints, and applies verified changes.

## Review Gate (opt-in)

The relay hint only *suggests* a second opinion. The review gate *enforces* one: a `Stop` hook asks Codex (read-only) to audit your uncommitted changes every time Claude tries to end a turn. If Codex answers `BLOCK`, the turn does not end and Claude receives the findings to verify and fix.

> **Your code is sent to OpenAI.** With the gate on, Codex reads your uncommitted changes and the files around them on every review, and that content is sent to OpenAI's models under your Codex account. The `cc-relay:relay-codex` skill does the same whenever it is used. Check that this is allowed for the code you work on (for example, your employer's policy) before enabling the gate.

Enable it in `~/.claude/settings.json` (or a project's `.claude/settings.json`):

```json
{
  "env": {
    "CC_RELAY_REVIEW_GATE": "1",
    "CC_RELAY_REVIEW_TIMEOUT": "180"
  }
}
```

| Variable | Default | Meaning |
|---|---|---|
| `CC_RELAY_REVIEW_GATE` | `0` | Set to `1` to turn the gate on |
| `CC_RELAY_REVIEW_TIMEOUT` | `180` | Seconds to wait for Codex (keep it under 900, the hook's own limit) |
| `CC_RELAY_TMP_RETENTION_DAYS` | `7` | Relay and gate output older than this many days is deleted from `.claude/tmp/` |

Behavior:

- **Reviews the whole repository:** the gate moves to the repository root first, so it audits every uncommitted change even if the session is in a subdirectory.
- **Skips** when the directory is not a git repository, there are no uncommitted changes, or the same changes already passed review (question-only turns cost nothing).
- **Never loops:** after a block, the follow-up stop in the same cycle is not reviewed again. The fixed changes are reviewed at the end of the next turn.
- **Fails open:** if Codex times out, errors, or answers in an unexpected format, the turn ends normally with a warning. The gate trades strictness for never getting stuck.
- Answers and logs are written to `.claude/tmp/review_gate_<timestamp>.{md,log}`.

Relay skills and the gate write to `.claude/tmp/` at the repository root. The directory is created with its own `.gitignore` (containing `*`), so its output never shows up in `git status` and your project's `.gitignore` is left untouched. Files older than `CC_RELAY_TMP_RETENTION_DAYS` (default 7) are deleted automatically whenever a skill or the gate runs.

## Conductor (experimental)

The relay and the review gate work inside one project. The conductor works one level up: you talk to a single Claude Code session, and it delegates to one **worker** session per project, keeping track of them in a ledger. Its own context stays small because it only ever sees the workers' short reports, never code.

```text
You ──▶ Conductor (ledger.md) ──▶ Worker: project A ──▶ relay skills, review gate
                               └─▶ Worker: project B ──▶ relay skills, review gate
```

Set up a conductor folder (default `~/conductor`) from any Claude Code session:

```text
/cc-relay:conductor-init ~/conductor
```

This creates `CLAUDE.md` (the conductor's rules) and `ledger.md` (the ledger) in Japanese or English, depending on the language you use. Existing files are kept. Then open a new session in that folder; it is the conductor.

- **Requires the Claude desktop app (Code tab).** The conductor starts and checks workers with the app's session tools (`start_session`, `get_session`, `get_usage`) and messages them with `SendMessage`. From the CLI alone it cannot start workers.
- **A new worker can only be started in a turn you typed to the conductor.** In a turn started by a worker's report, the app refuses to start a session in another folder; the conductor then asks you to continue.
- **Workers report in a fixed format** (status, summary, evidence, changes, open issues, decision needed). In a trial, one read-only request added about 3k tokens to the conductor's context.
- **Switch conductor sessions at a good break.** The conductor writes everything to the ledger and asks you to open a new session, but only while no worker is in progress.
- The relay hint is disabled in the conductor folder (marked by `.cc-relay-conductor`), because the conductor never reviews code itself.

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
