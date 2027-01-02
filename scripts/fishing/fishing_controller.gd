extends Node2D
## Everything after the fly lands: the drift and mending, fish rising, the hook
## set, the fight, the fly box and the catch log. Sits beside the Cast node
## under the stream scene.
##
## Right stick, once the fly is on the water:
##   loop it (half a circle)  mend: flip the line's belly back upstream
##   flick it up             set the hook when a fish takes
##   push and hold           rod pressure while fighting a fish
##
## Shortcuts: X / Square (M on keyboard) mends, the same as a stick loop.
## Each mend feeds out line, as much as the belly had bowed.
## A / Cross / Space sets the hook too, and holding it while fighting is full
## pressure straight up.
##
## Bites follow the Drift past rules (DriftPastRules). The odds for each roll
## show at the top of the screen.

enum Phase { NONE, DRIFT, FIGHT, REEL }

## The rod and fly rigged up (REQ-0005), from every rod and fly in the catalog
## (data/catalog.tres), in its order. Y (F) cycles the flies this rod throws and
## L2 (R) the rods, while the line is reeled in. The first of each starts on.
var tackle := Tackle.new(Catalog.shared().rods, Catalog.shared().flies)
## The day (REQ-0007) from a year of the climate's weather (REQ-0008), rolled
## from a new seed each load unless pinned. Views repaint on conditions_changed.
@export var calendar: Calendar = preload("res://data/calendar.tres")
@export var climate: Climate = preload("res://data/climates/central_oregon.tres")
@export var fixed_conditions: Conditions
@export var fixed_seed := 0
var conditions: Conditions
var day_seed := 0
var weather: WeatherYear
signal conditions_changed(conditions: Conditions)

## The bite rules: each trout rolls as the fly drifts past it.
@export var take_rules: DriftPastRules = preload("res://data/take_rules/drift_past.tres")

const SET_ANIM_TIME := 0.3  # rod snaps up and back, then settles
const REEL_DELAY := 0.15  # pause after a missed set before the line comes in
const REEL_SPEED := 18.75  # m/s the fly comes back on a reel-in
const FISH_SPEED := 10.0  # m/s a hooked fish can be seen to move at most
const REEL_DONE := 0.375  # m from the rod tip where the reel-in finishes

var phase := Phase.NONE
## Off in casting practice: landings don't start a drift and fish don't bite.
var enabled := true
var drift := DriftModel.new()
var fight: FightModel
## The drift, the fish and the fight work in metres (REQ-0001). The cast and
## the stream scene still place things in screen pixels, so this converts at
## those edges and when drawing.
var fish: Array[Fish] = []
var hooked: Fish
## Every fish landed this session: {species, length_in, fly}.
var catches: Array[Dictionary] = []

var _gestures := StickGestures.new()
var _rng := RandomNumberGenerator.new()
var _generator: FishGenerator
## A streamed section (REQ-0014) stocks each chunk as it comes into reach.
var _stocker: ChunkStocker
## Fish landed today stay gone, here and in sections the angler comes back to.
var caught_log := CaughtLog.new()
var _stream: Node2D
var _river: RiverField
var _cast: Node
var _time := 0.0
var _fly_taken := false
var _rings: Array[Vector3] = []
var _card_lines := PackedStringArray()
var _card_at := -100.0
var _set_at := -100.0
## Where the fly landed (m) and how, for the bite rules.
var _landed_at := Vector2.INF
var _landed_presentation := ""
## The last roll's odds, spelled out, and when it was rolled.
var _odds_text := ""
var _odds_at := -100.0
var _fly_view: FlyView  # the fly on the water
var _box_view: FlyBoxView
var _hud: Node2D  # the HUD's page, above the weather


func _ready() -> void:
	add_to_group(&"fishing")
	_fly_view = FlyView.add_to(self)
	_box_view = FlyBoxView.new()
	_hud = HudLayer.add_to(self, _draw_hud)
	_hud.add_child(_box_view)
	_stream = get_parent() as Node2D
	_cast = _stream.get_node(^"Cast")
	_cast.model.landed.connect(_on_landed)
	_cast.model.rod = tackle.rod()
	_river = _stream.get(&"river")
	_generator = FishGenerator.for_stretch(_stream.get(&"stretch"), _river, calendar)
	if _river is SectionField and _generator != null:
		_stocker = ChunkStocker.new(_generator.stretch, calendar, caught_log)
	stock(fixed_conditions, fixed_seed if fixed_seed != 0 else Time.get_ticks_usec())


## Stocks the stretch for a day from a seed (REQ-0007): the day (rolled when null),
## its fish (none without a stretch) and the take rolls.
func stock(day: Conditions, p_seed: int) -> void:
	day_seed = p_seed
	var roller := FishGenerator.seeded(p_seed)
	weather = WeatherGenerator.year(climate, calendar, roller.randi())
	conditions = day if day != null else weather.roll(roller, _generator != null and _generator.stretch.spring_fed)
	_rng.seed = roller.randi()
	fish.assign((_generator.generate(conditions, roller) if _generator else []).filter(func(p: FishPlan) -> bool:
		return not caught_log.has(_generator.stretch, p.lie, p_seed)).map(func(p): return Fish.from_plan(p, _rng)))
	if _stocker != null:
		_add_fish(_stocker.all_plans(conditions, day_seed))
	conditions_changed.emit(conditions)


## A chunk of a streamed section came into reach (REQ-0014): stock it for today.
func add_chunk(key: Vector2i, field: RiverField, area: Rect2) -> void:
	if _stocker != null:
		_stocker.add(key, field, area)
		_add_fish(_stocker.plans_for(key, conditions, day_seed))


## A chunk went out of reach: its fish go too (the hooked one stays on the line).
func drop_chunk(key: Vector2i) -> void:
	if _stocker == null:
		return
	var area := _stocker.area_of(key)
	fish.assign(fish.filter(func(f: Fish) -> bool: return f == hooked or not area.has_point(f.lie)))
	_stocker.remove(key)


func _add_fish(plans: Array[FishPlan]) -> void:
	for p in plans:
		fish.append(Fish.from_plan(p, _rng))


## Carries the day on from the section the angler left (REQ-0014), before
## this one joins the tree: the same day and weather, tackle, catches and
## caught fish.
func take_session(from: Node) -> void:
	fixed_seed = from.day_seed
	fixed_conditions = from.conditions
	tackle = from.tackle
	catches = from.catches
	caught_log = from.caught_log


## New slot or weather, same water (REQ-0008): fish stay; hatch and activity change.
func set_conditions(c: Conditions) -> void:
	conditions = c
	FishGenerator.refresh_activity(_generator, fish, c)
	conditions_changed.emit(c)


## The tied-on fly, or null when the rod throws none in the box.
func current_fly() -> FlyPattern:
	return tackle.fly()


func can_pick_up() -> bool:
	return phase != Phase.FIGHT


## False while fishing with no fly this rod can throw. Practice casts anyway.
func can_cast() -> bool:
	return not enabled or current_fly() != null


## Where the line ends, in screen pixels: the fish while fighting, otherwise the fly.
func line_target() -> Vector2:
	if phase == Phase.FIGHT and hooked != null:
		return WorldScale.vec_to_px(hooked.pos)
	return WorldScale.vec_to_px(drift.fly) if phase == Phase.DRIFT else _cast.fly_pos


func debug_lines() -> PackedStringArray:
	var lines := PackedStringArray()
	match phase:
		Phase.DRIFT:
			lines.append("drift  drag %.2f  slip %.1f m/s  bow %.1f m" % [drift.drag, drift.slip, drift.bow()])
		Phase.FIGHT:
			lines.append("fight  tension %.2f  stamina %.2f  %s" % [fight.tension, fight.stamina, "RUN" if fight.running else "rest"])
	var states := PackedStringArray()
	for f in fish:
		states.append("%s:%s" % [String(f.species.id).left(3), Fish.State.keys()[f.state].left(4).to_lower()])
	lines.append(" ".join(states))
	lines.append_array(FishGenerator.describe_day(_generator, conditions, day_seed, weather))
	lines.append("bites  %s" % take_rules.display_name)
	lines.append("line out  %.1f m" % drift.line_length)
	return lines


func _process(delta: float) -> void:
	_time += delta
	var stick := Controls.rod_vector()
	_gestures.update(_time, stick)
	stick = stick.rotated(-_facing())  # the fight's: as the angler sees it, facing the water

	if Input.is_action_just_pressed(Controls.CHANGE_FLY):
		_change_tackle(false)
	if Input.is_action_just_pressed(Controls.CHANGE_ROD):
		_change_tackle(true)
	if Input.is_action_just_pressed(Controls.CAST_BACK) and not can_cast():
		_cast.show_message("No fly in the box suits the %s. Change rod (L2 / R)." % tackle.rod().display_name, 0.3)

	match phase:
		Phase.DRIFT:
			_update_drift(delta)
		Phase.REEL:
			_update_reel(delta)
		Phase.FIGHT:
			if Input.is_action_pressed(Controls.INTERACT) and stick.length() < 0.5:
				stick = Vector2(0, -1)
			_update_fight(delta, stick)

	var on_water := phase == Phase.DRIFT and not _fly_taken and enabled
	for f in fish:
		if f == hooked:
			continue
		_on_fish_event(f, f.update(delta, drift.fly, on_water))
	_card_at = FishingHud.card_since(_card_lines, _card_at, _time, not _cast.allows_walking() or Controls.move_vector() != Vector2.ZERO)
	queue_redraw()
	_hud.queue_redraw()


## Y cycles flies and L2 rods (Tackle), only while the line is reeled in.
func _change_tackle(rod: bool) -> void:
	if _cast.model.state != CastModel.State.IDLE:
		var first := "Land the fish" if phase == Phase.FIGHT else "Reel in first (B / Circle / Backspace)"
		_cast.show_message("%s to change %s." % [first, "rods" if rod else "flies"], 0.5)
		return
	var text := tackle.cycle_rod() if rod else tackle.cycle_fly()
	_cast.model.rod = tackle.rod()
	_cast.show_message(text, 1.0 if current_fly() != null else 0.3)


# --- Drift -----------------------------------------------------------------

func _on_landed(_presentation: String, _quality: float) -> void:
	var at := WorldScale.vec_to_m(_cast.fly_pos)
	if not enabled or not _river.is_water(at):
		return
	drift.start(_tip_m(), at)  # before the phase: until then the rod points at this landing
	phase = Phase.DRIFT
	_fly_taken = false
	var presentation: String = _cast.model.presentation
	_landed_at = at
	_landed_presentation = presentation
	for f in fish:
		f.reset_pass()
	_cast.show_message("%s landing." % presentation, _cast.model.last_cast_quality)


## Each fish the fly drifts past rolls once per pass.
func _watch_passes(delta: float) -> void:
	if _fly_taken or not enabled:  # practice switched on mid-drift
		return
	for f in fish:
		if f == hooked or not f.watch_pass(drift.fly, drift.slip, take_rules.window(), delta):
			continue
		var odds := take_rules.pass_odds(f, _landed_at, _landed_presentation, f.pass_worst_slip, current_fly())
		f.roll(odds.chance, take_rules.rise_delay())
		_show_odds(odds.text)


func _show_odds(text: String) -> void:
	_odds_text = text
	_odds_at = _time


func _update_drift(delta: float) -> void:
	if _cast.model.state != CastModel.State.LANDED:
		_end_drift()  # picked up for another cast, or reeled in
		return
	drift.tip = _tip_m()
	drift.downstream = _river.downstream_at(drift.belly)  # the water that bows the line; it turns on a bend
	if (_gestures.looped or Input.is_action_just_pressed(Controls.MEND)) and not _fly_taken:
		drift.mend()
		if drift.over_mended:
			_cast.show_message("Mended too soon. The fly skated.", 0.3)
		elif drift.fed > 0.0:
			_cast.show_message("Mend +%.1f m (%.1f m out)" % [drift.fed, drift.line_length], 1.0)
		else:
			_cast.show_message("Mend. No more line to feed.", 1.0)
	drift.update(delta, _river.flow_at)
	if drift.washed_up(delta, _river.is_water(drift.fly)):
		_cast.show_message("Washed up. Reel in: B / Circle / Backspace.", 0.3)
	_cast.fly_pos = WorldScale.vec_to_px(drift.fly)
	_cast.model.line_out = clampf(drift.tip.distance_to(drift.fly), _cast.tuning.line_start, _cast.model.max_line(_cast.tuning.line_max))
	_watch_passes(delta)

	if _gestures.flicked or (_fly_taken and _gestures.raised) or Input.is_action_just_pressed(Controls.INTERACT):
		_try_set()
		if phase != Phase.DRIFT:
			return
	if not _stream.in_play(WorldScale.vec_to_px(drift.fly)):
		_cast.reel_in_line("Drift's done. Reeled in.")
		_end_drift()


## The fly is leaving the water: any fish that was after it, or had it, lets go.
func _end_drift(next := Phase.NONE) -> void:
	phase = next
	_fly_taken = false
	drift.drag = 0.0
	for f in fish:
		f.let_go()


## The rod snaps up whatever happens. Hook a fish and the fight starts;
## otherwise the fly rips off the water and the line reels in.
func _try_set() -> void:
	_set_at = _time
	Controls.rumble(0.15, 0.0, 0.06)
	_burst(WorldScale.vec_to_px(drift.fly), 6.0)
	for f in fish:
		if f.state != Fish.State.RISING and f.state != Fish.State.TAKEN:
			continue
		match f.try_set():
			Fish.SetResult.HOOKED:
				_start_fight(f)
				return
			Fish.SetResult.TOO_EARLY:
				_cast.show_message("Too soon! You pulled it away from the fish.", 0.2)
			Fish.SetResult.TOO_LATE:
				_cast.show_message("Too late. It spat the fly.", 0.3)
		_end_drift(Phase.REEL)
		return
	_cast.show_message("Nothing there. Reeling in.", 0.6)
	_end_drift(Phase.REEL)


func _update_reel(delta: float) -> void:
	if _cast.model.state != CastModel.State.LANDED:
		phase = Phase.NONE  # picked straight up into another cast
		return
	if _time - _set_at < REEL_DELAY:
		return
	var tip := _tip_m()
	drift.fly = drift.fly.move_toward(tip, REEL_SPEED * delta)
	_cast.fly_pos = WorldScale.vec_to_px(drift.fly)
	if drift.fly.distance_to(tip) < REEL_DONE:
		_cast.reel_in_line("")
		phase = Phase.NONE


## While the hook-set animation plays: the rod's direction (it snaps sideways and
## downstream in a sweep set, then settles part way). ZERO when it isn't playing.
func hook_set_pose() -> Vector2:
	var t := (_time - _set_at) / SET_ANIM_TIME
	if t < 0.0 or t > 1.0:
		return Vector2.ZERO
	var k := t / 0.3 if t < 0.3 else lerpf(1.0, 0.45, (t - 0.3) / 0.7)
	return Vector2(0.0, -1.0).slerp(Vector2(0.95, -0.3).normalized(), clampf(k, 0.0, 1.0)).rotated(_facing())


## Which way the angler faces, from straight up the screen (fixed while line is out).
func _facing() -> float:
	return _cast.model.facing_angle


func _on_fish_event(f: Fish, event: StringName) -> void:
	match event:
		&"take":
			_fly_taken = true
			_ring_at(f.pos, _time)
			Controls.rumble(0.25, 0.0, 0.08)
		&"spat":
			_fly_taken = false
			_cast.show_message("Too late. It spat the fly.", 0.3)
		&"dimple":
			_ring_at(f.lie, _time - 0.3)
		&"rising":
			_cast.show_message("Here it comes...", 1.0)


# --- Fight -----------------------------------------------------------------

func _start_fight(f: Fish) -> void:
	phase = Phase.FIGHT
	hooked = f
	var line := drift.fly - WorldScale.vec_to_m(_stream.rest_hand_position())
	var rod_load := FightModel.load_for(tackle.rod(), f.length_in)
	fight = FightModel.new(f.species, maxf(line.length() - _rod_m(), 0.0), line.angle() - _facing(), _rng, rod_load)
	if rod_load > 1.0:
		_cast.show_message("Fish on! A lot of fish for a %d-weight. Go easy." % tackle.rod().weight, 0.3)
	else:
		_cast.show_message("Fish on! Hold A / Cross / Space or push the stick.", 1.0)
	Controls.rumble(0.3, 0.8, 0.25)


func _update_fight(delta: float, stick: Vector2) -> void:
	var was_running := fight.running
	var result := fight.update(delta, stick, func(angle: float, out: float) -> bool: return _river.is_water(_fish_at(angle, out)))
	hooked.pos = hooked.pos.move_toward(_fish_position(), FISH_SPEED * delta)
	_cast.fly_pos = WorldScale.vec_to_px(hooked.pos)
	if fight.running and not was_running:
		_cast.show_message("It's running! Ease off.", 0.5)
		Controls.rumble(0.2, 0.6, 0.3)
	elif fight.tension > 0.8:
		Controls.rumble(0.0, 0.3 * fight.tension, 0.05)
	if fight.running and _rng.randf() < delta * 6.0:
		_burst(WorldScale.vec_to_px(hooked.pos), 4.0)

	match result:
		FightModel.Result.LANDED:
			_land_fish()
		FightModel.Result.SNAPPED:
			_end_fight("It took all your line. Pull harder." if fight.ran_out() else "Snap! Too much pressure broke the tippet.", 0.0)
			Controls.rumble(0.8, 0.0, 0.15)
		FightModel.Result.THREW_HOOK:
			_end_fight("Slack line. It threw the hook.", 0.2)


## Where the hooked fish is (m), kept on screen and in the water.
func _fish_position() -> Vector2:
	var p := WorldScale.vec_to_px(_fish_at(fight.angle, fight.distance))
	return WorldScale.vec_to_m(_stream.keep_in_water(p, WorldScale.vec_to_px(hooked.pos)))


## A place in the fight (FightModel's angle and distance) in the world (m). It hangs
## off his hand, not the rod tip, so snapping the rod up doesn't fling the fish.
func _fish_at(angle: float, out: float) -> Vector2:
	return WorldScale.vec_to_m(_stream.rest_hand_position()) + Vector2.from_angle(angle + _facing()) * (out + _rod_m())


func _rod_m() -> float:
	return WorldScale.to_m(_stream.ROD_LENGTH)


## The rod tip in metres.
func _tip_m() -> Vector2:
	return WorldScale.vec_to_m(_stream.rod_tip())


## A rise ring at a world position (m).
func _ring_at(at: Vector2, start: float) -> void:
	var p := WorldScale.vec_to_px(at)
	_rings.append(Vector3(p.x, p.y, start))


func _land_fish() -> void:
	var record := {"species": hooked.species, "length_in": hooked.length_in, "fly": current_fly()}
	catches.append(record)
	if _generator != null:
		caught_log.mark(_generator.stretch, hooked.lie, day_seed)
	_card_lines = FishingHud.card_lines(hooked, current_fly())
	_card_at = _time
	Controls.rumble(0.4, 0.4, 0.12)
	_end_fight("Landed it! Released to fight another day.", 1.0, true)


func _end_fight(message: String, quality: float, landed := false) -> void:
	hooked.leave(landed)
	hooked = null
	fight = null
	phase = Phase.NONE
	_cast.reel_in_line("")
	_cast.show_message(message, quality)


# --- Drawing ---------------------------------------------------------------

func _burst(at: Vector2, size: float) -> void:
	_rings.append(Vector3(at.x, at.y, _time - (1.0 - size / 14.0) * FishView.RING_SECONDS * 0.5))


func _draw() -> void:
	_fly_view.clear()
	for f in fish:
		if f != hooked:
			_draw_fish(f)
	var tip: Vector2 = _stream.rod_tip()
	match phase:
		Phase.DRIFT:
			_draw_drift(tip)
		Phase.FIGHT:
			_draw_fight(tip)
		Phase.REEL:
			var fly_px: Vector2 = _stream.pixel_at(drift.fly)
			draw_line(tip.floor() + Vector2(0.5, 0.5), fly_px.floor() + Vector2(0.5, 0.5), LineView.COL_LINE, 1.0)
			_draw_fly(fly_px)
		Phase.NONE:
			if _cast.model.state == CastModel.State.LANDED:
				LineView.curve(self, tip, (tip + _cast.fly_pos) * 0.5, _cast.fly_pos)
				_draw_fly(_cast.fly_pos)
	_rings = FishView.rings(self, _rings, _time)


func _draw_hud() -> void:
	var view: Vector2 = _stream.VIEW
	_box_view.show_box(tackle, view)  # fly box, bottom left
	FishingHud.draw_log(_hud, view, catches, _generator.stretch if _generator else null)
	if phase == Phase.FIGHT:
		FishingHud.draw_fight_meter(_hud, view, fight)
	else:
		FishingHud.draw_odds(_hud, view, _odds_text, _time - _odds_at)
	FishingHud.draw_card(_hud, view, _card_lines, _time - _card_at)


## Fish under the surface are hidden: the only sign of one is its rise rings,
## and the fish itself shows only while it has the fly at the surface.
## (The read-the-water debug view still marks every lie.)
func _draw_fish(f: Fish) -> void:
	if f.state != Fish.State.TAKEN:
		return
	FishView.holding(self, WorldScale.vec_to_px(f.pos), _river.flow_at(f.lie), f.species.color)


func _draw_drift(tip: Vector2) -> void:
	var fly_px: Vector2 = _stream.pixel_at(drift.fly)
	LineView.curve(self, tip, WorldScale.vec_to_px(drift.belly), fly_px)
	if not _fly_taken:
		LineView.wake(self, fly_px, drift.drag if drift.ashore == 0.0 else 0.0, drift.belly - drift.fly)
		_draw_fly(fly_px)


func _draw_fly(p: Vector2) -> void:
	_fly_view.show_fly(current_fly(), p, _stream.rod_tip() - p)  # head up the line, at the angler


func _draw_fight(tip: Vector2) -> void:
	var fish_px: Vector2 = _stream.pixel_at(hooked.pos)
	LineView.fighting(self, tip, fish_px, fight.tension)
	FishView.hooked(self, fish_px, fight.heading() + _facing(), hooked.species.color)
