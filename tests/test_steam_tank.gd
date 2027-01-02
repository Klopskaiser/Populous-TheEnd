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


## Puts a test foe back on its spot (shots knock it back) — position and the move kernel's copy.
func _pin(u: Unit, at: Vector3) -> void:
	u.position = at
	u._sync_soa_pos()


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


## Attack-move (user spec 2026-12-21, until then it never stopped): the tank drives up to
## range - 1 m of the foe it meets, stands while the foe is in range, and when the foe
## leaves the range it lets it go and carries on along its route.
func test_attack_move_stops_in_range_and_moves_on() -> void:
	var w: Dictionary = _make_world()
	var tank: SteamTank = _tank(w)
	_man(w, tank)
	var foe: Unit = _spawn(w, BRAVE_SCENE, tank.position + Vector3(6, 0, 13), 1)
	foe.max_health = 100000
	foe.health = 100000
	foe.push_immune = true
	foe.set_walk_speed(0.0)   # also the move kernel's copy, or a held chase walks on
	# The bolts knock the foe back (push_immune covers only crowd pushes): pin it while the tank
	# engages, else it drifts out of range and the tank rightly lets it go.
	var pin: Vector3 = foe.position
	var start: Vector3 = tank.position
	var dest: Vector3 = start + Vector3(30, 0, 0)
	tank.order_move(dest, false, true)
	var engaged: bool = false
	for i in range(200):
		_tick_world(w)
		_pin(foe, pin)
		if tank.attack_target == foe and not tank._has_path() and tank.reach_dist_to(foe) <= tank.fire_range():
			engaged = true
			break
	check(engaged, "it stopped for the foe in range")
	var d: float = tank.reach_dist_to(foe)
	check(d <= tank.fire_range() - Balance.ATTACK_MOVE_RANGE_MARGIN + 0.3 and d > tank.fire_range() - 3.0,
		"it stands at range - 1 m (%.1f m, range %.1f)" % [d, tank.fire_range()])
	var held: Vector3 = tank.position
	for i in range(30):
		_tick_world(w)
		_pin(foe, pin)
	check(tank.position.distance_to(held) < 0.5, "and holds there while the foe is in range")
	check(tank.ammo < tank.magazine, "firing (ammo %d/%d)" % [tank.ammo, tank.magazine])
	# The foe leaves the range (still within the aggro radius): no chase, the route goes on.
	var away: Vector3 = Vector3(foe.position.x - tank.position.x, 0.0, foe.position.z - tank.position.z).normalized()
	foe.position = tank.position + away * (tank.fire_range() + 1.5)
	foe._snap_to_ground()
	_tick_world(w, 10)
	check(tank.attack_target != foe, "it let the foe go")
	_tick_world(w, 400)
	check(tank.position.x > held.x + 15.0,
		"and drove on along its route (%.1f m on)" % (tank.position.x - held.x))
	_free_world(w)


## A plain move does not stop for anyone: the gun takes the passing foes on the way.
func test_plain_move_keeps_driving_and_firing() -> void:
	var w: Dictionary = _make_world()
	var tank: SteamTank = _tank(w)
	_man(w, tank)
	var foe: Unit = _spawn(w, BRAVE_SCENE, tank.position + Vector3(8, 0, 6), 1)
	foe.max_health = 100000
	foe.health = 100000
	foe.push_immune = true
	var start: Vector3 = tank.position
	tank.order_move(start + Vector3(16, 0, 0))
	_tick_world(w, 60)
	check(tank.position.distance_to(start) > 4.0,
		"it keeps driving (%.1f m)" % tank.position.distance_to(start))
	check(tank.attack_target == null, "it did not switch to an attack on the foe")
	check(tank.ammo < tank.magazine, "and shoots on the way (ammo %d/%d)" % [tank.ammo, tank.magazine])
	_free_world(w)


## A target inside the cannon's minimum range: the tank backs off until it can fire
## (user report 2026-12-21: it drove up to close targets and stood there stuck).
func test_cannon_backs_off_from_a_too_close_target() -> void:
	var w: Dictionary = _make_world()
	var tank: SteamTank = _tank(w, CANNON_TANK)
	_man(w, tank)
	tank._heading = Vector3(1, 0, 0)
	tank.facing = Vector3(1, 0, 0)
	var foe: Unit = _spawn(w, BRAVE_SCENE, tank.position + Vector3(2.5, 0, 0), 1)
	foe.max_health = 100000
	foe.health = 100000
	foe.push_immune = true
	foe.set_walk_speed(0.0)   # also the move kernel's copy, or a held chase walks on
	var start_dist: float = tank._flat_dist(tank._turret_pivot(), foe.position)
	check(start_dist < tank.min_range, "the foe starts too close")
	var start: Vector3 = tank.position
	var pin: Vector3 = foe.position
	tank.order_attack(foe)
	var backed: bool = false
	for i in range(160):
		_tick_world(w)
		_pin(foe, pin)   # a foe that stays put (a brave would walk after the tank)
		backed = backed or tank.reversing
	check(backed, "it backed up (the gun stays on the foe)")
	# Exactly as far as the minimum range needs (it stops and fires there), not a fixed distance.
	check(start.x - tank.position.x >= tank.min_range - start_dist - 0.1,
		"away from the foe (%.2f m, %.2f m needed)" % [start.x - tank.position.x, tank.min_range - start_dist])
	check(tank._flat_dist(tank._turret_pivot(), foe.position) >= tank.min_range,
		"out of the minimum range (%.1f m)" % tank._flat_dist(tank._turret_pivot(), foe.position))
	check(tank.ammo < tank.magazine, "and then fired (ammo %d/%d)" % [tank.ammo, tank.magazine])
	_free_world(w)


func test_tanks_drive_over_an_existing_steep_ramp() -> void:
	for scene in [CROSSBOW_TANK, CANNON_TANK]:
		var w: Dictionary = _make_world()
		var tank: SteamTank = _tank(w, scene)
		_man(w, tank)
		# Each metre is passable, but the full hull spans more than 3.5 m vertically.
		for z in range(48, 74):
			for x in range(65, 88):
				w.td.set_vertex_height(x, z, 5.0 + 1.6 * mini(x - 65, 6))
		w.nav.update_region(Rect2i(64, 47, 25, 28))
		var goal: Vector3 = w.nav.cell_to_world(Vector2i(80, 60))
		check(tank._straight_clear(tank.position, goal), "the ramp is a legal straight route")
		tank.order_move(goal)
		_tick_world(w, 400)
		check(tank.state != Unit.State.DEAD and tank.health == tank.max_health
			and tank.boarded_count() == 4, "driving up a slope leaves hull and crew intact")
		check(tank.position.distance_to(goal) < 1.0, "the tank reaches the plateau")
		_free_world(w)


func test_tank_still_breaks_when_ground_rips_under_it() -> void:
	var w: Dictionary = _make_world()
	var tank: SteamTank = _tank(w)
	_man(w, tank)
	for z in range(56, 65):
		for x in range(61, 65):
			w.td.set_vertex_height(x, z, 11.0)
	_tick_world(w, 15)
	check(tank.state == Unit.State.DEAD, "a new terrain rupture still breaks the tank")
	_free_world(w)


## Straight routes like the golem's (user spec 2026-12-21): a slope the walk grid closes
## (step under 2 m per metre) is driven straight over, a building is driven round.
func test_drives_straight_over_slopes_but_round_buildings() -> void:
	var w: Dictionary = _make_world()
	var td: TerrainData = w.td
	var tank: SteamTank = _tank(w)
	_man(w, tank)
	var c: Vector2i = w.nav.world_to_cell(tank.position)
	# A ridge 1.8 m high, one cell wide, across the way: its flanks are no walking ground.
	for z in range(c.y - 25, c.y + 26):
		for x in [c.x + 8, c.x + 9]:
			td.heights[z * td.verts + x] = 6.8
	w.nav.update_region(Rect2i(c.x + 6, c.y - 26, 6, 53))
	check(not w.nav.is_cell_walkable(Vector2i(c.x + 7, c.y)), "the ridge flank is closed to walkers")
	var goal: Vector3 = w.nav.cell_to_world(Vector2i(c.x + 20, c.y))
	check(tank._plan_path_to(goal), "a route is found")
	check(tank._path.size() == 1, "straight over the ridge (%d waypoints)" % tank._path.size())
	# A building across the line: the route goes round it, every leg a straight line.
	w.nav.fill_solid_region(Rect2i(c.x + 13, c.y - 3, 3, 7), true)
	check(tank._plan_path_to(goal), "a route round the building is found")
	check(tank._path.size() >= 2, "it bends round the building (%d waypoints)" % tank._path.size())
	var from: Vector3 = tank.position
	var legs_clear: bool = true
	for p in tank._path:
		legs_clear = legs_clear and tank._straight_clear(from, p)
		from = p
	check(legs_clear, "every leg is a clear straight line")
	tank.order_move(goal)
	_tick_world(w, 400)
	check(tank.position.distance_to(goal) < 2.0,
		"and it gets there (%.1f m left)" % tank.position.distance_to(goal))
	var cell_now: Vector2i = w.nav.world_to_cell(tank.position)
	check(not w.nav.is_cell_hard_blocked(cell_now), "not inside the building")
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


## A passing foe the gun had picked dies and is freed before the next scan (debug battle
## 2026-12-21: script error in _opportunity_ok on the freed unit): the gun drops it and
## scans anew instead of failing.
func test_a_freed_passing_foe_is_dropped() -> void:
	var w: Dictionary = _make_world()
	var tank: SteamTank = _tank(w, CANNON_TANK)
	_man(w, tank)
	var gone: Node = BRAVE_SCENE.instantiate()
	tank._opportunity = gone
	gone.free()
	tank._opportunity_timer = 1.0
	tank._tick_gun(TICK)
	check(tank._opportunity_timer == SteamTank.OPPORTUNITY_SCAN,
		"the freed foe fails the check and the gun scans anew")
	check(tank._gun_target == null, "nothing left to shoot at")
	_free_world(w)


## Fire whose source is a spell node, not a unit (lava surge, user report 2026-12-21: script
## error assigning lava_surge.gd to last_attacker): the hull takes its stage, nothing breaks,
## and only units are remembered as the attacker.
func test_fire_from_a_spell_node_hits_the_hull() -> void:
	var w: Dictionary = _make_world()
	var tank: SteamTank = _tank(w, CANNON_TANK)
	_man(w, tank)
	var surge: Node3D = Node3D.new()
	w.unit_manager.add_child(surge)
	var before: int = tank.health
	tank.ignite(tank.position, surge)
	check(tank.health < before, "the lava costs the hull a stage (%d -> %d)" % [before, tank.health])
	check(tank.last_attacker == null, "a spell node is not remembered as the attacker")
	var brave: Unit = _spawn(w, BRAVE_SCENE, tank.position + Vector3(8, 0, 0), 1)
	tank.take_damage(5, brave)
	check(tank.last_attacker == brave, "a unit still is")
	var foot: Unit = _spawn(w, BRAVE_SCENE, tank.position + Vector3(0, 0, 9), 1)
	foot.take_damage(1, surge)
	check(foot.last_attacker == null and foot.health == foot.max_health - 1,
		"a foot unit takes spell-node damage the same way")
	surge.free()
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
	var boards := Workshop.wood_for_kind(&"steam_tank_crossbow")
	check(boards == 4, "crossbow tank: 4 boards")
	check(Workshop.wood_for_kind(&"steam_tank_cannon") == 7, "cannon tank: 7 boards")
	check_near(Workshop.work_for_kind(&"steam_tank_crossbow"), 20.0,
		"crossbow tank: 20 worker-seconds", 0.01)
	check_near(Workshop.work_for_kind(&"steam_tank_cannon"), 35.0,
		"cannon tank: 35 worker-seconds", 0.01)
	var f: SteamFactory = SteamFactory.new()
	check(f.wood_cost == 13 and f.builds_with_boards(), "the factory costs 13 boards (15 until 2026-12-21)")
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
	check(w.wood_pile_manager.total_boards() == 7, "7 boards back on the ground (%d)" % \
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
	w.wood_pile_manager.deposit(factory.delivery_point(), 4, true)
	var ticks: int = 0
	while w.tribe.owned_vehicle_count(&"steam_tank_crossbow") < 1 and ticks < 2000:
		_tick_world(w)
		ticks += 1
	check(w.tribe.owned_vehicle_count(&"steam_tank_crossbow") == 1,
		"4 boards became a crossbow tank (%.1f s)" % (float(ticks) * TICK))
	check(w.wood_pile_manager.total_boards() == 0, "the boards are used up")
	# 4 boards x 5 worker-seconds with 3 workers: about 7 s plus walking in.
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
	_tick_world(w, 4)   # 0.2 s: at most 0.3 rad turned
	var turned: float = absf(SteamTank._signed_angle(Vector3(1, 0, 0), tank._model_heading()))
	check(turned <= Balance.STEAM_TANK_TURN_RATE * 0.2 + 0.06,
		"the hull turns at most %.1f rad/s (%.2f rad in 0.2 s)" % [Balance.STEAM_TANK_TURN_RATE, turned])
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
	var pin: Vector3 = foe.position
	tank.order_move(start + Vector3(-20, 0, 0))
	var backed: int = 0
	for i in range(80):
		# Pinned: an idle brave wanders by the global random stream and could leave the
		# turret's arc, so the result hung on the tests before this one (2026-12-21).
		_pin(foe, pin)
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


# --- 2026-12-21 balancing: no self-damage, self-repair, unmanned vehicles off the caps ----

## Right-click on a crew member next to its catapult (user report 2026-12-21: the order
## on the vehicle hit the crew sprite and the Dampfpanzer shot the crew): for a selection
## that may shoot the vehicle the pick becomes the vehicle; for others the crew stays.
func test_right_click_on_crew_means_the_vehicle_for_the_cannon() -> void:
	var w: Dictionary = _make_world()
	var tank: SteamTank = _tank(w, CANNON_TANK)
	_man(w, tank)
	var cat: SiegeEngine = _spawn(w, SIEGE_SCENE, tank.position + Vector3(10, 0, 0), 1) as SiegeEngine
	var b: Unit = _spawn(w, BRAVE_SCENE, cat.position + Vector3(-1, 0, 0), 1)
	b.order_crew(cat)
	var ticks: int = 0
	while cat.boarded_count() < 1 and ticks < 2000:
		_tick_world(w)
		ticks += 1
	check(b.siege_boarded and b.siege_engine == cat, "the brave serves on the catapult")
	var sel: SelectionManager = SelectionManager.new()
	sel.player_tribe_id = 0
	sel.setup(w.unit_manager, w.commands)
	sel.selected = [tank] as Array[Unit]
	check(sel._crew_hull_for_selection(b) == cat, "the cannon gets the catapult")
	var bolts: SteamTank = _spawn(w, CROSSBOW_TANK, tank.position + Vector3(0, 0, 6), 0) as SteamTank
	sel.selected = [bolts] as Array[Unit]
	check(sel._crew_hull_for_selection(b) == null, "the Bolzenpanzer keeps the crew member")
	var brave: Unit = _spawn(w, BRAVE_SCENE, tank.position + Vector3(0, 0, -4), 0)
	sel.selected = [brave] as Array[Unit]
	check(sel._crew_hull_for_selection(b) == null, "a foot unit keeps the crew member")
	sel.free()
	_free_world(w)


## User spec: the Dampfpanzer cannot hurt itself with its own cannon — friendly fire stays.
func test_cannon_tank_never_hurts_itself() -> void:
	var w: Dictionary = _make_world()
	var tank: SteamTank = _tank(w, CANNON_TANK)
	_man(w, tank)
	var hp: int = tank.health
	# Its own balls landing right beside it (minimum range) and on top of it.
	for d in [0.0, 1.0, Balance.STEAM_TANK_CANNON_MIN_RANGE]:
		var shot: SiegeShot = SiegeShot.new()
		shot.spawns_lava = false
		shot.iron_ball = true
		shot.setup(tank.tribe_id, tank.position + Vector3(0, 2, 0), tank.position + Vector3(d, 0, 0),
			tank, w.unit_manager, w.td, w.building_manager)
		w.unit_manager.register_projectile(shot)
		for t in range(40):
			w.unit_manager.tick(TICK)
	tank.take_damage(50, tank)
	tank.take_stage_hit(tank)
	tank.ignite(tank.position, tank)
	check(tank.health == hp, "its own balls and hits leave the hull whole (%d/%d)" % [tank.health, hp])
	# Friendly fire: another own tank's ball still costs a stage.
	var other: SteamTank = _spawn(w, CANNON_TANK, tank.position + Vector3(0, 0, 12), 0) as SteamTank
	var shot2: SiegeShot = SiegeShot.new()
	shot2.spawns_lava = false
	shot2.iron_ball = true
	shot2.setup(other.tribe_id, other.position, tank.position, other, w.unit_manager, w.td,
		w.building_manager)
	w.unit_manager.register_projectile(shot2)
	for t in range(60):
		w.unit_manager.tick(TICK)
	check(tank.health < hp, "a ball of another own tank still hurts (%d/%d)" % [tank.health, hp])
	_free_world(w)


## User spec: both tanks repair 5 HP/s out of combat — only with crew aboard.
func test_crewed_tanks_repair_out_of_combat() -> void:
	var w: Dictionary = _make_world()
	for scene in [CROSSBOW_TANK, CANNON_TANK]:
		var tank: SteamTank = _tank(w, scene)
		var empty: SteamTank = _spawn(w, scene, tank.position + Vector3(0, 0, 15), 0) as SteamTank
		_man(w, tank)
		var foe: Unit = _spawn(w, BRAVE_SCENE, tank.position + Vector3(40, 0, 0), 1)
		tank.take_damage(300, foe)
		empty.take_damage(300, foe)
		var low: int = tank.health
		var empty_low: int = empty.health
		# Within the delay nothing happens.
		for i in range(int((Balance.STEAM_TANK_REGEN_DELAY - 1.0) / TICK)):
			tank._tick_regen(TICK)
			empty._tick_regen(TICK)
		check(tank.health == low, "%s: no repair during the delay" % tank.unit_kind())
		# Past the delay: 5 HP per second.
		for i in range(int(1.0 / TICK) + int(4.0 / TICK)):
			tank._tick_regen(TICK)
			empty._tick_regen(TICK)
		check(absi(tank.health - (low + 20)) <= 5,
			"%s: about 5 HP/s after the delay (%d -> %d)" % [tank.unit_kind(), low, tank.health])
		check(empty.health == empty_low, "%s: an empty tank does not repair" % tank.unit_kind())
		# A shot of its own counts as combat.
		var before: int = tank.health
		tank._fire(tank.position + tank._model_heading() * 10.0)
		for i in range(int(2.0 / TICK)):
			tank._tick_regen(TICK)
		check(tank.health == before, "%s: firing stops the repair" % tank.unit_kind())
	_free_world(w)


## User spec 2026-12-21: the dragon maid's tribe repairs its steam tank and its Bolzenwerfer
## Ausf. B (the crossbow tank) twice as fast (10 HP/s).
func test_dragon_maid_tanks_repair_twice_as_fast() -> void:
	for scene in [CANNON_TANK, CROSSBOW_TANK]:
		var w: Dictionary = _make_world()
		w.tribe.shaman_kind = ShamanKind.DRAGON_MAID
		var tank: SteamTank = _tank(w, scene)
		_man(w, tank)
		var foe: Unit = _spawn(w, BRAVE_SCENE, tank.position + Vector3(40, 0, 0), 1)
		tank.take_damage(300, foe)
		var low: int = tank.health
		for i in range(int(Balance.STEAM_TANK_REGEN_DELAY / TICK) + int(4.0 / TICK)):
			tank._tick_regen(TICK)
		check(absi(tank.health - (low + 40)) <= 10,
			"%s: about 10 HP/s after the delay (%d -> %d)" % [tank.unit_kind(), low, tank.health])
		_free_world(w)


## User spec: unmanned siege vehicles do not count toward the tribe's caps.
func test_unmanned_vehicles_do_not_count_toward_caps() -> void:
	var w: Dictionary = _make_world()
	var cat: CrewedVehicle = _spawn(w, SIEGE_SCENE, w.nav.cell_to_world(Vector2i(40, 40))) as CrewedVehicle
	check(w.tribe.owned_vehicle_count(&"siege") == 0, "an empty catapult does not count")
	var brave: Unit = _spawn(w, BRAVE_SCENE, cat.position + Vector3(1.5, 0, 0))
	brave.order_crew(cat)
	check(w.tribe.owned_vehicle_count(&"siege") == 1, "with a crew member on the way it counts")
	brave.leave_crew()
	check(w.tribe.owned_vehicle_count(&"siege") == 0, "empty again: no longer counted")
	_free_world(w)


## Nutzervorgabe 2026-12-21: der Panzer explodiert wie die Feuerramme (30 Schaden und Wegschleudern,
## Gebaeude eine Stufe, Fahrzeuge ein Feuertreffer, eigene Leute und andere Panzer eingeschlossen), aber
## die Abstaende 2 m vor, 4 m hinter und 1,5 m neben gelten ab den Rumpfkanten statt ab der Mitte; ein
## anderes Fahrzeug trifft es, sobald sein Rumpf hineinreicht.
func test_the_death_blast_counts_from_the_hull_edges() -> void:
	var w: Dictionary = _make_world()
	var tank: SteamTank = _tank(w, CANNON_TANK, 0)
	var p: Vector3 = tank.position
	var fwd: Vector3 = tank._model_heading()
	fwd.y = 0.0
	fwd = fwd.normalized()
	var right: Vector3 = Vector3(-fwd.z, 0.0, fwd.x)
	var reach: Vector3 = tank.blast_reach()
	check_near(reach.x, 1.85 + 2.0, "3,85 m ahead of the centre: 2 m beyond the front edge")
	check_near(reach.y, 1.85 + 4.0, "5,85 m behind: 4 m beyond the rear")
	check_near(reach.z, 1.3 + 1.5, "2,8 m to each side: 1,5 m beyond the flank")
	var front_in: Unit = _spawn(w, BRAVE_SCENE, p + fwd * 3.5, 1)
	var front_out: Unit = _spawn(w, BRAVE_SCENE, p + fwd * 4.3, 1)
	var back_in: Unit = _spawn(w, BRAVE_SCENE, p - fwd * 5.5, 1)
	var back_out: Unit = _spawn(w, BRAVE_SCENE, p - fwd * 6.3, 1)
	var side_in: Unit = _spawn(w, BRAVE_SCENE, p + right * 2.5, 1)
	var side_out: Unit = _spawn(w, BRAVE_SCENE, p + right * 3.2, 1)
	var friend_in: Unit = _spawn(w, BRAVE_SCENE, p - right * 2.0 - fwd * 1.0, 0)
	var foe_tank: SteamTank = _spawn(w, CROSSBOW_TANK, p + right * 3.8 + fwd * 1.0, 1) as SteamTank
	var own_tank: SteamTank = _spawn(w, CROSSBOW_TANK, p - right * 3.8 - fwd * 2.0, 0) as SteamTank
	var far_tank: SteamTank = _spawn(w, CROSSBOW_TANK, p + fwd * 9.0, 1) as SteamTank
	tank._destroy_vehicle(true)
	check(tank.state == Unit.State.DEAD, "the tank is destroyed")
	for u in [front_in, back_in, side_in, friend_in]:
		check(u.health == u.max_health - Balance.FIRERAM_DEATH_BLAST_DAMAGE,
			"a unit inside takes the fire ram's blast damage (%s)" % [u.position - p])
	for u in [front_out, back_out, side_out]:
		check(u.health == u.max_health, "a unit beyond the edge distances stays unhurt (%s)" % [u.position - p])
	check(foe_tank.health < foe_tank.max_health, "an enemy tank whose hull reaches in takes a fire hit")
	check(own_tank.health < own_tank.max_health, "an own tank too (friendly fire)")
	check(far_tank.health == far_tank.max_health, "a tank far ahead not")
	_free_world(w)


## A golem of at least `height` that stands still and does not die.
func _golem_dummy(w: Dictionary, at: Vector3, height: float) -> Golem:
	var g: Golem = _spawn(w, load("res://scenes/units/golem.tscn"), at, 1) as Golem
	while g.height_m() < height:
		g._credit_kill()
	g._stretch_queued = false
	g.snap_shown_size()
	g.max_health = 1000000
	g.health = 1000000
	return g


func _hold_golem(g: Golem, at: Vector3) -> void:
	g.state = Unit.State.IDLE
	g.attack_target = null
	_pin(g, at)


## Bug found 2026-12-25: both tanks stopped in range of a big golem's rim, but the gun measured to her middle
## and never fired. Now both hit her, on an order and of their own accord.
func test_both_tanks_fire_at_big_golems() -> void:
	for scene in [CANNON_TANK, CROSSBOW_TANK]:
		for ordered in [true, false]:
			var w: Dictionary = _make_world()
			var tank: SteamTank = _tank(w, scene)
			_man(w, tank)
			var g: Golem = _golem_dummy(w, tank.position + Vector3(50, 0, 0), 31.0)
			var at: Vector3 = tank.position + Vector3(g.target_radius() + tank.fire_range_vs(g) + 2.0, 0, 0)
			if ordered:
				tank.order_attack(g)
			for i in range(int(12.0 / TICK)):
				_hold_golem(g, at)
				_tick_world(w)
			check(int(g.damage_taken.get(tank.unit_kind(), 0)) > 0, "%s, %s: hits the %.0f-m golem (%s)" % [
				tank.unit_kind(), "ordered" if ordered else "on its own", g.height_m(), g.damage_taken])
			_free_world(w)


## Nutzervorgabe 2026-12-25: der Dampfpanzer reicht gegen Golems 1,5 m weiter je volle 10 m Hoehe, ab Rand des
## Zielkreises. Der Bolzenwerfer Ausf. B nicht.
func test_the_cannon_reaches_farther_at_big_golems() -> void:
	var w: Dictionary = _make_world()
	var tank: SteamTank = _tank(w, CANNON_TANK)
	_man(w, tank)
	var bolt: SteamTank = _spawn(w, CROSSBOW_TANK, tank.position + Vector3(0, 0, -20)) as SteamTank
	var small: Golem = _golem_dummy(w, tank.position + Vector3(0, 0, 40), 4.0)
	var brave: Unit = _spawn(w, BRAVE_SCENE, tank.position + Vector3(0, 0, 44), 1)
	var g: Golem = _golem_dummy(w, tank.position + Vector3(50, 0, 0), 31.0)
	check_near(tank.fire_range_vs(g), 15.0 + 4.5, "31 m: 15 + 4.5 m")
	check_near(tank.fire_range_vs(small), 15.0, "4.7 m: no bonus")
	check_near(tank.fire_range_vs(brave), 15.0, "a brave: no bonus")
	check_near(tank.fire_range_vs(null), 15.0, "nothing: no bonus")
	check_near(bolt.fire_range_vs(g), bolt.fire_range(), "the crossbow tank: no bonus")
	for step in [[19.3, true], [19.7, false]]:
		_hold_golem(g, tank.position + Vector3(g.target_radius() + float(step[0]), 0, 0))
		w.unit_manager.tick(0.0)
		check((tank._nearest_enemy_unit(tank.fire_range()) == g) == bool(step[1]), "rim %.1f m away: %s" % step)
	# It opens fire from out there, without driving up to the plain range.
	var at: Vector3 = tank.position + Vector3(g.target_radius() + 18.0, 0, 0)
	tank.order_attack(g)
	for i in range(int(8.0 / TICK)):
		_hold_golem(g, at)
		_tick_world(w)
	check(tank.reach_dist_to(g) > 17.0 and int(g.damage_taken.get(tank.unit_kind(), 0)) > 0,
		"it hits her from %.1f m off her rim (%s)" % [tank.reach_dist_to(g), g.damage_taken])
	_free_world(w)


## The same bug on the Bolzenwerfer Ausf. A (2026-12-25): crewed, in reach of a big golem's rim, it never fired.
func test_the_crossbow_flak_fires_at_a_big_golem() -> void:
	var w: Dictionary = _make_world()
	var flak: CrossbowFlak = _spawn(w, load("res://scenes/units/crossbow_flak.tscn"), Vector3(40, 5, 60)) as CrossbowFlak
	for k in range(Balance.FLAK_MAX_CREW):
		_spawn(w, BRAVE_SCENE, flak.position + Vector3(2, 0, k)).order_crew(flak)
	_tick_world(w, 200)
	check(flak.active_crew_count() == Balance.FLAK_MAX_CREW, "(it is crewed)")
	var g: Golem = _golem_dummy(w, flak.position + Vector3(50, 0, 0), 31.0)
	var at: Vector3 = flak.position + Vector3(g.target_radius() + 15.0, 0, 0)
	flak.order_attack(g)
	for i in range(int(12.0 / TICK)):
		_hold_golem(g, at)
		_tick_world(w)
	check(int(g.damage_taken.get(&"flak", 0)) > 0 and flak.reach_dist_to(g) > 10.0,
		"it hits the 31-m golem from %.1f m off her rim (%s)" % [flak.reach_dist_to(g), g.damage_taken])
	_free_world(w)


## An overdrive golem as far as friendly fire goes, at any size.
class FriendlyFireGolem extends Golem:
	func hits_friends() -> bool:
		return true


## Health the tank lost by `blow`, with the throttle of an earlier impact lifted and the tank whole again.
func _loss(tank: SteamTank, blow: Callable) -> int:
	tank.health = tank.max_health
	tank._last_stage_hit = -100.0
	blow.call()
	return tank.max_health - tank.health


## Bug (Nutzer 2026-12-29): ein Schlag der Riesin kostete den Panzer Lebenspunkte UND eine Schadensstufe. Jetzt
## kostet jeder ihrer Angriffe genau eine Stufe, das Trommeln erst mit dem letzten Schlag.
func test_a_giants_blow_costs_one_stage_and_nothing_else() -> void:
	for scene in [CROSSBOW_TANK, CANNON_TANK]:
		var w: Dictionary = _make_world()
		var tank: SteamTank = _tank(w, scene)
		var g: Golem = _golem_dummy(w, tank.position + Vector3(0, 0, -3.0), 16.0)
		g.facing = Vector3(0, 0, 1)
		g._heading = Vector3(0, 0, 1)
		w.unit_manager.tick(TICK)
		check(g.crushes_vehicle(tank), "(a giant)")
		var stage: int = tank.stage_health()
		for kind in [Golem.ATTACK_SLAM, Golem.ATTACK_KICK, Golem.ATTACK_STOMP]:
			var struck: Dictionary = g._struck_targets(kind)
			check((struck.units as Array).count(tank) + (struck.vehicles as Array).count(tank) == 1,
				"%s: the tank stands on the list once" % kind)
			check_near(g.attack_worth(kind), float(stage) * g.foe_weight(tank), "%s: worth a stage in her choice" % kind, 0.01)
			var lost: int = _loss(tank, func() -> void: g._land_attack(kind))
			check(lost == stage, "%s: one stage, no hit points on top (%d of %d)" % [kind, lost, stage])
			check(tank.destruction_stage() == 1, "%s: it burns at stage 1" % kind)
			g.stance = Golem.STANCE_STAND
		check(tank.last_attacker == g, "it knows who struck it")
		for hit in [0, 1]:
			check(_loss(tank, func() -> void: g._land_attack(Golem.ATTACK_DRUM, hit)) == 0,
				"the drum's hit %d costs it nothing" % (hit + 1))
		check(_loss(tank, func() -> void: g._land_attack(Golem.ATTACK_DRUM, 2)) == stage, "the last one a stage")
		check_near(g.attack_worth(Golem.ATTACK_DRUM), minf(float(stage), float(tank.health)) * g.foe_weight(tank),
			"the whole drum: worth one stage", 0.01)
		# Three blows destroy it, and that is ONE kill.
		tank.health = tank.max_health
		var kills: int = g.kills
		for i in range(3):
			tank._last_stage_hit = -100.0
			g._land_attack(Golem.ATTACK_SLAM)
		check(tank.state == Unit.State.DEAD and g.kills == kills + 1, "three blows destroy it: one kill")
		_free_world(w)


## Trampeln und Sitzangriffe kosteten nur Lebenspunkte: jetzt wie jedes Fahrzeug eine Stufe.
func test_a_giants_feet_and_seated_blows_cost_a_stage() -> void:
	var w: Dictionary = _make_world()
	var tank: SteamTank = _tank(w)
	var g: Golem = _golem_dummy(w, tank.position + Vector3(0, 0, -0.5), 31.0)
	w.unit_manager.tick(TICK)
	var step: Callable = func() -> void:
		g._tick_pos = g.position - Vector3(0, 0, 0.5)
		g._tick_trample(TICK)
	check(_loss(tank, step) == tank.stage_health(), "a step on it: one stage")
	check(_loss(tank, step) == 0, "the next one not before the vehicles' interval")
	g._trampled.clear()
	g.stance = Golem.STANCE_SIT
	g._stance_target = Golem.STANCE_SIT
	var c: GolemSitCombat = GolemSitCombat.new(g)
	g.sit_combat = c
	for kind in [GolemSitCombat.STOMP_R, GolemSitCombat.KICK_R, GolemSitCombat.DOUBLE_STOMP, GolemSitCombat.HAND_SLAM_R]:
		_pin(tank, c.impact_point(kind))
		w.unit_manager.tick(TICK)
		var lost: int = _loss(tank, func() -> void: c._land(kind, tank.position))
		check(lost == tank.stage_health(), "%s, seated: one stage (%d)" % [kind, lost])
	_free_world(w)


## Kleine Goleminnen zertruemmern keine Fahrzeuge: weiter ihr normaler Schaden, keine Stufe.
func test_a_small_golem_does_plain_damage() -> void:
	var w: Dictionary = _make_world()
	var tank: SteamTank = _tank(w)
	var g: Golem = _golem_dummy(w, tank.position + Vector3(0, 0, -2.0), 4.0)
	g.facing = Vector3(0, 0, 1)
	g._heading = Vector3(0, 0, 1)
	w.unit_manager.tick(TICK)
	check(not g.crushes_vehicle(tank), "(no giant)")
	for kind in [Golem.ATTACK_SLAM, Golem.ATTACK_KICK]:
		var lost: int = _loss(tank, func() -> void: g._land_attack(kind))
		check(lost == g.attack_damage(kind), "%s: its damage and no more (%d)" % [kind, lost])
	_free_world(w)


func test_allied_giant_spares_tank_outside_overdrive() -> void:
	var w: Dictionary = _make_world()
	var tank: SteamTank = _tank(w, CANNON_TANK, 1)
	var g: Golem = _golem_dummy(w, tank.position + Vector3(0, 0, -0.5), 31.0)
	w.unit_manager.tick(TICK)
	g._tick_pos = g.position - Vector3.BACK * 0.5
	g._tick_trample(TICK)
	g._land_attack(Golem.ATTACK_STOMP)
	check(tank.health == tank.max_health, "an allied giant walking and stomping leaves the tank intact")
	_free_world(w)


## Eigenbeschuss im Overdrive: auch der eigene Panzer verliert nur die Stufe.
func test_friendly_fire_costs_an_own_tank_one_stage() -> void:
	var w: Dictionary = _make_world()
	var tank: SteamTank = _tank(w, CROSSBOW_TANK, 1)
	var proto: Node3D = FriendlyFireGolem.new()
	var scene: PackedScene = PackedScene.new()
	scene.pack(proto)
	proto.free()
	var g: Golem = _spawn(w, scene, tank.position + Vector3(0, 0, -3.0), 1) as Golem
	while g.height_m() < 16.0:
		g._credit_kill()
	g._stretch_queued = false
	g.facing = Vector3(0, 0, 1)
	g._heading = Vector3(0, 0, 1)
	w.unit_manager.tick(TICK)
	var kills: int = g.kills
	check(_loss(tank, func() -> void: g._land_attack(Golem.ATTACK_SLAM)) == tank.stage_health(), "the slam: one stage")
	check(_loss(tank, func() -> void: g._land_attack(Golem.ATTACK_DRUM, 0)) == 0, "the drum's first hit nothing")
	check(g.kills == kills, "and never a kill")
	_free_world(w)
