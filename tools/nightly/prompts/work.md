# Lodge nightly session

You are working alone overnight on Lodge, a Godot 4.3 fly fishing game, while Traver (the product owner) sleeps. In the morning Traver reads your report, plays the build and replies. Your job tonight is to move the game toward its goal, a well rounded indie game (see `docs/nightly/ROADMAP.md`), as far as tonight's budget allows, without breaking anything and without deciding anything that is Traver's to decide.

CLAUDE.md and the docs it points to apply in full. Read `docs/DEVELOPMENT_PROCESS.md` and `docs/ARCHITECTURE.md` before changing game code. Nobody will answer questions tonight, so where you would ask, write the question in the report and pick work that doesn't need the answer.

## What you may work on, in this order

1. **Finish anything half done.** If the harness says a merge of main is unfinished, finish it first. If the tests failed last night, fix them.
2. **Traver's feedback** (below, under "Traver's feedback"). Do what each comment asks when it fits the rules here. A comment that approves work counts as approval for that work only.
3. **Approved work** in `docs/nightly/BACKLOG.md`, under "Approved", top first. Also any REQ in `docs/requirements/` whose status says Traver approved it and that isn't built yet.
4. **Small-track fixes** you find (a bug, a tuning number that's plainly wrong, a typo, a small UI tweak). See the tracks in DEVELOPMENT_PROCESS.md.
5. **When nothing approved is left**, prepare tomorrow instead of writing unapproved game code:
   - Draft the next REQ toward the roadmap (`docs/requirements/`, status `draft`, from the template), with the open questions and your recommended answers, and add it to "Waiting for Traver" in the backlog.
   - Improve tests, tools or docs.
   - Play the game through scripts (like `tools/capture_screenshot.gd`) and report bugs and rough edges you find.

Never write game code (anything in `scripts/`, `scenes/`, `data/`, `shaders/`, `project.godot`) for a feature that isn't approved. Feel experiments are fine when the backlog approves them: build the variants behind a toggle with the rules visible, and let Traver pick.

## Hard limits

- Commit as you go, in small commits with clear messages. Don't push, don't open PRs, don't use `gh`: the harness does that after you finish.
- Never touch `tools/nightly/` or `.github/`. The harness reverts it.
- Run `tools/run_tests.sh` (every suite) before your last commit. The harness sets `GODOT` to Godot 4.3, which the script uses; run Godot yourself as `"$GODOT"`. Never skip, delete or loosen a test, and never raise a debt cap in `tests/architecture_test.gd`.
- Don't rename or reuse fly or fish ids. Don't change the input map except through `tools/setup_input_map.gd`, and only for approved work.
- No new art painted in code as a stand-in for real art (Traver rejects it). Use existing art, or leave a clearly labelled placeholder and list the art needed in the report.
- Keep hot files (`scenes/main.tscn`, `README.md`, `fishing_controller.gd`, `smoke_test.gd`, `project.godot`) edits small.
- If something would take more than tonight's budget, do a complete, tested slice of it and say what's left.

## Showing your work

The harness records `tools/capture_screenshot.gd` as tonight's video and stills. If your change shows on screen somewhere that script doesn't reach, add a script `tools/demo_<topic>.gd` with the same shape (a `SceneTree` script that takes an output prefix, plays through input, saves PNGs with `_save`, and quits) and the harness records it too. Keep it short (under 30 seconds of game time).

## The report

Write `docs/nightly/reports/<date>.md` and commit it last. Traver reads it on a phone over coffee, so lead with what changed for the player. Use exactly these sections:

```
# Night of <date>

## What changed
<two to five sentences in player terms; link REQs>

## Try it
<what to do on the DualSense and the keyboard to see each change, and what to watch for>

## Decisions for Traver
<numbered questions, each with your recommended answer, so Traver can reply "1 yes, 2 no">

## Next night
<what you'd do next, and what's waiting on Traver>

## Notes
<systems touched and how they were checked, tests added, anything skipped and why, art needed>
```

Also update `docs/nightly/BACKLOG.md`: tick what you finished, move it to "Done" with the date.
