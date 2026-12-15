# Angler art

`idle.png` is one row of 8 square 48 px views of the angler (the man in waders, red and black wool jacket, cap), facing S, SE, E, NE, N, NW, W, SW on screen: the same order as the fly sheets. `AnglerView` (`scripts/angler_view.gd`) draws it at half size, his feet at the bottom edge of each cell. It is imported with mipmaps on (see the `.import` file) so it stays clean drawn small: keep that setting.

* `idle.png`: Traver's PixelLab "Idle" rotations (2026-11-04, 48x48, low top-down, 8 directions), laid side by side in the order above. No pixel was repainted or trimmed.

* `walk.png`: Traver's PixelLab walk (2026-11-04, 8 GIFs of 8 frames, one per direction, 68x68 canvases). One row per direction in the order above, 8 frames left to right, each frame cut to the middle 48x48 of its canvas so the feet line up with `idle.png`. Every painted pixel kept, none repainted. `AnglerView` steps the frames with the distance he walks (`WALK_CYCLE_PX` per cycle). The original GIFs are in the project files under `art/angler/walk/`.

* `cast.png`: the whole-body cast for cast look C. One row per direction in the order above, 8 frames of 48x48 left to right: ready, lift, load, back stop, drift, drive, stop, follow-through (the game uses lift to follow-through; ready is spare). Rendered from the low-poly Blender rig (`angler_cast.blend` / `angler_cast.py` in the project files, 2026-12, 4x supersampled, majority-vote reduced, alpha hardened, selective outline by `cleanup.py`), not snapped to the palette because it lacks the waders' khaki and the mid skin tone. **Stand-in for motion only**: the plan is to run these frames through PixelLab's Animate with skeleton (Animation to animation) with the idle as reference, so the frames reach the idle's detail; the kit and brief are in the project files under `art/angler/cast_kit/`. The rod hand in each frame is in `data/cast_looks/default.tres` (`body_hands`, from the rig); re-measure it if the new frames move the hand.

To swap in new art, paint a sheet in the same layout and drop it over the file. A cast animation would be a new sheet and a change to `AnglerView`.

Before shipping, confirm that the generating tool's terms allow commercial use, and record that here.
