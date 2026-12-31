class_name CameraRig
extends Camera2D
## The camera on a stretch (step A2, split from stream_scene.gd): follows the
## angler, looking a little ahead toward the water, inside the world's edges.
## With line on the water it slides over just far enough to keep the fly, or a
## hooked fish, in clear view: a river that runs down the screen would carry
## them off the bottom or under the fly box.
## The stream scene owns it and calls follow() each frame. Pixels.

## How far ahead of the angler it looks, toward the water (px).
const LOOK_AHEAD := 40.0
## How close to the screen's edges (px) the end of the line may get before the
## camera slides: left and top, then right and bottom. The bottom clears the fly box,
## with a little over for the camera's smoothing, which trails a drifting fly.
const CLEAR_FROM := Vector2(20.0, 24.0)
const CLEAR_TO := Vector2(20.0, 66.0)
## The angler himself never gets closer to an edge than this (px).
const ANGLER_ROOM := 20.0

var _view := Vector2.ZERO


## `world` is the world's size and `view` the screen's (px).
func setup(world: Vector2, view: Vector2, feet: Vector2, facing: Vector2) -> void:
	_view = view
	limit_left = 0
	limit_top = 0
	limit_right = roundi(world.x)
	limit_bottom = roundi(world.y)
	position_smoothing_enabled = true
	position_smoothing_speed = 5.0
	follow(feet, facing)


## `line_end` is the fly or the hooked fish (px), INF with no line on the water.
func follow(feet: Vector2, facing: Vector2, line_end := Vector2.INF) -> void:
	position = feet + Vector2(0, -8) + facing * LOOK_AHEAD
	if line_end != Vector2.INF:
		var half := _view * 0.5
		var edge := Vector2(limit_right, limit_bottom)
		position = slide(position.clamp(half, (edge - half).max(half)), _view, feet, line_end)


## The screen centre nearest `centre` that shows `line_end` clear of the edges,
## as far as that keeps the angler at `feet` on screen (px).
static func slide(centre: Vector2, view: Vector2, feet: Vector2, line_end: Vector2) -> Vector2:
	var half := view * 0.5
	var to := centre.clamp(line_end - half + CLEAR_TO, line_end + half - CLEAR_FROM)
	var room := half - Vector2(ANGLER_ROOM, ANGLER_ROOM)
	return to.clamp(feet - room, feet + room)


## Top-left of what's on screen (px), for a view `view_size` px across.
func screen_origin(view_size: Vector2) -> Vector2:
	return (get_screen_center_position() - view_size * 0.5).round()
