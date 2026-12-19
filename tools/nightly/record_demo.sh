#!/usr/bin/env bash
# Records the morning demo: plays tools/capture_screenshot.gd (a scripted cast,
# drift, hook set, fight and catch through the real input system) with Godot's
# movie maker, saving still shots along the way, then makes an mp4 at 4x.
#
#   record_demo.sh <repo> <out dir> [godot]
#
# Needs a display: on the Mac Mini, a logged-in session. On Linux, run it
# under xvfb-run. Writes demo.mp4 (if ffmpeg is installed) and demo-*.png stills.
# If the night adds tools/demo_*.gd scripts with the same interface, each is
# recorded too, as demo_<name>.mp4.

set -u
REPO="$1"
OUT="$2"
GODOT="${3:-${GODOT:-godot}}"
mkdir -p "$OUT"
cd "$REPO" || exit 1

"$GODOT" --headless --path . --import >/dev/null 2>&1

record() { # <script> <name>
	local script="$1" name="$2" avi="$OUT/$2.avi"
	echo "== $name from $script"
	"$GODOT" --path . --rendering-driver opengl3 --write-movie "$avi" --fixed-fps 30 \
		--script "res://$script" -- "$OUT/$name" || return 1
	if command -v ffmpeg >/dev/null && [ -s "$avi" ]; then
		ffmpeg -loglevel error -y -i "$avi" -vf "scale=iw*4:ih*4:flags=neighbor" \
			-c:v libx264 -pix_fmt yuv420p -crf 24 -movflags +faststart "$OUT/$name.mp4" &&
			rm -f "$avi"
	fi
}

record tools/capture_screenshot.gd demo
for extra in tools/demo_*.gd; do
	[ -f "$extra" ] || continue
	record "$extra" "$(basename "$extra" .gd)"
done
ls -la "$OUT"
