---
name: gravity-assist
description: Use when handing execution work (multi-file edits, mechanical sweeps, refactors, renames, small fixes) from Claude Code to Google's Antigravity CLI (`agy`) and its Gemini models, when choosing between Gemini 4 Carbon, Neon, Hydrogen and Gemini 3.8 Flash, or when an `agy -p` run fails with "no output produced", "a tool required the command permission", "authentication timed out" or "Out of credits".
---

# Gravity Assist

Claude plans, decides and reviews. Antigravity (`agy`) does the bulk edits on Gemini.
Like a spacecraft borrowing a planet's pull: more distance, less of your own fuel.

**Core rule:** agy edits files. Claude does everything that needs a shell, a search, a
judgment call or git, and reviews every diff before anything is committed.

## Pick the model

Gemini 4 comes in three tiers, cheapest first: Hydrogen (fast execution), Neon (between the
two), Carbon (frontier, long-horizon). Pick by how much agy has to work out for itself.

| Work | Model id | Why |
|---|---|---|
| One file, fully specified: exact find/replace, a rename, a one-line fix | `gemini-3.8-flash-medium` | Cheapest; fine when there is nothing to decide |
| Many files, exact mapping table: sweeps, token swaps, the same edit everywhere | `gemini-4-hydrogen-high` | Cheapest Gemini 4 tier, built for fast execution. Proven on a 4,600-edit sweep. Extra reasoning buys nothing when the brief decides every edit |
| Many files where agy works out the edit: a feature from a spec, a refactor, fixing failing tests | `gemini-4-neon-high` | Best agentic coding on Google's cards: Terminal-Bench 4.1 65.2% vs Hydrogen 57.0%; CursorBench 4.1 65.4%. About 2x Hydrogen's price |
| One long run across a package that Neon stalled on or lost the thread of | `gemini-4-carbon-high` | Best long-horizon rows: Agents' Last Exam 77.4% (Neon 75.8%, Hydrogen 71.6%), OSWorld-2.1 81.5% (Hydrogen 77.6%). Most expensive. Escalation only, never first |
| Design, product calls, contrast/brand judgment, review | Claude | Mistakes here repeat across every file |
| Read-only lookups ("where is X read, what is its default") | Claude, directly with grep/rg | Headless agy has no search tool (see Limits) |

**Escalate one rung, not three retries.** Flash, then Hydrogen, then Neon, then Carbon. When a
run lands wrong or stalls on a brief, first check the brief (it is usually the cause), then
move up one model. Don't rerun the same model on the same brief more than once.

**Orchestrating a big job.** Claude writes the spec or mapping table and splits the files.
Hydrogen takes the mechanical batches in parallel queues. Neon takes the files where the
mapping does not apply cleanly and agy has to reason. Carbon gets at most one long run.
Claude reviews every diff and commits.

Benchmark notes: numbers are Google's own model cards (Nov 2026), effort level not stated.
Carbon's card reports Terminal-Bench 4.0, not 4.1, so it can't be compared with the other
two on that row. `agy` bills in Antigravity AI credits, so treat price as an order, not a
number. `agy models` also lists Argon and `gemini-pro-orchestrator*` ids: untried headless.
Re-check the cards when a new model ships.

## Run it

```bash
cd <repo or worktree>
timeout 600 ~/.local/bin/agy -p "<brief>" --model gemini-4-hydrogen-high \
  --mode accept-edits --print-timeout 0 2>&1 | grep -v "logging before"
```

The brief is a contract. Its parts, in order:
1. **Scope:** "Edit ONLY these files:" plus the exact list.
2. **Rules:** "Do not run any shell command (not even checks); only read and edit files.
   Do not run git, commit, install or touch other files."
3. **The change:** an exact mapping table or exact before/after. Short briefs go inline;
   pass it inline through a quoted heredoc (`P=$(cat <<'MD' ... MD)`, then `-p "$P"`).
   Pointing agy at a brief file (`Follow brief.md exactly`) makes both Flash and Hydrogen
   reach for a shell tool to read it, which headless mode denies, and nothing lands. Flash only takes briefs inline: told to follow a file, it reaches
   for a shell tool and is denied. Pass inline briefs through a quoted heredoc
   (`P=$(cat <<'MD' ... MD)`, then `-p "$P"`) so quotes in the text can't break the command.
4. **Report:** "Print one line per file: `path — done` or `path — left: n (why)`."

Then Claude: run the project's check (linter, guard script, typecheck, narrowest test) on
those files, read the diff, fix or re-brief, and commit. No check script? Grep for what
should be gone (the old name, the old class) and read the whole diff.

## Batches and parallel runs

- **Batch size:** about 12 files or 200 edits per run. That took 2 to 5 minutes on Hydrogen.
- **Parallel:** run 2 to 3 queues at once, each on disjoint files, from one worktree.
  `bash scripts/agy-batch.sh <batch-dir> <queue-index> <queue-count> <brief-file> <model>`
  runs one queue over `b*.txt` file lists and logs `bNN exit <code>` to `logs/done.txt`.
- **Pilot first:** run one small batch, read its diff, then fan out. A bad brief repeats
  across every batch.
- Keep files that another job is editing out of every brief.

## Browser tasks (headless)

agy can drive a browser through the `chrome_devtools` MCP server
(`agy mcp add chrome_devtools npx -y chrome-devtools-mcp@latest`). Headless mode denies
both the MCP tool and every page it opens unless allowed for that run:

```bash
timeout 600 ~/.local/bin/agy -p "$P" --model <id> --mode accept-edits --print-timeout 0 \
  --settings '{"permissions":{"allow":["mcp(chrome_devtools/*)","execute_url(https://example.com/*)"]}}'
```

`mcp(chrome_devtools)` without `/*` is not enough. List each site in `execute_url(...)`
instead of using `--dangerously-skip-permissions`. The server launches its own Chrome
profile, not your everyday one: sign in to a site there once and it persists. agy follows
the same limits as you on secrets, payments and keys: keep those steps for the human.

**The user's everyday Chrome** (their sign-ins): add a second server with
`agy mcp add chrome_everyday npx -- -y chrome-devtools-mcp@latest --autoConnect`, and the
user turns on remote debugging at `chrome://inspect/#remote-debugging` (Chrome 144+).
`--autoConnect` reads Chrome's `DevToolsActivePort` file, which macOS may refuse to an
agent's own shell ("operation not permitted", even after a Full Disk Access grant and a
restart). Start the run from Terminal.app instead: write a `.command` script that runs
`agy -p` and appends its output to a file, `open -a Terminal <script>.command`, then read
the file. Restrict `execute_url` to the sites the task needs: this browser holds every account.

## Limits found in use (headless `agy -p`)

| Symptom | Cause | What to do |
|---|---|---|
| `no output produced — a tool required the "mcp" / "execute_url" permission` | Headless mode denies MCP tools and URLs by default | Allow them per run with `--settings` (see Browser tasks) |
| `no output produced — a tool required the "command" permission` | Headless mode auto-denies shell tools. `--settings '{"permissions":{"allow":["command(...)"]}}'` did not take (v1.5.8). | Tell agy not to run commands; Claude runs the checks. Avoid `--dangerously-skip-permissions`. |
| Plan-mode lookups refuse: "no grep_search / find_by_name tools" | Headless agy has no codebase search tool | Do read-only research yourself with rg/grep; it is faster |
| `Waiting for authentication… authentication timed out` mid-sweep | Usually the account ran out of AI credits, not a sign-in problem | Run `agy` interactively once: the status bar shows `AI: Out of credits`. Fall back to a Claude subagent (Sonnet) for the rest; re-test later with `agy -p "Reply with exactly: OK" --model <id> --mode plan` |
| One batch in a queue exits 1, others 0 | Same credit or auth cut-off mid-run | Re-run that batch's remaining files; the guard/check output gives the list |
| Run stops making progress after the first file and never exits | Hang mid-run, not an auth prompt (no message printed) | Wrap every run in `timeout <s>`; review the files that landed and finish the rest yourself |
| Run looks dead: no output, `ps` shows no `agy -p` | Long Hydrogen runs print nothing until they exit; the process name may not match your grep | Watch `git status` and the task exit notice. Kill only by the exact PID of a run you mean to stop: a pattern kill can stop a run that is mid-edit and leave a half-moved block |
| Edits land but inline comments sit in odd JSX spots (`/* color-allow */` after an attribute) | Literal reading of the brief | Valid JSX; accept, or say where comments go in the brief |

## Common mistakes

- Letting agy commit, push, run migrations, touch secrets or production. Never.
- Briefing in prose ("make it theme-aware") instead of a mapping table. Prose gets
  interpreted differently per batch.
- Trusting the report. Its `done` lines are claims; the check script and the diff are proof.
- Sending research to agy. Lookups are cheaper and more reliable done directly.

## Keep this skill current

When agy behaves differently from what this file says, or a better pattern turns up,
update this file and add a dated line to `LEARNINGS.md` in the same change, then commit
and push this folder (it is the public repo `spandansingh/gravity-assist`).
