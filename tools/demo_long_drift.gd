extends "res://tools/demo_upper_fall.gd"
## A long drift down the Upper Fall, mended with quick stick loops over the top:
## the fly stays on the water, the camera slides to keep it in view, and once it
## drags the wake trails behind it. Same interface as tools/capture_screenshot.gd,
## so the nightly records it (docs/NIGHTLY.md):
##   godot --path . --script res://tools/demo_long_drift.gd -- out_prefix
## Writes <out_prefix>-landed.png, -mended.png, -far.png and -drag.png at 3x.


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
	_fishing.fish.clear()
	_stream.angler_pos = WorldScale.vec_to_px(FAR_BANK)
	await _wait(1.5)
	await _cast_once()
	await _save("landed")
	var until: float = _cast._time + 7.0
	var mends := 0
	while _cast._time < until and _fishing.phase == _fishing.Phase.DRIFT:
		if _fishing.drift.bow() > 1.2:
			await _loop()
			mends += 1
			if mends == 1:
				await _save("mended")
		await process_frame
	await _save("far")
	await _wait(2.5)  # left alone, it drags
	await _save("drag")
	_press(&"back")
	await _wait(1.5)
	quit(0)


## Half a circle over the top of the right stick in a third of a second.
func _loop() -> void:
	var steps := 10
	var began: float = _cast._time
	for i in steps + 1:
		_stick(Vector2.LEFT.rotated(PI * i / steps))
		await _wait(began + 0.33 * (i + 1) / steps - _cast._time)
	_stick(Vector2.ZERO)
	await process_frame
