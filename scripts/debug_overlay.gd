extends Control
## Debug overlays. Select/View (Create on a PS5 pad, F1 on keyboard) cycles:
## hidden -> controller view -> read-the-water view -> water types view ->
## grass view -> hidden. Starts hidden.
##
## Controller view:
## The top strip is a 2 second timeline of the L and R bumpers, which is how
## we'll tune the back cast / forward cast rhythm on a real Steam Deck. It also
## shows how long each bumper was last held and how long they overlapped.
## Opening it gives a short rumble, to check the pad's haptics.
##
## Read-the-water view draws the river field the fly drifts on: current arrows
## (longer and whiter is faster), the thalweg (deepest, fastest line), seams
## (where the speed changes sharply), green cells where a trout would hold, and
## a white ring where each trout is actually holding.
##
## Water types view tints the water by the kind an angler would name it
## (REQ-0010: riffle, run, pool, tail-out, pocket, seam, eddy), with a key, and
## labels each trout's lie with its water.
##
## Grass view (REQ-0012) draws nothing here: the GrassView shows its variant and
## the wind, and R2 / F2 steps the grass variants instead of the weather looks.

const HISTORY_SECONDS := 2.0
const FONT_SIZE := 8

const COL_PANEL := Color(0, 0, 0, 0.55)
const COL_R := Color("f2a65a")
const COL_L := Color("6ec3e0")
const COL_OFF := Color(1, 1, 1, 0.15)
const COL_TEXT := Color("f4efe0")
const COL_SLOW := Color("3a6fd8")
const COL_FAST := Color("f4efe0")
const COL_THALWEG := Color("f2c35a")
const COL_SEAM := Color("f2a65a")
const COL_LIE := Color("8fd16a")
const COL_REST := Color("6ec3e0")
const ARROW_GRID := 12.0
## Water types view: a colour per WaterTypeRules.WaterType, in enum order.
const COL_TYPES: Array[Color] = [
	Color("e8d36a"), Color("6f9fd8"), Color("2a3f9a"), Color("3fa7a0"),
	Color("f2a65a"), Color("d86ad0"), Color("e0503c"),
]

enum View { HIDDEN, CONTROLS, WATER, TYPES, GRASS }

## The view changed. main.tscn tells the weather view, whose debug key steps
## through its versions while any view is open.
signal view_changed(view: int)

var view := View.HIDDEN

var _time := 0.0
## Resting lies for the read-the-water view and the water types view's maps, per
## field on screen (RiverField -> RestingLies / WaterTypes), scored as each shows.
var _resting := {}
var _types := {}
var _history: Array[Vector3] = []  # x = time, y = R held, z = L held
var _r_down_at := -1.0
var _l_down_at := -1.0
var _overlap_start := -1.0
var _last_r_ms := 0
var _last_l_ms := 0
var _last_overlap_ms := 0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(Controls.TOGGLE_DEBUG):
		view = ((view + 1) % View.size()) as View
		visible = view != View.HIDDEN
		view_changed.emit(view)
		if view == View.CONTROLS:
			Controls.rumble(0.3, 0.7, 0.15)  # rumble test


func _process(delta: float) -> void:
	_time += delta
	var r := Input.is_action_pressed(Controls.CAST_BACK)
	var l := Input.is_action_pressed(Controls.CAST_FORWARD)
	_track(r, l)
	_history.append(Vector3(_time, 1.0 if r else 0.0, 1.0 if l else 0.0))
	while not _history.is_empty() and _history[0].x < _time - HISTORY_SECONDS:
		_history.pop_front()
	if visible:
		queue_redraw()


func _track(r: bool, l: bool) -> void:
	if r and _r_down_at < 0.0:
		_r_down_at = _time
	elif not r and _r_down_at >= 0.0:
		_last_r_ms = int((_time - _r_down_at) * 1000.0)
		_r_down_at = -1.0
	if l and _l_down_at < 0.0:
		_l_down_at = _time
	elif not l and _l_down_at >= 0.0:
		_last_l_ms = int((_time - _l_down_at) * 1000.0)
		_l_down_at = -1.0
	var both := r and l
	if both and _overlap_start < 0.0:
		_overlap_start = _time
	elif not both and _overlap_start >= 0.0:
		_last_overlap_ms = int((_time - _overlap_start) * 1000.0)
		_overlap_start = -1.0


func _draw() -> void:
	if view == View.WATER:
		_draw_water()
		return
	if view == View.TYPES:
		_draw_types()
		return
	if view == View.GRASS:
		return
	var font := ThemeDB.fallback_font
	var w := size.x

	# Bumper timeline
	var strip := Rect2(4, 4, w - 8, 26)
	draw_rect(strip, COL_PANEL)
	var lane_x := strip.position.x + 14
	var lane_w := strip.size.x - 18
	draw_string(font, Vector2(strip.position.x + 3, 14), "L", HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE, COL_R)
	draw_string(font, Vector2(strip.position.x + 3, 26), "R", HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE, COL_L)
	draw_rect(Rect2(lane_x, 8, lane_w, 7), COL_OFF)
	draw_rect(Rect2(lane_x, 19, lane_w, 7), COL_OFF)
	for i in range(1, _history.size()):
		var a := _history[i - 1]
		var b := _history[i]
		var x0 := lane_x + lane_w * (1.0 - (_time - a.x) / HISTORY_SECONDS)
		var x1 := lane_x + lane_w * (1.0 - (_time - b.x) / HISTORY_SECONDS)
		var seg := maxf(x1 - x0, 1.0)
		if b.y > 0.5:
			draw_rect(Rect2(x0, 8, seg, 7), COL_R)
		if b.z > 0.5:
			draw_rect(Rect2(x0, 19, seg, 7), COL_L)

	# Readouts
	var lines := PackedStringArray()
	var cast := get_tree().get_first_node_in_group(&"cast")
	if cast != null:
		lines = cast.debug_lines()
	var section := get_tree().get_first_node_in_group(&"stream")
	if section != null and section.has_method(&"debug_lines"):
		lines.append_array(section.debug_lines())
	var fishing := get_tree().get_first_node_in_group(&"fishing")
	if fishing != null:
		lines.append_array(fishing.debug_lines())
	var info := Rect2(4, 33, 150, 30 + 9 * lines.size())
	draw_rect(info, COL_PANEL)
	draw_string(font, Vector2(8, 42), "L held %d ms   R held %d ms" % [_last_r_ms, _last_l_ms],
		HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE, COL_TEXT)
	draw_string(font, Vector2(8, 51), "L/R overlap %d ms" % _last_overlap_ms,
		HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE, COL_TEXT)
	draw_string(font, Vector2(8, 60), "%s  %d fps" % [Controls.pad_name().left(22), Engine.get_frames_per_second()],
		HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE, COL_TEXT)
	for i in lines.size():
		draw_string(font, Vector2(8, 69 + 9 * i), lines[i], HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE, COL_TEXT)

	# Sticks
	_draw_stick(Vector2(20, size.y - 20), Controls.move_vector(), "move")
	_draw_stick(Vector2(w - 20, size.y - 20), Controls.rod_vector(), "rod")


func _draw_stick(center: Vector2, value: Vector2, label: String) -> void:
	var radius := 12.0
	draw_circle(center, radius + 2, COL_PANEL)
	draw_arc(center, radius, 0, TAU, 24, COL_OFF, 1.0)
	draw_circle(center + value * radius, 2.5, COL_TEXT)
	draw_string(ThemeDB.fallback_font, center + Vector2(-radius, -radius - 4), label,
		HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE, COL_TEXT)


func _draw_water() -> void:
	var stream := get_tree().get_first_node_in_group(&"stream")
	if stream == null:
		return
	# The river works in metres; this view draws in pixels. It sits on its own
	# canvas layer, so world drawing is shifted by the camera, and only the
	# cells on screen are drawn.
	var river: RiverField = stream.river
	var origin: Vector2 = stream.screen_origin() if stream.has_method(&"screen_origin") else Vector2.ZERO
	var cell := Vector2.ONE * WorldScale.to_px(RiverField.CELL)
	draw_set_transform(-origin)

	var fields := _fields_on_screen(river, origin)
	_forget(_resting, fields)
	for part in fields:
		var field: RiverField = part[0]
		var r := _cells(field, part[1])
		if not _resting.has(field):
			_resting[field] = RestingLies.new(field)
		var rest: PackedFloat32Array = _resting[field].rest
		for j in range(r.position.y, r.end.y):
			for i in range(r.position.x, r.end.x):
				var idx := j * field.cols + i
				var c := WorldScale.vec_to_px(field.cell_pos(i, j))
				# Feeding lies: green, brighter where a fish would hold.
				if field.lie[idx] > 0.15:
					draw_rect(Rect2(c - cell * 0.5, cell), Color(COL_LIE, 0.2 + 0.6 * field.lie[idx]))
				# Resting lies (REQ-0011): blue, deep slow water with cover.
				if rest[idx] > 0.15 and rest[idx] > field.lie[idx]:
					draw_rect(Rect2(c - cell * 0.5, cell), Color(COL_REST, 0.2 + 0.6 * rest[idx]))
				# Seams: orange dots where the speed changes sharply.
				if i % 2 == 0 and j % 2 == 0 and field.seam[idx] > 0.55:
					draw_rect(Rect2(c, Vector2.ONE), COL_SEAM)

	# Thalweg: dotted line along the deepest, fastest water.
	for k in river.thalweg.size():
		var tp := WorldScale.vec_to_px(river.thalweg[k])
		if Rect2(origin, size).grow(4).has_point(tp):
			draw_rect(Rect2(tp.round(), Vector2(2, 1)), COL_THALWEG)

	# Current arrows, on a grid fixed to the world.
	var y := floorf(origin.y / ARROW_GRID) * ARROW_GRID + ARROW_GRID * 0.5
	while y < origin.y + size.y:
		var x := floorf(origin.x / ARROW_GRID) * ARROW_GRID + ARROW_GRID * 0.5
		while x < origin.x + size.x:
			var p := Vector2(x, y)
			var v := WorldScale.vec_to_px(river.flow_at(WorldScale.vec_to_m(p)))
			var speed := v.length()
			if speed > 0.5:
				var dir := v / speed
				var tip := p + dir * clampf(speed * 0.18, 1.5, 9.0)
				var col := COL_SLOW.lerp(COL_FAST, clampf(speed / WorldScale.to_px(RiverField.WATER_SPEED), 0.0, 1.0))
				draw_line(p, tip, col, 1.0)
				draw_rect(Rect2(tip.floor(), Vector2.ONE), col)
				draw_rect(Rect2((tip - dir * 1.5 + dir.orthogonal()).floor(), Vector2.ONE), col)
				draw_rect(Rect2((tip - dir * 1.5 - dir.orthogonal()).floor(), Vector2.ONE), col)
			x += ARROW_GRID
		y += ARROW_GRID

	# Where each trout is holding.
	var fishing := get_tree().get_first_node_in_group(&"fishing")
	if fishing != null:
		for f in fishing.fish:
			if f.state != Fish.State.CAUGHT:
				draw_arc(WorldScale.vec_to_px(f.lie), 3.5, 0.0, TAU, 12, COL_FAST, 1.0)
	draw_set_transform(Vector2.ZERO)

	# Key, and what the water is doing under the fly.
	var font := ThemeDB.fallback_font
	var fly_line := ""
	if fishing != null and fishing.phase == 1:  # drifting
		var fly: Vector2 = fishing.drift.fly
		fly_line = "fly lane %.1f m/s  seam %.1f  lie %.1f  rest %.1f" % [
			river.flow_at(fly).length(), river.seam_at(fly), river.lie_at(fly),
			_rest_at(fields, fly)]
	var panel := Rect2(4, 4, 208, 22 if fly_line.is_empty() else 31)
	draw_rect(panel, COL_PANEL)
	draw_string(font, Vector2(8, 12), "READ THE WATER", HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE, COL_TEXT)
	draw_string(font, Vector2(132, 12), "F1 / View: hide", HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE, Color(COL_TEXT, 0.6))
	draw_string(font, Vector2(8, 21), "current", HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE, COL_FAST)
	draw_string(font, Vector2(48, 21), "thalweg", HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE, COL_THALWEG)
	draw_string(font, Vector2(92, 21), "seams", HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE, COL_SEAM)
	draw_string(font, Vector2(126, 21), "feeding", HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE, COL_LIE)
	draw_string(font, Vector2(166, 21), "resting", HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE, COL_REST)
	if not fly_line.is_empty():
		draw_string(font, Vector2(8, 30), fly_line, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE, COL_TEXT)


func _draw_types() -> void:
	var stream := get_tree().get_first_node_in_group(&"stream")
	if stream == null:
		return
	var river: RiverField = stream.river
	var origin: Vector2 = stream.screen_origin() if stream.has_method(&"screen_origin") else Vector2.ZERO
	# Every other cell is plenty to read the water and keeps the view cheap.
	var step := 2
	var block := Vector2.ONE * WorldScale.to_px(RiverField.CELL * step)
	draw_set_transform(-origin)
	var fields := _fields_on_screen(river, origin)
	_forget(_types, fields)
	for part in fields:
		var field: RiverField = part[0]
		var r := _cells(field, part[1])
		if not _types.has(field):
			_types[field] = WaterTypes.classify(field, WaterTypeRules.shared())
		var types: WaterTypes = _types[field]
		for j in range(r.position.y - r.position.y % step, r.end.y, step):
			for i in range(r.position.x - r.position.x % step, r.end.x, step):
				var t := types.cells[j * field.cols + i]
				if t != 255:
					draw_rect(Rect2(WorldScale.vec_to_px(field.cell_pos(i, j)) - block * 0.5, block), Color(COL_TYPES[t], 0.55))
	var font := ThemeDB.fallback_font
	var fishing := get_tree().get_first_node_in_group(&"fishing")
	if fishing != null:
		for f in fishing.fish:
			if f.state != Fish.State.CAUGHT:
				var at := WorldScale.vec_to_px(f.lie)
				draw_arc(at, 3.5, 0.0, TAU, 12, COL_FAST, 1.0)
				var part := _part_at(fields, f.lie)
				if part.is_empty():
					continue  # off screen
				draw_string(font, at + Vector2(5, 3), WaterTypeRules.label(_types[part[0]].type_at(f.lie)),
					HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE, COL_FAST)
	draw_set_transform(Vector2.ZERO)
	draw_rect(Rect2(4, 4, 250, 22), COL_PANEL)
	draw_string(font, Vector2(8, 12), "WATER TYPES", HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE, COL_TEXT)
	draw_string(font, Vector2(174, 12), "F1 / View: hide", HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE, Color(COL_TEXT, 0.6))
	var x := 8.0
	for t in WaterTypeRules.LABELS.size():
		var name := WaterTypeRules.LABELS[t]
		draw_string(font, Vector2(x, 21), name, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE, COL_TYPES[t].lightened(0.2))
		x += font.get_string_size(name, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE).x + 6.0


## The river fields on screen, each with the part of the world (m) it speaks
## for: the whole river, or a section's built chunks (REQ-0014), whose layers
## live in each chunk's own field.
func _fields_on_screen(river: RiverField, origin: Vector2) -> Array:
	var seen := Rect2(WorldScale.vec_to_m(origin), WorldScale.vec_to_m(size))
	if not river is SectionField:
		return [[river, seen]]
	var section := river as SectionField
	var out := []
	for key: Vector2i in section.built_keys():
		var part := section.chunk_rect(key).intersection(seen)
		if part.has_area():
			out.append([section.chunk(key), part])
	return out


## The cells of `field` covering `area` (m): first cell and how many.
func _cells(field: RiverField, area: Rect2) -> Rect2i:
	var at := Vector2(field.left, field.top)
	var from := Vector2i(((area.position - at) / RiverField.CELL).floor()).clamp(Vector2i.ZERO, Vector2i(field.cols, field.rows))
	var to := Vector2i(((area.end - at) / RiverField.CELL).ceil()).clamp(Vector2i.ZERO, Vector2i(field.cols, field.rows))
	return Rect2i(from, to - from)


## The [field, area] in `fields` holding p (m), or an empty array.
func _part_at(fields: Array, p: Vector2) -> Array:
	for part in fields:
		if (part[1] as Rect2).has_point(p):
			return part
	return []


func _rest_at(fields: Array, p: Vector2) -> float:
	var part := _part_at(fields, p)
	return _resting[part[0]].rest_at(p) if not part.is_empty() else 0.0


## Drops cached maps for fields that have left the screen.
func _forget(cache: Dictionary, fields: Array) -> void:
	for field in cache.keys():
		if not fields.any(func(part: Array) -> bool: return part[0] == field):
			cache.erase(field)
