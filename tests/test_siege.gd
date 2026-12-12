extends TestBase

## Headless tests for phase 7f: workshop production (worker-seconds, wood
## stock, pause, max cap, exit blockade, auto-manning), the siege engine's
## crew/ownership rules, bombardment (building stages, occupant kill,
## shockwave) and the roll hardening (rolls abort attacks, casts and
## conversions).

const TICK: float = 0.1
const MAX_TICKS: int = 3000

const WORKSHOP_SCENE: PackedScene = preload("res://scenes/buildings/workshop.tscn")
const WARRIOR_CAMP_SCENE: PackedScene = preload("res://scenes/buildings/warrior_camp.tscn")
const FORESTER_SCENE: PackedScene = preload("res://scenes/buildings/forester.tscn")
const HUT_SCENE: PackedScene = preload("res://scenes/buildings/hut.tscn")
const SIEGE_SCENE: PackedScene = preload("res://scenes/units/siege_engine.tscn")
const FIRE_RAM_SCENE: PackedScene = preload("res://scenes/units/fire_ram.tscn")
const AIRSHIP_SCENE: PackedScene = preload("res://scenes/units/airship.tscn")
const BRAVE_SCENE: PackedScene = preload("res://scenes/units/brave.tscn")
const WARRIOR_SCENE: PackedScene = preload("res://scenes/units/warrior.tscn")


func _flat_terrain(h: float = 5.0) -> TerrainData:
	var td: TerrainData = TerrainData.new()
	for i in range(td.heights.size()):
		td.heights[i] = h
	return td


func _make_world() -> Dictionary:
	var td: TerrainData = _flat_terrain()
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
	return {
		"td": td, "nav": nav, "tribe": tribe0, "tribe1": tribe1,
		"unit_manager": um, "building_manager": bm,
		"tree_manager": tm, "wood_pile_manager": wpm, "commands": tc,
	}


func _free_world(w: Dictionary) -> void:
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


func _place_workshop(w: Dictionary, cell: Vector2i = Vector2i(60, 60)) -> Workshop:
	return w.building_manager.place(WORKSHOP_SCENE, w.tribe, cell, 0, true) as Workshop


func _siege_units(w: Dictionary, tribe_id: int = 0) -> Array:
	var found: Array = []
	for u in w.unit_manager.units:
		if is_instance_valid(u) and u is SiegeEngine and u.tribe_id == tribe_id \
				and u.state != Unit.State.DEAD:
			found.append(u)
	return found


## Spawns a brave and boards it onto the engine (ticking until it serves).
## Typed CrewedVehicle, not SiegeEngine: the fire ram is a sibling class, not a
## subclass, and order_crew works for either.
func _board_crew(w: Dictionary, engine: CrewedVehicle, tribe_id: int = 0) -> Brave:
	var brave: Brave = w.unit_manager.spawn_unit(
		BRAVE_SCENE, tribe_id, engine.position + Vector3(1.0, 0.0, 0.0)) as Brave
	brave.order_crew(engine)
	var ticks: int = 0
	while not brave.siege_boarded and ticks < MAX_TICKS:
		_tick_world(w)
		ticks += 1
	return brave


# --- Workshop: production ---------------------------------------------------------

## Houses a worker in the workshop: order the slot, then tick until it walked
## in (forester pattern).
func _house_worker(w: Dictionary, ws: Workshop) -> Brave:
	var brave: Brave = w.unit_manager.spawn_unit(
		BRAVE_SCENE, 0, ws.entrance_world() + Vector3(1.0, 0.0, 1.0)) as Brave
	brave.order_workshop(ws)
	var ticks: int = 0
	while not brave.workshop_inside and ticks < MAX_TICKS:
		_tick_world(w)
		ticks += 1
	return brave


## A non-siege enemy can never lock onto the vehicle itself — attacks go for the
## crew (spec: catapults are not directly attackable in melee/ranged).
func test_units_never_target_the_vehicle() -> void:
	var w: Dictionary = _make_world()
	var engine: SiegeEngine = w.unit_manager.spawn_unit(
		SIEGE_SCENE, 0, Vector3(40, 0, 40)) as SiegeEngine
	_board_crew(w, engine, 0)
	var enemy: Unit = w.unit_manager.spawn_unit(WARRIOR_SCENE, 1, Vector3(41, 0, 40))
	# Direct order and auto-scan must both refuse the vehicle.
	enemy.order_attack(engine)
	check(enemy.attack_target != engine, "an enemy warrior cannot target the vehicle")
	enemy._begin_attack(engine)
	check(enemy.attack_target != engine, "_begin_attack rejects the non-targetable vehicle")
	_free_world(w)


## An abandoned (crewless) siege engine bursts after UNCREWED_LIFETIME. Drive
## the timer close to the threshold, then tick past it (the 0.5 s throttle block
## does the accumulation and the burst).
func test_uncrewed_siege_engine_bursts() -> void:
	var w: Dictionary = _make_world()
	var engine: SiegeEngine = w.unit_manager.spawn_unit(
		SIEGE_SCENE, 0, Vector3(40, 0, 40)) as SiegeEngine
	engine._no_crew_time = CrewedVehicle.UNCREWED_LIFETIME - 0.4
	var ticks: int = 0
	while is_instance_valid(engine) and engine.state != Unit.State.DEAD and ticks < 40:
		_tick_world(w)
		ticks += 1
	check(not is_instance_valid(engine) or engine.state == Unit.State.DEAD,
		"an abandoned siege engine bursts after UNCREWED_LIFETIME")
	_free_world(w)


## A manned engine never bursts from the uncrewed timer: boarded crew keeps
## _no_crew_time pinned at zero even when it is driven up artificially.
func test_crewed_siege_engine_never_bursts_from_timer() -> void:
	var w: Dictionary = _make_world()
	var engine: SiegeEngine = w.unit_manager.spawn_unit(
		SIEGE_SCENE, 0, Vector3(40, 0, 40)) as SiegeEngine
	_board_crew(w, engine)
	engine._no_crew_time = CrewedVehicle.UNCREWED_LIFETIME - 0.2
	for _i in range(20):
		_tick_world(w)
	check(is_instance_valid(engine) and engine.state != Unit.State.DEAD,
		"a crewed siege engine does not burst (timer stays reset)")
	_free_world(w)


## Several catapults sent to ONE point must settle spread apart, not shove each
## other around at the goal (their formation targets are scaled outside the
## vehicle separation bubble — same fix as the airships).
func test_multiple_catapults_to_one_point_settle_apart() -> void:
	var w: Dictionary = _make_world()
	var engines: Array[Unit] = []
	for i in range(3):
		var e: SiegeEngine = w.unit_manager.spawn_unit(
			SIEGE_SCENE, 0, w.nav.cell_to_world(Vector2i(56 + i * 2, 60))) as SiegeEngine
		_board_crew(w, e)   # 1 crew: enough to move
		engines.append(e)
	var target: Vector3 = w.nav.cell_to_world(Vector2i(74, 60))
	w.commands.order_move(engines, target)
	var ticks: int = 0
	while ticks < MAX_TICKS:
		_tick_world(w)
		ticks += 1
		var moving: bool = false
		for e in engines:
			if e.state == Unit.State.MOVE:
				moving = true
		if not moving:
			break
	for e in engines:
		check(e.state != Unit.State.MOVE, "every catapult stops (does not shove forever)")
	# Pairwise gaps reach the separation bubble — no perpetual jostling/stacking.
	var sep: float = engines[0].vehicle_separation
	for i in range(engines.size()):
		for j in range(i + 1, engines.size()):
			var gap: float = Vector2(engines[i].position.x - engines[j].position.x,
				engines[i].position.z - engines[j].position.z).length()
			check(gap > sep * 0.8,
				"catapults settle apart, not stacked (gap=%.2f, sep=%.2f)" % [gap, sep])
	var flat_t: Vector2 = Vector2(target.x, target.z)
	for e in engines:
		check(Vector2(e.position.x, e.position.z).distance_to(flat_t) < 8.0,
			"each catapult ends up near the ordered point")
	_free_world(w)


## Catapult-vs-catapult (ranged) IS allowed: a catapult may aim at an enemy
## catapult (its shot's splash then hits the crew) — a SERVED one; a neutral
## (unmanned) vehicle is nobody's target since 2026-09-06.
func test_catapult_may_target_enemy_catapult() -> void:
	var w: Dictionary = _make_world()
	var mine: SiegeEngine = w.unit_manager.spawn_unit(
		SIEGE_SCENE, 0, Vector3(40, 0, 40)) as SiegeEngine
	var foe: SiegeEngine = w.unit_manager.spawn_unit(
		SIEGE_SCENE, 1, Vector3(48, 0, 40)) as SiegeEngine
	_board_crew(w, foe, 1)
	check(mine._may_target_vehicle(foe), "a catapult may target another catapult")
	mine.order_attack(foe)
	check(mine.attack_target == foe, "catapult locks onto the enemy catapult")
	_free_world(w)


## Auto-aggro (user request): an unmanned enemy GROUND vehicle is harmless and
## capturable — the catapult's auto-fire scan skips it; once the vehicle is
## manned it becomes a normal auto target again (vehicle or its crew).
func test_catapult_scan_skips_unmanned_ground_vehicle() -> void:
	var w: Dictionary = _make_world()
	var cat: SiegeEngine = w.unit_manager.spawn_unit(
		SIEGE_SCENE, 0, w.nav.cell_to_world(Vector2i(60, 60))) as SiegeEngine
	var ram: FireRam = w.unit_manager.spawn_unit(
		FIRE_RAM_SCENE, 1, cat.position + Vector3(8.0, 0, 0)) as FireRam
	check(cat._nearest_enemy_unit(SiegeEngine.FIRE_RANGE) == null,
		"the unmanned enemy ram is skipped by the auto-fire scan")
	# Board an enemy brave onto the ram (the shared helper is typed SiegeEngine).
	var crew: Brave = w.unit_manager.spawn_unit(
		BRAVE_SCENE, 1, ram.position + Vector3(1.0, 0.0, 0.0)) as Brave
	crew.order_crew(ram)
	var ticks: int = 0
	while not crew.siege_boarded and ticks < MAX_TICKS:
		_tick_world(w)
		ticks += 1
	check(crew.siege_boarded, "the enemy crew boarded the ram")
	var found: Unit = cat._nearest_enemy_unit(SiegeEngine.FIRE_RANGE)
	check(found == ram or found == crew,
		"the manned ram (or its crew) is auto-acquirable again")
	_free_world(w)


## Blob blindness (Nutzerreport 2026-09-08): "Belagerungswaffen ignorieren
## manchmal Angriffsmove-Befehle, dann fahren sie nur vorwaerts". Ursache war
## die alte gekappte Zielabfrage — eigene Einheiten und Leichen frassen die
## 24 Kandidatenplaetze auf, und ein Katapult, das MIT der eigenen Welle
## marschiert, fand deshalb keinen Feind. Der Blob liegt bewusst bei
## KLEINEREM z als der Feind: die alte Abfrage lief die Rasterzellen von
## kz0 aufwaerts und war nach dem Blob am Budget, bevor sie die Zelle des
## Feindes erreichte.
func _friendly_blob(w: Dictionary, centre: Vector3, count: int) -> Array[Unit]:
	var blob: Array[Unit] = []
	for i in range(count):
		var col: int = i % 6
		var row: int = i / 6
		var at: Vector3 = centre + Vector3(float(col) - 2.5, 0.0, float(row) - 4.0)
		blob.append(w.unit_manager.spawn_unit(BRAVE_SCENE, 0, at))
	return blob


## Ticks only the named units plus the managers, so the parked blob stays put.
func _tick_actors(w: Dictionary, actors: Array) -> void:
	w.building_manager.tick(TICK)
	for u in actors:
		if is_instance_valid(u) and u.state != Unit.State.DEAD:
			u.tick(TICK)
	w.unit_manager.tick(TICK)


func test_catapult_attack_move_engages_from_inside_the_own_army() -> void:
	var w: Dictionary = _make_world()
	var cat: SiegeEngine = w.unit_manager.spawn_unit(
		SIEGE_SCENE, 0, w.nav.cell_to_world(Vector2i(50, 60))) as SiegeEngine
	_board_crew(w, cat)
	_board_crew(w, cat)
	check(cat.boarded_count() >= 2, "zwei Mann Besatzung (feuerfaehig)")
	var blob: Array[Unit] = _friendly_blob(w, cat.position, 30)
	check(blob.size() == 30, "30 eigene Braves stehen um das Katapult")
	# Feind im Feuerband (6,5 m: ueber MIN_RANGE, unter FIRE_RANGE) und in einer
	# Rasterzelle HINTER dem Blob.
	var foe: Brave = w.unit_manager.spawn_unit(
		BRAVE_SCENE, 1, cat.position + Vector3(0.0, 0.0, 6.5)) as Brave
	var actors: Array = [cat, foe]
	actors.append_array(cat.crew)
	cat.order_move(cat.position + Vector3(0.0, 0.0, 20.0), false, true)
	check(cat.state == Unit.State.MOVE and cat.move_aggressive,
		"der Angriffsmove ist angenommen")
	cat._target_search_timer = 0.0
	var ticks: int = 0
	while cat.state != Unit.State.ATTACK and ticks < 60:
		_tick_actors(w, actors)
		ticks += 1
	check(cat.state == Unit.State.ATTACK,
		"das Katapult haelt und greift an statt durchzufahren (State %d)" % cat.state)
	check(cat.attack_target == foe,
		"und zwar den Feind im Feuerband, nicht irgendetwas anderes")
	_free_world(w)


func test_fire_ram_attack_move_engages_from_inside_the_own_army() -> void:
	var w: Dictionary = _make_world()
	var ram: FireRam = w.unit_manager.spawn_unit(
		FIRE_RAM_SCENE, 0, w.nav.cell_to_world(Vector2i(50, 60))) as FireRam
	_board_crew(w, ram)
	check(ram.boarded_count() >= 1, "ein Mann Besatzung reicht der Ramme")
	var blob: Array[Unit] = _friendly_blob(w, ram.position, 30)
	check(blob.size() == 30, "30 eigene Braves stehen um die Ramme")
	# Feind im Aggro-Radius der Ramme (12 m), Zelle hinter dem Blob.
	var foe: Brave = w.unit_manager.spawn_unit(
		BRAVE_SCENE, 1, ram.position + Vector3(0.0, 0.0, 6.5)) as Brave
	var actors: Array = [ram, foe]
	actors.append_array(ram.crew)
	ram.order_move(ram.position + Vector3(0.0, 0.0, 20.0), false, true)
	check(ram.state == Unit.State.MOVE and ram.move_aggressive,
		"der Angriffsmove ist angenommen")
	ram._target_search_timer = 0.0
	var ticks: int = 0
	while ram.state != Unit.State.ATTACK and ticks < 60:
		_tick_actors(w, actors)
		ticks += 1
	check(ram.state == Unit.State.ATTACK,
		"die Feuerramme haelt und greift an statt durchzufahren (State %d)" % ram.state)
	check(ram.attack_target == foe, "und zwar den Feind hinter dem eigenen Blob")
	_free_world(w)


## Neutral rule (2026-09-06): the old zeppelin exemption is gone — a crewless
## airship is neutral like every other vehicle and is skipped by the scan; with
## somebody aboard it is a target again.
func test_catapult_scan_skips_neutral_airship() -> void:
	var w: Dictionary = _make_world()
	var cat: SiegeEngine = w.unit_manager.spawn_unit(
		SIEGE_SCENE, 0, w.nav.cell_to_world(Vector2i(60, 60))) as SiegeEngine
	var ship: Airship = w.unit_manager.spawn_unit(
		AIRSHIP_SCENE, 1, cat.position + Vector3(8.0, 0, 0)) as Airship
	check(ship.is_neutral(), "an unmanned zeppelin is neutral")
	check(cat._nearest_enemy_unit(SiegeEngine.FIRE_RANGE) == null,
		"a neutral zeppelin is NOT auto-acquired any more")
	var crew: Brave = w.unit_manager.spawn_unit(
		BRAVE_SCENE, 1, ship.position + Vector3(1.0, 0.0, 0.0)) as Brave
	crew.order_crew(ship)
	var ticks: int = 0
	while not crew.siege_boarded and ticks < MAX_TICKS:
		_tick_world(w)
		ticks += 1
	check(not ship.is_neutral(), "a passenger aboard makes the ship served again")
	var found: Unit = cat._nearest_enemy_unit(SiegeEngine.FIRE_RANGE)
	check(found == ship or found == crew, "the served ship (or its crew) is a target")
	_free_world(w)


# --- Neutral vehicles (2026-09-06) --------------------------------------------------

const GameStateScript: GDScript = preload("res://scripts/core/game_state.gd")
const PREACHER_SCENE_NEUTRAL: PackedScene = preload("res://scenes/units/preacher.tscn")


## A crew that fights on foot beside its vehicle (self-defence) no longer serves
## it: the vehicle turns neutral, drops its route and refuses orders until the
## crew returns to its post — then it takes orders again.
func test_vehicle_turns_neutral_while_whole_crew_fights() -> void:
	var w: Dictionary = _make_world()
	var engine: SiegeEngine = w.unit_manager.spawn_unit(
		SIEGE_SCENE, 0, w.nav.cell_to_world(Vector2i(60, 60))) as SiegeEngine
	var crew: Brave = _board_crew(w, engine, 0)
	engine.order_move(w.nav.cell_to_world(Vector2i(80, 60)))
	check(engine.state == Unit.State.MOVE and not engine.is_neutral(),
		"served catapult drives")
	var foe: Unit = w.unit_manager.spawn_unit(
		WARRIOR_SCENE, 1, engine.position + Vector3(3.0, 0.0, 0.0))
	crew._begin_attack(foe)
	check(crew.state == Unit.State.ATTACK, "the crew member fights on foot")
	check(engine.boarded_count() == 1, "it still counts as boarded (ownership)")
	check(engine.active_crew_count() == 0, "but a fighting member does not serve")
	check(engine.is_neutral(), "the whole crew fighting -> the vehicle is neutral")
	_tick_world(w)
	check(engine.state == Unit.State.IDLE and engine.waypoint_queue.is_empty(),
		"a neutral vehicle stops and drops its route")
	engine.order_move(w.nav.cell_to_world(Vector2i(80, 60)))
	check(engine.state == Unit.State.IDLE, "a neutral vehicle refuses move orders")
	# The fight ends: the member falls back to IDLE and is re-summoned to its post.
	foe.take_damage(9999)
	var ticks: int = 0
	while engine.is_neutral() and ticks < 100:
		_tick_world(w)
		ticks += 1
	check(not engine.is_neutral(), "the returning crew serves the vehicle again")
	engine.order_move(w.nav.cell_to_world(Vector2i(80, 60)))
	check(engine.state == Unit.State.MOVE, "and it takes orders again")
	_free_world(w)


## Neutral vehicles are nobody's target: an explicit attack order on an unmanned
## enemy catapult is refused; once served it is a target, and a target that turns
## neutral mid-bombardment is dropped by the validity check.
func test_neutral_vehicle_is_no_target_even_when_ordered() -> void:
	var w: Dictionary = _make_world()
	var cat: SiegeEngine = w.unit_manager.spawn_unit(
		SIEGE_SCENE, 0, w.nav.cell_to_world(Vector2i(60, 60))) as SiegeEngine
	_board_crew(w, cat, 0)
	_board_crew(w, cat, 0)
	var foe: SiegeEngine = w.unit_manager.spawn_unit(
		SIEGE_SCENE, 1, cat.position + Vector3(8.0, 0.0, 0.0)) as SiegeEngine
	check(foe.is_neutral(), "the unmanned enemy catapult is neutral")
	cat.order_attack(foe)
	check(cat.attack_target == null, "an explicit order on a neutral vehicle is refused")
	var foe_crew: Brave = _board_crew(w, foe, 1)
	check(not foe.is_neutral(), "with crew the enemy catapult is served")
	cat.order_attack(foe)
	check(cat.attack_target == foe, "a served enemy vehicle can be ordered as target")
	check(cat._unit_target_attackable(foe), "and it is a valid target")
	foe_crew.take_damage(9999)
	foe._prune_crew()
	check(foe.is_neutral(), "crew dead -> neutral again")
	check(not cat._unit_target_attackable(foe),
		"a target that turned neutral mid-fight is no longer valid")
	_free_world(w)


## Takeover timer (user spec): a ground vehicle whose registered crew is out of
## action (sitting under a preacher) cannot be boarded by the enemy right away —
## only after VEHICLE_NEUTRAL_TAKEOVER_TIME of neutrality. The taker then owns
## it and the old crew loses its seats. A genuinely abandoned vehicle (no crew
## registered) is takeable at once, as before.
func test_neutral_ground_vehicle_takeover_after_timer() -> void:
	var w: Dictionary = _make_world()
	var engine: SiegeEngine = w.unit_manager.spawn_unit(
		SIEGE_SCENE, 0, w.nav.cell_to_world(Vector2i(60, 60))) as SiegeEngine
	var crew: Brave = _board_crew(w, engine, 0)
	var preacher: Unit = w.unit_manager.spawn_unit(
		PREACHER_SCENE_NEUTRAL, 1, engine.position + Vector3(3.0, 0.0, 0.0))
	preacher._set_state(Unit.State.CAST)
	check(crew.begin_conversion(preacher, 120.0), "the crew member is pacified")
	check(engine.is_neutral(), "a vehicle with only a sitting crew is neutral")
	check(not engine.capturable_by(1), "but not capturable before the timer runs out")
	var raider: Brave = w.unit_manager.spawn_unit(
		BRAVE_SCENE, 1, engine.position + Vector3(-1.5, 0.0, 0.0)) as Brave
	raider.order_crew(engine)
	check(raider.siege_engine == null, "an early takeover attempt is refused")
	# Let the vehicle stand neutral past the timer.
	var ticks: int = 0
	while not engine.capturable_by(1) and ticks < 200:
		_tick_world(w)
		ticks += 1
	check(crew.state == Unit.State.SIT, "the old crew is still sitting (test premise)")
	check(engine.capturable_by(1),
		"after %.0f s of neutrality anyone may take it (took %d ticks)" % [
			Balance.VEHICLE_NEUTRAL_TAKEOVER_TIME, ticks])
	check(ticks * TICK >= Balance.VEHICLE_NEUTRAL_TAKEOVER_TIME - TICK,
		"the timer really waited")
	raider.order_crew(engine)
	check(raider.siege_engine == engine, "the takeover order is accepted now")
	ticks = 0
	while not raider.siege_boarded and ticks < MAX_TICKS:
		_tick_world(w)
		ticks += 1
	check(raider.siege_boarded and engine.tribe_id == 1,
		"the raider boards and the catapult changes owner")
	check(not (crew in engine.crew) and crew.siege_engine != engine,
		"the old (sitting) crew lost its seats")
	check(not engine.is_neutral(), "the new crew serves it")
	_free_world(w)


## Vehicles are devices, not followers (2026-09-06): they neither count as
## population (mana, housing) nor keep a tribe alive in the defeat checks.
## Their crew counts like every other unit.
func test_vehicles_do_not_count_as_population() -> void:
	var w: Dictionary = _make_world()
	var pop: int = w.tribe.population()
	var rate: float = w.tribe.mana_rate()
	var engine: SiegeEngine = w.unit_manager.spawn_unit(
		SIEGE_SCENE, 0, w.nav.cell_to_world(Vector2i(60, 60))) as SiegeEngine
	check(w.tribe.population() == pop, "a catapult is not population")
	check(is_equal_approx(w.tribe.mana_rate(), rate), "and produces no mana")
	check(w.tribe.units.has(engine), "it is still a unit of the tribe (caps, wave)")
	_board_crew(w, engine, 0)
	check(w.tribe.population() == pop + 1, "the crew member counts once, aboard or not")
	# Defeat chain: a tribe left with nothing but a vehicle is out.
	var foe: SiegeEngine = w.unit_manager.spawn_unit(
		SIEGE_SCENE, 1, w.nav.cell_to_world(Vector2i(40, 40))) as SiegeEngine
	check(GameStateScript.is_tribe_defeated(w.tribe1),
		"a tribe with only an unmanned vehicle left is defeated")
	var site: Building = w.building_manager.place(SITE_SCENE_10G, w.tribe1,
		Vector2i(30, 30), 0, true)
	check(site._tribe_has_no_followers(),
		"the reincarnation circle sees no follower in a lone vehicle")
	var follower: Unit = w.unit_manager.spawn_unit(BRAVE_SCENE, 1, foe.position + Vector3(2, 0, 0))
	check(not GameStateScript.is_tribe_defeated(w.tribe1), "one follower keeps the tribe in")
	check(not site._tribe_has_no_followers(), "and the circle sees him")
	check(w.tribe1.population() == 1, "population counts the follower only")
	follower.take_damage(9999)
	w.tribe1.remove_unit(follower)
	check(w.tribe1.population() == 0, "removing him brings the count back to zero")
	_free_world(w)


## The workshop keeps recruiting idle braves for its finished vehicle instead of
## the old single shot at spawn time (user report: braves standing next to a
## fresh vehicle never boarded it).
func test_workshop_keeps_recruiting_until_manned() -> void:
	var w: Dictionary = _make_world()
	var ws: Workshop = _place_workshop(w)
	w.wood_pile_manager.deposit(ws.delivery_point(), 20)
	var worker: Brave = _house_worker(w, ws)
	check(worker.workshop_inside, "producer housed")
	for i in range(91):
		ws._tick_active(1.0)
	var engines: Array = _siege_units(w)
	check(engines.size() == 1, "catapult finished with nobody idle around")
	if engines.size() != 1:
		_free_world(w)
		return
	var engine: SiegeEngine = engines[0]
	check(engine.crew_count() == 0, "no crew at spawn time")
	# Braves become idle next to the workshop only AFTER the vehicle rolled out.
	var late1: Brave = w.unit_manager.spawn_unit(BRAVE_SCENE, 0,
		ws.entrance_world() + Vector3(2.0, 0.0, 2.0)) as Brave
	var late2: Brave = w.unit_manager.spawn_unit(BRAVE_SCENE, 0,
		ws.entrance_world() + Vector3(-2.0, 0.0, 2.0)) as Brave
	ws._tick_active(Workshop.AUTO_CREW_RETRY)
	ws._tick_active(Workshop.AUTO_CREW_RETRY)
	check(late1.siege_engine == engine and late2.siege_engine == engine,
		"the re-scan recruits braves that turned idle later")
	_free_world(w)


## Target priority (user request): a catapult whose target has crept inside
## MIN_RANGE (too close to hit) swaps to ANY shootable enemy in the fire band —
## even an ORDERED target, which is unhittable from there anyway. Previously an
## ordered too-close target was held, blocking fire on a reachable enemy.
func test_ordered_catapult_swaps_too_close_for_band_enemy() -> void:
	var w: Dictionary = _make_world()
	var engine: SiegeEngine = w.unit_manager.spawn_unit(
		SIEGE_SCENE, 0, Vector3(40, 0, 40)) as SiegeEngine
	_board_crew(w, engine, 0)
	_board_crew(w, engine, 0)   # 2 crew: enough to fire
	# The ordered target sits inside MIN_RANGE (3 m); a second enemy stands in the
	# fire band (8 m) — the too-close order must yield to the shootable one.
	var close_enemy: Unit = w.unit_manager.spawn_unit(BRAVE_SCENE, 1, Vector3(42, 0, 40))  # 2 m
	close_enemy.max_health = 100000
	close_enemy.health = 100000
	var band_enemy: Unit = w.unit_manager.spawn_unit(BRAVE_SCENE, 1, Vector3(48, 0, 40))   # 8 m
	band_enemy.max_health = 100000
	band_enemy.health = 100000
	engine.order_attack(close_enemy)
	check(engine.attack_target == close_enemy, "starts on the ordered close target")
	check(engine._target_ordered, "the target is flagged as ordered")
	var swapped: bool = false
	for i in range(40):
		# Pin both: the crew brawl would otherwise shove the close enemy out of
		# MIN_RANGE and muddy the swap contract.
		close_enemy.position = Vector3(42, 0, 40)
		close_enemy._sync_soa_pos()
		band_enemy.position = Vector3(48, 0, 40)
		band_enemy._sync_soa_pos()
		_tick_world(w)
		if engine.attack_target == band_enemy:
			swapped = true
			break
	check(swapped,
		"ordered catapult swaps its too-close target for the shootable band enemy")
	check(not engine._target_ordered, "the swapped-in band enemy is a normal auto target")
	_free_world(w)


func test_workshop_produces_catapult() -> void:
	var w: Dictionary = _make_world()
	var ws: Workshop = _place_workshop(w)
	check(ws != null and ws.is_usable(), "pre-built workshop is usable")
	check(ws.footprint == Vector2i(7, 4), "workshop has the big 7x4 footprint")
	check(ws.wood_cost == Balance.WORKSHOP_WOOD_COST,
		"die Werkstatt uebernimmt WORKSHOP_WOOD_COST (%d) aus Balance"
			% Balance.WORKSHOP_WOOD_COST)
	w.wood_pile_manager.deposit(ws.delivery_point(), 20)

	var brave: Brave = _house_worker(w, ws)
	check(ws.occupants.size() == 1, "the brave holds a worker slot")
	check(brave.workshop_inside, "the worker is housed INSIDE the workshop")
	check(not (brave in w.unit_manager.units),
		"a housed worker is out of the live world (forester pattern)")

	var stock_before: int = ws.stock_wood()
	ws._tick_active(1.0)   # start tick: consumes the wood
	check(ws.production_active, "production starts with a housed worker and wood")
	check(stock_before - ws.stock_wood() == Workshop.CATAPULT_WOOD,
		"starting consumed exactly %d wood from the piles" % Workshop.CATAPULT_WOOD)
	# 90 worker-seconds with 1 housed worker.
	for i in range(90):
		ws._tick_active(1.0)
	check(not ws.production_active, "the catapult is finished after 90 worker-seconds")
	check(_siege_units(w).size() == 1, "one siege engine rolled out")
	check(is_instance_valid(brave) and ws.occupants.size() == 1,
		"the worker was NOT consumed (unlike training)")
	_free_world(w)


func test_workshop_worker_pipeline_builds_catapult() -> void:
	# Integration: real braves walk in (stock pre-piled, nothing to fetch) and
	# the housed trio contributes 90 worker-seconds -> ~30 s.
	var w: Dictionary = _make_world()
	var ws: Workshop = _place_workshop(w)
	w.wood_pile_manager.deposit(ws.delivery_point(), 20)
	for i in range(3):
		var b: Brave = w.unit_manager.spawn_unit(BRAVE_SCENE, 0,
			ws.entrance_world() + Vector3(float(i), 0.0, 1.0)) as Brave
		b.order_workshop(ws)
	check(ws.occupants.size() == 3, "three braves hold the worker slots")
	var extra: Brave = w.unit_manager.spawn_unit(BRAVE_SCENE, 0,
		ws.entrance_world() + Vector3(3.0, 0.0, 1.0)) as Brave
	extra.order_workshop(ws)
	check(ws.occupants.size() == 3, "a fourth worker is rejected (max 3 slots)")
	check(extra.state == Unit.State.IDLE, "the rejected brave stays idle")

	var ticks: int = 0
	while _siege_units(w).is_empty() and ticks < MAX_TICKS:
		_tick_world(w)
		ticks += 1
	check(not _siege_units(w).is_empty(),
		"the housed workers built a catapult (took %d ticks)" % ticks)
	check(float(ticks) * TICK < 60.0,
		"3 workers finish in well under 60 s (~30 s expected, took %.1f s)" % (float(ticks) * TICK))
	_free_world(w)


## A brave recruited into a job mid-walk must drop its pending move waypoint,
## so a finished/idle worker shows no phantom route marker (user bug report).
func test_worker_order_clears_stale_move_waypoint() -> void:
	var w: Dictionary = _make_world()
	var ws: Workshop = _place_workshop(w)
	var brave: Brave = w.unit_manager.spawn_unit(
		BRAVE_SCENE, 0, ws.entrance_world() + Vector3(2.0, 0.0, 2.0)) as Brave
	brave.order_move(w.nav.cell_to_world(Vector2i(90, 90)))
	check(not brave.waypoint_queue.is_empty(), "the move order queued a destination")
	# Being put to work cancels the pending move (no lingering route marker).
	brave.order_workshop(ws)
	check(brave.waypoint_queue.is_empty(),
		"starting work clears the stale move waypoint")
	# Ejecting it back out leaves it idle WITHOUT a phantom destination.
	ws.eject_worker(0)
	check(brave.state == Unit.State.IDLE and brave.waypoint_queue.is_empty(),
		"a released worker is idle with no stale waypoint")
	_free_world(w)


func test_construction_workers_are_not_auto_hired() -> void:
	# The bug from the user report: braves that BUILT the workshop must not
	# slide into production duty — slots are taken by explicit order only.
	var w: Dictionary = _make_world()
	var ws: Workshop = _place_workshop(w)
	var brave: Brave = w.unit_manager.spawn_unit(
		BRAVE_SCENE, 0, ws.entrance_world()) as Brave
	# Simulate the post-construction state: job still points at the (now
	# finished) workshop, but no slot was ever reserved.
	brave.job = ws
	brave._set_state(Unit.State.BUILD)
	brave.tick(TICK)
	check(brave.state == Unit.State.IDLE and brave.job == null,
		"a construction worker is released, not hired into the workshop")
	check(ws.occupants.is_empty(), "no slot was taken without an order")
	_free_world(w)


func test_workshop_stalls_without_wood_and_resumes() -> void:
	var w: Dictionary = _make_world()
	var ws: Workshop = _place_workshop(w)
	check(not ws.can_start_production(), "no wood -> production cannot start")
	w.wood_pile_manager.deposit(ws.delivery_point(), Workshop.CATAPULT_WOOD)
	check(ws.can_start_production(), "production can start once wood arrived")
	_free_world(w)


func test_workshop_pause_and_max_cap() -> void:
	var w: Dictionary = _make_world()
	var ws: Workshop = _place_workshop(w)
	w.wood_pile_manager.deposit(ws.delivery_point(), 20)
	ws.paused = true
	check(not ws.can_start_production(), "paused workshop starts nothing")
	ws.paused = false

	# Per-tribe cap: EVERY own catapult counts, manned or not.
	var engine: SiegeEngine = w.unit_manager.spawn_unit(
		SIEGE_SCENE, 0, w.nav.cell_to_world(Vector2i(80, 80))) as SiegeEngine
	check(w.tribe.owned_catapult_count() == 1, "an UNMANNED own catapult counts")
	_board_crew(w, engine)
	check(w.tribe.owned_catapult_count() == 1, "boarding does not change the count")
	w.tribe.max_catapults = 1
	check(not ws.can_start_production(), "cap reached -> production auto-stops")
	w.tribe.max_catapults = 2
	check(ws.can_start_production(), "raising the cap resumes production")
	# An enemy-owned engine never counts toward this tribe's cap.
	w.unit_manager.spawn_unit(SIEGE_SCENE, 1, w.nav.cell_to_world(Vector2i(90, 90)))
	check(w.tribe.owned_catapult_count() == 1, "enemy catapults do not count")
	_free_world(w)


func test_workshop_exit_blockade_and_abort() -> void:
	var w: Dictionary = _make_world()
	var ws: Workshop = _place_workshop(w)
	w.wood_pile_manager.deposit(ws.delivery_point(), 25)
	var brave: Brave = _house_worker(w, ws)
	check(brave.workshop_inside, "worker housed")
	for i in range(91):
		ws._tick_active(1.0)
	var engines: Array = _siege_units(w)
	check(engines.size() == 1, "catapult finished")
	check(ws.exit_blocked(), "the fresh catapult blocks the entrance")
	check(not ws.can_start_production(), "no next production while blocked")
	engines[0].position += Vector3(10.0, 0.0, 10.0)
	engines[0]._sync_soa_pos()
	check(not ws.exit_blocked(), "moving the catapult off clears the exit")
	check(ws.can_start_production(), "production may start again")

	# Abort: production running, the last slot is emptied -> progress AND
	# wood lost.
	ws._tick_active(1.0)
	check(ws.production_active, "second catapult started")
	var stock_after_start: int = ws.stock_wood()
	ws.eject_worker(0)
	check(ws.occupants.is_empty(), "the worker was ejected")
	check(is_instance_valid(brave) and brave.state == Unit.State.IDLE,
		"the ejected worker is back in the world and idle")
	ws._tick_active(TICK)
	check(not ws.production_active, "all slots empty -> production aborted")
	check(ws.stock_wood() == stock_after_start,
		"the consumed wood is NOT refunded on abort")
	_free_world(w)


func test_workshop_disabled_aborts_and_releases() -> void:
	var w: Dictionary = _make_world()
	var ws: Workshop = _place_workshop(w)
	w.wood_pile_manager.deposit(ws.delivery_point(), 20)
	var brave: Brave = _house_worker(w, ws)
	ws._tick_active(1.0)
	check(ws.production_active, "production running")
	ws.take_damage(int(float(ws.max_health) * 0.4))   # stage >= 1: unusable
	check(not ws.is_usable(), "damaged workshop is unusable")
	check(not ws.production_active, "damage aborted the production (no refund)")
	check(ws.occupants.is_empty(), "the workers were released (forester rule)")
	check(is_instance_valid(brave) and brave in w.unit_manager.units,
		"the housed worker stepped back into the world")
	_free_world(w)


func test_workshop_dispatches_fetchers_for_stock() -> void:
	# Low stock + reachable trees: the housed worker steps OUT, fetches wood
	# to the entrance and is housed again once the stock target is reached.
	var w: Dictionary = _make_world()
	var ws: Workshop = _place_workshop(w)
	for i in range(8):
		w.tree_manager.spawn_tree(Vector2i(55 + (i % 4), 68 + (i / 4) * 2),
			TreeResource.MAX_STAGE)
	var brave: Brave = _house_worker(w, ws)
	check(brave.workshop_inside, "worker housed before the stock check")
	var ticks: int = 0
	while ws.stock_wood() < Workshop.CATAPULT_WOOD and ticks < MAX_TICKS:
		_tick_world(w)
		ticks += 1
	check(ws.stock_wood() >= Workshop.CATAPULT_WOOD,
		"the dispatched worker piled wood at the entrance (took %d ticks)" % ticks)
	_free_world(w)


func test_workshop_auto_mans_fresh_catapult() -> void:
	var w: Dictionary = _make_world()
	var ws: Workshop = _place_workshop(w)
	w.wood_pile_manager.deposit(ws.delivery_point(), 20)
	var worker: Brave = _house_worker(w, ws)
	check(worker.workshop_inside, "producer housed")
	# Two IDLE braves near the entrance (auto-crew candidates).
	var idle1: Brave = w.unit_manager.spawn_unit(BRAVE_SCENE, 0,
		ws.entrance_world() + Vector3(2.0, 0.0, 2.0)) as Brave
	var idle2: Brave = w.unit_manager.spawn_unit(BRAVE_SCENE, 0,
		ws.entrance_world() + Vector3(-2.0, 0.0, 2.0)) as Brave
	for i in range(91):
		ws._tick_active(1.0)
	var engines: Array = _siege_units(w)
	check(engines.size() == 1, "catapult finished")
	if engines.size() == 1:
		var engine: SiegeEngine = engines[0]
		check(idle1.siege_engine == engine and idle2.siege_engine == engine,
			"both idle braves were assigned as crew automatically")
		var ticks: int = 0
		while engine.boarded_count() < 2 and ticks < MAX_TICKS:
			_tick_world(w)
			ticks += 1
		check(engine.boarded_count() == 2, "the auto-crew boarded the catapult")
	_free_world(w)


# --- Siege engine: crew, ownership, protection -------------------------------------

func test_crew_movement_and_fire_gates() -> void:
	var w: Dictionary = _make_world()
	var engine: SiegeEngine = w.unit_manager.spawn_unit(
		SIEGE_SCENE, 0, w.nav.cell_to_world(Vector2i(60, 60))) as SiegeEngine
	# Unmanned: move orders are refused.
	engine.order_move(w.nav.cell_to_world(Vector2i(70, 60)))
	check(engine.state == Unit.State.IDLE, "an unmanned catapult refuses move orders")

	var crew1: Brave = _board_crew(w, engine)
	check(engine.boarded_count() == 1, "one crew member serves")
	engine.order_move(w.nav.cell_to_world(Vector2i(70, 60)))
	check(engine.state == Unit.State.MOVE, "1 crew is enough to move")
	check_near(engine.speed, 2.0, "the catapult moves at half brave speed (0.5x)")
	check(is_inf(SiegeEngine.fire_cooldown_for_crew(1)), "1 crew cannot fire")
	check_near(SiegeEngine.fire_cooldown_for_crew(2), 6.0, "2 crew fire slowly")
	check_near(SiegeEngine.fire_cooldown_for_crew(6), 2.5, "full crew fires fastest (2.5 s)")
	check(SiegeEngine.fire_cooldown_for_crew(4) < 6.0, "more crew -> faster")

	# Crew death unmans the vehicle.
	crew1.take_damage(9999)
	engine._prune_crew()
	check(engine.boarded_count() == 0, "dead crew no longer serves")
	_free_world(w)


func test_unmanned_catapult_takeover_switches_owner() -> void:
	var w: Dictionary = _make_world()
	var engine: SiegeEngine = w.unit_manager.spawn_unit(
		SIEGE_SCENE, 0, w.nav.cell_to_world(Vector2i(60, 60))) as SiegeEngine
	check(engine.tribe_id == 0, "the catapult starts owned by tribe 0")
	var enemy_crew: Brave = _board_crew(w, engine, 1)
	check(engine.tribe_id == 1, "boarding an UNMANNED catapult takes it over")
	check(enemy_crew.siege_boarded, "the new crew serves it")
	# A manned engine refuses foreign recruits.
	var raider: Brave = w.unit_manager.spawn_unit(
		BRAVE_SCENE, 0, engine.position + Vector3(1.5, 0.0, 0.0)) as Brave
	raider.order_crew(engine)
	check(raider.siege_engine == null, "a manned enemy catapult cannot be hijacked")
	_free_world(w)


func test_catapult_not_directly_attackable() -> void:
	var w: Dictionary = _make_world()
	var engine: SiegeEngine = w.unit_manager.spawn_unit(
		SIEGE_SCENE, 1, w.nav.cell_to_world(Vector2i(60, 60))) as SiegeEngine
	var warrior: Warrior = w.unit_manager.spawn_unit(
		WARRIOR_SCENE, 0, w.nav.cell_to_world(Vector2i(62, 60))) as Warrior
	check(warrior._scan_for_enemy(10.0) == null,
		"enemy scans skip the (untargetable) catapult")
	w.commands.order_attack([warrior] as Array[Unit], engine)
	check(warrior.attack_target == null, "order_attack on a catapult is rejected")
	engine.take_damage(9999)
	check(engine.state != Unit.State.DEAD, "the device shrugs off direct damage")
	# But the CREW is a normal target.
	var crew: Brave = _board_crew(w, engine, 1)
	check(warrior._scan_for_enemy(10.0) == crew, "attackers go for the crew instead")
	_free_world(w)


func test_shaman_cannot_crew() -> void:
	var w: Dictionary = _make_world()
	var engine: SiegeEngine = w.unit_manager.spawn_unit(
		SIEGE_SCENE, 0, w.nav.cell_to_world(Vector2i(60, 60))) as SiegeEngine
	var shaman: Shaman = Shaman.new()
	shaman.order_crew(engine)
	check(shaman.siege_engine == null and shaman.state == Unit.State.IDLE,
		"the shaman never mans a catapult")
	shaman.free()
	_free_world(w)


# --- Siege engine: bombardment ------------------------------------------------------

func test_bombard_building_stage_and_occupant_kill() -> void:
	var w: Dictionary = _make_world()
	# Enemy warrior camp with a trainee locked inside.
	var camp: WarriorCamp = w.building_manager.place(
		WARRIOR_CAMP_SCENE, w.tribe1, Vector2i(70, 60), 0, true) as WarriorCamp
	var trainee: Brave = w.unit_manager.spawn_unit(
		BRAVE_SCENE, 1, camp.entrance_world()) as Brave
	w.unit_manager.remove_from_world(trainee)
	camp.trainee = trainee
	var own_hut: Hut = w.building_manager.place(
		HUT_SCENE, w.tribe, Vector2i(70, 66), 0, true) as Hut

	var health_before: int = camp.health
	var shot: SiegeShot = SiegeShot.new()
	shot.setup(0, w.nav.cell_to_world(Vector2i(60, 60)), camp.center_world(),
		null, w.unit_manager, w.td, w.building_manager)
	while not shot.done:
		shot.tick(TICK)
	check(camp.health < health_before, "the hit building took damage")
	check(camp.destruction_stage() >= 1, "one full destruction stage was applied")
	check(camp.trainee == null, "the training slot is empty after the strike")
	check(is_instance_valid(trainee) and trainee.state == Unit.State.ROLL,
		"the stationed trainee tumbles VISIBLY out of the building")
	var roll_ticks: int = 0
	while trainee.state == Unit.State.ROLL and roll_ticks < 100:
		trainee.tick(TICK)
		roll_ticks += 1
	check(trainee.state == Unit.State.DEAD,
		"the trainee dies once the tumble ends (deferred roll death)")
	check(trainee in w.unit_manager.units, "the trainee's corpse lies in the world")
	check(own_hut.health == own_hut.max_health, "own buildings are never damaged")
	shot.free()

	# Impact on an OWN building's plot: no damage, even from own shots.
	var shot2: SiegeShot = SiegeShot.new()
	shot2.setup(0, w.nav.cell_to_world(Vector2i(60, 66)), own_hut.center_world(),
		null, w.unit_manager, w.td, w.building_manager)
	while not shot2.done:
		shot2.tick(TICK)
	check(own_hut.health == own_hut.max_health, "friendly fire never wrecks own buildings")
	shot2.free()
	_free_world(w)


## Regression: a catapult hit on an enemy STAFFED forester silently deleted the
## housed workers — nothing ever became visible outside the building. Ranged
## rule now: they die at the door as corpses lying in the world.
func test_bombard_forester_kills_workers_visibly() -> void:
	var w: Dictionary = _make_world()
	var forester: Forester = w.building_manager.place(
		FORESTER_SCENE, w.tribe1, Vector2i(70, 60), 0, true) as Forester
	var workers: Array[Brave] = []
	for i in range(2):
		var b: Brave = w.unit_manager.spawn_unit(BRAVE_SCENE, 1,
			forester.entrance_world() + Vector3(float(i), 0.0, 1.0)) as Brave
		b.order_forester(forester)
		workers.append(b)
	var ticks: int = 0
	while ticks < MAX_TICKS \
			and workers.any(func(b: Brave) -> bool: return not b.forester_inside):
		_tick_world(w)
		ticks += 1
	check(forester.occupants.size() == 2, "two enemy workers are housed inside")

	var shot: SiegeShot = SiegeShot.new()
	shot.setup(0, w.nav.cell_to_world(Vector2i(60, 60)), forester.center_world(),
		null, w.unit_manager, w.td, w.building_manager)
	while not shot.done:
		shot.tick(TICK)
	check(forester.destruction_stage() >= 1, "the forester took a destruction stage")
	for b in workers:
		check(is_instance_valid(b) and b.state == Unit.State.ROLL,
			"a housed worker tumbles visibly out of the building")
	var roll_ticks: int = 0
	while roll_ticks < 100 \
			and workers.any(func(b: Brave) -> bool: return b.state == Unit.State.ROLL):
		_tick_world(w)
		roll_ticks += 1
	for b in workers:
		check(is_instance_valid(b) and b.state == Unit.State.DEAD,
			"a housed worker dies once the tumble ends (deferred roll death)")
		check(b in w.unit_manager.units, "the worker's corpse lies in the world")
	check(forester.occupants.is_empty(), "no worker slot stays occupied")
	shot.free()
	_free_world(w)


## A building hit still spills the lava puddle (units at the impact burn), but
## that puddle never wrecks buildings on top of the shot's own stage damage.
func test_building_hit_spills_nonwrecking_lava() -> void:
	var w: Dictionary = _make_world()
	var camp: WarriorCamp = w.building_manager.place(
		WARRIOR_CAMP_SCENE, w.tribe1, Vector2i(70, 60), 0, true) as WarriorCamp
	var shot: SiegeShot = SiegeShot.new()
	shot.setup(0, w.nav.cell_to_world(Vector2i(60, 60)), camp.center_world(),
		null, w.unit_manager, w.td, w.building_manager)
	while not shot.done:
		shot.tick(TICK)
	var surges: Array = w.unit_manager.projectiles.filter(func(p): return p is LavaSurge)
	check(surges.size() == 1, "a building hit STILL spills a lava puddle")
	if surges.size() == 1:
		check(not surges[0].damage_buildings,
			"the puddle does not wreck buildings (the shot already did that)")
	shot.free()
	_free_world(w)


func test_open_ground_lava_puddle_keeps_wrecking_on() -> void:
	var w: Dictionary = _make_world()
	var impact: Vector3 = w.nav.cell_to_world(Vector2i(60, 60))
	var shot: SiegeShot = SiegeShot.new()
	shot.setup(0, impact + Vector3(-10.0, 0.0, 0.0), impact,
		null, w.unit_manager, w.td, w.building_manager)
	while not shot.done:
		shot.tick(TICK)
	var surges: Array = w.unit_manager.projectiles.filter(func(p): return p is LavaSurge)
	check(surges.size() == 1 and surges[0].damage_buildings,
		"an open-ground puddle keeps the sustained-contact wrecking rule on")
	shot.free()
	_free_world(w)


## Anti-raider bombardment: a hit on the OWN building with enemy raiders inside
## blasts them back out hurt (alive, back in the world) and the own building
## pays one destruction stage.
func test_bombard_own_raided_building() -> void:
	var w: Dictionary = _make_world()
	var hut: Hut = w.building_manager.place(
		HUT_SCENE, w.tribe, Vector2i(70, 60), 0, true) as Hut
	var raider: Unit = w.unit_manager.spawn_unit(WARRIOR_SCENE, 1, hut.entrance_world())
	check(hut.admit_raider(raider), "the enemy warrior slips inside to demolish")
	check(hut.has_raiders(), "raiders registered inside")
	var health_before: int = raider.health

	var shot: SiegeShot = SiegeShot.new()
	shot.setup(0, w.nav.cell_to_world(Vector2i(60, 60)), hut.center_world(),
		null, w.unit_manager, w.td, w.building_manager)
	while not shot.done:
		shot.tick(TICK)
	check(hut.destruction_stage() >= 1,
		"the own building pays a stage for the anti-raider shot")
	check(not hut.has_raiders(), "the raiders were blasted back out")
	check(raider.state != Unit.State.DEAD, "the raider survives the hit")
	check(raider.raiding_building == null and raider.health < health_before,
		"...hurt and back in the world")
	shot.free()
	_free_world(w)


## An ORDERED building is bombarded even with an enemy unit standing in the fire
## band (user bug 2026-12-11: the catapult shelled the units around the building
## instead). The auto-picked focus still yields to units (_auto_acquire tests).
func test_ordered_building_is_not_dropped_for_units_in_range() -> void:
	var w: Dictionary = _make_world()
	var engine: SiegeEngine = w.unit_manager.spawn_unit(
		SIEGE_SCENE, 0, Vector3(40, 0, 60)) as SiegeEngine
	_board_crew(w, engine)
	_board_crew(w, engine)
	var hut: Building = w.building_manager.place(HUT_SCENE, w.tribe1, Vector2i(53, 59), 0, true)
	# Inside the fire band (3..16 m), outside the warrior's melee aggro of the crew.
	var foe: Unit = w.unit_manager.spawn_unit(WARRIOR_SCENE, 1, Vector3(40, 0, 72))
	foe.max_health = 1000
	foe.health = 1000
	check(engine._nearest_enemy_unit(engine.fire_range()) == foe,
		"the warrior stands in the catapult's fire band")
	engine.order_attack_building(hut)
	check(engine._building_ordered, "the order marks the building focus as ordered")
	var switched: bool = false
	var ticks: int = 0
	while hut.destruction_stage() < 1 and hut.health > 0 and ticks < 600:
		_tick_world(w)
		switched = switched or engine.attack_target == foe
		ticks += 1
	check(not switched, "the catapult never swaps the ordered building for the warrior")
	check(hut.destruction_stage() >= 1 or hut.health <= 0, "the ordered hut is hit")
	# The auto scan's focus is NOT ordered and still yields to units.
	engine._set_building_target(hut, true)
	check(not engine._building_ordered and engine._building_yields_to_units(),
		"an auto-picked building focus stays interruptible")
	_free_world(w)


## The order path: an own building is only a valid bombardment target while
## raiders demolish it — and only for siege engines, never for foot units.
func test_order_attack_own_building_only_with_raiders() -> void:
	var w: Dictionary = _make_world()
	var engine: SiegeEngine = w.unit_manager.spawn_unit(
		SIEGE_SCENE, 0, Vector3(40, 0, 40)) as SiegeEngine
	var hut: Hut = w.building_manager.place(
		HUT_SCENE, w.tribe, Vector2i(50, 50), 0, true) as Hut
	engine.order_attack_building(hut)
	check(engine.attack_building == null, "own building without raiders is refused")

	var raider: Unit = w.unit_manager.spawn_unit(WARRIOR_SCENE, 1, hut.entrance_world())
	check(hut.admit_raider(raider), "raider slips inside")
	engine.order_attack_building(hut)
	check(engine.attack_building == hut, "own building WITH raiders is a valid order")
	check(engine._building_target_valid(), "focus valid while the raiders demolish")
	hut.blast_raiders(0, null)   # raiders leave: the anti-raider focus dies too
	check(not engine._building_target_valid(), "focus dropped once the raiders are gone")

	# TribeCommands routes the own-building order to engines only.
	check(hut.admit_raider(raider), "the ejected raider re-enters")
	var warrior: Unit = w.unit_manager.spawn_unit(WARRIOR_SCENE, 0, Vector3(45, 0, 45))
	engine.attack_building = null
	w.commands.order_attack_building([warrior, engine] as Array[Unit], hut)
	check(warrior.attack_building != hut, "foot units never storm the own building")
	check(engine.attack_building == hut, "TribeCommands routes the order to the engine")
	_free_world(w)


func test_bombard_construction_site_shatters() -> void:
	var w: Dictionary = _make_world()
	var site: Hut = w.building_manager.place(
		HUT_SCENE, w.tribe1, Vector2i(70, 60), 0, false) as Hut
	check(site.under_construction, "the site is under construction")
	# From the first built-in wood on (a bare plot is no target, 2026-11-23).
	for c in site._flatten_remaining.keys():
		site.work_flatten(c, 100.0)
	site.wood_delivered = 1
	site.add_build_progress(0.01)
	var shot: SiegeShot = SiegeShot.new()
	shot.setup(0, w.nav.cell_to_world(Vector2i(60, 60)), site.center_world(),
		null, w.unit_manager, w.td, w.building_manager)
	while not shot.done:
		shot.tick(TICK)
	check(site.health <= 0, "a construction site shatters outright (fragile rule)")
	shot.free()
	_free_world(w)


func test_shockwave_damages_all_units() -> void:
	var w: Dictionary = _make_world()
	var impact: Vector3 = w.nav.cell_to_world(Vector2i(60, 60))
	var foe: Brave = w.unit_manager.spawn_unit(
		BRAVE_SCENE, 1, impact + Vector3(1.0, 0.0, 0.0)) as Brave
	var friend: Brave = w.unit_manager.spawn_unit(
		BRAVE_SCENE, 0, impact + Vector3(-1.0, 0.0, 0.0)) as Brave
	var far: Brave = w.unit_manager.spawn_unit(
		BRAVE_SCENE, 1, impact + Vector3(8.0, 0.0, 0.0)) as Brave
	var shot: SiegeShot = SiegeShot.new()
	shot.setup(0, impact + Vector3(-10.0, 0.0, 0.0), impact,
		null, w.unit_manager, w.td, w.building_manager)
	while not shot.done:
		shot.tick(TICK)
	check(foe.health == foe.max_health - SiegeShot.SHOCK_DAMAGE,
		"enemies in the 3-m radius take the shock damage (30)")
	check(friend.health == friend.max_health - 15,
		"friendly fire: own units in the radius take half the shock (15 of 30, 2026-12-12)")
	check(far.health == far.max_health, "units outside the radius are untouched")
	check(w.unit_manager.projectiles.size() == 1,
		"a small lava puddle was spilled at the impact")
	shot.free()
	_free_world(w)


func test_roll_chance_by_slope() -> void:
	check_near(SiegeShot.roll_chance_for_slope(0.0), 0.4, "flat ground: 40%")
	check_near(SiegeShot.roll_chance_for_slope(0.3), 0.8, "mild slope: 80%")
	check_near(SiegeShot.roll_chance_for_slope(1.0), 1.0, "steep slope: always")
	check(SiegeShot.MIN_ROLL_DURATION >= 1.0, "shockwave rolls last at least 1 s")


## Teleports the engine AND its crew (a lone teleport would leash-prune the
## crew left behind).
func _teleport_engine(engine: SiegeEngine, pos: Vector3) -> void:
	engine.position = pos
	engine._sync_soa_pos()
	for m in engine.crew:
		if is_instance_valid(m):
			m.position = pos + Vector3(1.0, 0.0, 0.0)
			m._sync_soa_pos()


func test_engine_range_band_and_priorities() -> void:
	var w: Dictionary = _make_world()
	var engine: SiegeEngine = w.unit_manager.spawn_unit(
		SIEGE_SCENE, 0, w.nav.cell_to_world(Vector2i(50, 60))) as SiegeEngine
	_board_crew(w, engine)
	_board_crew(w, engine)
	check(engine.boarded_count() >= 2, "two crew serve (can fire)")

	# Enemy building ~20 m away: beyond range -> the engine advances.
	var camp: WarriorCamp = w.building_manager.place(
		WARRIOR_CAMP_SCENE, w.tribe1, Vector2i(70, 60), 0, true) as WarriorCamp
	engine.order_attack_building(camp)
	check(engine.state == Unit.State.ATTACK, "bombard order accepted")
	_tick_world(w)
	check(engine._has_path() or engine._pending_target != Vector3.INF
		or w.unit_manager.projectiles.size() > 0,
		"beyond 15 m the engine closes in")
	# Teleport into the band: it fires.
	_teleport_engine(engine, w.nav.cell_to_world(Vector2i(64, 60)))   # ~8.5 m
	engine._fire_cooldown = 0.0
	var ticks: int = 0
	while w.unit_manager.projectiles.filter(func(p): return p is SiegeShot).is_empty() \
			and ticks < 100:
		_tick_world(w)
		ticks += 1
	check(not w.unit_manager.projectiles.filter(func(p): return p is SiegeShot).is_empty(),
		"inside the band the engine launches shots")

	# Below minimum range: holds fire.
	for p in w.unit_manager.projectiles.duplicate():
		p.done = true
	_tick_world(w)   # flush finished projectiles
	_teleport_engine(engine, camp.center_world() + Vector3(2.0, 0.0, 0.0))
	engine._fire_cooldown = 0.0
	for i in range(30):
		_tick_world(w)
	check(w.unit_manager.projectiles.filter(func(p): return p is SiegeShot).is_empty(),
		"below the 3-m minimum range the engine holds fire")

	# Auto-priority: UNITS before buildings (user feedback) — with the camp
	# AND an enemy brave in range, the brave is engaged first.
	engine.attack_building = null
	engine._end_attack()
	engine._set_state(Unit.State.IDLE)
	_teleport_engine(engine, w.nav.cell_to_world(Vector2i(64, 60)))
	var foe: Brave = w.unit_manager.spawn_unit(
		BRAVE_SCENE, 1, engine.position + Vector3(5.0, 0.0, 0.0)) as Brave
	engine._target_search_timer = 0.0
	var scan_ticks: int = 0
	while engine.state != Unit.State.ATTACK and scan_ticks < 50:
		_tick_world(w)
		scan_ticks += 1
	check(engine.attack_target == foe,
		"auto-aggro picks the enemy UNIT before the building in range")
	check(engine.attack_building == null, "no building focus while units are around")

	# Explicit unit order clears a building focus (order reliability fix).
	engine.attack_building = camp
	engine.order_attack(foe)
	check(engine.attack_target == foe and engine.attack_building == null,
		"an attack order on a unit overrides the building focus")

	# Sieging resumes on buildings once no unit is in range.
	foe.take_damage(9999)
	engine._end_attack()
	engine._set_state(Unit.State.IDLE)
	engine._target_search_timer = 0.0
	scan_ticks = 0
	while engine.attack_building == null and scan_ticks < 50:
		_tick_world(w)
		scan_ticks += 1
	check(engine.attack_building == camp,
		"without units in range the building is engaged as fallback")

	# order_attack_building now also storms ordinary units into the building
	# (phase 7g melee assault — braves storm on this explicit order).
	var brave: Brave = w.unit_manager.spawn_unit(
		BRAVE_SCENE, 0, w.nav.cell_to_world(Vector2i(52, 60))) as Brave
	w.commands.order_attack_building([brave] as Array[Unit], camp)
	check(brave.state == Unit.State.ATTACK and brave.attack_building == camp,
		"order_attack_building sends ordinary units to storm the building (7g)")
	_free_world(w)


## The catapult must never AUTO-chase a unit (it is the slowest unit — it
## would trundle after a fleeing target forever without firing, the reported
## "drives in but never shoots" bug). Out-of-band units are ignored; a
## building within aggro is approached instead.
func test_engine_does_not_auto_chase_units() -> void:
	var w: Dictionary = _make_world()
	var engine: SiegeEngine = w.unit_manager.spawn_unit(
		SIEGE_SCENE, 0, w.nav.cell_to_world(Vector2i(50, 60))) as SiegeEngine
	_board_crew(w, engine)
	_board_crew(w, engine)
	# Enemy unit 18 m away — beyond the 15 m fire range, no building around.
	var foe: Brave = w.unit_manager.spawn_unit(
		BRAVE_SCENE, 1, w.nav.cell_to_world(Vector2i(68, 60))) as Brave
	engine._target_search_timer = 0.0
	for i in range(20):
		_tick_world(w)
	check(engine.state == Unit.State.IDLE,
		"an out-of-band enemy unit is NOT auto-chased")
	check(engine.attack_target == null, "no unit target was locked")
	check(is_instance_valid(foe), "the far unit is left alone")

	# A building within aggro IS approached (stationary → catchable).
	var camp: WarriorCamp = w.building_manager.place(
		WARRIOR_CAMP_SCENE, w.tribe1, Vector2i(62, 58), 0, true) as WarriorCamp
	engine._target_search_timer = 0.0
	var t: int = 0
	while engine.attack_building == null and t < 50:
		_tick_world(w)
		t += 1
	check(engine.attack_building == camp,
		"a building within aggro is approached instead of the far unit")
	_free_world(w)


## An EXPLICIT attack order on a unit is honoured even out of the band: the
## catapult closes in and fires (the only case it chases a unit).
func test_engine_chases_ordered_unit() -> void:
	var w: Dictionary = _make_world()
	var engine: SiegeEngine = w.unit_manager.spawn_unit(
		SIEGE_SCENE, 0, w.nav.cell_to_world(Vector2i(50, 60))) as SiegeEngine
	_board_crew(w, engine)
	_board_crew(w, engine)
	var foe: Brave = w.unit_manager.spawn_unit(
		BRAVE_SCENE, 1, w.nav.cell_to_world(Vector2i(68, 60))) as Brave
	engine.order_attack(foe)
	check(engine.attack_target == foe and engine._target_ordered,
		"the ordered unit target is marked for chasing")
	var t: int = 0
	while w.unit_manager.projectiles.filter(func(p): return p is SiegeShot).is_empty() \
			and t < 300:
		_tick_world(w)
		t += 1
	check(not w.unit_manager.projectiles.filter(func(p): return p is SiegeShot).is_empty(),
		"the ordered unit is chased into range and fired on (took %d ticks)" % t)
	_free_world(w)


# --- Range display (G toggle) ------------------------------------------------------

func test_range_renderer_ranges() -> void:
	check_near(RangeRenderer.range_for_kind(&"firewarrior"), Firewarrior.FIRE_RANGE,
		"firewarrior ring = its fire range")
	check_near(RangeRenderer.range_for_kind(&"preacher"), Preacher.CONVERT_RANGE,
		"preacher ring = its convert range")
	check_near(RangeRenderer.range_for_kind(&"siege"), SiegeEngine.FIRE_RANGE,
		"catapult ring = its fire range")
	check(RangeRenderer.range_for_kind(&"brave") == 0.0, "braves have no range ring")
	check(RangeRenderer.range_for_kind(&"warrior") == 0.0, "warriors have no range ring")
	check(RangeRenderer.range_for_kind(&"shaman") == 0.0, "the shaman has no range ring")


## The range rings hug the terrain (one band surface per ring); a zero radius
## draws nothing.
func test_terrain_ring_builds_surface() -> void:
	var td: TerrainData = _flat_terrain()
	var im: ImmediateMesh = ImmediateMesh.new()
	TerrainRing.add_band(im, Vector3(60.0, 5.0, 60.0), 8.0, td, Color(1, 0, 0, 1))
	check(im.get_surface_count() == 1, "a ring band adds one terrain-conforming surface")
	im.clear_surfaces()
	TerrainRing.add_band(im, Vector3(60.0, 5.0, 60.0), 0.0, td, Color(1, 0, 0, 1))
	check(im.get_surface_count() == 0, "a zero-radius ring draws nothing")


## Regression (user bug): RangeRenderer used to open one mesh SURFACE per ring
## via add_band — with a big army (hundreds of firewarriors/preachers/siege
## units, some drawing two rings) that blew past Godot's per-mesh surface cap
## and spammed "mesh->surface_count == MAX_MESH_SURFACES". add_band_triangles
## batches any number of rings into ONE already-open surface instead.
func test_terrain_ring_batches_many_rings_into_one_surface() -> void:
	var td: TerrainData = _flat_terrain()
	var im: ImmediateMesh = ImmediateMesh.new()
	im.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in range(400):   # comfortably above any real per-mesh surface cap
		TerrainRing.add_band_triangles(im, Vector3(60.0 + float(i), 5.0, 60.0),
			8.0, td, Color(1, 0, 0, 1))
	im.surface_end()
	check(im.get_surface_count() == 1,
		"400 batched rings still add exactly one mesh surface")


# --- Attack-move resumes after combat (all units) ----------------------------------

## Deterministic (no combat RNG): attack-move, engage a target, the target
## dies → the unit must resume the march to its destination, not idle at the
## corpse. This is a general Unit behaviour (all units), verified via the
## warrior; combat outcome itself is left out to keep the test stable.
func test_attack_move_resumes_after_combat() -> void:
	var w: Dictionary = _make_world()
	var warrior: Warrior = w.unit_manager.spawn_unit(
		WARRIOR_SCENE, 0, w.nav.cell_to_world(Vector2i(50, 60))) as Warrior
	var foe: Brave = w.unit_manager.spawn_unit(
		BRAVE_SCENE, 1, w.nav.cell_to_world(Vector2i(56, 60))) as Brave
	var dest: Vector3 = w.nav.cell_to_world(Vector2i(80, 60))
	warrior.order_move(dest, false, true)   # attack-move
	check(warrior.waypoint_queue.size() == 1, "the destination is queued")
	warrior._begin_attack(foe)              # engage an enemy on the way
	check(warrior.state == Unit.State.ATTACK, "the unit stops to fight")
	check(warrior.waypoint_queue.size() == 1, "the move destination is kept during combat")
	# The target dies; simulate the death notification the killer receives.
	foe.take_damage(9999)
	warrior._on_target_died(foe)
	check(warrior.state == Unit.State.MOVE,
		"the unit resumes marching once the fight is over")
	var d0: float = Vector2(warrior.position.x - dest.x, warrior.position.z - dest.z).length()
	for i in range(40):
		_tick_world(w)
	var d1: float = Vector2(warrior.position.x - dest.x, warrior.position.z - dest.z).length()
	check(d1 < d0 - 1.0,
		"it carries on toward the attack-move destination after combat")
	_free_world(w)


# --- Crew walks with the vehicle (no teleport) --------------------------------------

func test_crew_walks_with_engine() -> void:
	var w: Dictionary = _make_world()
	var engine: SiegeEngine = w.unit_manager.spawn_unit(
		SIEGE_SCENE, 0, w.nav.cell_to_world(Vector2i(60, 60))) as SiegeEngine
	var crew: Brave = _board_crew(w, engine)
	# Settle at the slot: standing, not walking.
	for i in range(40):
		_tick_world(w)
	check(not crew._crew_walking, "a settled crew member stands (idle), not walking")

	# The engine moves: the crew follows on foot in bounded steps (no teleport).
	engine.order_move(w.nav.cell_to_world(Vector2i(72, 60)))
	for i in range(3):
		_tick_world(w)   # let the queued path resolve and the motion start
	var prev: Vector3 = crew.position
	_tick_world(w)
	var step: float = Vector2(crew.position.x - prev.x, crew.position.z - prev.z).length()
	check(crew._crew_walking, "the crew walks while the engine moves")
	check(step <= engine.speed * 2.0 * TICK + 0.06,
		"the crew steps at (about) the engine's speed — it does not teleport")
	# It keeps formation near its slot.
	var slot: Vector3 = engine.crew_slot_position(crew)
	check(Vector2(crew.position.x - slot.x, crew.position.z - slot.z).length() < 2.0,
		"the crew holds its side slot in lockstep")
	_free_world(w)


# --- Workshop dispatches the crewed catapult off the entrance -----------------------

func test_workshop_dispatches_crewed_catapult() -> void:
	var w: Dictionary = _make_world()
	var ws: Workshop = _place_workshop(w)
	w.wood_pile_manager.deposit(ws.delivery_point(), 20)
	var worker: Brave = _house_worker(w, ws)
	check(worker.workshop_inside, "producer housed")
	# Idle braves near the entrance auto-man the fresh catapult.
	w.unit_manager.spawn_unit(BRAVE_SCENE, 0, ws.entrance_world() + Vector3(2.0, 0.0, 2.0))
	w.unit_manager.spawn_unit(BRAVE_SCENE, 0, ws.entrance_world() + Vector3(-2.0, 0.0, 2.0))
	for i in range(91):
		ws._tick_active(1.0)
	var engines: Array = _siege_units(w)
	check(engines.size() == 1, "catapult finished")
	if engines.size() == 1:
		var engine: SiegeEngine = engines[0]
		# Once a crew has boarded, the catapult drives off the entrance pad.
		var t: int = 0
		while ws.exit_blocked() and t < MAX_TICKS:
			_tick_world(w)
			t += 1
		check(not ws.exit_blocked(),
			"the crewed catapult drives off the entrance pad (took %d ticks)" % t)
		check(engine.boarded_count() >= 1, "it moved under its own crew")
		var d: float = Vector2(engine.position.x - ws.entrance_world().x,
			engine.position.z - ws.entrance_world().z).length()
		check(d > Workshop.EXIT_CLEAR_RADIUS,
			"the catapult left the entrance area so the next one can be built")
	_free_world(w)


# --- Vehicle destruction (fire/lava burn, terrain rip) -----------------------------

func test_engine_burns_from_fire_spell_and_sinks() -> void:
	var w: Dictionary = _make_world()
	var engine: SiegeEngine = w.unit_manager.spawn_unit(
		SIEGE_SCENE, 0, w.nav.cell_to_world(Vector2i(60, 60))) as SiegeEngine
	var crew: Brave = _board_crew(w, engine)
	# Enemy shaman fireball hits the vehicle: it catches fire...
	var bolt: FireballBolt = FireballBolt.new()
	bolt.setup(1, engine.position + Vector3(-8.0, 0.0, 0.0), engine.position,
		null, w.unit_manager, w.td)
	while not bolt.done:
		bolt.tick(TICK)
	bolt.free()
	check(engine.is_burning(), "a fire-spell hit sets the catapult alight")
	# ...burns out and is destroyed; the crew survives and is released.
	var t: float = 0.0
	while engine.state != Unit.State.DEAD and t < 10.0:
		_tick_world(w)
		t += TICK
	check(engine.state == Unit.State.DEAD, "the burning catapult is destroyed")
	check(is_instance_valid(crew) and crew.state != Unit.State.DEAD,
		"the crew survives the loss of the vehicle")
	check(crew.siege_engine == null and crew.state == Unit.State.IDLE,
		"the crew is released and individually controllable again")
	_free_world(w)


func test_engine_burns_from_lava() -> void:
	var w: Dictionary = _make_world()
	var engine: SiegeEngine = w.unit_manager.spawn_unit(
		SIEGE_SCENE, 0, w.nav.cell_to_world(Vector2i(60, 60))) as SiegeEngine
	var surge: LavaSurge = LavaSurge.new()
	surge.setup(engine.position, w.unit_manager, w.td, 3.0)
	for i in range(10):
		surge.tick(TICK)
	check(engine.is_burning(), "lava sets the catapult alight")
	surge.free()
	_free_world(w)


func test_engine_bursts_on_terrain_rip() -> void:
	var w: Dictionary = _make_world()
	var engine: SiegeEngine = w.unit_manager.spawn_unit(
		SIEGE_SCENE, 0, w.nav.cell_to_world(Vector2i(60, 60))) as SiegeEngine
	var crew: Brave = _board_crew(w, engine)
	check(engine.state != Unit.State.DEAD, "intact on level ground")
	# A spell rips a cliff under the chassis (way beyond drivable slopes):
	# the whole +x side of the vehicle is heaved several metres up.
	var c: Vector2i = w.nav.world_to_cell(engine.position)
	for vz in range(c.y - 2, c.y + 4):
		for vx in range(c.x + 1, c.x + 4):
			w.td.set_vertex_height(vx, vz, w.td.vertex_height(vx, vz) + 6.0)
	var t: float = 0.0
	while engine.state != Unit.State.DEAD and t < 3.0:
		_tick_world(w)
		t += TICK
	check(engine.state == Unit.State.DEAD, "the torn ground bursts the catapult")
	check(is_instance_valid(crew) and crew.state != Unit.State.DEAD
		and crew.siege_engine == null,
		"the crew survives the burst and is released")
	_free_world(w)


func test_tornado_lifts_and_bursts_catapult() -> void:
	var w: Dictionary = _make_world()
	var engine: SiegeEngine = w.unit_manager.spawn_unit(
		SIEGE_SCENE, 0, w.nav.cell_to_world(Vector2i(60, 60))) as SiegeEngine
	_board_crew(w, engine)
	var vortex: TornadoVortex = TornadoVortex.new()
	vortex.setup(0, engine.position, w.unit_manager, w.td, w.building_manager)
	# After the 1 s grace window the catapult is captured (rising) but intact.
	vortex._affect_siege_engines(1.0)
	check(engine.state != Unit.State.DEAD, "after the grace window the catapult only rises")
	check(engine._tornado_captured, "the tornado captures the catapult")
	# Rising to the tip (SIEGE_RISE_TIME) bursts it into two 1-wood chunks.
	vortex._affect_siege_engines(TornadoVortex.SIEGE_RISE_TIME)
	check(engine.state == Unit.State.DEAD, "at the tip the catapult bursts")
	var chunks: int = 0
	for p in w.unit_manager.projectiles:
		if p is TornadoDebris and p.wood == 1:
			chunks += 1
	check(chunks == 2, "the burst leaves two 1-wood chunks flying")
	var bursts: int = 0
	for p in w.unit_manager.projectiles:
		if p is BuildingDebris:
			bursts += 1
	check(bursts >= 1, "the tornado burst also spawns a visible debris effect")
	# They fling and settle into 2 wood total.
	var t: int = 0
	while not w.unit_manager.projectiles.is_empty() and t < 400:
		w.unit_manager.tick(0.1)
		t += 1
	check(w.wood_pile_manager.total_wood() == 2,
		"the two chunks settle into 2 wood on the ground")
	vortex.free()
	_free_world(w)


## Drifting out of the influence radius before the 1 s grace window resets the
## timer: the catapult is never captured and never leaves the ground, so it
## survives and cannot drop onto a building.
func test_tornado_near_reset_spares_catapult() -> void:
	var w: Dictionary = _make_world()
	var engine: SiegeEngine = w.unit_manager.spawn_unit(
		SIEGE_SCENE, 0, w.nav.cell_to_world(Vector2i(60, 60))) as SiegeEngine
	_board_crew(w, engine)
	var vortex: TornadoVortex = TornadoVortex.new()
	vortex.setup(0, engine.position, w.unit_manager, w.td, w.building_manager)
	vortex._affect_siege_engines(0.5)   # 0.5 s near, under the grace window
	check(engine.state != Unit.State.DEAD, "not yet captured")
	check(not engine._tornado_captured, "under the grace window it is not captured")
	# Tornado drifts away, then comes back briefly — the timer restarts.
	vortex.position += Vector3(20.0, 0.0, 0.0)
	vortex._affect_siege_engines(0.2)
	vortex.position = engine.position
	vortex._affect_siege_engines(0.5)   # only 0.5 s again -> still alive
	check(engine.state != Unit.State.DEAD,
		"a broken-off approach does not accumulate — no capture under 1 s continuous")
	check(not engine._tornado_captured, "still not captured")
	vortex.free()
	_free_world(w)


## A captured catapult that has not reached the tip when the vortex ends explodes
## in mid-air: it dies and flings two 1-wood chunks from its current height.
func test_tornado_end_explodes_captured_catapult_in_air() -> void:
	var w: Dictionary = _make_world()
	var engine: SiegeEngine = w.unit_manager.spawn_unit(
		SIEGE_SCENE, 0, w.nav.cell_to_world(Vector2i(60, 60))) as SiegeEngine
	_board_crew(w, engine)
	var ground_y: float = engine.position.y
	var vortex: TornadoVortex = TornadoVortex.new()
	vortex.setup(0, engine.position, w.unit_manager, w.td, w.building_manager)
	vortex._affect_siege_engines(1.0)                       # capture
	vortex._affect_siege_engines(0.5)                       # part-way up, still alive
	check(engine.state != Unit.State.DEAD, "still rising, not yet at the tip")
	check(engine.position.y > ground_y, "the captured catapult is airborne")
	# Vortex ends before the catapult reaches the tip -> mid-air explosion.
	vortex._release_all_riders()
	check(engine.state == Unit.State.DEAD, "the ending vortex explodes it in mid-air")
	var chunks: int = 0
	for p in w.unit_manager.projectiles:
		if p is TornadoDebris and p.wood == 1:
			chunks += 1
	check(chunks == 2, "the mid-air explosion flings two 1-wood chunks")
	vortex.free()
	_free_world(w)


# --- Selection rules (crew selects the catapult) ------------------------------------

func test_crew_selection_maps_to_engine() -> void:
	var w: Dictionary = _make_world()
	var engine: SiegeEngine = w.unit_manager.spawn_unit(
		SIEGE_SCENE, 0, w.nav.cell_to_world(Vector2i(60, 60))) as SiegeEngine
	var crew: Brave = _board_crew(w, engine)
	var loose: Brave = w.unit_manager.spawn_unit(
		BRAVE_SCENE, 0, w.nav.cell_to_world(Vector2i(70, 70))) as Brave
	check(SelectionManager._crew_to_engine(crew) == engine,
		"picking a crew member yields its catapult")
	check(SelectionManager._crew_to_engine(loose) == loose,
		"ordinary units pass through the crew mapping")
	check(engine.selection_ring_scale() > loose.selection_ring_scale(),
		"the catapult shows a bigger selection ring than a unit")
	_free_world(w)


# --- Vehicle navigation ----------------------------------------------------------

func test_vehicle_paths_need_wide_corridors() -> void:
	var w: Dictionary = _make_world()
	var nav: NavGrid = w.nav
	# Wall across the map with a 1-cell gap: fine for units, closed to vehicles.
	var wall_x: int = 64
	for z in range(0, TerrainData.SIZE):
		if z == 60:
			continue   # the 1-cell gap
		nav.fill_solid_region(Rect2i(Vector2i(wall_x, z), Vector2i(1, 1)), true)
	var from: Vector3 = nav.cell_to_world(Vector2i(50, 60))
	var to: Vector3 = nav.cell_to_world(Vector2i(80, 60))
	check(not nav.find_path(from, to).is_empty(),
		"a unit squeezes through the 1-cell gap")
	check(nav.find_vehicle_path(from, to).is_empty(),
		"the vehicle cannot pass the 1-cell gap")
	# Widen to 2 cells: now the vehicle fits.
	nav.fill_solid_region(Rect2i(Vector2i(wall_x, 61), Vector2i(1, 1)), false)
	check(not nav.find_vehicle_path(from, to).is_empty(),
		"a 2-cell corridor is wide enough for the vehicle")
	_free_world(w)


## A vehicle path must not begin with the vehicle's OWN cell centre: driving
## off-centre, heading to that centre first is a backward/sideways dart, and a
## combat approach re-plans it on every tick against a moving target -> jitter
## instead of pursuit (fire-ram-vs-panicking-unit wobble).
func test_vehicle_path_skips_redundant_own_cell_waypoint() -> void:
	var w: Dictionary = _make_world()
	var um: UnitManager = w.unit_manager
	var cell: Vector2i = Vector2i(60, 60)
	var base: Vector3 = w.nav.cell_to_world(cell)
	# Spawn the vehicle noticeably off-centre inside its cell.
	var veh: Unit = um.spawn_unit(SIEGE_SCENE, 0, base + Vector3(0.35, 0.0, 0.0))
	check(veh is CrewedVehicle, "spawned a crewed vehicle")
	check(w.nav.world_to_cell(veh.position) == cell, "vehicle is inside cell (60,60)")
	check(veh._plan_path_to(w.nav.cell_to_world(Vector2i(70, 60))),
		"vehicle path to a far cell planned")
	var p: PackedVector3Array = veh._path   # plan does not enter MOVE; read directly
	check(p.size() > 0, "non-empty vehicle path")
	if p.size() > 0:
		check(w.nav.world_to_cell(p[0]) != cell,
			"path skips the redundant own-cell first waypoint (no backward dart)")
	_free_world(w)


# --- Roll hardening (§9): rolls abort attacks, casts and conversions ----------------

func test_roll_aborts_attack() -> void:
	var attacker: Warrior = Warrior.new()
	var victim: Brave = Brave.new()
	attacker._begin_attack(victim)
	check(attacker.attack_target == victim, "attack running")
	attacker.start_roll(Vector3(1, 0, 0))
	check(attacker.state == Unit.State.ROLL, "attacker rolls")
	check(attacker.attack_target == null, "the roll dropped the attack target")
	attacker.free()
	victim.free()


func test_roll_aborts_preacher_conversion() -> void:
	# Preacher rolls mid-channel: the sitting victim stands up.
	var preacher: Preacher = Preacher.new()
	var victim: Brave = Brave.new()
	preacher.state = Unit.State.CAST
	check(victim.begin_conversion(preacher, 5.0), "victim pacified")
	check(victim.state == Unit.State.SIT, "victim sits")
	preacher.start_roll(Vector3(1, 0, 0))
	check(preacher.state == Unit.State.ROLL, "preacher rolls")
	victim.tick(TICK)
	check(victim.state != Unit.State.SIT and victim.converting_preacher == null,
		"the victim stands up once the preacher tumbles")
	preacher.free()
	victim.free()


func test_roll_aborts_victim_conversion() -> void:
	# The SIT victim itself is bowled over: the conversion breaks.
	var preacher: Preacher = Preacher.new()
	var victim: Brave = Brave.new()
	preacher.state = Unit.State.CAST
	victim.begin_conversion(preacher, 5.0)
	victim.conversion_progress = 3.0
	victim.start_roll(Vector3(1, 0, 0))
	check(victim.state == Unit.State.ROLL, "the victim rolls")
	check(victim.converting_preacher == null and victim.conversion_progress == 0.0,
		"rolling broke the conversion (progress lost)")
	# And a rolling unit cannot be pacified at all.
	check(not victim.begin_conversion(preacher, 5.0),
		"a rolling unit cannot be converted")
	preacher.free()
	victim.free()


func test_roll_aborts_shaman_cast() -> void:
	var shaman: Shaman = Shaman.new()
	var spell: Spell = Spell.new()
	spell.charges = 1
	check(shaman.order_cast(spell, Vector3(5, 0, 5), null), "cast order accepted")
	check(shaman.state == Unit.State.CAST and shaman.pending_spell == spell,
		"shaman is casting")
	shaman.start_roll(Vector3(1, 0, 0))
	check(shaman.state == Unit.State.ROLL, "shaman rolls")
	check(shaman.pending_spell == null, "the roll cancelled the pending cast")
	check(spell.charges == 1, "the charge is kept (cast never released)")
	shaman.free()


# --- AI ---------------------------------------------------------------------------

func test_ai_builds_workshop_after_temple() -> void:
	var w: Dictionary = _make_world()
	var ai: AIController = AIController.new()
	ai.setup(w.tribe, w.commands, w.unit_manager, w.building_manager,
		w.tree_manager, w.nav, Vector2i(60, 60))
	# Enough trees near the base — otherwise the AI wants a forester first.
	for i in range(8):
		w.tree_manager.spawn_tree(Vector2i(58 + 3 * (i % 4), 66 + 3 * (i / 4)),
			TreeResource.MAX_STAGE)
	# Full essential base: huts (AIState.TARGET_HUTS), the base wood rack (10e:
	# it comes right after the first camp) and all three camps — workshop next.
	for i in range(AIState.TARGET_HUTS):
		w.building_manager.place(HUT_SCENE, w.tribe, Vector2i(50, 44 + 6 * i), 0, true)
	w.building_manager.place(
		preload("res://scenes/buildings/wood_depot.tscn"), w.tribe,
		Vector2i(46, 50), 0, true)
	w.building_manager.place(WARRIOR_CAMP_SCENE, w.tribe, Vector2i(56, 50), 0, true)
	w.building_manager.place(
		preload("res://scenes/buildings/firewarrior_camp.tscn"), w.tribe,
		Vector2i(56, 56), 0, true)
	w.building_manager.place(
		preload("res://scenes/buildings/temple.tscn"), w.tribe,
		Vector2i(56, 62), 0, true)
	# 10h Teil 2: davor kommen noch die Huetten-Regale (Wohnraum vor Fahrzeugen) —
	# jede noch ausbaubare Huette ohne Regal bekommt eines, gedeckelt auf
	# AI_MAX_HUT_RACKS. Hier abarbeiten, dann muss die Werkstatt folgen.
	for i in range(Balance.AI_MAX_HUT_RACKS):
		var needy: Building = ai._hut_needing_rack(ai.build_tick_cache())
		if needy == null:
			break
		var drop: Vector3 = needy.delivery_point()
		var placed: Building = null
		for off in [Vector2i(2, 0), Vector2i(-2, 0), Vector2i(0, 2), Vector2i(0, -2),
				Vector2i(3, 0)]:
			placed = w.building_manager.place(
				preload("res://scenes/buildings/wood_depot.tscn"), w.tribe,
				w.nav.world_to_cell(drop) + off, 0, true)
			if placed != null:
				break
		if placed == null:
			break
	var next: PackedScene = ai._next_building_scene(ai.build_tick_cache())
	check(next != null and next.resource_path.ends_with("workshop.tscn"),
		"nach den Huetten-Regalen plant die KI die Werkstatt")
	# Staffing: idle braves are sent in as workers.
	var ws: Workshop = _place_workshop(w, Vector2i(64, 50))
	for i in range(12):
		w.unit_manager.spawn_unit(BRAVE_SCENE, 0,
			w.nav.cell_to_world(Vector2i(62, 48 + i)))
	ai._staff_workshops(ai.build_tick_cache())
	check(ws.occupants.size() == 3, "the AI staffs the workshop with 3 braves")
	ai.free()
	_free_world(w)


## Phase 8.2: two siege engines keep the vehicle separation distance (crews
## included, they glide on their side slots) — engines parked on top of each
## other used to overlap visually and their crews clipped into each other.
## Pedestrians still cannot shove a vehicle around (push_immune).
func test_vehicle_separation_spreads_engines() -> void:
	var w: Dictionary = _make_world()
	var e1: SiegeEngine = w.unit_manager.spawn_unit(
		SIEGE_SCENE, 0, w.nav.cell_to_world(Vector2i(60, 60))) as SiegeEngine
	var e2: SiegeEngine = w.unit_manager.spawn_unit(
		SIEGE_SCENE, 0, Vector3(61.0, 0.0, 60.5)) as SiegeEngine
	check(e1.vehicle_separation > 2.0, "engines carry a big separation radius")
	for i in range(300):
		_tick_world(w)
	var d: float = Vector2(e1.position.x - e2.position.x,
		e1.position.z - e2.position.z).length()
	check(d >= e1.vehicle_separation - 0.4,
		"the engines spread apart (%.2f m)" % d)

	# A pedestrian right at an engine does not shove the vehicle around.
	var before: Vector3 = e1.position
	w.unit_manager.spawn_unit(BRAVE_SCENE, 0,
		e1.position + Vector3(0.2, 0.0, 0.0))
	for i in range(100):
		_tick_world(w)
	check(Vector2(e1.position.x - before.x, e1.position.z - before.z).length() < 0.5,
		"a pedestrian cannot push the vehicle away")
	_free_world(w)


# --- Damaged workshop keeps its production stock ------------------------------

## A merely damaged workshop leaves its entrance catapult-stock on the ground —
## the passive repair-absorb must NOT eat it (this was the catapult-shot bug).
## Only an actively staffed repair (or fire) consumes it.
func test_damaged_workshop_keeps_stock() -> void:
	var w: Dictionary = _make_world()
	var ws: Workshop = _place_workshop(w)
	w.wood_pile_manager.deposit(ws.delivery_point(), 15)
	var stock0: int = ws.stock_wood()
	check(stock0 > 0, "stock piled at the entrance")
	ws.apply_destruction_stages(1)   # damage into stage 1, nobody repairing
	check(ws.destruction_stage() >= 1 and ws.health > 0, "workshop damaged but standing")
	check(ws.workers.is_empty(), "no repair crew assigned")
	check(not ws._absorbs_repair_wood(), "no passive absorb without a repair crew")
	for i in range(300):
		_tick_world(w)
	check(ws.stock_wood() == stock0, "the damaged workshop leaves its stock lying")
	_free_world(w)


# --- Auto-recrew: military units man nearby ground vehicles (per-tribe toggle) ----

## An idle warrior next to an own under-crewed catapult is auto-assigned as crew.
func test_auto_recrew_backfills_own_vehicle() -> void:
	var w: Dictionary = _make_world()
	var engine: SiegeEngine = w.unit_manager.spawn_unit(
		SIEGE_SCENE, 0, w.nav.cell_to_world(Vector2i(60, 60))) as SiegeEngine
	var warrior: Warrior = w.unit_manager.spawn_unit(
		WARRIOR_SCENE, 0, engine.position + Vector3(2.0, 0.0, 0.0)) as Warrior
	check(warrior.siege_engine == null, "warrior starts unassigned")
	engine._tick_auto_recrew(engine.RECREW_SCAN_INTERVAL + 1.0)
	check(warrior.siege_engine == engine, "the warrior is auto-assigned to the vehicle")
	_free_world(w)


## The per-tribe toggle gates it: with auto_recrew_vehicles off, nobody is pulled in.
func test_auto_recrew_toggle_off() -> void:
	var w: Dictionary = _make_world()
	w.tribe.auto_recrew_vehicles = false
	var engine: SiegeEngine = w.unit_manager.spawn_unit(
		SIEGE_SCENE, 0, w.nav.cell_to_world(Vector2i(60, 60))) as SiegeEngine
	var warrior: Warrior = w.unit_manager.spawn_unit(
		WARRIOR_SCENE, 0, engine.position + Vector3(2.0, 0.0, 0.0)) as Warrior
	engine._tick_auto_recrew(engine.RECREW_SCAN_INTERVAL + 1.0)
	check(warrior.siege_engine == null, "toggle off: no auto-crewing")
	_free_world(w)


## Braves are never pulled in by the new behaviour (military units only; the
## shaman is rejected by accepts_crew_unit — see test_shaman_cannot_crew).
func test_auto_recrew_excludes_braves() -> void:
	var w: Dictionary = _make_world()
	var engine: SiegeEngine = w.unit_manager.spawn_unit(
		SIEGE_SCENE, 0, w.nav.cell_to_world(Vector2i(60, 60))) as SiegeEngine
	var brave: Brave = w.unit_manager.spawn_unit(
		BRAVE_SCENE, 0, engine.position + Vector3(2.0, 0.0, 0.0)) as Brave
	engine._tick_auto_recrew(engine.RECREW_SCAN_INTERVAL + 1.0)
	check(brave.siege_engine == null, "braves are not auto-pulled as vehicle crew")
	_free_world(w)


## A unit in melee is not pulled off the fight (spec: only while NOT in melee).
func test_auto_recrew_skips_melee() -> void:
	var w: Dictionary = _make_world()
	var engine: SiegeEngine = w.unit_manager.spawn_unit(
		SIEGE_SCENE, 0, w.nav.cell_to_world(Vector2i(60, 60))) as SiegeEngine
	var warrior: Warrior = w.unit_manager.spawn_unit(
		WARRIOR_SCENE, 0, engine.position + Vector3(2.0, 0.0, 0.0)) as Warrior
	warrior._in_melee = true
	engine._tick_auto_recrew(engine.RECREW_SCAN_INTERVAL + 1.0)
	check(warrior.siege_engine == null, "a unit in melee is not auto-crewed")
	_free_world(w)


## A foreign unit claims a genuinely ABANDONED (crewless) enemy vehicle...
func test_auto_recrew_claims_abandoned_enemy_vehicle() -> void:
	var w: Dictionary = _make_world()
	var engine: SiegeEngine = w.unit_manager.spawn_unit(
		SIEGE_SCENE, 1, w.nav.cell_to_world(Vector2i(60, 60))) as SiegeEngine
	var warrior: Warrior = w.unit_manager.spawn_unit(
		WARRIOR_SCENE, 0, engine.position + Vector3(2.0, 0.0, 0.0)) as Warrior
	engine._tick_auto_recrew(engine.RECREW_SCAN_INTERVAL + 1.0)
	check(warrior.siege_engine == engine, "an abandoned enemy vehicle is claimed")
	_free_world(w)


## ...but NOT one the owner is already manning (inbound crew present).
func test_auto_recrew_skips_owner_manned_vehicle() -> void:
	var w: Dictionary = _make_world()
	var engine: SiegeEngine = w.unit_manager.spawn_unit(
		SIEGE_SCENE, 1, w.nav.cell_to_world(Vector2i(60, 60))) as SiegeEngine
	# An owner brave is walking over to man it (inbound crew, not yet boarded).
	var owner: Brave = w.unit_manager.spawn_unit(
		BRAVE_SCENE, 1, engine.position + Vector3(1.0, 0.0, 0.0)) as Brave
	owner.order_crew(engine)
	var warrior: Warrior = w.unit_manager.spawn_unit(
		WARRIOR_SCENE, 0, engine.position + Vector3(2.0, 0.0, 0.0)) as Warrior
	engine._tick_auto_recrew(engine.RECREW_SCAN_INTERVAL + 1.0)
	check(warrior.siege_engine == null,
		"a foreign unit does not snipe a vehicle the owner is manning")
	_free_world(w)


## Unmanned vehicles drop EVERY order (user report): a hijacked / re-crewed
## vehicle must never drive off on the previous owner's route.
func test_unmanned_vehicle_clears_orders() -> void:
	var w: Dictionary = _make_world()
	var engine: SiegeEngine = w.unit_manager.spawn_unit(
		SIEGE_SCENE, 0, w.nav.cell_to_world(Vector2i(60, 60))) as SiegeEngine
	var crew: Brave = _board_crew(w, engine, 0)
	engine.order_move(w.nav.cell_to_world(Vector2i(80, 60)))
	check(engine.state == Unit.State.MOVE, "the crewed catapult starts its move")
	# Crew dies (or is converted away): the vehicle becomes unmanned.
	crew.take_damage(9999)
	_tick_world(w)
	check(engine.boarded_count() == 0, "the catapult is now unmanned")
	check(engine.state == Unit.State.IDLE, "an unmanned vehicle drops out of MOVE")
	check(engine.waypoint_queue.is_empty(),
		"an unmanned vehicle clears its route (no driving off unordered)")
	_free_world(w)


## A parked (unmanned, stationary) vehicle blocks its footprint on the VEHICLE
## grid so other vehicles path around it instead of shoving past (user report);
## crewing it lifts the block again.
func test_parked_vehicle_blocks_vehicle_grid() -> void:
	var w: Dictionary = _make_world()
	var cell: Vector2i = Vector2i(60, 60)
	check(w.nav.is_cell_vehicle_walkable(cell),
		"the cell is vehicle-passable on flat ground")
	var engine: SiegeEngine = w.unit_manager.spawn_unit(
		SIEGE_SCENE, 0, w.nav.cell_to_world(cell)) as SiegeEngine
	_tick_world(w)   # the unmanned catapult parks itself as a nav obstacle
	check(not w.nav.is_cell_vehicle_walkable(cell),
		"a parked unmanned vehicle blocks its cell so others route around it")
	_board_crew(w, engine, 0)
	check(w.nav.is_cell_vehicle_walkable(cell),
		"a crewed vehicle no longer blocks the vehicle grid")
	_free_world(w)


## The parked block covers the SEPARATION DISC, not just the chassis: a manned
## catapult routed past a parked fire ram must plan its waypoints outside the
## separation bubble — the old chassis-only 3x3 block let the route graze the
## hulk at ~1.5 m, the separation fought the path every tick and the catapult
## wrestled at the ram instead of driving around (user report, start base).
func test_route_keeps_separation_distance_to_parked_vehicle() -> void:
	var w: Dictionary = _make_world()
	var ram: FireRam = w.unit_manager.spawn_unit(
		FIRE_RAM_SCENE, 0, w.nav.cell_to_world(Vector2i(64, 64))) as FireRam
	_tick_world(w)   # the unmanned ram parks its separation disc
	var cat: SiegeEngine = w.unit_manager.spawn_unit(
		SIEGE_SCENE, 0, w.nav.cell_to_world(Vector2i(61, 62))) as SiegeEngine
	_board_crew(w, cat, 0)
	cat.order_move(w.nav.cell_to_world(Vector2i(76, 70)))   # beyond the ram
	check(cat._path.size() > 0, "the move order plans a route around the hulk")
	var min_wp: float = INF
	for i in range(cat._path.size()):
		min_wp = minf(min_wp, Vector2(cat._path[i].x - ram.position.x,
			cat._path[i].z - ram.position.z).length())
	check(min_wp >= cat.vehicle_separation - 0.4,
		"every waypoint stays outside the separation bubble (min %.2f m)" % min_wp)
	var arrived: bool = false
	for t in range(450):
		_tick_world(w)
		if Vector2(cat.position.x - w.nav.cell_to_world(Vector2i(76, 70)).x,
				cat.position.z - w.nav.cell_to_world(Vector2i(76, 70)).z).length() < 2.0:
			arrived = true
			break
	check(arrived, "the catapult reaches its destination without wrestling the hulk")
	_free_world(w)


## Vehicles never join the idle 6-packs: two parked rams next to idle braves
## used to dock onto a formation slot after the regroup delay and drive off
## on their own (user report: idle rams creeping toward each other).
func test_vehicles_never_join_idle_groups() -> void:
	var w: Dictionary = _make_world()
	var ram: FireRam = w.unit_manager.spawn_unit(
		FIRE_RAM_SCENE, 0, w.nav.cell_to_world(Vector2i(60, 60))) as FireRam
	for i in range(3):
		w.unit_manager.spawn_unit(BRAVE_SCENE, 0,
			w.nav.cell_to_world(Vector2i(61 + i, 62)))
	var start: Vector3 = ram.position
	for t in range(int(UnitManager.IDLE_REGROUP_DELAY * 30.0) + 300):
		_tick_world(w)
	check(ram.idle_group == null, "the parked ram never joins an idle 6-pack")
	check(Vector2(ram.position.x - start.x, ram.position.z - start.z).length() < 0.5,
		"the parked ram stays put (no formation-slot drive-off)")
	_free_world(w)


# --- Reincarnation circle is no vehicle target (10g) ---------------------------------
# Until 10g the vehicle paths never consulted Building.is_attackable(): a catapult
# took an explicit order on the enemy circle, and worse, _scan_enemy_building
# picked it automatically because it sits on the base anchor and was usually the
# NEAREST enemy building — so an engine parked and shelled an invulnerable target
# for the rest of the match. The old is_assailable_by_units() name is why nobody
# noticed: it read as "units only".

const SITE_SCENE_10G: PackedScene = preload("res://scenes/buildings/reincarnation_site.tscn")


func test_catapult_refuses_an_order_on_the_reincarnation_site() -> void:
	var w: Dictionary = _make_world()
	var site: Building = w.building_manager.place(SITE_SCENE_10G, w.tribe1,
		Vector2i(50, 50), 0, true)
	var engine: SiegeEngine = w.unit_manager.spawn_unit(
		SIEGE_SCENE, 0, Vector3(40, 0, 40)) as SiegeEngine
	engine.order_attack_building(site)
	check(engine.attack_building == null, "Katapult nimmt den Kreis nicht als Ziel")
	# Control: a normal enemy building IS accepted, so the guard is not too wide.
	var hut: Building = w.building_manager.place(HUT_SCENE, w.tribe1,
		Vector2i(60, 60), 0, true)
	engine.order_attack_building(hut)
	check(engine.attack_building == hut, "eine normale Huette bleibt ein gueltiges Ziel")
	_free_world(w)


func test_catapult_auto_scan_skips_the_reincarnation_site() -> void:
	var w: Dictionary = _make_world()
	# The circle is the NEAREST enemy building — exactly the reported situation.
	var site: Building = w.building_manager.place(SITE_SCENE_10G, w.tribe1,
		Vector2i(42, 42), 0, true)
	var hut: Building = w.building_manager.place(HUT_SCENE, w.tribe1,
		Vector2i(56, 56), 0, true)
	var engine: SiegeEngine = w.unit_manager.spawn_unit(
		SIEGE_SCENE, 0, Vector3(40, 0, 40)) as SiegeEngine
	var found = engine._scan_enemy_building(60.0)
	check(found != site, "die Auto-Zielsuche waehlt den Kreis nicht")
	check(found == hut, "sie waehlt stattdessen das naechste ANGREIFBARE Gebaeude")
	_free_world(w)


func test_fire_ram_refuses_an_order_on_the_reincarnation_site() -> void:
	var w: Dictionary = _make_world()
	var site: Building = w.building_manager.place(SITE_SCENE_10G, w.tribe1,
		Vector2i(50, 50), 0, true)
	var ram = w.unit_manager.spawn_unit(FIRE_RAM_SCENE, 0, Vector3(40, 0, 40))
	ram.order_attack_building(site)
	check(ram.attack_building == null, "Feuerramme nimmt den Kreis nicht als Ziel")
	_free_world(w)


func test_airship_refuses_an_order_on_the_reincarnation_site() -> void:
	var w: Dictionary = _make_world()
	var site: Building = w.building_manager.place(SITE_SCENE_10G, w.tribe1,
		Vector2i(50, 50), 0, true)
	var ship = w.unit_manager.spawn_unit(AIRSHIP_SCENE, 0, Vector3(40, 0, 40))
	var fw: Unit = w.unit_manager.spawn_unit(
		preload("res://scenes/units/firewarrior.tscn"), 0, Vector3(40.5, 0, 40.5))
	ship.add_crew(fw)
	ship.order_attack_building(site)
	check(ship.attack_building == null, "Zeppelin-Feuerkrieger beschiessen den Kreis nicht")
	_free_world(w)


func test_vehicle_drops_an_unattackable_building_target() -> void:
	var w: Dictionary = _make_world()
	var site: Building = w.building_manager.place(SITE_SCENE_10G, w.tribe1,
		Vector2i(50, 50), 0, true)
	var engine: SiegeEngine = w.unit_manager.spawn_unit(
		SIEGE_SCENE, 0, Vector3(46, 0, 46)) as SiegeEngine
	# Force the focus past order_attack_building's guard, as an older save state or
	# a future code path could: _building_target_valid must ALSO reject it, so the
	# engine cannot stay pinned on the circle for the rest of the match.
	engine._set_building_target(site, false)
	check(engine.attack_building == site, "Ziel kuenstlich gesetzt")
	check(not engine._building_target_valid(),
		"ein nicht angreifbares Ziel gilt nicht als gueltig")
	# Control: a normal enemy building stays valid.
	var hut: Building = w.building_manager.place(HUT_SCENE, w.tribe1,
		Vector2i(60, 60), 0, true)
	engine._set_building_target(hut, false)
	check(engine._building_target_valid(), "normales Feindgebaeude bleibt gueltig")
	_free_world(w)


# --- Uebernahme eines verlassenen Fahrzeugs (Nutzerreport 2026-08-05) ----------------
# "Ich konnte ein gegnerisches Katapult nicht besetzen, obwohl es keine gegnerische
# Besatzung mehr gab, erst nach einer ganzen Weile."
#
# Ursache war KEINE unsichtbare Besatzung: die Slots hielten noch nicht
# eingestiegene NACHBESETZER des Gegners. crew_count() zaehlt die mit, und
# TribeCommands.order_crew rechnete free = max_crew - crew_count() — bei sechs
# Reservierungen also 0 Einheiten. Erst VEHICLE_CREW_BOARD_TIMEOUT (45 s) raeumte
# sie ab. Gemessen: crew=5, boarded=0, aktiv=0, freie Slots 1 von 6.

func test_unboarded_reservations_do_not_block_a_takeover() -> void:
	var w: Dictionary = _make_world()
	var engine: SiegeEngine = w.unit_manager.spawn_unit(
		SIEGE_SCENE, 1, Vector3(60, 0, 60)) as SiegeEngine
	# Ein Feind an Bord, fuenf weitere von weit weg unterwegs.
	var aboard: Unit = w.unit_manager.spawn_unit(WARRIOR_SCENE, 1, Vector3(60.5, 0, 60.5))
	aboard.order_crew(engine)
	for i in range(60):
		w.unit_manager.tick_units(TICK)
		w.unit_manager.tick(TICK)
	check(engine.boarded_count() == 1, "einer ist an Bord (Testvoraussetzung)")
	for i in range(engine.max_crew - 1):
		var far: Unit = w.unit_manager.spawn_unit(WARRIOR_SCENE, 1,
			Vector3(20.0 + float(i), 0, 20.0))
		far.order_crew(engine)
	check(engine.crew_count() == engine.max_crew,
		"alle Slots belegt, die meisten nur reserviert (Testvoraussetzung)")
	# Die Besatzung stirbt: das Fahrzeug ist LEER, aber die Reservierungen bleiben.
	aboard.take_damage(aboard.max_health * 10)
	for i in range(10):
		w.unit_manager.tick_units(TICK)
		w.unit_manager.tick(TICK)
	check(engine.boarded_count() == 0, "niemand mehr an Bord")
	check(engine.crew_count() > 0, "aber die Reservierungen halten noch Slots")
	# Der Spieler uebernimmt — SOFORT, nicht erst nach dem Board-Timeout.
	var mine: Array[Unit] = []
	for i in range(3):
		mine.append(w.unit_manager.spawn_unit(WARRIOR_SCENE, 0,
			Vector3(58.0 + float(i), 0, 58.0)))
	check(engine.free_slots_for(mine[0]) >= 3,
		"freie Slots werden fuer einen Uebernehmer korrekt gezaehlt")
	w.commands.order_crew(mine, engine)
	var claimed: int = 0
	for u in mine:
		if u.siege_engine == engine:
			claimed += 1
	check(claimed == 3, "alle drei duerfen sofort aufsteigen (war: 1 von 3)")
	_free_world(w)


func test_a_served_vehicle_still_cannot_be_hijacked() -> void:
	# Gegenkontrolle: die Uebernahme-Sperre fuer BEMANNTE Fahrzeuge bleibt.
	var w: Dictionary = _make_world()
	var engine: SiegeEngine = w.unit_manager.spawn_unit(
		SIEGE_SCENE, 1, Vector3(60, 0, 60)) as SiegeEngine
	var aboard: Unit = w.unit_manager.spawn_unit(WARRIOR_SCENE, 1, Vector3(60.5, 0, 60.5))
	aboard.order_crew(engine)
	for i in range(60):
		w.unit_manager.tick_units(TICK)
		w.unit_manager.tick(TICK)
	check(engine.boarded_count() == 1, "bemannt (Testvoraussetzung)")
	var mine: Unit = w.unit_manager.spawn_unit(WARRIOR_SCENE, 0, Vector3(58, 0, 58))
	check(engine.free_slots_for(mine) == 0,
		"ein bediente Fahrzeug bietet einem Fremden keinen Slot")
	w.commands.order_crew([mine] as Array[Unit], engine)
	check(mine.siege_engine == null, "und nimmt ihn auch nicht auf")
	_free_world(w)


# --- Bugfix: unerreichbares Belagerungsziel ------------------------------------

## Nutzerreport: ein Vulkan hob ein Gebäude auf einen Berg; das Katapult erkannte
## es als Ziel, richtete sich ewig darauf aus und schoss nie. Ursache: es lief auf
## den ZIELPUNKT selbst zu — der liegt im Grundriss und auf dem Berg auf
## unbegehbarem Grund, der A* scheiterte also, und der Rückgabewert von _approach
## wurde verworfen.
##
## Der Schuss fliegt eine Parabel und kennt kein Gelände: das Gerät muss nur in
## die Reichweite kommen, nicht ans Gebäude. Es läuft daher bis knapp INNERHALB
## der Feuerreichweite und beschießt das Gebäude, obwohl es zu Fuß gar nicht
## dorthin könnte.
func test_catapult_bombards_a_building_it_cannot_walk_to() -> void:
	var w: Dictionary = _make_world()
	var siege: SiegeEngine = w.unit_manager.spawn_unit(
		SIEGE_SCENE, 0, w.nav.cell_to_world(Vector2i(20, 20))) as SiegeEngine
	for c in range(3):
		_board_crew(w, siege)
	var far: Vector2i = Vector2i(60, 20)
	var hut: Building = w.building_manager.place(HUT_SCENE, w.tribe1, far, 0, true)
	check(hut != null, "the enemy hut stands far away")
	var d: float = Vector2(hut.center_world().x - siege.position.x,
		hut.center_world().z - siege.position.z).length()
	check(d > SiegeEngine.FIRE_RANGE, "and beyond the fire range (%.1f m)" % d)
	# Wall the hut in completely: on foot it is unreachable, exactly like a
	# building a volcano lifted onto an unwalkable mountain.
	w.nav.fill_solid_region(Rect2i(far - Vector2i(2, 2),
		hut.footprint + Vector2i(4, 4)), true)

	siege.order_attack_building(hut)
	check(siege.attack_building == hut, "the siege order was accepted")
	var fired: bool = false
	for i in range(900):
		_tick_world(w)
		if not w.unit_manager.projectiles.is_empty():
			fired = true
			break
	check(fired, "the catapult closes into range and SHOOTS at it")
	check(siege.attack_building == hut, "and keeps the target")
	var after: float = Vector2(hut.center_world().x - siege.position.x,
		hut.center_world().z - siege.position.z).length()
	check(after <= SiegeEngine.FIRE_RANGE,
		"it really got inside the fire range (%.1f m)" % after)
	_free_world(w)


## Die Geometrie des Anmarschpunkts, rein geprüft: er liegt auf der Linie zum
## Ziel, `reach` Meter davor — und wer schon in Reichweite ist, bleibt stehen.
func test_stand_off_point_geometry() -> void:
	var target: Vector3 = Vector3(50, 5, 50)
	var from: Vector3 = Vector3(20, 5, 50)
	var p: Vector3 = Unit.stand_off_point(from, target, 10.0)
	check_near(Vector2(p.x - target.x, p.z - target.z).length(), 10.0,
		"the point sits exactly `reach` from the target")
	check(p.x > from.x and p.x < target.x, "and between the two")
	check_near(p.z, 50.0, "on the straight line")
	# Already in range: stay put (no pointless walking).
	var close: Vector3 = Vector3(45, 5, 50)
	check(Unit.stand_off_point(close, target, 10.0) == close,
		"a unit already in range does not move")
	# Degenerate: standing exactly on the target must not divide by zero.
	check(Unit.stand_off_point(target, target, 10.0) == target,
		"standing on the target is handled")


## Gegenprobe: ein ERREICHBARES Gebäude jenseits der Feuerreichweite wird
## weiterhin angefahren und beschossen — der Fix darf den Normalfall nicht
## kaputtmachen.
func test_catapult_still_closes_in_on_a_reachable_building() -> void:
	var w: Dictionary = _make_world()
	var siege: SiegeEngine = w.unit_manager.spawn_unit(
		SIEGE_SCENE, 0, w.nav.cell_to_world(Vector2i(20, 20))) as SiegeEngine
	for c in range(3):
		_board_crew(w, siege)
	var hut: Building = w.building_manager.place(HUT_SCENE, w.tribe1, Vector2i(45, 20), 0, true)
	check(hut != null, "the enemy hut stands in the open")
	siege.order_attack_building(hut)
	var start: float = Vector2(siege.position.x, siege.position.z).distance_to(
		Vector2(hut.center_world().x, hut.center_world().z))
	check(start > SiegeEngine.FIRE_RANGE, "it starts outside the fire range")
	var fired: bool = false
	for i in range(900):
		_tick_world(w)
		if not w.unit_manager.projectiles.is_empty():
			fired = true
			break
	check(siege.attack_building == hut, "the order is kept")
	check(fired, "and the catapult closes in and shoots")
	_free_world(w)


# --- Bewegungsfreiheit grosser Koerper (Nutzervorgabe 2026-11-17) ---------------------

## Ist der Zielort von anderen Fahrzeugen belegt, haelt das Katapult nah davor an,
## statt sie wegzuschieben.
func test_a_catapult_stops_short_of_a_goal_other_vehicles_hold() -> void:
	var w: Dictionary = _make_world()
	var goal: Vector3 = w.nav.cell_to_world(Vector2i(76, 60))
	var holders: Array[SiegeEngine] = []
	for dz in [-1.7, 1.7]:
		var h: SiegeEngine = w.unit_manager.spawn_unit(
			SIEGE_SCENE, 0, goal + Vector3(0.0, 0.0, dz)) as SiegeEngine
		_board_crew(w, h)
		holders.append(h)
	var mover: SiegeEngine = w.unit_manager.spawn_unit(
		SIEGE_SCENE, 0, w.nav.cell_to_world(Vector2i(56, 60))) as SiegeEngine
	_board_crew(w, mover)
	for i in range(10):
		_tick_world(w)
	var starts: Array[Vector3] = [holders[0].position, holders[1].position]
	mover.order_move(goal)
	var ticks: int = 0
	while mover.state == Unit.State.MOVE and ticks < 400:
		_tick_world(w)
		ticks += 1
	check(mover.state == Unit.State.IDLE, "the march ends although the goal is taken (%d ticks)" % ticks)
	var d: float = Vector2(mover.position.x - goal.x, mover.position.z - goal.z).length()
	var sep: float = mover.vehicle_separation
	check(d <= sep * (1.0 + Balance.VEHICLE_BLOCKED_ARRIVE_SHARE) + 0.3,
		"it stops close to the spot (%.2f m)" % d)
	var pushed: float = 0.0
	for k in range(2):
		pushed = maxf(pushed, Vector2(holders[k].position.x - starts[k].x,
			holders[k].position.z - starts[k].z).length())
	check(pushed < 0.3, "the vehicles on the spot are not shoved away (%.2f m)" % pushed)
	_free_world(w)


## Ein untaetiges, bemanntes Katapult, das einem fahrenden im Weg steht, faehrt
## quer zur Seite, statt vor ihm hergeschoben zu werden.
func test_an_idle_catapult_steps_aside_for_a_driving_one() -> void:
	var w: Dictionary = _make_world()
	var idle: SiegeEngine = w.unit_manager.spawn_unit(
		SIEGE_SCENE, 0, w.nav.cell_to_world(Vector2i(66, 60))) as SiegeEngine
	_board_crew(w, idle)
	var mover: SiegeEngine = w.unit_manager.spawn_unit(
		SIEGE_SCENE, 0, w.nav.cell_to_world(Vector2i(54, 60))) as SiegeEngine
	_board_crew(w, mover)
	for i in range(10):
		_tick_world(w)
	var start: Vector3 = idle.position
	var goal: Vector3 = w.nav.cell_to_world(Vector2i(78, 60))
	mover.order_move(goal)
	var ticks: int = 0
	while mover.state == Unit.State.MOVE and ticks < 600:
		_tick_world(w)
		ticks += 1
	var off: float = Vector2(mover.position.x - goal.x, mover.position.z - goal.z).length()
	check(off < 1.0, "the driving catapult gets to its goal (%.2f m off, %d ticks)" % [off, ticks])
	var side: float = absf(idle.position.z - start.z)
	var along: float = absf(idle.position.x - start.x)
	check(side > 1.0 and side > along * 2.0,
		"the idle one moved aside (%.2f m across, %.2f m along the course)" % [side, along])
	_free_world(w)


## Ein unbemanntes Fahrzeug kann nicht ausweichen (niemand faehrt es) — es bleibt
## ein Hindernis, um das herum geplant wird.
func test_an_unmanned_vehicle_does_not_step_aside() -> void:
	var w: Dictionary = _make_world()
	var idle: SiegeEngine = w.unit_manager.spawn_unit(
		SIEGE_SCENE, 0, w.nav.cell_to_world(Vector2i(66, 60))) as SiegeEngine
	var mover: SiegeEngine = w.unit_manager.spawn_unit(
		SIEGE_SCENE, 0, w.nav.cell_to_world(Vector2i(60, 60))) as SiegeEngine
	_board_crew(w, mover)
	mover.position = idle.position - Vector3(4.0, 0.0, 0.0)
	mover._clear_path()
	mover._path = PackedVector3Array([idle.position + Vector3(10.0, 0.0, 0.0)])
	mover._path_index = 0
	mover._set_state(Unit.State.MOVE)
	var start: Vector3 = idle.position
	idle._tick_yield(TICK)
	check(idle.position.is_equal_approx(start), "nobody aboard: it stays where it is")
	_free_world(w)


## Auch Luftschiffe weichen einander aus (nur untereinander — sie fliegen ueber die
## Bodenfahrzeuge hinweg).
func test_an_idle_airship_steps_aside_for_a_flying_one() -> void:
	var w: Dictionary = _make_world()
	var idle: CrewedVehicle = w.unit_manager.spawn_unit(
		AIRSHIP_SCENE, 0, w.nav.cell_to_world(Vector2i(66, 60))) as CrewedVehicle
	_board_crew(w, idle)
	var mover: CrewedVehicle = w.unit_manager.spawn_unit(
		AIRSHIP_SCENE, 0, w.nav.cell_to_world(Vector2i(54, 60))) as CrewedVehicle
	_board_crew(w, mover)
	for i in range(10):
		_tick_world(w)
	check(idle.boarded_count() > 0 and mover.boarded_count() > 0, "both ships are manned")
	var start: Vector3 = idle.position
	var goal: Vector3 = w.nav.cell_to_world(Vector2i(78, 60))
	mover.order_move(goal)
	var ticks: int = 0
	while mover.state == Unit.State.MOVE and ticks < 600:
		_tick_world(w)
		ticks += 1
	var side: float = absf(idle.position.z - start.z)
	var along: float = absf(idle.position.x - start.x)
	check(side > 0.5 and side > along,
		"the idle ship moved aside (%.2f m across, %.2f m along the course)" % [side, along])
	_free_world(w)


## The throwing arm of the model: cocked before and after, at the stop bar when
## the snap ends, and back down before even the fastest crew can fire again —
## otherwise the next shot would leave a half-wound arm.
func test_throwing_arm_is_cocked_again_before_the_fastest_reload() -> void:
	check_near(SiegeEngine.arm_snap(0.0), 0.0, "cocked at the moment of the shot")
	check_near(SiegeEngine.arm_snap(SiegeEngine.ARM_SNAP_TIME), 1.0, "at the stop bar after the snap")
	check_near(SiegeEngine.arm_snap(SiegeEngine.ARM_ANIM_TIME), 0.0, "cocked again at the end")
	var last: float = 0.0
	var t: float = 0.0
	while t < SiegeEngine.ARM_SNAP_TIME:
		check(SiegeEngine.arm_snap(t) >= last, "the arm only rises during the snap (%.2f s)" % t)
		last = SiegeEngine.arm_snap(t)
		t += 0.01
	t = SiegeEngine.ARM_SNAP_TIME
	while t < SiegeEngine.ARM_SNAP_TIME + SiegeEngine.ARM_HOLD_TIME:
		check(SiegeEngine.arm_snap(t) > 0.85 and SiegeEngine.arm_snap(t) <= 1.0,
			"it stays at the bar while it rebounds (%.2f s)" % t)
		t += 0.01
	var fastest: float = SiegeEngine.COOLDOWN_FULL_CREW / (1.0
		+ Balance.TECHNICIAN_SIEGE_FIRERATE_BASE
		+ Balance.TECHNICIAN_SIEGE_FIRERATE_PER_EXTRA * float(SiegeEngine.MAX_CREW - 1))
	check(SiegeEngine.ARM_ANIM_TIME < fastest,
		"the whole swing (%.2f s) fits into the fastest reload (%.2f s)" % [SiegeEngine.ARM_ANIM_TIME, fastest])


## User spec 2026-12-06: the catapult's frame turns at a real rate (like the fire ram) and only
## fires once it points at the aim — a target straight behind costs about 1.5 s of turning.
func test_catapult_turns_at_limited_rate_before_firing() -> void:
	var w: Dictionary = _make_world()
	var engine: SiegeEngine = w.unit_manager.spawn_unit(
		SIEGE_SCENE, 0, w.nav.cell_to_world(Vector2i(60, 60))) as SiegeEngine
	_board_crew(w, engine)
	_board_crew(w, engine)
	engine.facing = Vector3(1, 0, 0)
	engine._heading = Vector3(1, 0, 0)
	var foe: Brave = w.unit_manager.spawn_unit(
		BRAVE_SCENE, 1, engine.position + Vector3(-10.0, 0.0, 0.0)) as Brave
	engine.order_attack(foe)
	engine._fire_cooldown = 0.0
	var shots: Callable = func(): return w.unit_manager.projectiles.filter(
		func(p): return p is SiegeShot)
	var max_step: float = 0.0
	var ticks: int = 0
	var fired_at: int = -1
	var aimed_when_fired: bool = false
	while ticks < 60:
		var before: Vector3 = engine._model_heading()
		_tick_world(w)
		ticks += 1
		var after: Vector3 = engine._model_heading()
		max_step = maxf(max_step, absf(before.signed_angle_to(after, Vector3.UP)))
		if fired_at < 0 and not shots.call().is_empty():
			fired_at = ticks
			aimed_when_fired = engine._aimed_at(foe.position)
	check(max_step <= SiegeEngine.TURN_RATE * TICK + 0.001,
		"the frame turns at most %.2f rad per tick (%.3f)" % [SiegeEngine.TURN_RATE * TICK, max_step])
	var turn_time: float = (PI - SiegeEngine.AIM_TOLERANCE) / SiegeEngine.TURN_RATE
	check(fired_at > 0, "it fires once it has turned round")
	check(float(fired_at) * TICK >= turn_time - TICK,
		"no shot before the turn is done (%.1f s, turning takes %.2f s)" % [float(fired_at) * TICK, turn_time])
	check(aimed_when_fired, "the frame points at the target when it fires")
	_free_world(w)


## User spec 2026-12-06: the stone is aimed where the target will be when it lands.
func test_catapult_lead_point_solves_the_flight_time() -> void:
	var from: Vector3 = Vector3.ZERO
	var target: Vector3 = Vector3(10.0, 0.0, 0.0)
	var vel: Vector3 = Vector3(0.0, 0.0, 4.0)
	var p: Vector3 = SiegeEngine.lead_point(from, target, vel)
	var t: float = sqrt(100.0 / (SiegeShot.SPEED * SiegeShot.SPEED - 16.0))
	check_near(p.x, 10.0, "the lead stays on the target's line across")
	check_near(p.z, 4.0 * t, "and runs ahead by speed x flight time (%.2f m)" % (4.0 * t))
	check_near(SiegeShot.flight_time(Vector2(p.x, p.z).length()), t,
		"the stone needs exactly that long to the lead point")
	var still: Vector3 = SiegeEngine.lead_point(from, target, Vector3.ZERO)
	check(still.is_equal_approx(target), "a standing target is aimed at directly")


## A brave walking across the field 10 m in front is hit: without the lead the stone would land
## about 4 m behind it (4 m/s x ~1 s flight), outside the 3-m shock radius.
func test_catapult_hits_a_target_walking_across() -> void:
	var w: Dictionary = _make_world()
	var engine: SiegeEngine = w.unit_manager.spawn_unit(
		SIEGE_SCENE, 0, w.nav.cell_to_world(Vector2i(60, 60))) as SiegeEngine
	_board_crew(w, engine)
	_board_crew(w, engine)
	var foe: Brave = w.unit_manager.spawn_unit(
		BRAVE_SCENE, 1, engine.position + Vector3(10.0, 0.0, -8.0)) as Brave
	foe.order_move(engine.position + Vector3(10.0, 0.0, 40.0))
	engine.order_attack(foe)
	engine._fire_cooldown = 0.0
	var shot: SiegeShot = null
	var ticks: int = 0
	while shot == null and ticks < 100:
		_tick_world(w)
		ticks += 1
		for p in w.unit_manager.projectiles:
			if p is SiegeShot:
				shot = p
	check(shot != null, "the catapult fires at the walking brave")
	if shot != null:
		check(shot.target_pos.z > foe.position.z + 1.5,
			"it aims ahead of the brave (aim z %.1f, brave z %.1f)" % [shot.target_pos.z, foe.position.z])
		while not shot.done and ticks < 200:
			_tick_world(w)
			ticks += 1
		check(foe.health < foe.max_health or foe.state == Unit.State.DEAD,
			"the stone lands on the brave (health %d)" % foe.health)
	_free_world(w)


## User spec 2026-12-06: aggro radius 22 m.
func test_catapult_aggro_radius() -> void:
	check_near(SiegeEngine.SIEGE_AGGRO, 22.0, "the catapult scans 22 m around itself")


## Bug 2026-12-10 (user report: cap raised, no further catapult until one died):
## the previous catapult still parked on the dispatch point made the fresh one's
## move end at once (blocked goal), so it stayed on the pad and exit_blocked()
## held production for good. The fresh vehicle now heads for a free spot.
func test_workshop_dispatch_avoids_an_occupied_spot() -> void:
	var w: Dictionary = _make_world()
	var ws: Workshop = _place_workshop(w)
	w.wood_pile_manager.deposit(ws.delivery_point(), 20)
	for i in range(Workshop.WORKER_SLOTS):
		_house_worker(w, ws)
	# A crewed catapult already parked exactly on the dispatch point.
	var parked: SiegeEngine = w.unit_manager.spawn_unit(
		SIEGE_SCENE, 0, ws._dispatch_point()) as SiegeEngine
	_board_crew(w, parked)
	_board_crew(w, parked)
	# Idle braves at the entrance for the fresh catapult's auto-crew.
	for i in range(Workshop.AUTO_CREW):
		w.unit_manager.spawn_unit(BRAVE_SCENE, 0,
			ws.entrance_world() + Vector3(2.0 + float(i), 0.0, 2.0))
	var produced: bool = false
	var ticks: int = 0
	while ticks < MAX_TICKS:
		_tick_world(w)
		ticks += 1
		if _siege_units(w).size() >= 2:
			produced = true
		if produced and not ws.exit_blocked():
			break
	check(produced, "the workshop finished a second catapult")
	check(not ws.exit_blocked(), "the fresh catapult left the pad despite the parked one")
	check(ws.can_start_production(), "production may go on")
	_free_world(w)


## Bugfix 2026-12-10 (user report: no deck spell near the enemy plateaus): an
## airship whose deck crew closes in on an enemy by itself (auto approach) stops for
## a deck cast instead of refusing it; a player route keeps flying.
func test_airship_halts_its_auto_approach_for_a_deck_cast() -> void:
	var w: Dictionary = _make_world()
	var ship: Airship = w.unit_manager.spawn_unit(AIRSHIP_SCENE, 0, Vector3(40, 0, 40)) as Airship
	ship._plan_path_to(Vector3(60, 0, 40))
	ship._auto_approach = true
	ship._set_state(Unit.State.MOVE)
	check(ship.halt_for_deck_cast() and ship.state == Unit.State.IDLE,
		"an auto approach stops for the cast")
	ship._start_path_to(Vector3(60, 0, 40))
	check(ship.state == Unit.State.MOVE and not ship.halt_for_deck_cast(),
		"a player route is not stopped")
	_free_world(w)
