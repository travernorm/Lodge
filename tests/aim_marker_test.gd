extends SceneTree
## The aim marker shows where the fly will land. Casts Short and Middle from both
## banks of the Upper Fall and from its footbridge, straight and to each side,
## with every cast look, through the input system, and compares the marker all
## through the last forward cast with the landing. A trout only looks at a fly
## that passes within DriftPastRules.window_m, so the marker has to be honest.
##   godot --headless --fixed-fps 60 --path . --script res://tests/aim_marker_test.gd

## Feet (m): the near bank, the far bank, the footbridge.
const SPOTS := {"near bank": Vector2(82.0, 27.0), "far bank": Vector2(103.7, 19.0), "bridge": Vector2(94.0, 11.2)}
## How far off (px) the marker may be: under a fifth of a trout's window.
const CLOSE := 1.5

var _failures := 0
var _stream: Node
var _cast: Node


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var world: Node = (load("res://scenes/world.tscn") as PackedScene).instantiate()
	root.add_child(world)
	await process_frame
	_stream = world.section
	_cast = _stream.get_node(^"Cast")
	_stream.fishing().fish.clear()
	for look in CastLook.Style.size():
		for where: String in SPOTS:
			_stream.angler_pos = WorldScale.vec_to_px(SPOTS[where])
			await _wait(1.5)
			for aim: float in [-1.0, 0.0, 1.0]:
				await _check_cast("look %s, %s, aim %+.0f" % [_cast.trial.display_name(), where, aim], look % 2, aim)
		_cast.next_look_style()
	world.queue_free()
	await process_frame
	print("Aim marker tests passed." if _failures == 0 else "%d aim marker tests FAILED." % _failures)
	quit(1 if _failures > 0 else 0)


## One clean cast with `falses` false casts.
func _check_cast(label: String, falses: int, aim: float) -> void:
	var marks: Array[Vector2] = []
	Input.action_press(&"cast_back")
	await _stroke(aim)
	for i in falses + 1:
		await _swap(&"cast_forward", &"cast_back")
		marks.clear()
		await _stroke(aim, marks)
		if i < falses:
			await _swap(&"cast_back", &"cast_forward")
			await _stroke(aim)
	Input.action_release(&"cast_forward")
	while _cast.model.state != CastModel.State.LANDED:
		await process_frame
	var worst := 0.0
	for m in marks:
		worst = maxf(worst, m.distance_to(_cast._flight_to))
	_check(_cast.model.last_cast_quality > 0.99 and marks.size() > 10, "%s: a clean cast (%.2f)" % [label, _cast.model.last_cast_quality])
	_check(worst <= CLOSE, "%s: the marker is where the fly lands (%.1f px off)" % [label, worst])
	_cast.reel_in_line("")
	await _wait(0.1)


func _swap(press: StringName, release: StringName) -> void:
	Input.action_press(press)
	await _wait(0.08)
	Input.action_release(release)


## Holds the stroke to its ideal, noting where the marker is.
func _stroke(aim: float, marks: Array[Vector2] = []) -> void:
	await process_frame
	await process_frame
	while _cast.model.stroke_progress() < 1.0:
		_cast.model.aim = aim
		marks.append(_cast.aim_point())
		await process_frame


func _wait(seconds: float) -> void:
	var until: float = _cast._time + seconds
	while _cast._time < until:
		await process_frame


func _check(ok: bool, what: String) -> void:
	if not ok:
		_failures += 1
		printerr("FAIL: ", what)
