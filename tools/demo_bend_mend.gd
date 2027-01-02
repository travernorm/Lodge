extends "res://tools/demo_upper_fall.gd"
## A drift round the Lower Fall's big bend, mended as the line bows: each mend
## flips the line back upstream as the river runs there, and the fly rides on.
## Then a trout, whose card stays up to read until he walks off. Same interface
## as tools/capture_screenshot.gd, so the nightly records it (docs/NIGHTLY.md):
##   godot --path . --script res://tools/demo_bend_mend.gd -- out_prefix
## Writes <out_prefix>-landed.png, -bowed.png, -mended.png and -card.png at 3x.

const INSIDE_BEND := 110  # the centreline point he fishes across from


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() > 0:
		_prefix = args[0]
	_stream = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(_stream)
	_run.call_deferred()


func _run() -> void:
	await process_frame
	_cast = _stream.get_node(^"Cast")
	_fishing = _stream.fishing()
	var day := Conditions.new()
	day.season = Calendar.Season.SUMMER
	day.slot = Calendar.Slot.NOON
	day.weather = Calendar.Weather.SUNNY
	_fishing.stock(day, 7)
	_fishing.fish.clear()
	var river: RiverField = _stream.river
	_stream.angler_pos = WorldScale.vec_to_px(_bank_by(river, INSIDE_BEND))
	await _wait(1.5)
	Input.action_press(&"move_left")
	await _cast_once()
	Input.action_release(&"move_left")
	await _save("landed")
	var until: float = _cast._time + 7.0
	var mends := 0
	while _cast._time < until and _fishing.phase == _fishing.Phase.DRIFT:
		if _fishing.drift.bow() > 1.4:
			mends += 1
			if mends == 2:
				await _save("bowed")
			await _press(&"mend")
			await _wait(0.1)
			if mends == 2:
				await _save("mended")
		await process_frame

	_press(&"back")
	await _wait(0.6)
	var trout := Fish.new(Catalog.shared().fish[0], _fishing._rng)
	trout.planned = true
	trout.length_in = 12.5
	await _cast_once()
	trout.lie = _fishing.drift.fly
	trout.pos = trout.lie
	_fishing.fish.append(trout)
	trout.roll(1.0, Vector2(0.4, 0.5))
	while trout.state != Fish.State.TAKEN:
		await process_frame
	await _wait(trout.species.set_min + 0.05)
	_press(&"interact")
	await _wait(0.05)
	while _fishing.phase == _fishing.Phase.FIGHT:
		var fm: FightModel = _fishing.fight
		var want := Vector2(-fm.run_dir * 0.6, -0.1) if fm.running else Vector2(0, -0.9)
		_stick(want.rotated(_stream.facing_angle()))
		await process_frame
	_stick(Vector2.ZERO)
	await _wait(6.0)
	await _save("card")
	Input.action_press(&"move_up")
	await _wait(1.0)
	Input.action_release(&"move_up")
	quit(0)


## Somewhere to stand on the near side of the river from centreline point `k` (m).
func _bank_by(river: RiverField, k: int) -> Vector2:
	var out := river.centre_dir[k].orthogonal()
	var p := river.centre[k] + out * 4.0
	while not Footing.can_stand(river, p):
		p += out * 0.25
	return p + out * 0.5
