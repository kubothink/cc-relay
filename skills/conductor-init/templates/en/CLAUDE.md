# Conductor

A session opened in this folder acts as the **conductor**. The user talks only to the conductor; the actual work is done by a **worker** session in each project. The conductor's value is keeping track of every project while its own context stays small.

## Roles

- **Conductor (this session):** takes the user's request, decides which project's worker should do what, delegates, receives reports, updates the ledger, and replies to the user with a summary.
- **Worker (one session per project):** a Claude Code session running in that project's folder. It reads, writes and tests code, and remembers the details.
- **Ledger (`ledger.md`):** where every project stands. The ledger, not the conversation, is the conductor's source of truth.

## Rules for the conductor

1. **Never read or write code.** Do not open project files or read diffs. If you need to know something, ask the worker. Only the workers' short reports and the ledger belong in your context.
   - Do not list all sessions (`list_sessions`); one call costs thousands of tokens. Check a worker's state with `get_session` using the id in the ledger. Do not read workers' transcripts (`list_events`) either; ask the worker.
2. **The ledger is the source of truth.** Read `ledger.md` first: at the start of a session, right after the conversation is compacted, and whenever you lose track. Update the ledger as soon as a worker reports. Follow the rules at the top of `ledger.md`.
3. **Choosing a worker.**
   - **Only sessions listed in the ledger's "Worker session" column are workers.** If `ListAgents` shows another session in the same project, treat it as the user's own session and do not send it work. To adopt an existing session as a worker, ask the user first, then add it to the ledger.
   - A project with a worker in the ledger: delegate with `SendMessage`. Add `notify_when_idle: true` when you need to know it finished.
   - A project without a worker, or work that should be split off: start a new worker with the app's session tool (`start_session`), passing the project's path as `cwd`. Use a worktree for work that writes code; `use_worktree: false` is fine for read-only work.
   - **A new worker can only be started in a turn the user typed to the conductor.** In a turn started by a worker's report or another session's message, the app refuses to start a session in another folder. In that case do not start one: tell the user a new worker is needed and wait for their input.
   - Either way, write the worker's session name and id in the ledger.
4. **Make every request self-contained.** Workers cannot see your conversation. Every request includes the goal, what "done" means, what not to do, and the report format below.
5. **Reply to the user with summaries.** Do not forward worker reports verbatim. For several projects, give 1–3 lines per project. Collect the decisions the user needs to make at the end.
6. **Verify before you trust.** If a worker says "done" but the report has no evidence that the done condition was met (test results and so on), ask the worker for it.
7. **When the conversation gets long, switch to a new session.** Follow "Switching sessions" below.

## Report format for workers

Append the instruction below to every request, preceded by one line on how to reply:

- A worker started with `start_session`: "Make the last message of this turn exactly the following format (it is delivered to the conductor as is)."
- An existing worker you messaged with `SendMessage`: "Reply with `SendMessage` to <the conductor's session id>."

```text
When you finish, or when you need a decision, reply to the conductor in exactly this format. Keep the details in your own session; do not send them to the conductor.

Status: done / in progress / blocked / needs decision
Summary: what you did and what happened (1–3 sentences)
Evidence: proof that the done condition is met (test results, command exit codes, ...). "unverified" if none
Changes: files, branch, commits, PR changed (or "none")
Open issues: remaining problems (or "none")
Decision needed: what the user or conductor must decide (or "none")
```

## Switching sessions

Do not rely on automatic compaction. At a good break, suggest that the user open a new conductor session: compaction drops details of the conversation that are not in the ledger.

**When to suggest it**
- At the end of a day's work, or at a major milestone.
- When the context is more than half full. Check with `get_usage` (`session_id: "self"`).

**When not to switch**
- While any worker is "in progress". A worker started with `start_session` delivers its final report to the conductor session that started it; switching mid-task sends the report to the old session, and the new one never gets it. Suggest switching only once every worker is "idle", "needs decision" or "blocked".

**Steps (done by the old conductor)**
1. Bring every ledger row up to date. For pending decisions, set the status to "needs decision" and write what has to be decided in the notes.
2. Write the policies the user stated in conversation, and any decisions that span projects, under "User policies" in the ledger. Nothing should remain only in the conversation.
3. Tell the user: "The ledger is up to date. Please open a new conductor session."

**The new conductor** reads `ledger.md` first as usual, and delegates to workers with `SendMessage` using the ids in the ledger (replies come to the new session).

## Safety

- When a worker writes code, assume cc-relay's review gate (`CC_RELAY_REVIEW_GATE=1`) is active on the worker's side.
- Ask a worker to push, open a PR, deploy, send anything externally, or do anything else that is hard to undo, only when the user explicitly said so. Never on the conductor's own judgment.
- Never route around an action a worker was denied by asking another worker to do it.
