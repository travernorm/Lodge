extends "res://tools/demo_upper_fall.gd"
## What a newcomer's fumbles look like now: R1 / E pressed first, L1 / Q let go
## too soon, then a good cast whose line comes down straight. Same interface as
## tools/capture_screenshot.gd, so the nightly records it (docs/NIGHTLY.md):
##   godot --path . --script res://tools/demo_cast_hints.gd -- out_prefix
## Writes <out_prefix>-forward-first.png, -too-soon.png and -straight.png at 3x.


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
	await _wait(2.0)
	await _hold(&"cast_forward", 0.4)
	await _save("forward-first")
	await _wait(2.0)
	await _hold(&"cast_back", 0.2)
	await _wait(0.3)
	await _save("too-soon")
	await _wait(2.0)
	await _cast_once()
	await _save("straight")
	await _wait(2.0)
	quit(0)


func _hold(action: StringName, seconds: float) -> void:
	Input.action_press(action)
	await _wait(seconds)
	Input.action_release(action)
