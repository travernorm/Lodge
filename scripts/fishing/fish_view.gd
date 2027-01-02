class_name FishView
extends Node2D
## How a trout shows at the surface (architecture step A): the fish with the
## fly in its mouth, the hooked fish in a fight, and rise rings. A view helper
## like LineView: each function draws onto the canvas item it is given, in
## world pixels, so the fishing controller keeps one _draw(). Never instanced.

const RING_SECONDS := 0.9
const COL_RING := Color(1, 1, 1, 0.85)


## A trout holding at the surface at `at` (px), facing into the current `flow`
## (any unit): it's drawn head left, so its tail trails downstream. Turned in
## 45-degree steps to keep the pixels crisp.
static func holding(ci: CanvasItem, at: Vector2, flow: Vector2, color: Color) -> void:
	ci.draw_set_transform(at.floor(), 0.0 if flow.length() < 0.01 else _crisp(flow.angle()))
	ci.draw_rect(Rect2(Vector2(-3, 0), Vector2(6, 2)), color)
	ci.draw_rect(Rect2(Vector2(3, 0), Vector2(2, 1)), color)
	ci.draw_rect(Rect2(Vector2(4, 1), Vector2(1, 1)), color)
	ci.draw_set_transform(Vector2.ZERO)


## The hooked trout at `at` (px), its head the way it swims: `heading`, an
## angle on screen.
static func hooked(ci: CanvasItem, at: Vector2, heading: float, color: Color) -> void:
	ci.draw_set_transform(at.floor(), _crisp(heading))
	ci.draw_rect(Rect2(Vector2(-3, -1), Vector2(6, 3)), color)
	ci.draw_rect(Rect2(Vector2(-5, -1), Vector2(2, 3)), color)
	ci.draw_set_transform(Vector2.ZERO)


## Rise rings: x, y = where (px), z = when each started (s). Returns the ones
## still spreading at `now`.
static func rings(ci: CanvasItem, all: Array[Vector3], now: float) -> Array[Vector3]:
	var alive: Array[Vector3] = []
	for r in all:
		var age := now - r.z
		if age > RING_SECONDS:
			continue
		alive.append(r)
		var t := clampf(age / RING_SECONDS, 0.0, 1.0)
		ci.draw_arc(Vector2(r.x, r.y), 1.0 + 9.0 * t, 0.0, TAU, 16, Color(COL_RING, COL_RING.a * (1.0 - t)), 1.0)
	return alive


static func _crisp(angle: float) -> float:
	return snappedf(wrapf(angle, -PI, PI), PI / 4.0)
