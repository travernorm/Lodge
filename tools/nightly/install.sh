#!/usr/bin/env bash
# Sets up the Lodge nightly loop on the Mac Mini. Safe to run again.
#   bash tools/nightly/install.sh [hour]     # hour of the night to start, default 1 (1 AM)
# See docs/NIGHTLY.md.

set -eu
HOUR="${1:-1}"
NIGHTLY_HOME="$HOME/LodgeNightly"
SRC="$(cd "$(dirname "$0")" && pwd)"
step() { printf '\n== %s\n' "$*"; }

[ "$(uname)" = Darwin ] || { echo "This installer is for macOS (the Mac Mini)." >&2; exit 1; }
mkdir -p "$NIGHTLY_HOME/logs" "$NIGHTLY_HOME/state" "$NIGHTLY_HOME/godot"

step "Homebrew tools: git, gh, jq, ffmpeg"
command -v brew >/dev/null || { echo "Install Homebrew first: https://brew.sh" >&2; exit 1; }
brew install git gh jq ffmpeg

step "Claude Code"
if ! command -v claude >/dev/null && [ ! -x "$HOME/.local/bin/claude" ]; then
	curl -fsSL https://claude.ai/install.sh | bash
fi
PATH="$HOME/.local/bin:$PATH"
claude --version

step "GitHub sign-in (gh), so the nightly can push its branch and open the PR"
if ! gh auth status >/dev/null 2>&1; then
	gh auth login --web --git-protocol https --scopes repo,workflow
fi
gh auth setup-git

step "Godot 4.3 (the version the repo and CI use; your editor's 4.7 rewrites files)"
if [ ! -x "$NIGHTLY_HOME/godot/Godot.app/Contents/MacOS/Godot" ]; then
	curl -fsSL -o "$NIGHTLY_HOME/godot/godot.zip" \
		https://github.com/godotengine/godot/releases/download/4.3-stable/Godot_v4.3-stable_macos.universal.zip
	(cd "$NIGHTLY_HOME/godot" && unzip -q godot.zip && rm godot.zip)
	xattr -dr com.apple.quarantine "$NIGHTLY_HOME/godot/Godot.app" 2>/dev/null || true
fi
"$NIGHTLY_HOME/godot/Godot.app/Contents/MacOS/Godot" --version

step "Launcher and settings"
cp "$SRC/run.sh" "$NIGHTLY_HOME/run.sh"
chmod +x "$NIGHTLY_HOME/run.sh"
if [ ! -f "$NIGHTLY_HOME/config.env" ]; then
	cp "$SRC/config.example.env" "$NIGHTLY_HOME/config.env"
	chmod 600 "$NIGHTLY_HOME/config.env"
	echo "Wrote $NIGHTLY_HOME/config.env"
fi
if ! grep -q '^CLAUDE_CODE_OAUTH_TOKEN=.\+' "$NIGHTLY_HOME/config.env"; then
	echo
	echo "Next: run   claude setup-token"
	echo "sign in with your Claude plan, and paste the token after CLAUDE_CODE_OAUTH_TOKEN= in"
	echo "  $NIGHTLY_HOME/config.env"
fi

step "Schedule: every night at $HOUR:00"
PLIST="$HOME/Library/LaunchAgents/com.lodge.nightly.plist"
mkdir -p "$HOME/Library/LaunchAgents"
sed -e "s|HOME_DIR|$HOME|g" -e "s|HOUR|$HOUR|g" "$SRC/com.lodge.nightly.plist" >"$PLIST"
launchctl bootout "gui/$(id -u)" "$PLIST" 2>/dev/null || true
launchctl bootstrap "gui/$(id -u)" "$PLIST"
echo "Loaded $PLIST"

cat <<EOF

Done. Two settings to check by hand:
  1. System Settings > Energy: turn on "Prevent automatic sleeping when the display is off"
     (or the night is missed until the Mac wakes).
  2. Stay logged in to this account on the Mac Mini: the demo video needs a logged-in session.

Try it now without pushing anything:
  ~/LodgeNightly/run.sh --dry-run        # then read ~/LodgeNightly/out/latest_report.md
Start a real night by hand:
  launchctl kickstart gui/$(id -u)/com.lodge.nightly
EOF
