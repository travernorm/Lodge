#!/usr/bin/env bash
# Lodge nightly loop: one night of independent work on the game, run by launchd
# on the Mac Mini. See docs/NIGHTLY.md for what it does and how to set it up.
#
#   nightly.sh            a real night: work, test, record, push, open the PR
#   nightly.sh --dry-run  everything up to the push, nothing leaves the machine
#
# It runs from a copy of tools/nightly taken from origin/main (see run.sh), so
# a nightly branch can never change the harness that runs it. Written for the
# bash 3.2 that ships with macOS.

set -u
DRY_RUN=0
[ "${1:-}" = "--dry-run" ] && DRY_RUN=1

HARNESS_DIR="$(cd "$(dirname "$0")" && pwd)"
NIGHTLY_HOME="${NIGHTLY_HOME:-$HOME/LodgeNightly}"
CONFIG="${NIGHTLY_CONFIG:-$NIGHTLY_HOME/config.env}"
# shellcheck disable=SC1090
[ -f "$CONFIG" ] && { set -a; . "$CONFIG"; set +a; }

# Defaults; config.env overrides any of them.
: "${NIGHTLY_REPO:=travernorm/Lodge}"
: "${NIGHTLY_OWNER:=travernorm}"
: "${NIGHTLY_MODEL:=opus}"
: "${NIGHTLY_EFFORT:=high}"
: "${NIGHTLY_BUDGET_USD:=30}"          # one night, all agent calls together
: "${NIGHTLY_WEEKLY_BUDGET_USD:=150}"  # rolling 7 days; a night is skipped past it
: "${NIGHTLY_MAX_MINUTES:=300}"        # wall clock for the work session
: "${NIGHTLY_FIX_MINUTES:=60}"         # wall clock for the fix session
: "${NIGHTLY_AGENT:=claude}"           # claude | stub (stub makes a tiny commit, for testing)
: "${NIGHTLY_GODOT:=$NIGHTLY_HOME/godot/Godot.app/Contents/MacOS/Godot}"
: "${NIGHTLY_RECORD_DEMO:=1}"
: "${NIGHTLY_NTFY_TOPIC:=}"            # optional: push a phone notification via ntfy.sh

REPO_DIR="$NIGHTLY_HOME/repo"
STATE_DIR="$NIGHTLY_HOME/state"
DATE="$(date +%Y-%m-%d)"
OUT="$NIGHTLY_HOME/out/$DATE"
LEDGER="$STATE_DIR/ledger.tsv"   # epoch <tab> date <tab> phase <tab> cost_usd
mkdir -p "$STATE_DIR" "$OUT" "$NIGHTLY_HOME/logs"
LOG="$NIGHTLY_HOME/logs/$DATE.log"
exec >>"$LOG" 2>&1
START_EPOCH="$(date +%s)"

say() { echo "[$(date '+%H:%M:%S')] $*" >&2; }
die() { say "STOPPED: $*"; notify "Lodge nightly stopped: $*"; exit 1; }

notify() {
	[ -n "$NIGHTLY_NTFY_TOPIC" ] && [ "$DRY_RUN" = 0 ] &&
		curl -s -m 20 -d "$1" "https://ntfy.sh/$NIGHTLY_NTFY_TOPIC" >/dev/null
	return 0
}

# Runs a command with a wall-clock limit (macOS has no `timeout`).
with_timeout() {
	local secs="$1"
	shift
	perl -e 'alarm shift; exec @ARGV or die "exec: $!"' "$secs" "$@"
}

# Sum of ledger costs over the last 7 days.
spent_this_week() {
	local since=$(($(date +%s) - 7 * 86400))
	[ -f "$LEDGER" ] || { echo 0; return; }
	awk -F'\t' -v s="$since" '$1 >= s { t += $4 } END { printf "%.2f", t + 0 }' "$LEDGER"
}

record_cost() { # phase cost
	printf '%s\t%s\t%s\t%s\n' "$(date +%s)" "$DATE" "$1" "$2" >>"$LEDGER"
}

# ---------------------------------------------------------------- lock + budget

LOCK="$STATE_DIR/lock"
if ! mkdir "$LOCK" 2>/dev/null; then
	say "Another night is still running (or $LOCK was left behind). Skipping."
	exit 0
fi
trap 'rmdir "$LOCK" 2>/dev/null' EXIT

say "== Lodge nightly $DATE (dry run: $DRY_RUN)"
WEEK_SPENT="$(spent_this_week)"
LEFT_THIS_WEEK="$(awk -v w="$NIGHTLY_WEEKLY_BUDGET_USD" -v s="$WEEK_SPENT" 'BEGIN { printf "%.2f", w - s }')"
TONIGHT="$(awk -v n="$NIGHTLY_BUDGET_USD" -v l="$LEFT_THIS_WEEK" 'BEGIN { printf "%.2f", (l < n ? l : n) }')"
say "Spent this week: \$$WEEK_SPENT of \$$NIGHTLY_WEEKLY_BUDGET_USD. Tonight's budget: \$$TONIGHT."
if awk -v t="$TONIGHT" 'BEGIN { exit !(t < 2) }'; then
	notify "Lodge nightly skipped $DATE: the weekly budget is used up (\$$WEEK_SPENT)."
	die "weekly budget used up"
fi

for tool in git gh jq perl; do
	command -v "$tool" >/dev/null || die "$tool is not installed (run tools/nightly/install.sh)"
done
[ "$NIGHTLY_AGENT" = stub ] || command -v claude >/dev/null || die "claude is not installed"
[ -x "$NIGHTLY_GODOT" ] || die "Godot 4.3 not found at $NIGHTLY_GODOT"

# ---------------------------------------------------------------- the work clone

# The nightly works in its own clone, never in the GitHub Desktop folder.
if [ ! -d "$REPO_DIR/.git" ]; then
	git clone "https://github.com/$NIGHTLY_REPO.git" "$REPO_DIR" || die "clone failed"
fi
cd "$REPO_DIR" || die "no repo"
git fetch origin --prune --quiet || die "fetch failed"
git merge --abort 2>/dev/null
git reset --hard --quiet
git clean -fdq -e .godot

# The most recent nightly PR, open or not, decides where tonight starts.
LAST_PR_JSON="$(gh api "repos/$NIGHTLY_REPO/pulls?state=all&sort=created&direction=desc&per_page=30" \
	--jq '[.[] | select(.head.ref | startswith("nightly/"))][0] // empty')"
PR_NUMBER=""
PR_STATE="none"
if [ -n "$LAST_PR_JSON" ]; then
	LAST_NUMBER="$(echo "$LAST_PR_JSON" | jq -r .number)"
	LAST_BRANCH="$(echo "$LAST_PR_JSON" | jq -r .head.ref)"
	if [ "$(echo "$LAST_PR_JSON" | jq -r .state)" = open ]; then
		PR_STATE="open"
	elif [ "$(echo "$LAST_PR_JSON" | jq -r .merged_at)" != null ]; then
		PR_STATE="merged"
	else
		PR_STATE="closed without merging"
	fi
fi

MERGE_NOTE="Started fresh from the latest main."
if [ "$PR_STATE" = open ]; then
	# Keep building on the open PR, so there's only ever one nightly PR to review.
	PR_NUMBER="$LAST_NUMBER"
	BRANCH="$LAST_BRANCH"
	git checkout -q -B "$BRANCH" "origin/$BRANCH" || die "can't check out $BRANCH"
	if git merge --no-edit -q origin/main; then
		MERGE_NOTE="Continued PR #$PR_NUMBER and merged the latest main in cleanly."
	else
		MERGE_NOTE="Continued PR #$PR_NUMBER. Merging the latest main in CONFLICTED and is left half done: finish that merge first (see CLAUDE.md for project.godot and .tscn conflicts)."
	fi
else
	BRANCH="nightly/$DATE"
	git checkout -q -B "$BRANCH" origin/main || die "can't branch from main"
fi
BASE_SHA="$(git rev-parse HEAD)"
say "Branch $BRANCH at $BASE_SHA. $MERGE_NOTE"

# ---------------------------------------------------------------- Traver's feedback

LAST_RUN="$(cat "$STATE_DIR/last_run_iso" 2>/dev/null || echo 1970-01-01T00:00:00Z)"
FEEDBACK="$OUT/feedback.md"
: >"$FEEDBACK"
if [ -n "${LAST_NUMBER:-}" ]; then
	{
		echo "Last nightly PR: #$LAST_NUMBER ($LAST_BRANCH), now $PR_STATE."
		echo
		echo "Comments from $NIGHTLY_OWNER since the last night ($LAST_RUN), oldest first:"
		echo
		{
			gh api "repos/$NIGHTLY_REPO/issues/$LAST_NUMBER/comments?per_page=100" \
				--jq ".[] | select(.user.login == \"$NIGHTLY_OWNER\" and .created_at > \"$LAST_RUN\") | \"\(.created_at)\t- On the PR: \(.body)\""
			gh api "repos/$NIGHTLY_REPO/pulls/$LAST_NUMBER/comments?per_page=100" \
				--jq ".[] | select(.user.login == \"$NIGHTLY_OWNER\" and .created_at > \"$LAST_RUN\") | \"\(.created_at)\t- On \(.path) line \(.line // .original_line): \(.body)\""
			gh api "repos/$NIGHTLY_REPO/pulls/$LAST_NUMBER/reviews?per_page=100" \
				--jq ".[] | select(.user.login == \"$NIGHTLY_OWNER\" and .submitted_at > \"$LAST_RUN\" and .body != \"\") | \"\(.submitted_at)\t- Review (\(.state)): \(.body)\""
		} | sort | cut -f2-
	} >>"$FEEDBACK"
fi
grep -q '^- ' "$FEEDBACK" || echo "(No new comments.)" >>"$FEEDBACK"

# ---------------------------------------------------------------- the agent

# run_agent <phase> <prompt file> <budget usd> <minutes>
# The only place that knows which coding agent runs. Records the cost.
run_agent() {
	local phase="$1" prompt="$2" budget="$3" minutes="$4" json="$OUT/$1.json"
	say "Agent: $phase (budget \$$budget, $minutes min)"
	case "$NIGHTLY_AGENT" in
	claude)
		GODOT="$NIGHTLY_GODOT" with_timeout $((minutes * 60)) claude -p \
			--model "$NIGHTLY_MODEL" --effort "$NIGHTLY_EFFORT" \
			--permission-mode dontAsk --settings "$HARNESS_DIR/agent_settings.json" \
			--max-budget-usd "$budget" --output-format json \
			<"$prompt" >"$json" 2>"$OUT/$phase.stderr"
		;;
	stub)
		mkdir -p docs/nightly/reports
		printf '# Night of %s (stub)\n\n## What I did\n\nStub run: no agent.\n' "$DATE" >"docs/nightly/reports/$DATE.md"
		git add docs/nightly/reports && git commit -qm "Nightly stub report $DATE"
		echo '{"total_cost_usd":0,"num_turns":0,"is_error":false,"result":"stub"}' >"$json"
		;;
	*) die "unknown NIGHTLY_AGENT $NIGHTLY_AGENT" ;;
	esac
	local code=$?
	local cost
	cost="$(jq -r '.total_cost_usd // 0' "$json" 2>/dev/null || echo 0)"
	record_cost "$phase" "$cost"
	say "Agent $phase exited $code, cost \$$cost, turns $(jq -r '.num_turns // "?"' "$json" 2>/dev/null)"
	echo "$cost"
}

tonight_prompt() { # extra lines appended to a prompt
	cat <<EOF

---

## Tonight

- Date: $DATE
- Branch: \`$BRANCH\` (the harness pushes it; you only commit)
- Nightly PR: $([ -n "$PR_NUMBER" ] && echo "#$PR_NUMBER, open, you are adding to it" || echo "a new one will be opened from your work")
- $MERGE_NOTE
- Budget for this session: \$$1, about $2 minutes. Leave room to write the report.
- Write tonight's report to \`docs/nightly/reports/$DATE.md\`.

## Traver's feedback since the last night

$(cat "$FEEDBACK")
EOF
}

cat "$HARNESS_DIR/prompts/work.md" >"$OUT/work_prompt.md"
WORK_BUDGET="$(awk -v t="$TONIGHT" 'BEGIN { printf "%.2f", t * 0.8 }')"
tonight_prompt "$WORK_BUDGET" "$NIGHTLY_MAX_MINUTES" >>"$OUT/work_prompt.md"
SPENT="$(run_agent work "$OUT/work_prompt.md" "$WORK_BUDGET" "$NIGHTLY_MAX_MINUTES" | tail -1)"

# Guard: the agent may not change the harness, CI, or anything outside the repo's work.
guard_paths() {
	local touched
	touched="$({ git diff --name-only "$BASE_SHA" -- tools/nightly .github; git status --porcelain -- tools/nightly .github | cut -c4-; } | sort -u)"
	if [ -n "$touched" ]; then
		say "Reverting changes to protected paths: $touched"
		git rm -rqf -- tools/nightly .github >/dev/null 2>&1
		git checkout -q "$BASE_SHA" -- tools/nightly .github 2>/dev/null
		git add -A tools/nightly .github
		git commit -qm "Nightly: undo changes to the harness and CI (protected)" || true
		GUARD_NOTE="The harness undid changes to protected paths (tools/nightly, .github): $(echo $touched)."
	fi
}
commit_leftovers() {
	if [ -n "$(git status --porcelain)" ]; then
		git add -A
		git commit -qm "Nightly: work left uncommitted at the end of the session" || true
		LEFTOVER_NOTE="The session ended with uncommitted changes; the harness committed them as they were."
	fi
}
GUARD_NOTE=""
LEFTOVER_NOTE=""
if [ -f .git/MERGE_HEAD ]; then
	git merge --abort
	MERGE_NOTE="$MERGE_NOTE The session didn't finish that merge, so it was undone; main still needs merging in."
fi
guard_paths
commit_leftovers

# ---------------------------------------------------------------- independent checks

run_tests() {
	say "Running tools/run_tests.sh"
	GODOT="$NIGHTLY_GODOT" with_timeout 1800 tools/run_tests.sh >"$OUT/tests.log" 2>&1
}
TESTS_OK=0
run_tests && TESTS_OK=1
FIXED_NOTE=""
if [ "$TESTS_OK" = 0 ]; then
	LEFT="$(awk -v t="$TONIGHT" -v s="$SPENT" 'BEGIN { printf "%.2f", t - s }')"
	if awk -v l="$LEFT" 'BEGIN { exit !(l >= 2) }'; then
		{
			cat "$HARNESS_DIR/prompts/fix.md"
			echo
			echo '```'
			tail -80 "$OUT/tests.log"
			echo '```'
			tonight_prompt "$LEFT" "$NIGHTLY_FIX_MINUTES"
		} >"$OUT/fix_prompt.md"
		run_agent fix "$OUT/fix_prompt.md" "$LEFT" "$NIGHTLY_FIX_MINUTES" >/dev/null
		guard_paths
		commit_leftovers
		run_tests && TESTS_OK=1 && FIXED_NOTE="Tests failed after the work session; a fix session made them pass."
	fi
fi
TEST_SUMMARY="$(grep -E '^Passed: ' "$OUT/tests.log" | tail -1)"
[ -n "$TEST_SUMMARY" ] || TEST_SUMMARY="(the test run printed no summary; see the log)"
say "Tests: $TEST_SUMMARY (ok=$TESTS_OK)"

# ---------------------------------------------------------------- demo recording

DEMO_FILES=""
if [ "$NIGHTLY_RECORD_DEMO" = 1 ]; then
	say "Recording the demo"
	if with_timeout 600 "$HARNESS_DIR/record_demo.sh" "$REPO_DIR" "$OUT/demo" "$NIGHTLY_GODOT" >"$OUT/demo.log" 2>&1; then
		DEMO_FILES="$(ls -tr "$OUT/demo" 2>/dev/null | grep -E '\.(mp4|png)$')"
	else
		say "Demo recording failed (see $OUT/demo.log); carrying on."
	fi
fi

# ---------------------------------------------------------------- the report

REPORT_FILE="docs/nightly/reports/$DATE.md"
NEW_COMMITS="$(git rev-list --count "$BASE_SHA..HEAD")"
COST_TONIGHT="$(awk -F'\t' -v d="$DATE" '$2 == d { t += $4 } END { printf "%.2f", t + 0 }' "$LEDGER")"
MINUTES=$((($(date +%s) - START_EPOCH) / 60))
TAG="nightly-$DATE"
ASSET_BASE="https://github.com/$NIGHTLY_REPO/releases/download/$TAG"
OWNER_LC="$(echo "${NIGHTLY_REPO%%/*}" | tr 'A-Z' 'a-z')"
PAGES_URL="https://$OWNER_LC.github.io/${NIGHTLY_REPO#*/}/nightly/"

BODY="$OUT/pr_body.md"
{
	echo "<!-- lodge-nightly -->"
	if [ -f "$REPORT_FILE" ]; then
		cat "$REPORT_FILE"
	else
		echo "# Night of $DATE"
		echo
		echo "The agent wrote no report tonight. See the commits below and the harness log on the Mac Mini ($LOG)."
	fi
	echo
	echo "## Harness checks"
	echo
	if [ "$TESTS_OK" = 1 ]; then echo "- ✅ All tests pass: $TEST_SUMMARY"; else echo "- ❌ **Tests fail**: $TEST_SUMMARY. Don't merge; reply here and tomorrow night starts by fixing it."; fi
	[ -n "$FIXED_NOTE" ] && echo "- $FIXED_NOTE"
	[ -n "$GUARD_NOTE" ] && echo "- ⚠️ $GUARD_NOTE"
	[ -n "$LEFTOVER_NOTE" ] && echo "- ⚠️ $LEFTOVER_NOTE"
	echo "- $MERGE_NOTE"
	echo "- $NEW_COMMITS new commits, $MINUTES minutes, \$$COST_TONIGHT of \$$TONIGHT tonight (\$$(spent_this_week) of \$$NIGHTLY_WEEKLY_BUDGET_USD this week)."
	echo
	echo "## Demo"
	echo
	echo "- Play tonight's build in the browser: $PAGES_URL (ready a few minutes after this PR opens)"
	if echo "$DEMO_FILES" | grep -q 'demo.mp4'; then echo "- Video of a scripted catch: [demo.mp4]($ASSET_BASE/demo.mp4)"; fi
	for f in $DEMO_FILES; do
		case "$f" in *.png) echo "![${f%.png}]($ASSET_BASE/$f)" ;; esac
	done
	echo
	echo "## Give feedback"
	echo
	echo "Comment on this PR (from your phone is fine). Tomorrow night reads every comment you leave before it starts. Approve new work by moving it to **Approved** in \`docs/nightly/BACKLOG.md\` on main, or just say so in a comment. Merging is always yours."
	echo
	echo "To play it in Godot: quit Godot, then in GitHub Desktop Fetch origin, switch to the \`$BRANCH\` branch, open Godot and press Cmd+B."
	echo
	echo "## Commits"
	echo
	git log --reverse --format='- %s' "$BASE_SHA..HEAD"
	echo
	echo "🤖 Generated with [Claude Code](https://claude.com/claude-code) by the Lodge nightly loop."
} >"$BODY"
cp "$BODY" "$NIGHTLY_HOME/out/latest_report.md"

if [ "$NEW_COMMITS" = 0 ]; then
	say "No new commits tonight."
fi

if [ "$DRY_RUN" = 1 ]; then
	say "Dry run: not pushing. Report at $BODY"
	exit 0
fi

# ---------------------------------------------------------------- publish

if [ "$NEW_COMMITS" != 0 ]; then
	pushed=0
	for wait in 0 2 4 8 16; do
		sleep "$wait"
		git push -q -u origin "$BRANCH" && pushed=1 && break
	done
	[ "$pushed" = 1 ] || die "push failed"
	HEAD_SHA="$(git rev-parse HEAD)"

	# A pre-release per night holds the demo files and marks the build to publish.
	REL_ID="$(gh api -X POST "repos/$NIGHTLY_REPO/releases" -f tag_name="$TAG" -f target_commitish="$HEAD_SHA" \
		-f name="Nightly $DATE" -F prerelease=true -f body="Nightly build for $DATE on \`$BRANCH\`." --jq .id 2>/dev/null)"
	if [ -n "$REL_ID" ]; then
		for f in $DEMO_FILES; do
			case "$f" in *.mp4) type=video/mp4 ;; *) type=image/png ;; esac
			gh api -X POST -H "Content-Type: $type" \
				"https://uploads.github.com/repos/$NIGHTLY_REPO/releases/$REL_ID/assets?name=$f" \
				--input "$OUT/demo/$f" --silent || say "upload of $f failed"
		done
	else
		say "Couldn't create release $TAG (it may exist already)."
	fi
	# Rebuild the Pages site: main at the root, the newest nightly at /nightly/.
	gh api -X POST "repos/$NIGHTLY_REPO/actions/workflows/web.yml/dispatches" -f ref=main --silent ||
		say "Couldn't start the web build."
fi

if [ -n "$PR_NUMBER" ]; then
	gh api -X PATCH "repos/$NIGHTLY_REPO/pulls/$PR_NUMBER" -F body=@"$BODY" --silent
	gh api -X POST "repos/$NIGHTLY_REPO/issues/$PR_NUMBER/comments" \
		-f body="Night of $DATE is up: $NEW_COMMITS new commits, tests $([ "$TESTS_OK" = 1 ] && echo pass || echo FAIL). The description now holds tonight's report." --silent
elif [ "$NEW_COMMITS" != 0 ]; then
	PR_NUMBER="$(gh api -X POST "repos/$NIGHTLY_REPO/pulls" -f title="Nightly $DATE" -f head="$BRANCH" -f base=main \
		-F body=@"$BODY" -F draft="$([ "$TESTS_OK" = 1 ] && echo false || echo true)" --jq .number)" || die "couldn't open the PR"
	gh api -X POST "repos/$NIGHTLY_REPO/issues/$PR_NUMBER/labels" -f "labels[]=nightly" --silent
	gh api -X POST "repos/$NIGHTLY_REPO/issues/$PR_NUMBER/assignees" -f "assignees[]=$NIGHTLY_OWNER" --silent
	gh api -X POST "repos/$NIGHTLY_REPO/pulls/$PR_NUMBER/requested_reviewers" -f "reviewers[]=$NIGHTLY_OWNER" --silent 2>/dev/null
fi

date -u +%Y-%m-%dT%H:%M:%SZ >"$STATE_DIR/last_run_iso"
say "Done. PR #${PR_NUMBER:-none}."
notify "Lodge nightly $DATE: $NEW_COMMITS commits, tests $([ "$TESTS_OK" = 1 ] && echo pass || echo FAIL). https://github.com/$NIGHTLY_REPO/pull/${PR_NUMBER:-}"
