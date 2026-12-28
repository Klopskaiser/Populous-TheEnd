class_name RangeRenderer extends MeshInstance3D

## Ground range rings for the player's ranged units, toggled with G (user
## request). One terrain-conforming ring per unit (TerrainRing — follows
## slopes instead of sinking into hills), coloured by kind, so the fire/
## convert coverage of the army is easy to read at a glance. Shown kinds:
## firewarrior (fire range), preacher (convert range), catapult (fire range +
## a dim inner minimum-range ring). Siege CREW have no range of their own —
## they belong to the vehicle — and are skipped. Rebuilt once per simulation step
## while enabled (perf 2026-12-12: the rings follow units and terrain, which only change
## in the 30 Hz step; rebuilding every render frame redid the same mesh).

const C_FIREWARRIOR: Color = Color(1.0, 0.55, 0.15, 0.8)
const C_PREACHER: Color = Color(0.65, 0.45, 1.0, 0.8)
const C_SIEGE: Color = Color(1.0, 0.30, 0.20, 0.85)
const C_SIEGE_MIN: Color = Color(1.0, 0.30, 0.20, 0.4)
const C_AIRSHIP: Color = Color(0.95, 0.85, 0.35, 0.8)
## Golem sit zones (debug view, user request 2026-11-18): legs, arms, the big area attacks, the seat
## (sit damage); in the crab stand her body, her four limbs (trampling) and the airship area.
const GOLEM_ZONE_COLORS: Dictionary = {
	"legs": Color(1.0, 0.5, 0.15, 0.9), "arms": Color(0.2, 0.9, 0.8, 0.9), "big": Color(0.75, 0.5, 1.0, 0.9),
	"seat": Color(1.0, 0.2, 0.2, 0.95), "body": Color(1.0, 1.0, 1.0, 0.6), "limb": Color(1.0, 0.5, 0.15, 0.9),
	"air": Color(0.3, 0.6, 1.0, 0.95),
}
const GOLEM_ZONE_THICKNESS: float = 0.35

var _unit_manager: UnitManager = null
var _player_id: int = 0
var _terrain_data: TerrainData = null
## Toggled by the G key (toggle_ranges action).
var enabled: bool = false
var _im: ImmediateMesh = null
## Whether the shared per-frame batch surface (see _draw_ring) is currently
## open — lazily opened on the first ring so a frame with nothing to draw
## still ends up with 0 surfaces (matches TerrainRing.add_band's contract).
var _batch_open: bool = false
## Physics frame of the last rebuild; -1 forces one (toggle).
var _built_physics_frame: int = -1


func setup(p_unit_manager: UnitManager, p_player_id: int,
		p_terrain_data: TerrainData) -> void:
	_unit_manager = p_unit_manager
	_player_id = p_player_id
	_terrain_data = p_terrain_data


## Max attack/convert range shown for a unit kind, or 0 when it has none.
## Static + pure so it is headless-testable.
static func range_for_kind(kind: StringName) -> float:
	match kind:
		&"firewarrior":
			return Firewarrior.FIRE_RANGE
		&"preacher":
			return Preacher.CONVERT_RANGE
		&"siege":
			return SiegeEngine.FIRE_RANGE
		&"fireram":
			return FireRam.FIRE_RANGE
		&"flak":
			return CrossbowFlak.FIRE_RANGE
		&"airship":
			# The deck's best combat reach (firewarriors: 8 + 3 deck bonus).
			return Firewarrior.FIRE_RANGE + Balance.AIRSHIP_RANGE_BONUS
	return 0.0


func _ready() -> void:
	_im = ImmediateMesh.new()
	mesh = _im
	material_override = TerrainRing.make_material()
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func toggle() -> void:
	enabled = not enabled
	_built_physics_frame = -1
	if not enabled and _im != null:
		_im.clear_surfaces()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("toggle_ranges"):
		toggle()
		get_viewport().set_input_as_handled()


func _process(_delta: float) -> void:
	if not enabled or _unit_manager == null or _im == null:
		return
	var physics_frame: int = Engine.get_physics_frames()
	if physics_frame == _built_physics_frame:
		return
	_built_physics_frame = physics_frame
	_im.clear_surfaces()
	_batch_open = false
	for unit in _unit_manager.units:
		if unit.tribe_id != _player_id or unit.state == Unit.State.DEAD:
			continue
		if unit.siege_engine != null:
			continue   # siege crew: no range of its own
		if unit.garrison_housed and is_instance_valid(unit.garrison_target) \
				and unit.garrison_target is ReinforcedWatchtower:
			# The first gunner stands for the tower's Bolzenwerfer (15 m around its axis).
			var bt: ReinforcedWatchtower = unit.garrison_target as ReinforcedWatchtower
			if bt.ballista_manned() and bt.crew[0] == unit:
				_draw_ring(bt.center_world(), TowerBallista.RANGE, C_SIEGE)
		if unit is Golem:
			_add_golem_zones(unit as Golem)
			continue
		if unit is Airship:
			# Deck combat has TWO different reaches — firewarriors fire farther
			# (8+3) than preachers convert (5+3). Draw a ring per crew kind that
			# is actually aboard so the display matches what the ship can do
			# (the single "best reach" ring misled: preachers convert less far).
			_add_airship_rings(unit as Airship)
			continue
		var r: float = range_for_kind(unit.unit_kind())
		if unit is SiegeEngine:
			r = (unit as SiegeEngine).fire_range()   # +1 m with a technician (2026-11-21)
		elif unit is CrossbowFlak:
			r = (unit as CrossbowFlak).fire_range()   # +1 m with a technician (2026-12-12)
		if r <= 0.0:
			continue
		# Garrisoned tower crew (7h): the real reach is +3 m, centred on the
		# tower, not the crew's platform position.
		var origin: Vector3 = unit.position
		if unit.garrison_housed and unit.garrison_target != null \
				and is_instance_valid(unit.garrison_target):
			var board_tower: ReinforcedWatchtower = unit.garrison_target as ReinforcedWatchtower
			if board_tower != null and board_tower.ballista_manned() \
					and board_tower.crew.find(unit) < Balance.TOWER_BALLISTA_CREW:
				continue   # a gunner: the Bolzenwerfer's ring is drawn below
			origin = unit.garrison_target.center_world()
			r += Watchtower.TOWER_RANGE_BONUS
		_draw_ring(origin, r, _color_for(unit.unit_kind()))
		# Catapults and fire rams also show a dim inner minimum-range ring.
		if unit is SiegeEngine:
			_draw_ring(unit.position, SiegeEngine.MIN_RANGE, C_SIEGE_MIN, 0.15)
		elif unit is FireRam:
			_draw_ring(unit.position, FireRam.MIN_RANGE, C_SIEGE_MIN, 0.15)
	if _batch_open:
		_im.surface_end()


## Draws the airship's actual deck-combat rings, one per crew kind aboard,
## centred on the hull: firewarrior fire reach (orange) and/or preacher convert
## reach (purple), each with the +AIRSHIP_RANGE_BONUS deck bonus. Nothing is
## drawn for a ship carrying no combat crew (passengers only / shaman — her
## spell reach is shown by the spell targeting ring instead).
func _add_airship_rings(ship: Airship) -> void:
	if ship._has_deck_firewarrior():
		_draw_ring(ship.position, Firewarrior.FIRE_RANGE + Balance.AIRSHIP_RANGE_BONUS,
			C_FIREWARRIOR)
	if ship._has_deck_preacher():
		_draw_ring(ship.position, Preacher.CONVERT_RANGE + Balance.AIRSHIP_RANGE_BONUS,
			C_PREACHER)


## A golem: the outlines of her attack zones (Golem.debug_zone_outlines) — sit zones while she sits or
## crawls, stand zones (kick lanes, slam/drum circles, stomp, swat reach; 2026-11-21) otherwise.
func _add_golem_zones(g: Golem) -> void:
	for z in g.debug_zone_outlines():
		if not _batch_open:
			_im.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
			_batch_open = true
		TerrainRing.add_path_triangles(_im, z[1], _terrain_data, GOLEM_ZONE_COLORS.get(z[0], Color.WHITE),
			GOLEM_ZONE_THICKNESS)


## Appends one ring into the shared per-frame batch surface (opened lazily on
## the first ring, see _process): ALL rings this frame share ONE mesh surface
## via TerrainRing.add_band_triangles instead of one surface per ring — with a
## big army (hundreds of ranged units, some drawing two rings) the old
## one-surface-per-ring approach blew past Godot's per-mesh surface cap and
## spammed "mesh->surface_count == MAX_MESH_SURFACES" (user bug). No-op for a
## non-positive radius, so an all-melee army still ends up with 0 surfaces.
func _draw_ring(origin: Vector3, r: float, color: Color,
		thickness: float = TerrainRing.THICKNESS) -> void:
	if r <= 0.0:
		return
	if not _batch_open:
		_im.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
		_batch_open = true
	TerrainRing.add_band_triangles(_im, origin, r, _terrain_data, color, thickness)


static func _color_for(kind: StringName) -> Color:
	match kind:
		&"firewarrior":
			return C_FIREWARRIOR
		&"preacher":
			return C_PREACHER
		&"siege", &"fireram", &"flak":
			return C_SIEGE
		&"airship":
			return C_AIRSHIP
	return Color.WHITE
