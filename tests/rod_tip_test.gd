extends SceneTree
## The line leaves the rod at its tip: through casts, a hook set and the fly lying
## on the water, with every cast look, the rod as drawn ends where the line as
## drawn begins, in the same frame.
##   godot --headless --fixed-fps 60 --path . --script res://tests/rod_tip_test.gd

const SPOT := Vector2(103.7, 19.0)

var _failures := 0
var _stream: Node
var _cast: Node
var _worst := 0.0
var _frames := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var world: Node = (load("res://scenes/world.tscn") as PackedScene).instantiate()
	root.add_child(world)
	await process_frame
	_stream = world.section
	_cast = _stream.get_node(^"Cast")
	_stream.fishing().fish.clear()
	_stream.angler_pos = WorldScale.vec_to_px(SPOT)
	await _wait(1.5)
	var watcher := Watcher.new()
	watcher.watch = _watch
	world.add_child(watcher)
	for look in CastLook.Style.size():
		_worst = 0.0
		_frames = 0
		var label: String = _cast.trial.display_name()
		await _cast_once()
		await _wait(0.5)
		Input.action_press(&"interact")  # a set at nothing: the rod snaps back
		await _wait(0.05)
		Input.action_release(&"interact")
		await _wait(1.2)
		_check(_frames > 60, "look %s: watched %d frames" % [label, _frames])
		_check(_worst <= 1.5, "look %s: the line starts at the rod tip (%.1f px off at worst)" % [label, _worst])
		_cast.next_look_style()
	world.queue_free()
	await process_frame
	print("Rod tip tests passed." if _failures == 0 else "%d rod tip tests FAILED." % _failures)
	quit(1 if _failures > 0 else 0)


## Looks once everything else has had its turn, as the drawing does.
class Watcher extends Node:
	var watch: Callable

	func _process(_delta: float) -> void:
		watch.call_deferred()


func _watch() -> void:
	var angler: AnglerView = _stream._angler
	_worst = maxf(_worst, (angler.position + angler._tip).distance_to((_stream.rod_tip() as Vector2).floor()))
	_frames += 1


func _cast_once() -> void:
	Input.action_press(&"cast_back")
	await _wait(_cast.model.ideal_stroke_time())
	Input.action_press(&"cast_forward")
	await _wait(0.08)
	Input.action_release(&"cast_back")
	await _wait(_cast.model.ideal_stroke_time())
	Input.action_release(&"cast_forward")
	await _wait(_cast.model.tuning.flight_time + 0.1)


func _wait(seconds: float) -> void:
	var until: float = _cast._time + seconds
	while _cast._time < until:
		await process_frame


func _check(ok: bool, what: String) -> void:
	if ok:
		print("  ok    ", what)
	else:
		_failures += 1
		printerr("  FAIL  ", what)
