extends SceneTree
## Walks the bottom of the Upper Fall late on a rainy evening and on into the
## Lower Fall: the bank grass runs on across chunk edges, and the light, the
## wet ground and the wind carry on through the fade. Same interface as
## tools/capture_screenshot.gd, so the nightly records it (docs/NIGHTLY.md):
##   godot --path . --script res://tools/demo_walk_down.gd -- out_prefix
## Writes <out_prefix>-bank.png, -before.png and -after.png at 3x.

## Where the walk starts, as a share of the way down the section.
const START := 0.9
## How far through its slot the light is at the start.
const LATE := 0.9

var _prefix := "user://walk_down"
var _world: Node
var _stream: Node
var _cast: Node


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() > 0:
		_prefix = args[0]
	_world = (load("res://scenes/world.tscn") as PackedScene).instantiate()
	root.add_child(_world)
	_run.call_deferred()


func _run() -> void:
	await process_frame
	_bind()
	var day := Conditions.new()
	day.season = Calendar.Season.SPRING
	day.slot = Calendar.Slot.AFTERNOON
	day.weather = Calendar.Weather.RAIN
	day.intensity = 0.5
	_stream.fishing().stock(day, 7)
	var weather: WeatherView = _stream.get_node(^"Weather/WeatherView")
	weather.settle()
	weather.sky.day_time = float(day.slot) + LATE
	weather.sky.wetness = 1.0
	var river: RiverField = _stream.river
	var at := int(river.centre.size() * START)
	var side := river.centre_dir[at].orthogonal() * (river.stretch.half_width + 3.0)
	_stream.angler_pos = WorldScale.vec_to_px(river.centre[at] + side)
	await _wait(1.5)
	await _save("bank")
	await _walk_toward(river.centre[at + 20] + side, 3.0)

	# The last steps into the exit, and out of the other side of the fade.
	var link: SectionLink = _world.world.links_from(_stream.stretch)[0]
	_stream.angler_pos = WorldScale.vec_to_px(link.exit.get_center() - Vector2(0, link.exit.size.y * 0.5 + 4.0))
	_stream.camera.reset_smoothing()
	await _wait(1.0)
	await _save("before")
	var left := _stream
	Input.action_press(&"move_down")
	var until := Time.get_ticks_msec() + 15000
	while (_world.section == left or _world.get(&"_swapping")) and Time.get_ticks_msec() < until:
		await process_frame
	Input.action_release(&"move_down")
	_bind()
	await _wait(0.8)
	await _save("after")
	await _wait(1.5)
	quit(0)


func _bind() -> void:
	_stream = _world.section
	_cast = _stream.get_node(^"Cast")


## Holds the stick toward `to` (m) for `seconds`.
func _walk_toward(to: Vector2, seconds: float) -> void:
	var dir: Vector2 = (to - WorldScale.vec_to_m(_stream.angler_pos)).normalized()
	for pair in [[&"move_left", &"move_right", dir.x], [&"move_up", &"move_down", dir.y]]:
		if pair[2] != 0.0:
			Input.action_press(pair[0] if pair[2] < 0.0 else pair[1], absf(pair[2]))
	await _wait(seconds)
	for a in [&"move_left", &"move_right", &"move_up", &"move_down"]:
		Input.action_release(a)


func _wait(seconds: float) -> void:
	var until: float = _cast._time + seconds
	while _cast._time < until:
		await process_frame


func _save(label: String) -> void:
	await RenderingServer.frame_post_draw
	var img := root.get_texture().get_image()
	img.resize(img.get_width() * 3, img.get_height() * 3, Image.INTERPOLATE_NEAREST)
	var path := "%s-%s.png" % [_prefix, label]
	img.save_png(path)
	print("Saved ", path)
