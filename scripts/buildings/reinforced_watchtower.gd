class_name ReinforcedWatchtower extends Watchtower

## Verstärkter Wachturm (Paket 2, user spec 2026-12-20): an own building, built
## from BOARDS instead of wood (builds_with_boards: construction, repair and the
## refund all count boards). Bigger and tougher than the watchtower: double HP,
## three crew slots instead of two, 18 m sight instead of 15, a 15 m spell ward
## instead of 12. Melee raiders stay at five, the ranged crew bonus (+3 m) stays.
## Everything else — garrison, crew fire, storming, the ward rules — is the
## watchtower's (inherited; `is Watchtower` matches this class too).

const BOARD_COST: int = Balance.REINFORCED_WATCHTOWER_BOARD_COST
const R_FOOTPRINT: Vector2i = Balance.REINFORCED_WATCHTOWER_FOOTPRINT
const R_MAX_HEALTH: int = Balance.REINFORCED_WATCHTOWER_HP
const R_CREW_CAPACITY: int = Balance.REINFORCED_WATCHTOWER_CREW
## Top of the platform in the model (tools/gebaeude, reinforced_watchtower.glb).
const R_PLATFORM_STAND_Y: float = 5.6
## The three crew stand on a triangle of this radius around the centre.
const CREW_RING_RADIUS: float = 0.6


func _init() -> void:
	wood_cost = BOARD_COST
	footprint = R_FOOTPRINT
	max_health = R_MAX_HEALTH
	health = R_MAX_HEALTH


func display_name() -> String:
	return "Verstärkter Wachturm"


func builds_with_boards() -> bool:
	return true


func crew_capacity() -> int:
	return R_CREW_CAPACITY


func spell_ward_radius() -> float:
	return Balance.REINFORCED_WATCHTOWER_SPELL_WARD_RADIUS


func sight_radius() -> float:
	return Balance.FOG_SIGHT_REINFORCED_WATCHTOWER


func platform_stand_y() -> float:
	return R_PLATFORM_STAND_Y


## Slots on a triangle: the first at the front (south), the others behind it.
func crew_slot_position(index: int) -> Vector3:
	var c: Vector3 = center_world()
	var a: float = PI * 0.5 + TAU * float(index % R_CREW_CAPACITY) / float(R_CREW_CAPACITY)
	return Vector3(c.x + cos(a) * CREW_RING_RADIUS, c.y + R_PLATFORM_STAND_Y,
		c.z + sin(a) * CREW_RING_RADIUS)


func _click_body_height() -> float:
	return 7.2


## The info bar above the 7.3 m tower (4.4 m would sit on its shaft).
func overlay_y() -> float:
	return 7.8


func asset_kind() -> StringName:
	return &"reinforced_watchtower"
