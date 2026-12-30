extends SceneTree
## Headless play on the demo stretch (REQ-0002): a trout caught in the pocket
## water behind a boulder and another in the pool, each fished from the bank
## with a real cast, drift, hook set and fight through input. The spots are
## found from the water itself (WaterTypes), so moving a boulder doesn't break it.
##   godot --headless --fixed-fps 60 --path . --script res://tests/two_waters_test.gd

const WATERS: Array[WaterTypeRules.WaterType] = [WaterTypeRules.WaterType.POCKET, WaterTypeRules.WaterType.POOL]
## How far (m) either side of the fly has to be the same kind of water.
const ROOM := 0.5
const CASTS := 6

var _failures := 0
var _main: Node
var _cast: Node
var _fishing: Node


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	_main = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(_main)
	await process_frame
	_cast = _main.get_node(^"Cast")
	_fishing = _main.get_node(^"Fishing")
	_fishing.stock(null, 7)
	_fishing.fish.clear()  # only the trout this test puts there
	for water in WATERS:
		await _catch_in(water)
	_main.queue_free()
	await process_frame
	if _failures == 0:
		print("Two waters tests passed.")
		quit(0)
	else:
		printerr("%d two waters test(s) failed." % _failures)
		quit(1)


func _catch_in(water: WaterTypeRules.WaterType) -> void:
	var where := WaterTypeRules.label(water)
	var feet := _bank_spot_for(water)
	_check(feet != Vector2.INF, "%s: there's a place on the bank to fish it from" % where)
	if feet == Vector2.INF:
		return
	_main.angler_pos = feet
	await _wait(2.0)  # he turns to face the water
	var caught: int = _fishing.catches.size()
	for attempt in CASTS:
		await _cast_once()
		var fly: Vector2 = _fishing.drift.fly
		_check(_fishing.phase == _fishing.Phase.DRIFT and _type_at(fly) == water,
			"%s: cast %d lands in it (%s)" % [where, attempt + 1, WaterTypeRules.label(_type_at(fly))])
		var trout := _eager_trout(fly)
		if await _until(func() -> bool: return trout.state == Fish.State.TAKEN, 3.0):
			await _wait(trout.species.set_min + 0.05)
			await _tap(&"interact")
			_check(_fishing.phase == _fishing.Phase.FIGHT, "%s: the hook set starts a fight" % where)
			await _fight()
			break
		_fishing.fish.erase(trout)
		await _tap(&"back")
		await _wait(0.3)
	_check(_fishing.catches.size() == caught + 1, "%s: a trout is landed" % where)
	_stick(Vector2.ZERO)
	await _wait(0.5)


## Feet (px) on dry land from which a Short cast straight at the river comes
## down with the same kind of water all round the fly. INF if there are none.
func _bank_spot_for(water: WaterTypeRules.WaterType) -> Vector2:
	var angler: Angler = _main._walker
	var size: Vector2 = _main.stretch.size_m
	var before := angler.feet
	var reach: float = _main.ROD_LENGTH + WorldScale.to_px(_cast.model.rules.start_line(_cast.model))
	var found := Vector2.INF
	for y in range(1, floori(size.y)):
		for x in range(1, floori(size.x)):
			var feet := WorldScale.vec_to_px(Vector2(x, y))
			if not angler._walkable(feet):
				continue
			angler.feet = feet
			var lands := WorldScale.vec_to_m(angler.rest_hand_position() + angler.water_direction() * reach)
			if [Vector2.ZERO, Vector2(ROOM, 0), Vector2(-ROOM, 0), Vector2(0, ROOM), Vector2(0, -ROOM)].all(
					func(o: Vector2) -> bool: return _type_at(lands + o) == water):
				found = feet
				break
		if found != Vector2.INF:
			break
	angler.feet = before
	return found


func _type_at(p: Vector2) -> int:
	return WaterTypes.at(_main.river, WaterTypeRules.shared(), p)


## A trout on the fly's nose that takes whatever is tied on.
func _eager_trout(at: Vector2) -> Fish:
	var trout := Fish.new((load("res://data/fish/redband.tres") as FishSpecies).duplicate(), _fishing._rng)
	trout.species.bite_chance = 1.0
	trout.species.selectivity = 0.0
	trout.planned = true
	trout.length_in = 12.0
	trout.lie = at
	trout.pos = at
	_fishing.fish.append(trout)
	return trout


func _fight() -> void:
	await _until(func() -> bool:
		if _fishing.phase != _fishing.Phase.FIGHT:
			return true
		var fm: FightModel = _fishing.fight
		var want := Vector2(-fm.run_dir * 0.4, -0.1) if fm.running else Vector2(0, -0.85)
		_stick(want.rotated(_main.facing_angle()))
		return false, 60.0)


func _cast_once() -> void:
	Input.action_press(&"cast_back")
	await _wait(_cast.model.ideal_stroke_time())
	Input.action_press(&"cast_forward")
	await _wait(0.08)
	Input.action_release(&"cast_back")
	await _wait(_cast.model.ideal_stroke_time())
	Input.action_release(&"cast_forward")
	await _wait(_cast.model.tuning.flight_time + 0.1)


func _tap(action: StringName) -> void:
	Input.action_press(action)
	await process_frame
	await process_frame
	Input.action_release(action)
	await process_frame


func _until(done: Callable, seconds: float) -> bool:
	var until: float = _cast._time + seconds
	while _cast._time < until:
		if done.call():
			return true
		await process_frame
	return false


func _wait(seconds: float) -> void:
	await _until(func() -> bool: return false, seconds)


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
