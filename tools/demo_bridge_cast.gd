extends "res://tools/demo_upper_fall.gd"
## Two casts by the footbridge, then a walk. From above the bridge the fly drifts
## under the deck and a fish takes it on the far side. From below, the fly comes
## down on the aim marker. Then he walks off on a diagonal with the stick part way
## over, holding still on screen. Same interface as tools/capture_screenshot.gd,
## so the nightly records it (docs/NIGHTLY.md):
##   godot --path . --script res://tools/demo_bridge_cast.gd -- out_prefix
## Writes <out_prefix>-aim.png, -landed.png, -under.png, -fight.png and -walk.png at 3x.

const ABOVE := Vector2(82.0, 8.0)
const BELOW := Vector2(103.7, 19.0)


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
	_stream.angler_pos = WorldScale.vec_to_px(BELOW)
	await _wait(1.5)
	await _aimed_cast("aim")
	await _save("landed")
	await _wait(1.0)
	_press(&"back")
	await _wait(0.5)

	_stream.angler_pos = WorldScale.vec_to_px(ABOVE)
	await _wait(1.5)
	await _aimed_cast("")
	while _fishing.phase == _fishing.Phase.DRIFT and not _stream.under_deck(WorldScale.vec_to_px(_fishing.drift.fly)):
		await process_frame
	await _wait(0.15)
	await _save("under")
	while _fishing.phase == _fishing.Phase.DRIFT and _stream.under_deck(WorldScale.vec_to_px(_fishing.drift.fly)):
		await process_frame
	var trout: Fish = _fishing.fish[0]
	trout.lie = _fishing.drift.fly
	trout.pos = trout.lie
	trout.roll(1.0, Vector2(0.3, 0.4))
	while trout.state != Fish.State.TAKEN and _fishing.phase == _fishing.Phase.DRIFT:
		await process_frame
	await _wait(trout.species.set_min + 0.05)
	_press(&"interact")
	var t0: float = _cast._time
	var saved := false
	while (_fishing.phase == _fishing.Phase.FIGHT or _cast._time - t0 < 0.3) and _cast._time - t0 < 12.0:
		if _fishing.phase == _fishing.Phase.FIGHT:
			var fm: FightModel = _fishing.fight
			var want := Vector2(-fm.run_dir * 0.6, -0.1) if fm.running else Vector2(0, -0.9)
			_stick(want.rotated(_stream.facing_angle()))
		if not saved and _cast._time - t0 > 1.5:
			saved = true
			await _save("fight")
		await process_frame
	_stick(Vector2.ZERO)
	await _wait(3.8)  # the catch card

	Input.action_press(&"move_left", 0.35)
	Input.action_press(&"move_down", 0.6)
	await _wait(1.5)
	await _save("walk")
	await _wait(1.5)
	Input.action_release(&"move_left")
	Input.action_release(&"move_down")
	await _wait(0.5)
	quit(0)


## A clean Middle cast, one false cast; saves a still of the last forward stroke
## with the marker showing when `label` names one.
func _aimed_cast(label: String) -> void:
	Input.action_press(&"cast_back")
	await _wait(_cast.model.ideal_stroke_time())
	for i in 2:
		Input.action_press(&"cast_forward")
		await _wait(0.08)
		Input.action_release(&"cast_back")
		await _wait(_cast.model.ideal_stroke_time())
		if i == 1:
			break
		Input.action_press(&"cast_back")
		await _wait(0.08)
		Input.action_release(&"cast_forward")
		await _wait(_cast.model.ideal_stroke_time())
	if label != "":
		await _save(label)
	Input.action_release(&"cast_forward")
	await _wait(_cast.model.tuning.flight_time + 0.05)
