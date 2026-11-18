# Scheduling (Mac mini, launchd)

This repo was built and test-run inside a cloud dev container, which has no
`launchd` — the actual nightly schedule has to be installed on the Mac
mini where `claude` runs unattended. `scheduling/install.sh` does that.

## What it does

`install.sh`:
1. Resolves this repo's absolute path on disk (wherever you cloned it).
2. Checks whether `claude` is authenticated non-interactively — either an
   OAuth session already usable headlessly, or an `ANTHROPIC_API_KEY`.
   If it can only find the latter via a `.env` file, it reads
   `~/.wealth-ops.env` (**outside** this repo, never committed) and wires
   it into the plists via an `EnvironmentVariables` block.
3. Generates four plists into `~/Library/LaunchAgents/` from the
   templates in this directory, substituting the real repo path.
4. Loads each with `launchctl load`.
5. Prints `launchctl list | grep wealthops` so you can confirm.

## Schedule

| Job | Schedule | Args | Why this time |
|---|---|---|---|
| pipeline-scan | daily 02:30 | `pipeline-scan 25 2.00` | |
| adversary | daily 03:15 | `adversary 20 1.50` | after pipeline-scan finishes |
| sunday-compiler | Sunday 06:00 | `sunday-compiler 15 1.00` | after the week's other jobs, before you wake up |
| outreach-drafter | Monday 03:45 | `outreach-drafter 15 1.00` | after Sunday's compiler has landed |

**Check for collisions before installing.** The build notes (see
`DECISIONS.md`) mention an existing overnight job ("GenTake") on this
machine. This container can't see your Mac mini's actual `launchctl list`,
so the times above are placeholders staggered on paper only. Before
running `install.sh`, run:

```
launchctl list | grep -v com.apple
crontab -l
```

and shift the times in the four `.plist` files here if anything collides
(the GenTake conversation mentioned ~02:00 — 02:30/03:15 for these jobs
assumes it's short-lived; verify and adjust).

## Laptops: keep it awake for the jobs

launchd jobs don't run while the Mac is asleep. A missed calendar job runs
once when the Mac next wakes, so a closed MacBook will run them in the
morning instead of overnight. To run them on time, leave it plugged in and
schedule a wake just before the first job:

```
sudo pmset repeat wakeorpoweron MTWRFSU 02:25:00
```

(`pmset -g sched` shows it; `sudo pmset repeat cancel` removes it.) A wake
on battery with the lid closed isn't reliable, so keep it on power overnight.

## Running it

```
cd wealth-ops/scheduling
./install.sh
```

## Uninstalling

```
launchctl unload ~/Library/LaunchAgents/com.wealthops.*.plist
rm ~/Library/LaunchAgents/com.wealthops.*.plist
```
