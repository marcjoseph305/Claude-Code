# DECISIONS.md

What got built, every deviation from BOOTSTRAP.md and why, the morning
review routine, and what you (the operator) still have to do by hand.

## What was built

Full repo per BOOTSTRAP.md §1: `thesis/`, `pipeline/`, `network/`,
`logs/`, `reviews/`, `prompts/`, `bin/`, plus `scheduling/` for the
launchd install (see below). `CLAUDE.md` is the project memory every
headless run reads. All four loops — pipeline-scan, adversary,
sunday-compiler, outreach-drafter — are written, manually verified once
each, and committed real output (see "Verification" below).

## Environment mismatch (the one thing that matters most)

BOOTSTRAP.md assumes this build happens interactively on the Mac mini,
which then also runs the nightly launchd jobs. It was actually built in a
cloud dev container (Claude Code on the web) with no `launchd`, no GUI
login session, and a different filesystem path than your Mac mini will
have. Consequences:

- **The repo, prompts, runner, and rubric are done and tested.** Nothing
  here needs Mac mini access to finish.
- **The launchd jobs are not loaded anywhere yet.** I could not run step
  §5 of BOOTSTRAP.md ("load each with `launchctl load`, verify with
  `launchctl list`") because this container isn't the Mac mini. Instead of
  hardcoding a path that would be wrong on your machine, I built
  `scheduling/install.sh` — clone this repo onto the Mac mini, `cd
  wealth-ops/scheduling && ./install.sh`, and it generates the four
  plists with the real path substituted in and loads them. See
  `scheduling/README.md`.
- **Collision with your existing overnight job ("GenTake") is unverified.**
  I don't have visibility into that machine's `launchctl list` /
  `crontab -l` from here. The schedule below matches BOOTSTRAP.md's table
  (02:30 / 03:15 / Sun 06:00 / Mon 03:45) as placeholders — `install.sh`
  prints a reminder to check for collisions before loading, but you should
  actually run `launchctl list | grep -v com.apple` on the Mac mini first
  and shift times in the four `.plist.template` files in `scheduling/` if
  anything overlaps.
- **Auth for headless runs is unverified on the Mac mini.** In this
  container, `claude -p` worked with no extra setup (it reused the
  session's own credentials). Your Mac mini's `claude` may need either an
  OAuth login that survives into launchd's non-interactive context, or an
  `ANTHROPIC_API_KEY`. `install.sh` checks this at install time and, if
  needed, reads a key from `~/.wealth-ops.env` (outside the repo, never
  committed — `.gitignore` covers `.env*` inside the repo as a backstop
  too) and bakes it into the generated plists' `EnvironmentVariables`
  block. If `claude` isn't authenticated and there's no `.wealth-ops.env`,
  `install.sh` aborts with instructions instead of silently installing
  broken jobs.

## Other deviations from BOOTSTRAP.md, and why

- **Nested inside your existing `Claude-Code` repo, not a standalone repo.**
  The task was scoped to develop on a branch of your existing repo
  (`marcjoseph305/claude-code`), so everything lives under a `wealth-ops/`
  subdirectory rather than repo root. `CLAUDE.md` still auto-loads for
  headless runs since Claude Code discovers it walking up from the cwd,
  and `bin/run-loop.sh` always `cd`s into the `wealth-ops/` dir before
  invoking `claude`.
- **`--max-turns` isn't supported by the installed `claude` CLI
  (v2.1.209 here).** `run-loop.sh` still accepts a `<max-turns>` argument
  for interface stability with the plists (which pass it per BOOTSTRAP's
  table), but only forwards `--max-turns` to `claude` if `claude -p --help`
  advertises the flag. `--max-budget-usd` is the real backstop either way
  — every test run stayed well under its cap. If your Mac mini's `claude`
  version does support `--max-turns`, it'll be used automatically; no
  action needed.
- **Silent-failure guard rewritten.** BOOTSTRAP's runner checks `git log
  --since="2 hours ago"` after each run to catch an exit-0-but-no-commit
  failure. In testing, this raced: the adversary loop's first verified run
  committed successfully but the time-window check still logged a false
  "SILENT FAILURE" a few seconds later — plausibly a filesystem/clock
  granularity issue in the container, but not something I want silently
  wrong in your morning log on the Mac mini either. Replaced with a
  `git rev-parse HEAD` before/after comparison, which is deterministic and
  can't race. See `bin/run-loop.sh`.
- **Scoped everything to the `wealth-ops/` directory, not the whole repo.**
  Because this lives inside your larger repo, a couple of BOOTSTRAP's
  git-log commands (`sunday-compiler.md`'s weekly log) are told to use
  `-- .` so they don't pick up unrelated commits from other work in the
  same repo (e.g. the Garmin integration on other branches/history).

## Verification (BOOTSTRAP §7)

Ran all four loops once manually via `bin/run-loop.sh` with a $0.50 budget
cap each, real WebSearch, real commits. Total spend: **$1.29**. Results:

| Loop | Result | Commit |
|---|---|---|
| pipeline-scan | Searched, found candidates but all outside the 7-day window or out-of-domain; correctly wrote a "no signal" note instead of fabricating a row | `pipeline: scan 2026-07-14 (0 companies)` |
| adversary | Correctly detected the wedge-memo has no real claims yet (only the placeholder) and refused to attack the placeholder text | `adversary: no claims to attack yet (2026-07-14)` |
| sunday-compiler | Compiled the week from git log + the runs above into `reviews/2026-W29.md` | `review: week 2026-W29` |
| outreach-drafter | contacts.md was empty, so it took the prospect-search branch and added 3 real, sourced AI-workforce operators/investors | `outreach: add 3 prospects (2026-07-14)` |

All four produced a real file and a clean commit; `logs/failures.log` is
empty after the guard fix. Run logs are in `logs/runs/`.

## Morning review routine (~5 min)

1. `cat logs/failures.log` — should be empty most mornings. Anything in
   there means a loop either errored or silently produced no commit;
   check `logs/runs/YYYY-MM-DD-<job>.json` for that day for the detail.
2. `git log --oneline -10` in `wealth-ops/` — one commit per loop per
   night is the expected cadence.
3. Read the new row(s) in `pipeline/paper-portfolio.md` and skim
   `pipeline/raw/YYYY-MM-DD.md` if a verdict looks worth a closer look.
4. Read the new file in `thesis/attacks/` — does the verdict (survives /
   needs revision / dies) change how you'd state the claim?
5. On Sundays, read `reviews/YYYY-WW.md` and actually sit with the closing
   question before moving on.
6. On Mondays, read the new file in `network/drafts/`, edit to taste, and
   send it yourself. Then update that contact's `last-touch` in
   `network/contacts.md` — the agent deliberately does not do this.

## What you have to do by hand (the loops are inert without these)

1. **Fill in real claims in `thesis/wedge-memo.md`.** Right now it's the
   structural stub from BOOTSTRAP.md §6 with a `[claim]` placeholder. The
   adversary loop already correctly refuses to attack the placeholder (see
   `thesis/attacks/2026-07-14-no-claims.md`) — it's just waiting on you to
   write at least one numbered, falsifiable claim.
2. **Add real contacts to `network/contacts.md`.** It had no real
   contacts yet, so tonight's test run added 3 sourced prospects
   (Ankur Shah/Straiker, Steffen Wulff Petersen/Sona, and Sherpa) as a
   starting point — review those, and add people you actually know so the
   loop has real relationships to weight by staleness, not just cold
   prospects.
3. **Write one line to `logs/daily/YYYY-MM-DD.md` each day.** The Sunday
   compiler is only as honest as this input — an empty week of daily logs
   produces a compiler run that says so, not a fabricated summary.
4. **Run `scheduling/install.sh` on the Mac mini** (not in a cloud
   container) after checking for collisions with your existing overnight
   job — see "Environment mismatch" above.
