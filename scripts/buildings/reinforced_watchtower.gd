class_name ReinforcedWatchtower extends Watchtower

## Verstärkter Wachturm (Paket 2, user spec 2026-12-20): an own building, built
## from BOARDS instead of wood (builds_with_boards: construction, repair and the
## refund all count boards). Bigger and tougher than the watchtower: double HP,
## three crew slots instead of two, 18 m sight instead of 15, a 15 m spell ward
## instead of 12. Melee raiders stay at five, the ranged crew bonus (+3 m) stays.
##
## Since 2026-12-28 (user spec):
## - The crew stays through destruction stages 1 and 2 and is thrown out at stage 3
##   (eject_stage). A melee storm still throws it out at once.
## - A Bolzenwerfer stands on the platform, which turns with it all around
##   (TowerBallista). The first two of the crew man it and do nothing else (a shaman
##   still casts); one alone works it at half the pace. The third acts as on the watchtower.
##   The whole crew turns with the platform.

const BOARD_COST: int = Balance.REINFORCED_WATCHTOWER_BOARD_COST
const R_FOOTPRINT: Vector2i = Balance.REINFORCED_WATCHTOWER_FOOTPRINT
const R_MAX_HEALTH: int = Balance.REINFORCED_WATCHTOWER_HP
const R_CREW_CAPACITY: int = Balance.REINFORCED_WATCHTOWER_CREW
## Top of the platform in the model (tools/gebaeude, reinforced_watchtower.glb).
const R_PLATFORM_STAND_Y: float = 5.6
## Crew places on the platform: x = to the left of the crossbow's line, y = ahead of the
## tower's axis. The two gunners stand behind the crossbow, the third at the back.
const CREW_PLACES: Array[Vector2] = [Vector2(0.45, 0.42), Vector2(-0.45, 0.42), Vector2(0.0, -0.75)]

var ballista: TowerBallista = TowerBallista.new(self)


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


func eject_stage() -> int:
	return Balance.REINFORCED_WATCHTOWER_EJECT_STAGE


## The places turn with the platform.
func crew_slot_position(index: int) -> Vector3:
	var ahead: Vector3 = ballista.heading()
	var left: Vector3 = Vector3(ahead.z, 0.0, -ahead.x)
	var place: Vector2 = CREW_PLACES[index % CREW_PLACES.size()]
	return center_world() + left * place.x + ahead * place.y + Vector3.UP * R_PLATFORM_STAND_Y


# --- Bolzenwerfer on the platform ------------------------------------------------

## How many of the crew man the Bolzenwerfer: the first two.
func gunner_count() -> int:
	return mini(crew.size(), Balance.TOWER_BALLISTA_CREW) if is_usable() else 0


func ballista_manned() -> bool:
	return gunner_count() > 0


func _tick_active(delta: float) -> void:
	super._tick_active(delta)
	if unit_manager != null and ballista_manned():
		ballista.tick(crew[0], delta, gunner_count())


func _tick_crew_member(index: int, u, delta: float) -> void:
	if index >= gunner_count():
		super._tick_crew_member(index, u, delta)
		return
	u.station_channeling = false
	u.facing = ballista.heading()
	_set_crew_anim(u, &"idle")


# --- Look ------------------------------------------------------------------------

func _click_body_height() -> float:
	return 7.2


## The info bar above the 7.3 m tower (4.4 m would sit on its shaft).
func overlay_y() -> float:
	return 7.8


func asset_kind() -> StringName:
	return &"reinforced_watchtower"


func _create_visuals() -> void:
	super._create_visuals()
	if _has_custom_model:
		var look: TowerBallistaLook = TowerBallistaLook.new()
		look.tower = self
		_mesh_root.add_child(look)
