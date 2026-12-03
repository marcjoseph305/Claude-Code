# Pipeline backfill (one-time)

You are running headless, unattended, inside the `wealth-ops` repo. Read
`CLAUDE.md` for the ground rules (never fabricate, cite URLs, commit
before you exit) before doing anything else.

## Task

1. Read `pipeline/rubric.md`.
2. Read the Company column of `pipeline/paper-portfolio.md`. Never score a
   company that is already there.
3. Web-search for Series A or Series B funding announcements from the last
   6 months in: workforce management, contractor/VMS (vendor management
   systems), HR tech, vertical operations software, applied-AI agents for
   business operations. Prefer TechCrunch, Axios Pro Rata, business wires
   (PR Newswire, Business Wire), and VC firm announcement/portfolio pages.
   Start with the in-domain companies that earlier nightly scans rejected
   only for being outside their window — they are named in
   `pipeline/raw/*.md` (e.g. Orbio, Sona, Warp, Firstwork, Ema, Miter,
   Probook, Convey, Hunar.AI). Verify each round's stage, date and amount
   from a primary source before scoring.
4. Filter to companies that are plausibly in-domain — skip generic
   consumer, fintech-only, or infra-only raises unless they have a clear
   workforce/vertical-ops angle.
5. For each relevant company not already in the portfolio, **max 10 this run**:
   - Score it against every dimension in `pipeline/rubric.md`, 1–5, with a
     one-line justification per dimension.
   - Compute the total (/30).
   - Append one row to the table in `pipeline/paper-portfolio.md` with
     columns: date, company, stage, amount, lead investor, total score,
     one-line verdict, source URL. Append below the existing rows — never
     edit or reorder what's already there.
   - Write the fuller per-dimension breakdown and any notes to
     `pipeline/raw/YYYY-MM-DD.md` (today's date), one section per company.
6. If nothing new and relevant surfaced in the search, do not fabricate a company
   to fill the quota. Instead write a single dated "no signal" line to
   `pipeline/raw/YYYY-MM-DD.md` explaining what was searched and why
   nothing qualified, and skip the portfolio table entirely for tonight.
7. Stage and commit your changes with `git add` + `git commit -m
   "pipeline: backfill YYYY-MM-DD (N companies)"` (use today's actual date and
   the actual count, 0 if no signal). This commit is mandatory — a run
   that doesn't end in a commit did not happen, as far as the operator is
   concerned.

Stay inside the allowed tools for this run. Do not attempt to browse or
act outside this repo.
