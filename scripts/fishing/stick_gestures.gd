class_name StickGestures
extends RefCounted
## Reads right-stick gestures: a sweeping loop (mend) and a quick upward flick
## (hook set). Feed it the stick every frame with update(), then check the flags.
##
## A loop over the top passes straight up too, so a flick has to come up through
## the middle: a sweep round the rim is a mend, however fast.
##
## The stick is only seen once a frame, so a flick's start and end are worked out
## between frames. Timed from frame to frame, the same flick would count at 60
## frames a second and be missed at 40.

const LOOP_RADIUS := 0.6  # stick must be pushed this far out to count toward a loop
const CENTER_RADIUS := 0.3
const LOOP_SWEEP := PI * 0.9  # about half a circle
const LOOP_MAX_TIME := 0.9

const FLICK_REST_Y := -0.35  # stick y above this counts as "not flicked yet"
const FLICK_UP_Y := -0.85
const FLICK_MAX_TIME := 0.115  # s from one to the other, timed between frames
const FLICK_MAX_X := 0.5
const FLICK_SIDE_X := 0.7  # out past this, the stick is sweeping round, not flicking

## True on the frame a loop or flick completes.
var looped := false
var flicked := false
## The stick shot up, from the middle or round the rim. With a fish on the fly
## there is nothing to mend, so this sets the hook then.
var raised := false

var _loop_active := false
var _loop_start := 0.0
var _loop_last_angle := 0.0
var _loop_swept := 0.0
var _loop_needs_center := false
var _rest_at := -1.0
var _middle_at := -1.0
var _flick_spent := false
## The stick last frame, and when.
var _last := Vector2.ZERO
var _last_at := -1.0


func update(now: float, stick: Vector2) -> void:
	looped = _update_loop(now, stick)
	flicked = _update_flick(now, stick)
	_last = stick
	_last_at = now


func _update_loop(now: float, stick: Vector2) -> bool:
	var r := stick.length()
	if _loop_needs_center:
		if r < CENTER_RADIUS:
			_loop_needs_center = false
		return false
	if r < LOOP_RADIUS:
		if r < CENTER_RADIUS:
			_loop_active = false
		return false
	var angle := stick.angle()
	if not _loop_active or now - _loop_start > LOOP_MAX_TIME:
		_loop_active = true
		_loop_start = now
		_loop_swept = 0.0
		_loop_last_angle = angle
		return false
	_loop_swept += wrapf(angle - _loop_last_angle, -PI, PI)
	_loop_last_angle = angle
	if absf(_loop_swept) >= LOOP_SWEEP:
		_loop_active = false
		_loop_needs_center = true
		return true
	return false


func _update_flick(now: float, stick: Vector2) -> bool:
	raised = false
	if absf(stick.x) > FLICK_SIDE_X:
		_middle_at = -1.0
	if stick.y > FLICK_REST_Y:
		_rest_at = now
		if absf(stick.x) <= FLICK_MAX_X:
			_middle_at = now
		_flick_spent = false
		return false
	if _flick_spent or _rest_at < 0.0:
		return false
	if _last.y > FLICK_REST_Y and _rest_at == _last_at:
		# It left rest somewhere in this frame.
		_rest_at = _between(now, inverse_lerp(_last.y, stick.y, FLICK_REST_Y))
		if _middle_at == _last_at:
			_middle_at = _rest_at
	if stick.y <= FLICK_UP_Y and absf(stick.x) <= FLICK_MAX_X:
		_flick_spent = true
		var up_at := _up_at(now, stick)
		raised = up_at - _rest_at <= FLICK_MAX_TIME
		return _middle_at >= 0.0 and up_at - _middle_at <= FLICK_MAX_TIME
	return false


## When in this frame the stick got all the way up, and near enough the middle.
func _up_at(now: float, stick: Vector2) -> float:
	var part := 0.0
	if _last.y > FLICK_UP_Y:
		part = inverse_lerp(_last.y, stick.y, FLICK_UP_Y)
	if absf(_last.x) > FLICK_MAX_X:
		part = maxf(part, inverse_lerp(_last.x, stick.x, signf(_last.x) * FLICK_MAX_X))
	return _between(now, part)


## The time `part` of the way (0 to 1) from the last frame to this one.
func _between(now: float, part: float) -> float:
	return lerpf(_last_at, now, clampf(part, 0.0, 1.0))
