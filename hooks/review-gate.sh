#!/usr/bin/env bash
# cc-relay review gate (Stop hook).
#
# When Claude is about to end a turn, ask Codex (read-only) to audit the
# uncommitted changes. If Codex answers "BLOCK: ...", the turn is not allowed
# to end and the findings are handed back to Claude. Timeouts and Codex
# failures never block: they only show a warning.
#
# Opt-in:   CC_RELAY_REVIEW_GATE=1
# Timeout:  CC_RELAY_REVIEW_TIMEOUT=<seconds>  (default 180)
# Cleanup:  CC_RELAY_TMP_RETENTION_DAYS=<days>  (default 7)
set -uo pipefail

[ "${CC_RELAY_REVIEW_GATE:-0}" = "1" ] || exit 0

INPUT=$(cat)
# A block already sent Claude back to work in this stop cycle: do not loop.
[ "$(echo "$INPUT" | jq -r '.stop_hook_active // false' 2>/dev/null)" = "true" ] && exit 0

CWD=$(echo "$INPUT" | jq -r '.cwd // empty' 2>/dev/null)
[ -n "$CWD" ] && cd "$CWD" 2>/dev/null
git rev-parse --is-inside-work-tree >/dev/null 2>&1 || exit 0
command -v codex >/dev/null 2>&1 || exit 0
# Work from the repository root, even if the session sits in a subdirectory,
# so the whole repository is reviewed and .claude/tmp lives in one place.
cd "$(git rev-parse --show-toplevel)" || exit 0

# Fingerprint of the uncommitted state (tracked diff + untracked file contents).
# .claude/tmp holds this gate's own logs, so it must not count as a change.
STATE=$( git diff HEAD -- . ':!.claude/tmp' 2>/dev/null
          while IFS= read -r -d '' f; do printf '%s\n' "$f"; cat -- "$f" 2>/dev/null; done \
            < <(git ls-files --others --exclude-standard -z -- . ':!.claude/tmp') )
[ -n "$STATE" ] || exit 0
HASH=$(printf '%s' "$STATE" | shasum -a 256 | cut -d' ' -f1)

TMP_DIR=".claude/tmp"
mkdir -p "$TMP_DIR"
# Hide the whole directory from Git without touching the project's .gitignore.
[ -f "$TMP_DIR/.gitignore" ] || echo '*' >"$TMP_DIR/.gitignore"
# Delete relay and gate output older than the retention period.
find "$TMP_DIR" -maxdepth 1 -type f \( -name 'review_gate_2*' -o -name 'relay_*' \) \
  -mtime +"${CC_RELAY_TMP_RETENTION_DAYS:-7}" -delete 2>/dev/null
LAST_FILE="$TMP_DIR/review_gate_last_allow"
# Same changes already passed review (e.g. a question-only turn): skip.
[ -f "$LAST_FILE" ] && [ "$(cat "$LAST_FILE")" = "$HASH" ] && exit 0

TIMEOUT="${CC_RELAY_REVIEW_TIMEOUT:-180}"
STAMP=$(date +%Y%m%d_%H%M%S)
OUT_FILE="$TMP_DIR/review_gate_$STAMP.md"
LOG_FILE="$TMP_DIR/review_gate_$STAMP.log"

PROMPT='You are a strict code reviewer acting as a gate. Inspect the uncommitted changes in this repository (run `git status` and `git diff HEAD`, and read untracked files; ignore anything under .claude/tmp). Look only for real defects: bugs, broken behavior, security problems, or changes that clearly contradict the surrounding code. Ignore style and nitpicks.
Answer with ONE line only:
ALLOW: <one-sentence summary>   if there is nothing that must be fixed
BLOCK: <concise list of the issues, with file:line>   if something must be fixed'

pass_with_warning() {
  jq -n --arg m "[cc-relay] Review gate skipped: $1 (log: $LOG_FILE)" '{systemMessage: $m}'
  exit 0
}

# Run Codex and the watchdog each in their own process group, so a timeout kills
# the whole Codex tree and finishing early kills the watchdog's sleep as well.
set -m
codex exec --sandbox read-only --output-last-message "$OUT_FILE" "$PROMPT" >"$LOG_FILE" 2>&1 </dev/null &
PID=$!
( sleep "$TIMEOUT"; touch "$OUT_FILE.timeout"; kill -TERM -- "-$PID" 2>/dev/null ) </dev/null >/dev/null 2>&1 &
WATCHDOG=$!
set +m
wait "$PID"
RC=$?
kill -TERM -- "-$WATCHDOG" 2>/dev/null
wait "$WATCHDOG" 2>/dev/null

if [ -f "$OUT_FILE.timeout" ]; then
  rm -f "$OUT_FILE.timeout"
  pass_with_warning "Codex did not finish within ${TIMEOUT}s"
fi
[ "$RC" -eq 0 ] || pass_with_warning "Codex exited with code $RC"
[ -s "$OUT_FILE" ] || pass_with_warning "Codex returned no answer"

VERDICT=$(grep -m1 -E '^(ALLOW|BLOCK):' "$OUT_FILE")
case "$VERDICT" in
  ALLOW:*)
    echo "$HASH" >"$LAST_FILE"
    exit 0
    ;;
  BLOCK:*)
    jq -n --arg r "[cc-relay] Codex review gate found issues that must be fixed before ending this turn. Verify each one yourself; fix the real ones and explain any you reject. ${VERDICT#BLOCK:} (full answer: $OUT_FILE)" \
      '{decision: "block", reason: $r}'
    exit 0
    ;;
  *)
    pass_with_warning "Codex answer did not start with ALLOW: or BLOCK:"
    ;;
esac
