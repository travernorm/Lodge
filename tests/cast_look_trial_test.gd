extends SceneTree
## The cast look on trial (CastLookTrial): C starts as the game's look with a
## line lag; practice steps through C's lags, then the other versions, and back.
## The lag holds the line back at the start of a stroke but it still straightens
## on the beat, so the timing the rules score never moves.
##   godot --headless --path . --script res://tests/cast_look_trial_test.gd

var _failures := 0
var _look: CastLook = preload("res://data/cast_looks/default.tres")


func _initialize() -> void:
	_test_default()
	_test_stepping()
	_test_unroll()
	if _failures == 0:
		print("Cast look trial tests passed.")
		quit(0)
	else:
		printerr("%d cast look trial test(s) failed." % _failures)
		quit(1)


func _test_default() -> void:
	var t := CastLookTrial.new(_look)
	_check(t.style == CastLook.Style.BODY, "the game starts on C, the whole body")
	_check(t.line_lag() > 0.0, "C starts with a line lag (%.2f s)" % t.line_lag())
	_check(t.display_name().contains("ms"), "the lag is named on screen (%s)" % t.display_name())


func _test_stepping() -> void:
	var t := CastLookTrial.new(_look)
	var start := t.display_name()
	var names := {}
	var steps := 0
	while steps < 20:
		names[t.display_name()] = t.line_lag()
		t.next()
		steps += 1
		if t.display_name() == start:
			break
	var want := CastLook.Style.size() - 1 + _look.line_lags_s.size()
	_check(steps == want, "Square / M comes back round after %d trials (took %d)" % [want, steps])
	_check(names.size() == want, "every trial has its own name")
	t.style = CastLook.Style.SWEEP
	_check(t.line_lag() == 0.0, "only C lags the line")


func _test_unroll() -> void:
	var t := CastLookTrial.new(_look)
	var ideal := 0.5
	var lag := t.line_lag()
	_check(t.line_unroll(lag / ideal * 0.9, ideal) == 0.0, "within the lag the line hasn't moved")
	_check(is_equal_approx(t.line_unroll(1.0, ideal), 1.0), "the line still straightens on the beat")
	_check(t.line_unroll(1.3, ideal) == 1.3, "held late, the line drops as before")
	var steady := true
	var prev := -1.0
	for i in 21:
		var u := t.line_unroll(i / 20.0, ideal)
		steady = steady and u >= prev
		prev = u
	_check(steady, "the line only ever unrolls forward through a stroke")
	t.style = CastLook.Style.SWEEP
	_check(t.line_unroll(0.4, ideal) == 0.4, "without a lag the line follows the stroke as before")
	t.style = CastLook.Style.BODY
	_check(t.line_unroll(0.5, 0.1) < 1.0 and t.line_unroll(1.0, 0.1) == 1.0, "a very short stroke still straightens on the beat")


func _check(ok: bool, what: String) -> void:
	if not ok:
		_failures += 1
		printerr("FAIL: " + what)
