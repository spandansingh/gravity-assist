---
name: gravity-assist
description: Use when handing execution work (multi-file edits, mechanical sweeps, refactors, renames, small fixes) from Claude Code to Google's Antigravity CLI (`agy`) and its Gemini models, when choosing between Gemini 4 Carbon, Neon and Hydrogen, or when an `agy -p` run fails with "no output produced", "a tool required the command permission", "authentication timed out" or "Out of credits".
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
| One file, fully specified: exact find/replace, a rename, a one-line fix | `gemini-4-hydrogen-medium` | Cheapest listed id. `gemini-3.8-flash-*` is gone from `agy models` (Dec 2026): an unknown id makes agy print the model list and edit nothing |
| Many files, exact mapping table: sweeps, token swaps, the same edit everywhere | `gemini-4-hydrogen-high` | Cheapest Gemini 4 tier, built for fast execution. Proven on a 4,600-edit sweep. Extra reasoning buys nothing when the brief decides every edit |
| Many files where agy works out the edit: a feature from a spec, a refactor, fixing failing tests | `gemini-4-neon-high` | Best agentic coding on Google's cards: Terminal-Bench 4.1 65.2% vs Hydrogen 57.0%; CursorBench 4.1 65.4%. About 2x Hydrogen's price |
| One long run across a package that Neon stalled on or lost the thread of | `gemini-4-carbon-high` | Best long-horizon rows: Agents' Last Exam 77.4% (Neon 75.8%, Hydrogen 71.6%), OSWorld-2.1 81.5% (Hydrogen 77.6%). Most expensive. Escalation only, never first |
| Design, product calls, contrast/brand judgment, review | Claude | Mistakes here repeat across every file |
| Read-only lookups ("where is X read, what is its default") | Claude, directly with grep/rg | Headless agy has no search tool (see Limits) |

**Escalate one rung, not three retries.** Hydrogen medium, then Hydrogen high, then Neon, then Carbon. When a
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
   Do not run git, commit, install or touch other files.
   Do not use any MCP tool."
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
- **Features on Neon:** split by layer into disjoint file lists (5 to 7 files each ran fine) and brief the
  contracts: types, function signatures, step order, exact user-facing text, and the existing file to copy
  each pattern from. If you are writing out the code itself, write it directly instead.
- **Pilot first:** run one small batch, read its diff, then fan out. A bad brief repeats
  across every batch.
- Keep files that another job is editing out of every brief.

## Browser tasks

agy drives Chrome through the `chrome-devtools-mcp` server. Two setups, pick one per task:

| Server | Browser | Use when | Catch |
|---|---|---|---|
| `chrome_devtools` | agy's own Chrome profile (`~/.cache/chrome-devtools-mcp/chrome-profile`) | Default. Tasks that need one or two sign-ins | The user signs in there once (it persists) |
| `chrome_everyday` | The user's own running Chrome, with all their sign-ins | The task needs an account that is only signed in there | Chrome asks "Allow" on every run; on macOS the run starts from Terminal.app |

### One-time setup

```bash
agy mcp add chrome_devtools npx -y chrome-devtools-mcp@latest
agy mcp add chrome_everyday npx -- -y chrome-devtools-mcp@latest --autoConnect   # optional
```

`chrome_devtools`: the first run opens a fresh Chrome. To sign the user in before a task,
open that profile for them; they sign in and close the window. The profile can't be open
twice: while that window stays open, an agy run hangs silently until it closes.
`open -na "Google Chrome" --args --user-data-dir="$HOME/.cache/chrome-devtools-mcp/chrome-profile" <url>`

`chrome_everyday`: the user turns on remote debugging at `chrome://inspect/#remote-debugging`
(Chrome 144+) and clicks **Allow** in Chrome each time agy connects. That prompt is Chrome's
protection: never try to get around it. Each `agy -p` run is a new connection, so put a whole
job in one run. Ask the user to turn remote debugging off when the job is done.

### Running a task

`scripts/agy-browser.sh` does it all: reads the brief file in the shell and passes it inline,
builds the per-run allow list, waits, and prints the report (last line `__DONE__ <exit>`).

```bash
bash scripts/agy-browser.sh brief.txt out.txt chrome_devtools https://console.example.com
VIA_TERMINAL=1 bash scripts/agy-browser.sh brief.txt out.txt chrome_everyday \
  https://console.example.com https://accounts.example.com
```

By hand: headless agy denies the MCP tool and every page unless allowed per run,
`--settings '{"permissions":{"allow":["mcp(<server>/*)","execute_url(https://site/*)"]}}'`.
`mcp(<server>)` without `/*` is not enough, and each site needs its own `execute_url` rule.
List only the sites the task needs (add the sign-in host when an account switch may happen),
never `--dangerously-skip-permissions`: `chrome_everyday` holds every account the user has.
Runs take minutes and print nothing until the end; run the helper in the background.

**Terminal.app is needed only for `chrome_everyday` on macOS.** `--autoConnect` reads Chrome's
`DevToolsActivePort` file in Chrome's data folder. macOS refused that read (`EPERM`) to the
agent's own shell, and a Full Disk Access grant plus an app restart did not change it: the
agent's commands ran under a separate helper app that macOS checks on its own. The same run
started with `open -a Terminal <script>.command` connected (`VIA_TERMINAL=1` does this).
`chrome_devtools` needs none of it: agy launches that Chrome itself.

### Writing a browser brief

- Name the server: "Use ONLY the chrome_everyday MCP tools. Do not run shell commands."
- Work in a NEW tab, close only that tab, never touch the user's other tabs (unless the brief
  says to leave a page open for the user).
- Check the signed-in account and the project or workspace on every page. Switch accounts only
  through the account menu, and only to an account already signed in.
- Give each stop an exact reply: a sign-in or code prompt (`NEEDS_USER_SIGN_IN`), a missing
  account (`ACCOUNT_NOT_IN_CHROME`; never click "Add account").
- The human does these and agy stops before them: passwords and codes, billing and payment,
  creating or downloading keys and secrets, pasting a secret anywhere. End the brief on the
  page where the human takes over and leave that tab open.
- Read-only first: one run that lists what exists (accounts, projects, billing state), then a
  run that changes things, with several steps in it (fewer Allow prompts) and a
  one-line-per-item report.
- When a step fails on a precondition (billing off, quota, a missing role), agy should cancel
  and report it, not work around it. The report is a claim: check the result.

## Limits found in use (headless `agy -p`)

| Symptom | Cause | What to do |
|---|---|---|
| `no output produced — a tool required the "mcp" / "execute_url" permission` | Headless mode denies MCP tools and URLs by default | Allow them per run with `--settings` (see Browser tasks) |
| `no output produced — a tool required the "command" permission` | Headless mode auto-denies shell tools. `--settings '{"permissions":{"allow":["command(...)"]}}'` did not take (v1.5.8). | Tell agy not to run commands; Claude runs the checks. Avoid `--dangerously-skip-permissions`. |
| Plan-mode lookups refuse: "no grep_search / find_by_name tools" | Headless agy has no codebase search tool | Do read-only research yourself with rg/grep; it is faster |
| `Waiting for authentication… authentication timed out` mid-sweep | Usually the account ran out of AI credits, not a sign-in problem | Run `agy` interactively once: the status bar shows `AI: Out of credits`. Fall back to a Claude subagent (Sonnet) for the rest; re-test later with `agy -p "Reply with exactly: OK" --model <id> --mode plan` |
| `Your AI credits balance is too low to continue.` / `RESOURCE_EXHAUSTED (code 429)` at the start of a run, nothing edited | Out of AI credits, reported directly (v1.5.x+ no longer shows it as an auth timeout) | Not retryable. Hand the same brief to a Claude subagent (Sonnet) inline; it applies unchanged |
| One batch in a queue exits 1, others 0 | Same credit or auth cut-off mid-run | Re-run that batch's remaining files; the guard/check output gives the list |
| Run stops making progress after the first file and never exits | Hang mid-run, not an auth prompt (no message printed) | Wrap every run in `timeout <s>`; review the files that landed and finish the rest yourself |
| Run looks dead: no output, `ps` shows no `agy -p` | Long Hydrogen runs print nothing until they exit; the process name may not match your grep | Watch `git status` and the task exit notice. Kill only by the exact PID of a run you mean to stop: a pattern kill can stop a run that is mid-edit and leave a half-moved block |
| `error: interrupted` at the timeout with zero files edited | One long brief for a whole feature (new files plus edits to several existing ones) | Split it to one or two files per run, or write it directly when the brief already spells out the code |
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
