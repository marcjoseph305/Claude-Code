# BOOTSTRAP.md — wealth-ops agent system

You are Claude Code, running interactively on a Mac mini (macOS, Apple Silicon). Your job in this session: build a complete, self-running overnight agent system called **wealth-ops**. Build everything, test each loop once manually, then install the schedulers. Ask zero questions unless something is genuinely blocking; make reasonable decisions and note them in DECISIONS.md.

## Context (do not skip)

The operator is a product executive in workforce-management SaaS executing a long-term plan with three workstreams this system supports:
1. **Underwriting pipeline** — track and score Series A–B companies in AI/workforce/vertical-ops as candidate employers or investment references ("paper portfolio")
2. **Thesis hardening** — adversarially stress-test a working thesis memo about AI agents eating workforce-management workflows
3. **Weekly compounding** — compile weekly reviews from daily logs and git history

The operator reviews outputs each morning. Agents research, score, attack, and draft. Agents never send anything externally.

## 1. Repository structure

Create a git repo in the current directory:

```
wealth-ops/
├── BOOTSTRAP.md          # this file
├── CLAUDE.md             # context for all future headless runs (write it — see §2)
├── DECISIONS.md          # decisions you made during bootstrap
├── thesis/
│   ├── wedge-memo.md     # seed with the stub in §6
│   └── attacks/          # nightly adversary critiques land here (YYYY-MM-DD-claim.md)
├── pipeline/
│   ├── rubric.md         # seed with the stub in §6
│   ├── paper-portfolio.md# scored company table, appended nightly
│   └── raw/              # nightly scan raw notes (YYYY-MM-DD.md)
├── network/
│   ├── contacts.md       # seed: empty table (name, company, relationship, last-touch, next-move)
│   └── drafts/           # weekly outreach drafts land here
├── logs/
│   └── daily/            # operator's one-line daily logs (YYYY-MM-DD.md)
├── reviews/              # Sunday scorecards land here (YYYY-WW.md)
├── prompts/
│   ├── pipeline-scan.md
│   ├── adversary.md
│   ├── sunday-compiler.md
│   └── outreach-drafter.md
└── bin/
    └── run-loop.sh
```

Commit after each major step with clear messages.

## 2. CLAUDE.md (project memory for headless runs)

Write a CLAUDE.md containing: the three-workstream purpose above; file conventions (dated filenames, append-don't-overwrite for paper-portfolio.md); output style rules (dense, no fluff, cite URLs for every factual claim, flag uncertainty explicitly rather than guessing); and the hard rule **agents never send email/messages, never post anywhere, never take actions outside this repo.**

## 3. The runner: bin/run-loop.sh

A single parameterized runner all schedulers call:

```bash
#!/bin/bash
# usage: run-loop.sh <prompt-name> <max-turns> <max-budget-usd>
set -euo pipefail
REPO="$(cd "$(dirname "$0")/.." && pwd)"
PROMPT_FILE="$REPO/prompts/$1.md"
LOG="$REPO/logs/runs/$(date +%Y-%m-%d)-$1.json"
mkdir -p "$REPO/logs/runs"

cd "$REPO"
claude -p "$(cat "$PROMPT_FILE")" \
  --allowedTools "Read,Write,Edit,WebSearch,WebFetch,Bash(git add *),Bash(git commit *),Bash(git log *),Bash(git status *),Bash(date *),Bash(ls *)" \
  --permission-mode acceptEdits \
  --max-turns "$2" \
  --max-budget-usd "$3" \
  --output-format json > "$LOG" 2>&1 || echo "RUN FAILED: $1 $(date)" >> "$REPO/logs/failures.log"

# Guard against silent empty runs: exit 0 with no commit = failure
if ! git log --since="2 hours ago" --oneline | grep -q .; then
  echo "SILENT FAILURE (no commit): $1 $(date)" >> "$REPO/logs/failures.log"
fi
```

Make it executable. Note the scoped Bash permissions — the trailing `space-*` matters for prefix matching. Do not widen them.

## 4. The four prompts

Write each prompt file so it is fully self-contained (headless runs have no conversation history — the prompt plus CLAUDE.md plus repo files are the entire context).

**prompts/pipeline-scan.md** — Instructions: Read `pipeline/rubric.md`. Web-search for Series A or B funding announcements from the last 7 days in: workforce management, contractor/VMS, HR tech, vertical operations software, applied-AI agents for business operations. Sources to prefer: TechCrunch, Axios, business wires, VC firm announcements. For each relevant company (max 5 per night): score it against every rubric dimension 1–5 with a one-line justification each, compute the total, and append one row to the table in `pipeline/paper-portfolio.md` (columns: date, company, stage, amount, lead investor, total score, one-line verdict, source URL). Write fuller notes to `pipeline/raw/YYYY-MM-DD.md`. If nothing relevant surfaced, write a dated "no signal" line to raw/ — never fabricate. Commit with message `pipeline: scan YYYY-MM-DD (N companies)`.

**prompts/adversary.md** — Instructions: Read `thesis/wedge-memo.md`. Select the ONE claim that is currently weakest or least-recently attacked (check `thesis/attacks/` for coverage). Attack it: web-search for disconfirming evidence, incumbent countermoves, failed comparable companies, and contrary data. Write a critique to `thesis/attacks/YYYY-MM-DD-<claim-slug>.md` structured as: the claim verbatim → strongest counterargument → evidence with URLs → verdict (claim survives / needs revision / dies) → suggested rewrite if needed. Be genuinely adversarial; a critique that flatters the thesis is a failed run. Commit.

**prompts/sunday-compiler.md** — Instructions: Read the last 7 days of `logs/daily/`, the git log for the week (`git log --since="7 days ago" --oneline`), new rows in the paper portfolio, and new attack files. Write `reviews/YYYY-WW.md`: what compounded vs. scattered this week (be honest, use the evidence); portfolio movement; thesis health (claims that survived/died); THREE suggested priorities for next week, each tied to one of: thesis, VP track, runway, behavioral craft. End with one question the operator should sit with. Commit.

**prompts/outreach-drafter.md** — Instructions: Read `network/contacts.md`. Pick the single highest-leverage contact to touch this week (stale relationships with high strategic value first). Draft a short, specific, non-generic note to `network/drafts/YYYY-WW-<name>.md` with a one-paragraph rationale for why this person, why now. DRAFT ONLY — never send. If contacts.md is empty, instead web-search for 3 operators/investors active in AI-workforce worth adding, and append them to contacts.md as prospects with source URLs. Commit.

## 5. Scheduling (launchd, not cron)

Create four launchd plists in `~/Library/LaunchAgents/` (label prefix `com.wealthops.`), each calling `bin/run-loop.sh` with absolute paths:

| Job | Schedule | Args |
|---|---|---|
| pipeline-scan | daily 02:30 | `pipeline-scan 25 2.00` |
| adversary | daily 03:15 | `adversary 20 1.50` |
| sunday-compiler | Sunday 06:00 | `sunday-compiler 15 1.00` |
| outreach-drafter | Monday 03:45 | `outreach-drafter 15 1.00` |

Times are staggered to avoid colliding with other overnight jobs on this machine (an existing research pipeline runs on it — if you find its launchd jobs, schedule around them and note it in DECISIONS.md). Set `StandardErrorPath` and `StandardOutPath` into `logs/launchd/`. Load each with `launchctl load`. Verify with `launchctl list | grep wealthops`.

Auth note: headless launchd runs need credentials available non-interactively. Check whether `claude` is authenticated for this user context; if runs will need `ANTHROPIC_API_KEY`, add an `EnvironmentVariables` block to the plists reading from a `.env` outside the repo, and gitignore any env files. Never commit a key.

## 6. Seed files

**pipeline/rubric.md** (v0.5 — the operator will iterate):

```
# Underwriting Rubric v0.5
Score each 1–5. Total /30.
1. Market timing — is the workflow being re-platformed NOW (AI-driven), or is this a 2019 idea with AI paint?
2. Founder–market fit — operating depth in this exact workflow, not adjacent
3. Wedge quality — single bleeding workflow with a 10x-better path, not a platform vision
4. Incumbent immunity — why can't ADP/SAP/Workday/UKG ship this in 18 months?
5. Deal quality — lead investor track record in vertical SaaS/applied AI
6. Equity math — could 0.5–1.5% at this stage plausibly reach $5M+ at exit?
```

**thesis/wedge-memo.md** (stub — the operator owns this document; structure it, don't fill it):

```
# Wedge Thesis v0.1 — AI agents in contractor lifecycle ops
## The workflow (which one bleeds: onboarding? compliance? timecard/budget reconciliation?)
## Who bleeds and how much ($/year, hours/week, named buyer role)
## Why now
## Why incumbents can't respond
## Claims (numbered — the adversary loop attacks these one per night)
1. [claim]
2. [claim]
## Open questions
```

**network/contacts.md**: empty table with the columns from §1.

## 7. Verify, then hand back

1. Run each of the four loops ONCE manually via `bin/run-loop.sh` with a $0.50 budget cap. Confirm each produces a file and a commit. Fix what breaks.
2. Confirm launchd jobs are loaded.
3. Write DECISIONS.md summarizing what you built, every decision you made, the morning-review routine (check `logs/failures.log`, read new attack + portfolio rows, ~5 min), and the three things the operator must do by hand: fill in wedge-memo.md claims (the adversary loop is useless until claims exist), add real contacts to contacts.md, and write one line to logs/daily/ each day.

Done means: `git log` shows the full build, four loops verified, schedulers live, DECISIONS.md written.
