extends SceneTree
## How fights end for different hands, from the real fight rules (FightModel):
## how many fish are landed, how many break off or throw the hook, and how long
## a landed one takes. Open water, no banks. Run it after changing the fight or
## a fish's pull and toughness:
##   godot --headless --path . --script res://tools/fight_odds.gd -- [fights per row]
##
## The hands are a guess at people, not a study of them:
##   hold       full pressure from start to finish (holding A / Space)
##   half       the stick held halfway, never moved
##   feels it   leans in between runs, eases off and pulls sideways on them,
##              0.25 s after each change
##   slow       the same, 0.6 s late
##   taps A     the same with the button: full pressure between runs, let go on
##              them, 0.25 s late
##   backwards  pulls hard on runs and rests between them

const DT := 1.0 / 60.0
const LONGEST := 90.0  # s; a fight still going then counts as neither
const HOOKED_AT := 5.0  # m of line past the rod, a Middle cast
const HANDS := ["hold", "half", "feels it", "slow", "taps A", "backwards"]
const LATE := {"feels it": 0.25, "slow": 0.6, "taps A": 0.25, "backwards": 0.25}


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	var fights := int(args[0]) if args.size() > 0 else 200
	var rod: FlyRod = Catalog.shared().rods[0]
	print("%d fights a row on %s" % [fights, rod.display_name])
	print("  %-22s %6s  %-10s %7s %6s %6s %9s" % ["fish", "inches", "hands", "landed", "broke", "threw", "seconds"])
	for species: FishSpecies in Catalog.shared().fish:
		var sizes: Array[float] = [(species.min_length_in + species.max_length_in) * 0.5, species.max_length_in]
		for inches in sizes:
			for hand: String in HANDS:
				_row(species, inches, rod, hand, fights)
	quit(0)


func _row(species: FishSpecies, inches: float, rod: FlyRod, hand: String, fights: int) -> void:
	var landed := 0
	var broke := 0
	var threw := 0
	var seconds := 0.0
	for n in fights:
		var rng := RandomNumberGenerator.new()
		rng.seed = n + 1
		var fight := FightModel.new(species, HOOKED_AT, -PI / 2.0, rng, FightModel.load_for(rod, inches))
		var t := 0.0
		var result := FightModel.Result.FIGHTING
		var seen: Array[Vector2] = []  # the runs as they happen: x = running, y = which way
		while result == FightModel.Result.FIGHTING and t < LONGEST:
			t += DT
			seen.append(Vector2(1.0 if fight.running else 0.0, fight.run_dir))
			var late := roundi(LATE.get(hand, 0.0) / DT)
			result = fight.update(DT, _stick(hand, seen[maxi(0, seen.size() - 1 - late)]))
		match result:
			FightModel.Result.LANDED:
				landed += 1
				seconds += t
			FightModel.Result.SNAPPED:
				broke += 1
			FightModel.Result.THREW_HOOK:
				threw += 1
	print("  %-22s %6.0f  %-10s %6d%% %5d%% %5d%% %9s" % [species.display_name, inches, hand,
		roundi(100.0 * landed / fights), roundi(100.0 * broke / fights), roundi(100.0 * threw / fights),
		"%.1f" % (seconds / landed) if landed > 0 else "-"])


## The stick for these hands, given the run they are reacting to.
func _stick(hand: String, run: Vector2) -> Vector2:
	var running := run.x > 0.5
	match hand:
		"hold":
			return Vector2(0, -1)
		"half":
			return Vector2(0, -0.5)
		"taps A":
			return Vector2.ZERO if running else Vector2(0, -1)
		"backwards":
			return Vector2(0, -1) if running else Vector2(0, -0.2)
	return Vector2(-run.y * 0.4, -0.1) if running else Vector2(0, -0.85)
