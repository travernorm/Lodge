class_name CastLookTrial
extends RefCounted
## The cast look on trial in the game (a feel experiment): which version shows
## and, for C, how far the line in the air lags the rod. Pure sums over the
## cast's state; the cast node asks it each frame and draws what it says.
## Practice mode steps it (Square / M): through C's line lags first, then on to
## the next version.

var look: CastLook
var style := CastLook.Style.SNAP
## Which of the look's line_lags_s shows while on C.
var lag_index := 0


func _init(cast_look: CastLook) -> void:
	look = cast_look
	style = look.style
	lag_index = clampi(look.line_lag_index, 0, maxi(look.line_lags_s.size() - 1, 0))


## Steps to the next trial: C's next line lag, or the next version.
func next() -> void:
	if style == CastLook.Style.BODY and lag_index < look.line_lags_s.size() - 1:
		lag_index += 1
		return
	style = ((style + 1) % CastLook.Style.size()) as CastLook.Style
	lag_index = 0


## The name shown on screen, with C's line lag.
func display_name() -> String:
	var name := CastLook.style_name(style)
	if style == CastLook.Style.BODY:
		name += ", line lag %d ms" % roundi(line_lag() * 1000.0)
	return name


## How long (s) the line in the air waits before it follows the rod (C only).
func line_lag() -> float:
	if style != CastLook.Style.BODY or lag_index >= look.line_lags_s.size():
		return 0.0
	return look.line_lags_s[lag_index]


## How far the line has unrolled through a stroke, 0..1 (past 1 when held late),
## for the stroke's `progress` and its ideal length `ideal` (s). With a lag the
## line hangs for that long, then catches up so it still straightens exactly on
## the ideal: the timing the rules score never moves.
func line_unroll(progress: float, ideal: float) -> float:
	var lag := minf(line_lag(), ideal * 0.6)
	if lag <= 0.0 or progress >= 1.0:
		return progress
	return clampf((progress * ideal - lag) / (ideal - lag), 0.0, 1.0)


## The rod's tilt (CastPose), or CastPose.NONE when the old snap poses aim it.
func tilt(model: CastModel) -> float:
	if style == CastLook.Style.SNAP:
		return CastPose.NONE
	var deg := CastPose.tilt(look, model.state, model.stroke_progress(), model.flight_progress())
	return CastPose.snapped(look, deg) if style == CastLook.Style.CUTOUT else deg


## How far the rod's tip lags its butt, in degrees (A and C).
func bend(model: CastModel) -> float:
	var bends := style == CastLook.Style.SWEEP or style == CastLook.Style.BODY
	return CastPose.bend(look, model.state, model.stroke_progress()) if bends else 0.0


## Which frame of the body sheet shows (C), or -1 for the idle view.
func body_frame(model: CastModel) -> int:
	return CastPose.body_frame(model.state, model.stroke_progress()) if style == CastLook.Style.BODY else -1
