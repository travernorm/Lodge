extends SceneTree
## Walking the bank (Angler): with the stick pointing roughly down the river he
## follows the bank past every slant and notch, never stops dead, never gets wet,
## and doesn't flick between poses. Pushing straight at the water stops him at it.
## Walks the whole Upper Fall, both banks, in short lengths.
##   godot --headless --path . --script res://tests/bank_walk_test.gd

const DT := 1.0 / 60.0
const FRAMES := 180

var _failures := 0
var _river := SectionField.new()
var _world := Vector2.ZERO


func _initialize() -> void:
	var stretch: Stretch = load("res://data/stretches/fall_river_upper_fall.tres")
	_river.setup(stretch)
	_world = WorldScale.vec_to_px(stretch.size_m)
	for side: float in [1.0, -1.0]:
		for eight_way: bool in [false, true]:
			_test_down_the_bank(side, eight_way)
		_test_at_the_water(side)
	if _failures == 0:
		print("Bank walk tests passed.")
	else:
		printerr("%d bank walk test(s) FAILED." % _failures)
	quit(1 if _failures > 0 else 0)


## Holding straight down, or the nearest of 8 ways to downstream (a D-pad or keys).
func _test_down_the_bank(side: float, eight_way: bool) -> void:
	var longest_stop := 0
	var poses := 0
	var frames := 0
	var wet := 0
	for k0 in range(100, _river.centre.size() - 120, 40):
		var him := _on_the_bank(k0, side)
		var stopped := 0
		var pose := -1
		for i in FRAMES:
			var down := Vector2.DOWN
			if eight_way:
				var along := _river.centre_dir[_river.nearest_centre(WorldScale.vec_to_m(him.feet))]
				down = Vector2.from_angle(snappedf(along.angle(), PI / 4.0))
			var was := him.feet
			_step(him, down)
			frames += 1
			stopped = 0 if him.feet != was else stopped + 1
			longest_stop = maxi(longest_stop, stopped)
			wet += 0 if Footing.can_stand(_river, WorldScale.vec_to_m(him.feet)) else 1
			poses += 1 if pose != -1 and him.view.facing() != pose else 0
			pose = him.view.facing()
		him.free()
	var label := "%s bank, %s" % ["right" if side > 0.0 else "left", "8 ways" if eight_way else "straight down"]
	_check(longest_stop <= 2, "%s: he never stops dead (longest %d frames)" % [label, longest_stop])
	_check(poses * 60.0 / frames < 2.0, "%s: he doesn't flick between poses (%.1f a second)" % [label, poses * 60.0 / frames])
	_check(wet == 0, "%s: he stays dry (%d frames wet)" % [label, wet])


## Walking up to the water to cast doesn't carry him off along the bank.
func _test_at_the_water(side: float) -> void:
	var furthest := 0.0
	for k0 in range(100, _river.centre.size() - 120, 40):
		var him := _on_the_bank(k0, side)
		var start := him.feet
		var along := _river.centre_dir[k0]
		for i in FRAMES:
			_step(him, along.orthogonal() * -side)
		furthest = maxf(furthest, absf((him.feet - start).dot(along)))
		him.free()
	_check(furthest < 12.0, "%s bank: pushed straight at the water, he stops there (%.0f px along)" % ["right" if side > 0.0 else "left", furthest])


## The angler a metre back from the water, `side` of point `k` on the centreline.
func _on_the_bank(k: int, side: float) -> Angler:
	var out := _river.centre_dir[k].orthogonal() * side
	var p := _river.centre[k]
	while not Footing.can_stand(_river, p):
		p += out * 0.25
	var him := Angler.new()
	him.setup(_river, _world, true, WorldScale.vec_to_px(p + out))
	him.show_rod(him.feet, Vector2.ZERO, false)
	return him


func _step(him: Angler, stick: Vector2) -> void:
	him.step(DT, stick, true)
	him.show_rod(him.feet + Vector2(3, -35), Vector2.ZERO, false)


func _check(ok: bool, label: String) -> void:
	if ok:
		print("  ok    ", label)
	else:
		_failures += 1
		printerr("  FAIL  ", label)
