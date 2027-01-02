extends SceneTree
## What passes over and under the footbridge: the line on the water, the fly and
## the fish go under the deck, the angler and a line in the air go over it.
## Run: godot --headless --path . --script res://tests/bridge_layers_test.gd

var _failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var world: Node = (load("res://scenes/world.tscn") as PackedScene).instantiate()
	root.add_child(world)
	await process_frame
	var stream: Node = world.section
	var cast: Node = stream.get_node(^"Cast")
	var fishing: Node = stream.fishing()
	var angler: AnglerView = stream._angler
	var view: RiverView = stream._view
	var bridge: Bridge
	for f: RiverFeature in stream.stretch.features:
		bridge = f as Bridge if f is Bridge else bridge
	_check(bridge != null, "the Upper Fall has a bridge")
	var mid := WorldScale.vec_to_px(bridge.a.lerp(bridge.b, 0.5))
	_check(stream.under_deck(mid) and not stream.under_deck(mid + Vector2(0, 60)), "the deck hides only what is under it")

	# He starts on the bank below the bridge.
	await process_frame
	_check(not stream.under_deck(stream.angler_pos), "he starts on the bank")
	var deck := _z(view.decks)
	_check(_z(fishing) > _z(view) and _z(fishing) < deck, "the line on the water, the fly and the fish pass under the deck")
	_check(_z(angler) > deck, "the angler stands over the deck")
	_check(_z(cast) > deck, "a line in the air goes over the deck")
	_check(_z(stream.get_node(^"Practice")) > deck, "the practice marks show over the deck")
	_check(_z(stream.get_node(^"Grass")._front) > _z(angler), "the grass at his feet still hides them")

	# On the deck his line hangs over its edge.
	stream.angler_pos = mid
	await process_frame
	await process_frame
	_check(stream.under_deck(stream.angler_pos) and _z(fishing) > deck, "his line goes over the deck he stands on")

	# A landing under the deck makes no splash on the planks.
	cast._rings.clear()
	cast._flight_to = mid
	cast._on_landed("Fair", 0.7)
	_check(cast._rings.is_empty(), "no splash on the planks")
	cast._flight_to = mid + Vector2(0, 60)
	cast._on_landed("Fair", 0.7)
	_check(cast._rings.size() == 1, "a splash on open water")

	world.queue_free()
	await process_frame
	print("Bridge layers tests passed." if _failures == 0 else "%d bridge layers tests FAILED." % _failures)
	quit(1 if _failures > 0 else 0)


## Its layer on the canvas, parents and all.
func _z(item: Node) -> int:
	var z := 0
	while item is CanvasItem:
		z += item.z_index
		item = item.get_parent()
	return z


func _check(ok: bool, what: String) -> void:
	if not ok:
		_failures += 1
		printerr("FAIL: ", what)
