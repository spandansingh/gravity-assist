# Learnings

Dated notes from real use. Newest first. Each one should also be reflected in SKILL.md.

- **2026-11-28** — Gemini 4 now has three tiers in `agy models`: Hydrogen, Neon, Carbon
  (`-low/-medium/-high`; Neon and Hydrogen also `-xhigh`), plus Argon and
  `gemini-pro-orchestrator*`. Google's model cards: Neon leads agentic coding (Terminal-Bench
  4.1 65.2% vs Hydrogen 57.0%), Carbon leads long-horizon rows (Agents' Last Exam 77.4%,
  OSWorld-2.1 81.5%) but reports Terminal-Bench 4.0, so that row isn't comparable. Reported
  price order: Hydrogen < Neon (~2x) < Carbon. Headless `Reply with exactly: OK` probe in
  plan mode: Hydrogen 19 s, Neon 24 s, Carbon ~75 s (first call of the session, may include
  a cold start). Routing changed: Hydrogen for exact-mapping sweeps, Neon when agy has to
  work out the edit, Carbon as the last escalation only. Neon and Carbon not yet run on a
  real edit brief; pilot first.

- **2026-11-14** — Skill test: a fresh agent with only this skill renamed a function across
  3 files via Hydrogen, briefed in the 4-part format, verified with grep + diff, and
  committed itself. It put the brief in `/tmp`; briefs now go inside the repo.
- **2026-11-14** — Headless `agy -p` has no codebase search tool and auto-denies shell
  commands, so read-only research ("where is this env var read, what is its default")
  failed twice. Doing the lookup directly with grep took one command. Research stays with
  Claude.
- **2026-11-14** — A permission allow-rule via `--settings` (`command(node scripts/x.mjs*)`)
  did not stop the "command permission" denial in v1.5.8. Briefs now forbid shell commands
  and the orchestrator runs every check.
- **2026-11-13** — A 4,600-edit colour sweep across ~300 files: 30 batches of ~12 files,
  three parallel queues, Gemini 4 Hydrogen. Pilot batch of 4 files first; ~2–5 min per batch.
  Exact mapping table in a repo file kept results consistent across batches.
- **2026-11-13** — Mid-sweep failures printed "authentication timed out". The interactive
  status bar showed `AI: Out of credits`. Credits came back later; a one-line `Reply OK`
  probe confirms before resuming.
- **2026-11-13** — Gemini 3.8 Flash handled two exact one-line JSX edits correctly in one
  run; fine for fully specified edits.
- **2026-11-18** — A Flash run on a 3-file brief finished the first file in about a minute,
  then sat for over 10 minutes with no output and no further edits until it was stopped.
  A second Flash run (2 JSON files) wrapped in `timeout 240` finished normally. Always run
  headless agy under `timeout`, and when one file's diff lands but the rest don't move,
  review what landed and finish the rest yourself.
- 2026-11-21: Flash (`gemini-3.8-flash-medium`) applied a 4-file exact-edit brief correctly but printed nothing (exit 0), not even the requested report lines. Don't treat empty output as failure; read the diff.
- 2026-11-21: Hydrogen (`gemini-4-hydrogen-high`) printed the requested report lines with each path wrapped as a markdown link to an absolute `file://` URL (`[path](file:///…) — done`). Match on `— done` rather than a line starting with the path. Flash printed plain paths. Six briefs across both models (1–8 files, exact before/after blocks) all landed exactly as written.
- 2026-11-26: Flash (`gemini-3.8-flash-medium`) given `-p "Follow <brief>.md exactly."` failed twice with `no output produced — a tool required the "command" permission`: it reached for a shell tool to read the brief file, even with "you have NO shell" at the top of the brief. The same brief passed inline in `-p` landed first try. Hydrogen read a brief file fine the same day. Keep Flash briefs inline.
- 2026-11-26: an inline `-p '...'` brief broke on an apostrophe in its text (`parse error near ')'`). Load inline briefs through a quoted heredoc so no quote or `$` in the text matters: `P=$(cat <<'MD' ... MD)` then `agy -p "$P"`.
- 2026-11-26: Hydrogen given `-p "Follow <brief>.md exactly."` (7 files, rule "do not run any shell command" in the brief) also failed with `no output produced — a tool required the "command" permission`, with zero edits landed. So a brief file is not safe for Hydrogen either: pass every brief inline (quoted heredoc), or do small exact edits directly.
- 2026-11-27: two Hydrogen runs in parallel (disjoint files, 7-8 files each) both landed, but took well over 10 minutes and printed nothing until the end. A `ps | grep "agy -p"` check found nothing while they were running (the binary's command line didn't match the pattern), so they looked dead. Killing by model name (`pkill -f gemini-4-hydrogen`) then killed a real run mid-edit and left a half-moved block. Before deciding a run died, check `git status` for edits landing and wait for the background task's exit notice; never kill by a pattern that also matches the run you want to keep.
- 2026-11-28: agy drove a browser headless through the `chrome_devtools` MCP once allowed per run: `--settings '{"permissions":{"allow":["mcp(chrome_devtools/*)","execute_url(<site>/*)"]}}'`. `mcp(chrome_devtools)` alone still failed; after the MCP rule, each URL needed its own `execute_url` rule. Flash read a test page correctly.
- 2026-11-28: `chrome-devtools-mcp --autoConnect` (user's everyday Chrome) failed from an agent's shell with `EPERM` on `DevToolsActivePort`; a Full Disk Access grant to the agent's helper app plus a restart did not help. The same agy run launched through `open -a Terminal <script>.command` connected (output appended to a file and read back).
- 2026-11-28: a full cloud-console setup ran through agy in the user's everyday Chrome (`chrome_everyday`, started from Terminal.app): a read-only listing of projects, an account switch through the avatar menu, enabling an API, creating a service account with one role, and a stop on its Keys tab. Chrome asked to Allow on every run, so one run per job. agy cancelled an Enable that needed billing and reported it instead of touching billing. Added `scripts/agy-browser.sh`.
- 2026-11-28: an agy `chrome_devtools` run hung with no output while a Chrome window opened by hand on the same profile (for the user to sign in) was still open; it finished as soon as that window closed.
- 2026-12-06: `gemini-3.8-flash-medium` no longer appears in `agy models`; a run with it printed the model list and edited nothing. Small exact edits now go to `gemini-4-hydrogen-medium`. Also: a brief that puts an apostrophe inside a single-quoted TS string ("SKU's") gets copied literally and breaks the file, so write replacement text without apostrophes when the target is a quoted string.
- 2026-12-08: an edit run ended with "no output produced — a tool required the mcp permission" and created nothing, although the task needed no MCP. Adding "Do not use any MCP tool" to the rules part of the brief stopped it in later runs.
- 2026-12-12: an out-of-credits run now fails at once with `Your AI credits balance is too low to continue.` and `RESOURCE_EXHAUSTED (code 429)`, retryable false, instead of an authentication timeout mid-run. The exact-edit brief worked unchanged as a Sonnet subagent prompt.
- 2026-12-23: one Neon-high run with a long brief (two new files plus edits to three existing ones) hit the 10 minute timeout, printed `error: interrupted` and left zero edits. A brief that already specifies the code that closely is faster to write directly; otherwise split it to one or two files per run.
- 2026-12-24: two Neon-high runs side by side on disjoint files (5 and 7 files, one new feature split into server and screen) both finished inside the 10 minute timeout and typechecked first time. The brief gave types, function contracts, order of steps and user-facing text, and named the existing file to copy each pattern from, not the code itself. Review still found two bugs, both from the brief, plus one wrong test query. So size alone is not the limit: contracts work, near-complete code in the brief does not.
