extends SceneTree
## Plays whole days on the Upper Fall the way a person might, and reports what
## the day was like: casts, fish that looked at the fly, takes, fish landed and
## the longest wait between them. For judging pace, difficulty and what tackle
## is worth, not for finding bugs (that's tools/soak.gd).
##   godot --headless --fixed-fps 60 --path . --script res://tools/play_day.gd -- key=value ...
##     days=1          how many days to play, each with its own weather and fish
##     seed=1          the first day's seed; the next days count up from it
##     season=spring   spring, summer, fall, winter, or any
##     minutes=18      how long a day is, dawn to night (REQ-0017 suggests 18)
##     player=reader   reader casts at rises and at water that looks fishy,
##                     blind casts anywhere
##     hands=steady    steady or new: how far off the beat the bumpers are, how
##                     quick the hook set is
##     rod=<id> fly=<id>   default: what the game starts with
##     each=1          1 prints a line per day, 0 only the summary
## Run several with different seeds side by side; a day takes some seconds.
##
## The bumpers, hook set, mends and fight go through the real input map. The
## player only knows what's on screen: rise rings, and how the water looks (the
## river's own lie score, read roughly). Two shortcuts: it aims by setting the
## cast's aim, and it walks by appearing at the next spot after the time the
## walk would have taken.

const REACH_MARGIN := 0.9  # share of the rod's line it counts on reaching
const CASTS_PER_SPOT := 3
const CASTS_PER_RISE := 4
const STEP_DOWN_M := 9.0  # how far it moves on when a spot is done
const DRIFT_SECONDS := 9.0
const HANDS := {
	"steady": {"beat": 0.05, "react": 0.32, "react_spread": 0.08},
	"new": {"beat": 0.13, "react": 0.5, "react_spread": 0.18},
}

var _opt := {"days": "1", "seed": "1", "season": "spring", "minutes": "18", "player": "reader",
	"hands": "steady", "rod": "", "fly": "", "each": "1"}
var _hands: Dictionary
var _world: Node
var _stream: Node
var _cast: Node
var _fishing: Node
var _rng := RandomNumberGenerator.new()

# The day being played.
var _day_start := 0.0
var _day_s := 1080.0
var _season := Calendar.Season.SPRING
var _day := 1
var _slot := -1
var _k := 0.0  # where along the river it stands, as a centreline index
var _side := 1.0
var _heading := 1.0
var _rises := {}  # lie (m) -> casts made at it
var _stats := {}
var _last_odds := -100.0
var _last_landed := 0.0


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		var kv := a.split("=")
		if kv.size() != 2 or not _opt.has(kv[0]):
			printerr("Don't know '%s'. Options: %s" % [a, ", ".join(PackedStringArray(_opt.keys()))])
			quit(2)
			return
		_opt[kv[0]] = kv[1]
	if not HANDS.has(_opt.hands) or not _opt.player in ["reader", "blind"]:
		printerr("hands is steady or new; player is reader or blind.")
		quit(2)
		return
	_hands = HANDS[_opt.hands]
	_world = (load("res://scenes/world.tscn") as PackedScene).instantiate()
	root.add_child(_world)
	_run.call_deferred()


func _run() -> void:
	await process_frame
	_stream = _world.section
	_stream.links = [] as Array[SectionLink]  # it stays in this section all day
	_cast = _stream.get_node(^"Cast")
	_fishing = _stream.fishing()
	# Nothing to look at, so nothing to draw: the views cost most of a frame.
	for path in [^"Water", ^"Grass", ^"Bank", ^"Weather/WeatherView", ^"Cast", ^"Fishing"]:
		var view: CanvasItem = _stream.get_node_or_null(path) as CanvasItem
		if view != null:
			view.visible = false
	(_stream.get_node(^"Grass") as Node).process_mode = Node.PROCESS_MODE_DISABLED
	(_stream.get_node(^"Weather/WeatherView") as Node).process_mode = Node.PROCESS_MODE_DISABLED
	if not _rig():
		quit(2)
		return
	_day_s = float(_opt.minutes) * 60.0
	var all: Array[Dictionary] = []
	for i in int(_opt.days):
		await _play_day(int(_opt.seed) + i)
		all.append(_stats)
		if _opt.each == "1":
			print("day  ", JSON.stringify(_stats))
	_summarise(all)
	quit(0)


## Ties on the rod and fly asked for. False when there's no such thing.
func _rig() -> bool:
	var t: Tackle = _fishing.tackle
	for i in t.rods.size():
		if String(t.rods[i].id) == _opt.rod:
			t.rod_index = i
	for i in t.flies.size():
		if String(t.flies[i].id) == _opt.fly:
			t.fly_index = i
	if (_opt.rod != "" and String(t.rod().id) != _opt.rod) or t.fly() == null \
			or (_opt.fly != "" and String(t.fly().id) != _opt.fly) or not t.fits(t.fly()):
		printerr("No such rod or fly, or that rod doesn't throw that fly.")
		return false
	_cast.model.rod = t.rod()
	return true


func _summarise(all: Array[Dictionary]) -> void:
	var sum := {}
	var blanks := 0
	var best_two := 0.0
	for s in all:
		for key: String in s:
			if s[key] is float or s[key] is int:
				sum[key] = float(sum.get(key, 0.0)) + float(s[key])
		blanks += 1 if s.landed == 0 else 0
		best_two += s.best_two
	var n := float(all.size())
	print("mean  %s %s  %s + %s  days %d  casts %.1f  looked %.1f  took %.1f  hooked %.1f  landed %.2f  no-fish days %d  longest wait %.1f min  best two $%.1f" % [
		_opt.player, _opt.hands, _fishing.tackle.rod().id, _fishing.tackle.fly().id, all.size(), sum.casts / n,
		sum.looked / n, sum.took / n, sum.hooked / n, sum.landed / n, blanks, sum.wait_min / n, best_two / n])


# --- A day -------------------------------------------------------------------

func _play_day(day_seed: int) -> void:
	_release_all()
	_cast.model.reel_in()
	_rng.seed = hash([day_seed, "player"])
	_cast.model._rng.seed = hash([day_seed, "cast"])  # so the same seed plays the same day
	_season = (_rng.randi() % 4 if _opt.season == "any" else ["spring", "summer", "fall", "winter"].find(_opt.season)) as Calendar.Season
	_day = _rng.randi_range(1, Calendar.DAYS_PER_SEASON)
	_stats = {"seed": day_seed, "season": Calendar.Season.keys()[_season], "day": _day, "in_river": 0, "casts": 0, "spoiled": 0,
		"rises_seen": 0, "looked": 0, "took": 0, "hooked": 0, "landed": 0, "lost": 0, "inches": [], "best_two": 0.0, "wait_min": 0.0}
	_rises = {}
	_slot = -1
	_side = 1.0 if _rng.randf() < 0.5 else -1.0
	_heading = 1.0
	_day_start = _cast._time
	_last_landed = 0.0
	_fishing.catches.clear()
	_fishing.stock(null, day_seed)
	_turn_slot()
	var river: RiverField = _stream.river
	_k = float(river.nearest_centre(river.stretch.angler_start))
	await _walk_to(_k)
	var here := 0
	while not _over():
		var rise := _pick_rise()
		if rise != Vector2.INF:
			_rises[rise] = int(_rises[rise]) + 1
			var stand := _line_up(rise)
			await _walk_to(stand.x)
			await _cast_at(_upstream_of(rise, stand.y))
			here = 0
		elif here >= CASTS_PER_SPOT:
			here = 0
			await _move_on()
		else:
			here += 1
			await _cast_at(_read_the_water() if _opt.player == "reader" else Vector2.INF)
	_note_wait()
	_stats.in_river = _fishing.fish.size()
	var by_size: Array = (_stats.inches as Array).duplicate()
	by_size.sort()
	by_size.reverse()
	for inches: float in by_size.slice(0, 2):
		_stats.best_two += roundf(0.002 * pow(inches, 3.0))  # REQ-0020's price


func _over() -> bool:
	return _cast._time - _day_start >= _day_s


## Moves the day into its next slot: its weather and hatch (REQ-0017).
func _turn_slot() -> void:
	var at := clampi(int((_cast._time - _day_start) / _day_s * Calendar.Slot.size()), 0, Calendar.Slot.size() - 1)
	if at == _slot:
		return
	_slot = at
	_fishing.set_conditions(_fishing.weather.conditions(_season, _day, at, _stream.stretch.spring_fed))


func _note_wait() -> void:
	var now: float = _cast._time - _day_start
	_stats.wait_min = snappedf(maxf(_stats.wait_min, (now - _last_landed) / 60.0), 0.1)
	_last_landed = now


# --- Where to go and where to cast -------------------------------------------

## A rise on screen it hasn't given up on, newest first, or INF.
func _pick_rise() -> Vector2:
	if _opt.player == "blind":
		return Vector2.INF
	var keys := _rises.keys()
	keys.reverse()
	for lie: Vector2 in keys:
		if _rises[lie] < CASTS_PER_RISE and _stream.visible_rect().has_point(WorldScale.vec_to_px(lie)) \
				and _bank_near(lie).distance_to(lie) < _reach() + 1.0:
			return lie
	return Vector2.INF


func _bank_near(p: Vector2) -> Vector2:
	return _bank_at(float((_stream.river as RiverField).nearest_centre(p)))


## Where it can stand on its side of the river beside centreline point `k`.
func _bank_at(k: float) -> Vector2:
	var river: RiverField = _stream.river
	var i := clampi(int(k), 0, river.centre.size() - 1)
	var across: Vector2 = river.centre_dir[i].orthogonal() * _side
	var p: Vector2 = river.centre[i]
	for n in 100:
		p += across * 0.25
		if Footing.can_stand(river, p) and Footing.can_stand(river, p + across * 0.5):
			return p + across * 0.5
	return Vector2.INF


func _move_on() -> void:
	var river: RiverField = _stream.river
	var step := STEP_DOWN_M / maxf(river.centre[0].distance_to(river.centre[1]), 0.01)
	_k += _heading * step
	if _k > river.centre.size() * 0.93 or _k < river.centre.size() * 0.05:
		_heading = -_heading
		_k += 2.0 * _heading * step
	await _walk_to(_k)


func _walk_to(k: float) -> void:
	var to := _bank_at(k)
	if to == Vector2.INF:
		return
	_k = k
	var from := WorldScale.vec_to_m(_stream.angler_pos)
	if from.distance_to(to) < 0.3:
		return
	_stream.angler_pos = WorldScale.vec_to_px(to)
	await _wait(minf(from.distance_to(to), 40.0) / WorldScale.to_m(Angler.SPEED) + 0.8)


func _reach() -> float:
	return _lengths()[2] * REACH_MARGIN + WorldScale.to_m(_stream.ROD_LENGTH)


## How far from the hand a Short, Middle and Long cast lands (m).
func _lengths() -> Array[float]:
	var out: Array[float] = []
	for metres in (_cast.model.rules as TieredCastRules).lengths(_cast.model):
		out.append(metres)
	return out


## Where to stand to put the fly just above a rise: casts come in three
## lengths, so a person shifts along the bank until one of them fits. Returns
## (centreline index, metres upstream of the rise to land).
func _line_up(rise: Vector2) -> Vector2:
	var river: RiverField = _stream.river
	var near := river.nearest_centre(rise)
	var a_metre := 1.0 / maxf(river.centre[0].distance_to(river.centre[1]), 0.01)
	var widest := deg_to_rad(_cast.tuning.max_aim_degrees)
	var best := Vector2(near, 1.5)
	var best_miss := INF
	for along in range(-10, 11):
		var k := near + along * a_metre
		var feet := _bank_at(k)
		if feet == Vector2.INF:
			continue
		var hand := feet + WorldScale.vec_to_m(Vector2(3, -9))
		var facing := river.centre[river.nearest_centre(hand)] - hand
		for up: float in [0.8, 1.4, 2.0, 2.6]:
			var off := _upstream_of(rise, up) - hand
			var miss := 0.03 * absf(along) + maxf(0.0, absf(facing.angle_to(off)) - widest) * off.length()
			var out := off.length() - WorldScale.to_m(_stream.ROD_LENGTH)
			miss += _lengths().map(func(l: float) -> float: return absf(l - out)).min()
			if miss < best_miss:
				best_miss = miss
				best = Vector2(k, up)
	return best


func _upstream_of(p: Vector2, metres: float) -> Vector2:
	return p - (_stream.river as RiverField).downstream_at(p) * metres


## Somewhere in reach whose drift goes past a good looking lie, roughly judged.
func _read_the_water() -> Vector2:
	var river: RiverField = _stream.river
	var hand := WorldScale.vec_to_m(_stream.rest_hand_position())
	var best := Vector2.INF
	var best_score := -1.0
	for i in 24:
		var turn := deg_to_rad(_cast.tuning.max_aim_degrees) * _rng.randf_range(-1.0, 1.0)
		var dir := Vector2.UP.rotated(_stream.facing_angle() + turn)
		var p := hand + dir * (_lengths()[_rng.randi() % 3] + WorldScale.to_m(_stream.ROD_LENGTH))
		if not river.is_water(p):
			continue
		var score := 0.0
		var at := p
		for n in 12:
			at += river.flow_at(at) * 0.3
			if river.is_water(at):
				score = maxf(score, river.lie_at(at))
		score += _rng.randf_range(0.0, 0.35)  # it's an eye, not a survey
		if score > best_score:
			best_score = score
			best = p
	return best


# --- A cast and what comes of it ---------------------------------------------

## Casts to land near `target` (m), or anywhere when it's INF, and fishes it out.
func _cast_at(target: Vector2) -> void:
	var model: CastModel = _cast.model
	var steps := _lengths()
	var aim := _rng.randf_range(-1.0, 1.0)
	var falses := _rng.randi_range(0, 2)
	if target != Vector2.INF:
		var tip := WorldScale.vec_to_m(_stream.rest_hand_position())
		var off := (target - tip).rotated(-_stream.facing_angle())
		aim = clampf(rad_to_deg(Vector2.UP.angle_to(off)) / _cast.tuning.max_aim_degrees, -1.0, 1.0)
		var out := off.length() - WorldScale.to_m(_stream.ROD_LENGTH)
		falses = 0
		for i in steps.size():
			if absf(steps[i] - out) < absf(steps[falses] - out):
				falses = i
	_stats.casts += 1
	Input.action_press(&"cast_back")
	await _stroke(aim)
	for i in falses + 1:
		Input.action_press(&"cast_forward")
		await _wait(_rng.randf_range(0.05, 0.12))
		Input.action_release(&"cast_back")
		await _stroke(aim)
		if i == falses:
			break
		Input.action_press(&"cast_back")
		await _wait(_rng.randf_range(0.05, 0.12))
		Input.action_release(&"cast_forward")
		await _stroke(aim)
	Input.action_release(&"cast_forward")
	Input.action_release(&"cast_back")
	await _wait(_cast.tuning.flight_time + 0.1)
	if _fishing.phase != _fishing.Phase.DRIFT:
		_stats.spoiled += 1
		await _bring_in()
		return
	await _fish_it_out()


## Holds the stroke for the beat, give or take.
func _stroke(aim: float) -> void:
	var hold := maxf(0.1, _cast.model.ideal_stroke_time() + _rng.randfn(0.0, _hands.beat))
	var until: float = _cast._time + hold
	while _cast._time < until:
		_cast.model.aim = aim
		await _step()


func _fish_it_out() -> void:
	var from: float = _cast._time
	var mend_at := INF
	while _fishing.phase == _fishing.Phase.DRIFT and _cast._time - from < DRIFT_SECONDS:
		var drift: DriftModel = _fishing.drift
		if _taken():
			_stats.took += 1
			await _wait(maxf(0.12, _rng.randfn(_hands.react, _hands.react_spread)))
			await _tap(&"interact")
			if _fishing.phase == _fishing.Phase.FIGHT:
				_stats.hooked += 1
				await _fight()
			break
		if drift.bow() > 1.0 and mend_at == INF:
			mend_at = _cast._time + _hands.react
		if _cast._time >= mend_at:
			mend_at = INF
			await _tap(&"mend")
		if drift.drag > 0.9 and _cast._time - from > 2.5:
			break
		await _step()
	await _wait(0.4)
	await _bring_in()


func _taken() -> bool:
	return _fishing.fish.any(func(f: Fish) -> bool: return f.state == Fish.State.TAKEN)


## Pulls while it rests, eases off and leans the other way while it runs, a
## reaction time behind.
func _fight() -> void:
	var landed: int = _fishing.catches.size()
	var saw := true
	var changed := 0.0
	var felt: Array[float] = []  # the tension over the last reaction time
	var until: float = _cast._time + 90.0
	while _fishing.phase == _fishing.Phase.FIGHT and _cast._time < until:
		var fm: FightModel = _fishing.fight
		if fm.running != saw:
			changed += 1.0 / 60.0
			if changed >= _hands.react * 0.7:
				saw = fm.running
				changed = 0.0
		var stick := Vector2(-fm.run_dir * 0.45, -0.1) if saw else Vector2(0.0, -0.85)
		felt.append(fm.tension)
		if felt[0] > 0.85:
			stick *= 0.4
		if felt.size() > _hands.react * 60.0:
			felt.pop_front()
		_stick(stick.rotated(_stream.facing_angle()))
		await _step()
	_stick(Vector2.ZERO)
	if _fishing.catches.size() > landed:
		_stats.landed += 1
		_stats.inches.append(_fishing.catches[-1].length_in)
		_note_wait()
		await _wait(2.0)  # a look at the card
	else:
		_stats.lost += 1


func _bring_in() -> void:
	if _cast.model.state == CastModel.State.LANDED:
		await _tap(&"back")
	await _wait(0.4)


# --- Input and time ----------------------------------------------------------

func _step() -> void:
	await process_frame
	_turn_slot()
	if _fishing._odds_at > _last_odds:
		_last_odds = _fishing._odds_at
		_stats.looked += 1
	# A rise ring it can see tells it where a fish is.
	for ring: Vector3 in _fishing._rings:
		if ring.z < _fishing._time - 0.5 or not _stream.visible_rect().has_point(Vector2(ring.x, ring.y)):
			continue
		for f: Fish in _fishing.fish:
			if not _rises.has(f.lie) and WorldScale.vec_to_px(f.lie).distance_to(Vector2(ring.x, ring.y)) < 0.5:
				_rises[f.lie] = 0
				_stats.rises_seen += 1


func _wait(seconds: float) -> void:
	var until: float = _cast._time + seconds
	while _cast._time < until:
		await _step()


func _tap(action: StringName) -> void:
	Input.action_press(action)
	await _step()
	await _step()
	Input.action_release(action)
	await _step()


func _stick(v: Vector2) -> void:
	for pair in [[&"rod_left", &"rod_right", v.x], [&"rod_up", &"rod_down", v.y]]:
		Input.action_release(pair[0])
		Input.action_release(pair[1])
		if pair[2] != 0.0:
			Input.action_press(pair[0] if pair[2] < 0.0 else pair[1], absf(pair[2]))


func _release_all() -> void:
	_stick(Vector2.ZERO)
	for a: StringName in [&"cast_back", &"cast_forward", &"interact", &"mend", &"back"]:
		Input.action_release(a)
