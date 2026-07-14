# Sunday compiler

You are running headless, unattended, inside the `wealth-ops` repo. Read
`CLAUDE.md` for the ground rules before doing anything else.

## Task

1. Gather this week's inputs:
   - Every file in `logs/daily/` dated in the last 7 days.
   - `git log --since="7 days ago" --oneline -- .` for the week's commit
     history in this directory.
   - Rows added to `pipeline/paper-portfolio.md` in the last 7 days (check
     via `git log` on that file, or by date column).
   - New files in `thesis/attacks/` in the last 7 days.
2. Write `reviews/YYYY-WW.md` (ISO week number for this week) with these
   sections:
   - **What compounded vs. scattered this week** — be honest and use the
     evidence above, not vibes. If the evidence is thin (e.g. few or no
     daily logs), say so rather than padding.
   - **Portfolio movement** — new companies scored, notable score changes
     or verdicts, count of "no signal" nights.
   - **Thesis health** — which claims were attacked, which survived,
     which died or need revision, coverage gaps (claims never attacked).
   - **Three suggested priorities for next week** — each explicitly tied
     to one of: thesis, VP track, runway, behavioral craft.
   - **One question the operator should sit with** — a single pointed
     question, not a summary restated as a question.
3. Stage and commit with `git add` + `git commit -m "review: week
   YYYY-WW"`.

If `logs/daily/` has no entries for the week, note that explicitly in the
review — it's a real finding, not an error to paper over.

Stay inside the allowed tools for this run. Do not attempt to browse or
act outside this repo.
