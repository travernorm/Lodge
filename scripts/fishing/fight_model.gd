class_name FightModel
extends RefCounted
## Playing a hooked fish, as pure logic.
##
## Push the right stick to put the rod's pressure on: the further you push, the
## harder you pull. Pressure reels the fish in and tires it, but pressure while it
## runs spikes the tension, and holding tension at the top snaps the tippet. Too
## little pressure for too long and it throws the hook. Pushing the stick against
## the direction it's running (side pressure) tires it faster.
##
## The angle and the stick are as the angler sees them, facing the water: up is
## straight across, whichever bank they fish from. The owner turns them to and
## from the screen.

enum Result { FIGHTING, LANDED, SNAPPED, THREW_HOOK }

const TENSION_RATE := 6.0  # how fast tension follows its target, per second
const SNAP_HOLD := 0.15  # seconds at full tension before the tippet breaks
const SLACK_LEVEL := 0.08
const SLACK_TIME := 1.6
const REEL_SPEED := 2.75  # m/s gained at full pressure
const RUN_SPEED := 3.75  # m/s a fresh fish takes on a run
const LAND_DISTANCE := 1.75  # m
const LAND_STAMINA := 0.25
const MAX_DISTANCE := 18.75  # m: run past this and it breaks off
const RUN_TIME := Vector2(0.6, 1.4)
const REST_TIME := Vector2(1.0, 2.2)
## How far round to the angler's left and right a run goes (radians).
const RUN_LEFT := -PI + 0.25
const RUN_RIGHT := -0.25
## How hard a fish past the rod's rating loads it: tension x (1 + OVERLOAD x
## how far over it is). A fish 25% over pulls 1.5x as hard (REQ-0005).
const OVERLOAD := 2.0

var species: FishSpecies
var tension := 0.0
var stamina := 1.0
## Line out past the rod (m), with the rod pointed at the fish.
var distance := 0.0
## Direction from the angler's hand to the fish, in radians (-PI/2 is straight across).
var angle := -PI / 2.0
var running := true
## -1 running to the angler's left, 1 to their right.
var run_dir := 1.0
## Pulled in as far as the water goes: the bank is between it and the rod.
var at_bank := false
## Tension multiplier from a fish too big for the rod; 1 within its rating.
var rod_load := 1.0

var _phase_timer := 0.0
var _over := 0.0
var _slack := 0.0
var _rng: RandomNumberGenerator


func _init(p_species: FishSpecies, start_distance: float, start_angle: float, rng: RandomNumberGenerator, p_rod_load := 1.0) -> void:
	species = p_species
	rod_load = maxf(1.0, p_rod_load)
	distance = start_distance
	# Measured from straight behind the angler, so left and right never wrap.
	angle = wrapf(start_angle, -1.5 * PI, 0.5 * PI)
	_rng = rng
	# Every fish bolts the moment it feels the hook.
	running = true
	run_dir = 1.0 if _rng.randf() < 0.6 else -1.0
	_phase_timer = _rng.randf_range(RUN_TIME.x, RUN_TIME.y)


## The tension multiplier for a fish `length_in` long on `rod`: 1 up to the
## rod's rating, then 1 + OVERLOAD x the fraction over. No rod is 1.
static func load_for(rod: FlyRod, length_in: float) -> float:
	if rod == null or rod.rated_length_in <= 0.0:
		return 1.0
	return 1.0 + OVERLOAD * maxf(0.0, length_in / rod.rated_length_in - 1.0)


## Whether a fish that broke off did it by taking all the line, not by tension.
func ran_out() -> bool:
	return distance > MAX_DISTANCE


## How hard the fish is pulling right now, 0..~1.5.
func effort() -> float:
	return (1.0 if running else 0.25) * species.pull * lerpf(0.35, 1.0, stamina)


## Which way the fish points: along its swing round the angler, the way it runs.
func heading() -> float:
	return angle + run_dir * PI / 2.0


## `can_swim`, when given, takes an angle and a distance and says whether that
## is water: the fish stays in it, and can be landed at the water's edge.
func update(dt: float, stick: Vector2, can_swim := Callable()) -> Result:
	var was_angle := angle
	var was_distance := distance
	_phase_timer -= dt
	if _phase_timer <= 0.0:
		running = not running
		if running:
			run_dir = -run_dir if _rng.randf() < 0.5 else run_dir
			_phase_timer = _rng.randf_range(RUN_TIME.x, RUN_TIME.y)
		else:
			_phase_timer = _rng.randf_range(REST_TIME.x, REST_TIME.y)

	var pressure := clampf(stick.length(), 0.0, 1.0)
	var e := effort()
	tension = move_toward(tension, pressure * (0.3 + e) * rod_load, TENSION_RATE * dt)

	var side := clampf(-stick.x * run_dir, 0.0, 1.0) if running else 0.0
	stamina = maxf(0.0, stamina - dt * (0.03 + tension * 0.12 + side * 0.08) / species.toughness)

	var away := e * RUN_SPEED * (1.0 if running else 0.3)
	distance = maxf(0.0, distance + (away - pressure * REEL_SPEED) * dt)
	if running:
		# A fish hooked past the end of the swing isn't snapped back to it: it
		# just can't run any further that way.
		angle = clampf(angle + run_dir * e * 0.6 * dt, minf(angle, RUN_LEFT), maxf(angle, RUN_RIGHT))
	at_bank = false
	if can_swim.is_valid() and not can_swim.call(angle, distance):
		_keep_in_water(was_angle, was_distance, e * RUN_SPEED * dt, can_swim)

	_over = _over + dt if tension >= 0.999 else 0.0
	if _over >= SNAP_HOLD or ran_out():
		return Result.SNAPPED
	_slack = _slack + dt if tension < SLACK_LEVEL else 0.0
	if _slack >= SLACK_TIME:
		return Result.THREW_HOOK
	if (distance <= LAND_DISTANCE or at_bank) and stamina <= LAND_STAMINA:
		return Result.LANDED
	return Result.FIGHTING


## Its last move would leave the water. A run along the bank slides out round
## it, by `slide` (m) at most; one that can't get by turns round if there's water
## the other way, or stops. Pulled in, it comes as far as the water's edge and is
## held there. A boulder on the way in doesn't hold it: it comes round.
func _keep_in_water(was_angle: float, was_distance: float, slide: float, can_swim: Callable) -> void:
	var out := maxf(distance, was_distance) + slide
	if angle != was_angle and can_swim.call(angle, out):
		distance = out
		return
	if angle != was_angle and can_swim.call(2.0 * was_angle - angle, out):
		run_dir = -run_dir
	angle = was_angle
	if can_swim.call(angle, distance) or not can_swim.call(angle, was_distance):
		return
	at_bank = distance < was_distance and not _water_nearer(can_swim)
	if at_bank or distance > was_distance:
		distance = was_distance


## Whether there is any water between the fish and the rod.
func _water_nearer(can_swim: Callable) -> bool:
	var d := distance
	while d > 0.0:
		if can_swim.call(angle, d):
			return true
		d -= 0.5
	return can_swim.call(angle, 0.0)
