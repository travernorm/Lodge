extends SceneTree
## Headless tests for the camera on a stretch (CameraRig): it follows the angler,
## and slides only as far as it must to keep the fly or a hooked fish clear of
## the screen's edges and the fly box. Then a mended drift and a fight in the
## Upper Fall, which runs down the screen, with the fly in view throughout.
##   godot --headless --fixed-fps 60 --path . --script res://tests/camera_test.gd

const VIEW := Vector2(320, 200)
## Feet (m) on the right-hand bank below the footbridge.
const FAR_BANK := Vector2(103.7, 19.0)

var _failures := 0
var _world: Node
var _stream: Node
var _cast: Node
var _fishing: Node


func _initialize() -> void:
	_test_slide()
	_run.call_deferred()


func _test_slide() -> void:
	var feet := Vector2(500, 500)
	var centre := feet + Vector2(-CameraRig.LOOK_AHEAD, -8)
	_check(CameraRig.slide(centre, VIEW, feet, centre) == centre, "slide: a fly in the middle doesn't move the camera")
	_check(CameraRig.slide(centre, VIEW, feet, centre + Vector2(-60, 25)) == centre, "slide: nor does one a short drift away")
	for away: Vector2 in [Vector2(0, 95), Vector2(-150, 0), Vector2(0, -110), Vector2(-150, 90)]:
		var fly := centre + away
		var on_screen := fly - (CameraRig.slide(centre, VIEW, feet, fly) - VIEW * 0.5)
		_check(Rect2(CameraRig.CLEAR_FROM, VIEW - CameraRig.CLEAR_FROM - CameraRig.CLEAR_TO).grow(0.01).has_point(on_screen),
			"slide: a fly %s px off centre comes into the clear, at %s" % [away, on_screen])
	var far := CameraRig.slide(centre, VIEW, feet, feet + Vector2(0, 400))
	var him := feet - (far - VIEW * 0.5)
	_check(him.y >= CameraRig.ANGLER_ROOM - 0.01, "slide: however far the fly goes, he stays on screen (feet at %s)" % him)


func _run() -> void:
	_world = (load("res://scenes/world.tscn") as PackedScene).instantiate()
	root.add_child(_world)
	await process_frame
	_stream = _world.section
	_cast = _stream.get_node(^"Cast")
	_fishing = _stream.fishing()
	_fishing.stock(null, 7)
	_fishing.fish.clear()
	_stream.angler_pos = WorldScale.vec_to_px(FAR_BANK)
	await _wait(2.0)
	var before: Vector2 = _stream.screen_origin()

	await _cast_once()
	_check(_fishing.phase == _fishing.Phase.DRIFT, "drift: the fly is on the water")
	var worst := VIEW
	var furthest := 0.0
	var until: float = _cast._time + 7.0
	while _cast._time < until and _fishing.phase == _fishing.Phase.DRIFT:
		if _fishing.drift.bow() > 1.2:
			_fishing.drift.mend()
		await process_frame
		worst = worst.min(_room(_fishing.line_target()))
		furthest = maxf(furthest, _fishing.line_target().y - _stream.angler_pos.y)
	_check(furthest > 60.0, "drift: mended, the fly goes a long way down the river (%.0f px)" % furthest)
	_check(worst.x > 8.0 and worst.y > 50.0, "drift: and is never lost off screen or under the fly box (least room %s)" % worst)

	var trout := Fish.new(load("res://data/fish/redband.tres") as FishSpecies, _fishing._rng)
	trout.planned = true
	trout.length_in = 12.0
	trout.pos = _fishing.drift.fly
	trout.state = Fish.State.HOOKED
	_fishing._start_fight(trout)
	worst = VIEW
	until = _cast._time + 5.0
	while _cast._time < until and _fishing.phase == _fishing.Phase.FIGHT:
		_stick(Vector2(0, -0.35).rotated(_stream.facing_angle()))
		await process_frame
		worst = worst.min(_room(_fishing.line_target()))
	_stick(Vector2.ZERO)
	_check(worst.x > 0.0 and worst.y > 40.0, "fight: a hooked fish stays in view (least room %s)" % worst)
	if _fishing.phase == _fishing.Phase.FIGHT:
		_fishing._end_fight("", 1.0)
	_cast.reel_in_line("")
	await _wait(2.5)
	_check(_stream.screen_origin().distance_to(before) <= 1.5, "after: with the line in, the camera goes back to him")

	_world.queue_free()
	await process_frame
	if _failures == 0:
		print("Camera tests passed.")
		quit(0)
	else:
		printerr("%d camera test(s) failed." % _failures)
		quit(1)


## How far `p` (world px) is from the nearest side, and from the bottom edge.
func _room(p: Vector2) -> Vector2:
	var at: Vector2 = p - _stream.screen_origin()
	return Vector2(minf(at.x, VIEW.x - at.x), minf(at.y + 40.0, VIEW.y - at.y))


func _cast_once() -> void:
	Input.action_press(&"cast_back")
	await _wait(_cast.model.ideal_stroke_time())
	Input.action_press(&"cast_forward")
	await _wait(0.08)
	Input.action_release(&"cast_back")
	await _wait(_cast.model.ideal_stroke_time())
	Input.action_release(&"cast_forward")
	await _wait(_cast.model.tuning.flight_time + 0.2)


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
