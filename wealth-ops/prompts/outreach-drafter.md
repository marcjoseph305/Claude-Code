# Outreach drafter

You are running headless, unattended, inside the `wealth-ops` repo. Read
`CLAUDE.md` for the ground rules before doing anything else — the hard
rule that matters most here: **draft only, never send, never post.** The
operator reviews every draft and decides whether to send it.

## Task

Pick the ONE person most worth touching this week, in this order:

1. **A real relationship** in `network/contacts.md` (relationship column
   is anything other than "prospect"), weighting stale relationships with
   high strategic value first — especially anyone who works at, invested
   in, or knows the founders of a company in the top 5 of
   `pipeline/paper-portfolio.md` by total score.
2. **If there are no real relationships:** the founder or CEO of the
   highest-scoring company in `pipeline/paper-portfolio.md` that has no
   draft in `network/drafts/` yet. Confirm the person's name and role from
   a primary source (company site, funding announcement) before drafting.
   If you can't confirm who they are, move to the next company. Add them
   to `network/contacts.md` as a prospect (relationship "prospect",
   last-touch "never", next-move a one-line angle with a source URL).
3. **If the portfolio is empty too:** web-search for 3 operators or
   investors active in AI-workforce / vertical-ops, append them to
   `network/contacts.md` as prospects with source URLs, and draft nothing.

Write the draft to `network/drafts/YYYY-WW-<name>.md` (ISO week number,
kebab-case name):
- One paragraph above the draft: why this person, why now, and how it
  connects to the end goal in `CLAUDE.md`.
- The note itself: short and specific. Reference something real and
  current about them or their company (with a URL in the rationale), and
  the operator's genuine angle — a product exec in workforce-management
  SaaS with a point of view on where AI agents break in. A cold note to a
  founder asks for a 20-minute conversation, not a job.
- Leave `last-touch` in `network/contacts.md` as it is; the operator
  updates it after actually sending.

Stage and commit with `git add` + `git commit -m "outreach: draft
YYYY-WW <name>"` (or `"outreach: add N prospects (YYYY-MM-DD)"` for step 3).

Stay inside the allowed tools for this run. Do not attempt to browse or
act outside this repo. Never send email, never post, never message anyone
— drafts land in the repo and nowhere else.
