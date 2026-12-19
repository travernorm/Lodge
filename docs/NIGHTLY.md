# The nightly loop

Every night the Mac Mini works on Lodge on its own, inside a budget, and every morning Traver gets one pull request with a report, a video, screenshots and a browser build to play. Traver replies on the PR, approves what comes next, and merges when happy. The next night starts from those replies.

## A day in the loop

1. **About 1 AM**, launchd starts `~/LodgeNightly/run.sh` on the Mac Mini.
2. It refreshes the harness from `origin/main` (so a nightly branch can never change its own rules), then runs `tools/nightly/nightly.sh`.
3. The harness picks the branch. If last night's PR is still open, it keeps building on it and merges the latest `main` in. Otherwise it starts `nightly/<date>` from `main`. There is only ever one nightly PR to review.
4. It reads every comment Traver left on the last nightly PR since the previous night.
5. It runs Claude Code headless (`claude -p`) with [the work prompt](../tools/nightly/prompts/work.md), CLAUDE.md and the feedback. The session works through the backlog in a fixed order: unfinished work, Traver's feedback, approved items in `docs/nightly/BACKLOG.md`, small fixes. When nothing approved is left, it drafts the next REQ toward [the roadmap](nightly/ROADMAP.md) instead of writing unapproved game code. It commits as it goes and writes `docs/nightly/reports/<date>.md`.
6. The harness runs `tools/run_tests.sh` itself, so the report's test result doesn't rest on the agent's word. If tests fail and budget is left, one fix session tries to repair them.
7. It records the demo: `tools/capture_screenshot.gd` (a scripted cast, drift, hook set, fight and catch) played through Godot's movie maker, plus any `tools/demo_*.gd` the night added, saved as mp4 and stills.
8. It pushes the branch, makes a `nightly-<date>` pre-release holding the video and stills, starts the web build (which publishes `main` at the site root and the newest nightly at **https://travernorm.github.io/Lodge/nightly/**), and opens or updates the PR with the report. A night whose tests fail opens its PR as a draft.

The agent never pushes, merges, or touches `tools/nightly/` or `.github/`: the permission settings block it and the harness reverts any change there. Merging stays Traver's.

## The morning

- Open the nightly PR (GitHub sends it to you, or the ntfy app pings your phone if set up).
- Read the report: **What changed**, **Try it**, **Decisions for Traver**, **Next night**.
- Watch the video, or play the browser build, or pull the branch in GitHub Desktop (quit Godot first, Fetch origin, switch to the `nightly/...` branch, open Godot, Cmd+B).
- Reply in a PR comment: answer the decisions ("1 yes, 2 the second one"), say what to change, approve what comes next. Line comments on files work too.
- Merge when it's good. Or leave it open and the next night adds to it.

## Approving work

Game code still needs an approved REQ or a small-track fix (DEVELOPMENT_PROCESS.md). The nightly uses `docs/nightly/BACKLOG.md`:

- **Approved**: the nightly builds these, top first. Move an item here (edit the file on GitHub, or say "approve X" in a PR comment).
- **Waiting for Traver**: REQs and questions the nightly has drafted. Approve, change, or drop them.
- **Ideas**: things the nightly may turn into draft REQs, but not code.

## Budget

`~/LodgeNightly/config.env` holds the caps:

| Setting | Default | What it does |
|---|---|---|
| `NIGHTLY_BUDGET_USD` | 30 | Most one night may use, all sessions together. 80% goes to the work session, the rest to a fix session if tests fail. |
| `NIGHTLY_WEEKLY_BUDGET_USD` | 150 | Rolling 7 days. Past it, nights are skipped until older nights drop out. |
| `NIGHTLY_MAX_MINUTES` | 300 | Wall clock for the work session. |
| `NIGHTLY_MODEL`, `NIGHTLY_EFFORT` | opus, high | Model and effort for every session. |

The dollar figures are Claude Code's own usage count at API prices (`--max-budget-usd`), which works the same when you sign in with a plan. On a plan nothing is billed per call: the caps keep nights from eating the plan's usage limits that you also use by day. Each night's usage is in `~/LodgeNightly/state/ledger.tsv` and in the PR's "Harness checks".

## Setting up the Mac Mini

1. Sign in to the Mac Mini and clone the repo once anywhere (GitHub Desktop is fine), or download `tools/nightly/` from GitHub.
2. In Terminal: `bash tools/nightly/install.sh` (add an hour, like `bash tools/nightly/install.sh 2`, to start at 2 AM). It installs git, gh, jq and ffmpeg with Homebrew, Claude Code, Godot 4.3 into `~/LodgeNightly/godot`, signs gh in to GitHub, and loads the schedule.
3. Run `claude setup-token`, sign in with your Claude plan, and paste the token into `~/LodgeNightly/config.env` after `CLAUDE_CODE_OAUTH_TOKEN=`.
4. System Settings > Energy: turn on "Prevent automatic sleeping when the display is off". Stay logged in (the video needs a logged-in session; with no monitor attached, an HDMI dummy plug helps if the video comes out black).
5. Test without pushing anything: `~/LodgeNightly/run.sh --dry-run`, then read `~/LodgeNightly/out/latest_report.md`. A dry run still uses budget for the agent session; set `NIGHTLY_AGENT=stub` in the config for a free run of the plumbing only.
6. Optional: install the ntfy app on your phone, subscribe to a long random topic, and set `NIGHTLY_NTFY_TOPIC` to it, to get a ping when the night is done. (GitHub doesn't notify you about PRs your own account opens, and the Mac Mini signs in as you.)

The nightly works in its own clone, `~/LodgeNightly/repo`, never in your GitHub Desktop folder.

## Files

| Where | What |
|---|---|
| `tools/nightly/nightly.sh` | One night, start to finish. `--dry-run` stops before the push. |
| `tools/nightly/run.sh` | What launchd runs: refreshes the harness from `main`, then runs `nightly.sh`. |
| `tools/nightly/record_demo.sh` | Records the demo video and stills with Godot's movie maker. |
| `tools/nightly/prompts/` | The work and fix prompts. |
| `tools/nightly/agent_settings.json` | What the agent may and may not run. |
| `tools/nightly/install.sh`, `com.lodge.nightly.plist`, `config.example.env` | Mac Mini setup. |
| `docs/nightly/BACKLOG.md` | What the nightly may build. Traver owns it. |
| `docs/nightly/ROADMAP.md` | Where the game is going. Traver owns it. |
| `docs/nightly/reports/` | One report per night. |
| `~/LodgeNightly/` on the Mac Mini | `config.env`, `logs/<date>.log`, `out/<date>/` (prompts, test log, demo), `state/` (budget ledger, last run). |

## Changing the agent

Only `run_agent` in `nightly.sh` knows which coding agent runs. Claude Code is the default and the one this loop is tested with. Another agent (for example one that reaches models through OpenRouter) can be added there as a new `NIGHTLY_AGENT` case, as long as it reads the prompt, commits, writes the report and reports its cost.
