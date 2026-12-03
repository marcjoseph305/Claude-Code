# DECISIONS.md

What runs, why it differs from BOOTSTRAP.md, how to review it each
morning, and what only you can do. Last rewritten 2026-12-03.

## End goal

Take a senior (VP) role at a Series A–B AI-workforce / vertical-ops
company you underwrote rigorously, on equity terms where 0.5–1.5% could
plausibly reach $5M+ at exit. It's written at the top of `CLAUDE.md` so
every job aims at it. **Inferred, not stated by you:** confirm or correct
it, and add a timeline.

## What runs, and where

The jobs run in a Claude Code cloud session (not on a Mac), on scheduled
tasks that wake that session. Times are US Eastern.

| Job | When | Budget cap | Status |
|---|---|---|---|
| pipeline-scan | daily 02:30 | $2.00 | running |
| adversary | daily 03:15 | $1.50 | **paused** until the memo has a real claim |
| sunday-compiler | Sunday 06:00 | $1.00 | running |
| outreach-drafter | Monday 03:45 | $1.00 | running |

Each run pulls the branch `claude/wealth-ops-agent-loops-zyrzgr`, runs
`bin/run-loop.sh`, and pushes. Typical cost is $0.10–$1.00 a run.

The launchd templates and `scheduling/install.sh` are still here for
moving the jobs to your MacBook Air later (see `scheduling/README.md`).
If you do, turn the cloud schedules off so the jobs don't run twice.

## Where this differs from BOOTSTRAP.md, and why

- **Cloud schedules instead of launchd.** The build happened in a cloud
  container with no launchd, and your Mac wasn't reachable from it.
- **Schedules wake this session rather than start fresh ones.** Fresh
  sessions reported success but never pushed a commit; this session has
  the repo and push access.
- **Lives in `wealth-ops/` inside your Claude-Code repo**, not a
  standalone repo. `CLAUDE.md` still loads for every run.
- **`--max-turns` is passed only if the CLI supports it.** The installed
  version doesn't; the budget cap is the real limit.
- **The no-commit check compares HEAD before and after the run.** The
  spec's `git log --since` check gave false alarms.
- **The runner commits its own run log**, which is written after the
  agent's commit and was otherwise left untracked.
- **Pipeline scan looks back 30 days, not 7, and skips companies already
  scored.** Seven days found nothing six nights running; a one-time
  6-month backfill on 2026-12-03 scored 10 companies.
- **Adversary is paused** while the memo has only placeholder claims;
  it was writing "no claims to attack" every night.
- **Outreach drafts to the founder of the top-scored company** when you
  have no real relationships yet. The spec's fallback only collected
  prospects, which never produced a draft. Drafts still never get sent.
- **Sunday review opens with distance to the end goal:** the top 3
  companies, whether you have a path into each, and thesis status.
- **Candidate claims** are drafted in `thesis/candidate-claims.md`; the
  memo itself stays yours.

## Morning review (~5 minutes)

1. `logs/failures.log` — should be empty.
2. New rows in `pipeline/paper-portfolio.md`; open `pipeline/raw/` only
   for a verdict that surprises you.
3. Once the adversary runs again: the newest file in `thesis/attacks/`.
4. Sundays: `reviews/YYYY-WW.md`, starting with "Distance to the end
   goal".
5. Mondays: the new draft in `network/drafts/`. Edit, send it yourself if
   you want to, then update `last-touch` in `network/contacts.md`.

## Only you can do these

1. **Confirm the end goal** and give it a date.
2. **Put at least one real claim in `thesis/wedge-memo.md`.** Start from
   `thesis/candidate-claims.md`; tell Claude and the adversary job goes
   back on.
3. **Add people you actually know to `network/contacts.md`**, especially
   anyone near the top-scored companies.
4. **Write one line a day in `logs/daily/YYYY-MM-DD.md`.** The Sunday
   review has nothing to judge without it.
