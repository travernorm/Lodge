extends SceneTree
## What happens to someone who has never cast before (REQ-0023). Three parts:
##   1. The real scene: press each likely first button and print what the game
##      says back, if anything.
##   2. The opening screen on many days: how many fish are in it, and how long
##      until one of them gives itself away with a rise.
##   3. The real cast rules (CastModel, the starting rule set and rod) played
##      many times by hands that don't know the beat yet, at full speed and
##      with the cast slowed down: how many casts fall apart, and how the rest land.
##   godot --headless --fixed-fps 60 --path . --script res://tools/first_cast.gd -- [casts per row]
##
## The hands are a guess at people, not a study of them. "reacts" waits to see
## the meter turn green and then moves, and "slow" takes half as long again.
## "watches" sees the bar filling and aims for the green. "steady" has the beat,
## like the bot in tools/play_day.gd.

const STEP := 1.0 / 60.0
## Seconds off the green each hand is: [how late on average, spread], and the
## overlap of the bumpers: [average, spread].
const HANDS := {
	"slow": {"late": 0.45, "spread": 0.12, "overlap": 0.25, "overlap_spread": 0.12, "from_green": true},
	"reacts": {"late": 0.30, "spread": 0.08, "overlap": 0.18, "overlap_spread": 0.08, "from_green": true},
	"watches": {"late": 0.08, "spread": 0.12, "overlap": 0.15, "overlap_spread": 0.07, "from_green": false},
	"steady": {"late": 0.0, "spread": 0.05, "overlap": 0.10, "overlap_spread": 0.03, "from_green": false},
}
const DAYS := 200
const SPEEDS := [1.0, 0.75, 0.5]

var _stream: Node
var _cast: Node
var _casts := 2000


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() > 0:
		_casts = int(args[0])
	_run.call_deferred()


func _run() -> void:
	await _what_it_says()
	await _what_is_there()
	_how_casts_go()
	quit(0)


# --- 1. What the game says ---------------------------------------------------

func _what_it_says() -> void:
	var world: Node = (load("res://scenes/world.tscn") as PackedScene).instantiate()
	root.add_child(world)
	await process_frame
	_stream = world.section
	_cast = _stream.get_node(^"Cast")
	print("What the game says to each first press")
	await _say("nothing for 10 seconds", [], 10.0)
	for action: StringName in [&"interact", &"cast_forward", &"back", &"mend", &"pause", &"rod_up"]:
		await _say("tap %s" % action, [[action, 0.0, 0.15]], 1.0)
	await _say("hold cast_forward for a second", [[&"cast_forward", 0.0, 1.0]], 1.5)
	await _say("tap cast_back", [[&"cast_back", 0.0, 0.15]], 1.0)
	await _say("hold cast_back for a second", [[&"cast_back", 0.0, 1.0]], 1.5)
	await _say("cast_back, let go, then cast_forward", [[&"cast_back", 0.0, 0.4], [&"cast_forward", 0.6, 1.0]], 1.5)
	await _say("both bumpers together for a second", [[&"cast_back", 0.0, 1.0], [&"cast_forward", 0.0, 1.0]], 1.5)
	await _say("a cast, then try to walk", [[&"cast_back", 0.0, 0.5], [&"cast_forward", 0.42, 0.84], [&"move_left", 3.2, 5.0]], 5.0)
	world.queue_free()
	await process_frame


## Plays `presses` ([action, down at, up at] in seconds) and prints every new
## message until `seconds` have gone by.
func _say(what: String, presses: Array, seconds: float) -> void:
	_cast._feedback = ""
	_cast._feedback_at = -100.0  # nothing said lately
	var said := PackedStringArray()
	var last := ""
	var t := 0.0
	while t < seconds:
		for p in presses:
			if t >= p[1] and t < p[2]:
				Input.action_press(p[0])
			else:
				Input.action_release(p[0])
		await process_frame
		t += STEP
		var now: String = _cast._feedback
		if now != last and now != "":
			said.append(now)
		last = now
	for p in presses:
		Input.action_release(p[0])
	_cast.reel_in_line("")
	for i in 60:
		await process_frame
	print("  %-38s %s" % [what, " | ".join(said) if not said.is_empty() else "(nothing)"])


# --- 2. What's there to catch ------------------------------------------------

## The screen a new game opens on, over DAYS random days.
func _what_is_there() -> void:
	var world: Node = (load("res://scenes/world.tscn") as PackedScene).instantiate()
	root.add_child(world)
	for i in 120:
		await process_frame  # the camera settles on him, and the river around him is built
	_stream = world.section
	var fishing: Node = _stream.fishing()
	var screen: Rect2 = _stream.visible_rect()
	var feet: Vector2 = WorldScale.vec_to_m(_stream.angler_pos)
	var none := 0
	var in_reach := 0
	var waits: Array[float] = []
	for day in DAYS:
		fishing.stock(null, day + 1)
		var first := INF
		var close := false
		for f: Fish in fishing.fish:
			if screen.has_point(WorldScale.vec_to_px(f.lie)):
				first = minf(first, f._dimple_timer)
				close = close or f.lie.distance_to(feet) < CastRules.MIDDLE_MAX
		none += 1 if first == INF else 0
		in_reach += 1 if close else 0
		waits.append(first)
	waits.sort()
	print("\nThe opening screen over %d days: no fish on %d%% of them, one within a Middle cast of where he starts on %d%%" % [
		DAYS, roundi(100.0 * none / DAYS), roundi(100.0 * in_reach / DAYS)])
	print("  first rise on that screen: half the days within %.0f s, a quarter within %.0f s, a tenth within %.0f s" % [
		waits[DAYS / 2], waits[DAYS / 4], waits[DAYS / 10]])
	world.queue_free()
	await process_frame


# --- 3. How casts go ---------------------------------------------------------

func _how_casts_go() -> void:
	print("\n%d casts a row, no false casts: %s, %s" % [_casts, "Count the false casts", Catalog.shared().rods[0].display_name])
	print("  %-8s %-6s %9s %9s %6s %9s %8s" % ["hands", "speed", "fell apart", "splashy", "fair", "delicate", "metres"])
	for hand: String in HANDS:
		for speed: float in SPEEDS:
			_row(hand, speed)


func _row(hand: String, speed: float) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 23
	var fell := 0
	var how := {"Splashy": 0, "Fair": 0, "Delicate": 0}
	var reach := 0.0
	for n in _casts:
		var model := CastModel.new(load("res://data/cast_tuning.tres"), n + 1,
			load("res://data/cast_rules/count_false_casts.tres"))
		model.rod = Catalog.shared().rods[0]
		if _cast_once(model, HANDS[hand], speed, rng):
			how[model.presentation] += 1
			reach += model.last_reach
		else:
			fell += 1
	var landed := maxi(_casts - fell, 1)
	print("  %-8s %-6s %9d%% %8d%% %5d%% %8d%% %8.1f" % [hand, "%d%%" % roundi(speed * 100.0), roundi(100.0 * fell / _casts),
		roundi(100.0 * how.Splashy / _casts), roundi(100.0 * how.Fair / _casts),
		roundi(100.0 * how.Delicate / _casts), reach / landed])


## One cast by these hands. The hands live in real seconds; the cast's clock
## runs at `speed`. True when the fly lands, false when the cast falls apart.
func _cast_once(model: CastModel, hand: Dictionary, speed: float, rng: RandomNumberGenerator) -> bool:
	var real := 0.0
	model.update(0.0, true, false)
	var forward_at := _green(model, hand, speed) + rng.randfn(hand.late, hand.spread)
	var back_up_at := forward_at + maxf(0.0, rng.randfn(hand.overlap, hand.overlap_spread))
	var forward_up_at := INF
	while real < 10.0:
		real += STEP
		model.update(real * speed, real < back_up_at, real >= forward_at and real < forward_up_at)
		if model.state == CastModel.State.FORWARD and forward_up_at == INF:
			forward_up_at = real + _green(model, hand, speed) + rng.randfn(hand.late, hand.spread)
		if model.state == CastModel.State.LANDED:
			return true
		if model.state == CastModel.State.IDLE:
			return false
	return false


## Real seconds from the start of a stroke until this hand's cue: the moment
## the meter turns green, or the middle of the green for one who sees it coming.
func _green(model: CastModel, hand: Dictionary, speed: float) -> float:
	var cue := model.phase_ideal - (model.perfect_window() if hand.from_green else 0.0)
	return cue / speed
