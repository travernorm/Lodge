extends SceneTree
## Headless play of mends where the current turns. Round a bend, a mend flips the
## line back upstream as the river runs there now, not where the fly landed. With
## the fly in the backwater behind a boulder, it goes against the main current
## that is bowing the line, not the backwater.
##   godot --headless --fixed-fps 60 --path . --script res://tests/bend_mend_test.gd

const TURNED := 0.9  # radians the current has to turn for this to count as a bend
const BOWED := 1.5  # m the line has bowed downstream when he mends

var _failures := 0
var _stream: Node
var _cast: Node
var _fishing: Node


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	_stream = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(_stream)
	await process_frame
	_cast = _stream.get_node(^"Cast")
	_fishing = _stream.get_node(^"Fishing")
	_fishing.fish.clear()
	var river: RiverField = _stream.river
	var mended := 0
	for k in range(10, river.centre.size() - 40, 6):
		if absf(river.centre_dir[k].angle_to(river.centre_dir[k + 20])) < TURNED:
			continue
		if not await _drift_round(river, k):
			continue
		mended += 1
		await _mend_bowed(river.downstream_at(_fishing.drift.fly), "bend (from point %d)" % k)
	_check(mended >= 2, "bend: the Lower Fall has bends to try (%d)" % mended)

	var pockets := 0
	for f in river.features:
		if f is Boulder and await _drop_behind(river, f):
			pockets += 1
			await _mend_bowed(_course(river, _fishing.drift.fly), "boulder at %s" % f.centre)
	_check(pockets >= 2, "boulder: the Lower Fall has backwaters to try (%d)" % pockets)

	_stream.queue_free()
	await process_frame
	if _failures == 0:
		print("Bend mend tests passed.")
		quit(0)
	else:
		printerr("%d bend mend test(s) failed." % _failures)
		quit(1)


## Mends with the line bowed `BOWED` m along `down`, then reels in.
func _mend_bowed(down: Vector2, where: String) -> void:
	var drift: DriftModel = _fishing.drift
	drift.belly = (drift.tip + drift.fly) * 0.5 + down * BOWED
	var before := drift.belly
	Input.action_press(&"mend")
	await process_frame
	await process_frame
	Input.action_release(&"mend")
	_check(not drift.over_mended, "%s: a mend at the right time isn't too soon" % where)
	var moved := (drift.belly - before).dot(down)
	_check(moved < -2.2, "%s: and it flips the line upstream (%.1f m)" % [where, moved])
	_cast.reel_in_line("")
	await process_frame
	await process_frame


## The way the river as a whole runs at `p` (m), whatever the local current does.
func _course(river: RiverField, p: Vector2) -> Vector2:
	return river.centre_dir[river.nearest_centre(p)]


## Lands a fly in the backwater behind a boulder, from the nearer bank. False if
## the boulder has none, or the line wouldn't lie in the main current.
func _drop_behind(river: RiverField, rock: Boulder) -> bool:
	var down := _course(river, rock.centre)
	var fly := rock.centre
	while fly.distance_to(rock.centre) < rock.radius * 4.0:
		fly += down * 0.1
		if river.is_water(fly) and river.flow_at(fly).dot(down) < -0.05:
			break
	if not river.is_water(fly) or river.flow_at(fly).dot(down) >= -0.05:
		return false
	var k := river.nearest_centre(rock.centre)
	var out := river.centre_dir[k].orthogonal()
	if out.dot(rock.centre - river.centre[k]) < 0.0:
		out = -out
	_stream.angler_pos = WorldScale.vec_to_px(river.centre[k] + out * 9.0)
	_cast.fly_pos = WorldScale.vec_to_px(fly)
	_cast.model.state = CastModel.State.LANDED
	_fishing._on_landed("Fair", 1.0)
	var middle: Vector2 = (_fishing.drift.tip + fly) * 0.5 + down * BOWED
	if river.flow_at(middle).dot(down) > 0.5:
		return true
	_cast.reel_in_line("")
	await process_frame
	await process_frame
	return false


## Lands a fly in mid river at centreline point `k` and lets it ride until the
## current has turned. False if it stopped or dragged before then.
func _drift_round(river: RiverField, k: int) -> bool:
	_stream.angler_pos = WorldScale.vec_to_px(river.centre[k + 10] + river.centre_dir[k + 10].orthogonal() * 9.0)
	_cast.fly_pos = WorldScale.vec_to_px(river.centre[k])
	_cast.model.state = CastModel.State.LANDED
	_fishing._on_landed("Fair", 1.0)
	var start := river.downstream_at(river.centre[k])
	var until: float = _cast._time + 4.0
	while _cast._time < until:
		if _fishing.phase != _fishing.Phase.DRIFT or not river.is_water(_fishing.drift.fly):
			break
		if absf(start.angle_to(river.downstream_at(_fishing.drift.fly))) >= TURNED:
			return true
		await process_frame
	_cast.reel_in_line("")
	await process_frame
	await process_frame
	return false


func _check(ok: bool, label: String) -> void:
	if ok:
		print("  ok    ", label)
	else:
		printerr("  FAIL  ", label)
		_failures += 1
