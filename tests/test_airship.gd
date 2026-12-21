extends TestBase

## Headless tests for the airship (Luftschiff) and its wharf: production
## (20-wood building, 8 wood / 80 worker-seconds, own per-tribe cap), boarding
## rules (everyone incl. the shaman, 1.5 m to the shadow, empty-ship capture),
## straight flight over water at hover height, deck combat only while
## standing (+3 reach, firewarrior-only vs buildings), the shaman's deck
## cast, the anti-air rules (lightning/tornado instant, 2 fireball bolts,
## catapult air intercept without lava), airborne target rules and the
## explosion (30 damage + 12 m fall; water = drowning), unload and drift.

const TICK: float = 0.1
const MAX_TICKS: int = 3000

const WHARF_SCENE: PackedScene = preload("res://scenes/buildings/airship_wharf.tscn")
const HUT_SCENE: PackedScene = preload("res://scenes/buildings/hut.tscn")
const REINC_SCENE: PackedScene = preload("res://scenes/buildings/reincarnation_site.tscn")
const AIRSHIP_SCENE: PackedScene = preload("res://scenes/units/airship.tscn")
const WATCHTOWER_SCENE: PackedScene = preload("res://scenes/buildings/watchtower.tscn")
const SIEGE_SCENE: PackedScene = preload("res://scenes/units/siege_engine.tscn")
const BRAVE_SCENE: PackedScene = preload("res://scenes/units/brave.tscn")
const TECHNICIAN_SCENE: PackedScene = preload("res://scenes/units/technician.tscn")
const WARRIOR_SCENE: PackedScene = preload("res://scenes/units/warrior.tscn")
const FIREWARRIOR_SCENE: PackedScene = preload("res://scenes/units/firewarrior.tscn")
const PREACHER_SCENE: PackedScene = preload("res://scenes/units/preacher.tscn")
const SHAMAN_SCENE: PackedScene = preload("res://scenes/units/shaman.tscn")


func _flat_terrain(h: float = 5.0) -> TerrainData:
	var td: TerrainData = TerrainData.new()
	for i in range(td.heights.size()):
		td.heights[i] = h
	return td


func _make_world(td: TerrainData = null) -> Dictionary:
	if td == null:
		td = _flat_terrain()
	var nav: NavGrid = NavGrid.new(td)
	var tribe0: Tribe = Tribe.new(0)
	var tribe1: Tribe = Tribe.new(1)
	var tm: TreeManager = TreeManager.new()
	tm.setup(td, nav)
	var wpm: WoodPileManager = WoodPileManager.new()
	wpm.setup(td)
	var um: UnitManager = UnitManager.new()
	um.setup(td, nav, [tribe0, tribe1] as Array[Tribe], tm, wpm)
	var bm: BuildingManager = BuildingManager.new()
	bm.setup(td, nav, um, wpm)
	um.building_manager = bm
	var tc: TribeCommands = TribeCommands.new()
	tc.setup(nav, bm, um, tm)
	var ctx: SpellContext = SpellContext.new()
	ctx.terrain_data = td
	ctx.nav_grid = nav
	ctx.unit_manager = um
	ctx.building_manager = bm
	ctx.tree_manager = tm
	ctx.wood_pile_manager = wpm
	return {
		"td": td, "nav": nav, "tribe": tribe0, "tribe1": tribe1,
		"unit_manager": um, "building_manager": bm,
		"tree_manager": tm, "wood_pile_manager": wpm, "commands": tc, "ctx": ctx,
	}


func _free_world(w: Dictionary) -> void:
	# w.ctx is RefCounted and frees itself.
	w.commands.free()
	w.tree_manager.free()
	w.wood_pile_manager.free()
	w.building_manager.free()
	w.unit_manager.free()


func _tick_world(w: Dictionary) -> void:
	w.building_manager.tick(TICK)
	for u in w.unit_manager.units.duplicate():
		if is_instance_valid(u):
			u.tick(TICK)
	w.unit_manager.tick(TICK)


func _spawn_ship(w: Dictionary, tribe_id: int, pos: Vector3) -> Airship:
	var ship: Airship = w.unit_manager.spawn_unit(AIRSHIP_SCENE, tribe_id, pos) as Airship
	# The soft altitude model climbs at VERTICAL_RATE (no instant snap):
	# tick until the hull has settled at its cruise height.
	for i in range(80):
		_tick_world(w)
	return ship


## Spawns a unit next to the vehicle's (shadow) position and boards it
## (ticks until aboard). Untyped vehicle: works for airships AND ground
## vehicles (the incapacitated-crew test boards a catapult).
func _board(w: Dictionary, vehicle, scene: PackedScene, tribe_id: int = 0) -> Unit:
	var u: Unit = w.unit_manager.spawn_unit(
		scene, tribe_id, Vector3(vehicle.position.x + 1.0, 0.0, vehicle.position.z))
	u.order_crew(vehicle)
	var ticks: int = 0
	while not u.siege_boarded and ticks < MAX_TICKS:
		_tick_world(w)
		ticks += 1
	return u


## The wharf takes technicians only (2026-12-11).
func _house_worker(w: Dictionary, ws: Workshop) -> Brave:
	var brave: Brave = w.unit_manager.spawn_unit(
		TECHNICIAN_SCENE, 0, ws.entrance_world() + Vector3(1.0, 0.0, 1.0)) as Brave
	brave.order_workshop(ws)
	var ticks: int = 0
	while not brave.workshop_inside and ticks < MAX_TICKS:
		_tick_world(w)
		ticks += 1
	return brave


# --- Wharf -----------------------------------------------------------------------------

func test_wharf_produces_an_airship() -> void:
	var w: Dictionary = _make_world()
	var ws: AirshipWharf = w.building_manager.place(
		WHARF_SCENE, w.tribe, Vector2i(60, 60), 0, true) as AirshipWharf
	check(ws != null, "airship wharf placed")
	check(ws.wood_cost == Balance.AIRSHIP_WHARF_WOOD_COST,
		"die Werft uebernimmt AIRSHIP_WHARF_WOOD_COST (%d) aus Balance"
			% Balance.AIRSHIP_WHARF_WOOD_COST)
	check(ws.footprint == Vector2i(8, 8), "8x8 footprint")
	check(ws.worker_slots() == 4, "4 worker slots")
	check(ws.display_name() == "Luftschiffwerft", "display name")
	_house_worker(w, ws)
	_house_worker(w, ws)
	w.wood_pile_manager.deposit(ws.delivery_point(), AirshipWharf.AIRSHIP_WOOD)
	var stock_before: int = ws.stock_wood()
	var ticks: int = 0
	while w.tribe._owned_unit_kind_count(&"airship") == 0 and ticks < MAX_TICKS:
		_tick_world(w)
		ticks += 1
	check(w.tribe._owned_unit_kind_count(&"airship") == 1, "one airship rolled out")
	check(stock_before - ws.stock_wood() == AirshipWharf.AIRSHIP_WOOD,
		"production consumed exactly %d wood" % AirshipWharf.AIRSHIP_WOOD)
	# Cap: with the fresh ship counted, cap 1 blocks the next production.
	w.tribe.max_airships = 1
	check(not ws.can_start_production(), "airship cap blocks the wharf")
	_free_world(w)


## Dense forest right around the wharf, on the entrance and the rollout spot (user
## question 2026-12-13: "could a tree block the entrance or exit?"): trees are no
## obstacles here, the technicians walk in, fell the wood themselves and the airship
## rolls out.
func test_wharf_in_a_forest_still_produces() -> void:
	var w: Dictionary = _make_world()
	var ws: AirshipWharf = w.building_manager.place(
		WHARF_SCENE, w.tribe, Vector2i(60, 60), 0, true) as AirshipWharf
	var rect: Rect2i = ws.footprint_rect().grow(6)
	var planted: int = 0
	for z in range(rect.position.y, rect.end.y):
		for x in range(rect.position.x, rect.end.x):
			var c: Vector2i = Vector2i(x, z)
			if ws.footprint_rect().has_point(c) or not w.nav.is_cell_walkable(c) \
					or w.tree_manager.has_tree_at(c):
				continue
			w.tree_manager.spawn_tree(c, 3)
			planted += 1
	var door: Vector2i = w.nav.world_to_cell(ws.entrance_world())
	check(w.tree_manager.has_tree_at(door), "a tree stands right on the entrance (%d planted)" % planted)
	var techs: Array[Unit] = []
	for k in range(4):
		techs.append(w.unit_manager.spawn_unit(TECHNICIAN_SCENE, 0,
			ws.entrance_world() + Vector3(float(k) - 1.5, 0.0, 3.0)))
	w.commands.order_workshop(techs, ws)
	var ticks: int = 0
	while w.tribe._owned_unit_kind_count(&"airship") == 0 and ticks < 3000:
		_tick_world(w)
		ticks += 1
	check(w.tribe._owned_unit_kind_count(&"airship") == 1,
		"the airship rolled out in the forest (%.0f s, stock %d)" % [ticks * 0.1, ws.stock_wood()])
	_free_world(w)


# --- Boarding & ownership ----------------------------------------------------------------

func test_everyone_boards_including_the_shaman() -> void:
	var w: Dictionary = _make_world()
	var ship: Airship = _spawn_ship(w, 0, w.nav.cell_to_world(Vector2i(60, 60)))
	check(ship.position.y >= 5.0 + Airship.FLY_HEIGHT - 0.1,
		"climbed to cruise height (terrain + FLY_HEIGHT)")
	var shaman: Unit = _board(w, ship, SHAMAN_SCENE)
	check(shaman.siege_boarded, "the SHAMAN may board an airship")
	check(shaman.position.y > 5.0 + Airship.FLY_HEIGHT * 0.8,
		"the passenger rides at deck height")
	# The same shaman is still refused by a ground vehicle.
	var engine: SiegeEngine = w.unit_manager.spawn_unit(
		SIEGE_SCENE, 0, w.nav.cell_to_world(Vector2i(64, 60))) as SiegeEngine
	shaman.order_crew(engine)
	check(shaman.siege_engine != engine, "a catapult still refuses the shaman")
	_free_world(w)


func test_empty_ship_is_captured_manned_ship_is_not() -> void:
	var w: Dictionary = _make_world()
	var ship: Airship = _spawn_ship(w, 0, w.nav.cell_to_world(Vector2i(60, 60)))
	var raider: Unit = _board(w, ship, BRAVE_SCENE, 1)
	check(ship.tribe_id == 1, "boarding an EMPTY enemy airship takes it over")
	check(raider.siege_boarded, "the raider serves the captured ship")
	# A foreign unit can no longer join the now-manned ship.
	var late: Unit = w.unit_manager.spawn_unit(
		BRAVE_SCENE, 0, Vector3(ship.position.x + 1.0, 0.0, ship.position.z))
	late.order_crew(ship)
	for i in range(30):
		_tick_world(w)
	check(late.siege_engine != ship or not late.siege_boarded,
		"a manned enemy airship cannot be hijacked")
	_free_world(w)


# --- Flight over water -------------------------------------------------------------------

func test_flies_straight_across_water() -> void:
	# A water channel (below SEA_LEVEL) splits the map: ground units cannot
	# cross, the airship flies straight over it at sea hover height.
	var td: TerrainData = _flat_terrain()
	for z in range(td.size):
		for x in range(60, 68):
			td.set_vertex_height(x, z, 0.0)
	var w: Dictionary = _make_world(td)
	check(w.nav.find_path(w.nav.cell_to_world(Vector2i(50, 60)),
		w.nav.cell_to_world(Vector2i(80, 60))).is_empty(),
		"ground path across the channel is impossible")
	var ship: Airship = _spawn_ship(w, 0, w.nav.cell_to_world(Vector2i(50, 60)))
	_board(w, ship, BRAVE_SCENE)
	ship.order_move(w.nav.cell_to_world(Vector2i(80, 60)))
	check(ship.state == Unit.State.MOVE, "the flight order was accepted")
	var over_water_checked: bool = false
	var ticks: int = 0
	while ship.state == Unit.State.MOVE and ticks < MAX_TICKS:
		_tick_world(w)
		ticks += 1
		# Check late in the channel: the soft model needs a moment to SINK from
		# land cruise height (terrain 5 + 10) to the water level (sea 2 + 10).
		if not over_water_checked and ship.position.x > 65.0 and ship.position.x < 67.0:
			over_water_checked = true
			check(absf(ship.position.y - (TerrainData.SEA_LEVEL + Airship.FLY_HEIGHT)) < 0.5,
				"over water it sinks to sea level + FLY_HEIGHT")
	check(over_water_checked, "the flight actually crossed the water channel")
	check(ship.position.x > 75.0, "the airship reached the far side")
	_free_world(w)


# --- Deck combat ---------------------------------------------------------------------------

func test_deck_firewarrior_fires_with_bonus_reach() -> void:
	var w: Dictionary = _make_world()
	var ship: Airship = _spawn_ship(w, 0, w.nav.cell_to_world(Vector2i(60, 60)))
	var fw: Unit = _board(w, ship, FIREWARRIOR_SCENE)
	check(fw.siege_boarded, "firewarrior aboard")
	# Enemy at 10 m: beyond the ground fire range (8) but inside 8 + 3.
	var victim: Unit = w.unit_manager.spawn_unit(
		BRAVE_SCENE, 1, ship.position + Vector3(10.0, -ship.position.y + 5.0, 0.0))
	victim.position.y = 5.0
	victim._sync_soa_pos()
	var ticks: int = 0
	while victim.health == victim.max_health and victim.state != Unit.State.DEAD \
			and ticks < MAX_TICKS:
		_tick_world(w)
		ticks += 1
	check(victim.health < victim.max_health or victim.state == Unit.State.DEAD,
		"the deck firewarrior hits a target at 10 m (8 + 3 reach)")
	_free_world(w)


## User spec 2026-12-20: the deck firewarriors fire while the ship flies too (a
## passive move flies on and does not stop for it); a deck preacher converts
## only while the ship stands, so the same pass converts nobody.
func test_deck_firewarrior_fires_while_flying_preacher_does_not_convert() -> void:
	var w: Dictionary = _make_world()
	var ship: Airship = _spawn_ship(w, 0, w.nav.cell_to_world(Vector2i(40, 60)))
	_board(w, ship, FIREWARRIOR_SCENE)
	_board(w, ship, PREACHER_SCENE)
	# 6 m beside the flight line: inside fire reach (8 + 3) and convert reach (5 + 3).
	var victim: Unit = w.unit_manager.spawn_unit(
		BRAVE_SCENE, 1, w.nav.cell_to_world(Vector2i(60, 66)))
	victim.max_health = 10000
	victim.health = 10000
	ship.order_move(w.nav.cell_to_world(Vector2i(90, 60)), false, false)
	var hit_in_flight: bool = false
	var sat: bool = false
	var ticks: int = 0
	while ship.state == Unit.State.MOVE and ticks < MAX_TICKS:
		_tick_world(w)
		ticks += 1
		if ship.state == Unit.State.MOVE and victim.health < victim.max_health:
			hit_in_flight = true
		sat = sat or victim.state == Unit.State.SIT
	check(hit_in_flight, "the deck firewarrior hits the enemy while the ship flies past")
	check(ship.position.x > 85.0, "the passive move flies on to its goal")
	check(not sat and victim.tribe_id == 1, "the deck preacher does not convert from a moving ship")
	_free_world(w)


## Building order with firewarriors on deck AND an enemy unit in deck reach: the
## crew lobs at the ordered building, not at the unit (user check 2026-12-11).
func test_deck_firewarriors_keep_to_the_ordered_building() -> void:
	var w: Dictionary = _make_world()
	var ship: Airship = _spawn_ship(w, 0, w.nav.cell_to_world(Vector2i(60, 60)))
	_board(w, ship, FIREWARRIOR_SCENE)
	_board(w, ship, FIREWARRIOR_SCENE)
	var hut: Building = w.building_manager.place(HUT_SCENE, w.tribe1,
		Vector2i(66, 59), 0, true)
	var foe: Unit = w.unit_manager.spawn_unit(
		WARRIOR_SCENE, 1, w.nav.cell_to_world(Vector2i(53, 60)))
	foe.max_health = 1000
	foe.health = 1000
	ship.order_attack_building(hut)
	var hp0: int = hut.health
	for i in range(150):
		_tick_world(w)
	check(ship.attack_building == hut or hut.health <= 0, "the building order stays set")
	check(hut.health < hp0, "the deck firewarriors hit the ordered building")
	check(foe.health == foe.max_health, "the unit in reach is not fired at")
	_free_world(w)


func test_warrior_only_ship_never_attacks() -> void:
	var w: Dictionary = _make_world()
	var ship: Airship = _spawn_ship(w, 0, w.nav.cell_to_world(Vector2i(60, 60)))
	_board(w, ship, WARRIOR_SCENE)
	var bystander: Unit = w.unit_manager.spawn_unit(
		BRAVE_SCENE, 1, w.nav.cell_to_world(Vector2i(63, 60)))
	ship.order_attack(bystander)
	for i in range(60):
		_tick_world(w)
	check(bystander.health == bystander.max_health,
		"a warrior-only airship never has anything to attack")
	# Building order with a warrior-only crew: nothing happens either.
	var hut: Building = w.building_manager.place(HUT_SCENE, w.tribe1,
		Vector2i(64, 64), 0, true)
	ship.order_attack_building(hut)
	for i in range(60):
		_tick_world(w)
	check(hut.destruction_stage() == 0 and hut.health == hut.max_health,
		"buildings can only be harmed by firewarrior passengers")
	_free_world(w)


func test_deck_preacher_converts_with_bonus_reach() -> void:
	var w: Dictionary = _make_world()
	var ship: Airship = _spawn_ship(w, 0, w.nav.cell_to_world(Vector2i(60, 60)))
	_board(w, ship, PREACHER_SCENE)
	var victim: Unit = w.unit_manager.spawn_unit(
		BRAVE_SCENE, 1, w.nav.cell_to_world(Vector2i(67, 60)))
	var sat: bool = false
	var ticks: int = 0
	while victim.tribe_id != 0 and ticks < MAX_TICKS:
		_tick_world(w)
		sat = sat or victim.state == Unit.State.SIT
		ticks += 1
	check(sat, "the target visibly sits down under the deck preacher (SIT)")
	check(victim.tribe_id == 0, "the deck preacher converts a target at 7 m (5 + 3)")
	_free_world(w)


func test_shaman_casts_from_deck_only_standing() -> void:
	var w: Dictionary = _make_world()
	var ship: Airship = _spawn_ship(w, 0, w.nav.cell_to_world(Vector2i(60, 60)))
	var shaman: Shaman = _board(w, ship, SHAMAN_SCENE) as Shaman
	var spell: FireballSpell = FireballSpell.new()
	spell.charges = 4   # cast() consumes stored charges
	var in_reach: Vector3 = ship.position + Vector3(spell.cast_range + 2.0, 0.0, 0.0)
	in_reach.y = 5.0
	check(shaman.order_cast(spell, in_reach, w.ctx),
		"deck cast succeeds within cast_range + 3")
	var too_far: Vector3 = ship.position + Vector3(spell.cast_range + 5.0, 0.0, 0.0)
	too_far.y = 5.0
	check(not shaman.order_cast(spell, too_far, w.ctx),
		"beyond cast_range + 3 the deck cast fails silently")
	_board(w, ship, BRAVE_SCENE)   # a pilot so the ship can move
	ship.order_move(w.nav.cell_to_world(Vector2i(90, 60)))
	check(ship.state == Unit.State.MOVE, "ship under way")
	check(not shaman.order_cast(spell, in_reach, w.ctx),
		"no casting while the airship is moving")
	_free_world(w)


# --- Anti-air -------------------------------------------------------------------------------

func test_lightning_kills_the_airship_instantly() -> void:
	var w: Dictionary = _make_world()
	var ship: Airship = _spawn_ship(w, 1, w.nav.cell_to_world(Vector2i(60, 60)))
	var passenger: Unit = _board(w, ship, BRAVE_SCENE, 1)
	var spell: LightningSpell = LightningSpell.new()
	check(spell.execute(w.tribe, Vector3(ship.position.x, 5.0, ship.position.z), w.ctx),
		"lightning aimed at the shadow strikes")
	check(ship.state == Unit.State.DEAD, "the bolt kills the airship instantly")
	check(passenger.state == Unit.State.THROWN or passenger.state == Unit.State.DEAD
			or passenger.state == Unit.State.ROLL,
		"the passenger is hurled off the exploding ship")
	_free_world(w)


func test_two_fireball_bolts_bring_it_down() -> void:
	var w: Dictionary = _make_world()
	var ship: Airship = _spawn_ship(w, 1, w.nav.cell_to_world(Vector2i(60, 60)))
	ship.register_hull_hit(ship.position)
	check(ship.state != Unit.State.DEAD, "one hull hit: damaged but flying")
	# A real fireball bolt exploding at the shadow registers the second hit.
	var bolt: FireballBolt = FireballBolt.new()
	bolt.setup(0, Vector3(ship.position.x - 8.0, 5.0, ship.position.z),
		Vector3(ship.position.x, 5.0, ship.position.z), null, w.unit_manager, w.td)
	w.unit_manager.register_projectile(bolt)
	var ticks: int = 0
	while not bolt.done and ticks < MAX_TICKS:
		_tick_world(w)
		ticks += 1
	check(ship.state == Unit.State.DEAD, "the second (bolt) hit destroys the ship")
	_free_world(w)


func test_tornado_contact_is_instant_death() -> void:
	var w: Dictionary = _make_world()
	var ship: Airship = _spawn_ship(w, 1, w.nav.cell_to_world(Vector2i(60, 60)))
	var vortex: TornadoVortex = TornadoVortex.new()
	vortex.setup(0, Vector3(ship.position.x, 5.0, ship.position.z),
		w.unit_manager, w.td, w.building_manager)
	w.unit_manager.register_projectile(vortex)
	for i in range(5):
		_tick_world(w)
	check(ship.state == Unit.State.DEAD, "tornado contact shreds the airship")
	_free_world(w)


func test_catapult_intercept_two_hits_no_lava() -> void:
	var w: Dictionary = _make_world()
	# Ship first (its spawn ticks the world until it settled at cruise
	# height) — a crewed catapult would use that time to shoot it down early.
	var ship: Airship = _spawn_ship(w, 1, w.nav.cell_to_world(Vector2i(68, 60)))
	# A passenger aboard: a neutral (empty) ship is no target since 2026-09-06.
	_board(w, ship, BRAVE_SCENE, 1)
	var engine: SiegeEngine = w.unit_manager.spawn_unit(
		SIEGE_SCENE, 0, w.nav.cell_to_world(Vector2i(60, 60))) as SiegeEngine
	# Full-crew the catapult quickly (2 needed to fire).
	for i in range(2):
		var b: Brave = w.unit_manager.spawn_unit(BRAVE_SCENE, 0,
			engine.position + Vector3(1.0, 0.0, float(i))) as Brave
		b.order_crew(engine)
	var ticks: int = 0
	while engine.boarded_count() < 2 and ticks < MAX_TICKS:
		_tick_world(w)
		ticks += 1
	engine.order_attack(ship)
	var projectiles_seen: int = 0
	ticks = 0
	while ship.state != Unit.State.DEAD and ticks < MAX_TICKS:
		_tick_world(w)
		ticks += 1
		for p in w.unit_manager.projectiles:
			if p is SiegeShot:
				projectiles_seen = maxi(projectiles_seen, 1)
			check(not (p is LavaSurge), "air shots never spawn lava")
	check(projectiles_seen == 1, "the catapult lobbed at the airship")
	check(ship.state == Unit.State.DEAD, "two air intercepts destroy the airship")
	_free_world(w)


func _crewed_catapult(w: Dictionary, tribe_id: int, pos: Vector3) -> SiegeEngine:
	var engine: SiegeEngine = w.unit_manager.spawn_unit(SIEGE_SCENE, tribe_id, pos) as SiegeEngine
	for i in range(2):
		var b: Brave = w.unit_manager.spawn_unit(BRAVE_SCENE, tribe_id,
			engine.position + Vector3(-1.0, 0.0, float(i))) as Brave
		b.order_crew(engine)
	var ticks: int = 0
	while engine.boarded_count() < 2 and ticks < MAX_TICKS:
		_tick_world(w)
		ticks += 1
	return engine


## Bug fix 2026-12-07 (user report): the catapult locked onto a deck passenger instead of the
## hull, lobbed at the ground below the ship and killed the crew while the ship stayed whole.
func test_catapult_shoots_the_hull_not_the_deck_crew() -> void:
	var w: Dictionary = _make_world()
	var ship: Airship = _spawn_ship(w, 1, w.nav.cell_to_world(Vector2i(68, 60)))
	var passenger: Unit = _board(w, ship, BRAVE_SCENE, 1)
	check(passenger.rides_airborne(), "the passenger rides on deck")
	var engine: SiegeEngine = _crewed_catapult(w, 0, w.nav.cell_to_world(Vector2i(60, 60)))
	# Auto scan: the passenger is found as the hull.
	check(engine._nearest_enemy_unit(engine.fire_range()) == ship,
		"the scan picks the hull, not the passenger")
	# An explicit order on the passenger also goes to the hull and stays an order.
	engine.order_attack(passenger)
	check(engine.attack_target == ship, "an attack order on a passenger targets the hull")
	check(engine._target_ordered, "the redirected order stays an explicit order")
	var ticks: int = 0
	while ship.state != Unit.State.DEAD and ticks < MAX_TICKS:
		_tick_world(w)
		ticks += 1
		for p in w.unit_manager.projectiles:
			check(not (p is LavaSurge), "no ground shot below the ship (no lava)")
	check(ship.state == Unit.State.DEAD, "the hull is shot down")
	_free_world(w)


func test_catapult_follows_its_target_onto_the_airship() -> void:
	var w: Dictionary = _make_world()
	var ship: Airship = _spawn_ship(w, 1, w.nav.cell_to_world(Vector2i(68, 60)))
	_board(w, ship, BRAVE_SCENE, 1)   # manned: an empty ship is nobody's target
	var engine: SiegeEngine = _crewed_catapult(w, 0, w.nav.cell_to_world(Vector2i(60, 60)))
	var walker: Unit = w.unit_manager.spawn_unit(BRAVE_SCENE, 1,
		Vector3(ship.position.x + 2.0, 0.0, ship.position.z))
	engine.order_attack(walker)
	check(engine.attack_target == walker, "a brave on the ground is a normal target")
	walker.order_crew(ship)
	var ticks: int = 0
	while not walker.siege_boarded and ticks < MAX_TICKS:
		_tick_world(w)
		ticks += 1
	check(walker.rides_airborne(), "the target boarded the airship")
	_tick_world(w)
	check(engine.attack_target == ship, "after boarding the catapult switches to the hull")
	check(engine._target_ordered, "the switch keeps the explicit order")
	_free_world(w)


func test_ground_burst_below_the_ship_spares_the_deck_crew() -> void:
	var w: Dictionary = _make_world()
	var ship: Airship = _spawn_ship(w, 1, w.nav.cell_to_world(Vector2i(68, 60)))
	var passenger: Unit = _board(w, ship, BRAVE_SCENE, 1)
	var below: Unit = w.unit_manager.spawn_unit(BRAVE_SCENE, 1,
		Vector3(ship.position.x + 0.5, 0.0, ship.position.z))
	var from: Vector3 = w.nav.cell_to_world(Vector2i(58, 60))
	var shot: SiegeShot = SiegeShot.new()
	shot.setup(0, from, Vector3(ship.position.x, w.td.get_height(ship.position.x,
		ship.position.z), ship.position.z), null, w.unit_manager, w.td, w.building_manager)
	var ticks: int = 0
	while not shot.done and ticks < MAX_TICKS:
		shot.tick(TICK)
		ticks += 1
	check(shot.done, "the stone landed")
	check(ship._hull_hits == 0, "a ground shot passes far below the hull")
	check(passenger.health == passenger.max_health, "the ground burst does not reach the deck")
	check(below.health < below.max_health, "the brave on the ground takes the burst")
	shot.free()
	_free_world(w)


# --- Airborne target rules -------------------------------------------------------------------

func test_airborne_rules_for_deck_crew() -> void:
	var w: Dictionary = _make_world()
	var ship: Airship = _spawn_ship(w, 1, w.nav.cell_to_world(Vector2i(60, 60)))
	var passenger: Unit = _board(w, ship, BRAVE_SCENE, 1)
	check(passenger.is_airborne(), "deck crew counts as airborne")
	# Melee can never engage it.
	var warrior: Unit = w.unit_manager.spawn_unit(
		WARRIOR_SCENE, 0, w.nav.cell_to_world(Vector2i(61, 60)))
	warrior._begin_attack(passenger)
	check(warrior.attack_target != passenger, "melee refuses an airborne target")
	# Preachers cannot convert it.
	check(not passenger.begin_conversion(null, 5.0),
		"airship passengers cannot be pacified")
	# Firewarrior fireballs deal BONUS damage against it (phase 10c: +20 %,
	# down from double — the value lives in Balance, so derive it here).
	var bonus_dmg: int = int(roundf(float(Unit.FIREBALL_DAMAGE)
		* Balance.FIREWARRIOR_AIRBORNE_MULT))
	check(bonus_dmg > Unit.FIREBALL_DAMAGE, "the airborne bonus is a surcharge")
	var fw: Unit = w.unit_manager.spawn_unit(
		FIREWARRIOR_SCENE, 0, w.nav.cell_to_world(Vector2i(64, 60)))
	w.commands.order_attack([fw] as Array[Unit], passenger)
	var ticks: int = 0
	while passenger.health == passenger.max_health \
			and passenger.state != Unit.State.DEAD and ticks < MAX_TICKS:
		_tick_world(w)
		ticks += 1
	check(passenger.health <= passenger.max_health - bonus_dmg,
		"a fireball hit deals the airborne bonus (%d) against deck crew" % bonus_dmg)
	_free_world(w)


func test_lava_never_reaches_the_deck() -> void:
	var w: Dictionary = _make_world()
	var ship: Airship = _spawn_ship(w, 0, w.nav.cell_to_world(Vector2i(60, 60)))
	var passenger: Unit = _board(w, ship, BRAVE_SCENE)
	var surge: LavaSurge = LavaSurge.new()
	surge.setup(Vector3(ship.position.x, 5.0, ship.position.z),
		w.unit_manager, w.td, 3.0, w.building_manager)
	w.unit_manager.register_projectile(surge)
	for i in range(20):
		_tick_world(w)
	check(not passenger.is_burning(), "lava under the ship ignites nobody aboard")
	check(not ship.is_burning(), "the hull cannot be ignited either")
	_free_world(w)


# --- Auto engage (idle / attack-move) ------------------------------------------------------------

func test_idle_ship_with_firewarrior_closes_in_and_fights() -> void:
	var w: Dictionary = _make_world()
	var ship: Airship = _spawn_ship(w, 0, w.nav.cell_to_world(Vector2i(60, 60)))
	_board(w, ship, FIREWARRIOR_SCENE)
	# Enemy inside the deck-boosted AGGRO (13 + 3) but outside fire reach
	# (8 + 3): the idle ship must close in on its own and open fire.
	var victim: Unit = w.unit_manager.spawn_unit(
		BRAVE_SCENE, 1, w.nav.cell_to_world(Vector2i(74, 60)))
	var ticks: int = 0
	while victim.health == victim.max_health and victim.state != Unit.State.DEAD \
			and ticks < MAX_TICKS:
		_tick_world(w)
		ticks += 1
	check(victim.health < victim.max_health or victim.state == Unit.State.DEAD,
		"an idle airship closes to deck reach and its firewarrior fires")
	check(ship._flat_dist(ship.position, victim.position)
			<= Firewarrior.FIRE_RANGE + Airship.RANGE_BONUS + 1.0,
		"the ship stopped once every deck firewarrior could attack")
	_free_world(w)


## An enemy JUST out of reach (gap < arrive_eps) used to make the ship stutter:
## it aimed its approach only reach-1.0 from the enemy, but "arrives" (-> IDLE)
## arrive_eps (~2 m) short of that — still ~1 m OUTSIDE reach — then re-planned a
## tiny hop every _engage_scan. The approach endpoint must be deep enough that,
## after stopping arrive_eps short, the ship rests INSIDE fire reach.
func test_idle_ship_approach_endpoint_reaches_fire_range() -> void:
	var w: Dictionary = _make_world()
	var ship: Airship = _spawn_ship(w, 0, w.nav.cell_to_world(Vector2i(60, 60)))
	_board(w, ship, FIREWARRIOR_SCENE)
	var reach: float = Firewarrior.FIRE_RANGE + Airship.RANGE_BONUS
	# Enemy just barely outside reach — the gap is smaller than arrive_eps.
	var enemy: Unit = w.unit_manager.spawn_unit(
		BRAVE_SCENE, 1, Vector3(ship.position.x + reach + 0.6, 5.0, ship.position.z))
	ship._engage_scan = 0.0
	ship._tick_auto_engage(0.1)
	check(ship.state == Unit.State.MOVE, "the idle ship starts an approach")
	var p: PackedVector3Array = ship._path
	check(p.size() > 0, "an approach path was planned")
	if p.size() > 0:
		var endpoint_gap: float = ship._flat_dist(p[p.size() - 1], enemy.position)
		# Resting position = endpoint + arrive_eps short: it must land within reach.
		check(endpoint_gap + ship.arrive_eps() <= reach - 0.2,
			"the approach endpoint lands the ship inside fire reach (no arrive_eps stutter)")
	_free_world(w)


func test_attack_move_stops_to_fight_and_resumes() -> void:
	var w: Dictionary = _make_world()
	var ship: Airship = _spawn_ship(w, 0, w.nav.cell_to_world(Vector2i(50, 60)))
	_board(w, ship, FIREWARRIOR_SCENE)
	# Weak enemy right beside the flight path; the wave target lies far east.
	var victim: Unit = w.unit_manager.spawn_unit(
		BRAVE_SCENE, 1, w.nav.cell_to_world(Vector2i(70, 62)))
	victim.health = 10
	ship.order_move(w.nav.cell_to_world(Vector2i(100, 60)), false, true)
	var ticks: int = 0
	while victim.state != Unit.State.DEAD and ticks < MAX_TICKS:
		_tick_world(w)
		ticks += 1
	check(victim.state == Unit.State.DEAD,
		"the attack-moving airship stopped and shot the enemy on the way")
	ticks = 0
	while ship.position.x < 95.0 and ticks < MAX_TICKS:
		_tick_world(w)
		ticks += 1
	check(ship.position.x >= 95.0,
		"after the fight the attack-move resumes its route")
	_free_world(w)


## Attack-move (user spec 2026-12-21): the ship closes to reach - 1 m of the enemy it
## meets, stands while the enemy is in reach, and lets it go when it leaves the reach —
## it flies on along its route instead of chasing.
func test_attack_move_holds_at_reach_minus_one_and_lets_fled_go() -> void:
	var w: Dictionary = _make_world()
	var ship: Airship = _spawn_ship(w, 0, w.nav.cell_to_world(Vector2i(50, 60)))
	_board(w, ship, FIREWARRIOR_SCENE)
	var reach: float = Firewarrior.FIRE_RANGE + Airship.RANGE_BONUS
	var foe: Unit = w.unit_manager.spawn_unit(
		BRAVE_SCENE, 1, w.nav.cell_to_world(Vector2i(62, 74)))
	foe.max_health = 100000
	foe.health = 100000
	foe.push_immune = true
	ship.order_move(w.nav.cell_to_world(Vector2i(100, 60)), false, true)
	var ticks: int = 0
	while not (ship.state == Unit.State.IDLE and ship._engaged_unit == foe) and ticks < MAX_TICKS:
		_tick_world(w)
		foe.position = w.nav.cell_to_world(Vector2i(62, 74))   # it stays put
		ticks += 1
	check(ship.state == Unit.State.IDLE and ship._engaged_unit == foe, "the ship stopped for the foe")
	var d: float = UnitManager.rim_dist(ship.position, foe)
	check(d <= reach - Balance.ATTACK_MOVE_RANGE_MARGIN + 0.3 and d >= reach - 3.5,
		"it stands about reach - 1 m off (%.1f m, reach %.1f)" % [d, reach])
	# The foe leaves the reach but stays within the aggro radius: no chase.
	var away: Vector3 = Vector3(foe.position.x - ship.position.x, 0.0, foe.position.z - ship.position.z).normalized()
	var far: Vector3 = ship.position + away * (reach + 2.0)
	far.y = 5.0
	var start_x: float = ship.position.x
	var min_gap: float = INF
	for i in range(200):
		foe.position = far
		_tick_world(w)
		min_gap = minf(min_gap, UnitManager.rim_dist(ship.position, foe))
	check(ship.is_fled_target(foe), "the foe counts as fled")
	check(min_gap > reach - 0.5, "the ship did not chase it (closest %.1f m)" % min_gap)
	check(ship.position.x > start_x + 8.0,
		"it flies on along its route (%.1f m on)" % (ship.position.x - start_x))
	_free_world(w)


## Blob blindness (Nutzerreport 2026-09-08, gleicher Defekt wie bei Katapult
## und Feuerramme): die alte gekappte Zielabfrage liess eigene Einheiten und
## Leichen die 24 Kandidatenplaetze auffressen — ein Zeppelin ueber der EIGENEN
## Armee fand deshalb keinen Feind mehr. Der Blob liegt bei kleinerem z als der
## Feind, weil die alte Abfrage die Rasterzellen von kz0 aufwaerts durchlief.
func test_deck_scan_finds_the_enemy_over_the_own_army() -> void:
	var w: Dictionary = _make_world()
	var ship: Airship = _spawn_ship(w, 0, w.nav.cell_to_world(Vector2i(50, 60)))
	_board(w, ship, FIREWARRIOR_SCENE)
	for i in range(30):
		var off: Vector3 = Vector3(
			float(i % 6) - 2.5, 0.0, float(i / 6) - 4.0)
		var at: Vector3 = ship.position + off
		w.unit_manager.spawn_unit(BRAVE_SCENE, 0, at)
	var foe: Unit = w.unit_manager.spawn_unit(
		BRAVE_SCENE, 1, ship.position + Vector3(0.0, 0.0, 8.0))
	w.unit_manager.tick(TICK)   # Rasterneuaufbau, damit die Abfrage alle sieht
	check(ship._best_enemy(Firewarrior.RANGED_AGGRO + Airship.RANGE_BONUS) == foe,
		"der Deckscan findet den Feind trotz 30 eigener Einheiten davor")
	_free_world(w)


func test_passive_move_never_stops_and_warrior_ship_never_engages() -> void:
	var w: Dictionary = _make_world()
	var ship: Airship = _spawn_ship(w, 0, w.nav.cell_to_world(Vector2i(50, 60)))
	_board(w, ship, WARRIOR_SCENE)
	w.unit_manager.spawn_unit(BRAVE_SCENE, 1, w.nav.cell_to_world(Vector2i(60, 61)))
	# Warrior-only ship on an ATTACK-move: nothing aboard can act — it flies on.
	ship.order_move(w.nav.cell_to_world(Vector2i(80, 60)), false, true)
	var ticks: int = 0
	while ship.state == Unit.State.MOVE and ticks < MAX_TICKS:
		_tick_world(w)
		ticks += 1
	check(ship.position.x > 75.0,
		"a warrior-only airship never stops for enemies (nothing it can do)")
	_free_world(w)


func test_idle_ship_holds_position_no_stutter() -> void:
	var w: Dictionary = _make_world()
	var ship: Airship = _spawn_ship(w, 0, w.nav.cell_to_world(Vector2i(60, 60)))
	_board(w, ship, PREACHER_SCENE)
	# Convertible enemy well inside the deck convert reach (5 + 3): the standing
	# ship must HOLD and convert it — never inch forward or toggle into MOVE
	# (the attack-move stutter, caused by re-closing on a target that drifts a
	# few cm past the stop line). A preacher target sits still (no knockback), so
	# any hull movement here is the stutter itself. Deliberately NOT a firewarrior
	# ship: its fireballs knock the lone target out of reach, which is a genuine
	# (correct) chase, not the bug under test.
	var victim: Unit = w.unit_manager.spawn_unit(
		BRAVE_SCENE, 1, Vector3(ship.position.x + 4.0, 0.0, ship.position.z))
	var start_x: float = ship.position.x
	var moved: float = 0.0
	var move_ticks: int = 0
	var engaged: bool = false
	for i in range(200):
		_tick_world(w)
		moved = maxf(moved, absf(ship.position.x - start_x))
		if ship.state == Unit.State.MOVE:
			move_ticks += 1
		engaged = engaged or victim.state == Unit.State.SIT or victim.tribe_id == 0
	check(move_ticks == 0,
		"the standing ship never re-enters MOVE while an enemy stays in reach (no stutter)")
	check(moved < 0.6, "the ship holds position instead of inching forward (drift %.2f m)" % moved)
	check(engaged, "the deck preacher engages the in-reach enemy from a standstill")
	_free_world(w)


func test_preacher_ship_closes_in_and_converts_on_attack_move() -> void:
	var w: Dictionary = _make_world()
	var ship: Airship = _spawn_ship(w, 0, w.nav.cell_to_world(Vector2i(50, 60)))
	_board(w, ship, PREACHER_SCENE)
	check(ship._has_deck_preacher(), "the ship reports its deck preacher")
	# Enemy inside the deck-boosted preacher AGGRO (8 + 3) but outside convert
	# reach (5 + 3): a preacher-only ship on attack-move must close in on its
	# own and convert it (the bug: only firewarriors drove the auto-engage, so
	# a preacher ship flew straight past without ever converting).
	var victim: Unit = w.unit_manager.spawn_unit(
		BRAVE_SCENE, 1, w.nav.cell_to_world(Vector2i(60, 60)))
	ship.order_move(w.nav.cell_to_world(Vector2i(100, 60)), false, true)
	var ticks: int = 0
	while victim.tribe_id != 0 and ticks < MAX_TICKS:
		_tick_world(w)
		ticks += 1
	check(victim.tribe_id == 0,
		"the attack-moving preacher ship closed in and converted the enemy")
	_free_world(w)


func test_passive_move_preacher_ship_marches_through() -> void:
	var w: Dictionary = _make_world()
	var ship: Airship = _spawn_ship(w, 0, w.nav.cell_to_world(Vector2i(50, 60)))
	_board(w, ship, PREACHER_SCENE)
	w.unit_manager.spawn_unit(BRAVE_SCENE, 1, w.nav.cell_to_world(Vector2i(60, 60)))
	# PASSIVE move (not aggressive): the ship flies on past the enemy without
	# stopping to convert — only an attack-move auto-engages.
	ship.order_move(w.nav.cell_to_world(Vector2i(80, 60)), false, false)
	var ticks: int = 0
	while ship.state == Unit.State.MOVE and ticks < MAX_TICKS:
		_tick_world(w)
		ticks += 1
	check(ship.position.x > 75.0,
		"a passive-move preacher ship never stops for enemies")
	_free_world(w)


func test_deck_firewarrior_autofires_at_buildings() -> void:
	var w: Dictionary = _make_world()
	var ship: Airship = _spawn_ship(w, 0, w.nav.cell_to_world(Vector2i(60, 60)))
	_board(w, ship, FIREWARRIOR_SCENE)
	# Enemy hut inside deck reach — no order given at all.
	var hut: Building = w.building_manager.place(HUT_SCENE, w.tribe1,
		Vector2i(64, 60), 0, true)
	var ticks: int = 0
	while hut.health == hut.max_health and ticks < MAX_TICKS:
		_tick_world(w)
		ticks += 1
	check(hut.health < hut.max_health,
		"deck firewarriors free-fire at enemy buildings in reach")
	_free_world(w)


# --- Deck deaths & incapacitated crews ------------------------------------------------------------

func test_killed_passenger_falls_and_dies_at_roll_end() -> void:
	var w: Dictionary = _make_world()
	var ship: Airship = _spawn_ship(w, 0, w.nav.cell_to_world(Vector2i(60, 60)))
	var passenger: Unit = _board(w, ship, BRAVE_SCENE)
	passenger.take_damage(999)
	check(passenger.state != Unit.State.DEAD,
		"the lethal hit does not kill the passenger standing at 12 m")
	check(passenger.state == Unit.State.THROWN, "it tumbles off the deck instead")
	var ticks: int = 0
	while passenger.state != Unit.State.DEAD and ticks < MAX_TICKS:
		_tick_world(w)
		ticks += 1
	check(passenger.state == Unit.State.DEAD,
		"the passenger rolls out below and dies at the end of the roll")
	check(ship.state != Unit.State.DEAD, "the ship itself is unharmed")
	_free_world(w)


func test_incapacitated_crew_disables_the_vehicle() -> void:
	var w: Dictionary = _make_world()
	var engine: SiegeEngine = w.unit_manager.spawn_unit(
		SIEGE_SCENE, 0, w.nav.cell_to_world(Vector2i(60, 60))) as SiegeEngine
	var crew: Unit = _board(w, engine, BRAVE_SCENE)
	check(engine.active_crew_count() == 1, "boarded crew serves the vehicle")
	# Pacified by a preacher (SIT): still boarded, but unable to serve.
	var preacher: Unit = w.unit_manager.spawn_unit(
		PREACHER_SCENE, 1, w.nav.cell_to_world(Vector2i(62, 60)))
	check(crew.begin_conversion(preacher, 60.0), "the crew member is pacified")
	check(engine.boarded_count() == 1, "it still counts as boarded (no hijack)")
	check(engine.active_crew_count() == 0, "but it cannot serve while sitting")
	engine.order_move(w.nav.cell_to_world(Vector2i(70, 60)))
	check(engine.state != Unit.State.MOVE,
		"a vehicle with a fully pacified crew cannot move")
	_free_world(w)


# --- UI helpers (range ring, pick size, group boarding) -----------------------------------------

func test_range_ring_and_pick_size() -> void:
	check_near(RangeRenderer.range_for_kind(&"airship"),
		Firewarrior.FIRE_RANGE + Balance.AIRSHIP_RANGE_BONUS,
		"the airship shows its deck fire reach (8 + 3)")
	check(RangeRenderer._color_for(&"airship") != Color.WHITE,
		"the airship ring has its own colour")
	var ship: Airship = Airship.new()
	check(ship.pick_size_m().x >= 6.0 and ship.pick_size_m().y >= 3.0,
		"the airship's pick rect covers the whole balloon")
	var ram: FireRam = FireRam.new()
	check(ram.pick_size_m().y > 1.44, "ground vehicles get a hull-sized pick rect")
	var brave_probe: Brave = Brave.new()
	check(brave_probe.pick_size_m() == Vector2.ZERO,
		"foot units keep the default sprite pick size")
	# Elongated, facing-oriented selection ring + deck-corner pick points.
	check(ship.selection_ring_oriented(), "the airship ring aligns to its heading")
	check(ship.selection_ring_extents().y > ship.selection_ring_extents().x,
		"the ring is longer along the deck than across it")
	check(ship.pick_world_points().size() >= 4,
		"the airship exposes deck-corner pick points for corner clicks")
	check(not brave_probe.selection_ring_oriented(),
		"foot units keep the plain circular ring")
	ship.free()
	ram.free()
	brave_probe.free()


## Regression (Spieltest 4): deck passengers must not be shoved+Y-snapped to the
## ground by the crowd separation when the ship passes over own ground units
## (they used to flicker/vanish). rides_airborne() opts them out.
func test_deck_passenger_survives_separation_over_ground_unit() -> void:
	var w: Dictionary = _make_world()
	var ship: Airship = _spawn_ship(w, 0, w.nav.cell_to_world(Vector2i(60, 60)))
	var passenger: Unit = _board(w, ship, BRAVE_SCENE)
	check(passenger.rides_airborne(), "the passenger rides airborne on the deck")
	# Park an own ground unit exactly under the passenger's deck slot.
	var ground: Unit = w.unit_manager.spawn_unit(BRAVE_SCENE, 0,
		Vector3(passenger.position.x, 0.0, passenger.position.z))
	var min_y: float = INF
	for i in range(40):
		ground.position.x = passenger.position.x
		ground.position.z = passenger.position.z
		ground._sync_soa_pos()
		_tick_world(w)
		min_y = minf(min_y, passenger.position.y)
	check(min_y > 5.0 + Airship.FLY_HEIGHT * 0.5,
		"the deck passenger stays at altitude (never snapped onto the ground unit)")
	_free_world(w)


# --- Separation: airships don't fully overlap, ignore ground layer -------------

## Two airships spawned on the same spot shove apart to a small gap (no 100 %
## overlap) and stay at altitude while doing it.
func test_airships_do_not_fully_overlap() -> void:
	var w: Dictionary = _make_world()
	var a: Airship = _spawn_ship(w, 0, w.nav.cell_to_world(Vector2i(60, 60)))
	var b: Airship = _spawn_ship(w, 0, w.nav.cell_to_world(Vector2i(60, 60)))
	# Force a full overlap, then let the separation shove them apart.
	b.position.x = a.position.x
	b.position.z = a.position.z
	b._sync_soa_pos()
	for i in range(40):
		_tick_world(w)
	var gap: float = Vector2(a.position.x - b.position.x,
		a.position.z - b.position.z).length()
	check(gap > 1.0, "the two airships pushed apart (no full overlap), gap=%.2f" % gap)
	check(a.position.y > 5.0 + Airship.FLY_HEIGHT * 0.5
		and b.position.y > 5.0 + Airship.FLY_HEIGHT * 0.5,
		"both stayed at altitude while separating (no ground snap)")
	_free_world(w)


## An airship is NOT pushed by the ground vehicle it flies over (different
## separation layer).
func test_airship_not_pushed_by_ground_vehicle() -> void:
	var w: Dictionary = _make_world()
	var ship: Airship = _spawn_ship(w, 0, w.nav.cell_to_world(Vector2i(60, 60)))
	_board(w, ship, BRAVE_SCENE)   # crew aboard -> no idle drift to muddy the test
	# A friendly catapult parked directly under the hull.
	var engine: SiegeEngine = w.unit_manager.spawn_unit(
		SIEGE_SCENE, 0, Vector3(ship.position.x, 0.0, ship.position.z)) as SiegeEngine
	var sx: float = ship.position.x
	var sz: float = ship.position.z
	for i in range(30):
		engine.position.x = ship.position.x
		engine.position.z = ship.position.z
		engine._sync_soa_pos()
		_tick_world(w)
	var moved: float = Vector2(ship.position.x - sx, ship.position.z - sz).length()
	check(moved < 0.2, "the airship is not shoved by the ground vehicle below it")
	_free_world(w)


# --- Attack target priority: firewarriors & catapults first -------------------

func test_airship_target_priority_scoring() -> void:
	var w: Dictionary = _make_world()
	var ship: Airship = _spawn_ship(w, 0, w.nav.cell_to_world(Vector2i(60, 60)))
	var fw: Unit = w.unit_manager.spawn_unit(FIREWARRIOR_SCENE, 1, Vector3(40, 5, 40))
	var brave: Unit = w.unit_manager.spawn_unit(BRAVE_SCENE, 1, Vector3(42, 5, 40))
	var engine: SiegeEngine = w.unit_manager.spawn_unit(
		SIEGE_SCENE, 1, Vector3(44, 5, 40)) as SiegeEngine
	var crew: Unit = w.unit_manager.spawn_unit(BRAVE_SCENE, 1, Vector3(45, 5, 40))
	crew.order_crew(engine)
	check(ship._enemy_priority(fw) == 2, "enemy firewarriors rank highest")
	check(ship._enemy_priority(crew) == 1, "catapult crew ranks above plain units")
	check(ship._enemy_priority(brave) == 0, "a plain brave has no priority")
	_free_world(w)


## The deck scan picks the enemy firewarrior even when a brave is closer.
func test_airship_prefers_firewarrior_over_nearer_brave() -> void:
	var w: Dictionary = _make_world()
	var ship: Airship = _spawn_ship(w, 0, w.nav.cell_to_world(Vector2i(60, 60)))
	var brave: Unit = w.unit_manager.spawn_unit(
		BRAVE_SCENE, 1, Vector3(ship.position.x + 3.0, 5.0, ship.position.z))
	var fw: Unit = w.unit_manager.spawn_unit(
		FIREWARRIOR_SCENE, 1, Vector3(ship.position.x + 7.0, 5.0, ship.position.z))
	_tick_world(w)   # populate the spatial hash
	brave.position = Vector3(ship.position.x + 3.0, 5.0, ship.position.z)
	brave._sync_soa_pos()
	fw.position = Vector3(ship.position.x + 7.0, 5.0, ship.position.z)
	fw._sync_soa_pos()
	check(ship._best_enemy(30.0) == fw,
		"the airship targets the farther firewarrior over the nearer brave")
	_free_world(w)


## A watchtower manned by a firewarrior outranks a plain building as a target.
func test_airship_building_priority_prefers_manned_tower() -> void:
	var w: Dictionary = _make_world()
	var ship: Airship = _spawn_ship(w, 0, w.nav.cell_to_world(Vector2i(60, 60)))
	var hut = w.building_manager.place(HUT_SCENE, w.tribe1, Vector2i(58, 58), 0, true)
	var tower: Watchtower = w.building_manager.place(
		WATCHTOWER_SCENE, w.tribe1, Vector2i(66, 66), 0, true) as Watchtower
	check(hut != null and tower != null, "both enemy buildings placed")
	check(ship._building_priority(tower) == 0, "an empty tower has no bonus")
	var fw: Unit = w.unit_manager.spawn_unit(
		FIREWARRIOR_SCENE, 1, tower.edge_spawn_position())
	tower.admit_crew(fw)
	check(ship._building_priority(tower) == 1, "a firewarrior-manned tower is prioritised")
	check(ship._nearest_enemy_building_by_wall(60.0) == tower,
		"the airship picks the manned tower over the nearer hut")
	_free_world(w)


# --- Pathfinding: two ships ordered to one point both settle (no circling) -----

## Arrival tolerance: an airship arrives when within ~its separation radius of
## the target; ground units keep the pinpoint tolerance.
func test_arrive_eps_airship_vs_ground() -> void:
	var ship: Airship = Airship.new()
	var brave: Brave = Brave.new()
	check(brave.arrive_eps() == Unit.ARRIVE_EPS, "ground units arrive pinpoint")
	check(ship.arrive_eps() >= ship.vehicle_separation - 0.001,
		"an airship arrives within ~one separation radius of the target")
	check(ship.arrive_eps() > brave.arrive_eps(), "the airship tolerance is wider")
	ship.free()
	brave.free()


## Two airships right-clicked to the SAME point both reach IDLE (no endless
## circling) and settle apart, near the target.
func test_two_airships_move_to_one_point_both_settle() -> void:
	var w: Dictionary = _make_world()
	var a: Airship = _spawn_ship(w, 0, w.nav.cell_to_world(Vector2i(56, 60)))
	var b: Airship = _spawn_ship(w, 0, w.nav.cell_to_world(Vector2i(58, 62)))
	_board(w, a, BRAVE_SCENE)
	_board(w, b, BRAVE_SCENE)
	var target: Vector3 = w.nav.cell_to_world(Vector2i(72, 60))
	w.commands.order_move([a, b] as Array[Unit], target)
	var ticks: int = 0
	while (a.state == Unit.State.MOVE or b.state == Unit.State.MOVE) and ticks < MAX_TICKS:
		_tick_world(w)
		ticks += 1
	check(a.state == Unit.State.IDLE and b.state == Unit.State.IDLE,
		"both airships stop (neither circles forever) — %d ticks" % ticks)
	var gap: float = Vector2(a.position.x - b.position.x,
		a.position.z - b.position.z).length()
	check(gap > a.vehicle_separation * 0.8,
		"they settle apart, not stacked (gap=%.2f)" % gap)
	var flat_t: Vector2 = Vector2(target.x, target.z)
	check(Vector2(a.position.x, a.position.z).distance_to(flat_t) < 6.0
		and Vector2(b.position.x, b.position.z).distance_to(flat_t) < 6.0,
		"both end up near the ordered point")
	_free_world(w)


## A single airship sent onto a spot another ship already occupies settles at
## the bubble edge (IDLE) instead of circling; the parked ship holds/accepts it.
func test_airship_ordered_onto_occupied_spot_settles() -> void:
	var w: Dictionary = _make_world()
	var parked: Airship = _spawn_ship(w, 0, w.nav.cell_to_world(Vector2i(70, 60)))
	var mover: Airship = _spawn_ship(w, 0, w.nav.cell_to_world(Vector2i(56, 60)))
	_board(w, parked, BRAVE_SCENE)
	_board(w, mover, BRAVE_SCENE)
	mover.order_move(parked.position)
	var ticks: int = 0
	while mover.state == Unit.State.MOVE and ticks < MAX_TICKS:
		_tick_world(w)
		ticks += 1
	check(mover.state == Unit.State.IDLE,
		"the mover reaches the occupied point and stops (no circling) — %d ticks" % ticks)
	var gap: float = Vector2(parked.position.x - mover.position.x,
		parked.position.z - mover.position.z).length()
	check(gap > parked.vehicle_separation * 0.8,
		"it settles at the bubble edge, not on top (gap=%.2f)" % gap)
	_free_world(w)


func test_group_order_fills_free_slots_only() -> void:
	var w: Dictionary = _make_world()
	var ship: Airship = _spawn_ship(w, 0, w.nav.cell_to_world(Vector2i(60, 60)))
	# Group like the reported case: the vehicle itself plus MORE people than
	# free slots — order_crew must fill up the crew and leave the rest alone.
	var group: Array[Unit] = [ship]
	for i in range(8):
		group.append(w.unit_manager.spawn_unit(BRAVE_SCENE, 0,
			Vector3(ship.position.x + 2.0 + float(i), 0.0, ship.position.z)))
	w.commands.order_crew(group, ship)
	var recruits: int = 0
	for u in group:
		if u != ship and u.siege_engine == ship:
			recruits += 1
	check(recruits == Airship.MAX_CREW,
		"exactly max_crew units are sent aboard (vehicle itself never crews)")
	check(ship.crew_count() == Airship.MAX_CREW, "the crew list is filled up")
	# The two surplus braves were not interrupted.
	var untouched: int = 0
	for u in group:
		if u != ship and u.siege_engine == null:
			untouched += 1
	check(untouched == 2, "surplus units keep doing what they did")
	_free_world(w)


# --- Explosion, unload, drift ------------------------------------------------------------------

func test_explosion_hurls_passengers_down() -> void:
	var w: Dictionary = _make_world()
	var ship: Airship = _spawn_ship(w, 0, w.nav.cell_to_world(Vector2i(60, 60)))
	var brave: Unit = _board(w, ship, BRAVE_SCENE)
	var warrior: Unit = _board(w, ship, WARRIOR_SCENE)
	ship.explode()
	check(ship.state == Unit.State.DEAD, "the ship is gone")
	# 30 explosion damage + 30 fall damage = a full brave life.
	var ticks: int = 0
	while warrior.state == Unit.State.THROWN or warrior.state == Unit.State.ROLL:
		_tick_world(w)
		ticks += 1
		if ticks >= MAX_TICKS:
			break
	check(brave.state == Unit.State.DEAD,
		"a brave (60 HP) dies to explosion + 12 m fall")
	check(warrior.state != Unit.State.DEAD, "a warrior (120 HP) survives hurt")
	check(warrior.health <= warrior.max_health - 60,
		"the warrior took explosion AND fall damage")
	_free_world(w)


## Regression (Spieltest 5): a shot-down firewarrior is HURLED off the deck —
## not killed instantly at altitude (user bug). With 65 HP it now SURVIVES the
## 60-damage crash (CRASH_DAMAGE*2), rolling out hurt instead of dying.
func test_shot_down_firewarrior_is_thrown_and_survives() -> void:
	var w: Dictionary = _make_world()
	var ship: Airship = _spawn_ship(w, 0, w.nav.cell_to_world(Vector2i(60, 60)))
	var fw: Unit = _board(w, ship, FIREWARRIOR_SCENE)
	ship.explode()
	check(fw.state == Unit.State.THROWN or fw.state == Unit.State.ROLL,
		"the firewarrior is flung off the deck, not killed on the spot")
	check(fw.state != Unit.State.DEAD, "it is still alive at the moment of the crash")
	var ticks: int = 0
	while (fw.state == Unit.State.THROWN or fw.state == Unit.State.ROLL) \
			and ticks < MAX_TICKS:
		_tick_world(w)
		ticks += 1
	check(fw.state != Unit.State.DEAD,
		"the 65-HP firewarrior survives the 60-damage crash once tumbled")
	check(fw.health < fw.max_health, "it took the crash damage")
	_free_world(w)


## Regression (Spieltest 5b): the SAME catapult shot that bursts the hull also
## sends a shockwave over the just-hurled crew — a thrown passenger must not be
## deleted in mid-air by that follow-up hit; the death stays deferred to
## roll-out (user bug: "sterben durch Einschlag/Explosion, bevor sie fallen").
func test_thrown_passenger_survives_a_followup_hit_midair() -> void:
	var w: Dictionary = _make_world()
	var ship: Airship = _spawn_ship(w, 0, w.nav.cell_to_world(Vector2i(60, 60)))
	var fw: Unit = _board(w, ship, FIREWARRIOR_SCENE)
	ship.explode()
	check(fw.state == Unit.State.THROWN, "the crew is airborne right after the burst")
	# Simulate the intercept's shockwave landing on the falling firewarrior.
	fw.take_damage(1000)
	check(fw.state != Unit.State.DEAD,
		"the follow-up shockwave does NOT kill it in mid-air")
	var ticks: int = 0
	while fw.state != Unit.State.DEAD and ticks < MAX_TICKS:
		_tick_world(w)
		ticks += 1
	check(fw.state == Unit.State.DEAD, "it still dies after tumbling to the ground")
	_free_world(w)


## Regression (Spieltest 5b): a lethal hit on a passenger WHILE it rides the
## deck (e.g. the first air-intercept shockwave) hurls it off and kills it on
## the ground, never leaving it dead at altitude.
func test_lethal_hit_while_riding_throws_off_and_kills_on_ground() -> void:
	var w: Dictionary = _make_world()
	var ship: Airship = _spawn_ship(w, 0, w.nav.cell_to_world(Vector2i(60, 60)))
	var fw: Unit = _board(w, ship, FIREWARRIOR_SCENE)
	fw.take_damage(1000)   # far more than a firewarrior's life, while aboard
	check(fw.state == Unit.State.THROWN,
		"a lethal hit aboard converts into a fall (thrown off the deck)")
	check(fw.state != Unit.State.DEAD, "it is not left dead standing at altitude")
	# The landing roll scales with the drop like a cliff fall (user spec: a
	# visible crash-tumble across the ground, not the 0.4 s mini roll).
	check(fw._throw_roll_duration >= 0.95,
		"the landing roll is drop-scaled (%.2f s)" % fw._throw_roll_duration)
	var ticks: int = 0
	while fw.state != Unit.State.DEAD and ticks < MAX_TICKS:
		_tick_world(w)
		ticks += 1
	check(fw.state == Unit.State.DEAD, "it dies at roll-out on the ground")
	_free_world(w)


## Spieltest 5: the hull fire is the shared 2D flame billboard (is_burning +
## burn_fx_*), not a 3D sphere — placed high so it shows above the balloon.
func test_hull_fire_uses_2d_flame() -> void:
	var w: Dictionary = _make_world()
	var ship: Airship = _spawn_ship(w, 1, w.nav.cell_to_world(Vector2i(60, 60)))
	check(not ship.is_burning(), "an intact hull is not burning")
	ship.register_hull_hit(ship.position)
	check(ship.state != Unit.State.DEAD, "one hit only damages it")
	check(ship.is_burning(), "the damaged hull burns (drives the 2D flame billboard)")
	check(ship.burn_fx_height() > 4.0, "the flame sits high above the balloon")
	_free_world(w)


## Spieltest 5: deck firewarriors/preachers must SHOW their attack animation —
## their own per-frame _apply_animation used to reset it (they tick, unlike
## housed tower crew). crew_action_anim carries the ship-driven anim.
func test_deck_crew_shows_attack_animation() -> void:
	var w: Dictionary = _make_world()
	var ship: Airship = _spawn_ship(w, 0, w.nav.cell_to_world(Vector2i(60, 60)))
	var fw: Unit = _board(w, ship, FIREWARRIOR_SCENE)
	var enemy: Unit = w.unit_manager.spawn_unit(
		BRAVE_SCENE, 1, ship.position + Vector3(6.0, -ship.position.y + 5.0, 0.0))
	enemy.position.y = 5.0
	enemy._sync_soa_pos()
	for i in range(20):
		enemy.position = Vector3(ship.position.x + 6.0, 5.0, ship.position.z)
		enemy._sync_soa_pos()
		_tick_world(w)
	check(fw.anim_base_name == &"throw",
		"the deck firewarrior shows its throw animation while firing")
	_free_world(w)


func test_crash_over_water_drowns_the_crew() -> void:
	var td: TerrainData = _flat_terrain()
	for z in range(td.size):
		for x in range(60, 70):
			td.set_vertex_height(x, z, 0.0)
	var w: Dictionary = _make_world(td)
	var ship: Airship = _spawn_ship(w, 0, w.nav.cell_to_world(Vector2i(50, 60)))
	var brave: Unit = _board(w, ship, BRAVE_SCENE)
	# Fly out over the water, then blow it up mid-channel.
	ship.order_move(w.nav.cell_to_world(Vector2i(80, 60)))
	var ticks: int = 0
	while ship.position.x < 64.0 and ticks < MAX_TICKS:
		_tick_world(w)
		ticks += 1
	ship.explode()
	ticks = 0
	while brave.state != Unit.State.DEAD and ticks < MAX_TICKS:
		_tick_world(w)
		ticks += 1
	check(brave.state == Unit.State.DEAD, "falling into water drowns the passenger")
	_free_world(w)


func test_unload_drops_all_passengers_at_the_target() -> void:
	var w: Dictionary = _make_world()
	var ship: Airship = _spawn_ship(w, 0, w.nav.cell_to_world(Vector2i(60, 60)))
	var a: Unit = _board(w, ship, BRAVE_SCENE)
	var b: Unit = _board(w, ship, WARRIOR_SCENE)
	var dest: Vector3 = w.nav.cell_to_world(Vector2i(80, 60))
	ship.order_unload(dest)
	var ticks: int = 0
	while (a.siege_boarded or b.siege_boarded) and ticks < MAX_TICKS:
		_tick_world(w)
		ticks += 1
	check(not a.siege_boarded and not b.siege_boarded, "both passengers were dropped")
	ticks = 0
	while (a.state == Unit.State.THROWN or b.state == Unit.State.THROWN) \
			and ticks < MAX_TICKS:
		_tick_world(w)
		ticks += 1
	check(a.state != Unit.State.DEAD and b.state != Unit.State.DEAD,
		"a controlled drop is harmless")
	check(a._flat_dist(a.position, dest) < 8.0, "dropped near the unload target")
	check(w.nav.is_cell_walkable(w.nav.world_to_cell(a.position)),
		"passengers land on walkable ground")
	_free_world(w)


## Ein herrenloses Luftschiff ist kein Dauerzustand (Nutzervorgabe 2026-09-10):
## es treibt zwar heim, sprengt sich aber wie jedes andere Fahrzeug nach
## CrewedVehicle.UNCREWED_LIFETIME ohne Besatzung. Bis dahin war der Zeppelin
## der EINZIGE Fahrzeugtyp, der sich davon ausgenommen hat.
##
## Der Zaehler wird vorgestellt statt 180 s auszuticken: der gepruefte Pfad
## (Prune-Block -> _no_crew_time -> _destroy_vehicle) laeuft damit vollstaendig,
## nur eben ohne 1800 Leertakte.
func test_an_abandoned_airship_blows_up_like_every_vehicle() -> void:
	var w: Dictionary = _make_world()
	var ship: Airship = _spawn_ship(w, 0, w.nav.cell_to_world(Vector2i(40, 40)))
	check(ship.destroys_when_uncrewed(),
		"the airship is no longer exempt from the crewless self-destruct")
	check(ship.crew.is_empty(), "and it really has nobody aboard")
	ship._no_crew_time = CrewedVehicle.UNCREWED_LIFETIME - 2.0
	var ticks: int = 0
	while ship.state != Unit.State.DEAD and ticks < 200:
		_tick_world(w)
		ticks += 1
	check(ship.state == Unit.State.DEAD,
		"the abandoned ship destroyed itself (%.1f s of grace)"
		% CrewedVehicle.UNCREWED_LIFETIME)
	_free_world(w)


## Gegenprobe: mit Besatzung laeuft der Zaehler gar nicht erst.
func test_a_crewed_airship_never_times_out() -> void:
	var w: Dictionary = _make_world()
	var ship: Airship = _spawn_ship(w, 0, w.nav.cell_to_world(Vector2i(40, 40)))
	_board(w, ship, BRAVE_SCENE)
	ship._no_crew_time = CrewedVehicle.UNCREWED_LIFETIME - 2.0
	for i in range(200):
		_tick_world(w)
	check(ship.state != Unit.State.DEAD, "a manned ship is never abandoned")
	check_near(ship._no_crew_time, 0.0, "and the timer was reset by its crew")
	_free_world(w)


func test_empty_ship_drifts_toward_the_start_island() -> void:
	var td: TerrainData = _flat_terrain()
	for z in range(td.size):
		for x in range(40, 128):
			td.set_vertex_height(x, z, 0.0)
	var w: Dictionary = _make_world(td)
	w.building_manager.place(REINC_SCENE, w.tribe, Vector2i(20, 60), 0, true)
	# Empty ship stranded far out over the water.
	var ship: Airship = _spawn_ship(w, 0, w.nav.cell_to_world(Vector2i(80, 60)))
	var start_x: float = ship.position.x
	for i in range(300):
		_tick_world(w)
	check(ship.position.x < start_x - 5.0,
		"the empty airship drifts back toward the start-base island")
	_free_world(w)


# --- Phantom crew: recruits that never board (Bugfix Nutzertest 2026-08-04) ---
# An enemy zeppelin had six INVISIBLE firewarriors aboard: it could neither be
# attacked nor crewed although a (gold) ring was drawn around it; eventually two
# own units got in, six passengers showed up, and ejecting one revealed an enemy.
#
# Cause: a recruit that is registered as crew but has not boarded held its slot
# forever — the leash only governs BOARDED members, and there was no deadline. So
# boarded_count() stayed 0 (= "unmanned/neutral" for every system that asks) while
# all max_crew slots were taken, and after a takeover the previous owner's
# recruits stayed in the crew list of the now-own ship.

func test_recruit_that_never_boards_frees_its_slot() -> void:
	var w: Dictionary = _make_world()
	var ship: Airship = _spawn_ship(w, 1, w.nav.cell_to_world(Vector2i(60, 60)))
	# A recruit far away that cannot reach the ship in time.
	var stuck: Unit = w.unit_manager.spawn_unit(
		FIREWARRIOR_SCENE, 1, w.nav.cell_to_world(Vector2i(20, 20)))
	stuck.order_crew(ship)
	check(ship.crew_count() == 1, "the recruit holds a crew slot while walking")
	check(ship.boarded_count() == 0, "but nobody is aboard")
	# Freeze it in place so it can never arrive, then wait out the deadline.
	var deadline: int = int(Balance.VEHICLE_CREW_BOARD_TIMEOUT / TICK) + 40
	for i in range(deadline):
		stuck.position = w.nav.cell_to_world(Vector2i(20, 20))
		_tick_world(w)
		if ship.crew_count() == 0:
			break
	check(not stuck.siege_boarded, "the recruit never boarded")
	check(ship.crew_count() == 0,
		"a recruit that never boards is dropped and frees its slot")
	check(stuck.siege_engine != ship, "and is released from the vehicle")
	_free_world(w)


func test_phantom_recruits_do_not_block_all_slots() -> void:
	var w: Dictionary = _make_world()
	var ship: Airship = _spawn_ship(w, 1, w.nav.cell_to_world(Vector2i(60, 60)))
	# Fill EVERY slot with unreachable recruits — the reported situation.
	var ghosts: Array[Unit] = []
	for i in range(Airship.MAX_CREW):
		var g: Unit = w.unit_manager.spawn_unit(
			FIREWARRIOR_SCENE, 1, w.nav.cell_to_world(Vector2i(20, 20 + i)))
		g.order_crew(ship)
		ghosts.append(g)
	check(ship.crew_count() == Airship.MAX_CREW, "all slots claimed by ghosts")
	check(ship.boarded_count() == 0,
		"and the ship reads as unmanned — that is the trap")
	var deadline: int = int(Balance.VEHICLE_CREW_BOARD_TIMEOUT / TICK) + 40
	for i in range(deadline):
		for g: Unit in ghosts:
			if is_instance_valid(g):
				g.position = w.nav.cell_to_world(Vector2i(20, 20 + ghosts.find(g)))
		_tick_world(w)
		if ship.crew_count() == 0:
			break
	check(ship.crew_count() == 0, "all phantom recruits timed out")
	# Now the ship is genuinely capturable again.
	var raider: Unit = _board(w, ship, BRAVE_SCENE, 0)
	check(raider.siege_boarded and ship.tribe_id == 0,
		"the freed-up ship can be captured")
	_free_world(w)


func test_takeover_drops_the_previous_owners_inbound_recruits() -> void:
	var w: Dictionary = _make_world()
	var ship: Airship = _spawn_ship(w, 1, w.nav.cell_to_world(Vector2i(60, 60)))
	# Enemy recruit on its way (slot held, not aboard).
	var inbound: Unit = w.unit_manager.spawn_unit(
		FIREWARRIOR_SCENE, 1, w.nav.cell_to_world(Vector2i(30, 30)))
	inbound.order_crew(ship)
	check(inbound in ship.crew, "the enemy recruit is registered as crew")
	# The player boards the (still unmanned) ship and takes it over.
	var raider: Unit = _board(w, ship, BRAVE_SCENE, 0)
	check(ship.tribe_id == 0 and raider.siege_boarded, "the ship changed hands")
	check(not (inbound in ship.crew),
		"the previous owner's inbound recruit is dropped on takeover")
	check(inbound.siege_engine != ship, "and is released")
	check(ship.crew_count() == 1, "only the new owner's crew is left")
	_free_world(w)


# --- Bugfixes aus dem Nutzertest (2026-09-02) --------------------------------------

## Deck firewarriors auto-attacked the enemy REINCARNATION SITE: it is
## invulnerable (10d) and not a legal target (10g), so every shot at it was
## thrown away. order_attack_building refused it from the start — the auto scan
## did not, which is where the wasted shots came from.
func test_deck_guns_never_pick_the_reincarnation_site() -> void:
	var w: Dictionary = _make_world()
	var ship: Airship = _spawn_ship(w, 0, w.nav.cell_to_world(Vector2i(60, 60)))
	_board(w, ship, FIREWARRIOR_SCENE)
	var site: Building = w.building_manager.place(
		REINC_SCENE, w.tribe1, Vector2i(62, 60), 0, true)
	check(ship._nearest_enemy_building_by_wall(20.0) == null,
		"with only the site in reach the wall scan finds NO target")
	var hut: Building = w.building_manager.place(
		HUT_SCENE, w.tribe1, Vector2i(64, 63), 0, true)
	check(ship._nearest_enemy_building_by_wall(20.0) == hut,
		"the hut is picked instead — the site is skipped, not merely outranked")
	# A stale auto pick must not slip through the free-fire revalidation either.
	ship._auto_building = site
	check(ship._free_fire_building(20.0) != site,
		"free fire re-checks is_attackable and drops the site")
	for i in range(60):
		_tick_world(w)
	check(ship.attack_building != site, "and it never becomes the ordered target")
	_free_world(w)


## Preachers tried to convert AIRSHIP PASSENGERS: begin_conversion refuses them
## (out of reach at altitude), so the sermon could never land — the preacher
## just stood there. Deck crew must not even be picked as a target.
func test_ground_preacher_ignores_airship_passengers() -> void:
	var w: Dictionary = _make_world()
	var ship: Airship = _spawn_ship(w, 1, w.nav.cell_to_world(Vector2i(60, 60)))
	var passenger: Unit = _board(w, ship, BRAVE_SCENE, 1)
	check(passenger.rides_airborne(), "the passenger rides the deck")
	# A legal target on the ground, FARTHER away than the ship: the preacher must
	# walk to that one. Before the fix the nearer deck passenger won the focus and
	# the preacher stood under the ship channelling at something it can never
	# reach (begin_conversion refuses a flyer).
	var ground: Unit = w.unit_manager.spawn_unit(
		BRAVE_SCENE, 1, w.nav.cell_to_world(Vector2i(66, 60)))
	var pr: Unit = w.unit_manager.spawn_unit(
		PREACHER_SCENE, 0, w.nav.cell_to_world(Vector2i(62, 60)))
	var ticks: int = 0
	while pr.state != Unit.State.CAST and ticks < 200:
		_tick_world(w)
		ticks += 1
	check(pr.state == Unit.State.CAST, "the ground brave pulls the preacher into CAST")
	check(pr._convert_target != passenger,
		"the deck passenger is never the approach focus")
	for i in range(60):
		_tick_world(w)
	check(passenger.tribe_id == 1 and passenger.state != Unit.State.SIT,
		"and it is never pacified")
	# An explicit order on a passenger is refused as well (like a melee order).
	pr.order_attack(passenger)
	check(pr._convert_target != passenger,
		"a right-click on deck crew is no conversion order")
	_free_world(w)


## Same rule for a preacher garrisoned in a watchtower — its scan is a second
## copy of the pacify loop and lacked the guard the DECK preacher always had.
## Note: this one locks the RULE, it does not reproduce a visible bug — the tower
## preacher only wasted a refused begin_conversion call per tick, it could never
## actually pacify a flyer.
func test_tower_preacher_ignores_airship_passengers() -> void:
	var w: Dictionary = _make_world()
	var tower: Building = w.building_manager.place(
		WATCHTOWER_SCENE, w.tribe, Vector2i(60, 60), 0, true)
	var pr: Unit = w.unit_manager.spawn_unit(
		PREACHER_SCENE, 0, w.nav.cell_to_world(Vector2i(62, 62)))
	pr.order_garrison(tower)
	var ticks: int = 0
	while not pr.garrison_housed and ticks < MAX_TICKS:
		_tick_world(w)
		ticks += 1
	check(pr.garrison_housed, "the preacher is housed in the tower")
	# Board FAR away and fly in: a brave walking to a ship parked next to the
	# tower would be pacified on the ground first, which is perfectly legal.
	var ship: Airship = _spawn_ship(w, 1, w.nav.cell_to_world(Vector2i(90, 60)))
	var passenger: Unit = _board(w, ship, BRAVE_SCENE, 1)
	check(passenger.rides_airborne(), "the passenger rides the deck")
	var over_tower: Vector3 = w.nav.cell_to_world(Vector2i(62, 60))
	ship.order_move(over_tower)
	var flown: int = 0
	while Vector2(ship.position.x - over_tower.x,
			ship.position.z - over_tower.z).length() > 3.0 and flown < MAX_TICKS:
		_tick_world(w)
		flown += 1
	check(Vector2(ship.position.x - over_tower.x,
			ship.position.z - over_tower.z).length() <= 3.0,
		"the ship hovers next to the tower")
	for i in range(60):
		_tick_world(w)
	check(passenger.tribe_id == 1 and passenger.state != Unit.State.SIT,
		"deck crew right next to the tower are never pacified")
	check(not pr.station_channeling,
		"and the tower preacher does not stand there channelling at them")
	_free_world(w)
## Right-click on an enemy: the ship must actually reach FIRING range. It aimed
## reach-1.0 from the target but halts arrive_eps (~2 m) short of its path end,
## so it parked at 12.0 m with a reach of 11.0 — hovering over the enemy without
## ever firing (user bug). Measured: 0 damage in 40 s before the fix.
func test_ordered_attack_closes_to_firing_range() -> void:
	var w: Dictionary = _make_world()
	var ship: Airship = _spawn_ship(w, 0, w.nav.cell_to_world(Vector2i(40, 60)))
	for i in range(3):
		_board(w, ship, FIREWARRIOR_SCENE)
	var foe: Unit = w.unit_manager.spawn_unit(
		WARRIOR_SCENE, 1, w.nav.cell_to_world(Vector2i(70, 60)))
	foe.speed = 0.0   # measure the SHIP, not a fleeing target
	var reach: float = Firewarrior.FIRE_RANGE + Airship.RANGE_BONUS
	ship.order_attack(foe)
	var ticks: int = 0
	while foe.health == foe.max_health and ticks < 400:
		_tick_world(w)
		ticks += 1
	var dist: float = Vector2(ship.position.x - foe.position.x,
		ship.position.z - foe.position.z).length()
	check(dist <= reach,
		"the ship stands inside its %.1f m reach (%.2f m)" % [reach, dist])
	check(foe.health < foe.max_health,
		"and the deck firewarriors actually hit the ordered target")
	_free_world(w)


## A fresh move order replaces the attack order. The airship's sticky
## _ordered_unit escaped that base rule, and since a set _ordered_unit switches
## _tick_auto_engage off, an attack-move issued after a right-click flew its
## whole route without engaging anything — the "attack-move only fires once it
## stands at the destination" report. Measured: 0 damage to an enemy 2 m off the
## flight path before the fix.
func test_move_order_drops_the_sticky_attack_target() -> void:
	var w: Dictionary = _make_world()
	var ship: Airship = _spawn_ship(w, 0, w.nav.cell_to_world(Vector2i(40, 60)))
	for i in range(3):
		_board(w, ship, FIREWARRIOR_SCENE)
	var far_foe: Unit = w.unit_manager.spawn_unit(
		WARRIOR_SCENE, 1, w.nav.cell_to_world(Vector2i(40, 90)))
	far_foe.speed = 0.0
	ship.order_attack(far_foe)
	check(ship._ordered_unit == far_foe, "the right-click sets the sticky target")
	var on_route: Unit = w.unit_manager.spawn_unit(
		WARRIOR_SCENE, 1, w.nav.cell_to_world(Vector2i(62, 62)))
	on_route.speed = 0.0
	ship.order_move(w.nav.cell_to_world(Vector2i(100, 60)), false, true)
	check(ship._ordered_unit == null,
		"the move order drops it — otherwise auto-engage stays off for the route")
	var ticks: int = 0
	while on_route.health == on_route.max_health and ticks < 400:
		_tick_world(w)
		ticks += 1
	check(on_route.health < on_route.max_health,
		"the attack-move engages the enemy beside the flight path (%d ticks)" % ticks)
	check(far_foe.health == far_foe.max_health,
		"and the abandoned right-click target is left alone")
	_free_world(w)
## Deck gunners had the same free-shot bug as the tower crew and the ground
## units (user report 2026-09-02): with nothing in reach their reload was wiped,
## so the next enemy to fly past ate an instant ball. It keeps running while
## idle, but it is never reset.
func test_deck_gunner_keeps_its_reload_without_a_target() -> void:
	var w: Dictionary = _make_world()
	var ship: Airship = _spawn_ship(w, 0, w.nav.cell_to_world(Vector2i(60, 60)))
	var fw: Unit = _board(w, ship, FIREWARRIOR_SCENE)
	check(fw.siege_boarded, "firewarrior aboard")
	ship._fire_cd[fw] = 1.4      # half-spent reload, no enemy anywhere near
	ship._deck_scan = 0.0        # let the throttled deck scan run this tick
	_tick_world(w)
	_tick_world(w)
	var left: float = float(ship._fire_cd.get(fw, -1.0))
	check(left > 1.0, "the reload survives having no target (%.2f of 1.4 left)" % left)
	check(left < 1.4, "and it keeps counting down while idle")
	_free_world(w)
## The air-death cry is ONE PER UNIT (user report 2026-09-02). The deck path is
## the harder half: the lethal hit cries at deck altitude, then the fall makes
## the passenger THROWN with 0 HP — and the next ball must not cry again. He
## never becomes a `doomed` ragdoll here, so the ragdoll guard cannot cover it.
func test_deck_passenger_cries_only_on_the_first_lethal_hit() -> void:
	var w: Dictionary = _make_world()
	var ship: Airship = _spawn_ship(w, 1, w.nav.cell_to_world(Vector2i(60, 60)))
	var rider: Unit = _board(w, ship, BRAVE_SCENE, 1)
	check(rider.rides_airborne(), "the passenger rides the deck")
	check(not rider._air_death_cried, "nothing cried yet")
	rider.take_damage(10000)
	check(rider._air_death_cried, "the lethal hit on the deck cries once")
	check(rider.state == Unit.State.THROWN,
		"...and throws him off the deck instead of killing him at altitude")
	rider.take_damage(10000)
	check(not rider._cry_air_death(),
		"the ball that catches him falling stays silent")
	_free_world(w)

# --- Deck geometry (user request 2026-09-05) --------------------------------------

## The two passenger columns stand closer together (0.88 m instead of 1.10 m),
## and the passengers ride the hull's hover bob instead of hanging still while
## the deck moves under them: slot height = deck height + the current bob, and
## the pinned passenger carries that height itself after a tick.
func test_deck_passengers_ride_the_hover_bob_in_two_tight_columns() -> void:
	var w: Dictionary = _make_world()
	var ship: Airship = _spawn_ship(w, 0, Vector3(40, 5, 40))
	var a: Unit = _board(w, ship, WARRIOR_SCENE)
	var b: Unit = _board(w, ship, WARRIOR_SCENE)
	check(a.siege_boarded and b.siege_boarded, "two passengers aboard")
	var pa: Vector3 = ship.crew_slot_position(a)
	var pb: Vector3 = ship.crew_slot_position(b)
	check_near(Vector2(pa.x - pb.x, pa.z - pb.z).length(), 2.0 * 0.44,
		"the two columns stand 0.88 m apart (was 1.10 m)", 0.01)
	check(absf(ship.hover_bob_y()) <= Airship.HOVER_BOB_AMP + 0.0001,
		"the bob stays within its amplitude")
	check_near(pa.y, ship.position.y + Airship.DECK_Y + ship.hover_bob_y(),
		"a deck slot sits at deck height PLUS the current hover bob", 0.002)
	_tick_world(w)
	check_near(a.position.y, ship.position.y + Airship.DECK_Y + ship.hover_bob_y(),
		"the pinned passenger rides the bobbing deck", 0.01)
	# The wreck does not bob — and neither would anyone still counted aboard.
	ship._set_state(Unit.State.DEAD)
	check(ship.hover_bob_y() == 0.0, "a dead hull has no bob")
	_free_world(w)


# --- Neutral rule for airships (2026-09-06) ------------------------------------------------

## "All seats free" = capturable at once: an airship with nobody aboard is
## neutral and takeable even while the owner's recruits are still walking toward
## it (they never boarded; add_crew releases them). No 10-s timer for ships.
func test_neutral_airship_with_inbound_owner_recruits_is_captured_at_once() -> void:
	var w: Dictionary = _make_world()
	var ship: Airship = _spawn_ship(w, 0, w.nav.cell_to_world(Vector2i(60, 60)))
	var owner_recruit: Unit = w.unit_manager.spawn_unit(
		BRAVE_SCENE, 0, ship.position + Vector3(20.0, 0.0, 0.0))
	owner_recruit.position.y = 0.0
	owner_recruit.order_crew(ship)
	check(owner_recruit.siege_engine == ship and not owner_recruit.siege_boarded,
		"the owner's recruit is inbound, not aboard")
	check(ship.is_neutral() and ship.capturable_by(1),
		"nobody aboard: the ship is neutral and capturable right away")
	var raider: Unit = _board(w, ship, BRAVE_SCENE, 1)
	check(raider.siege_boarded and ship.tribe_id == 1, "the raider takes the ship over")
	check(owner_recruit.siege_engine != ship, "the old owner's inbound recruit is released")
	check(not ship.is_neutral() and not ship.capturable_by(0),
		"served by the new crew: no longer neutral, the old owner cannot take it back")
	_free_world(w)

## Voice (user spec 2026-11-26): an airship with the shaman aboard answers in HER voice.
func test_airship_with_the_shaman_aboard_speaks_with_her_voice() -> void:
	var w: Dictionary = _make_world()
	var ship: Airship = _spawn_ship(w, 0, w.nav.cell_to_world(Vector2i(60, 60)))
	_board(w, ship, BRAVE_SCENE)
	check(not SelectionManager.airship_carries_shaman(ship), "braves only: the normal voice")
	_board(w, ship, SHAMAN_SCENE)
	check(SelectionManager.airship_carries_shaman(ship), "with the shaman aboard: her voice")
	check(SelectionManager.voice_key("move", SelectionManager.airship_carries_shaman(ship), false)
		== &"move_shaman", "the move acknowledgement is hers")
	_free_world(w)
