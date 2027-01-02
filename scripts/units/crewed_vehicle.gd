class_name CrewedVehicle extends Unit

## Shared base of all crewed VEHICLES (catapult, fire ram, airship): a device,
## not a believer.
##
## - Ownership follows the crew: whoever boards an UNMANNED vehicle takes it
##   over (convert_to_tribe). Crew members walk on side slots.
## - No own hit points and never targetable: attackers, spells and fire go
##   for the CREW instead.
## - Movement needs >= min_move_crew boarded members.
## - Destruction paths shared by the ground vehicles: fire spells/lava ignite
##   it (burns, then the wreck sinks), the tornado bursts it into wood, water
##   drowns it, terrain rips under the chassis burst it apart. The airship
##   overrides these with its own explosion.
##
## GDScript cannot override parent constants, so everything that DIFFERS per
## vehicle is an instance var assigned in each subclass _init(); everything
## shared stays a const here.
## Boarded members straying farther than this (self-defence chases) are lost.
const CREW_LEASH: float = Balance.SIEGE_CREW_LEASH
## Burn time after a fire-spell/lava hit, then the wreck sinks.
const VEHICLE_BURN_TIME: float = Balance.SIEGE_VEHICLE_BURN_TIME
const SINK_SPEED: float = 0.8   # m/s downward while the wreck sinks
## Death blast of the vehicles that explode on destruction (explodes_on_destruction:
## fire ram, Bolzenwerfer — the same values for both, user spec 2026-12-11): a rect
## 2 * BLAST_HALF_WIDTH wide, BLAST_FRONT ahead / BLAST_BACK behind the hull centre (the steam
## tanks: from their hull edges, blast_reach). Hits EVERYTHING inside, the just-released own crew included.
const BLAST_DAMAGE: int = Balance.FIRERAM_DEATH_BLAST_DAMAGE
const BLAST_FRONT: float = Balance.FIRERAM_DEATH_BLAST_FRONT
const BLAST_BACK: float = Balance.FIRERAM_DEATH_BLAST_BACK
const BLAST_HALF_WIDTH: float = Balance.FIRERAM_DEATH_BLAST_HALF_WIDTH
## A jump farther than this in one tick is a placement, not a drive: the wheels
## of a user model do not spin for it.
const WHEEL_MAX_STEP: float = 1.0
## Terrain deformation must push the height span under the chassis past this limit.
const BREAK_HEIGHT_SPAN: float = 3.5
## Seconds an abandoned (crewless) siege engine survives before it bursts.
const UNCREWED_LIFETIME: float = 180.0

## A vehicle a mission needs where it stands (campaign I.2, 2026-12-22): nobody else can
## man it, and it does not fall apart for want of a crew.
var bound_to_tribe: bool = false
## Auto-recrew (per-tribe toggle): a short-crewed / neutral GROUND vehicle pulls
## nearby military units in to man it. Coarse-grained scan (user spec: 1-2 s) over
## a small radius — cheap because vehicles are few (see _tick_auto_recrew).
const RECREW_SCAN_INTERVAL: float = 1.0
const RECREW_SCAN_RADIUS: float = 3.0
## Flag colour while the vehicle is neutral (no active crew) — reads as "nobody's".
const C_NEUTRAL_FLAG: Color = Color(0.62, 0.62, 0.6)
const C_WOOD: Color = Color(0.42, 0.29, 0.15)
const C_WOOD_DARK: Color = Color(0.3, 0.2, 0.1)
const C_METAL: Color = Color(0.45, 0.45, 0.48)

## Per-vehicle knobs (constants cannot be overridden — see class doc).
## A crew member counts as boarded/serving within this range of the vehicle
## (the airship: flat distance to its ground shadow).
var board_range: float = Balance.SIEGE_BOARD_RANGE
var max_crew: int = Balance.SIEGE_MAX_CREW
var min_move_crew: int = Balance.SIEGE_MIN_MOVE_CREW
var min_fire_crew: int = Balance.SIEGE_MIN_FIRE_CREW
## Crew slot layout: 2 columns along the sides, this far out/apart.
var crew_side_offset: float = 0.95
var crew_rank_spacing: float = 0.85
## All slots shifted this far along the heading (negative = back).
var crew_rank_shift: float = 0.0
var vehicle_ring_scale: float = 4.5
## Base speed WITHOUT the technician bonus. Every vehicle sets it next to
## `speed` in its _init: `speed` itself is recomputed at runtime
## (_refresh_speed_bonus) and is therefore no longer the source of truth.
var base_speed: float = 0.0
## Chassis sample half-extents (along facing x sideways).
var chassis_half_length: float = 1.1
var chassis_half_width: float = 0.7

## Crew members (untyped entries: may be freed). Includes recruits still
## walking over (not yet boarded).
var crew: Array = []
## True while `attack_building` came from an EXPLICIT order (order_attack_building)
## rather than the auto scan. An ordered building is not abandoned for enemy units
## that wander into range — the vehicle keeps firing at it until it falls or a new
## order comes (user bug 2026-12-11: catapult, ram and flak bombarded the units
## around a building instead of the building they were sent at). Set only by
## _set_building_target, which every vehicle building focus goes through.
var _building_ordered: bool = false

var _crew_prune_timer: float = 0.0
var _safe_chassis_pos: Vector3 = Vector3.INF
var _safe_chassis_heading: Vector3 = Vector3.ZERO
## Throttle for the auto-recrew scan (staggered per instance in _tick_auto_recrew).
var _recrew_timer: float = 0.0
## Seconds this vehicle has stood continuously without any crew (recruits still
## walking over count as crew). At UNCREWED_LIFETIME an abandoned siege engine
## bursts. Reset the moment anyone is aboard or inbound.
var _no_crew_time: float = 0.0
## Seconds this vehicle has been NEUTRAL (no active crew, see is_neutral) in a
## row; reset the moment anyone serves it again. At
## Balance.VEHICLE_NEUTRAL_TAKEOVER_TIME a ground vehicle becomes capturable by
## any tribe even though its (incapacitated) old crew is still registered.
var _neutral_time: float = 0.0
## Last neutral state the flag was painted for (repaint only on a change).
var _flag_neutral: bool = false
## Seconds of burn left after a fire-spell/lava hit (0 = not burning).
var _vehicle_burn: float = 0.0
## The destroyed wreck sinks into the ground (burn/water death).
var _sinking: bool = false
## Vehicle-grid cells this vehicle currently blocks while parked unmanned (so
## other vehicles path around it). Empty while manned/moving/destroyed.
var _nav_blocked_cells: Array[Vector2i] = []
## Position the current nav block was registered at (re-parked when displaced).
var _nav_block_anchor: Vector3 = Vector3.INF
## Death sound key, set at the destruction site: "siege_death_burn" when the
## wreck burns down/sinks, "siege_death_burst" when it bursts apart (tornado /
## terrain rip). Catapult and fire ram share these (both are CrewedVehicles).
var _death_sfx: StringName = &"siege_death_burst"
## While true the tornado has captured the vehicle and drives its full position
## every tick (rides along + rises); the vehicle skips its own tick meanwhile.
var _tornado_captured: bool = false
## Own 3D model parts (in-game only, built in _ready).
var _model: Node3D = null
var _flag_mesh: MeshInstance3D = null
## Wheels of a user model (nodes named "Wheel*", origin on the axle): spun about
## their X axis by the distance the vehicle rolled. Radius = axle height above
## the ground, side = lateral offset of the axle (the wheels counter-rotate when
## the vehicle turns on the spot).
var _wheels: Array[Node3D] = []
var _wheel_radius: PackedFloat32Array = PackedFloat32Array()
var _wheel_side: PackedFloat32Array = PackedFloat32Array()
var _wheel_last_pos: Vector3 = Vector3.ZERO
var _wheel_last_yaw: float = 0.0


func _init() -> void:
	max_health = 1
	health = 1
	push_immune = true       # pedestrians do not shove the vehicle around
	counts_population = false  # a device, not a believer (no mana, no housing)
	joins_idle_groups = false  # vehicles never dock onto idle 6-packs


## Ground vehicles fire their weapon at animals (GroundVehicle, plans/10p stage 3b); the
## airship attacks only through its deck crew and drives to the click.
func can_hunt_animals() -> bool:
	return false


func _is_combatant() -> bool:
	return true


func _is_ranged() -> bool:
	return true   # never takes melee slots; order_attack skips redistribution


func is_targetable() -> bool:
	return false  # attackers go for the crew


## True for a vehicle with its own hit points that is attacked itself (the steam
## tanks, Paket 3): the many "a vehicle is no target, hit its crew" rules skip it.
func has_hull_health() -> bool:
	return false


## True when boarded crew is housed INSIDE (removed from the world, the steam tanks).
func houses_crew() -> bool:
	return false


## NEUTRAL (2026-09-06): nobody aboard is able to serve — the vehicle is
## unmanned, or its whole crew sits under a preacher, panics, burns, tumbles or
## fights on foot beside it. A neutral vehicle is no attack target for anyone
## (auto-acquisition AND explicit orders, every vehicle type — the old "drifting
## zeppelin stays attackable" exception is gone), cannot move or fire, drops its
## pending orders (tick) and flies the grey flag. It stays neutral until someone
## serves it again: the old crew returning to State.CREW, an own backfill, or a
## takeover under the capturable_by rules.
func is_neutral() -> bool:
	return active_crew_count() == 0


## Whether attackers may lock onto this vehicle at all: never while neutral.
## Consulted by the catapult/ram scans, Unit._begin_attack and the target
## validity check, TribeCommands.order_attack and the UI picks.
func auto_attackable() -> bool:
	return not is_neutral()


## Whether a unit of `other_tribe` may board (and thereby take over) this
## vehicle. Own units always may (backfill). Foreign units:
## - right away when nobody is ABOARD ("all seats free" — the airship rule, and
##   the genuinely abandoned ground vehicle): the owner's inbound, not yet
##   boarded recruits do not defend it, add_crew releases them (user report: a
##   catapult whose crew had just died could not be taken while replacements
##   were still walking over);
## - a ground vehicle whose boarded crew is merely out of action (sitting under a
##   preacher, panicking, fighting on foot) only once it has stood NEUTRAL for
##   Balance.VEHICLE_NEUTRAL_TAKEOVER_TIME without the crew coming back (user
##   spec 2026-09-06 — the old crew loses its seats then).
## Deliberately built on boarded_count()/active_crew_count() only — both count
## without pruning, so _prune_crew may ask this question itself.
func capturable_by(other_tribe: int) -> bool:
	if other_tribe == tribe_id:
		return true
	if bound_to_tribe:
		return false
	if boarded_count() == 0:
		return true
	return is_neutral() and _neutral_time >= Balance.VEHICLE_NEUTRAL_TAKEOVER_TIME


## Vehicles never play the man-sized death cry — they have their own burn/burst
## cues (set at the destruction site).
func death_sfx_key() -> StringName:
	return _death_sfx


func renders_as_sprite() -> bool:
	return false  # own 3D model instead of the sprite MultiMesh


## Wide formation spread so several vehicles sent to one point get targets
## outside each other's (large) separation bubble — otherwise they shove each
## other around at the goal (their bubble ~3 m dwarfs the ~0.55 m member
## offsets). The airship keeps its own smaller scale.
func formation_scale() -> float:
	return Balance.VEHICLE_FORMATION_SCALE


func is_conversion_immune() -> bool:
	return true   # a device, not a believer


func is_panic_immune() -> bool:
	return true


func can_crew_siege() -> bool:
	return false


## Which units may crew this vehicle. The airship overrides this (it also
## takes the shaman); order_crew consults the VEHICLE, not the unit.
func accepts_crew_unit(unit) -> bool:
	return unit.can_crew_siege()


## Deck vehicles (airship) pin boarded crew to their slot at altitude instead
## of letting them glide on the ground.
func crew_rides_on_deck() -> bool:
	return false


## Vehicle crew ignores ranged harassment and defends only against direct melee
## pressure (checked by Unit._maybe_retaliate).
##
## Introduced for the fire ram, made the rule for EVERY ground vehicle after a
## user report on the catapult (2026-09-09): a single fireball on a crew member
## sent it charging across the field at the shooter, and because a member past
## CREW_LEASH is DROPPED from the crew (_prune_crew), the catapult permanently
## lost 2-4 of its men — and with them its rate of fire, its technician bonuses
## and, below min_fire_crew, its ability to shoot at all. Standing next to a
## siege engine is the crew's job; chasing archers is not.
##
## Melee at the vehicle is still answered (see _maybe_retaliate): that fight
## happens within FLEE_MELEE_RANGE, so the member stays inside the leash.
## Airship deck crew never retaliates at all (rides_airborne), so this is about
## ground vehicles only.
func crew_defends_melee_only() -> bool:
	return true


## Big ring enclosing the vehicle and its side crew (selecting a crew member
## selects the whole vehicle — the ring mirrors that).
func selection_ring_scale() -> float:
	return vehicle_ring_scale


## The whole hull is clickable, not just a sprite-sized sliver (the ground
## vehicles' 3D models are ~2 m tall and ~2 m long).
func pick_size_m() -> Vector2:
	return Vector2(2.6, 2.2)


## The device takes no damage — attacks hit the crew. Only its specific
## destruction paths (fire, tornado, water, terrain rip) kill it.
func take_damage(_amount: int, _attacker = null) -> void:
	pass


## Wood it took to build this vehicle (the producing building's product_wood). The genesis
## golem gets half of it for a vehicle she wrecks (GenesisGolem.vehicle_wood, user spec
## 2026-12-07). Base: none — every vehicle type overrides it.
func build_wood() -> int:
	return 0


## A giant's blow or foot (the golem from its highest level on): sheer force, so
## the vehicle's own damage steps apply. The plain vehicle (catapult) has none —
## it bursts apart at once, the crew is released alive. The fire ram and the
## airship override this with their lives.
func take_crush_hit(_source_pos: Vector3 = Vector3.ZERO) -> void:
	_destroy_vehicle(true)


## Too heavy for tornado throws, fireball knockback and rolls.
func throw_airborne(_velocity: Vector3, _fall_damage: int = 0,
		_force: bool = false) -> void:
	pass


func start_roll(_dir: Vector3, _duration: float = MINI_ROLL_DURATION,
		_initial_speed: float = 0.0, _stumble: bool = false) -> void:
	pass


func displace(_dir: Vector3, _dist: float) -> void:
	pass


## Fire spells and lava DO destroy the device: it catches fire, burns for a
## moment and then breaks apart. The crew is released alive at the wreck (it
## takes the area damage on its own). A vehicle that explodes on destruction
## (explodes_on_destruction) does not burn first: the lethal hit blows it up at
## once (user spec 2026-12-11, Bolzenwerfer like the fire ram's last life).
func ignite(_source_pos: Vector3, _source = null) -> void:
	if state == State.DEAD or _vehicle_burn > 0.0:
		return
	if explodes_on_destruction():
		_destroy_vehicle(true)
		return
	_vehicle_burn = VEHICLE_BURN_TIME
	_play_sfx(&"siege_burning")


## Contact with molten lava (user spec 2026-12-22): at most one hit per Balance.LAVA_DAMAGE_INTERVAL,
## from whichever lava. A source that already had its hit (takes_fire_from) starts no new interval.
func lava_contact(source_pos: Vector3, source = null) -> void:
	if state == State.DEAD or _lava_wait > 0.0 or not takes_fire_from(source):
		return
	_lava_wait = Balance.LAVA_DAMAGE_INTERVAL
	ignite(source_pos, source)


## Would fire from `source` cost this vehicle something now? The fire ram and the steam tank count
## each source once.
func takes_fire_from(_source) -> bool:
	return true


## Lava reaches the hull, not only its middle (user spec 2026-12-22).
func body_extent() -> float:
	return Vector2(chassis_half_length, chassis_half_width).length()


func body_covers(at: Vector3) -> bool:
	var head: Vector3 = _model_heading()
	head.y = 0.0
	head = head.normalized() if head.length_squared() > 0.000001 else Vector3(0, 0, 1)
	var dx: float = at.x - position.x
	var dz: float = at.z - position.z
	return absf(dx * head.x + dz * head.z) <= chassis_half_length \
		and absf(dx * -head.z + dz * head.x) <= chassis_half_width


## The point of the hull (flat, at the vehicle's height) nearest to `at`.
func nearest_hull_point(at: Vector3) -> Vector3:
	var head: Vector3 = _model_heading()
	head.y = 0.0
	head = head.normalized() if head.length_squared() > 0.000001 else Vector3(0, 0, 1)
	var right: Vector3 = Vector3(-head.z, 0.0, head.x)
	var d: Vector3 = at - position
	return position + head * clampf(d.dot(head), -chassis_half_length, chassis_half_length) \
		+ right * clampf(d.dot(right), -chassis_half_width, chassis_half_width)


## A plague animal goes for this vehicle or its crew: does the vehicle fire at it (user spec
## 2026-12-28)? It takes aim if it is free to. Only the ground vehicles do; false: the crew
## has to defend itself.
func fires_at_attacker(_a: Animal) -> bool:
	return false


## The members at their posts turn on `a`, which bites one of them, unless the vehicle is
## driving or busy with another target.
func crew_helps_against(a: Animal) -> void:
	if state != State.IDLE and state != State.HUNT:
		return
	for m in crew:
		if is_instance_valid(m) and m.state == State.CREW and m.siege_boarded:
			m._defend_hunt(a)


## Flame contact (fire ram): the wooden vehicle catches fire properly — same
## as a fire-spell hit (units get the no-contact-damage burn instead).
func scorch(source_pos: Vector3, source = null) -> void:
	ignite(source_pos, source)


func is_burning() -> bool:
	return _vehicle_burn > 0.0


## Vehicles burn with a bigger flame than the man-sized default.
func burn_fx_scale() -> float:
	return 2.0


func burn_fx_height() -> float:
	return 1.4


## The tornado has caught the vehicle: from now the vortex drives its full
## position each tick (rides along the funnel and rises) and the vehicle skips
## its own tick, so nothing yanks it back to the ground.
func tornado_capture() -> void:
	_tornado_captured = true


## The tornado tore the vehicle apart: it releases its crew and is destroyed
## leaving NOTHING itself — the vortex spawns the wood chunks that scatter
## like any whirled-up wood.
func burst_into_wood() -> void:
	if state == State.DEAD:
		return
	_tornado_captured = false
	for m in crew.duplicate():
		if is_instance_valid(m):
			m.leave_crew()
	crew.clear()
	_unblock_nav()
	attack_building = null
	_vehicle_burn = 0.0
	_death_sfx = &"siege_death_burst"   # torn apart by the tornado
	# Visibly burst apart at the tornado tip (was silently hiding the model —
	# user report: lifted vehicles never "burst", no effect). The model breaks
	# like on the ground; the tornado additionally scatters its wood chunks.
	_break_apart(true)
	health = 0
	_die()


## A wreck displaces a lot more water than a man.
func water_splash_radius() -> float:
	return 1.8


## Flooded ground (terrain spells): the wreck goes under — crew released.
func drown() -> void:
	if state == State.DEAD:
		return
	for m in crew.duplicate():
		if is_instance_valid(m):
			m.leave_crew()
	crew.clear()
	_unblock_nav()
	_sinking = true
	_death_sfx = &"water_splash"   # it hits the sea; water_sink follows below
	# Start the sink AT the surface: with the opaque sea (phase 10a) a wreck
	# already standing on the seabed would be born invisible and its whole
	# SINK_SPEED descent would never be seen.
	position.y = maxf(position.y, TerrainData.SEA_LEVEL)
	super.drown()


# --- Vehicle destruction --------------------------------------------------------

## Whether this vehicle self-destructs after UNCREWED_LIFETIME without crew.
## True for EVERY vehicle including the airship (user spec 2026-09-10): an empty
## ship still drifts home, but that is a grace period, not an exemption. The
## hook stays because it is the natural switch for a future vehicle that should
## survive abandonment.
func destroys_when_uncrewed() -> bool:
	return not bound_to_tribe


## Whether the vehicle explodes when destroyed on the ground: it always bursts apart
## (VehicleWreck.BLAST, burst cue) and detonates over the death-blast rect
## (_death_blast). True for the fire ram and the Bolzenwerfer (user spec
## 2026-12-11); the catapult only splinters.
func explodes_on_destruction() -> bool:
	return false


## Ground destruction (burn-out, terrain rip, abandoned, crushed): the model breaks
## into pieces (VehicleWreck, user spec 2026-12-07; before, a burnt-out wreck sank).
## Water keeps its own sink (drown). Either way the crew survives, is released and
## controllable. An exploding vehicle (explodes_on_destruction) always bursts and
## then detonates — after the crew is released, so the blast hits it too.
## Drowning and the tornado tip bypass this, so they stay blast-free.
func _destroy_vehicle(burst: bool) -> void:
	if state == State.DEAD:
		return
	var explodes: bool = explodes_on_destruction()
	var origin: Vector3 = position
	var forward: Vector3 = _model_heading()
	forward.y = 0.0
	forward = forward.normalized() if forward.length_squared() > 0.000001 \
		else Vector3(0, 0, 1)
	if explodes:
		burst = true
	for m in crew.duplicate():
		if is_instance_valid(m):
			m.leave_crew()
	crew.clear()
	_unblock_nav()
	attack_building = null
	_vehicle_burn = 0.0
	_death_sfx = &"siege_death_burst" if burst else &"siege_death_burn"
	if not _break_apart(burst):
		_sinking = true
	health = 0
	_die()
	if explodes:
		_death_blast(origin, forward)


## How the model breaks when the vehicle is destroyed: VehicleWreck.SPLINTER (the
## catapult just falls apart) or VehicleWreck.BLAST (an exploding vehicle — fire
## ram, Bolzenwerfer — is blown apart, user spec 2026-12-07).
func wreck_style() -> int:
	return VehicleWreck.BLAST if explodes_on_destruction() else VehicleWreck.SPLINTER


## The detonation: everything inside the rect along ∈ [-back, front] x |side| <= half width
## (blast_reach, heading frame, like the fire ram's flame rectangle).
## Units take BLAST_DAMAGE plus the fireball throw-back arc; buildings take one
## destruction stage; ground vehicles one fire hit, a (low) airship one hull
## hit. Friendly fire on purpose — the released crew stands right at the wreck.
func _death_blast(origin: Vector3, forward: Vector3) -> void:
	var right: Vector3 = Vector3(-forward.z, 0.0, forward.x)
	var reach: Vector3 = blast_reach()
	var front: float = reach.x
	var back: float = reach.y
	var half_width: float = reach.z
	if path_service != null:
		var centre: Vector3 = origin + forward * ((front - back) * 0.5)
		var broad: float = (front + back) * 0.5 + half_width + 0.5 + _blast_widest_body()
		for u in path_service.get_units_in_radius(centre, broad):
			if u == self or u.state == State.DEAD:
				continue
			if u.state == State.THROWN or u.rides_airborne():
				continue
			# Ground burst: anything well above the wreck (cruising airship,
			# a ledge overhead) is out of reach.
			if u.position.y - origin.y > 2.5:
				continue
			var rel: Vector3 = u.position - origin
			var along: float = rel.x * forward.x + rel.z * forward.z
			var side: float = rel.x * right.x + rel.z * right.z
			var margin: float = _blast_body_margin(u)
			if along < -back - margin or along > front + margin \
					or absf(side) > half_width + margin:
				continue
			if u is Airship:
				u.register_hull_hit(origin)
				continue
			if u is CrewedVehicle:
				u.ignite(origin, null)
				continue
			u.take_damage(BLAST_DAMAGE, null)
			if u.state == State.DEAD:
				continue
			var away: Vector3 = Vector3(u.position.x - origin.x, 0.0,
				u.position.z - origin.z)
			# Same launch strength as a fireball blast (phase 10c: via the
			# shared lift primitive, which handles the zero-direction case
			# and amplifies hits on units that are already flying).
			u.apply_lift(away, FireballBolt.PUSH_SPEED, FireballBolt.LIFT_SPEED)
		# Animals in the blast alike (plans/10p stage 2).
		for a in AnimalHarm.near(centre, broad):
			if a.state == Animal.State.FLY or a.position.y - origin.y > 2.5:
				continue
			var rel_a: Vector3 = a.position - origin
			var along_a: float = rel_a.x * forward.x + rel_a.z * forward.z
			if along_a < -back or along_a > front or absf(rel_a.x * right.x + rel_a.z * right.z) > half_width:
				continue
			if not AnimalHarm.hurt(a, BLAST_DAMAGE, null, origin):
				AnimalHarm.lift(a, Vector3(rel_a.x, 0.0, rel_a.z), FireballBolt.PUSH_SPEED, FireballBolt.LIFT_SPEED)
	if building_manager != null:
		# Centreline samples like the fire ram's _apply_flames; duplicate()
		# because a stage can level a construction site and mutate the list.
		var candidates: Array = building_manager.buildings.duplicate()
		var blasted: Dictionary = {}
		for i in range(int(ceil(front + back - 0.0001))):
			var sample: Vector3 = origin + forward * (minf(-back + 0.5 + float(i), front))
			var flat: Vector2 = Vector2(sample.x, sample.z)
			for b in candidates:
				if not is_instance_valid(b) or b.health <= 0 or blasted.has(b):
					continue
				if b.footprint_distance_to(flat) <= half_width:
					blasted[b] = true
					b.apply_destruction_stages(1)


## The death blast's rect: x = ahead of the hull centre, y = behind it, z = to each side. The fire ram's
## numbers (BLAST_FRONT, BLAST_BACK, BLAST_HALF_WIDTH) from the centre; the steam tanks count them from
## their hull edges (SteamTank.blast_reach, user spec 2026-12-21).
func blast_reach() -> Vector3:
	return Vector3(BLAST_FRONT, BLAST_BACK, BLAST_HALF_WIDTH)


## How far beyond the rect the unit `u` is still hit (its body reaching in): 0 — the point counts. The
## steam tank lets another vehicle's hull count (SteamTank._blast_body_margin).
func _blast_body_margin(_u: Unit) -> float:
	return 0.0


## Widest margin _blast_body_margin can give (widens the unit query).
func _blast_widest_body() -> float:
	return 0.0


## Chunk size of the wreck in metres; <= 0 = the style's default (VehicleWreck.CELL).
func wreck_cell() -> float:
	return -1.0


## Hides the model and throws its pieces (VehicleWreck). Without pieces (no mesh
## data, e.g. headless) a burst still shows the generic debris and returns true; a
## burn-out returns false and the caller lets the wreck sink as before.
func _break_apart(burst: bool) -> bool:
	if path_service != null and _model != null:
		var seed: int = int(position.x * 10.0) * 7919 + int(position.z * 10.0)
		var shards: BuildingShards = VehicleWreck.shatter(_model, wreck_style(),
			terrain_data, seed, wreck_cell())
		if shards != null:
			_model.visible = false
			path_service.register_projectile(shards)
			return true
	if not burst:
		return false
	if _model != null:
		_model.visible = false
	_spawn_burst_debris()
	return true


## Generic debris burst at the current position: the fallback when the model gives
## no pieces (see _break_apart).
func _spawn_burst_debris() -> void:
	if path_service == null:
		return
	var debris: BuildingDebris = BuildingDebris.new()
	debris.setup(position, 1.5, terrain_data)
	path_service.register_projectile(debris)


## Grid cells the parked-vehicle nav obstacle covers: a DISC of the vehicle's
## separation radius around its centre — NOT just the chassis. Vehicle paths
## must keep waypoints outside the separation bubble (another vehicle's centre
## can physically never come closer than ITS vehicle_separation to ours): the
## old chassis-only 3x3 block let A* route ~1.5 m past a parked hulk, which the
## separation then fought off every tick — the mover wrestled at the hulk for
## a long time instead of driving around (user report: catapult stuck at the
## parked fire ram in the start base).
func _obstacle_cells() -> Array[Vector2i]:
	var cells: Array[Vector2i] = []
	if nav_grid == null:
		return cells
	var r: float = vehicle_separation + 0.2   # + margin: routes graze the rim
	var cr: int = int(ceil(r))
	var center: Vector2i = nav_grid.world_to_cell(position)
	var r2: float = r * r
	for dz in range(-cr, cr + 1):
		for dx in range(-cr, cr + 1):
			var c: Vector2i = center + Vector2i(dx, dz)
			var wc: Vector3 = nav_grid.cell_to_world(c)
			var ddx: float = wc.x - position.x
			var ddz: float = wc.z - position.z
			if ddx * ddx + ddz * ddz <= r2:
				cells.append(c)
	return cells


## Parks/unparks this vehicle as a nav obstacle: a stationary UNMANNED vehicle
## blocks its separation disc on the vehicle grid so other vehicles route
## around it (user report: vehicles shove past parked hulks forever). Cleared
## the moment it is crewed or destroyed. Cheap: toggles on a state change; the
## anchor check re-parks the block only if something displaced the hulk
## (terrain morph, scripted throw) by more than a cell.
func _refresh_nav_block() -> void:
	if nav_grid == null or crew_rides_on_deck() or flies:
		return   # airships fly over ground vehicles — they never block the grid
	var want: bool = state != State.DEAD and not _sinking and boarded_count() == 0
	var blocked: bool = not _nav_blocked_cells.is_empty()
	if want and blocked \
			and position.distance_squared_to(_nav_block_anchor) < 2.25:
		return   # already parked here
	if not want and not blocked:
		return
	_unblock_nav()
	if want:
		_nav_blocked_cells = _obstacle_cells()
		nav_grid.set_vehicle_obstacle(_nav_blocked_cells, true)
		_nav_block_anchor = position


func _unblock_nav() -> void:
	if nav_grid != null and not _nav_blocked_cells.is_empty():
		nav_grid.set_vehicle_obstacle(_nav_blocked_cells, false)
	_nav_blocked_cells = []


## A wide hull can span a cliff edge or a legal ramp. Before breaking it,
## verify the ground also tore at the same four points we last saw intact.
func _ground_ripped() -> bool:
	if _chassis_height_span() <= BREAK_HEIGHT_SPAN:
		_safe_chassis_pos = position
		_safe_chassis_heading = _model_heading()
		return false
	if _safe_chassis_pos == Vector3.INF:
		return false
	var torn: bool = _height_span_at(_safe_chassis_pos, _safe_chassis_heading) > BREAK_HEIGHT_SPAN
	_safe_chassis_pos = Vector3.INF
	return torn


func _chassis_height_span() -> float:
	if terrain_data == null:
		return 0.0
	return _height_span_at(position, _model_heading())


func _height_span_at(at: Vector3, heading: Vector3) -> float:
	var forward: Vector3 = heading.normalized() if heading.length_squared() > 0.0 \
		else Vector3(0, 0, 1)
	var right: Vector3 = Vector3(-forward.z, 0.0, forward.x)
	var lo: float = INF
	var hi: float = -INF
	for sf in [-chassis_half_length, chassis_half_length]:
		for sr in [-chassis_half_width, chassis_half_width]:
			var p: Vector3 = at + forward * sf + right * sr
			var h: float = terrain_data.get_height(p.x, p.z)
			lo = minf(lo, h)
			hi = maxf(hi, h)
	return hi - lo


# --- Crew management --------------------------------------------------------------

## Registers a unit as (incoming) crew. Refused when full or when a foreign
## unit tries to join a MANNED enemy vehicle; an unmanned vehicle accepts any
## tribe (the takeover completes when the recruit boards).
func add_crew(unit) -> bool:
	_prune_crew()
	if unit in crew:
		return true
	if unit.tribe_id != tribe_id:
		if not capturable_by(unit.tribe_id):
			return false   # served (or not yet neutral long enough): no hijack
		# Capturable vehicle: the owner's not-yet-boarded reservations do not
		# defend it. They used to hold their slots until
		# VEHICLE_CREW_BOARD_TIMEOUT (45 s), so a catapult whose crew had just died
		# could not be taken over at all while five recruits were still walking
		# towards it — user report: "I could not crew an enemy catapult although it
		# had no crew left, only after quite a while." Nothing is lost by releasing
		# them: they never boarded. (Boarded-but-incapacitated members of the old
		# crew stay registered until the takeover completes in on_crew_boarded.)
		_release_unboarded_crew(unit.tribe_id)
	if crew.size() >= max_crew:
		return false
	crew.append(unit)
	return true


## Crew slots `unit` may actually claim. For an OWN vehicle this is the plain
## remainder; for a FOREIGN vehicle that nobody is serving, slots held by the
## owner's not-yet-boarded reservations count as free — add_crew releases them.
## One truth with TribeCommands.order_crew, which sizes its batch from this.
func free_slots_for(unit) -> int:
	_prune_crew()
	var taken: int = crew.size()
	var foreign: bool = unit != null and is_instance_valid(unit) \
		and unit.tribe_id != tribe_id
	if foreign:
		if not capturable_by(unit.tribe_id):
			return 0   # a served vehicle cannot be hijacked (add_crew agrees)
		for m in crew:
			# Only the OWNER's members are discounted — the takeover party's own
			# inbound recruits legitimately hold their slots. Unboarded owner
			# reservations are released by add_crew; boarded-but-incapacitated
			# ones (timer takeover) are dropped when the first taker boards.
			if is_instance_valid(m) and m.tribe_id != unit.tribe_id:
				taken -= 1
	return maxi(0, max_crew - taken)


## Drops crew members that have not boarded yet and do NOT belong to
## `keep_tribe` (see add_crew).
##
## Excluding keep_tribe is load-bearing: without it every further unit of the
## TAKEOVER party kicked out the one before it (none of them has boarded yet while
## they are still walking, and the vehicle only changes owner on boarding), so a
## three-unit takeover ended with exactly one recruit.
func _release_unboarded_crew(keep_tribe: int) -> void:
	var kept: Array = []
	var dropped: Array = []
	for m in crew:
		if is_instance_valid(m) and not m.siege_boarded and m.tribe_id != keep_tribe:
			dropped.append(m)
		else:
			kept.append(m)
	crew = kept
	for m in dropped:
		_recruit_wait.erase(m)
		m.leave_crew()


func remove_crew(unit) -> void:
	crew.erase(unit)
	_recruit_wait.erase(unit)


## Crew members currently serving the vehicle (boarded and within the leash).
func boarded_count() -> int:
	var count: int = 0
	for m in crew:
		if is_instance_valid(m) and m.state != State.DEAD and m.siege_boarded \
				and _flat_dist(m.position, position) <= CREW_LEASH:
			count += 1
	return count


func crew_count() -> int:
	_prune_crew()
	return crew.size()


## Attack-move (user spec 2026-12-21, tanks and airships): a target that left the range
## while the vehicle stood fighting it is not taken up again for a while, so the vehicle
## carries on along its route instead of chasing it. Instance id -> UnitManager.game_ms.
var _fled_until: Dictionary = {}


func ignore_fled_target(u) -> void:
	if u == null or not is_instance_valid(u):
		return
	if _fled_until.size() > 32:
		for k in _fled_until.keys():
			if int(_fled_until[k]) <= UnitManager.game_ms:
				_fled_until.erase(k)
	_fled_until[u.get_instance_id()] = UnitManager.game_ms \
		+ int(Balance.ATTACK_MOVE_FLED_IGNORE_TIME * 1000.0)


func is_fled_target(u) -> bool:
	if u == null or not is_instance_valid(u) or _fled_until.is_empty():
		return false
	var until: int = int(_fled_until.get(u.get_instance_id(), -1))
	if until < 0:
		return false
	if UnitManager.game_ms >= until:
		_fled_until.erase(u.get_instance_id())
		return false
	return true


## True on an attack-move with a route left to drive (the hold-and-resume rule above).
func attack_moving() -> bool:
	return move_aggressive and not waypoint_queue.is_empty()


## Whether a living member of the owner is assigned (boarded or on its way). No pruning,
## so the tribe's vehicle caps may ask it from anywhere (Tribe._crewed, user spec
## 2026-12-21: unmanned vehicles do not count toward the caps).
func has_own_crew() -> bool:
	for m in crew:
		if is_instance_valid(m) and m.state != State.DEAD and m.siege_engine == self \
				and m.tribe_id == tribe_id:
			return true
	return false


## Boarded members currently ABLE to serve: only those actually at their post
## (see _crew_serves below). Pacified (SIT under a preacher),
## panicking, tumbling, burning-without-fire-resistance AND individually fighting
## members (State.ATTACK — self-defence on foot beside the vehicle) still count
## as boarded (ownership, hijack protection) but cannot drive or fire — a vehicle whose whole crew is
## out of action is NEUTRAL (is_neutral) until someone returns to the post.
## Until 2026-09-06 a fighting member (`can_take_orders()` true) counted as
## active, so a catapult kept bombarding with its entire crew brawling.
func active_crew_count() -> int:
	var count: int = 0
	for m in crew:
		if _crew_serves(m):
			count += 1
	return count


## Nearest crew member of this vehicle that a unit of `attacker_tribe` standing
## at `from` can attack. Ground crews include reinforcements on their way.
## Only ranged attackers can reach a ship's crew, and only boarded passengers count.
func nearest_crew_target(from: Vector3, attacker_tribe: int, can_hit_air: bool = false) -> Unit:
	var deck: bool = crew_rides_on_deck()
	if deck and not can_hit_air:
		return null
	var best: Unit = null
	var best_d: float = INF
	for m in crew:
		if not is_instance_valid(m) or m.state == State.DEAD \
				or m.tribe_id == attacker_tribe:
			continue
		if not m.is_targetable() or m.garrison_housed or not m.in_world:
			continue
		if deck != m.rides_airborne() or (not can_hit_air and m.is_airborne()):
			continue
		var d: float = _flat_dist(from, m.position)
		if d < best_d:
			best_d = d
			best = m
	return best


## Is this member at its post AND able to work the machine? The one place that
## answers it, so active_crew_count and technician_crew_count cannot drift.
##
## Burning normally takes a member out of service. The exception is a member
## carrying FIRE RESISTANCE (user spec 2026-09-10): the flames barely scratch it
## (5 HP/s instead of 15) and it does not panic, so nothing actually stops it
## from working. In practice that is the fire ram's own technicians — the ram is
## the only thing handing that buff to its crew (crew_aura_for) — and that is
## exactly the case that mattered: a ram driving through its own flame cone must
## not fall neutral because its heat-proof crew is alight. A burning BRAVE on the
## same ram, and a burning technician on a catapult (no aura there), still drop
## out of service.
func _crew_serves(m) -> bool:
	if not is_instance_valid(m) or m.state != State.CREW or not m.siege_boarded:
		return false
	if m.is_burning() and not m.has_buff(Unit.BUFF_FIRE_RESIST):
		return false
	return _flat_dist(m.position, position) <= CREW_LEASH


## Technicians among the crew ABLE to serve — same predicate as
## active_crew_count on purpose: a technician sitting under a preacher,
## panicking or brawling on foot is not working the machine and grants nothing.
## Compares unit_kind() instead of `is Technician`, the established pattern
## (Airship._has_deck_crew_of_kind, Hut._find_idle_brave_near) — it keeps this
## file free of a dependency on the unit class.
func technician_crew_count() -> int:
	var count: int = 0
	for m in crew:
		if _crew_serves(m) and m.unit_kind() == &"technician":
			count += 1
	return count


## Additive fire-rate surcharge of the technician crew: `first` for the first
## one, `each` for every further one. Returns the factor the cooldown is DIVIDED
## by, so 1.0 means no bonus at all.
func _tech_rate_multiplier(first: float, each: float) -> float:
	var n: int = technician_crew_count()
	if n <= 0:
		return 1.0
	return 1.0 + first + each * float(n - 1)


## `speed` = base_speed x technician bonus. NEVER add onto `speed`: this runs
## every prune cycle and a surcharge would compound. The bonus is granted once,
## from the first technician on — more of them do not make it faster
## (user spec 2026-09-09).
func _refresh_speed_bonus() -> void:
	if base_speed <= 0.0:
		base_speed = speed   # self-heal if a subclass' _init forgot it
	var mult: float = 1.0
	if technician_crew_count() > 0:
		mult += technician_speed_bonus()
	speed = base_speed * mult


## The speed surcharge technicians give this vehicle right now (0 without one): the base
## bonus once, plus technician_speed_per_extra() for every technician after the first.
func technician_speed_bonus() -> float:
	var n: int = technician_crew_count()
	if n <= 0:
		return 0.0
	return Balance.TECHNICIAN_VEHICLE_SPEED_BONUS + technician_speed_per_extra() * float(n - 1)


## Crew kinds in the order they give up their place to a technician (fewest
## technicians nearby: the braves go first, the deck fighters last). The shaman
## never does — she is no crew to be swapped out of the airship.
const TECH_SWAP_ORDER: Array[StringName] = [&"brave", &"warrior", &"stag_warrior", &"preacher", &"firewarrior"]


## Is the vehicle fighting? Then "crew with technicians" is refused (user spec
## 2026-12-07). Fighting = an attack order or target of its own (bombardment,
## flame, deck fire at an ordered target), or a crew member brawling on foot,
## in melee, or busy firing/preaching from the deck (crew_action_anim).
func is_in_combat() -> bool:
	if state == State.DEAD:
		return false
	if state == State.ATTACK or attack_building != null \
			or (attack_target != null and is_instance_valid(attack_target)):
		return true
	for m in crew:
		if not is_instance_valid(m) or m.state == State.DEAD:
			continue
		if m.state == State.ATTACK or m._in_melee or m.station_channeling:
			return true
		if m.crew_action_anim != &"" and m.crew_action_anim != &"idle":
			return true
	return false


## Free technicians of the owner within VEHICLE_TECH_SWAP_RADIUS, nearest first:
## idle or walking (an explicit move order is overridden, like any crew order),
## not crewing anything, not fighting.
func technician_swap_candidates() -> Array[Unit]:
	var found: Array[Unit] = []
	if path_service == null:
		return found
	for u in path_service.get_units_in_radius(position, Balance.VEHICLE_TECH_SWAP_RADIUS):
		if not is_instance_valid(u) or u.state == State.DEAD or u.tribe_id != tribe_id:
			continue
		if u.unit_kind() != &"technician" or u.siege_engine != null or u._in_melee:
			continue
		if u.state != State.IDLE and u.state != State.MOVE:
			continue
		if not u.can_take_orders() or not accepts_crew_unit(u):
			continue
		found.append(u)
	found.sort_custom(func(a: Unit, b: Unit) -> bool:
		return _flat_dist(a.position, position) < _flat_dist(b.position, position))
	return found


## Crew members a technician may replace, in TECH_SWAP_ORDER (crew order within a kind).
func _tech_swap_outgoing() -> Array:
	var out: Array = []
	for kind in TECH_SWAP_ORDER:
		for m in crew:
			if is_instance_valid(m) and m.state != State.DEAD and m.unit_kind() == kind:
				out.append(m)
	return out


## How many technicians "crew with technicians" would send right now: one per
## replaceable member plus one per free slot, capped by the free technicians
## nearby. 0 = nothing to do (the button greys out).
func technician_swap_count() -> int:
	if state == State.DEAD or _vehicle_burn > 0.0 or _sinking:
		return 0
	_prune_crew()
	var wanted: int = _tech_swap_outgoing().size() + maxi(0, max_crew - crew.size())
	if wanted <= 0:
		return 0
	return mini(wanted, technician_swap_candidates().size())


## "Mit Technikern besetzen" (user spec 2026-12-07): the nearby free technicians
## swap places with the crew's non-technicians and fill the free slots up to
## max_crew. A replaced member walks to where its technician stood (airship: it is
## set down under the ship, see _release_for_swap). Refused while fighting.
## Returns the number of technicians sent.
func crew_with_technicians() -> int:
	if is_in_combat() or technician_swap_count() <= 0:
		return 0
	var techs: Array[Unit] = technician_swap_candidates()
	var outgoing: Array = _tech_swap_outgoing()
	var sent: int = 0
	var t_idx: int = 0
	for m in outgoing:
		if t_idx >= techs.size():
			break
		var tech: Unit = techs[t_idx]
		t_idx += 1
		var spot: Vector3 = tech.position
		_release_for_swap(m, spot)
		tech.order_crew(self)
		if tech.siege_engine == self:
			sent += 1
	while t_idx < techs.size() and crew.size() < max_crew:
		var tech: Unit = techs[t_idx]
		t_idx += 1
		tech.order_crew(self)
		if tech.siege_engine == self:
			sent += 1
	return sent


## A member gives up its place to a technician and walks to where the technician
## stood. The airship overrides this: a passenger cannot walk off the deck.
func _release_for_swap(member, spot: Vector3) -> void:
	member.leave_crew()
	member.order_move(spot)


## Speed each technician after the first adds — none, except on the fire ram (2026-11-21).
func technician_speed_per_extra() -> float:
	return 0.0


## Buff bits (x) and strength stacks (y) this vehicle currently grants `member`.
## Base: none — GroundVehicle and the airship override it.
func crew_aura_for(_member) -> Vector2i:
	return Vector2i.ZERO


## Re-states every crew member's aura. REPLACE semantics (Unit.set_aura_buffs),
## so the moment a technician leaves, dies or stops serving the bonus is gone on
## the next tick — there is no cleanup path left to forget.
func _refresh_crew_auras() -> void:
	for m in crew:
		if not is_instance_valid(m) or m.state == State.DEAD:
			continue
		var a: Vector2i = crew_aura_for(m)
		m.set_aura_buffs(a.x, a.y)


## A recruit reached the vehicle: it boards. First boarder of another tribe
## takes the (unmanned) device over; a foreign recruit racing a fresh crew
## loses and is turned away.
func on_crew_boarded(unit) -> void:
	if not (unit in crew):
		return
	if unit.tribe_id != tribe_id:
		if not capturable_by(unit.tribe_id):
			crew.erase(unit)
			unit.leave_crew()
			return
		# Takeover: _switch_owner + the prune below drop the previous owner's
		# members (boarded-but-incapacitated ones included — timer rule).
		_switch_owner(unit.tribe)
	unit.siege_boarded = true
	unit._sync_soa_flags()   # seated: excluded from the separation kernel
	_unblock_nav()   # now manned — stop being a nav obstacle for other vehicles
	# The vehicle is served now: drop the previous owner's inbound recruits right
	# away instead of leaving them to block slots until the next prune tick.
	_prune_crew()


## Ownership follows the crew (spec: vehicles can change hands when the crew
## dies/flees and a new one takes over).
func _switch_owner(new_tribe: Tribe) -> void:
	if new_tribe == null or new_tribe == tribe:
		return
	attack_building = null
	convert_to_tribe(new_tribe)
	# A taken-over vehicle starts fresh: never resume the previous owner's move
	# route or target (user report: a hijacked/recrewed vehicle drove off with no
	# order). convert_to_tribe ends the attack + goes IDLE, but the pending route
	# survives it — clear it here.
	waypoint_queue.clear()
	_clear_path()
	_set_state(State.IDLE)
	_refresh_flag_color()


## Side slot for a crew member: 2 columns along the sides, moving with the
## vehicle. The slot index is the member's position in the crew list (stable
## enough — the list only compacts when members leave).
func crew_slot_position(unit) -> Vector3:
	var index: int = maxi(crew.find(unit), 0)
	var side: float = -1.0 if index % 2 == 0 else 1.0
	var rank: float = float(index / 2) - 1.0
	# Anchor the slots to the VISIBLE hull heading (_model_heading), not the raw
	# `facing`. The fire ram slews its hull toward the target at a real turn rate
	# while `facing` snaps instantly — computing slots from `facing` swung the
	# crew through the hull and back whenever the aim jumped. The base and the
	# catapult return `facing` here, so their behaviour is unchanged.
	var heading: Vector3 = _model_heading()
	var forward: Vector3 = heading.normalized() if heading.length_squared() > 0.0 \
		else Vector3(0, 0, 1)
	var right: Vector3 = Vector3(-forward.z, 0.0, forward.x)
	var slot: Vector3 = position + right * side * crew_side_offset \
		+ forward * (rank * crew_rank_spacing + crew_rank_shift)
	if terrain_data != null:
		slot.y = terrain_data.get_height(slot.x, slot.z)
	return slot


## Seconds each NOT-yet-boarded recruit has been on its way. Boarded members are
## governed by CREW_LEASH instead and hold no entry.
var _recruit_wait: Dictionary = {}


## Ages the inbound recruits so _prune_crew can time them out. Must run per tick
## (not inside _prune_crew — that is called from add_crew/crew_count too and
## would age by an arbitrary multiple).
func _age_recruits(delta: float) -> void:
	for m in crew:
		if not is_instance_valid(m):
			continue
		if m.siege_boarded:
			_recruit_wait.erase(m)
		else:
			_recruit_wait[m] = float(_recruit_wait.get(m, 0.0)) + delta


## Drops freed/dead members, deserters (new orders cleared siege_engine),
## foreign members after an ownership switch, boarded members beyond the leash
## and recruits that never made it aboard.
## Detached members are released AFTER the list swap — leave_crew mutates
## `crew` via remove_crew, which must not run mid-iteration.
func _prune_crew() -> void:
	var kept: Array = []
	var dropped: Array = []
	for m in crew:
		if not is_instance_valid(m) or m.state == State.DEAD or m.siege_engine != self:
			continue
		# A foreign member is dropped whether or not it boarded — unless it is a
		# legitimate takeover recruit still walking over (capturable_by). Only
		# dropping BOARDED ones left the enemy's inbound recruits sitting in the
		# crew of a vehicle that had just changed hands — holding slots forever and
		# pinning boarded_count() to 0, so the ship read as "unmanned/neutral"
		# everywhere (user report: 6 invisible enemy firewarriors on a captured
		# zeppelin).
		if m.tribe_id != tribe_id \
				and (m.siege_boarded or not capturable_by(m.tribe_id)):
			dropped.append(m)   # converted away / vehicle changed hands
			continue
		# Foreign members that have NOT boarded a CAPTURABLE vehicle are legitimate
		# takeover recruits walking over — on_crew_boarded settles who wins.
		if m.siege_boarded and _flat_dist(m.position, position) > CREW_LEASH:
			dropped.append(m)
			continue
		# Never boarded within the time limit: unreachable ground point (airship
		# over water / another island), or the vehicle simply flew away. Without
		# this a recruit had neither leash nor deadline and blocked its slot
		# forever — the core of the phantom-crew bug.
		if not m.siege_boarded \
				and float(_recruit_wait.get(m, 0.0)) >= Balance.VEHICLE_CREW_BOARD_TIMEOUT:
			dropped.append(m)
			continue
		kept.append(m)
	crew = kept
	for m in dropped:
		_recruit_wait.erase(m)
		m.leave_crew()
	# Keep the wait table from growing over members that left by other routes.
	if _recruit_wait.size() > crew.size():
		for m: Variant in _recruit_wait.keys():
			if not (m in crew):
				_recruit_wait.erase(m)


## Re-summons boarded members that finished a self-defence fight (state fell
## back to IDLE): they return to their slots.
func _resummon_crew() -> void:
	for m in crew:
		if is_instance_valid(m) and m.state == State.IDLE and m.siege_engine == self:
			m._set_state(State.CREW)


# --- Room among big bodies (user spec 2026-11-17) ------------------------------------

## Every other living big body that shares this unit's layer: golems and ground
## vehicles on the ground, airships among themselves (the same pairs the
## separation pass keeps apart).
static func big_bodies_near(me: Unit) -> Array[Unit]:
	var out: Array[Unit] = []
	if not (me.path_service is UnitManager):
		return out
	for u in (me.path_service as UnitManager).vehicles:
		if u == me or not is_instance_valid(u) or u.state == Unit.State.DEAD:
			continue
		if u.vehicle_separation <= 0.0 or u.flies != me.flies:
			continue
		out.append(u)
	return out


## Centre distance at which two big bodies touch: golems keep the sum of their
## body radii (Golem._golem_need), every other pair the separation pass's resting
## distance — the larger of both separation radii.
static func clearance(a: Unit, b: Unit) -> float:
	if a is Golem and b is Golem:
		return (a as Golem)._golem_need(b as Golem)
	return maxf(a.vehicle_separation, b.vehicle_separation)


## Body radius a walker looks ahead with (see yield_offset): a golem's body circle,
## a vehicle's half separation radius.
static func body_radius(u: Unit) -> float:
	if u is Golem:
		return (u as Golem).collision_radius()
	return u.vehicle_separation * 0.5


## The sideways step `me` (standing idle) takes out of `mover`'s way this tick, at
## most `step_max` long — ZERO when it is not in the way: the mover is not
## marching, `me` is behind it, still farther ahead than its look-ahead, beside its
## course already, standing on its goal (the mover stops short there, see
## blocked_goal_reached) or beyond the point where it stops. The step goes across
## the course, to the side `me` already leans to (user spec 2026-11-17).
static func yield_offset(me: Unit, mover: Unit, need: float, step_max: float) -> Vector2:
	if mover.state != Unit.State.MOVE or not mover._has_path():
		return Vector2.ZERO
	var wp: Vector3 = mover._path[mover._path_index]
	var dir: Vector2 = Vector2(wp.x - mover.position.x, wp.z - mover.position.z)
	if dir.length_squared() < 0.000001:
		return Vector2.ZERO
	dir = dir.normalized()
	var rel: Vector2 = Vector2(me.position.x - mover.position.x, me.position.z - mover.position.z)
	var along: float = rel.dot(dir)
	if along <= 0.0 or along > need + body_radius(mover) * Balance.BODY_YIELD_LOOKAHEAD:
		return Vector2.ZERO
	var left: Vector2 = Vector2(-dir.y, dir.x)
	var lateral: float = rel.dot(left)
	if absf(lateral) >= need:
		return Vector2.ZERO
	var goal: Vector3 = mover._path[mover._path.size() - 1]
	if Vector2(goal.x - me.position.x, goal.z - me.position.z).length() < need:
		return Vector2.ZERO
	if Vector2(goal.x - mover.position.x, goal.z - mover.position.z).dot(dir) < along - need:
		return Vector2.ZERO
	var side: float = 1.0 if lateral > 0.0 \
		or (lateral == 0.0 and me.get_instance_id() < mover.get_instance_id()) else -1.0
	return left * side * minf(need - absf(lateral), step_max)


## The goal of this vehicle's march is taken by other big bodies and it is already
## close — closer than the blocker's touching distance plus
## VEHICLE_BLOCKED_ARRIVE_SHARE of its own separation radius: it counts as arrived
## instead of shoving them off the spot (user spec 2026-11-17).
func blocked_goal_reached(goal: Vector3) -> bool:
	var to_goal: float = _flat_dist(position, goal)
	var slack: float = vehicle_separation * Balance.VEHICLE_BLOCKED_ARRIVE_SHARE
	for other in big_bodies_near(self):
		var need: float = clearance(self, other)
		if _flat_dist(goal, other.position) < need and to_goal <= need + slack:
			return true
	return false


func _tick_move(delta: float) -> void:
	if _pending_target == Vector3.INF and _has_path() \
			and blocked_goal_reached(_path[_path.size() - 1]):
		_clear_path()
		_on_path_finished()
		return
	super._tick_move(delta)


## Out of the way (user spec 2026-11-17): an idle vehicle that can drive (enough
## active crew) steps across the course of a marching big body it stands in the
## way of — at BODY_YIELD_SPEED_SHARE of its speed, only onto ground it could drive
## on (airships: anywhere on the disc).
func _tick_yield(delta: float) -> void:
	if state != State.IDLE or _sinking or is_neutral() \
			or active_crew_count() < min_move_crew:
		return
	var step_max: float = speed * Balance.BODY_YIELD_SPEED_SHARE * delta
	for other in big_bodies_near(self):
		var off: Vector2 = yield_offset(self, other, clearance(self, other), step_max)
		if off == Vector2.ZERO:
			continue
		for s in [1.0, -1.0]:
			var next: Vector3 = Vector3(position.x + off.x * s, position.y, position.z + off.y * s)
			if _can_drive_onto(next):
				position = next
				if not flies:
					_snap_to_ground()
				_sync_soa_pos()
				return
		return


## May this vehicle be moved onto `p` by itself? Ground vehicles need a vehicle
## cell (wide enough, not a parked hulk), airships ground beneath them on the disc.
func _can_drive_onto(p: Vector3) -> bool:
	if flies:
		return terrain_data == null or terrain_data.has_ground(p.x, p.z)
	return nav_grid == null or nav_grid.is_cell_vehicle_walkable(nav_grid.world_to_cell(p))


# --- Orders & ticking ---------------------------------------------------------------

## Moving needs at least min_move_crew ACTIVE crew members (pacified or
## panicking crew cannot drive).
func order_move(target: Vector3, queue_up: bool = false, aggressive: bool = false) -> void:
	if active_crew_count() < min_move_crew:
		return
	attack_building = null
	super.order_move(target, queue_up, aggressive)


## Explicit bombard/burn order on a building (right-click, AI): replaces any
## pending route. Enemy buildings always; the OWN building only while enemy
## raiders demolish it from the inside (anti-raider bombardment, phase 7f).
func order_attack_building(building) -> void:
	if building == null or not is_instance_valid(building) or building.health <= 0:
		return
	# 10g: the reincarnation circle is no target for anyone. Checked BEFORE the
	# anti-raider exception — an own circle can never hold raiders (nobody can
	# enter it), so the order would be pointless there too.
	if not building.is_attackable():
		return
	if building.tribe_id == tribe_id and not building.has_raiders():
		return
	_set_building_target(building, false)


## Building focus stays valid for a live enemy building — or the OWN building
## while enemy raiders are still demolishing it (once they are gone or thrown
## out for good, the focus is dropped).
func _building_target_valid() -> bool:
	if attack_building == null or not is_instance_valid(attack_building) \
			or attack_building.health <= 0:
		return false
	if not attack_building.is_attackable():
		return false   # 10g: also drops a target that only NOW became off-limits
	if attack_building.tribe_id != tribe_id:
		return true
	return attack_building.has_raiders()


## Focuses a building for the vehicle weapon. `keep_route` preserves the
## pending (attack-)move waypoint so the vehicle carries on to its destination
## after the building falls; explicit orders clear it — and mark the focus as
## ordered (_building_ordered), auto-scan focuses keep the route and stay unmarked.
func _set_building_target(building, keep_route: bool) -> void:
	_end_attack()
	if not keep_route:
		waypoint_queue.clear()
	_clear_path()
	attack_building = building
	_building_ordered = not keep_route
	_set_state(State.ATTACK)


## Whether an enemy unit in range may pull the vehicle off its building focus:
## only an auto-picked building yields to units; an ordered one is kept.
func _building_yields_to_units() -> bool:
	return not _building_ordered


## Nearest living, ATTACKABLE enemy building within `radius`; null without a
## manager (bare tests) or when none is in range. The is_attackable() filter is
## what stopped the auto-scan from parking on the enemy reincarnation circle
## (10g): the circle sits on the base anchor and was therefore usually the
## NEAREST building, so a passing catapult bombarded an invulnerable target for
## the rest of the match.
func _scan_enemy_building(radius: float):
	if building_manager == null:
		return null
	var best = null
	var best_d: float = radius
	for b in building_manager.buildings:
		if not is_instance_valid(b) or b.tribe_id == tribe_id or b.health <= 0:
			continue
		if not b.is_attackable():
			continue
		var d: float = _flat_dist(b.center_world(), position)
		if d <= best_d:
			best_d = d
			best = b
	return best


## Vehicle body: paths on the eroded vehicle grid (narrow gaps are closed).
## `_allow_partial` is ignored — vehicle paths stay all-or-nothing.
func _plan_path_to(target: Vector3, _allow_partial: bool = false) -> bool:
	if nav_grid != null:
		var path: PackedVector3Array = nav_grid.find_vehicle_path(position, target)
		if path.is_empty():
			return false
		# Drop the redundant own-cell first waypoint (see Unit._trim_own_cell_waypoint):
		# without it a combat approach against a moving target darts to the current
		# cell centre on every re-plan and the vehicle jitters instead of pursuing.
		_path = _trim_own_cell_waypoint(path)
		_path_index = 0
		return true
	return super._plan_path_to(target)


## MOVE orders plan SYNCHRONOUSLY on the vehicle grid, bypassing the async
## PathWorker. The worker is seeded with the PEDESTRIAN solidity snapshot
## (NavGrid.solid_snapshot) and knows nothing about the eroded vehicle grid — so
## routing a MOVE through it hands the vehicle a pedestrian route onto a narrow
## ridge that its own combat approach (_approach -> find_vehicle_path) then
## refuses to hold. That grid mismatch made the fire ram judder forward/back on
## hills, never reaching firing range. Vehicles are few, so a per-order sync A*
## is cheap (the airship overrides this the same way). Unreachable target ->
## drop the whole route and stop, exactly like Unit._start_path_to's sync branch.
func _start_path_to(target: Vector3) -> void:
	if not _plan_path_to(target, move_aggressive):
		waypoint_queue.clear()
		_set_state(State.IDLE)
		return
	_set_state(State.MOVE)


func tick(delta: float) -> void:
	# Captured by a tornado: the vortex fully drives the position (rides along +
	# rises) and ends it with a burst/mid-air explosion, so the vehicle has no
	# world tick of its own — like stationed tower crew (see Unit.tick).
	if _tornado_captured:
		return
	if _lava_wait > 0.0:
		_lava_wait -= delta
	# Burning wreck-to-be: count the fire down, then sink.
	if _vehicle_burn > 0.0 and state != State.DEAD:
		_vehicle_burn -= delta
		if _vehicle_burn <= 0.0:
			_destroy_vehicle(false)
	_age_recruits(delta)
	_crew_prune_timer -= delta
	if _crew_prune_timer <= 0.0:
		_crew_prune_timer = 0.5
		_prune_crew()
		_resummon_crew()
		# The technician count only changes when someone boards or leaves, so
		# 2 Hz is plenty for the speed bonus.
		_refresh_speed_bonus()
		# Water is fatal to a siege engine no matter HOW it got there (phase
		# 10a). The spell-driven flooding is caught by SpellContext, but this
		# self-check closes every other route (a wreck drifting, a morph outside
		# the checked rect, a future push mechanic). A handful of vehicles at
		# 2 Hz — the cost is nil, and it makes the rule unconditional.
		if state != State.DEAD and not flies \
				and _is_water_at(position.x, position.z):
			drown()
		elif state != State.DEAD and _ground_ripped():
			_destroy_vehicle(true)
		# Abandoned: no crew (and none inbound, crew already pruned above) for
		# UNCREWED_LIFETIME seconds -> the vehicle bursts. Airships included
		# since 2026-09-10; they drift home first, but an empty ship nobody
		# re-mans is gone like any other abandoned vehicle.
		elif state != State.DEAD and destroys_when_uncrewed():
			if crew.is_empty():
				_no_crew_time += 0.5
				if _no_crew_time >= UNCREWED_LIFETIME:
					_destroy_vehicle(true)
			else:
				_no_crew_time = 0.0
	# NEUTRAL (nobody able to serve — unmanned OR the whole crew incapacitated /
	# fighting on foot): the vehicle is inert. Drop EVERY pending order so it
	# never drives off on the previous owner's route or target after a takeover
	# (user report) and waits for fresh orders once someone serves it again
	# (user spec 2026-09-06). The neutral timer feeds the takeover rule.
	if state != State.DEAD and not _sinking and is_neutral():
		_neutral_time += delta
		if state == State.MOVE or state == State.ATTACK or _has_path() \
				or not waypoint_queue.is_empty() or attack_building != null:
			waypoint_queue.clear()
			_clear_path()
			attack_building = null
			_end_attack()
			if state != State.IDLE:
				_set_state(State.IDLE)
	else:
		_neutral_time = 0.0
		# Under-crewed (someone serves, but not enough to drive) mid-route: roll
		# to a stop; the route is kept for when the crew is back up to strength.
		if state == State.MOVE and active_crew_count() < min_move_crew:
			waypoint_queue.clear()
			_clear_path()
			_set_state(State.IDLE)
	_refresh_nav_block()   # park/unpark as a nav obstacle for other vehicles
	_refresh_crew_auras()
	_tick_auto_recrew(delta)
	super.tick(delta)
	if state != State.DEAD:
		_tick_yield(delta)
	_tick_visual(delta)


## Auto-recrew (per-tribe toggle auto_recrew_vehicles, default on — covers the AI
## too): a short-crewed or neutral GROUND vehicle pulls nearby MILITARY units in to
## man it. Vehicle-driven (few vehicles scan a small radius) instead of unit-driven
## (many units scanning) — geometrically identical for a small radius but far
## cheaper. Airships opt out (they ride on deck and have their own AI manning).
## Skips entirely once full, so only under-crewed vehicles ever scan.
func _tick_auto_recrew(delta: float) -> void:
	if crew_rides_on_deck():
		return   # airships (zeppelins) are excluded — user spec
	if state == State.DEAD or _vehicle_burn > 0.0 or _sinking:
		return
	if path_service == null or crew_count() >= max_crew:
		return
	_recrew_timer -= delta
	if _recrew_timer > 0.0:
		return
	# Coarse throttle with a per-instance jitter so many vehicles don't scan the
	# same frame (mirrors Unit._due_to_scan).
	_recrew_timer = RECREW_SCAN_INTERVAL + float(get_instance_id() % 50) * 0.01
	for u in path_service.get_units_in_radius(position, RECREW_SCAN_RADIUS):
		var members: int = crew_count()   # prunes once; also gates the takeover below
		if members >= max_crew:
			break
		if not is_instance_valid(u) or u.state == State.DEAD:
			continue
		# Military only: _is_combatant() excludes braves AND the shaman; the
		# vehicle's accepts_crew_unit rejects the shaman/chassis as well.
		if not u._is_combatant() or not accepts_crew_unit(u):
			continue
		if u.siege_engine != null:
			continue   # already crew / walking to a vehicle — crews never search
		if u._in_melee:
			continue   # engaged in melee — must not be pulled off
		if u.state != State.IDLE and u.state != State.ATTACK:
			continue   # idle or (ranged) combat only; explicit MOVE orders stand
		if not u.can_take_orders():
			continue
		if u.tribe == null or not u.tribe.auto_recrew_vehicles:
			continue   # the CANDIDATE's tribe governs (own backfill + neutral takeover)
		# Own vehicles are backfilled at any crew level; a FOREIGN unit only claims a
		# genuinely abandoned vehicle (no boarded OR inbound crew — `members`
		# counts the owner's recruits still walking over) or one that has stood
		# neutral for VEHICLE_NEUTRAL_TAKEOVER_TIME. Stricter than the explicit
		# order (capturable_by ignores inbound recruits): an AUTOMATIC snipe must
		# not beat the owner's own replacements to the seats.
		if u.tribe_id != tribe_id and members > 0 \
				and not (is_neutral()
					and _neutral_time >= Balance.VEHICLE_NEUTRAL_TAKEOVER_TIME):
			continue
		u.order_crew(self)   # add_crew/on_crew_boarded enforce the hijack rules


# --- Visuals (own 3D model, in-game only) -------------------------------------------

func _ready() -> void:
	_create_model()
	_refresh_flag_color()


## Builds the vehicle's 3D model; each subclass provides its own.
func _create_model() -> void:
	pass


## Heading the model rotates to each visual tick; the fire ram overrides this
## with its slewed heading (real turn rate).
func _model_heading() -> Vector3:
	return facing


## Blinks a temporary gold ring twice — feedback for a crew order. The unit
## selection rings are drawn centrally (MultiMesh, selected units only), so
## the vehicle spawns its own short-lived ring mesh.
func flash_ring() -> void:
	if not is_inside_tree():
		return
	var ring: MeshInstance3D = MeshInstance3D.new()
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var torus: TorusMesh = TorusMesh.new()
	torus.inner_radius = 0.26 * selection_ring_scale()
	torus.outer_radius = 0.34 * selection_ring_scale()
	ring.mesh = torus
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.albedo_color = Color(1.0, 0.95, 0.3)
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	ring.material_override = mat
	ring.position.y = 0.1
	add_child(ring)
	var tween: Tween = create_tween()
	for i in range(2):
		tween.tween_callback(func() -> void: ring.visible = true)
		tween.tween_interval(0.16)
		tween.tween_callback(func() -> void: ring.visible = false)
		tween.tween_interval(0.12)
	tween.tween_callback(ring.queue_free)


## Phase 8 shadow rework: units cast no real shadows — the model gets a
## hardcoded blob quad instead (like the sprite units' blob MultiMesh).
func _finish_model(root: Node3D) -> void:
	for m in root.find_children("*", "MeshInstance3D", true, false):
		(m as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var blob: MeshInstance3D = MeshInstance3D.new()
	blob.name = "BlobShadow"
	blob.mesh = UnitRenderer.make_blob_mesh(Vector2(1.6, 2.4))
	blob.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	blob.position.y = 0.04
	root.add_child(blob)
	_collect_wheels(root)


## Registers the "Wheel*" nodes of a user model. The placeholder wheels are
## plain cylinders without a name: a spin would not show on them.
func _collect_wheels(root: Node3D) -> void:
	_wheels.clear()
	_wheel_radius.clear()
	_wheel_side.clear()
	if not is_inside_tree():
		return
	var to_root: Transform3D = root.global_transform.affine_inverse()
	for n in root.find_children("Wheel*", "Node3D", true, false):
		var wheel: Node3D = n as Node3D
		var axle: Vector3 = (to_root * wheel.global_transform).origin
		_wheels.append(wheel)
		_wheel_radius.append(maxf(axle.y, 0.05))
		_wheel_side.append(axle.x)
	_wheel_last_pos = position
	_wheel_last_yaw = rotation.y


## Rolls the wheels by the distance driven since the last visual tick (forward
## along the heading; a turn adds the arc each wheel travels around the centre).
func _spin_wheels() -> void:
	var yaw: float = rotation.y
	var step: Vector3 = position - _wheel_last_pos
	var turned: float = wrapf(yaw - _wheel_last_yaw, -PI, PI)
	_wheel_last_pos = position
	_wheel_last_yaw = yaw
	step.y = 0.0
	if step.length_squared() > WHEEL_MAX_STEP * WHEEL_MAX_STEP:
		return
	var forward: float = step.x * sin(yaw) + step.z * cos(yaw)
	if is_zero_approx(forward) and is_zero_approx(turned):
		return
	for i in range(_wheels.size()):
		var rolled: float = forward - turned * _wheel_side[i]
		_wheels[i].rotation.x = wrapf(
			_wheels[i].rotation.x + rolled / _wheel_radius[i], -PI, PI)


## Owner colour, or the grey neutral flag while nobody serves the vehicle.
## A textured flag keeps its texture, multiplied by the colour per surface (user
## spec 2026-12-07: the airship balloon in the tribe colour instead of fixed blue;
## tools/fahrzeuge greys its texture), an untextured one is painted flat.
func _refresh_flag_color() -> void:
	if _flag_mesh == null:
		return
	_flag_neutral = is_neutral()
	_paint_flag(C_NEUTRAL_FLAG if _flag_neutral \
		else TRIBE_COLORS[tribe_id % TRIBE_COLORS.size()])


func _paint_flag(color: Color) -> void:
	if _flag_mesh == null:
		return
	var textured: bool = false
	if _flag_mesh.mesh != null:
		for i in range(_flag_mesh.mesh.get_surface_count()):
			var src: BaseMaterial3D = _flag_mesh.mesh.surface_get_material(i) as BaseMaterial3D
			if src == null or src.albedo_texture == null:
				continue
			var mat: StandardMaterial3D = _mat(color)
			mat.albedo_texture = src.albedo_texture
			mat.cull_mode = src.cull_mode
			_flag_mesh.set_surface_override_material(i, mat)
			textured = true
	if not textured:
		_flag_mesh.material_override = _mat(color)


func _mat(color: Color) -> StandardMaterial3D:
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = 1.0
	return mat


## Rotates the model with the heading and sinks the destroyed wreck into the
## ground (the burn flame is the shared StatusFxRenderer billboard).
func _tick_visual(delta: float) -> void:
	if not is_inside_tree():
		return
	if _sinking and state == State.DEAD:
		var was_above: bool = position.y >= TerrainData.SEA_LEVEL
		position.y -= SINK_SPEED * delta
		# Hull dips below the waterline: the wreck goes under (phase 10a).
		if was_above and position.y < TerrainData.SEA_LEVEL \
				and _is_water_at(position.x, position.z):
			_play_sfx(&"water_sink", 150)
	var heading: Vector3 = _model_heading()
	if heading.length_squared() > 0.000001:
		rotation.y = atan2(heading.x, heading.z)
	if not _wheels.is_empty() and state != State.DEAD:
		_spin_wheels()
	# Neutral <-> served: repaint the flag (grey while nobody serves).
	if _flag_mesh != null and state != State.DEAD and is_neutral() != _flag_neutral:
		_refresh_flag_color()
