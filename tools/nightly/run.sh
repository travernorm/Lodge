#!/usr/bin/env bash
# What launchd runs each night. Refreshes the harness from origin/main, so only
# merged changes to tools/nightly ever run, then starts nightly.sh.
#   run.sh [--dry-run]
set -u
NIGHTLY_HOME="${NIGHTLY_HOME:-$HOME/LodgeNightly}"
CONFIG="${NIGHTLY_CONFIG:-$NIGHTLY_HOME/config.env}"
[ -f "$CONFIG" ] && { set -a; . "$CONFIG"; set +a; }
REPO="${NIGHTLY_REPO:-travernorm/Lodge}"
mkdir -p "$NIGHTLY_HOME/logs"
{
	if [ ! -d "$NIGHTLY_HOME/repo/.git" ]; then
		git clone -q "https://github.com/$REPO.git" "$NIGHTLY_HOME/repo" || exit 1
	fi
	git -C "$NIGHTLY_HOME/repo" fetch -q origin main || exit 1
	rm -rf "$NIGHTLY_HOME/harness.new"
	mkdir -p "$NIGHTLY_HOME/harness.new"
	git -C "$NIGHTLY_HOME/repo" archive origin/main tools/nightly | tar -x -C "$NIGHTLY_HOME/harness.new" || exit 1
	rm -rf "$NIGHTLY_HOME/harness"
	mv "$NIGHTLY_HOME/harness.new" "$NIGHTLY_HOME/harness"
} >>"$NIGHTLY_HOME/logs/run.log" 2>&1 || { echo "run.sh: couldn't refresh the harness, see $NIGHTLY_HOME/logs/run.log" >&2; exit 1; }
exec "$NIGHTLY_HOME/harness/tools/nightly/nightly.sh" "$@"
