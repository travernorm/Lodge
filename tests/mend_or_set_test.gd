extends SceneTree
## Headless play of the right stick with the fly on the water: a loop over the
## top is a mend at any speed and never rips the fly off, and with a trout on
## the fly the same quick sweep up sets the hook. Also what the water says back:
## which way a dragging fly's wake trails, and a fly that has washed up.
##   godot --headless --fixed-fps 60 --path . --script res://tests/mend_or_set_test.gd

const DT := 1.0 / 60.0

var _failures := 0
var _main: Node
var _cast: Node
var _fishing: Node


func _initialize() -> void:
	_test_loops_are_never_flicks()
	_test_raised()
	_test_flicks_at_any_frame_rate()
	_test_wake_trails_the_pull()
	_test_washed_up()
	_run.call_deferred()


# --- The gesture on its own --------------------------------------------------

## Half circles over the top from both sides and at every speed a thumb manages,
## with the push out to the rim first.
func _test_loops_are_never_flicks() -> void:
	for seconds: float in [0.3, 0.4, 0.5, 0.8]:
		for from_left: bool in [true, false]:
			var g := StickGestures.new()
			var looped := false
			var flicked := false
			var t := 0.0
			for stick in _loop(seconds, from_left):
				t += DT
				g.update(t, stick)
				looped = looped or g.looped
				flicked = flicked or g.flicked
			_check(looped and not flicked, "gesture: a %.1f s loop over the top from the %s is a mend, not a set" % [
				seconds, "left" if from_left else "right"])


## A quick sweep up the rim counts as raising the rod, a slow one doesn't.
func _test_raised() -> void:
	for row: Array in [[0.3, true], [0.8, false]]:
		var g := StickGestures.new()
		var raised := false
		var t := 0.0
		for stick in _loop(row[0], true):
			t += DT
			g.update(t, stick)
			raised = raised or g.raised
		_check(raised == row[1], "gesture: a %.1f s sweep %s the rod" % [row[0], "raises" if row[1] else "doesn't raise"])


## The same flick of the thumb sets the hook, or doesn't, whatever the frame rate:
## a Deck runs at 40, 60 or 90, and a browser tab can drop to 30.
func _test_flicks_at_any_frame_rate() -> void:
	for row: Array in [[0.1, true], [0.18, true], [0.22, true], [0.26, false], [0.4, false]]:
		var wrong := PackedStringArray()
		for fps: float in [30.0, 40.0, 60.0, 90.0, 120.0]:
			for part: float in [0.0, 0.25, 0.5, 0.75]:  # where between two frames it starts
				var g := StickGestures.new()
				var flicked := false
				for i in int(fps):
					var t := i / fps
					g.update(t, Vector2(0.1, -clampf((t - 0.2 - part / fps) / row[0], 0.0, 1.0)))
					flicked = flicked or g.flicked
				if flicked != row[1]:
					wrong.append("%d fps" % fps)
		_check(wrong.is_empty(), "gesture: a %.2f s push up %s at any frame rate (wrong at: %s)" % [
			row[0], "sets the hook" if row[1] else "isn't a flick", ", ".join(wrong)])


## The stick, a frame at a time: at rest, out to the side, then half a circle
## over the top in `seconds`, and back to rest.
func _loop(seconds: float, from_left: bool) -> PackedVector2Array:
	var out := PackedVector2Array([Vector2.ZERO, Vector2.ZERO])
	var side := Vector2.LEFT if from_left else Vector2.RIGHT
	out.append(side * 0.5)
	var frames := roundi(seconds / DT)
	for i in frames + 1:
		out.append(side.rotated((PI if from_left else -PI) * i / frames))
	out.append(Vector2.ZERO)
	return out


# --- What the water says -----------------------------------------------------

func _test_wake_trails_the_pull() -> void:
	for pull: Vector2 in [Vector2.RIGHT, Vector2.LEFT, Vector2.UP, Vector2.DOWN, Vector2(3, -2), Vector2(-1, 4)]:
		var arms := LineView.wake_arms(pull)
		var behind := arms.size() == 4
		var clear := behind
		for p in arms:
			behind = behind and p.dot(pull) < 0.0
		for tip: int in [1, 3]:
			clear = clear and arms[tip].length() > FlyView.WATER_PX * 0.5
		_check(behind and clear, "wake: pulled %s, it trails behind and shows past the fly %s" % [pull, arms])
	_check(LineView.wake_arms(Vector2.ZERO).is_empty(), "wake: nothing pulling, no wake")


func _test_washed_up() -> void:
	var d := DriftModel.new()
	d.start(Vector2(20, 16), Vector2(20, 9))
	var said := 0
	for i in 20:
		said += 1 if d.washed_up(DT, false) else 0
	_check(said == 0, "washed up: a brush with a rock says nothing")
	d.washed_up(DT, true)
	for i in 120:
		said += 1 if d.washed_up(DT, false) else 0
	_check(said == 1, "washed up: said once for a fly left lying there (%d)" % said)
	d.start(Vector2(20, 16), Vector2(20, 9))
	_check(d.ashore == 0.0, "washed up: a new cast starts on the water")


# --- In the game, through the stick -------------------------------------------

func _run() -> void:
	_main = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(_main)
	await process_frame
	_cast = _main.get_node(^"Cast")
	_fishing = _main.get_node(^"Fishing")
	_fishing.stock(null, 7)
	_fishing.fish.clear()  # only the trout this test puts there

	for from_left: bool in [true, false]:
		await _cast_once()
		_check(_fishing.phase == _fishing.Phase.DRIFT, "play: the fly is drifting")
		var line: float = _fishing.drift.line_length
		await _sweep(from_left)
		_check(_fishing.phase == _fishing.Phase.DRIFT and _fishing.drift.line_length > line,
			"play: a quick loop over the top mends and the drift goes on (%s, line %.1f to %.1f m)" % [
			_fishing.Phase.keys()[_fishing.phase], line, _fishing.drift.line_length])
		await _reel_in()

	await _cast_once()
	var trout := _trout_on(_fishing.drift.fly)
	while trout.state != Fish.State.TAKEN:
		await process_frame
	await _wait(trout.species.set_min + 0.05)
	await _sweep(true)
	_check(_fishing.phase == _fishing.Phase.FIGHT, "play: with a trout on the fly, the same sweep sets the hook (%s)" %
		_fishing.Phase.keys()[_fishing.phase])
	_fishing._end_fight("", 1.0)
	_fishing.fish.clear()
	await _wait(0.3)

	await _cast_once()
	_fishing.drift.fly = WorldScale.vec_to_m(_main.angler_pos)  # dry land
	await _wait(DriftModel.ASHORE_TIME + 0.1)
	_check(_cast._feedback.begins_with("Washed up"), "play: a fly on the bank says so (%s)" % _cast._feedback)
	await _reel_in()
	_check(_cast.model.state == CastModel.State.IDLE, "play: and B reels it in")

	_main.queue_free()
	await process_frame
	if _failures == 0:
		print("Mend or set tests passed.")
		quit(0)
	else:
		printerr("%d mend or set test(s) failed." % _failures)
		quit(1)


## The sweep by game time, so it takes as long at any frame rate.
func _sweep(from_left: bool) -> void:
	var sticks := _loop(0.35, from_left)
	var start: float = _cast._time
	var i := 0
	while i < sticks.size() - 1:
		i = mini(roundi((_cast._time - start) / DT), sticks.size() - 1)
		_stick(sticks[i])
		await process_frame
	await process_frame


func _trout_on(at: Vector2) -> Fish:
	var trout := Fish.new(load("res://data/fish/redband.tres") as FishSpecies, _fishing._rng)
	trout.planned = true
	trout.length_in = 12.0
	trout.lie = at
	trout.pos = at
	_fishing.fish.append(trout)
	trout.roll(1.0, Vector2(0.2, 0.3))
	return trout


func _cast_once() -> void:
	Input.action_press(&"cast_back")
	await _wait(_cast.model.ideal_stroke_time())
	Input.action_press(&"cast_forward")
	await _wait(0.08)
	Input.action_release(&"cast_back")
	await _wait(_cast.model.ideal_stroke_time())
	Input.action_release(&"cast_forward")
	await _wait(_cast.model.tuning.flight_time + 0.2)


func _reel_in() -> void:
	Input.action_press(&"back")
	await process_frame
	await process_frame
	Input.action_release(&"back")
	await _wait(0.2)


func _stick(v: Vector2) -> void:
	for pair: Array in [[&"rod_left", &"rod_right", v.x], [&"rod_up", &"rod_down", v.y]]:
		Input.action_release(pair[0])
		Input.action_release(pair[1])
		if pair[2] != 0.0:
			Input.action_press(pair[0] if pair[2] < 0.0 else pair[1], absf(pair[2]))


func _wait(seconds: float) -> void:
	var until: float = _cast._time + seconds
	while _cast._time < until:
		await process_frame


func _check(ok: bool, label: String) -> void:
	if ok:
		print("  ok    ", label)
	else:
		_failures += 1
		printerr("  FAIL  ", label)
