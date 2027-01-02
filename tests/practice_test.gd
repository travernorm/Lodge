extends SceneTree
## Headless tests for casting practice's targets: each one is a cast the rod on
## can make. Dad's 4-weight stops at Middle, so it is never asked for a Long;
## a longer rod is, and changing back to Dad's mid-turn drops the Long.
##   godot --headless --path . --script res://tests/practice_test.gd

var _failures := 0
var _main: Node
var _practice: Node
var _fishing: Node


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	_main = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(_main)
	await process_frame
	_practice = _main.get_node(^"Practice")
	_fishing = _main.get_node(^"Fishing")
	var reach := CastRules.MIDDLE_MAX
	_check(_fishing.tackle.rod().max_line_m <= reach, "the starting rod can't reach Long")
	_practice.set_active(true)
	_check(_targets(6) == ["Short", "Middle", "Short", "Middle", "Short", "Middle"], "it is asked for Short and Middle in turn")
	var turns := 0
	while _fishing.tackle.rod().max_line_m <= reach and turns < 10:
		await _press(&"change_rod")
		turns += 1
	_check(_fishing.tackle.rod().max_line_m > reach, "a longer rod goes on (%s)" % _fishing.tackle.rod().display_name)
	_check(_targets(3) == ["Short", "Middle", "Long"], "and is asked for all three")
	_practice.target_index = 2
	turns = 0
	while _fishing.tackle.rod().max_line_m > reach and turns < 10:
		await _press(&"change_rod")
		turns += 1
	await process_frame
	_check(_practice.TARGETS[_practice.target_index] == "Short", "back on the short rod, a waiting Long becomes a Short")
	var title := "strokes  falses 12  line 16.5 m"
	var wide := ThemeDB.fallback_font.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, 8).x
	_check(_practice.log_width(title) >= wide and _practice.log_width("") >= 104.0, "the stroke log has room for its title and its bars")
	_main.queue_free()
	await process_frame
	if _failures == 0:
		print("Practice tests passed.")
		quit(0)
	else:
		printerr("%d practice test(s) failed." % _failures)
		quit(1)


## The next `n` targets, landing a cast at each.
func _targets(n: int) -> Array:
	var out := []
	for i in n:
		out.append(_practice.TARGETS[_practice.target_index])
		_main.get_node(^"Cast").model.landed.emit("Fair", 0.8)
	return out


func _press(action: StringName) -> void:
	Input.action_press(action)
	await process_frame
	Input.action_release(action)
	await process_frame


func _check(ok: bool, what: String) -> void:
	if ok:
		print("  ok   ", what)
	else:
		_failures += 1
		printerr("  FAIL ", what)
