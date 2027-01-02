extends SceneTree
## Plays the Upper Fall from its far bank: walk, cast, hook set, fight and catch
## card, then the read-the-water and water types views. Same interface as
## tools/capture_screenshot.gd, so the nightly records it (docs/NIGHTLY.md):
##   godot --path . --script res://tools/demo_upper_fall.gd -- out_prefix
## Writes <out_prefix>-far-bank.png, -fight.png, -caught.png, -water.png and
## -types.png at 3x.

## Feet (m) on the right-hand bank below the footbridge.
const FAR_BANK := Vector2(103.7, 19.0)

var _prefix := "user://upper_fall"
var _world: Node
var _stream: Node
var _cast: Node
var _fishing: Node


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() > 0:
		_prefix = args[0]
	_world = (load("res://scenes/world.tscn") as PackedScene).instantiate()
	root.add_child(_world)
	_run.call_deferred()


func _run() -> void:
	await process_frame
	_stream = _world.section
	_cast = _stream.get_node(^"Cast")
	_fishing = _stream.fishing()
	var day := Conditions.new()
	day.season = Calendar.Season.SPRING
	day.slot = Calendar.Slot.NOON
	day.weather = Calendar.Weather.SUNNY
	_fishing.stock(day, 7)
	_stream.angler_pos = WorldScale.vec_to_px(FAR_BANK)
	await _wait(0.8)
	Input.action_press(&"move_up")
	await _wait(0.4)
	Input.action_release(&"move_up")
	await _wait(0.6)
	await _save("far-bank")

	await _cast_once()
	var trout: Fish = _fishing.fish[0]
	trout.lie = _fishing.drift.fly
	trout.pos = trout.lie
	trout.roll(1.0, Vector2(0.4, 0.5))
	while trout.state != Fish.State.TAKEN:
		await process_frame
	await _wait(trout.species.set_min + 0.05)
	Input.action_press(&"interact")
	await _wait(0.05)
	Input.action_release(&"interact")

	var t0: float = _cast._time
	var saved := false
	while _fishing.phase == _fishing.Phase.FIGHT and _cast._time - t0 < 16.0:
		var fm: FightModel = _fishing.fight
		var want := Vector2(-fm.run_dir * 0.6, -0.1) if fm.running else Vector2(0, -0.9)
		_stick(want.rotated(_stream.facing_angle()))
		if not saved and _cast._time - t0 > 1.2:
			saved = true
			await _save("fight")
		await process_frame
	_stick(Vector2.ZERO)
	await _wait(0.5)
	await _save("caught")
	await _wait(3.2)
	Input.action_press(&"move_down")  # walking off puts the card away
	await _wait(0.4)
	Input.action_release(&"move_down")
	await _wait(0.4)
	for label: String in ["controls", "water", "types"]:
		_press(&"toggle_debug")
		await _wait(0.1 if label == "controls" else 1.5)
		if label != "controls":
			await _save(label)
	quit(0)


func _cast_once() -> void:
	Input.action_press(&"cast_back")
	await _wait(_cast.model.ideal_stroke_time())
	Input.action_press(&"cast_forward")
	await _wait(0.08)
	Input.action_release(&"cast_back")
	await _wait(_cast.model.ideal_stroke_time())
	Input.action_release(&"cast_forward")
	await _wait(_cast.model.tuning.flight_time + 0.3)


func _press(action: StringName) -> void:
	for down: bool in [true, false]:
		var e := InputEventAction.new()
		e.action = action
		e.pressed = down
		Input.parse_input_event(e)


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


func _save(label: String) -> void:
	await RenderingServer.frame_post_draw
	var img := root.get_texture().get_image()
	img.resize(img.get_width() * 3, img.get_height() * 3, Image.INTERPOLATE_NEAREST)
	var path := "%s-%s.png" % [_prefix, label]
	img.save_png(path)
	print("Saved ", path)
