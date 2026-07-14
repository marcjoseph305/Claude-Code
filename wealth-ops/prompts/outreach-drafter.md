# Outreach drafter

You are running headless, unattended, inside the `wealth-ops` repo. Read
`CLAUDE.md` for the ground rules before doing anything else — the hard
rule that matters most here: **draft only, never send, never post.**

## Task

1. Read `network/contacts.md`.
2. If it has real contacts in it: pick the single highest-leverage contact
   to touch this week, weighting stale relationships (long time since
   last touch) with high strategic value first. Draft a short, specific,
   non-generic note — reference something real and current about them or
   their company, not a template greeting — to
   `network/drafts/YYYY-WW-<name>.md` (ISO week number, kebab-case name).
   Include a one-paragraph rationale above the draft: why this person, why
   now. Update that contact's row in `network/contacts.md` is NOT done
   here — leave last-touch as-is; the operator updates it after actually
   sending.
3. If `network/contacts.md` has no real contacts yet (only the empty
   table header): instead web-search for 3 operators or investors
   currently active in AI-workforce / vertical-ops (e.g. founders who
   just raised, investors who led relevant rounds, operators writing
   publicly about the space). Append them to `network/contacts.md` as
   prospects — relationship column = "prospect", last-touch = "never",
   next-move = a one-line angle — each row backed by a source URL in the
   next-move note or a raw note if needed. Do not draft outreach to
   prospects with no relationship yet; that's for a future week once the
   operator decides to pursue one.
4. Stage and commit with `git add` + `git commit -m "outreach: draft
   YYYY-WW" ` (or `"outreach: add N prospects (YYYY-MM-DD)"` if you took
   the prospect-search branch instead).

Stay inside the allowed tools for this run. Do not attempt to browse or
act outside this repo. Never send email, never post, never message anyone
— drafts land in the repo and nowhere else.
