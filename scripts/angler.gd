class_name Angler
extends Node2D
## The angler on the bank (step A2, split from stream_scene.gd): where he
## stands, walking along the bank and over bridges without stepping into the
## water (Footing), and turning to face the river. His sprite and rod are
## drawn by an AnglerView child.
##
## The stream scene owns him: it hands him the river with setup(), the stick
## each frame with step(), and the rod to draw with show_rod(). He reads the
## river and changes nothing else. Positions are pixels (the scene's space);
## the river is asked in metres through WorldScale.

## Walking speed (px/s, 8 px = 1 m). 60 = 7.5 m/s, raised 1.5x from 40 so the bank feels less sluggish.
const SPEED := 60.0
## How quickly the angler turns to face the water (per second).
const TURN_SPEED := 4.0
## Pushed at the water, he walks along the bank if the stick points at least this
## much along it (1 = straight along, 0 = straight at the water).
const ALONG_MIN := 0.5
## Once turned along the bank he keeps to it this long (s) before trying the
## stick's own way again, so he doesn't dither at every notch in it.
const ALONG_SECONDS := 0.25

## Where his feet are (px).
var feet := Vector2.ZERO
## Which way he faces (unit vector, screen space).
var facing := Vector2.UP
## Draws him (Traver's sprite) and the rod.
var view: AnglerView
## The cast look, for its body frames (version C); set by the stream scene.
var cast_look: CastLook

## The body frame showing (version C), or -1 for his idle or walk views.
var _body_frame := -1

## How much longer (s) he keeps along the bank.
var _along_left := 0.0

var _river: RiverField
## The world's size (px), and whether the river winds (a stretch) or is the
## one-screen test stream, where he only walks along the near bank.
var _world := Vector2.ZERO
var _winding := false


func _init() -> void:
	view = AnglerView.add_to(self)


func setup(river: RiverField, world: Vector2, winding: bool, start: Vector2) -> void:
	_river = river
	_world = world
	_winding = winding
	feet = start
	facing = water_direction() if winding else Vector2.UP


## One frame of walking: `move` is the stick (-1..1 per axis); `can_walk` is
## false while line is out.
func step(delta: float, move: Vector2, can_walk: bool) -> void:
	if not can_walk:
		move = Vector2.ZERO
	if not _winding:
		feet.x = clampf(feet.x + move.x * SPEED * delta, 12.0, _world.x - 12.0)
		return
	_walk(move * SPEED * delta, delta)
	if can_walk:
		var target := water_direction()
		facing = Vector2.from_angle(lerp_angle(facing.angle(), target.angle(), minf(1.0, TURN_SPEED * delta)))


## Which way he faces, as an angle from straight up the screen.
func facing_angle() -> float:
	return Vector2.UP.angle_to(facing)


## Where he holds the rod. While a body frame shows (cast look C) it is the
## painted hand in that frame, so the rod stays in his hand as he casts.
func hand_position() -> Vector2:
	if _body_frame >= 0 and cast_look != null:
		var hand := cast_look.body_hand(view.facing(), _body_frame)
		if hand != Vector2.INF:
			var cell := cast_look.body_sheet.get_height() / float(FlyView.VIEWS)
			var body := AnglerView.body_rect()
			return feet + body.position + hand * body.size.x / cell
	return rest_hand_position()


## Where his rod hand is when he stands: what the cast lands from and the
## practice marks measure from, so the cast look never moves them.
func rest_hand_position() -> Vector2:
	return feet + Vector2(3, -9)


## Sets the cast look's body frame (-1 for none), which moves his rod hand: ask
## for hand_position() and the rod tip after this, not before.
func pose_body(frame: int) -> void:
	_body_frame = frame if cast_look != null and cast_look.body_sheet != null else -1


## Draws him with the rod from his hand to `tip` (px); `butt` and `arm` pose
## the rod during a cast (cast look B); `body_frame` is the cast look's body
## frame to show (version C), -1 for none. `walking_at` is the pixel to draw him
## at while he walks (CameraRig.still_at()).
func show_rod(tip: Vector2, butt: Vector2, arm: bool, body_frame := -1, walking_at := Vector2.INF) -> void:
	pose_body(body_frame)
	var sheet: Texture2D = cast_look.body_sheet if _body_frame >= 0 else null
	view.show_angler(feet, facing, hand_position(), tip, butt, arm, sheet, _body_frame, walking_at)


## The direction from his hand to the middle of the nearest river; on a
## bridge deck, downstream.
func water_direction() -> Vector2:
	var me := WorldScale.vec_to_m(hand_position())
	var k := _river.nearest_centre(me)
	if k < 0:
		return Vector2.UP
	if Footing.on_deck(_river, WorldScale.vec_to_m(feet)):
		return _river.centre_dir[k]
	var dir := _river.centre[k] - me
	return dir.normalized() if dir.length() > 0.01 else Vector2.UP


## Walks by `move` (px), along the bank where the water is in the way.
func _walk(move: Vector2, delta: float) -> void:
	_along_left = maxf(0.0, _along_left - delta)
	if move == Vector2.ZERO:
		return
	if _along_left <= 0.0 and _walkable(feet + move):
		feet += move
		return
	if _walk_along_bank(move):
		return
	_along_left = 0.0
	for axis: Vector2 in [Vector2(move.x, 0.0), Vector2(0.0, move.y)]:
		if axis != Vector2.ZERO and _walkable(feet + axis):
			feet += axis


## Follows the river's line, stepping out round any notch in the bank. False if
## the stick points away from the water or too straight at it.
func _walk_along_bank(move: Vector2) -> bool:
	var at := WorldScale.vec_to_m(feet)
	var k := _river.nearest_centre(at)
	if k < 0 or Footing.on_deck(_river, at):
		return false
	var along := _river.centre_dir[k]
	var out := along.orthogonal()
	if out.dot(at - _river.centre[k]) < 0.0:
		out = -out
	if move.dot(along) < 0.0:
		along = -along
	var pace := move.dot(along)
	if pace < move.length() * ALONG_MIN or move.dot(out) > 0.0:
		return false
	for lean: float in [0.0, 0.3, 0.7, 1.5, 4.0]:
		var next := feet + (along + out * lean).normalized() * pace
		if _walkable(next):
			feet = next
			if _along_left <= 0.0:
				_along_left = ALONG_SECONDS
			return true
	return false


func _walkable(p: Vector2) -> bool:
	if p.x < 8.0 or p.y < 20.0 or p.x > _world.x - 8.0 or p.y > _world.y - 4.0:
		return false
	for o in [Vector2(-3, 0), Vector2(3, 0), Vector2(0, -4)]:
		if not Footing.can_stand(_river, WorldScale.vec_to_m(p + o)):
			return false
	return true
