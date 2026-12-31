extends SceneTree
## Plays the game by itself with random but plausible input, to shake out bugs
## a scripted test wouldn't think of: walks both banks, crosses the bridge,
## casts in every direction, mends, sets, fights, swaps flies, rods, rules and
## weather, opens the debug views and toggles practice mid-anything. After
## every frame it checks things that must always hold, and prints each breach
## once with the seed, the time and what it was doing.
##   godot --headless --fixed-fps 60 --path . --script res://tools/soak.gd -- [seed] [game minutes]
## Run it several times with different seeds. Exits 1 if anything broke.
## Godot's own errors print too: search the output for ERROR.

const HOLD_ACTIONS: Array[StringName] = [&"move_left", &"move_right", &"move_up", &"move_down",
	&"rod_left", &"rod_right", &"rod_up", &"rod_down", &"cast_back", &"cast_forward", &"interact"]
## Buttons a player might hit by mistake with a fish on.
const MASH: Array[StringName] = [&"back", &"cast_back", &"cast_forward", &"practice_mode", &"cycle_rules",
	&"change_fly", &"change_rod", &"mend", &"debug_weather", &"toggle_debug"]

var _world: Node
var _rng := RandomNumberGenerator.new()
var _seed := 1
var _minutes := 5.0
var _time := 0.0
var _doing := "starting"
var _breaches := {}
var _counts := {}
var _stream: Node
var _cast: Node
var _fishing: Node
var _last_fish_pos := Vector2.INF
var _last_feet := Vector2.INF
var _untended := 0  # frames a fish has held the fly with no drift
var _unseen := 0  # frames the fly or a hooked fish has been off the screen
var _apart := 0  # frames the fishing node and the cast have disagreed


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() > 0:
		_seed = int(args[0])
	if args.size() > 1:
		_minutes = float(args[1])
	_rng.seed = _seed
	_world = (load("res://scenes/world.tscn") as PackedScene).instantiate()
	root.add_child(_world)
	_run.call_deferred()


func _run() -> void:
	await process_frame
	_bind()
	_fishing.stock(null, _seed)
	while _time < _minutes * 60.0:
		_bind()
		var roll := _rng.randf()
		if roll < 0.25:
			await _walk()
		elif roll < 0.8:
			await _fish()
		elif roll < 0.86:
			await _tap([&"change_fly", &"change_rod"][_rng.randi() % 2])
		elif roll < 0.9:
			await _tap(&"debug_weather")
		elif roll < 0.94:
			await _tap(&"toggle_debug")
		elif roll < 0.97:
			await _tap(&"cycle_rules")
		else:
			await _tap(&"practice_mode")
			await _fish()
			await _tap(&"practice_mode")
	_release_all()
	print("soak seed %d: %.0f game minutes, %s" % [_seed, _minutes, _counts])
	for what: String in _breaches:
		printerr("  BROKE  %s  (%s)" % [what, _breaches[what]])
	print("soak seed %d: %s" % [_seed, "clean" if _breaches.is_empty() else "%d kinds of breach" % _breaches.size()])
	quit(0 if _breaches.is_empty() else 1)


## The section being played (it changes when the angler walks into an exit).
func _bind() -> void:
	if _world.section == _stream:
		return
	_stream = _world.section
	_cast = _stream.get_node(^"Cast")
	_fishing = _stream.fishing()
	_last_feet = Vector2.INF
	_count("sections entered")


# --- What the player does ----------------------------------------------------

func _walk() -> void:
	_doing = "walking"
	if _rng.randf() < 0.3:
		_teleport()
	elif _rng.randf() < 0.25 and _cast.model.state == CastModel.State.IDLE and not _stream.links.is_empty():
		_last_feet = Vector2.INF
		_stream.angler_pos = WorldScale.vec_to_px((_stream.links[0] as SectionLink).exit.get_center())
		await _wait(2.0)
	var dir := Vector2.from_angle(_rng.randf() * TAU)
	_hold(&"move_left", &"move_right", dir.x)
	_hold(&"move_up", &"move_down", dir.y)
	await _wait(_rng.randf_range(0.5, 4.0))
	_release_all()
	if not _breaches.has("walk") and _cast.model.state == CastModel.State.LANDED:
		await _tap(&"back")


## A long walk in no time: to dry land somewhere along the section.
func _teleport() -> void:
	var river: RiverField = _stream.river
	if river.centre.is_empty() or _cast.model.state != CastModel.State.IDLE:
		return
	var k := _rng.randi_range(int(river.centre.size() * 0.08), int(river.centre.size() * 0.92))
	var across: Vector2 = river.centre_dir[k].orthogonal() * (1.0 if _rng.randf() < 0.5 else -1.0)
	var p: Vector2 = river.centre[k]
	for i in 100:
		p += across * 0.25
		if Footing.can_stand(river, p) and Footing.can_stand(river, p + across):
			break
	p += across * _rng.randf_range(0.6, 1.5)
	if Footing.can_stand(river, p) and river.bounds().grow(-2.0).has_point(p):
		_last_feet = Vector2.INF
		_stream.angler_pos = WorldScale.vec_to_px(p)
		_count("teleports")


func _fish() -> void:
	_doing = "casting"
	var falses := _rng.randi_range(0, 3)
	var sloppy := _rng.randf() * 0.3
	Input.action_press(&"cast_back")
	_hold(&"move_left", &"move_right", _rng.randf_range(-1.0, 1.0))
	await _wait(_stroke(sloppy))
	for i in falses + 1:
		Input.action_press(&"cast_forward")
		await _wait(0.08)
		Input.action_release(&"cast_back")
		await _wait(_stroke(sloppy))
		if i == falses:
			break
		Input.action_press(&"cast_back")
		await _wait(0.08)
		Input.action_release(&"cast_forward")
		await _wait(_stroke(sloppy))
	_release_all()
	await _wait(0.6)
	if _cast.model.state != CastModel.State.LANDED:
		_count("collapsed casts")
		return
	_count("casts landed")
	if _fishing.phase != _fishing.Phase.DRIFT:
		await _tap(&"back")
		return
	_doing = "drifting"
	# Half the drifts, a keen trout is right there.
	if _rng.randf() < 0.5 and not _fishing.fish.is_empty() and _fishing.enabled:
		var trout: Fish = _fishing.fish[_rng.randi() % _fishing.fish.size()]
		if trout.state == Fish.State.HOLDING:
			trout.lie = _fishing.drift.fly
			trout.pos = trout.lie
			trout.roll(1.0, Vector2(0.2, 1.0))
	var until := _time + _rng.randf_range(1.0, 12.0)
	while _time < until and _fishing.phase == _fishing.Phase.DRIFT:
		var taken := false
		for f: Fish in _fishing.fish:
			taken = taken or f.state == Fish.State.TAKEN
		if taken:
			await _wait(_rng.randf_range(0.1, 1.2))
			# Mostly the right button. Now and then a panicked one.
			await _tap(&"interact" if _rng.randf() < 0.85 else MASH[_rng.randi() % MASH.size()])
			break
		if _rng.randf() < 0.01:
			await _tap(&"mend")
			_count("mends")
		if _rng.randf() < 0.002:
			await _tap(&"practice_mode")
			await _tap(&"practice_mode")
		await _step()
	if _fishing.phase == _fishing.Phase.FIGHT:
		await _fight()
	elif _cast.model.state == CastModel.State.LANDED and _rng.randf() < 0.7:
		await _tap([&"back", &"interact"][_rng.randi() % 2])
	await _wait(0.8)


func _fight() -> void:
	_doing = "fighting"
	_count("fights")
	var before: int = _fishing.catches.size()
	var skill := _rng.randf()
	var until := _time + 90.0
	while _fishing.phase == _fishing.Phase.FIGHT and _time < until:
		var fm: FightModel = _fishing.fight
		var want := Vector2(0, -0.85) if not fm.running or skill < 0.2 else Vector2(-fm.run_dir * 0.4, -0.1)
		want = want.rotated(_stream.facing_angle()) if skill < 0.9 else Vector2.ZERO
		_hold(&"rod_left", &"rod_right", want.x)
		_hold(&"rod_up", &"rod_down", want.y)
		# Fumbling: every other button, and trying to walk, in the middle of it.
		if _rng.randf() < 0.01:
			_hold(&"move_left", &"move_right", _rng.randf_range(-1.0, 1.0))
			await _tap(MASH[_rng.randi() % MASH.size()])
		await _step()
	_release_all()
	_check(_fishing.phase != _fishing.Phase.FIGHT, "a fight never ended")
	if _fishing.catches.size() > before:
		_count("landed")


# --- What must always hold ---------------------------------------------------

func _check_frame(delta: float) -> void:
	_check(_fishing.phase != _fishing.Phase.FIGHT or (_fishing.hooked != null and _fishing.fight != null), "a fight without a fish")
	_check(_fishing.phase == _fishing.Phase.FIGHT or _fishing.hooked == null, "a hooked fish without a fight")
	var state: int = _cast.model.state
	# The cast can change just after the fishing node has had its turn, so they
	# may disagree for a frame. Any longer and something is stuck.
	var agree: bool = _fishing.phase == _fishing.Phase.NONE or state == CastModel.State.LANDED
	_apart = 0 if agree else _apart + 1
	_check(_apart < 3, "fishing (phase %d) while the cast is %s" % [_fishing.phase, CastModel.State.keys()[state]])
	_check(_fishing.phase != _fishing.Phase.FIGHT or state == CastModel.State.LANDED,
		"fighting a fish with the line reeled in")
	_check(_cast.fly_pos.is_finite() and _fishing.drift.fly.is_finite() and _fishing.drift.belly.is_finite(), "a position that isn't a number")
	var river: RiverField = _stream.river
	var feet: Vector2 = _stream.angler_pos
	_check(Footing.can_stand(river, WorldScale.vec_to_m(feet)), "the angler is standing in the water or in a rock")
	if _last_feet != Vector2.INF:
		_check(feet.distance_to(_last_feet) <= Angler.SPEED * 1.5 * delta + 0.5, "the angler jumped")
		_check(feet == _last_feet or _fishing.phase == _fishing.Phase.NONE, "the angler walked with line out")
	_last_feet = feet
	if _fishing.hooked != null:
		var at: Vector2 = _fishing.hooked.pos
		_check(_near_water(river, at), "a hooked fish is out of the water")
		if _last_fish_pos != Vector2.INF:
			_check(at.distance_to(_last_fish_pos) < 0.3 + 10.0 * delta, "a hooked fish jumped")
		_last_fish_pos = at
	else:
		_last_fish_pos = Vector2.INF
	var taken := 0
	for f: Fish in _fishing.fish:
		taken += 1 if f.state == Fish.State.TAKEN else 0
	_check(taken <= 1, "two fish have the fly")
	_untended = _untended + 1 if taken > 0 and _fishing.phase != _fishing.Phase.DRIFT else 0
	_check(_untended < 3, "a fish holds a fly that isn't on the water")
	if _fishing.phase == _fishing.Phase.DRIFT and _fishing.enabled:
		_check(river.bounds().has_point(_fishing.drift.fly), "the fly drifted off the map")
	var on_line: bool = _fishing.phase == _fishing.Phase.DRIFT or _fishing.phase == _fishing.Phase.FIGHT
	_unseen = _unseen + 1 if on_line and not _stream.visible_rect().has_point(_fishing.line_target()) else 0
	_check(_unseen < 30, "the end of the line is off the screen")


## In the water, in a rock, or no more than a couple of pixels up the bank.
func _near_water(river: RiverField, p: Vector2) -> bool:
	if river.is_water(p) or river.is_solid(p):
		return true
	for i in 8:
		if river.is_water(p + Vector2.from_angle(TAU * i / 8.0) * 0.25):
			return true
	return false


func _check(ok: bool, what: String) -> void:
	if not ok and not _breaches.has(what):
		_breaches[what] = "at %.1f s, %s, %s, angler at %s m" % [_time, _stream.stretch.display_name, _doing,
			WorldScale.vec_to_m(_stream.angler_pos).snappedf(0.1)]


# --- Input and time ----------------------------------------------------------

func _stroke(sloppy: float) -> float:
	return _cast.model.ideal_stroke_time() * (1.0 + _rng.randf_range(-sloppy, sloppy))


func _step() -> void:
	var before: float = _cast._time
	await process_frame
	_bind()
	var delta: float = maxf(_cast._time - before, 1.0 / 60.0)
	_time += delta
	if _stream.is_inside_tree():
		_check_frame(delta)


func _wait(seconds: float) -> void:
	var until := _time + seconds
	while _time < until:
		await _step()


## Presses as real events too, so views that listen for events hear it.
func _tap(action: StringName) -> void:
	for down: bool in [true, false]:
		var e := InputEventAction.new()
		e.action = action
		e.pressed = down
		Input.parse_input_event(e)
		await _step()
		await _step()
	_count(String(action))


func _hold(negative: StringName, positive: StringName, value: float) -> void:
	Input.action_release(negative)
	Input.action_release(positive)
	if value != 0.0:
		Input.action_press(negative if value < 0.0 else positive, absf(value))


func _release_all() -> void:
	for a in HOLD_ACTIONS:
		Input.action_release(a)


func _count(what: String) -> void:
	_counts[what] = _counts.get(what, 0) + 1
