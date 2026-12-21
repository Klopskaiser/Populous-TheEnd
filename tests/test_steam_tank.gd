extends TestBase

## Dampfpanzer und Dampfmaschinenhalle (Paket 3, user spec 2026-12-20 night):
## technicians only, four of them to drive and fire, housed inside (out of the world),
## hit points with three destruction stages, half damage from firewarriors and bolts,
## one stage per catapult stone, lethal ejection on destruction, trampling, firing
## while driving; the factory's costs and production times.

const TICK: float = 0.05

const BRAVE_SCENE: PackedScene = preload("res://scenes/units/brave.tscn")
const FIREWARRIOR_SCENE: PackedScene = preload("res://scenes/units/firewarrior.tscn")
const TECHNICIAN_SCENE: PackedScene = preload("res://scenes/units/technician.tscn")
const SIEGE_SCENE: PackedScene = preload("res://scenes/units/siege_engine.tscn")
const CROSSBOW_TANK: PackedScene = preload("res://scenes/units/steam_tank_crossbow.tscn")
const CANNON_TANK: PackedScene = preload("res://scenes/units/steam_tank_cannon.tscn")
const AIRSHIP_SCENE: PackedScene = preload("res://scenes/units/airship.tscn")


func _make_world() -> Dictionary:
	var td: TerrainData = TerrainData.new()
	for i in range(td.heights.size()):
		td.heights[i] = 5.0
	var nav: NavGrid = NavGrid.new(td)
	var tribe: Tribe = Tribe.new(0)
	var enemy: Tribe = Tribe.new(1)
	tribe.auto_recrew_vehicles = false
	enemy.auto_recrew_vehicles = false
	var tm: TreeManager = TreeManager.new()
	tm.setup(td, nav)
	var wpm: WoodPileManager = WoodPileManager.new()
	wpm.setup(td)
	var um: UnitManager = UnitManager.new()
	um.setup(td, nav, [tribe, enemy] as Array[Tribe], tm, wpm)
	var bm: BuildingManager = BuildingManager.new()
	bm.setup(td, nav, um, wpm)
	um.building_manager = bm
	var tc: TribeCommands = TribeCommands.new()
	tc.setup(nav, bm, um, tm)
	return {"td": td, "nav": nav, "tribe": tribe, "enemy": enemy,
		"unit_manager": um, "building_manager": bm, "tree_manager": tm,
		"wood_pile_manager": wpm, "commands": tc}


func _free_world(w: Dictionary) -> void:
	w.commands.free()
	w.tree_manager.free()
	w.wood_pile_manager.free()
	w.building_manager.free()
	w.unit_manager.free()


func _tick_world(w: Dictionary, ticks: int = 1) -> void:
	for t in range(ticks):
		w.building_manager.tick(TICK)
		w.unit_manager.tick_units(TICK)   # the game's loop (SoA holds, scan cache)
		w.unit_manager.tick(TICK)


func _spawn(w: Dictionary, scene: PackedScene, at: Vector3, tribe_id: int = 0) -> Unit:
	return w.unit_manager.spawn_unit(scene, tribe_id, at)


func _tank(w: Dictionary, scene: PackedScene = CROSSBOW_TANK, tribe_id: int = 0) -> SteamTank:
	return _spawn(w, scene, w.nav.cell_to_world(Vector2i(60, 60)), tribe_id) as SteamTank


## Boards `count` technicians and ticks until all of them are inside.
func _man(w: Dictionary, tank: SteamTank, count: int = 4) -> Array[Unit]:
	var techs: Array[Unit] = []
	var want: int = tank.boarded_count() + count
	for i in range(count):
		var a: float = float(i) * 0.5
		var t: Unit = _spawn(w, TECHNICIAN_SCENE,
			tank.position + Vector3(cos(a) * 3.0, 0.0, sin(a) * 3.0), tank.tribe_id)
		t.order_crew(tank)
		techs.append(t)
	var ticks: int = 0
	while tank.boarded_count() < want and ticks < 2000:
		_tick_world(w)
		ticks += 1
	return techs


func test_only_technicians_board_and_live_inside() -> void:
	var w: Dictionary = _make_world()
	var tank: SteamTank = _tank(w)
	var brave: Unit = _spawn(w, BRAVE_SCENE, tank.position + Vector3(2, 0, 0))
	brave.order_crew(tank)
	check(brave.siege_engine == null and tank.crew.is_empty(), "a brave cannot board a tank")
	var techs: Array[Unit] = _man(w, tank)
	check(tank.boarded_count() == 4, "four technicians aboard (got %d)" % tank.boarded_count())
	for t in techs:
		check(not t.in_world and not (t in w.unit_manager.units),
			"a housed technician is out of the world")
		check(t.is_held_out_of_world(), "and the orphan sweep leaves it alone")
	var enemy_fw: Unit = _spawn(w, FIREWARRIOR_SCENE, tank.position + Vector3(4, 0, 0), 1)
	var seen: Array = w.unit_manager.get_enemy_candidates(enemy_fw.position, 8.0, 1, 50)
	check(tank in seen, "the tank itself is an enemy candidate")
	for t in techs:
		check(not (t in seen), "its crew is not")
	_free_world(w)


func test_needs_four_to_drive() -> void:
	var w: Dictionary = _make_world()
	var tank: SteamTank = _tank(w)
	_man(w, tank, 3)
	var start: Vector3 = tank.position
	tank.order_move(start + Vector3(20, 0, 0))
	_tick_world(w, 60)
	check(tank.position.distance_to(start) < 0.5, "three technicians do not move it")
	_man(w, tank, 1)
	tank.order_move(start + Vector3(20, 0, 0))
	_tick_world(w, 60)
	check(tank.position.distance_to(start) > 3.0,
		"with four it drives (%.1f m)" % tank.position.distance_to(start))
	_free_world(w)


func test_dismount_puts_the_crew_back() -> void:
	var w: Dictionary = _make_world()
	var tank: SteamTank = _tank(w)
	var techs: Array[Unit] = _man(w, tank)
	var n: int = w.commands.order_tank_dismount(w.tribe, tank)
	check(n == 4, "all four step out (got %d)" % n)
	check(tank.crew.is_empty(), "the tank is empty")
	for t in techs:
		check(t.in_world and t in w.unit_manager.units, "back in the world")
		check(t.position.distance_to(tank.position) < 4.0, "beside the hull")
	_free_world(w)


func test_damage_rules() -> void:
	var w: Dictionary = _make_world()
	var tank: SteamTank = _tank(w, CANNON_TANK)
	check(tank.max_health == Balance.STEAM_TANK_CANNON_HP and tank.health == tank.max_health,
		"cannon tank has %d HP" % Balance.STEAM_TANK_CANNON_HP)
	var brave: Unit = _spawn(w, BRAVE_SCENE, tank.position + Vector3(5, 0, 0), 1)
	tank.take_damage(20, brave)
	check(tank.health == tank.max_health - 20, "a brave's blow lands in full")
	var fw: Unit = _spawn(w, FIREWARRIOR_SCENE, tank.position + Vector3(6, 0, 0), 1)
	var before: int = tank.health
	tank.take_damage(20, fw)
	check(tank.health == before - 10, "a firewarrior does half (%d)" % (before - tank.health))
	var cat: Unit = _spawn(w, SIEGE_SCENE, tank.position + Vector3(12, 0, 0), 1)
	before = tank.health
	tank.take_damage(5, cat)
	var stage_hp: int = int(ceil(float(tank.max_health) / 3.0))
	check(before - tank.health == stage_hp, "a catapult stone costs a third (%d)" % (before - tank.health))
	tank.take_damage(5, cat)
	check(before - tank.health == stage_hp, "but only once per impact")
	check(tank.destruction_stage() >= 1 and tank.is_burning(), "it burns from stage 1")
	_free_world(w)


func test_destruction_kills_the_crew() -> void:
	var w: Dictionary = _make_world()
	var tank: SteamTank = _tank(w)
	var techs: Array[Unit] = _man(w, tank)
	var brave: Unit = _spawn(w, BRAVE_SCENE, tank.position + Vector3(5, 0, 0), 1)
	tank.take_damage(tank.max_health + 10, brave)
	check(tank.state == Unit.State.DEAD, "the tank is destroyed at 0 HP")
	for t in techs:
		check(t.state == Unit.State.DEAD, "the crew is hurled out dead")
		check(t.in_world, "into the world (a corpse, not lost)")
	_free_world(w)


func test_tramples_foot_units() -> void:
	var w: Dictionary = _make_world()
	var tank: SteamTank = _tank(w)
	var foe: Unit = _spawn(w, BRAVE_SCENE, tank.position + Vector3(0.3, 0, 0.2), 1)
	foe.max_health = 1000
	foe.health = 1000
	foe.push_immune = true
	_tick_world(w, 40)   # 2 s
	var lost: int = 1000 - foe.health
	check(lost >= 12 and lost <= 20, "about 8 per second under the hull (lost %d in 2 s)" % lost)
	_free_world(w)


func test_fires_while_driving() -> void:
	var w: Dictionary = _make_world()
	var tank: SteamTank = _tank(w)
	_man(w, tank)
	var foe: Unit = _spawn(w, BRAVE_SCENE, tank.position + Vector3(8, 0, 6), 1)
	foe.max_health = 100000
	foe.health = 100000
	foe.push_immune = true
	var start: Vector3 = tank.position
	tank.order_move(start + Vector3(16, 0, 0))
	_tick_world(w, 30)
	check(tank.position.distance_to(start) > 1.5, "it keeps driving")
	check(tank.ammo < tank.magazine, "and shoots on the way (ammo %d/%d)" % [tank.ammo, tank.magazine])
	_free_world(w)


## Attack-move (the AI's march and key F): the tank does not stop for what it sees,
## it keeps driving and the gun takes the enemies it passes (user spec 2026-12-20).
func test_attack_move_keeps_driving_and_firing() -> void:
	var w: Dictionary = _make_world()
	var tank: SteamTank = _tank(w)
	_man(w, tank)
	var foe: Unit = _spawn(w, BRAVE_SCENE, tank.position + Vector3(8, 0, 6), 1)
	foe.max_health = 100000
	foe.health = 100000
	foe.push_immune = true
	var start: Vector3 = tank.position
	tank.order_move(start + Vector3(16, 0, 0), false, true)
	_tick_world(w, 60)
	check(tank.position.distance_to(start) > 4.0,
		"it keeps driving (%.1f m)" % tank.position.distance_to(start))
	check(tank.attack_target == null, "it did not switch to an attack on the foe")
	check(tank.ammo < tank.magazine, "and shoots on the way (ammo %d/%d)" % [tank.ammo, tank.magazine])
	_free_world(w)


## Closing in on a far attack target, the gun takes the enemies it passes.
func test_fires_at_passing_foes_while_closing_in() -> void:
	var w: Dictionary = _make_world()
	var tank: SteamTank = _tank(w)
	_man(w, tank)
	var far_foe: Unit = _spawn(w, BRAVE_SCENE, tank.position + Vector3(30, 0, 0), 1)
	var near_foe: Unit = _spawn(w, BRAVE_SCENE, tank.position + Vector3(6, 0, 7), 1)
	for f in [far_foe, near_foe]:
		f.max_health = 100000
		f.health = 100000
		f.push_immune = true
	var start: Vector3 = tank.position
	tank.order_attack(far_foe)
	_tick_world(w, 40)
	check(tank.attack_target == far_foe, "the ordered target stays")
	check(tank.position.distance_to(start) > 1.5, "it closes in")
	check(tank.reach_dist_to(far_foe) > tank.fire_range(), "the target is still out of range")
	check(tank.ammo < tank.magazine,
		"yet it fires at the foe it passes (ammo %d/%d)" % [tank.ammo, tank.magazine])
	_free_world(w)


## The cannon tank shoots at airships like the catapult (user spec 2026-12-20): the scan
## and an order on a deck passenger both take the hull, the ball bursts in the air and
## two hits bring the ship down. The Bolzenwerfer tank still leaves airships alone.
func test_cannon_shoots_down_airships() -> void:
	var w: Dictionary = _make_world()
	var at: Vector3 = w.nav.cell_to_world(Vector2i(60, 60))
	var ship: Airship = w.unit_manager.spawn_unit(AIRSHIP_SCENE, 1, at + Vector3(9, 0, 0)) as Airship
	for i in range(80):
		_tick_world(w)   # climbs to cruise height
	var passenger: Unit = _spawn(w, BRAVE_SCENE, Vector3(ship.position.x + 1.0, 0.0, ship.position.z), 1)
	passenger.order_crew(ship)
	var ticks: int = 0
	while not passenger.siege_boarded and ticks < 2000:
		_tick_world(w)
		ticks += 1
	check(passenger.rides_airborne(), "a passenger rides on deck (a manned ship is a target)")
	var bolts: SteamTank = _spawn(w, CROSSBOW_TANK, at + Vector3(0, 0, 8), 0) as SteamTank
	check(not bolts.hits_airships, "the Bolzenwerfer tank does not shoot at airships")
	check(bolts._nearest_enemy_unit(40.0) != ship, "its scan ignores the hull")
	bolts.order_attack(passenger)
	check(bolts.attack_target == null, "an order on a deck passenger is refused")
	var tank: SteamTank = _spawn(w, CANNON_TANK, at, 0) as SteamTank
	check(tank.hits_airships, "the cannon tank shoots at airships")
	check(tank._nearest_enemy_unit(40.0) == ship, "its scan picks the hull, not the passenger")
	tank.order_attack(passenger)
	check(tank.attack_target == ship, "an order on a deck passenger targets the hull")
	_man(w, tank)
	tank.order_attack(ship)
	var air_shots: int = 0
	ticks = 0
	while ship.state != Unit.State.DEAD and ticks < 2400:
		_tick_world(w)
		ticks += 1
		for p in w.unit_manager.projectiles:
			if p is SiegeShot and (p as SiegeShot).air_shot:
				air_shots = maxi(air_shots, 1)
	check(air_shots == 1, "the cannon fires air shots at the hull")
	check(ship.state == Unit.State.DEAD, "and brings the airship down (%d ticks)" % ticks)
	_free_world(w)


## Smoke (user spec 2026-12-20): none without the full crew; manned at least as strong
## as the stationary Bolzenwerfer firing; driving or firing black and stronger.
func test_smoke_follows_crew_and_action() -> void:
	var w: Dictionary = _make_world()
	var tank: SteamTank = _tank(w)
	if tank._parts == null:   # the bare test world shows no models: attach it here
		var model: Node3D = AssetLibrary.instantiate_model(tank.model_path)
		if model == null:
			_free_world(w)
			return   # no model file: the placeholder has no chimneys
		tank.add_child(model)
		tank._model = model
		tank._parts = SteamTankParts.new()
		tank._parts.setup(model, tank._pulley_share(), tank._belt_uv_per_turn(),
			tank._conrod_length())
	var parts: SteamTankParts = tank._parts
	check(parts.chimneys.size() >= 1, "the model has chimneys")
	var flak_rate: float = CrossbowFlak.ENGINE_FIRE / CrossbowFlak.PUFF_ANGLE
	check(SteamTankParts.SMOKE_CALM_RATE >= flak_rate
		and SteamTankParts.SMOKE_CALM_SIZE.y >= 0.55,
		"calm smoke at least like the firing Bolzenwerfer (%.1f/s)" % flak_rate)
	check(SteamTankParts.SMOKE_HOT_RATE > SteamTankParts.SMOKE_CALM_RATE
		and SteamTankParts.SMOKE_HOT_SIZE.y > SteamTankParts.SMOKE_CALM_SIZE.y
		and SteamTankParts.SMOKE_HOT_COLOR.v < 0.3, "hot smoke: stronger and black")
	for i in range(120):
		tank._tick_engine_look(1.0 / 60.0)
	check(parts.smoke_bursts == 0, "no smoke without the full crew")
	_man(w, tank)
	for i in range(120):
		tank._tick_engine_look(1.0 / 60.0)
	check(parts.smoke_bursts >= int(2.0 * flak_rate),
		"manned it smokes (%d bursts in 2 s)" % parts.smoke_bursts)
	check(tank._smoke_heat < 0.05 and parts.smoke_last_heat < 0.05, "standing it stays light")
	tank._since_shot = 0.0
	for i in range(30):
		tank._tick_engine_look(1.0 / 60.0)
	check(tank._smoke_heat > 0.9 and parts.smoke_last_heat > 0.5,
		"firing turns it black (%.2f)" % tank._smoke_heat)
	tank._since_shot = 100.0
	for i in range(30):
		tank.position.x += 0.05   # 3 m/s
		tank._tick_engine_look(1.0 / 60.0)
	check(tank._smoke_heat > 0.9, "so does driving (%.2f)" % tank._smoke_heat)
	_free_world(w)


## Loading the cannon (model since 2026-12-20 spät): the lowest ball drops through the
## breech hatch into the barrel after each shot, so the chute shows ammo - 1 balls.
func test_cannon_loads_through_the_breech_hatch() -> void:
	var w: Dictionary = _make_world()
	var tank: SteamTankCannon = _tank(w, CANNON_TANK) as SteamTankCannon
	var model: Node3D = AssetLibrary.instantiate_model(tank.model_path)
	if model == null:
		_free_world(w)
		return
	tank.add_child(model)
	tank._setup_weapon_parts(model)
	check(tank._hatch != null and tank._balls.size() == 3, "hatch and three balls in the model")
	if tank._hatch == null or tank._balls.size() < 3:
		_free_world(w)
		return
	tank.ammo = 3
	tank._since_shot = 100.0
	tank._pose_loading()
	check(_visible_balls(tank) == 2, "full: two in the chute, one in the barrel")
	check(is_equal_approx(tank._hatch.rotation.z, tank._hatch_rest_z), "the hatch is shut")
	tank.ammo = 2   # just fired
	tank._since_shot = 0.05
	tank._pose_loading()
	check(_visible_balls(tank) == 2, "right after the shot the barrel is empty, the chute still full")
	tank._since_shot = 0.33
	tank._pose_loading()
	check(tank._hatch.rotation.z - tank._hatch_rest_z > 1.0, "the hatch opens")
	check(tank._balls[0].position.y < tank._ball_rest[0].y - 0.01, "the lowest ball drops")
	tank._since_shot = 0.7
	tank._pose_loading()
	check(_visible_balls(tank) == 1, "loaded: one left in the chute")
	check(tank._hatch.rotation.z - tank._hatch_rest_z < 0.01, "the hatch shut again")
	tank._since_shot = 2.0
	tank._pose_loading()
	check(tank._balls[0].position.is_equal_approx(tank._ball_rest[0]),
		"the last one slid down onto the hatch")
	tank.ammo = 0   # last shot: reload
	tank._reload_left = tank.reload_time() * 0.99
	tank._pose_loading()
	check(_visible_balls(tank) == 0, "empty when the reload starts")
	tank._reload_left = tank.reload_time() * 0.35
	tank._pose_loading()
	check(_visible_balls(tank) == 3, "refilled chute before the first ball is loaded")
	tank._reload_left = 0.0
	tank.ammo = 3
	tank._since_shot = tank.reload_time()
	tank._pose_loading()
	check(_visible_balls(tank) == 2, "after the reload: one in the barrel, two in the chute")
	_free_world(w)


func _visible_balls(tank: SteamTankCannon) -> int:
	var n: int = 0
	for b in tank._balls:
		if b.visible:
			n += 1
	return n


func test_magazine_and_reload() -> void:
	var w: Dictionary = _make_world()
	var tank: SteamTank = _tank(w, CANNON_TANK)
	check(tank.magazine == 3 and tank.fire_range() == Balance.STEAM_TANK_CANNON_RANGE,
		"cannon: 3 balls, 15 m")
	var bolt: SteamTank = _tank(w, CROSSBOW_TANK)
	check(bolt.magazine == 25 and bolt.fire_range() == Balance.STEAM_TANK_CROSSBOW_RANGE,
		"crossbow: 25 bolts, 13 m")
	check_near(bolt.shot_interval(), 0.4, "150 shots per minute", 0.001)
	_free_world(w)


func test_factory_costs_and_times() -> void:
	# 4 and 5 boards until 2026-12-21 (user spec: 5 and 6).
	check(Workshop.wood_for_kind(&"steam_tank_crossbow") == 5, "crossbow tank: 5 boards")
	check(Workshop.wood_for_kind(&"steam_tank_cannon") == 6, "cannon tank: 6 boards")
	# Reference: the wharf, also technicians only (crossbow flak, 10 s per wood).
	var per_wood: float = Workshop.work_for_kind(&"flak") / float(Workshop.wood_for_kind(&"flak"))
	check_near(Workshop.work_for_kind(&"steam_tank_crossbow") / 5.0, per_wood * 0.5,
		"a board takes half the time of a wood", 0.01)
	var f: SteamFactory = SteamFactory.new()
	check(f.wood_cost == 15 and f.builds_with_boards(), "the factory costs 15 boards")
	check(f.worker_slots() == 3, "three workers (four until 2026-12-21)")
	var tech: Brave = TECHNICIAN_SCENE.instantiate() as Brave
	var brave: Brave = BRAVE_SCENE.instantiate() as Brave
	check(f.accepts_worker(tech) and not f.accepts_worker(brave), "technicians only")
	tech.free()
	brave.free()
	f.free()


## Destroyed mid-production: the boards of the tank in progress lie at the gate.
func test_destroyed_factory_returns_the_boards_in_progress() -> void:
	var w: Dictionary = _make_world()
	var factory: SteamFactory = w.building_manager.place(
		preload("res://scenes/buildings/steam_factory.tscn"), w.tribe, Vector2i(50, 50), 0,
		true) as SteamFactory
	factory.production_active = true
	factory.current_product = &"steam_tank_cannon"
	factory.destroy()
	check(w.wood_pile_manager.total_boards() == 6, "6 boards back on the ground (%d)" % \
		w.wood_pile_manager.total_boards())
	_free_world(w)


func test_tribe_switches_and_prerequisites() -> void:
	var t: Tribe = Tribe.new(0)
	check(t.produces(&"steam_tank_crossbow") and t.produces(&"steam_tank_cannon"),
		"both tanks are on by default")
	t.set_produces(&"steam_tank_cannon", false)
	check(not t.produces(&"steam_tank_cannon"), "the switch turns it off")
	check(t.vehicle_cap(&"steam_tank_crossbow") >= Balance.TRIBE_MAX_UNITS, "no tank limit")
	check(not t.building_unlocked(&"steam_factory"), "the factory needs a sawmill")
	check(not t.building_unlocked(&"animal_farm"), "the farm needs a forester")


func test_factory_builds_a_tank_from_boards() -> void:
	var w: Dictionary = _make_world()
	var factory: SteamFactory = w.building_manager.place(
		preload("res://scenes/buildings/steam_factory.tscn"), w.tribe, Vector2i(50, 50), 0,
		true) as SteamFactory
	w.tribe.set_produces(&"steam_tank_cannon", false)
	for i in range(4):
		var t: Brave = _spawn(w, TECHNICIAN_SCENE,
			factory.entrance_world() + Vector3(1.0 + i * 0.4, 0.0, 1.0)) as Brave
		t.order_workshop(factory)
	var brave: Brave = _spawn(w, BRAVE_SCENE, factory.entrance_world() + Vector3(-1, 0, 1)) as Brave
	brave.order_workshop(factory)
	check(factory.occupants.size() == 3 and not (brave in factory.occupants),
		"three technicians work there (the fourth finds no slot), no brave")
	w.wood_pile_manager.deposit(factory.delivery_point(), 5, true)
	var ticks: int = 0
	while w.tribe.owned_vehicle_count(&"steam_tank_crossbow") < 1 and ticks < 2000:
		_tick_world(w)
		ticks += 1
	check(w.tribe.owned_vehicle_count(&"steam_tank_crossbow") == 1,
		"5 boards became a crossbow tank (%.1f s)" % (float(ticks) * TICK))
	check(w.wood_pile_manager.total_boards() == 0, "the boards are used up")
	# 5 boards x 5 worker-seconds with 3 workers: about 8 s plus walking in.
	check(float(ticks) * TICK < 20.0, "a board is quick (%.1f s)" % (float(ticks) * TICK))
	check(not factory.exit_blocked(), "an unmanned tank does not block the gate")
	_free_world(w)


# --- 2026-12-21: no technician bonus, no self-hit, buildings on the way, driving ---------

## The technicians are the tank's crew, not a bonus: no speed surcharge, no resistances.
func test_technicians_give_the_tank_no_bonus() -> void:
	var w: Dictionary = _make_world()
	var tank: SteamTank = _tank(w)
	var techs: Array[Unit] = _man(w, tank)
	_tick_world(w, 5)
	check_near(tank.speed, Balance.STEAM_TANK_SPEED, "the speed stays 3 m/s with four technicians")
	check_near(tank.technician_speed_bonus(), 0.0, "no speed bonus")
	check(tank.crew_aura_for(techs[0]) == Vector2i.ZERO, "no resistances for the crew")
	_free_world(w)


## User report: the Bolzenpanzer shot itself dead without hitting anyone.
func test_crossbow_tank_never_hits_itself() -> void:
	var w: Dictionary = _make_world()
	var tank: SteamTank = _tank(w)
	_man(w, tank)
	var hp: int = tank.health
	for i in range(9):
		tank._turret_yaw = lerpf(-tank.turret_arc, tank.turret_arc, float(i) / 8.0)
		tank._fire_shot(tank._turret_pivot() + tank.turret_heading() * 10.0)
		for t in range(20):
			w.unit_manager.tick(TICK)
	check(tank.health == hp, "nine bolts in every turret direction leave the hull whole (%d/%d)"
		% [tank.health, hp])
	_free_world(w)


## User report: on a move order the cannon did not aim at the buildings it passed.
func test_tank_fires_at_buildings_on_the_way() -> void:
	var w: Dictionary = _make_world()
	var tank: SteamTank = _tank(w, CANNON_TANK)
	_man(w, tank)
	tank._heading = Vector3(1, 0, 0)
	tank.facing = Vector3(1, 0, 0)
	var cell: Vector2i = w.nav.world_to_cell(tank.position + Vector3(6.0, 0.0, 9.0))
	var hut: Building = w.building_manager.place(preload("res://scenes/buildings/hut.tscn"),
		w.enemy, cell, 0, true)
	check(hut != null, "an enemy hut beside the road")
	var start: Vector3 = tank.position
	tank.order_move(start + Vector3(20, 0, 0))
	var low: int = tank.ammo
	for i in range(80):
		_tick_world(w)
		low = mini(low, tank.ammo)   # (a pause refills the magazine)
	check(tank.attack_building == null and tank.attack_target == null, "the move order stays")
	check(low < tank.magazine, "the gun fired at the hut on the way (ammo down to %d/%d)"
		% [low, tank.magazine])
	_free_world(w)


## The hull steers the drive: turned across the way it first turns at 2.5 rad/s.
func test_turn_rate_limits_the_drive() -> void:
	var w: Dictionary = _make_world()
	var tank: SteamTank = _tank(w)
	_man(w, tank)
	tank._heading = Vector3(1, 0, 0)
	tank.facing = Vector3(1, 0, 0)
	var start: Vector3 = tank.position
	tank.order_move(start + Vector3(0, 0, 25))   # 90 degrees to the left/right
	_tick_world(w, 4)   # 0.2 s: at most 0.5 rad turned
	var turned: float = absf(SteamTank._signed_angle(Vector3(1, 0, 0), tank._model_heading()))
	check(turned <= Balance.STEAM_TANK_TURN_RATE * 0.2 + 0.06,
		"the hull turns at most 2.5 rad/s (%.2f rad in 0.2 s)" % turned)
	check(tank.position.distance_to(start) < 0.35,
		"across the way it hardly moves while turning (%.2f m)" % tank.position.distance_to(start))
	_tick_world(w, 120)
	check(tank.position.distance_to(start) > 10.0, "then it drives off")
	check(not tank.reversing, "a long way is driven forward")
	_free_world(w)


## A short way behind it backs up instead of turning round; a long one it turns for.
func test_backs_up_for_a_short_way_behind() -> void:
	var w: Dictionary = _make_world()
	var tank: SteamTank = _tank(w)
	_man(w, tank)
	tank._heading = Vector3(1, 0, 0)
	tank.facing = Vector3(1, 0, 0)
	var start: Vector3 = tank.position
	tank.order_move(start + Vector3(-6, 0, 0))
	var backed: bool = false
	for i in range(160):
		_tick_world(w)
		backed = backed or tank.reversing
	check(backed, "it drove backwards")
	check(tank.position.distance_to(start + Vector3(-6, 0, 0)) < 1.5, "and arrived")
	check(tank._model_heading().dot(Vector3(1, 0, 0)) > 0.9, "still facing the old way")
	_free_world(w)


## Backing off from a foe in front: it drives backwards so the gun stays on it.
func test_backs_off_with_the_gun_on_the_foe() -> void:
	var w: Dictionary = _make_world()
	var tank: SteamTank = _tank(w, CANNON_TANK)
	_man(w, tank)
	tank._heading = Vector3(1, 0, 0)
	tank.facing = Vector3(1, 0, 0)
	var foe: Unit = _spawn(w, BRAVE_SCENE, tank.position + Vector3(9, 0, 0), 1)
	foe.max_health = 100000
	foe.health = 100000
	foe.push_immune = true
	var start: Vector3 = tank.position
	tank.order_move(start + Vector3(-20, 0, 0))
	var backed: int = 0
	for i in range(80):
		_tick_world(w)
		if tank.reversing:
			backed += 1
	check(backed > 60, "it backed away from the foe (%d of 80 ticks)" % backed)
	check(tank.position.x < start.x - 2.0, "and moved off (%.1f m)" % (start.x - tank.position.x))
	check(tank.ammo < tank.magazine, "the gun kept firing at the foe")
	_free_world(w)


## The cannon bombards vehicles directly like the catapult (user report 2026-12-21: an
## attack on a catapult was turned onto its crew and the catapult was never shot at).
func test_cannon_shoots_vehicles_directly() -> void:
	var w: Dictionary = _make_world()
	var tank: SteamTank = _tank(w, CANNON_TANK)
	_man(w, tank)
	var cat: SiegeEngine = _spawn(w, SIEGE_SCENE, tank.position + Vector3(10, 0, 0), 1) as SiegeEngine
	for i in range(2):
		var b: Unit = _spawn(w, BRAVE_SCENE, cat.position + Vector3(-1, 0, float(i)), 1)
		b.max_health = 100000
		b.health = 100000
		b.order_crew(cat)
	var ticks: int = 0
	while cat.boarded_count() < 2 and ticks < 2000:
		_tick_world(w)
		ticks += 1
	check(cat.boarded_count() == 2, "an enemy catapult, manned")
	w.commands.order_attack([tank] as Array[Unit], cat)
	check(tank.attack_target == cat, "the cannon takes the catapult itself, not its crew")
	var at_cat: bool = false
	for i in range(200):
		_tick_world(w)
		for p in w.unit_manager.projectiles:
			if p is SiegeShot and p.shooter == tank \
					and Vector2(p.target_pos.x, p.target_pos.z).distance_to(
						Vector2(cat.position.x, cat.position.z)) < 2.0:
				at_cat = true
	check(at_cat, "and fires at it")
	# The Bolzenpanzer still goes for the crew (its bolts do nothing to the machine).
	var bolts: SteamTank = _spawn(w, CROSSBOW_TANK, tank.position + Vector3(0, 0, 6), 0) as SteamTank
	_man(w, bolts)
	w.commands.order_attack([bolts] as Array[Unit], cat)
	check(bolts.attack_target != cat, "the Bolzenpanzer is sent at the crew")
	_free_world(w)
