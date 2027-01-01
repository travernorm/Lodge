class_name CameraRig
extends Camera2D
## The camera on a stretch (step A2, split from stream_scene.gd): follows the
## angler, looking a little ahead toward the water, inside the world's edges.
## With line on the water it slides over just far enough to keep the fly, or a
## hooked fish, in clear view: a river that runs down the screen would carry
## them off the bottom or under the fly box.
## It does its own easing and always sits on a whole pixel, so what it shows is
## known the moment follow() returns, and still_at() can hold the walking angler
## still on screen.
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
## How quickly it catches up (per second).
const EASE := 5.0

var _view := Vector2.ZERO
var _target := Vector2.ZERO
var _eased := Vector2.ZERO
## The screen's centre before rounding to a pixel, inside the world's edges.
var _centre := Vector2.ZERO


## `world` is the world's size and `view` the screen's (px).
func setup(world: Vector2, view: Vector2, feet: Vector2, facing: Vector2) -> void:
	_view = view
	limit_left = 0
	limit_top = 0
	limit_right = roundi(world.x)
	limit_bottom = roundi(world.y)
	follow(0.0, feet, facing)
	settle()


## One frame (`delta` s). `line_end` is the fly or the hooked fish (px), INF with
## no line on the water.
func follow(delta: float, feet: Vector2, facing: Vector2, line_end := Vector2.INF) -> void:
	_target = feet + Vector2(0, -8) + facing * LOOK_AHEAD
	if line_end != Vector2.INF:
		_target = slide(_inside(_target), _view, feet, line_end)
	_move_to(_eased.lerp(_target, minf(1.0, EASE * delta)))


## Jumps to where it was heading.
func settle() -> void:
	_move_to(_target)


func _move_to(eased: Vector2) -> void:
	_eased = eased
	_centre = _inside(eased)
	position = _centre.round()
	if is_inside_tree():
		force_update_scroll()  # now, so the clouds' shadows and splashes don't trail a frame behind


## `centre` kept where the view stays inside the world.
func _inside(centre: Vector2) -> Vector2:
	var half := _view * 0.5
	return centre.clamp(half, (Vector2(limit_right, limit_bottom) - half).max(half))


## The whole pixel (world px) to draw something the camera is following, now at
## `p`, so it stays put on screen. Rounding it and the camera separately would
## shake it by a pixel as the two take turns to step.
func still_at(p: Vector2) -> Vector2:
	return (p - _centre).round() + position


## The screen centre nearest `centre` that shows `line_end` clear of the edges,
## as far as that keeps the angler at `feet` on screen (px).
static func slide(centre: Vector2, view: Vector2, feet: Vector2, line_end: Vector2) -> Vector2:
	var half := view * 0.5
	var to := centre.clamp(line_end - half + CLEAR_TO, line_end + half - CLEAR_FROM)
	var room := half - Vector2(ANGLER_ROOM, ANGLER_ROOM)
	return to.clamp(feet - room, feet + room)


## Top-left of what's on screen (px), for a view `view_size` px across.
func screen_origin(view_size: Vector2) -> Vector2:
	return (position - view_size * 0.5).round()
