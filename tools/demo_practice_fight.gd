extends "res://tools/demo_upper_fall.gd"
## Presses practice mode with a fish on: the tension bar stays clear, and the
## practice panel comes up once the fish is in. Same interface as
## tools/capture_screenshot.gd, so the nightly records it (docs/NIGHTLY.md):
##   godot --path . --script res://tools/demo_practice_fight.gd -- out_prefix
## Writes <out_prefix>-mid-fight.png and -fish-in.png at 3x.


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
	await _wait(1.2)
	await _cast_once()
	var trout: Fish = _fishing.fish[0]
	trout.lie = _fishing.drift.fly
	trout.pos = trout.lie
	trout.roll(1.0, Vector2(0.2, 0.3))
	while trout.state != Fish.State.TAKEN:
		await process_frame
	await _wait(trout.species.set_min + 0.05)
	_press(&"interact")
	await _wait(0.4)
	_press(&"practice_mode")
	var t0: float = _cast._time
	var saved := false
	while _fishing.phase == _fishing.Phase.FIGHT and _cast._time - t0 < 16.0:
		var fm: FightModel = _fishing.fight
		var want := Vector2(-fm.run_dir * 0.6, -0.1) if fm.running else Vector2(0, -0.9)
		_stick(want.rotated(_stream.facing_angle()))
		if not saved and _cast._time - t0 > 1.0:
			saved = true
			await _save("mid-fight")
		await process_frame
	_stick(Vector2.ZERO)
	await _wait(4.0)
	await _save("fish-in")
	quit(0)
