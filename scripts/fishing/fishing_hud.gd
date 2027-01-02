class_name FishingHud
extends Node2D
## The fishing HUD's drawing (architecture step A): the catch count, the fight
## meter, the last roll's odds and the catch card. A view helper: each function
## draws onto the canvas item it is given, in screen pixels, from values the
## fishing controller hands it, so the controller keeps one _draw_hud() and the
## HUD is one page on its HudLayer, above the weather. Never instanced.

const CARD_SECONDS := 3.5  # the least the catch card stays up; see card_since()
const ODDS_SECONDS := 3.0  # how long the last roll's odds stay on screen

const COL_PANEL := Color(0, 0, 0, 0.55)
const COL_TEXT := Color("f4efe0")
const COL_DIM := Color(0.96, 0.94, 0.88, 0.6)
const COL_TITLE := Color("f2c35a")
const COL_BAR_BG := Color(1, 1, 1, 0.15)
const COL_TENSION_OK := Color("8fd16a")
const COL_TENSION_HIGH := Color("f2c35a")
const COL_TENSION_DANGER := Color("e8553a")
const COL_STAMINA := Color("6ec3e0")


## How many species are in `catches`, and how many there are to catch: every
## species in the stretch's spawn table, plus any caught somewhere else.
static func species_tally(catches: Array[Dictionary], stretch: Stretch) -> Vector2i:
	var known := {}
	for c in catches:
		known[c.species.id] = true
	var caught := known.size()
	for entry in (stretch.spawn if stretch != null else []):
		if entry != null and entry.species != null:
			known[entry.species.id] = true
	return Vector2i(caught, known.size())


## Catch log, bottom right: how many landed, and how many of the river's
## species when there's more than one.
static func draw_log(ci: CanvasItem, view: Vector2, catches: Array[Dictionary], stretch: Stretch) -> void:
	var species := species_tally(catches, stretch)
	var font := ThemeDB.fallback_font
	var log_text := "%d caught" % catches.size()
	if species.y > 1:
		log_text += "  %d/%d species" % [species.x, species.y]
	var w := font.get_string_size(log_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 8).x
	var log_box := Rect2(view.x - w - 10, view.y - 17, w + 6, 13)
	ci.draw_rect(log_box, COL_PANEL)
	ci.draw_string(font, log_box.position + Vector2(3, 10), log_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 8, COL_TEXT)


## Tension and stamina bars, top centre, while fighting.
static func draw_fight_meter(ci: CanvasItem, view: Vector2, fight: FightModel) -> void:
	var font := ThemeDB.fallback_font
	var bar := Rect2(roundf(view.x * 0.5 - 50), 4, 100, 5)
	ci.draw_rect(bar.grow(2), COL_PANEL)
	ci.draw_rect(bar, COL_BAR_BG)
	var col := COL_TENSION_OK
	if fight.tension > 0.85:
		col = COL_TENSION_DANGER
	elif fight.tension > 0.6:
		col = COL_TENSION_HIGH
	ci.draw_rect(Rect2(bar.position, Vector2(roundf(bar.size.x * clampf(fight.tension, 0, 1)), bar.size.y)), col)
	var stamina := Rect2(bar.position + Vector2(0, 7), Vector2(roundf(bar.size.x * fight.stamina), 2))
	ci.draw_rect(stamina, COL_STAMINA)
	ci.draw_string(font, bar.position + Vector2(bar.size.x + 5, 6), "tension", HORIZONTAL_ALIGNMENT_LEFT, -1, 8, COL_TEXT)


## The last roll's odds, top centre, so the rules are never hidden. `age` is
## seconds since the roll.
static func draw_odds(ci: CanvasItem, view: Vector2, text: String, age: float) -> void:
	if age > ODDS_SECONDS or text == "":
		return
	var font := ThemeDB.fallback_font
	var alpha := clampf((ODDS_SECONDS - age) / 0.4, 0.0, 1.0)
	var width := minf(font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 8).x, view.x - 16)
	var lines := ceili(font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 8).x / (view.x - 16))
	var rect := Rect2(roundf((view.x - width) * 0.5) - 3, 2, width + 6, 10 * lines + 1)
	ci.draw_rect(rect, Color(COL_PANEL, COL_PANEL.a * alpha))
	ci.draw_multiline_string(font, rect.position + Vector2(3, 9), text, HORIZONTAL_ALIGNMENT_LEFT,
		width, 8, lines, Color(COL_TEXT, alpha))


## What the catch card says about `fish`, caught on `fly`.
static func card_lines(fish: Fish, fly: FlyPattern) -> PackedStringArray:
	return PackedStringArray([fish.species.display_name,
		"%.1f in  on %s" % [fish.length_in, fly.name_with_article()], fish.species.description])


## How long (s) the catch card stays up if he stands still: time to read it all.
static func card_seconds(lines: PackedStringArray) -> float:
	return HudLayer.reading_seconds("".join(lines).length(), CARD_SECONDS)


## When the card counts as having gone up, `since` unless it's in the way: past
## CARD_SECONDS, one still up starts to fade as soon as he walks or casts (`busy`).
static func card_since(lines: PackedStringArray, since: float, now: float, busy: bool) -> float:
	var fading := now - (card_seconds(lines) - HudLayer.FADE_SECONDS)
	return minf(since, fading) if busy and now - since > CARD_SECONDS else since


## The catch card: species, size and fly, and the species' description.
## `age` is seconds since the catch.
static func draw_card(ci: CanvasItem, view: Vector2, lines: PackedStringArray, age: float) -> void:
	var left := card_seconds(lines) - age
	if left < 0.0 or lines.is_empty():
		return
	var font := ThemeDB.fallback_font
	var text_w := view.x - 92
	var words := font.get_multiline_string_size(lines[2], HORIZONTAL_ALIGNMENT_LEFT, text_w, 8)
	var rect := Rect2(40, 66, view.x - 80, 30 + words.y)  # as tall as the description needs
	var alpha := clampf(left / HudLayer.FADE_SECONDS, 0.0, 1.0)
	ci.draw_rect(rect, Color(0.08, 0.1, 0.09, 0.85 * alpha))
	ci.draw_rect(rect, Color(COL_TEXT, 0.6 * alpha), false, 1.0)
	ci.draw_string(font, rect.position + Vector2(6, 12), lines[0], HORIZONTAL_ALIGNMENT_LEFT, -1, 8, Color(COL_TITLE, alpha))
	ci.draw_string(font, rect.position + Vector2(6, 22), lines[1], HORIZONTAL_ALIGNMENT_LEFT, -1, 8, Color(COL_TEXT, alpha))
	ci.draw_multiline_string(font, rect.position + Vector2(6, 33), lines[2], HORIZONTAL_ALIGNMENT_LEFT,
		text_w, 8, -1, Color(COL_DIM, COL_DIM.a * alpha))
