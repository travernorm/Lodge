@tool
class_name GrassPatch
extends RiverFeature
## Tall grass on the bank (REQ-0012): an oval of land where clumps grow. It
## doesn't change the water, and grass never grows on water or right at its
## edge, so a patch can overlap the bank loosely. GrassView draws it with the
## scene's GrassLook; the clumps themselves come from GrassField.

@export var centre := Vector2.ZERO
## Half the patch's width and height (m).
@export var radii := Vector2(4, 2)
## Clumps per square metre, before the look's density.
@export_range(0.1, 4.0) var density := 1.0


static func make(p_centre: Vector2, p_radii: Vector2, p_density := 1.0) -> GrassPatch:
	var g := GrassPatch.new()
	g.centre = p_centre
	g.radii = p_radii
	g.density = p_density
	return g


## Grass grows on the bank and never touches the current.
func reach() -> Rect2:
	return Rect2()


func contains(p: Vector2) -> bool:
	var d := (p - centre) / Vector2(maxf(radii.x, 0.01), maxf(radii.y, 0.01))
	return d.length_squared() <= 1.0


func bounds() -> Rect2:
	return Rect2(centre - radii, radii * 2.0)


## Where to look for places to grow, inside the river field's `world` (m).
func area(_world: Rect2) -> Rect2:
	return bounds()


## True where this patch has grass, given how far `p` is from the water (m).
## GrassField has already checked it's land.
func grows_at(p: Vector2, _from_water: float) -> bool:
	return contains(p)


## How far from the water (m) grows_at() still depends on the distance to it. 0
## when it doesn't: an oval grows wherever it lies.
func water_reach() -> float:
	return 0.0
