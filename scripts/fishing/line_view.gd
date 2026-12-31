class_name LineView
extends Node2D
## How the fly line is drawn (architecture step A): the curved line, the wake
## a dragging fly cuts, and the line's colour under tension in a fight. A view
## helper: each function draws onto the canvas item it is given, in world
## pixels, so the fishing controller keeps one _draw(). Never instanced.

const COL_LINE := Color("d8cfa6")
const COL_LINE_TIGHT := Color("f2a65a")
const COL_LINE_DANGER := Color("e8553a")
const COL_WAKE := Color(1, 1, 1, 0.6)
## Drag above this shows a wake.
const WAKE_FROM := 0.3


## A line from a through b to c (b is where the curve bends, not a control point).
static func curve(ci: CanvasItem, a: Vector2, b: Vector2, c: Vector2, color := COL_LINE) -> void:
	var control := 2.0 * b - (a + c) * 0.5
	var points := PackedVector2Array()
	for i in 15:
		var t := float(i) / 14.0
		var p := a.lerp(control, t).lerp(control.lerp(c, t), t)
		points.append(p.floor() + Vector2(0.5, 0.5))
	ci.draw_polyline(points, color, 1.0)


## The V of wake behind a fly (px) that drags, stronger as `drag` grows. It
## trails away from `pull`, the way the line is dragging the fly, clear of the
## fly's own picture.
static func wake(ci: CanvasItem, fly: Vector2, drag: float, pull: Vector2) -> void:
	var arms := wake_arms(pull)
	if drag <= WAKE_FROM or arms.is_empty():
		return
	var at := fly.floor() + Vector2(0.5, 0.5)
	var col := Color(COL_WAKE, minf(1.0, drag) * COL_WAKE.a)
	ci.draw_line(at + arms[0], at + arms[1], col, 1.0)
	ci.draw_line(at + arms[2], at + arms[3], col, 1.0)


## The wake's two arms as [near, far, near, far] (px from the fly), in 45-degree
## steps to keep the pixels crisp. Empty with no pull.
static func wake_arms(pull: Vector2) -> PackedVector2Array:
	if pull.length() < 0.01:
		return PackedVector2Array()
	var back := Vector2.from_angle(snappedf((-pull).angle(), PI / 4.0))
	var side := back.orthogonal()
	var near := back * FlyView.WATER_PX * 0.3
	var far := back * FlyView.WATER_PX * 0.8
	return PackedVector2Array([(near + side * 3.0).round(), (far + side * 5.0).round(),
		(near - side * 3.0).round(), (far - side * 5.0).round()])


## The line to a hooked fish: it sags while the tension is low, by no more than
## its length allows.
static func fighting(ci: CanvasItem, tip: Vector2, fish: Vector2, tension: float) -> void:
	var sag := (1.0 - tension) * minf(10.0, tip.distance_to(fish) * 0.2)
	curve(ci, tip, (tip + fish) * 0.5 + Vector2(0, sag), fish, tension_colour(tension))


## The line's colour in a fight: it warms as the tension nears breaking.
static func tension_colour(tension: float) -> Color:
	if tension > 0.85:
		return COL_LINE_DANGER
	return COL_LINE_TIGHT if tension > 0.6 else COL_LINE
