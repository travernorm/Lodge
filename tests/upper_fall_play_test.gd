extends SceneTree
## Headless play in the Upper Fall, where the game starts: a river that runs
## down the screen and is fished from both banks. Casts and fights from each
## bank through the input system, and checks the fight follows the angler's
## facing, practice switched on mid-drift stops the bites, the HUD sits above
## the weather, and the debug views read a section's chunks.
##   godot --headless --fixed-fps 60 --path . --script res://tests/upper_fall_play_test.gd

var _failures := 0
var _world: Node
var _stream: Node
var _cast: Node
var _fishing: Node


func _initialize() -> void:
	_test_model()
	_test_at_the_bank()
	_run.call_deferred()


## The fight as pure logic: a fish hooked past the end of its swing isn't
## snapped to it, and side pressure is against the run.
func _test_model() -> void:
	var redband: FishSpecies = load("res://data/fish/redband.tres")
	for start: float in [-PI / 2.0, 0.6, PI - 0.05, -PI + 0.05]:
		var rng := RandomNumberGenerator.new()
		rng.seed = 5
		var f := FightModel.new(redband, 6.0, start, rng)
		var biggest := 0.0
		for i in 600:
			var before := f.angle
			f.update(1.0 / 60.0, Vector2(0, -0.3))
			biggest = maxf(biggest, absf(f.angle - before))
		_check(biggest < 0.05, "model: hooked at %.2f rad, the fish never jumps round (%.3f rad in a frame)" % [start, biggest])
	# Water 8 m out and no further: a run stops at the bank and comes back.
	var rng2 := RandomNumberGenerator.new()
	rng2.seed = 5
	var held := FightModel.new(redband, 6.0, -PI / 2.0, rng2)
	var furthest := 0.0
	for i in 240:
		held.update(1.0 / 60.0, Vector2.ZERO if i < 60 else Vector2(0, -0.5), func(_a: float, out: float) -> bool: return out <= 8.0)
		furthest = maxf(furthest, held.distance)
	_check(furthest <= 8.0 and furthest > 7.0, "model: a run stops at the far bank (%.2f m)" % furthest)
	var with_run := _stamina_after(redband, 0.6)
	var against := _stamina_after(redband, -0.6)
	_check(against < with_run, "model: side pressure against the run tires it more (%.3f < %.3f)" % [against, with_run])


## Water from 3 m past the rod outward, along a straight bank. Hauled in, the
## fish comes to the edge and is held there: the line never runs on over the
## land without it, so its next run shows at once, along the bank. It's landed
## there when it's tired. A boulder on the way in doesn't count as the bank.
func _test_at_the_bank() -> void:
	var redband: FishSpecies = load("res://data/fish/redband.tres")
	var water := func(angle: float, out: float) -> bool: return -sin(angle) * out >= 3.0
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var f := FightModel.new(redband, 6.0, -PI / 2.0, rng)
	var ashore := 0
	var still := 0.0
	var longest_still := 0.0
	var reached := INF
	var result := FightModel.Result.FIGHTING
	for i in 60 * 40:
		var was := Vector2(f.angle, f.distance)
		result = f.update(1.0 / 60.0, Vector2(0, -0.55 if f.running else -0.95), water)
		if result != FightModel.Result.FIGHTING:
			break
		ashore += 0 if water.call(f.angle, f.distance) else 1
		reached = minf(reached, -sin(f.angle) * f.distance)
		still = still + 1.0 / 60.0 if f.running and Vector2(f.angle, f.distance).is_equal_approx(was) else 0.0
		longest_still = maxf(longest_still, still)
	_check(ashore == 0 and reached < 3.2, "bank: hauled in, it stops at the water's edge (%.2f m out, %d frames ashore)" % [reached, ashore])
	_check(longest_still < 0.1, "bank: a run from the edge shows at once (still for %.2f s)" % longest_still)
	_check(result == FightModel.Result.LANDED and f.at_bank and f.distance > FightModel.LAND_DISTANCE,
		"bank: tired out, it's landed at the edge (%s)" % FightModel.Result.keys()[result])

	var past_rock := func(_angle: float, out: float) -> bool: return out > 5.0 or out < 4.0
	f = FightModel.new(redband, 6.0, -PI / 2.0, rng)
	f.running = false
	f._phase_timer = 60.0
	f.stamina = 0.1
	var held := false
	while f.update(1.0 / 60.0, Vector2(0, -0.6), past_rock) == FightModel.Result.FIGHTING:
		held = held or f.at_bank
	_check(not held and f.distance <= FightModel.LAND_DISTANCE, "bank: a boulder on the way in doesn't hold it (landed at %.2f m)" % f.distance)


## Stamina left after half a second of pressure pushed `side` along the run.
func _stamina_after(species: FishSpecies, side: float) -> float:
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var f := FightModel.new(species, 6.0, -PI / 2.0, rng)
	for i in 30:
		f.update(1.0 / 60.0, Vector2(side * f.run_dir, 0.0))
	return f.stamina


func _run() -> void:
	_world = (load("res://scenes/world.tscn") as PackedScene).instantiate()
	root.add_child(_world)
	await process_frame
	_stream = _world.section
	_cast = _stream.get_node(^"Cast")
	_fishing = _stream.fishing()
	_fishing.stock(null, 7)
	await _test_line_lands_straight()
	Engine.time_scale = 4.0
	for side: float in [1.0, -1.0]:
		await _fish_from(side)
	await _test_practice_mid_drift()
	Engine.time_scale = 1.0
	_test_hud_layer()
	await _test_debug_views()
	_world.queue_free()
	await process_frame
	if _failures == 0:
		print("Upper Fall play tests passed.")
		quit(0)
	else:
		printerr("%d Upper Fall play test(s) failed." % _failures)
		quit(1)


## The line comes down along the cast, wherever the last drift ended: on the
## first cast of the day, and after walking on from a fly left downstream.
func _test_line_lands_straight() -> void:
	var start: Vector2 = _stream.angler_pos
	for step_m: float in [0.0, 0.0, 14.0]:
		_stream.angler_pos = start + Vector2(0.0, WorldScale.to_px(step_m))
		await _wait(1.0)
		var bows: Array[float] = []
		var note := func(_presentation: String, _quality: float) -> void:
			for i in 2:
				await process_frame  # the rod settles onto the fly
			bows.append(_fishing.drift.bow())
		_cast.model.landed.connect(note)
		await _cast_once()
		_cast.model.landed.disconnect(note)
		_check(bows.size() == 1 and absf(bows[0]) < 0.2, "the line lands straight, %d m on (bow %s m)" % [step_m, bows])
		await _wait(1.0)
		_cast.reel_in_line("")
		await _wait(0.3)
	_stream.angler_pos = start


## Stands on one bank below the bridge, casts, hooks a trout and lands it.
func _fish_from(side: float) -> void:
	await _stand_on(side)
	var bank := "facing %d degrees" % roundi(rad_to_deg(_stream.facing_angle()))
	await _cast_once()
	_check(_fishing.phase == _fishing.Phase.DRIFT, "%s: the fly lands on the water" % bank)
	if _fishing.phase != _fishing.Phase.DRIFT:
		return
	var trout := Fish.new(load("res://data/fish/redband.tres"), _fishing._rng)
	trout.planned = true
	trout.length_in = 12.0
	trout.lie = _fishing.drift.fly
	trout.pos = trout.lie
	trout.state = Fish.State.HOOKED
	_fishing.fish.append(trout)
	var caught: int = _fishing.catches.size()
	var line: Vector2 = _fishing.drift.fly - WorldScale.vec_to_m(_stream.rest_hand_position())
	_fishing._start_fight(trout)
	var seen: float = _fishing.fight.angle + _stream.facing_angle()
	_check(absf(angle_difference(seen, line.angle())) < 0.01, "%s: the fight starts where the fish was hooked, as the angler sees it" % bank)
	var stuck := 0.0
	var longest_stuck := 0.0
	var biggest_step := 0.0
	var behind := 0
	var t0: float = _cast._time
	while _fishing.phase == _fishing.Phase.FIGHT and _cast._time - t0 < 60.0:
		var fm: FightModel = _fishing.fight
		# Push against the run as it looks on screen, or straight across.
		var want := Vector2(-fm.run_dir * 0.4, -0.1) if fm.running else Vector2(0, -0.85)
		_stick(want.rotated(_stream.facing_angle()))
		var before := trout.pos
		var distance := fm.distance
		var time: float = _cast._time
		await process_frame
		if _fishing.phase != _fishing.Phase.FIGHT:
			break
		var step := trout.pos.distance_to(before)
		biggest_step = maxf(biggest_step, step - 8.0 * (_cast._time - time))  # past what a run covers in the frame
		stuck = stuck + _cast._time - time if step == 0.0 and absf(fm.distance - distance) > 0.0001 else 0.0
		longest_stuck = maxf(longest_stuck, stuck)
		# It stays out in front of him, across the water he faces.
		var out: Vector2 = trout.pos - WorldScale.vec_to_m(_stream.rest_hand_position())
		if out.dot(Vector2.UP.rotated(_stream.facing_angle())) < 0.0:
			behind += 1
	_stick(Vector2.ZERO)
	_check(_fishing.catches.size() == caught + 1, "%s: the fight ends in a catch" % bank)
	_check(longest_stuck < 0.25, "%s: the fish moves as it fights (stuck %.2f s at most)" % [bank, longest_stuck])
	_check(biggest_step < 0.5, "%s: and never jumps (%.2f m past its speed)" % [bank, biggest_step])
	_check(behind == 0, "%s: and stays in front of him (%d frames behind)" % [bank, behind])
	_fishing.fish.erase(trout)
	await _wait(0.3)


## Practice switched on while a fly drifts: no roll, no rise.
func _test_practice_mid_drift() -> void:
	await _cast_once()
	_check(_fishing.phase == _fishing.Phase.DRIFT, "practice: a drift is on")
	await _tap(&"practice_mode")
	var trout: Fish = Fish.new((load("res://data/fish/redband.tres") as FishSpecies).duplicate(), _fishing._rng)
	trout.species.bite_chance = 1.0
	trout.species.selectivity = 0.0
	trout.planned = true
	trout.lie = _fishing.drift.fly
	trout.pos = trout.lie
	_fishing.fish.append(trout)
	await _wait(1.5)
	_check(trout.state == Fish.State.HOLDING and trout.last_bite_chance == 0.0, "practice: switched on mid-drift, fish leave the fly alone")
	_fishing.fish.erase(trout)
	await _tap(&"practice_mode")
	_cast.reel_in_line("")
	await _wait(0.2)


## Text is painted above the weather's light and below the debug overlay.
func _test_hud_layer() -> void:
	var weather: CanvasLayer = _stream.get_node(^"Weather")
	var debug: CanvasLayer = _stream.get_node(^"DebugLayer")
	for path: NodePath in [^"Cast", ^"Fishing", ^"Practice"]:
		var hud: CanvasLayer = null
		for child in _stream.get_node(path).get_children():
			if child is HudLayer:
				hud = child
		_check(hud != null and hud.layer > weather.layer and hud.layer < debug.layer,
			"hud: %s draws its text above the weather, below the debug view" % path)


## The read-the-water and water types views find lies and types in a section.
func _test_debug_views() -> void:
	var overlay: Control = _stream.get_node(^"DebugLayer/DebugOverlay")
	var fields: Array = overlay._fields_on_screen(_stream.river, _stream.screen_origin())
	_check(not fields.is_empty(), "debug: the chunks on screen are found (%d)" % fields.size())
	var lies := 0
	var typed := 0
	for part in fields:
		var field: RiverField = part[0]
		var r: Rect2i = overlay._cells(field, part[1])
		_check(r.has_area() and r.end.x <= field.cols and r.end.y <= field.rows, "debug: its cells are inside the chunk")
		var types := WaterTypes.classify(field, WaterTypeRules.shared())
		for j in range(r.position.y, r.end.y):
			for i in range(r.position.x, r.end.x):
				lies += 1 if field.lie[j * field.cols + i] > 0.15 else 0
				typed += 1 if types.cells[j * field.cols + i] != 255 else 0
	_check(lies > 0 and typed > 0, "debug: there are lies (%d cells) and water types (%d cells) to show" % [lies, typed])
	for frame in 5:  # every view opens without an error
		var press := InputEventAction.new()
		press.action = &"toggle_debug"
		press.pressed = true
		Input.parse_input_event(press)
		await process_frame
		await process_frame


## Puts the angler on dry land below the bridge: 1 for the right bank as the
## river runs, -1 for the left.
func _stand_on(side: float) -> void:
	var river: RiverField = _stream.river
	var k := roundi(river.centre.size() * 0.12)
	var across: Vector2 = river.centre_dir[k].orthogonal() * side
	var p: Vector2 = river.centre[k]
	while river.is_water(p):
		p += across * 0.25
	_stream.angler_pos = WorldScale.vec_to_px(p + across * 1.2)
	await _wait(2.0)  # he turns to face the water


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


func _stick(v: Vector2) -> void:
	for pair in [[&"rod_left", &"rod_right", v.x], [&"rod_up", &"rod_down", v.y]]:
		Input.action_release(pair[0])
		Input.action_release(pair[1])
		if pair[2] != 0.0:
			Input.action_press(pair[0] if pair[2] < 0.0 else pair[1], absf(pair[2]))


func _check(ok: bool, what: String) -> void:
	if ok:
		print("  ok   ", what)
	else:
		_failures += 1
		printerr("  FAIL ", what)
