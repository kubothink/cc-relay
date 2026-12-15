---
name: conductor-init
description: Set up a conductor folder — a workspace where one Claude Code session delegates work to per-project worker sessions and tracks them in a ledger.
disable-model-invocation: true
argument-hint: "[folder path, default ~/conductor]"
---

# Set Up a Conductor Folder

The conductor is a Claude Code session the user talks to instead of talking to each project directly. It starts one worker session per project, delegates requests, receives short reports, and keeps a ledger, so its own context stays small. Its rules live in the folder's `CLAUDE.md`, so any session opened in that folder becomes the conductor.

## Steps

1. **Pick the folder.** Use `$ARGUMENTS` if given, otherwise `~/conductor`. It must not be inside a git repository of a project: the conductor never works in project code.
2. **Pick the language.** Use `ja` if the user writes to you in Japanese, otherwise `en`.
3. **Create the files** with one Bash call. Existing files are kept, never overwritten:

   ```bash
   DIR="<FOLDER>"; LANG_DIR="<ja or en>"
   DIR="${DIR/#\~/$HOME}"   # a quoted ~ is not expanded by the shell
   SRC="${CLAUDE_SKILL_DIR}/templates/$LANG_DIR"
   mkdir -p "$DIR"
   for f in CLAUDE.md ledger.md; do
     if [ -e "$DIR/$f" ]; then echo "kept existing $DIR/$f"; else cp "$SRC/$f" "$DIR/$f" && echo "created $DIR/$f"; fi
   done
   touch "$DIR/.cc-relay-conductor"
   ```

   `.cc-relay-conductor` marks the folder so that cc-relay's relay hint stays quiet there (the conductor must not relay code reviews itself).
4. **Tell the user** what was created or kept, and how to start:
   - Open a new session in that folder in the Claude desktop app's Code tab. That session is the conductor.
   - The conductor relies on the desktop app's session tools (`start_session`, `get_session`, `get_usage`) and on cross-session messaging (`ListAgents`, `SendMessage`). In the CLI alone, it cannot start workers.
   - A new worker can only be started in a turn the user typed to the conductor.
   - First request to try: "Register the projects I want to track in the ledger."
