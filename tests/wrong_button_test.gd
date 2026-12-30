extends SceneTree
## Headless play: pressing the wrong button at the wrong moment never leaves
## the game in a broken state. With a fish on, nothing reels the cast in or
## lets the angler walk off; reeling in while a fish has the fly makes it let
## go; and leaving practice brings a practice cast in. tools/soak.gd found the
## first two by mashing buttons.
##   godot --headless --fixed-fps 60 --path . --script res://tests/wrong_button_test.gd

var _failures := 0
var _main: Node
var _cast: Node
var _fishing: Node
var _practice: Node


func _initialize() -> void:
	_test_let_go()
	_run.call_deferred()


## Only a fish that is after the fly has anything to let go of.
func _test_let_go() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	for state: Fish.State in Fish.State.values():
		var f := Fish.new(load("res://data/fish/redband.tres"), rng)
		f.state = state
		f.let_go()
		var after_fly := state in [Fish.State.WAITING, Fish.State.RISING, Fish.State.TAKEN]
		_check(f.state == (Fish.State.HOLDING if after_fly else state),
			"let go: %s becomes %s" % [Fish.State.keys()[state], Fish.State.keys()[f.state]])


func _run() -> void:
	_main = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(_main)
	await process_frame
	_cast = _main.get_node(^"Cast")
	_fishing = _main.get_node(^"Fishing")
	_practice = _main.get_node(^"Practice")
	_fishing.stock(null, 7)
	await _test_mid_fight()
	await _test_practice_waits_for_the_fish()
	await _test_reel_in_mid_take()
	await _test_leaving_practice()
	await _test_cast_coaching_names_your_button()
	await _test_forward_bumper_first()
	await _test_hints_name_your_button()
	_main.queue_free()
	await process_frame
	if _failures == 0:
		print("Wrong button tests passed.")
		quit(0)
	else:
		printerr("%d wrong button test(s) failed." % _failures)
		quit(1)


## Every other button, twice over, with a fish on: the fight goes on, the line
## stays out, the angler stays put and the same rod and fly stay rigged.
func _test_mid_fight() -> void:
	await _cast_once()
	var trout := _trout_at_the_fly()
	trout.state = Fish.State.HOOKED
	_fishing._start_fight(trout)
	var feet: Vector2 = _main.angler_pos
	var rules: CastRules = _cast.model.rules
	var rod: FlyRod = _fishing.tackle.rod()
	var fly: FlyPattern = _fishing.current_fly()
	Input.action_press(&"move_right")
	# Practice mode goes on first, so the rest are pressed with it on, then off.
	for round_name in ["practice on", "practice off"]:
		for action: StringName in [&"practice_mode", &"cycle_rules", &"change_rod", &"change_fly", &"mend", &"back", &"cast_back", &"cast_forward"]:
			trout.pos = _fishing._fish_position()
			_fishing.fight.tension = 0.4  # neither snapped nor slack while we fumble
			await _tap(action)
			_check(_fishing.phase == _fishing.Phase.FIGHT and _cast.model.state == CastModel.State.LANDED,
				"fight, %s: %s leaves the fish on" % [round_name, action])
	Input.action_release(&"move_right")
	_check(_main.angler_pos == feet, "fight: he can't walk off")
	_check(_cast.model.rules == rules and _fishing.tackle.rod() == rod and _fishing.current_fly() == fly,
		"fight: the rules, the rod and the fly stay the same")
	_check(not _practice.active and _fishing.enabled, "fight: practice is back off")
	_fishing._end_fight("", 0.0)
	_fishing.fish.erase(trout)
	await _wait(0.3)


## Practice switched on with a fish on: its panel waits, so the tension bar stays
## readable, and comes up once the fish is in.
func _test_practice_waits_for_the_fish() -> void:
	await _cast_once()
	var trout := _trout_at_the_fly()
	trout.state = Fish.State.HOOKED
	_fishing._start_fight(trout)
	await _tap(&"practice_mode")
	_check(_practice.active and not _practice.is_showing(), "fight: the practice panel waits")
	_check(not String(_cast._feedback).contains("target"), "fight: and it doesn't ask for a target (%s)" % _cast._feedback)
	_fishing._end_fight("", 0.0)
	_check(_practice.is_showing(), "fight over: the practice panel comes up")
	await _tap(&"practice_mode")
	_check(not _practice.is_showing(), "practice off: the panel goes")
	_fishing.fish.erase(trout)
	await _wait(0.3)


## B, or a fresh cast, while a fish has the fly: it lets go at once, and says nothing
## about spitting a fly that isn't there.
func _test_reel_in_mid_take() -> void:
	for action: StringName in [&"back", &"cast_back"]:
		await _cast_once()
		var trout := _trout_at_the_fly()
		trout.state = Fish.State.TAKEN
		_fishing._fly_taken = true
		await _tap(action)
		_check(_fishing.phase == _fishing.Phase.NONE, "take: %s ends the drift" % action)
		_check(trout.state == Fish.State.HOLDING, "take: %s, and the fish lets go (%s)" % [action, Fish.State.keys()[trout.state]])
		await _wait(trout.species.set_max + 0.2)
		_check(not String(_cast._feedback).contains("spat"), "take: %s, and nothing spits a fly that's gone" % action)
		_fishing.fish.erase(trout)
		if _cast.model.state != CastModel.State.IDLE:
			_cast.reel_in_line("")
		await _wait(0.3)


## Practice switched off before its cast is reeled in: the line comes in,
## rather than lying dead on the water. A real drift is left alone.
func _test_leaving_practice() -> void:
	await _tap(&"practice_mode")
	await _cast_once()
	_check(_cast.model.state == CastModel.State.LANDED, "practice: the cast is on the water")
	await _tap(&"practice_mode")
	_check(_cast.model.state == CastModel.State.IDLE, "practice: leaving it brings the line in")
	await _cast_once()
	await _tap(&"practice_mode")
	await _tap(&"practice_mode")
	await _wait(0.2)
	_check(_fishing.phase == _fishing.Phase.DRIFT and _cast.model.state == CastModel.State.LANDED,
		"practice: on and off again leaves a real drift alone")
	_cast.reel_in_line("")
	await _wait(0.2)


## A hint that names a button names it for whatever you're holding: the pad's
## name and the key. "Press B" is no help on a keyboard, where B does nothing.
## Until the hints follow the device (REQ-0016), each one lists them, and fits.
func _test_hints_name_your_button() -> void:
	await _cast_once()
	for action: StringName in [&"change_fly", &"change_rod", &"cycle_rules"]:
		await _tap(action)
		_check_hint("%s with line out" % action, ["B", "Circle", "Backspace"])
	var trout := _trout_at_the_fly()
	trout.state = Fish.State.HOOKED
	_fishing._start_fight(trout)
	_check_hint("fish on", ["A", "Cross", "Space"])
	_fishing._end_fight("", 0.0)
	_fishing.fish.erase(trout)
	await _wait(0.3)
	_cast._flight_to = _main.angler_pos  # a cast that comes down on the bank
	_cast._on_landed("Fair", 0.8)
	_check_hint("snagged", ["B", "Circle", "Backspace"])
	for i in _fishing.tackle.rods.size():
		_fishing.tackle.next_rod()
		if not _fishing.can_cast():
			await _tap(&"cast_back")
			_check_hint("no fly for the %s" % _fishing.tackle.rod().display_name, ["L2", "R"])


## Every way to fumble a cast: what the coaching says fits on the screen, and
## calls the bumpers L1 / Q and R1 / E. "Press R" on a keyboard changes the rod.
func _test_cast_coaching_names_your_button() -> void:
	var said := {}
	var listen := func(text: String, _quality: float) -> void: said[text] = true
	_cast.model.feedback.connect(listen)
	var ideal: float = _cast.model.ideal_stroke_time()
	for presses: Array in [
			[[&"cast_back", 0.0, 0.15]],  # let go too soon
			[[&"cast_back", 0.0, 1.5]],  # held too long
			[[&"cast_back", 0.0, ideal], [&"cast_forward", ideal + 0.04, ideal * 2.0]],  # a gap
			[[&"cast_back", 0.0, ideal + 0.1], [&"cast_forward", ideal, ideal + 1.5]],  # forward held too long
			[[&"cast_back", 0.0, 2.0], [&"cast_forward", ideal, 2.0]]]:  # both held
		var t0: float = _cast._time
		while _cast._time - t0 < 2.2:
			for p: Array in presses:
				if _cast._time - t0 >= p[1] and _cast._time - t0 < p[2]:
					Input.action_press(p[0])
				else:
					Input.action_release(p[0])
			await process_frame
		_cast.reel_in_line("")
		await _wait(0.2)
	_cast.model.feedback.disconnect(listen)
	for expected in ["too soon", "Held L1 / Q", "A gap", "Held R1 / E", "Wind knot"]:
		_check(said.keys().any(func(t: String) -> bool: return t.contains(expected)), "coaching: a fumble says '%s'" % expected)
	for text: String in said:
		var words := text.replace(".", " ").split(" ", false)
		_check(not words.has("L") and not words.has("R"), "coaching: no bare L or R (%s)" % text)
		var wide := ThemeDB.fallback_font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 8).x + 6.0
		_check(wide <= _main.VIEW.x, "coaching: fits (%d px)" % wide)


## R1 / E first does nothing, so it says where to start, but never talks over
## the reason the last cast fell apart, and never speaks up in a good cast.
func _test_forward_bumper_first() -> void:
	await _wait(HudLayer.MESSAGE_SECONDS + 0.1)
	await _tap(&"cast_forward")
	_check(_cast.model.state == CastModel.State.IDLE, "forward first: no cast starts")
	_check_hint("forward first", ["L1", "Q"])
	await _wait(HudLayer.MESSAGE_SECONDS + 0.1)
	Input.action_press(&"cast_back")
	await _wait(0.15)
	Input.action_release(&"cast_back")
	await _wait(0.2)
	await _tap(&"cast_forward")
	_check(String(_cast._feedback).contains("too soon"), "forward after a collapse: keeps the reason (%s)" % _cast._feedback)
	await _wait(HudLayer.MESSAGE_SECONDS + 0.1)
	await _cast_once()
	_check(not String(_cast._feedback).contains("Start with"), "a good cast: no hint (%s)" % _cast._feedback)
	await _wait(HudLayer.MESSAGE_SECONDS + 0.1)
	await _tap(&"cast_forward")
	_check(not String(_cast._feedback).contains("Start with"), "line on the water: no hint (%s)" % _cast._feedback)
	_cast.reel_in_line("")
	await _wait(0.2)


## The coaching line has every one of `names` as a word of its own, and fits on
## the screen inside its box.
func _check_hint(when: String, names: Array) -> void:
	var text: String = _cast._feedback
	var words := text.replace(".", " ").replace("(", " ").replace(")", " ").split(" ", false)
	_check(names.all(func(n: String) -> bool: return words.has(n)), "hint, %s: names %s (%s)" % [when, ", ".join(names), text])
	var wide := ThemeDB.fallback_font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 8).x + 6.0
	_check(wide <= _main.VIEW.x, "hint, %s: fits (%d px)" % [when, wide])


func _trout_at_the_fly() -> Fish:
	_check(_fishing.phase == _fishing.Phase.DRIFT, "the fly lands on the water")
	var trout := Fish.new(load("res://data/fish/redband.tres"), _fishing._rng)
	trout.planned = true
	trout.length_in = 12.0
	trout.lie = _fishing.drift.fly
	trout.pos = trout.lie
	_fishing.fish.append(trout)
	return trout


func _cast_once() -> void:
	Input.action_press(&"cast_back")
	await _wait(_cast.model.ideal_stroke_time())
	Input.action_press(&"cast_forward")
	await _wait(0.08)
	Input.action_release(&"cast_back")
	await _wait(_cast.model.ideal_stroke_time())
	Input.action_release(&"cast_forward")
	await _wait(_cast.model.tuning.flight_time + 0.15)


func _tap(action: StringName) -> void:
	Input.action_press(action)
	await process_frame
	await process_frame
	Input.action_release(action)
	await process_frame


func _wait(seconds: float) -> void:
	var until: float = _cast._time + seconds
	while _cast._time < until:
		await process_frame


func _check(ok: bool, what: String) -> void:
	if ok:
		print("  ok   ", what)
	else:
		_failures += 1
		printerr("  FAIL ", what)
