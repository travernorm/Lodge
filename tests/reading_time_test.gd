extends SceneTree
## Headless tests: words on screen stay up long enough to read, and the catch
## card gets out of the way when he walks or casts.
##   godot --headless --fixed-fps 60 --path . --script res://tests/reading_time_test.gd

## The slowest pace we ask anyone to read at (characters a second).
const COMFORTABLE := 18.0

var _failures := 0
var _main: Node
var _cast: Node
var _fishing: Node


func _initialize() -> void:
	_test_messages()
	_test_card_since()
	_run.call_deferred()


func _test_messages() -> void:
	var short := "Delicate landing."
	_check(is_equal_approx(HudLayer.reading_seconds(short.length(), HudLayer.MESSAGE_SECONDS), HudLayer.MESSAGE_SECONDS),
		"messages: a short one stays up as long as ever")
	var long := "Held L1 / Q too long. The line ticked the grass behind you."
	var up := HudLayer.reading_seconds(long.length(), HudLayer.MESSAGE_SECONDS)
	_check(long.length() / up <= COMFORTABLE, "messages: a long one stays up long enough to read (%.1f s)" % up)


func _test_card_since() -> void:
	var lines := PackedStringArray(["Redband Rainbow", "11.5 in  on a Parachute Adams", "x".repeat(160)])
	var whole := FishingHud.card_seconds(lines)
	_check(FishingHud.card_since(lines, 10.0, 12.0, true) == 10.0, "card: walking off at once doesn't snatch it away")
	_check(FishingHud.card_since(lines, 10.0, 15.0, false) == 10.0, "card: standing still, it stays")
	var since := FishingHud.card_since(lines, 10.0, 15.0, true)
	_check(is_equal_approx(15.0 - since, whole - HudLayer.FADE_SECONDS), "card: past its time, walking or casting fades it")
	_check(FishingHud.card_since(lines, since, 15.2, true) == since, "card: and the fade runs on, it doesn't start again")


func _run() -> void:
	_main = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(_main)
	await process_frame
	_cast = _main.get_node(^"Cast")
	_fishing = _main.get_node(^"Fishing")
	for species: FishSpecies in Catalog.shared().fish:
		_land(species)
		var words := "".join(_fishing._card_lines)
		var up := FishingHud.card_seconds(_fishing._card_lines)
		_check(words.length() / up <= COMFORTABLE, "card: time to read the %s's (%.1f s)" % [species.display_name, up])
		await _wait(up - 0.6)
		_check(_card_left() > 0.5, "card: and it's still up just before then")

	_land(Catalog.shared().fish[0])
	await _wait(FishingHud.CARD_SECONDS + 0.5)
	Input.action_press(&"move_right")
	await _wait(HudLayer.FADE_SECONDS + 0.1)
	Input.action_release(&"move_right")
	_check(_card_left() < 0.0, "card: walking off puts it away")

	_land(Catalog.shared().fish[0])
	await _wait(FishingHud.CARD_SECONDS + 0.5)
	Input.action_press(&"cast_back")
	await _wait(HudLayer.FADE_SECONDS + 0.1)
	Input.action_release(&"cast_back")
	_check(_card_left() < 0.0, "card: so does a cast")

	_main.queue_free()
	await process_frame
	if _failures == 0:
		print("Reading time tests passed.")
		quit(0)
	else:
		printerr("%d reading time test(s) failed." % _failures)
		quit(1)


## Puts a fish of this species on the line and lands it.
func _land(species: FishSpecies) -> void:
	var f := Fish.new(species, _fishing._rng)
	f.state = Fish.State.HOOKED
	_fishing.hooked = f
	_fishing._land_fish()


## Seconds the card has left on screen.
func _card_left() -> float:
	return FishingHud.card_seconds(_fishing._card_lines) - (_fishing._time - _fishing._card_at)


func _wait(seconds: float) -> void:
	var until: float = _cast._time + seconds
	while _cast._time < until:
		await process_frame


func _check(ok: bool, label: String) -> void:
	if ok:
		print("  ok    ", label)
	else:
		printerr("  FAIL  ", label)
		_failures += 1
