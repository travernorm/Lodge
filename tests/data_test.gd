extends SceneTree
## Headless contract tests across file sets: data files, the scene that wires
## them up, and the input map. These catch a change in one place (a renamed fly,
## a new rule set, a new action) that something elsewhere still depends on.
##   godot --headless --path . --script res://tests/data_test.gd
##
## Every file in data/insects, data/tackle/flies, data/tackle/rods, data/fish,
## data/cast_rules and data/take_rules is checked, so new data is covered
## without touching this file. data/catalog.tres must list exactly the fish,
## fly, rod, insect and stretch files on disk.

const VIEW := Rect2(0, 0, 320, 200)

var _failures := 0
var _main: Node


func _initialize() -> void:
	_main = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	var insects := _load_dir("res://data/insects", "Insect")
	var flies := _load_dir("res://data/tackle/flies", "FlyPattern")
	var rods := _load_dir("res://data/tackle/rods", "FlyRod")
	var fish := _load_dir("res://data/fish", "FishSpecies")
	var rules := _load_dir("res://data/cast_rules", "CastRules")
	_test_insects(insects)
	_test_flies(flies)
	_test_rods(rods, flies)
	_test_fish(fish, flies)
	_test_diets(fish, flies, insects)
	_test_cast_rules(rules)
	_test_scene_wiring(flies, fish, rules)
	_test_input_parity()
	_test_stretches(fish, insects)
	_test_calendar(fish)
	_test_water_types(fish)
	_test_climates(_load_dir("res://data/climates", "Climate"))
	_test_take_rules()
	_test_water_looks()
	_test_weather_looks(_load_dir("res://data/weather_looks", "WeatherLook"))
	_test_grass_looks(_load_dir("res://data/grass_looks", "GrassLook"))
	_test_cast_looks(_load_dir("res://data/cast_looks", "CastLook"))
	_test_bank_looks(_load_dir("res://data/bank_looks", "BankLook"))
	_test_rivers(_load_dir("res://data/rivers", "River"))
	_test_catalog(flies, fish, insects, _load_dir("res://data/stretches", "Stretch"), rods)
	_main.free()
	if _failures == 0:
		print("Data tests passed.")
		quit(0)
	else:
		printerr("%d data test(s) failed." % _failures)
		quit(1)


## Loads every .tres in a folder and checks it is the expected class.
## Returns {path: resource}.
func _load_dir(dir: String, class_label: String) -> Dictionary:
	var out := {}
	var files := DirAccess.get_files_at(dir)
	_check(files.size() > 0, "%s has data files" % dir)
	for file in files:
		if not file.ends_with(".tres"):
			continue
		var path := dir.path_join(file)
		var res := load(path)
		var ok: bool = res != null and _inherits(res.get_script(), class_label)
		_check(ok, "%s loads as a %s" % [path.trim_prefix("res://"), class_label])
		if ok:
			out[path] = res
	return out


func _inherits(script: Script, class_label: String) -> bool:
	while script != null:
		if script.get_global_name() == class_label:
			return true
		script = script.get_base_script()
	return false


func _test_flies(flies: Dictionary) -> void:
	var ids := {}
	for path in flies:
		var fly: FlyPattern = flies[path]
		var stem: String = path.get_file().get_basename()
		_check(String(fly.id) == stem, "fly %s: id matches its file name (%s)" % [stem, fly.id])
		_check(fly.display_name != "", "fly %s: has a display name" % stem)
		_check(not ids.has(fly.id), "fly %s: id is unique" % stem)
		ids[fly.id] = true
		_check(fly.fly_type in FlyPattern.Type.values(), "fly %s: fly_type is Dry, Nymph or Streamer" % stem)
		if fly.sprite_sheet != null:
			var sheet := fly.sprite_sheet
			_check(sheet.get_width() == sheet.get_height() * FlyView.VIEWS,
				"fly %s: sprite_sheet is %d square views in a row" % [stem, FlyView.VIEWS])


## Rods (REQ-0005): valid numbers, and the first rod in the catalog (the one
## you start with) throws some fly in the box, so the game starts fishable.
func _test_rods(rods: Dictionary, flies: Dictionary) -> void:
	var ids := {}
	for path in rods:
		var rod: FlyRod = rods[path]
		var stem: String = path.get_file().get_basename()
		_check(String(rod.id) == stem, "rod %s: id matches its file name (%s)" % [stem, rod.id])
		_check(rod.display_name != "", "rod %s: has a display name" % stem)
		_check(not ids.has(rod.id), "rod %s: id is unique" % stem)
		ids[rod.id] = true
		_check(rod.fly_types > 0 and rod.fly_types < (1 << FlyPattern.Type.size()), "rod %s: throws at least one fly type" % stem)
		_check(rod.max_line_m > CastRules.SHORT_MAX and rod.max_line_m <= 17.5, "rod %s: longest line is past Short and at most 17.5 m (%.2f)" % [stem, rod.max_line_m])
		_check(rod.forgiveness >= 0.5 and rod.forgiveness <= 2.0, "rod %s: forgiveness is in [0.5, 2]" % stem)
		_check(rod.rated_length_in > 0.0, "rod %s: rated for some fish" % stem)
	var cat := load(Catalog.PATH) as Catalog
	var first: FlyRod = cat.rods[0] if cat != null and not cat.rods.is_empty() else null
	var fishable := false
	for path in flies:
		fishable = fishable or (first != null and first.throws(flies[path]))
	_check(fishable, "rods: the starting rod (%s) throws a fly in data/tackle/flies" % (first.id if first != null else "none"))


func _test_fish(fish: Dictionary, _flies: Dictionary) -> void:
	var river: RiverField = _main.river
	var ids := {}
	for path in fish:
		var sp: FishSpecies = fish[path]
		var stem: String = path.get_file().get_basename()
		_check(String(sp.id) == stem, "fish %s: id matches its file name (%s)" % [stem, sp.id])
		_check(sp.display_name != "", "fish %s: has a display name" % stem)
		_check(not ids.has(sp.id), "fish %s: id is unique" % stem)
		ids[sp.id] = true
		_check(sp.bite_chance > 0.0 and sp.bite_chance <= 1.0, "fish %s: bite_chance is in (0, 1]" % stem)
		_check(sp.set_min < sp.set_max, "fish %s: hook-set window is valid" % stem)
		_check(sp.min_length_in <= sp.max_length_in, "fish %s: length range is valid" % stem)


func _test_insects(insects: Dictionary) -> void:
	var ids := {}
	for path in insects:
		var bug: Insect = insects[path]
		var stem: String = path.get_file().get_basename()
		_check(String(bug.id) == stem, "insect %s: id matches its file name (%s)" % [stem, bug.id])
		_check(bug.display_name != "" and bug.kind != "", "insect %s: has a display name and a kind" % stem)
		_check(not ids.has(bug.id), "insect %s: id is unique" % stem)
		ids[bug.id] = true


## Flies, diets and insects agree: every fly imitates real bugs, every diet
## names real bugs with weights in [0, 1], and every fish has a fly in
## data/tackle/flies that it fully wants, so there's always a right answer.
func _test_diets(fish: Dictionary, flies: Dictionary, insects: Dictionary) -> void:
	var insect_ids := {}
	for path in insects:
		insect_ids[insects[path].id] = true
	for path in flies:
		var fly: FlyPattern = flies[path]
		var stem: String = path.get_file().get_basename()
		_check(fly.imitates.size() > 0, "fly %s: imitates at least one insect" % stem)
		for bug in fly.imitates:
			_check(bug != null and insects.has(bug.resource_path), "fly %s: imitates a data/insects file (%s)" % [stem, _path(bug)])
	for path in fish:
		var sp: FishSpecies = fish[path]
		var stem: String = path.get_file().get_basename()
		_check(sp.selectivity >= 0.0 and sp.selectivity <= 1.0, "fish %s: selectivity is in [0, 1]" % stem)
		_check(sp.diet.size() > 0, "fish %s: eats something" % stem)
		var eaten := {}
		for entry in sp.diet:
			var bug: Insect = entry.insect if entry != null else null
			_check(bug != null and insects.has(bug.resource_path), "fish %s: diet entry is a data/insects file (%s)" % [stem, _path(bug)])
			if bug == null:
				continue
			_check(not eaten.has(bug.id), "fish %s: %s is in its diet once" % [stem, bug.id])
			eaten[bug.id] = true
			_check(entry.weight >= 0.0 and entry.weight <= 1.0, "fish %s: diet weight for %s is in [0, 1]" % [stem, bug.id])
		var has_answer := false
		for fpath in flies:
			if sp.fly_match(flies[fpath]) >= 1.0 - 0.0001:
				has_answer = true
		_check(has_answer, "fish %s: some fly in data/tackle/flies fully matches its diet" % stem)


func _water_cells(river: RiverField, area: Rect2) -> int:
	var n := 0
	var y := area.position.y
	while y <= area.end.y:
		var x := area.position.x
		while x <= area.end.x:
			if river.is_water(Vector2(x, y)):
				n += 1
			x += 0.5
		y += 0.5
	return n


func _test_cast_rules(rules: Dictionary) -> void:
	var names := {}
	for path in rules:
		var r: CastRules = rules[path]
		var stem: String = path.get_file().get_basename()
		_check(r.display_name != "", "rules %s: has a display name" % stem)
		_check(r.description != "", "rules %s: has a description for practice mode" % stem)
		_check(not names.has(r.display_name), "rules %s: display name is unique" % stem)
		names[r.display_name] = true
	_check(load("res://data/cast_tuning.tres") is CastTuning, "data/cast_tuning.tres loads as CastTuning")


## The scene's lists point at data that exists, and every rule set file can be
## reached in game.
func _test_scene_wiring(flies: Dictionary, fish: Dictionary, rules: Dictionary) -> void:
	var fishing := _main.get_node_or_null(^"Fishing")
	var practice := _main.get_node_or_null(^"Practice")
	var cast := _main.get_node_or_null(^"Cast")
	_check(fishing != null and practice != null and cast != null, "scene: Cast, Fishing and Practice nodes exist")
	if fishing == null or practice == null or cast == null:
		return
	_check(fishing.tackle.flies.size() > 0 and fishing.current_fly() != null, "scene: the fly box isn't empty and a fly is tied on")
	for fly in fishing.tackle.flies:
		_check(fly != null and flies.has(fly.resource_path), "scene: fly box entry %s is a data/tackle/flies file" % _path(fly))
	var stretch: Stretch = _main.stretch
	_check(stretch != null and stretch.fish_count() > 0 and not stretch.spawn.is_empty(), "scene: the stretch's spawn table stocks the stream")
	for entry in (stretch.spawn if stretch != null else []):
		var sp: FishSpecies = entry.species if entry != null else null
		_check(sp != null and fish.has(sp.resource_path), "scene: spawn table species %s is a data/fish file" % _path(sp))
	var in_chassis := {}
	for r in practice.chassis:
		_check(r != null and rules.has(r.resource_path), "scene: chassis entry %s is a data/cast_rules file" % _path(r))
		if r != null:
			in_chassis[r.resource_path] = true
	for path in rules:
		_check(in_chassis.has(path), "scene: %s is in the Practice chassis (or players can't pick it)" % path.trim_prefix("res://"))
	_check(cast.rules != null and in_chassis.has(cast.rules.resource_path), "scene: the default rule set is in the chassis")


## The bite rules file loads, has a name and description, valid numbers, and is
## the one the fishing controller uses. Drift past is the only bite rules.
func _test_take_rules() -> void:
	var rules := _load_dir("res://data/take_rules", "DriftPastRules")
	var names := {}
	for path in rules:
		var r: DriftPastRules = rules[path]
		var stem: String = path.get_file().get_basename()
		_check(r.display_name != "" and r.description != "", "bite rules %s: has a name and description" % stem)
		_check(not names.has(r.display_name), "bite rules %s: display name is unique" % stem)
		names[r.display_name] = true
		_check(r.window_m > 0.0 and r.slip_full > r.slip_free, "bite rules %s: window and slip limits are valid" % stem)
		_check(is_equal_approx(r.lane_share + r.delicate_share + r.drift_share, 1.0),
			"bite rules %s: lane, delicate and drift shares add up to 1" % stem)
	var fishing := _main.get_node_or_null(^"Fishing")
	if fishing == null:
		return
	var r: DriftPastRules = fishing.take_rules
	_check(r != null and rules.has(r.resource_path), "scene: the bite rules are a data/take_rules file (%s)" % _path(r))
	_check(rules.size() == 1, "bite rules: Drift past is the only bite rules file (%d found)" % rules.size())


## Every action works on both a controller and a keyboard, every action the code
## names exists, and nothing else claims the same button or key.
func _test_input_parity() -> void:
	var actions := []
	for prop in ProjectSettings.get_property_list():
		var name: String = prop.name
		if name.begins_with("input/") and not name.begins_with("input/ui_"):
			actions.append(name.trim_prefix("input/"))
	_check(actions.size() > 0, "input: project.godot defines actions")
	var keys := {}
	var buttons := {}
	for action in actions:
		var has_key := false
		var has_pad := false
		for e in InputMap.action_get_events(action):
			if e is InputEventKey:
				has_key = true
				var k: String = OS.get_keycode_string(e.physical_keycode)
				_check(not keys.has(k), "input: key %s is bound once (%s, %s)" % [k, keys.get(k, "-"), action])
				keys[k] = action
			elif e is InputEventJoypadButton:
				has_pad = true
				var b := "button %d" % e.button_index
				_check(not buttons.has(b), "input: pad %s is bound once (%s, %s)" % [b, buttons.get(b, "-"), action])
				buttons[b] = action
			elif e is InputEventJoypadMotion:
				has_pad = true
				var a := "axis %d %s" % [e.axis, "+" if e.axis_value > 0 else "-"]
				_check(not buttons.has(a), "input: pad %s is bound once (%s, %s)" % [a, buttons.get(a, "-"), action])
				buttons[a] = action
		_check(has_key, "input: %s has a keyboard key" % action)
		_check(has_pad, "input: %s has a controller binding" % action)
	var controls: Dictionary = (load("res://scripts/controls.gd") as Script).get_script_constant_map()
	for c in controls:
		if controls[c] is StringName:
			_check(InputMap.has_action(controls[c]), "input: Controls.%s (%s) is in the input map" % [c, controls[c]])


## Every stretch: a river that crosses the map, the angler on dry land, every
## feature in the river, and trout that are real species.
func _test_stretches(fish: Dictionary, insects: Dictionary) -> void:
	var stretches := _load_dir("res://data/stretches", "Stretch")
	_check(not stretches.is_empty(), "there is at least one stretch")
	for path in stretches:
		var st: Stretch = stretches[path]
		var stem: String = path.get_file().get_basename()
		_check(st.centreline.size() >= 4, "stretch %s: centreline has at least 4 points" % stem)
		_check(st.half_width > 1.0, "stretch %s: river is wider than 2 m" % stem)
		_check(st.depth_keys.size() >= 2 and st.depth_keys[0].x <= 0.0 and st.depth_keys[-1].x >= 1.0,
			"stretch %s: depth keys run from 0 to 1" % stem)
		var f := RiverField.new()
		f.build_stretch(st)
		_check(not f.is_water(st.angler_start), "stretch %s: the angler starts on dry land" % stem)
		for n in st.features.size():
			var feat: RiverFeature = st.features[n]
			_check(feat != null, "stretch %s: feature %d isn't empty" % [stem, n])
			if feat == null:
				continue
			var pts := feat.river_points()
			var in_river := pts.is_empty()
			for q in pts:
				in_river = in_river or f.is_water(q)
			_check(in_river, "stretch %s: feature %d (%s) is in the river" % [stem, n, feat.get_script().get_global_name()])
		_check(not st.spawn.is_empty(), "stretch %s: its spawn table stocks fish" % stem)
		for entry in st.spawn:
			var sp: FishSpecies = entry.species if entry != null else null
			_check(sp != null and fish.has(sp.resource_path), "stretch %s: spawn entry %s is in data/fish" % [stem, sp.id if sp != null else "?"])
			_check(entry != null and entry.abundance > 0.0 and entry.abundance <= 1.0, "stretch %s: spawn entry %s has an abundance in (0, 1]" % [stem, sp.id if sp != null else "?"])
			_check(entry == null or _window_ok(entry.window), "stretch %s: spawn entry %s has a valid season window" % [stem, sp.id if sp != null else "?"])
		var seen := {}
		for entry in st.spawn:
			if entry != null and entry.species != null:
				_check(not seen.has(entry.species), "stretch %s: %s appears once in the spawn table" % [stem, entry.species.id])
				seen[entry.species] = true
		_check(st.fish_per_100m > 0.0 and st.fish_count() > 0, "stretch %s: fish_per_100m stocks at least one fish" % stem)
		for n in st.hatches.size():
			var h: HatchEntry = st.hatches[n]
			_check(h != null and h.insect != null and insects.has(h.insect.resource_path),
				"stretch %s: hatch %d is a bug in data/insects" % [stem, n])
			_check(h == null or (_window_ok(h.window) and h.slots != 0 and h.weathers != 0),
				"stretch %s: hatch %d has a valid window, slots and weathers" % [stem, n])


## A season window, if there is one, has days 1 to 30.
func _window_ok(w: SeasonWindow) -> bool:
	return w == null or (w.from_day >= 1 and w.from_day <= 30 and w.to_day >= 1 and w.to_day <= 30)


## Water types (REQ-0010): the rules file loads with sane thresholds, and every
## habitat line names a real type, once per species, with a weight in 0..1.
func _test_water_types(fish: Dictionary) -> void:
	var r := load(WaterTypeRules.PATH) as WaterTypeRules
	_check(r != null, "data/water_types.tres loads as WaterTypeRules")
	if r == null:
		return
	_check(r.riffle_depth < r.pool_depth and r.tail_min_depth < r.pool_depth,
		"water types: riffles and tail-outs are shallower than pools")
	_check(r.pocket_reach > 0.0 and r.tail_look > 0.0 and r.tail_reach > 0.0, "water types: reaches are positive")
	for id in fish:
		var seen := {}
		for e in fish[id].habitat:
			_check(e != null and e.type >= 0 and e.type < WaterTypeRules.WaterType.size(), "%s: habitat names a water type" % id)
			_check(e == null or not seen.has(e.type), "%s: each water type once in its habitat" % id)
			_check(e == null or (e.weight >= 0.0 and e.weight <= 1.0), "%s: habitat weight in 0..1" % id)
			if e != null:
				seen[e.type] = true


## The calendar (REQ-0007): one number per season, slot and weather in each
## list, and each season's weather odds add up to 1. The hatch flags name the
## slots and weathers in the calendar's order.
func _test_calendar(fish: Dictionary) -> void:
	var cal := load("res://data/calendar.tres") as Calendar
	_check(cal != null, "data/calendar.tres loads as a Calendar")
	if cal == null:
		return
	_check(cal.slot_drop.size() == Calendar.Slot.size() and cal.slot_activity.size() == Calendar.Slot.size(), "calendar: a number per slot")
	_check(cal.weather_activity.size() == Calendar.Weather.size(), "calendar: a number per weather")
	for prop in HatchEntry.new().get_property_list():
		if prop.name == "slots":
			_check(prop.hint_string.split(",").size() == Calendar.Slot.size(), "hatch slots: one flag per calendar slot")
		elif prop.name == "weathers":
			_check(prop.hint_string.split(",").size() == Calendar.Weather.size(), "hatch weathers: one flag per calendar weather")
	for path in fish:
		var sp: FishSpecies = fish[path]
		_check(sp.water_min_f <= sp.water_max_f, "fish %s: water range runs cold to warm" % sp.id)


## Every climate (REQ-0008): a whole-band temperature range per season, odds
## per season that add up to 1, persistence from 0 to 1, a number per weather,
## intensity ranges inside 0 to 1, a storm slot, and storm flags that name the
## calendar's slots in order. The fishing node's climate is one of them.
func _test_climates(climates: Dictionary) -> void:
	_check(not climates.is_empty(), "there is at least one climate in data/climates")
	var seasons := Calendar.Season.size()
	var weathers := Calendar.Weather.size()
	for path in climates:
		var cl: Climate = climates[path]
		var stem: String = path.get_file().get_basename()
		_check(cl.high_min_f.size() == seasons and cl.high_max_f.size() == seasons and cl.persistence.size() == seasons,
			"climate %s: a temperature range and a persistence per season" % stem)
		for i in mini(seasons, mini(cl.high_min_f.size(), mini(cl.high_max_f.size(), cl.persistence.size()))):
			_check(cl.high_min_f[i] <= cl.high_max_f[i] and cl.high_min_f[i] % 10 == 0 and cl.high_max_f[i] % 10 == 0,
				"climate %s: season %d's highs are whole bands, low to high" % [stem, i])
			_check(cl.persistence[i] >= 0.0 and cl.persistence[i] <= 1.0, "climate %s: season %d's persistence is 0 to 1" % [stem, i])
			var odds := cl.weather_odds(i)
			var total := 0.0
			for p in odds:
				total += p
			_check(odds.size() == weathers and absf(total - 1.0) < 0.001, "climate %s: season %d's weather odds add up to 1" % [stem, i])
		var per_weather := cl.weather_drop.size() == weathers and cl.intensity_min.size() == weathers and cl.intensity_max.size() == weathers
		_check(per_weather, "climate %s: a drop and an intensity range per weather" % stem)
		for w in (weathers if per_weather else 0):
			_check(cl.intensity_min[w] >= 0.0 and cl.intensity_min[w] <= cl.intensity_max[w] and cl.intensity_max[w] <= 1.0,
				"climate %s: weather %d's intensity range is inside 0 to 1" % [stem, w])
		_check(cl.storm_slots != 0 and cl.before_storm != Calendar.Weather.STORM,
			"climate %s: storms hit in some slot, and before_storm isn't a storm" % stem)
	for prop in Climate.new().get_property_list():
		if prop.name == "storm_slots":
			_check(prop.hint_string.split(",").size() == Calendar.Slot.size(), "climate storm slots: one flag per calendar slot")
	var fishing := _main.find_child("Fishing", true, false)
	_check(fishing != null and fishing.climate != null and climates.has(fishing.climate.resource_path),
		"scene: the fishing node's climate is a data/climates file")


## Every water look has all three textures, and they're square, so they tile.
## The scene's water view uses a look from data/looks.
func _test_water_looks() -> void:
	var looks := _load_dir("res://data/looks", "WaterLook")
	_check(not looks.is_empty(), "there is at least one water look")
	for path in looks:
		var look: WaterLook = looks[path]
		var stem: String = path.get_file().get_basename()
		_check(look.is_complete(), "look %s: deep, mid and white textures are set" % stem)
		for t in [look.deep, look.mid, look.white]:
			if t != null:
				_check(t.get_width() == t.get_height() and t.get_width() >= 16,
					"look %s: %s is square and at least 16 px" % [stem, _path(t)])
	var water := _main.get_node_or_null(^"Water") as WaterView
	_check(water != null, "scene: Main has a Water view")
	if water != null:
		_check(water.look != null and looks.has(water.look.resource_path),
			"scene: the water look is a data/looks file (%s)" % _path(water.look))


## Every cast look keeps its stops in order, and the scene's cast node uses one.
func _test_cast_looks(looks: Dictionary) -> void:
	_check(not looks.is_empty(), "there is at least one cast look")
	for path in looks:
		var look: CastLook = looks[path]
		var stem: String = path.get_file().get_basename()
		_check(look.back_stop_deg < look.forward_stop_deg, "cast look %s: the back stop is behind the forward stop" % stem)
		_check(look.forward_stop_deg <= look.follow_through_deg, "cast look %s: the follow-through is at or below the forward stop" % stem)
		_check(not look.snap_angles_deg.is_empty(), "cast look %s: version B has angles to snap to" % stem)
		_check(not look.line_lags_s.is_empty() and look.line_lag_index >= 0 and look.line_lag_index < look.line_lags_s.size(),
			"cast look %s: C starts on one of its line lags" % stem)
		for lag in look.line_lags_s:
			_check(lag >= 0.0 and lag < 0.3, "cast look %s: line lag %.2f s is between 0 and 0.3 s" % [stem, lag])
	var cast := _main.get_node_or_null(^"Cast")
	_check(cast != null, "scene: Main has a Cast node")
	if cast != null:
		_check(cast.look != null and looks.has(cast.look.resource_path),
			"scene: the cast look is a data/cast_looks file (%s)" % _path(cast.look))


## data/catalog.tres lists every fish, fly, rod, insect and stretch file exactly
## once, and nothing else, so the game sees all the content (REQ-0004 C1).
func _test_catalog(flies: Dictionary, fish: Dictionary, insects: Dictionary, stretches: Dictionary, rods: Dictionary) -> void:
	var cat := load(Catalog.PATH) as Catalog
	_check(cat != null, "catalog: %s loads as a Catalog" % Catalog.PATH)
	if cat == null:
		return
	var fix := "Run tools/build_catalog.gd and commit data/catalog.tres."
	for pair in [["flies", flies], ["rods", rods], ["fish", fish], ["insects", insects], ["stretches", stretches]]:
		var listed := {}
		for res in cat.get(pair[0]):
			_check(res != null, "catalog: no empty %s entries" % pair[0])
			if res == null:
				continue
			_check(not listed.has(res.resource_path), "catalog: %s is listed once" % _path(res))
			listed[res.resource_path] = true
			_check(pair[1].has(res.resource_path), "catalog: %s is a file in its data folder. %s" % [_path(res), fix])
		for path in pair[1]:
			_check(listed.has(path), "catalog: lists %s. %s" % [path.trim_prefix("res://"), fix])


func _path(res: Resource) -> String:
	return res.resource_path.trim_prefix("res://") if res != null else "<null>"


func _check(ok: bool, label: String) -> void:
	if ok:
		print("  ok    ", label)
	else:
		_failures += 1
		printerr("  FAIL  ", label)


## Every weather look has a style for each weather and a grade for each slot,
## within the drop cap; the scene's weather view uses one (REQ-0009).
func _test_weather_looks(looks: Dictionary) -> void:
	for path in looks:
		var look: WeatherLook = looks[path]
		var stem: String = path.get_file().get_basename()
		_check(look.is_complete(), "weather look %s: a style per weather, a tint and brightness per slot" % stem)
		for w in Calendar.Weather.size():
			var st := look.style(w as Calendar.Weather)
			if st != null:
				_check(st.fall_amount <= WeatherMix.MAX_FALL, "weather look %s: %s has at most %d drops" % [stem, Calendar.Weather.keys()[w], WeatherMix.MAX_FALL])
	var view := _main.get_node_or_null(^"Weather/WeatherView") as WeatherView
	_check(view != null, "scene: Main has a Weather/WeatherView")
	if view != null:
		_check(view.look != null and looks.has(view.look.resource_path),
			"scene: the weather look is a data/weather_looks file (%s)" % _path(view.look))


## Every bank look has sane widths, a face strip that fits its height and no
## see-through colours; the scene's bank uses one (REQ-0013).
func _test_bank_looks(looks: Dictionary) -> void:
	_check(not looks.is_empty(), "bank looks: data/bank_looks has a look")
	for path in looks:
		var look: BankLook = looks[path]
		var stem: String = path.get_file().get_basename()
		_check(look.cut_bend_full > look.cut_bend_start, "bank look %s: the face reaches full height past where it starts" % stem)
		_check(look.face_height_m <= BankView.FACE_RANGE and look.gravel_width_m + look.point_bar_m <= BankView.SHORE_RANGE,
			"bank look %s: face and gravel fit the baked ranges" % stem)
		_check(look.sand_width_m < look.gravel_width_m, "bank look %s: the sand fringe is narrower than the gravel" % stem)
		var opaque := true
		for c in [look.wet_tint, look.gravel_tint, look.sand_tint, look.ground_tint, look.tuft_tint]:
			opaque = opaque and c.a == 1.0
		_check(opaque, "bank look %s: colours are opaque" % stem)
		if look.cut_bank != null:
			_check(look.cut_bank.get_height() > 0 and look.cut_bank.get_width() >= look.cut_bank.get_height(),
				"bank look %s: the cut bank is a strip, wider than tall" % stem)
	var view := _main.get_node_or_null(^"Bank") as BankView
	_check(view != null, "scene: Main has a Bank node")
	if view != null:
		_check(view.look != null and looks.has(view.look.resource_path),
			"scene: the bank look is a data/bank_looks file (%s)" % _path(view.look))
		_check(view.show_behind_parent, "scene: the bank draws behind the stream scene, under logs and the angler")


## Every grass look has a wind for each weather, a storm the strongest, sane
## push numbers and real sprites in its slots; the scene's grass uses one
## (REQ-0012).
func _test_grass_looks(looks: Dictionary) -> void:
	_check(not looks.is_empty(), "grass looks: data/grass_looks has a look")
	for path in looks:
		var look: GrassLook = looks[path]
		var stem: String = path.get_file().get_basename()
		var winds := look.wind_by_weather
		_check(winds.size() == Calendar.Weather.size(), "grass look %s: a wind for each weather" % stem)
		var in_range := true
		for w in winds:
			in_range = in_range and w >= 0.0 and w <= 1.0
		_check(in_range, "grass look %s: winds are 0 to 1" % stem)
		if winds.size() == Calendar.Weather.size():
			_check(winds[Calendar.Weather.STORM] >= Array(winds).max(),
				"grass look %s: a storm blows hardest" % stem)
		_check(look.push_radius_m > 0.0 and look.spring_seconds > 0.0 and look.height_m > 0.0,
			"grass look %s: push radius, spring time and height are positive" % stem)
		_check(not look.clumps.has(null), "grass look %s: no empty clump sprite slots" % stem)
	var view := _main.get_node_or_null(^"Grass") as GrassView
	_check(view != null, "scene: Main has a Grass node")
	if view != null:
		_check(view.look != null and looks.has(view.look.resource_path),
			"scene: the grass look is a data/grass_looks file (%s)" % _path(view.look))


## Rivers and the world map (REQ-0014): every section and link loads, each
## exit is at the edge of its own section, and each arrival is somewhere the
## angler can stand, clear of the exits there (or he'd bounce straight back).
func _test_rivers(rivers: Dictionary) -> void:
	var world := load("res://data/world.tres") as WorldMap
	_check(world != null and world.start != null, "data/world.tres loads with a starting section")
	if world == null:
		return
	_check(world.river_of(world.start) != null, "the starting section is in one of the world's rivers")
	for path: String in rivers:
		var r: River = rivers[path]
		_check(r in world.rivers, "%s is on the world map" % path.trim_prefix("res://"))
		_check(not r.sections.is_empty() and r.display_name != "", "%s has a name and sections" % path.trim_prefix("res://"))
		for st in r.sections:
			_check(st.display_name != "", "%s: every section has a display name" % path.trim_prefix("res://"))
		for link in r.links:
			var name := "%s: %s to %s" % [path.trim_prefix("res://"), link.from.display_name, link.to.display_name]
			_check(link.from in r.sections and link.to in r.sections, name + " joins two of its sections")
			var map := Rect2(Vector2.ZERO, link.from.size_m)
			_check(link.exit.has_area() and map.encloses(link.exit) and not map.grow(-3.0).encloses(link.exit),
				name + ": the exit is a band at the edge of the map")
			var field: RiverField
			if link.to.streamed:
				field = SectionField.new()
				(field as SectionField).setup(link.to)
			else:
				field = RiverField.new()
				field.build_stretch(link.to)
			_check(Footing.can_stand(field, link.arrive_at), name + ": he arrives on dry land")
			_check(r.links_from(link.to).all(func(back: SectionLink) -> bool: return not back.exit.grow(2.0).has_point(link.arrive_at)),
				name + ": he arrives clear of the exits there")
