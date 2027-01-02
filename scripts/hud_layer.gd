class_name HudLayer
extends CanvasLayer
## The layer the HUD is drawn on: fixed on screen, above the weather's light,
## rain and clouds (the Weather layer, 5) so text reads the same at night and
## in a storm, and below the debug overlay (10).
##
## A node with HUD to draw calls add_to() once and paints on the page it gets
## back, from the page's draw signal, in screen pixels:
##   _hud = HudLayer.add_to(self, _draw_hud)
## and calls _hud.queue_redraw() each frame.

const LAYER := 7

## The least a message stays up; a long one stays as long as it takes to read.
const MESSAGE_SECONDS := 1.8
## Characters a second people read comfortably while watching something else:
## what film subtitles are timed to.
const READING_SPEED := 17.0
const FADE_SECONDS := 0.4
const COL_TEXT := Color("f4efe0")
const COL_TEXT_GOOD := Color("b8e68f")
const COL_TEXT_BAD := Color("f2a65a")


## Adds a HUD layer to `parent` and returns its page; `painter` draws on it.
static func add_to(parent: Node, painter: Callable) -> Node2D:
	var hud := HudLayer.new()
	hud.layer = LAYER
	parent.add_child(hud)
	var page := Node2D.new()
	page.draw.connect(painter)
	hud.add_child(page)
	return page


## How long (s) words need to stay up: `least`, or the time it takes to read them.
static func reading_seconds(characters: int, least: float) -> float:
	return maxf(least, characters / READING_SPEED)


## The coaching line at the bottom of the screen. `age` is seconds since it
## was said; quality 0 to 1 picks its colour.
static func draw_message(ci: CanvasItem, view: Vector2, text: String, quality: float, age: float) -> void:
	var left := reading_seconds(text.length(), MESSAGE_SECONDS) - age
	if left < 0.0 or text == "":
		return
	var col := COL_TEXT_GOOD if quality >= 0.85 else (COL_TEXT if quality >= 0.5 else COL_TEXT_BAD)
	col.a = clampf(left / FADE_SECONDS, 0.0, 1.0)
	var font := ThemeDB.fallback_font
	var width := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 8).x
	var pos := Vector2(roundf((view.x - width) * 0.5), view.y - 24)
	ci.draw_rect(Rect2(pos + Vector2(-3, -8), Vector2(width + 6, 10)), Color(0, 0, 0, 0.5 * col.a))
	ci.draw_string(font, pos, text, HORIZONTAL_ALIGNMENT_LEFT, -1, 8, col)
