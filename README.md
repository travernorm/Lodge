# Lodge

A cabin-core fly fishing game. A laid-off father inherits his late dad's cabin, rod and fly box in the Oregon Cascades, learns the river, and grows a guiding lodge. The game is built for Steam Deck first, with a Game Boy-inspired look and tactile bumper-and-stick casting.

| Fly on the water, 46% bite chance | Fish on | Landed |
|---|---|---|
| ![Fly drifting on the pool](docs/screenshots/drift.png) | ![Fighting a fish with the tension meter](docs/screenshots/fight.png) | ![Catch card for a redband rainbow](docs/screenshots/caught.png) |

## Current milestone: dry fly minigame

1. **Tooling and project skeleton** (done). Godot project, Deck control map, placeholder stream, controller debug overlay.
2. **Casting** (done). Hold L for the back cast, overlap into R for the forward cast, and alternate L/R to shoot line for distance.
3. **Rise, set and fight** (this step). One trout, one fly, a simple bite chance per cast, flick to set, then play line tension.
4. **Tune on the Deck.** Timing windows, rumble, and how readable the bite cue is.

## Play in the browser

The latest `main` is published at **https://travernorm.github.io/Lodge/** after every merge (`.github/workflows/web.yml`). Click the game once so it gets the keyboard, then use the keyboard controls below. A controller works too in Chrome or Edge: press a button after the page loads so the browser connects it. Rumble isn't available in the browser.

## Quick start

1. Install [Godot 4.3 or newer](https://godotengine.org/download) (the standard build, not .NET).
2. In Godot, choose **Import**, then pick this folder's `project.godot`.
3. Press **F5** to run. Plug in a controller or use the keyboard fallbacks below.

## How to cast

1. **Hold L** (L1, or Q on a keyboard). The back cast unrolls behind you and the meter by the angler fills. A light rumble "tug" marks the moment the line straightens, and the fill turns green.
2. **Press R** (R1 / E) **while still holding L, then let go of L.** That slight overlap (about 20 to 200 ms) shoots the forward cast. Letting go of L before pressing R collapses the cast. Holding both too long throws a tailing loop, or a wind knot if you really hang on.
3. **Hold R.** The line unrolls forward over the water. Then either:
   - **overlap back into L** for a false cast. Each clean false cast shoots more line (the dotted cross shows where it would land), or
   - **let go of R** to deliver the fly.
4. While casting, the **left stick swings your aim** upstream or downstream.
5. The fly lands **Delicate**, **Fair** or **Splashy** depending on your timing, then drifts on the current. **L** picks it up for another cast, and **B** reels in.

The longer the line, the longer each stroke needs, just like a real cast. Strokes that are too early fall short and splash down. Strokes that are too late drop the line onto the grass or the water.

## Casting practice and rule sets

![Practice mode: Short / Middle / Long target, the distance ruler, results and the stroke log](docs/screenshots/practice-mode.png)

Press **T** (or click the **left stick, L3**) for practice mode. Fish stop biting, and a target ring asks for a **Short**, **Middle** or **Long** cast in turn (Long only with a rod that reaches that far). The faint ruler by the rod marks where each distance band starts. Each landing is scored as a hit or a miss, the fly reels itself in, and the next target comes up. Press **T / L3** again to go back to fishing.

The angler's cast animation is a feel experiment with four looks, named under the practice header: **Off** (today's three rod poses), **A: rod sweep** (the rod sweeps through each stroke and bends under the line), **B: cutout arm** (a cutout forearm and the rod snap together to a few fixed angles; the arm is a stand-in until there's PixelLab art) and **C: whole body** (the angler's whole body casts, frames from the Blender rig, with A's rod sweep; stand-in frames until the PixelLab pass). The game starts on C, where the line in the air waits a moment (the line lag) before following the rod, then catches up so it still straightens on the beat. In practice mode, with the line in, press **Square / M** for the next look (C steps through line lags of 0, 80 and 160 ms first, starting on 80); the look stays when you leave practice, and it never changes where the fly lands. The angles, bend and line lags are in `data/cast_looks/default.tres`.

The **stroke log** (top right) shows every back (B) and forward (F) stroke of the cast as a bar. The bar's length is how long you held the bumper, the white tick is what the rules wanted, and the colour is the score (green perfect, yellow okay, red poor). The stroke you're holding right now grows in grey, so you can see your rhythm against the target as you cast.

Press **Tab** (or click the **right stick, R3**) to switch between casting rule sets. They all use the same bumpers and overlap, but turn your rhythm into distance differently:

| Rule set | Rhythm | How you get distance |
|---|---|---|
| **Count the false casts** (default) | A steady beat: 0.42 s at Short, stretching by 0.05 s with each step up | 0 false casts is Short, 1 is Middle, 2 or more is Long. A sloppy false cast doesn't climb a step |
| **Classic** | Strokes get longer as line goes out | Each clean false cast shoots 0.5 to 2 m of line. About 0 false casts is Short, 2 is Middle, 4 is Long |
| **Find your tempo** | Your first back cast sets the beat, fast or slow | Each false cast adds line in proportion to how well it kept your beat |

Distances are measured in metres from the rod tip (one screen is 40 m across): **Short** is up to 6 m, **Middle** up to 10.25 m, and **Long** beyond that, up to the rod's longest line (see Rods below). A bad delivery stroke still falls short of the line you have out, in every rule set. The numbers for each rule set live in `data/cast_rules/`, so they can be tuned in the Godot inspector. Fishing uses whichever rule set is selected, so you can also fish with each one. The game starts with Count the false casts (the `rules` property on the **Cast** node).

## Rods

Your rod shapes the cast and the fight ([REQ-0005](docs/requirements/REQ-0005-fly-rods.md)). Press **L2** (or **R**) while reeled in to change rods; the rod's stats show on screen and its name sits above the fly box.

| Rod | Throws | Longest line | Timing | Fights fish up to |
|---|---|---|---|---|
| Dad's glass 4-weight (you start with it) | Dries | 10.25 m (no Long) | Forgiving (windows ×1.3) | 16 in |
| Graphite 5-weight | Dries, nymphs | 12.5 m | Steady (×1, the old feel) | 20 in |
| Fast 7-weight | Nymphs, streamers | 16.5 m | Fast (windows ×0.75) | 28 in |

A fish longer than the rod's rating pulls the line tighter, so it snaps the tippet sooner. Every fly in the box is a dry for now, so the 7-weight has nothing to throw until nymphs or streamers arrive; practice mode still casts with it. Rods are data in `data/tackle/rods/`: add a file and run `tools/build_catalog.gd`.

## How to fish

The game starts in the **Upper Fall**, below the waterfall and the footbridge, and you can fish it from both banks. Trout (redband, cutthroat and brook) hold in the good lies along it: slack pockets behind boulders, eddies and seams. Dad's fly box holds **four flies**: a Parachute Adams (mayflies), an Elk Hair Caddis, a Royal Wulff (an attractor) and a Pale Morning Dun. The fly box in the bottom left shows a picture of the tied-on fly, and on the water the fly faces you, its head up the line. Press **Y** (or **F**) while reeled in to tie on the next one. Watch for the rings where it rises on its own to find it.

1. **Drift the fly past the fish.** A trout judges the fly as it drifts within about 1 m of it, once per pass. The odds show at the top of the screen, for example `(Lane 20 + Delicate 20 + No drag 20) × PMD 1 = 60%`:
   - **Lane (20%):** the fly came through the fish's window at all.
   - **Landing (20%):** a delicate landing within 3 m of the fish (a fair one gets 10%). A splashy landing isn't punished, and casting right onto a fish is fine: it counts as a pass straight away.
   - **No drag (20%):** the fly rode the current through the pass. Drag, skating or an early mend's jolt anywhere in the pass loses some or all of it, so **mend before the fly reaches the fish**.
   - **× Fly match:** how much the fly looks like what that trout is eating. The right bug is ×1. A bug it doesn't eat keeps (1 − selectivity) of the odds, so a choosy cutthroat on the wrong fly keeps ×0.4, while a brook trout barely cares. Each fish's diet and selectivity are in `data/fish/`, what each fly imitates is in `data/tackle/flies/`, and the bugs are in `data/insects/`.
2. **Wait for the rise.** If the fish bites, it comes up for the fly a moment later and the fly disappears.
3. **Set the hook.** Press **Space** (or **Cross / A** on a controller, or flick the right stick up). You have about a second.
4. **Fight.** **Hold Space** or **push the right stick** to pull it in, and watch the tension bar. Don't let the line go slack for long or it throws the hook. Pushing sideways against a run tires it faster. Reel it in close once it's tired to land it.

Mend the line by pressing **Square** (X on an Xbox pad, **M** on keyboard) or looping the right stick when it bows downstream. Mend too early, with no bow to fix, and the fly skates.

The bite numbers live in `data/take_rules/drift_past.tres`.


## Controls

| Steam Deck / Xbox pad | Keyboard | Action |
|---|---|---|
| L bumper (L1) | Q | Back cast (hold to time it) |
| R bumper (R1) | E | Forward cast (overlap with L) |
| Right stick | I J K L | Rod tip: mend, set the hook, strip |
| Left stick / D-pad | W A S D | Walk the bank (the camera follows) |
| X (Square on DualSense) or right stick loop | M | Mend the line (each mend feeds out line, more for a bigger bow); in practice mode with the line in, next cast look |
| A or right stick flick up | Space | Set the hook |
| Right stick hold | Space or I J K L | Pressure while fighting |
| Y | F | Change fly (when reeled in) |
| L2 (left trigger) | R | Change rod (when reeled in) |
| A | Space | Set the hook (later: interact / perception check) |
| B | Backspace | Back / reel in |
| Menu (Start) | Esc | Pause |
| View (Select) | F1 | Cycle debug views: controller, read the water, water types, grass, hidden |
| R2 | F2 | Debug: next weather (the hatch follows, the fish stay). With a debug view open: move the light on half a time slot (and strike lightning in a storm). In the Grass debug view: next grass variant (A lean, B part and trail, C rustle) |
| Left stick click (L3) | T | Casting practice on/off |
| Right stick click (R3) | Tab | Switch casting rule set |

The debug views start hidden. The first press opens the controller view and gives a short rumble to test the controller's haptics. Its top strip shows the last 2 seconds of L and R bumper presses, plus hold times and overlap in milliseconds, so the cast rhythm can be tuned with real numbers.

## The river

The demo is a stretch of freestone river, 16 m bank to bank, that winds across three screens by three ([REQ-0002](docs/requirements/REQ-0002-demo-stretch.md)). Walk the bank from the head riffle, past a boulder garden of pocket water, to a pool with an eddy and a fallen log, over a crossover riffle, and out onto the gravel point bar of a hard bend whose outside is a deep, undercut cut bank. The camera scrolls with you, and you always face the water: casting straight across goes wherever the river is from where you stand. Five fish hold in the best lies along the whole river, different every time you load: feeding lies where slow water meets fast, and resting lies in deep, slow, covered water like the cut bank, where a fish is slow to come up for a dry fly ([REQ-0011](docs/requirements/REQ-0011-resting-lies.md)). Each time, the fish generator rolls a day (season, time, weather, temperature) and picks species, sizes and lies from the stretch's data, with the biggest fish in the best water. Fish rise more often when a hatch they eat is on, so an overcast evening looks busier than a sunny noon. The debug overlay (View / F1) shows the day, the hatch and the seed ([REQ-0007](docs/requirements/REQ-0007-fish-generator.md)). The layout is data, `data/stretches/demo_freestone.tres` (a `Stretch`: the centreline, width, depth along the river, rocks, logs and eddies).

![The hard bend: a gravel point bar on the inside, the deep cut-bank pool on the outside](docs/screenshots/demo-stretch.png)

![Read-the-water view at the first pool: pocket water behind the boulders, the eddy along the near bank and the fallen log](docs/screenshots/read-the-water.png)

The stream's current comes from a river field (`scripts/river/river_field.gd`) that follows real hydraulic rules: the same water passes every cross-section, so the shallow riffle runs fast and the deep pool runs slow; the fastest water follows the thalweg (the deepest line) and the banks are slow; and the boulder at the head of the pool makes a slow cushion in front, a slack pocket behind and a seam off each side. The field also scores where a trout would hold: slow, deep-enough water with fast water close by. Each trout picks its lie from those scores, at least 3 m from the others, so they sit where real ones would. In a bend the thalweg swings to the outside, so the cut bank runs deep and fast and the inside shallows into a point bar. The eddy is a real circulation (a stream-function vortex): water runs back upstream along the bank, swings out along the eddy line and curls back in, so a fly dropped in it comes back round, and trout in it face downstream into its current. The drift, the foam streaks and the water colour all read the same field.

Press **View / F1** twice for the read-the-water view. It draws the current, the thalweg, seams, trout lies and a ring where the trout is holding, and shows the speed of the lane your fly is drifting in, in metres per second. For now the field is built from those rules when the scene loads (about a second for the demo stretch); later it will be baked from a water solver in the editor, using the same layers.

The river works in metres (see REQ-0001): one screen is 40 m by 25 m. The original one-screen test creek (about 11 m wide) is still there when the stream scene has no stretch; the river tests use it. All of its speeds hang off one number, `RiverField.WATER_SPEED` (the riffle's fastest line, 6.9 m/s today, several times a real creek's 1 to 1.5 m/s). The speeds where trout hold and feed, and what counts as a seam, are fractions of it, so slowing the water toward real speeds changes one number.

## Project layout

```
scenes/world.tscn           Game entry point: plays the world map one river section at a time
scenes/main.tscn            One section (the demo stretch when run alone)
scripts/controls.gd         `Controls` autoload: action names and stick helpers
scripts/stream_scene.gd     Placeholder river (bed, boulder, flow_at), angler and rod
scripts/river/river_field.gd  River field: current, depth, seams and trout lies on a grid
scripts/casting/            Cast rhythm logic (cast_model.gd), scene glue and drawing
                            (cast_controller.gd), tunables (cast_tuning.gd)
                            Swappable rule sets (cast_rules.gd, rules/), practice mode
                            (cast_practice.gd)
data/cast_tuning.tres       Casting feel numbers; edit in the Godot inspector
data/cast_rules/*.tres      Casting rule sets and their numbers (Classic, Count the
                            false casts, Find your tempo)
scripts/fishing/            Drift and mending (drift_model.gd), fish behaviour (fish.gd),
                            fight (fight_model.gd), stick gestures, and the scene glue
                            (fishing_controller.gd)
scripts/tackle/             Flies (fly_pattern.gd), rods (fly_rod.gd) and what's rigged (tackle.gd)
data/tackle/flies/*.tres    Fly patterns (FlyPattern)
data/tackle/rods/*.tres     Fly rods (FlyRod): fly types, longest line, forgiveness, fish rating
data/fish/*.tres            Trout species: habitat, bite odds, hook-set window, fight
content/*.csv               Content sheets: insects, flies, rods and fish as spreadsheet rows
tools/import_content.gd     Checks the sheets and writes them into data/ (see TOOLING.md)
scripts/debug_overlay.gd    Bumper timeline, stick readouts, rumble test
tools/setup_input_map.gd    Source of truth for the input map (regenerates project.godot)
tools/capture_screenshot.gd Plays a scripted catch and saves screenshots
tools/demo_upper_fall.gd    Plays a catch from the far bank of the Upper Fall, for the nightly video
tools/demo_walk_down.gd     Walks from the Upper Fall into the Lower Fall in the rain, for the nightly video
tools/demo_long_drift.gd    Mends a long drift with stick loops, camera and wake on show, for the nightly video
tools/demo_cast_hints.gd    Fumbles a cast two ways, then casts, to show the hints, for the nightly video
tools/demo_sound_mockup.gd  Plays a catch with stand-in sounds, to judge REQ-0022 (none are in the game)
tools/fight_odds.gd         How fights end for different hands: landed, broken off, hook thrown
tools/first_cast.gd         Shows what a newcomer sees: the reply to each first press, and how their casts land
tools/soak.gd               Plays by itself with random input and reports anything that breaks
tools/capture_weather.gd    Saves a screenshot of a chosen weather, time of day and lightning
tools/make_weather_sprites.py Writes the rain, snow and splash sheets in assets/weather/
tests/smoke_test.gd         Headless check: a scripted cast, drift, hook set and fight end in a catch
tests/cast_test.gd          Headless tests for the cast rhythm
tests/cast_rules_test.gd    Headless tests for each casting rule set (Short/Middle/Long)
tests/fishing_test.gd       Headless tests for gestures, drift, rises, hook sets and fights
tests/river_test.gd         Headless tests for the river's hydraulics (thalweg, conservation, boulder)
tests/data_test.gd          Contract checks across data files, scene wiring and the input map
tests/playthrough_test.gd   Integration playthrough across casting, fishing, practice and debug views
tests/upper_fall_play_test.gd Fights from both banks of the Upper Fall, the HUD layer and the debug views
tests/camera_test.gd        The camera keeps a drifting fly and a hooked fish in view
tests/mend_or_set_test.gd   Stick loops that mend, sweeps that set the hook, the drag wake, washed-up flies
tests/two_waters_test.gd    A catch in the pocket water and one in the pool of the demo stretch
tests/wrong_button_test.gd   Every other button mid-fight, reeling in mid-take, leaving practice early
tools/run_tests.sh          Runs every test the way CI does
export_presets.cfg          Linux x86_64 export for Steam Deck
docs/TOOLING.md             Tools, Steam Deck testing, conventions
docs/DEVELOPMENT_PROCESS.md How changes are planned, tested across systems and handed off
docs/ART_GUIDE.md           How art is made without drawing: PixelLab briefs, cleanup, import, shaders
```

See [docs/TOOLING.md](docs/TOOLING.md) for the full setup, including how to get builds onto a Steam Deck.
