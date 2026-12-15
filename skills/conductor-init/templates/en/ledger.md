# Ledger

The conductor's source of truth. Update the matching row as soon as a worker reports.

- **Active:** one row per project that has a worker. When a request is finished but the worker is kept, set the status to "idle" and keep the row here. Remove the row when the worker is closed.
- **Done:** a log of finished requests. Add one row each time a request finishes. Rows are not moved here from "Active".

## Active

| Project | Path | Worker session | Current work | Status | Last updated | Notes |
|---|---|---|---|---|---|---|

## Done

| Project | Path | Request | Finished | Result (commits, PRs, ...) |
|---|---|---|---|---|

## User policies

Policies the user stated in conversation, and decisions that span projects. Write them here before switching conductor sessions.

- (none yet)

## Statuses

- **in progress:** the worker is working
- **needs decision:** waiting for the user (write what to decide in the notes)
- **blocked:** stopped by something external (write why in the notes)
- **idle:** the worker exists but has no request right now
