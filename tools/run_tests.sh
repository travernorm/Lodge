#!/usr/bin/env bash
# Runs every Lodge check, the same way CI does:
#   1. imports the project
#   2. checks project.godot's input map matches tools/setup_input_map.gd
#   3. runs every tests/*_test.gd headless
# A test fails if it exits non-zero OR prints a script/engine error, because
# Godot can log a broken script and still exit 0.
#
# Usage (repo root):
#   tools/run_tests.sh                  # all tests
#   tools/run_tests.sh playthrough      # only tests whose name contains "playthrough"
#   JOBS=4 tools/run_tests.sh           # the same tests, four at a time
#   FAST=1 tools/run_tests.sh           # the same tests, with game time running as
#                                       # fast as the computer can, at a steady 60 fps
#   FAST=1 FPS=40 tools/run_tests.sh    # the same at another frame rate: a Deck runs
#                                       # at 40, 60 or 90, a Mac at up to 120
# Use FAST and JOBS together while working (under a minute), and the plain run
# before the last commit: only that one plays at real speed, as CI does.
# Godot is found from $GODOT, then `godot` on PATH, then the macOS app.
#   GODOT=/path/to/Godot tools/run_tests.sh

set -u
cd "$(dirname "$0")/.."

GODOT="${GODOT:-}"
if [ -z "$GODOT" ]; then
	if command -v godot >/dev/null 2>&1; then
		GODOT=godot
	elif [ -x /Applications/Godot.app/Contents/MacOS/Godot ]; then
		GODOT=/Applications/Godot.app/Contents/MacOS/Godot
	else
		echo "Can't find Godot. Set GODOT=/path/to/godot." >&2
		exit 2
	fi
fi

FILTER="${1:-}"
JOBS="${JOBS:-1}"
PACE_ARGS=""
[ -z "${FAST:-}" ] || PACE_ARGS="--fixed-fps ${FPS:-60}"
ERROR_PATTERN='SCRIPT ERROR|Parse Error|^ERROR:|^USER ERROR:'
TIMEOUT_SECS=300
LOG_DIR="$(mktemp -d)"
trap 'rm -rf "$LOG_DIR"' EXIT

run_godot() {
	if command -v timeout >/dev/null 2>&1; then
		timeout "$TIMEOUT_SECS" "$GODOT" --headless --path . "$@"
	else
		"$GODOT" --headless --path . "$@"
	fi
}

failed=()
passed=()

echo "== Import"
run_godot --import >"$LOG_DIR/import.log" 2>&1
if grep -Eq "$ERROR_PATTERN" "$LOG_DIR/import.log"; then
	grep -E "$ERROR_PATTERN" -A2 "$LOG_DIR/import.log"
	failed+=("import")
fi

if [ -z "$FILTER" ]; then
	echo "== Input map matches tools/setup_input_map.gd"
	cp project.godot "$LOG_DIR/project.godot"
	run_godot --script res://tools/setup_input_map.gd >"$LOG_DIR/input_map.log" 2>&1
	if ! cmp -s project.godot "$LOG_DIR/project.godot"; then
		diff "$LOG_DIR/project.godot" project.godot
		echo "project.godot's input map is out of date. Run tools/setup_input_map.gd and commit project.godot." >&2
		failed+=("input map")
	else
		passed+=("input map")
	fi
	cp "$LOG_DIR/project.godot" project.godot
fi

# Runs one test and prints its result in one piece, so results from tests
# running side by side don't mix. Leaves <name>.pass or <name>.fail behind.
run_one() {
	local test="$1" name log code
	name="$(basename "$test" .gd)"
	log="$LOG_DIR/$name.log"
	run_godot $PACE_ARGS --script "res://$test" >"$log" 2>&1
	code=$?
	{
		echo "== $name"
		if [ $code -ne 0 ] || grep -Eq "$ERROR_PATTERN" "$log"; then
			grep -E "FAIL|FAILED|failed|$ERROR_PATTERN" -A2 "$log" || tail -20 "$log"
			[ $code -ne 0 ] || echo "(exited 0 but printed an error)"
			touch "$LOG_DIR/$name.fail"
		else
			tail -1 "$log"
			touch "$LOG_DIR/$name.pass"
		fi
	} >"$LOG_DIR/$name.out"
	cat "$LOG_DIR/$name.out"
}
export PACE_ARGS GODOT ERROR_PATTERN TIMEOUT_SECS LOG_DIR
export -f run_godot run_one

tests=()
for test in tests/*_test.gd; do
	if [ -z "$FILTER" ] || [[ "$(basename "$test" .gd)" == *"$FILTER"* ]]; then
		# The playthrough takes the longest, so side by side it starts first.
		if [ "$JOBS" -gt 1 ] && [ "$test" = tests/playthrough_test.gd ]; then
			tests=("$test" ${tests[@]+"${tests[@]}"})
		else
			tests+=("$test")
		fi
	fi
done
if [ ${#tests[@]} -gt 0 ]; then
	printf '%s\n' "${tests[@]}" | xargs -P "$JOBS" -I{} bash -c 'run_one "$1"' _ {}
fi
for test in ${tests[@]+"${tests[@]}"}; do
	name="$(basename "$test" .gd)"
	# No result file at all (the test was killed) counts as a failure.
	if [ -e "$LOG_DIR/$name.pass" ]; then
		passed+=("$name")
	else
		failed+=("$name")
	fi
done

echo
echo "Passed: ${#passed[@]}  Failed: ${#failed[@]}"
if [ ${#failed[@]} -gt 0 ]; then
	printf '  FAILED  %s\n' "${failed[@]}"
	exit 1
fi
