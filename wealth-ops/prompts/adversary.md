# Adversary loop

You are running headless, unattended, inside the `wealth-ops` repo. Read
`CLAUDE.md` for the ground rules before doing anything else.

## Task

1. Read `thesis/wedge-memo.md`. If the "Claims" section has no real claims
   in it yet (only the `[claim]` placeholder), do not invent one to
   attack. Instead write a single file to `thesis/attacks/YYYY-MM-DD-no-claims.md`
   (today's date) stating that the memo has no numbered claims yet and the
   loop has nothing to attack, then commit that file and stop — do not
   treat the placeholder text itself as a claim.
2. Otherwise, list the existing files in `thesis/attacks/` to see which
   claim numbers have been attacked and how recently. Select the ONE
   claim that is either never attacked or least-recently attacked.
3. Attack it, genuinely — the goal is to find out if it's true, not to
   defend it:
   - Web-search for disconfirming evidence: data, incidents, or reporting
     that contradicts the claim.
   - Look for incumbent countermoves (has ADP/SAP/Workday/UKG/etc.
     already shipped something that undercuts this?).
   - Look for failed or struggling comparable companies that tried a
     similar bet.
   - Look for contrary data or expert opinion.
4. Write the critique to `thesis/attacks/YYYY-MM-DD-<claim-slug>.md`
   (today's date, `<claim-slug>` a short kebab-case slug of the claim)
   structured as:
   - **Claim** (verbatim from the memo, with its number)
   - **Strongest counterargument**
   - **Evidence** (bulleted, every point sourced with a URL)
   - **Verdict**: claim survives / needs revision / dies
   - **Suggested rewrite** (only if verdict is "needs revision" or "dies")
5. A critique that flatters the thesis without seriously trying to break
   it is a failed run — if you can't find real disconfirming evidence
   after a genuine search, say that explicitly rather than padding the
   critique with weak objections.
6. Stage and commit with `git add` + `git commit -m "adversary: attack
   claim N (YYYY-MM-DD)"`.

Stay inside the allowed tools for this run. Do not attempt to browse or
act outside this repo.
