extends TestBase

## Hunt and attack orders on animals (plans/10p stage 3, user spec 2026-12-21): a
## right-click on an animal sends braves hunting (the one with the killing blow carries the
## prey to its reincarnation site) and every other unit with an attack after it (no meat).
## No automatic targets; a new order, a throw or death loses the prey; a harmless stumble
## keeps the hunt. Golems, ground vehicles and the dragon maid fire their own weapon
## (stage 3b); the airship takes no such order.

const DT: float = 1.0 / 30.0

const SITE_SCENE: PackedScene = preload("res://scenes/buildings/reincarnation_site.tscn")
const HUT_SCENE: PackedScene = preload("res://scenes/buildings/hut.tscn")
const BRAVE_SCENE: PackedScene = preload("res://scenes/units/brave.tscn")
const WARRIOR_SCENE: PackedScene = preload("res://scenes/units/warrior.tscn")
const FIREWARRIOR_SCENE: PackedScene = preload("res://scenes/units/firewarrior.tscn")
const SIEGE_SCENE: PackedScene = preload("res://scenes/units/siege_engine.tscn")
const FIRE_RAM_SCENE: PackedScene = preload("res://scenes/units/fire_ram.tscn")
const FLAK_SCENE: PackedScene = preload("res://scenes/units/crossbow_flak.tscn")
const TANK_CANNON_SCENE: PackedScene = preload("res://scenes/units/steam_tank_cannon.tscn")
const TANK_CROSSBOW_SCENE: PackedScene = preload("res://scenes/units/steam_tank_crossbow.tscn")
const AIRSHIP_SCENE: PackedScene = preload("res://scenes/units/airship.tscn")
const GOLEM_SCENE: PackedScene = preload("res://scenes/units/golem.tscn")
const SHAMAN_SCENE: PackedScene = preload("res://scenes/units/shaman.tscn")
const TECHNICIAN_SCENE: PackedScene = preload("res://scenes/units/technician.tscn")


func _world() -> Dictionary:
	var td: TerrainData = TerrainData.new()
	for i in range(td.heights.size()):
		td.heights[i] = 5.0
	var nav: NavGrid = NavGrid.new(td)
	var tribes: Array[Tribe] = [Tribe.new(0), Tribe.new(1)]
	var tm: TreeManager = TreeManager.new()
	tm.setup(td, nav)
	var wpm: WoodPileManager = WoodPileManager.new()
	wpm.setup(td)
	var um: UnitManager = UnitManager.new()
	um.setup(td, nav, tribes, tm, wpm)
	var bm: BuildingManager = BuildingManager.new()
	bm.setup(td, nav, um, wpm)
	um.building_manager = bm
	var tc: TribeCommands = TribeCommands.new()
	tc.setup(nav, bm, um, tm)
	var am: AnimalManager = AnimalManager.new()
	am.setup(td, nav, um, bm, tm, 4242)
	return {"td": td, "nav": nav, "tribes": tribes, "tm": tm, "wpm": wpm, "um": um,
		"bm": bm, "tc": tc, "am": am}


func _free(w: Dictionary) -> void:
	w.am.free()
	w.bm.free()
	w.um.free()
	w.wpm.free()
	w.tm.free()


func _tick(w: Dictionary, seconds: float) -> void:
	for i in range(int(seconds / DT)):
		_step(w)


func _step(w: Dictionary) -> void:
	w.bm.tick(DT)
	for u in w.um.units.duplicate():
		if is_instance_valid(u):
			u.tick(DT)
	w.um.tick(DT)
	w.am.tick(DT)


## Ticks until `cond` holds (at most `seconds`); returns whether it did.
func _until(w: Dictionary, seconds: float, cond: Callable) -> bool:
	for i in range(int(seconds / DT)):
		_step(w)
		if cond.call():
			return true
	return false


func _at(w: Dictionary, cell: Vector2i) -> Vector3:
	return w.nav.cell_to_world(cell)


func _site(w: Dictionary, cell: Vector2i) -> Building:
	return w.bm.place(SITE_SCENE, w.tribes[0], cell, 0, true)


# --- Braves hunt ------------------------------------------------------------------------

func test_a_brave_runs_the_deer_down_and_brings_the_prey_home() -> void:
	var w: Dictionary = _world()
	var site: Building = _site(w, Vector2i(40, 64))
	var deer: Animal = w.am.add_animal(Animal.Kind.DEER, _at(w, Vector2i(70, 64)))
	var b: Brave = w.um.spawn_unit(BRAVE_SCENE, 0, _at(w, Vector2i(62, 64))) as Brave
	check(b.order_attack_animal(deer), "the brave takes the hunt order")
	check(b.state == Unit.State.HUNT and b.hunt_animal == deer, "it hunts")
	var killed: bool = _until(w, 40.0, func() -> bool: return not deer.is_alive())
	check(killed, "the deer is run down and killed (it tires after its sprint)")
	check(b.hunt_prey and b.state == Unit.State.HUNT, "the brave who killed it carries the prey")
	check(b.anim_base_name == &"carry_meat" or b.anim_base_name == &"carry_meat_walk",
		"shown with the meat-carry sheet (%s)" % b.anim_base_name)
	check(w.tribes[0].hunt_meat_delivered == 0, "no meat before it is brought home")
	var home: bool = _until(w, 40.0, func() -> bool: return w.tribes[0].hunt_meat_delivered > 0)
	check(home, "the prey reaches the reincarnation site")
	check(w.tribes[0].hunt_meat_delivered == 1, "one animal, one meat")
	check(_flat(b.position - site.delivery_point()) <= Balance.HUNT_DELIVER_RADIUS + 0.5,
		"handed in at the site")
	check(b.state == Unit.State.IDLE and not b.hunt_prey, "then the brave stands idle")
	_free(w)


func test_without_a_site_the_prey_goes_to_the_nearest_hut() -> void:
	var w: Dictionary = _world()
	var near_hut: Building = w.bm.place(HUT_SCENE, w.tribes[0], Vector2i(55, 70), 0, true)
	w.bm.place(HUT_SCENE, w.tribes[0], Vector2i(20, 20), 0, true)
	var monkey: Animal = w.am.add_animal(Animal.Kind.MONKEY, _at(w, Vector2i(64, 64)))
	var b: Brave = w.um.spawn_unit(BRAVE_SCENE, 0, _at(w, Vector2i(62, 64))) as Brave
	b.order_attack_animal(monkey)
	check(_until(w, 30.0, func() -> bool: return b.hunt_prey), "the monkey is caught")
	check(b._prey_goal == near_hut, "the nearest own hut takes the prey")
	check(_until(w, 30.0, func() -> bool: return w.tribes[0].hunt_meat_delivered == 1),
		"and counts as brought home")
	_free(w)


func test_a_new_order_or_a_throw_loses_the_prey() -> void:
	var w: Dictionary = _world()
	_site(w, Vector2i(20, 64))
	var b: Brave = w.um.spawn_unit(BRAVE_SCENE, 0, _at(w, Vector2i(62, 64))) as Brave
	var a1: Animal = w.am.add_animal(Animal.Kind.MONKEY, _at(w, Vector2i(64, 64)))
	b.order_attack_animal(a1)
	check(_until(w, 30.0, func() -> bool: return b.hunt_prey), "prey in hand")
	b.order_move(_at(w, Vector2i(70, 70)))
	check(not b.hunt_prey and b.hunt_animal == null, "a move order: the prey is gone")
	var a2: Animal = w.am.add_animal(Animal.Kind.MONKEY, b.position + Vector3(2, 0, 0))
	b.order_attack_animal(a2)
	check(_until(w, 30.0, func() -> bool: return b.hunt_prey), "prey in hand again")
	b.throw_airborne(Vector3(0, 6, 0))
	check(not b.hunt_prey, "a throw: the prey is gone")
	_tick(w, 60.0)
	check(w.tribes[0].hunt_meat_delivered == 0, "lost prey brings no meat")
	_free(w)


func test_a_stumble_keeps_the_hunt_and_the_prey() -> void:
	var w: Dictionary = _world()
	_site(w, Vector2i(20, 64))
	var b: Brave = w.um.spawn_unit(BRAVE_SCENE, 0, _at(w, Vector2i(62, 64))) as Brave
	var deer: Animal = w.am.add_animal(Animal.Kind.DEER, _at(w, Vector2i(90, 64)))
	b.order_attack_animal(deer)
	_tick(w, 0.5)
	b.start_roll(Vector3(1, 0, 0), Unit.MINI_ROLL_DURATION, 0.0, true)
	check(b.state == Unit.State.ROLL and b.hunt_animal == deer, "tumbling, the quarry is kept")
	check(_until(w, 5.0, func() -> bool: return b.state != Unit.State.ROLL), "back on its feet")
	check(b.state == Unit.State.HUNT and b.hunt_animal == deer, "and hunting on")
	_free(w)


func test_the_others_take_the_next_of_the_herd() -> void:
	var w: Dictionary = _world()
	var herd: int = w.am._new_herd()
	var x: Animal = w.am.add_animal(Animal.Kind.DEER, _at(w, Vector2i(70, 64)), herd)
	var y: Animal = w.am.add_animal(Animal.Kind.DEER, _at(w, Vector2i(71, 66)), herd)
	var b: Brave = w.um.spawn_unit(BRAVE_SCENE, 0, _at(w, Vector2i(64, 64))) as Brave
	b.order_attack_animal(x)
	_step(w)
	AnimalHarm.hurt(x, 999)   # someone else got it
	_step(w)
	check(b.state == Unit.State.HUNT and b.hunt_animal == y, "the brave goes after the next of the herd")
	AnimalHarm.hurt(y, 999)
	_step(w)
	check(b.state == Unit.State.IDLE and b.hunt_animal == null, "with the herd gone it stands idle")
	_free(w)


# --- Everyone else attacks, without meat --------------------------------------------------

func test_a_warrior_kills_it_without_meat() -> void:
	var w: Dictionary = _world()
	_site(w, Vector2i(40, 64))
	var deer: Animal = w.am.add_animal(Animal.Kind.DEER, _at(w, Vector2i(68, 64)))
	var war: Unit = w.um.spawn_unit(WARRIOR_SCENE, 0, _at(w, Vector2i(62, 64)))
	check(war.order_attack_animal(deer), "the warrior takes the order")
	check(_until(w, 40.0, func() -> bool: return not deer.is_alive()), "and kills the deer")
	_step(w)
	check(war.state == Unit.State.IDLE and war.hunt_animal == null, "then stands idle")
	_tick(w, 20.0)
	check(w.tribes[0].hunt_meat_delivered == 0, "military brings no meat")
	_free(w)


func test_a_firewarrior_kills_it_from_range() -> void:
	var w: Dictionary = _world()
	var monkey: Animal = w.am.add_animal(Animal.Kind.MONKEY, _at(w, Vector2i(70, 64)))
	var fw: Unit = w.um.spawn_unit(FIREWARRIOR_SCENE, 0, _at(w, Vector2i(62, 64)))
	fw.order_attack_animal(monkey)
	var closest: float = INF
	for i in range(int(40.0 / DT)):
		_step(w)
		if monkey.is_alive():
			closest = minf(closest, _flat(fw.position - monkey.position))
		else:
			break
	check(not monkey.is_alive(), "the fireballs kill the monkey")
	check(closest > Balance.HUNT_MELEE_REACH, "thrown from range (closest %.1f m)" % closest)
	_free(w)


func test_a_fireball_at_an_animal_hits_it_once() -> void:
	var w: Dictionary = _world()
	var stag: Animal = w.am.add_animal(Animal.Kind.STAG, _at(w, Vector2i(66, 64)))
	var fw: Unit = w.um.spawn_unit(FIREWARRIOR_SCENE, 0, _at(w, Vector2i(62, 64)))
	var ball: Fireball = Fireball.new()
	ball.setup_animal(fw, stag, fw.throw_point())
	for i in range(120):
		if ball.done:
			break
		ball.tick(DT)
	check(ball.done, "the ball arrives")
	check(stag.health == stag.max_health - int(roundf(float(Unit.FIREBALL_DAMAGE) * ball.strength_mult)),
		"direct damage once, the splash spares the target (%d/%d)" % [stag.health, stag.max_health])
	ball.free()
	_free(w)


# --- Golems, vehicles, dragon maid (stage 3b) ---------------------------------------------

## Boards `n` units of `scene` onto the vehicle at once (all its seats with n < 0).
func _crew(w: Dictionary, v: Unit, scene: PackedScene, n: int = -1) -> void:
	for i in range(v.max_crew if n < 0 else n):
		var u: Unit = w.um.spawn_unit(scene, v.tribe_id, v.position)
		u.order_crew(v)
		v.on_crew_boarded(u)


## Orders `unit` at a stag `dist` metres east and ticks until it is dead (at most `seconds`).
## True only when it died while the unit was in reach with its weapon at some point
## (_hunt_striking), so a trample on the way does not pass for the weapon.
func _kills_a_stag(w: Dictionary, unit: Unit, dist: float, seconds: float) -> bool:
	var stag: Animal = w.am.add_animal(Animal.Kind.STAG, unit.position + Vector3(dist, 0, 0))
	if not unit.order_attack_animal(stag):
		return false
	var struck: bool = false
	for i in range(int(seconds / DT)):
		_step(w)
		struck = struck or unit._hunt_striking
		if not stag.is_alive():
			return struck
	return false


func test_ground_vehicles_fire_their_weapon_at_animals() -> void:
	var cases: Array = [[SIEGE_SCENE, BRAVE_SCENE, 14.0, "catapult"],
		[FIRE_RAM_SCENE, BRAVE_SCENE, 6.0, "fire ram"],
		[FLAK_SCENE, BRAVE_SCENE, 10.0, "Bolzenwerfer"],
		[TANK_CANNON_SCENE, TECHNICIAN_SCENE, 10.0, "Dampfpanzer"],
		[TANK_CROSSBOW_SCENE, TECHNICIAN_SCENE, 10.0, "Bolzenwerfer Ausf. B"]]
	for c in cases:
		var w: Dictionary = _world()
		var v: Unit = w.um.spawn_unit(c[0], 0, _at(w, Vector2i(40, 64)))
		_crew(w, v, c[1])
		check(v.can_hunt_animals(), "%s takes the order" % c[3])
		check(_kills_a_stag(w, v, c[2], 120.0), "%s kills the stag with its weapon" % c[3])
		_step(w)
		check(v.state == Unit.State.IDLE and v.hunt_animal == null, "%s stands idle after" % c[3])
		check(w.tribes[0].hunt_meat_delivered == 0, "%s brings no meat" % c[3])
		_free(w)


## User report 2026-12-28: set down and with the target in range it packed up and drove
## closer before it fired (animals beyond 0.9 of the range; buildings beyond 12 m when a
## drive-up of the previous target was still pending).
func test_a_set_down_flak_fires_at_an_ordered_target_in_range_from_where_it_stands() -> void:
	for anchored in [false, true]:
		for kind in ["plague animal", "unit", "building"]:
			var w: Dictionary = _world()
			var flak: CrossbowFlak = w.um.spawn_unit(
				FLAK_SCENE, 0, _at(w, Vector2i(40, 64))) as CrossbowFlak
			_crew(w, flak, BRAVE_SCENE)
			flak._heading = Vector3(1, 0, 0)
			flak.facing = Vector3(1, 0, 0)
			flak.mode = CrossbowFlak.Mode.DEPLOYED
			flak.anchor_held = anchored
			flak._closing_in = true   # left over from the previous target
			var start: Vector3 = flak.position
			var units: Array[Unit] = [flak]
			match kind:
				"plague animal":
					var a: Animal = w.am.add_animal(Animal.Kind.STAG, start + Vector3(13.6, 0, 0))
					w.am.make_plague(a)
					check(w.tc.order_attack_animal(units, a) == 1, "it takes the order")
				"unit":
					w.tc.order_attack(units, w.um.spawn_unit(BRAVE_SCENE, 1, start + Vector3(13.6, 0, 0)))
				"building":
					var hut: Building = w.bm.place(HUT_SCENE, w.tribes[1], Vector2i(52, 63), 0, true)
					var d: float = _flat(hut.center_world() - start)
					check(d > CrossbowFlak.CLOSE_IN_RANGE and d < flak.fire_range(),
						"the hut stands between 12 m and the range (%.1f m)" % d)
					w.tc.order_attack_building(units, hut)
			var fired: bool = _until(w, 1.0, func() -> bool:
				return flak.ammo < CrossbowFlak.MAGAZINE or flak.mode != CrossbowFlak.Mode.DEPLOYED)
			var stayed: bool = flak.mode == CrossbowFlak.Mode.DEPLOYED
			check(fired and stayed and flak.ammo < CrossbowFlak.MAGAZINE,
				"%s in range, anchored=%s: it fires at once and stays set down" % [kind, anchored])
			check(flak.position.distance_to(start) < 0.01, "%s: it has not moved" % kind)
			_free(w)


func test_a_vehicle_without_its_crew_drops_the_hunt() -> void:
	var w: Dictionary = _world()
	var tank: Unit = w.um.spawn_unit(TANK_CANNON_SCENE, 0, _at(w, Vector2i(40, 64)))
	_crew(w, tank, TECHNICIAN_SCENE, 2)
	var deer: Animal = w.am.add_animal(Animal.Kind.DEER, tank.position + Vector3(10, 0, 0))
	tank.order_attack_animal(deer)
	_step(w)
	check(tank.state == Unit.State.IDLE and tank.hunt_animal == null,
		"two of four technicians: the tank cannot drive, the hunt ends")
	_free(w)


func test_a_golem_kicks_or_stomps_it() -> void:
	var w: Dictionary = _world()
	var g: Golem = w.um.spawn_unit(GOLEM_SCENE, 0, _at(w, Vector2i(40, 64))) as Golem
	check(g.can_hunt_animals(), "the golem takes the order")
	check(_kills_a_stag(w, g, 7.0, 90.0), "and kills the stag")
	_free(w)


func test_the_dragon_maid_breathes_at_it() -> void:
	var w: Dictionary = _world()
	w.tribes[0].shaman_kind = ShamanKind.DRAGON_MAID
	var maid: Shaman = w.um.spawn_unit(SHAMAN_SCENE, 0, _at(w, Vector2i(40, 64))) as Shaman
	check(maid.breathes_fire() and maid.can_hunt_animals(), "the dragon maid takes the order")
	check(_kills_a_stag(w, maid, 6.0, 90.0), "her breath kills the stag")
	_free(w)


func test_the_airship_takes_no_order_on_animals() -> void:
	var w: Dictionary = _world()
	var deer: Animal = w.am.add_animal(Animal.Kind.DEER, _at(w, Vector2i(70, 64)))
	var ship: Unit = w.um.spawn_unit(AIRSHIP_SCENE, 0, _at(w, Vector2i(60, 64)))
	check(not ship.can_hunt_animals() and not ship.order_attack_animal(deer),
		"the airship refuses (its deck crew fights)")
	var b: Unit = w.um.spawn_unit(BRAVE_SCENE, 0, _at(w, Vector2i(62, 60)))
	var units: Array[Unit] = [ship, b]
	check(w.tc.order_attack_animal(units, deer) == 1, "the commands send whoever can")
	_free(w)


# --- Fog of war and the AI (stage 5) --------------------------------------------------------

func _fog(w: Dictionary) -> FogOfWar:
	var fog: FogOfWar = FogOfWar.new()
	fog.setup(w.td.size, w.tribes, w.um, w.bm, true)
	FogOfWar.active = fog
	return fog


func test_a_deer_is_run_down_in_the_fog() -> void:
	# A sprinting deer gets more than 20 m ahead, a brave sees 10 m: it follows the trail.
	var w: Dictionary = _world()
	_site(w, Vector2i(30, 64))
	var deer: Animal = w.am.add_animal(Animal.Kind.DEER, _at(w, Vector2i(64, 64)))
	var b: Brave = w.um.spawn_unit(BRAVE_SCENE, 0, _at(w, Vector2i(52, 64))) as Brave
	var fog: FogOfWar = _fog(w)
	fog.refresh_all()
	check(not fog.is_visible(0, deer.position) and fog.sees_animal(0, deer.position),
		"an animal 12 m away is noticed beyond the normal sight")
	check(not fog.sees_animal(0, deer.position + Vector3(15, 0, 0)), "but not one 27 m away")
	b.order_attack_animal(deer)
	var lost_sight: bool = false
	for i in range(int(40.0 / DT)):
		_step(w)
		fog.tick(DT)
		lost_sight = lost_sight or not fog.is_visible(0, deer.position)
		if not deer.is_alive():
			break
	check(lost_sight and not deer.is_alive() and b.hunt_prey,
		"it runs out of the normal sight and is caught all the same")
	FogOfWar.active = null
	fog.free()
	_free(w)


func test_beyond_the_trail_the_hunt_ends() -> void:
	var w: Dictionary = _world()
	var deer: Animal = w.am.add_animal(Animal.Kind.DEER, _at(w, Vector2i(60, 64)))
	var b: Brave = w.um.spawn_unit(BRAVE_SCENE, 0, _at(w, Vector2i(50, 64))) as Brave
	var fog: FogOfWar = _fog(w)
	fog.refresh_all()
	b.order_attack_animal(deer)
	deer.position = _at(w, Vector2i(110, 64))   # far beyond HUNT_TRACK_RADIUS
	for i in range(int(20.0 / DT)):
		_step(w)
		fog.tick(DT)
	check(deer.is_alive() and b.state == Unit.State.IDLE and b.hunt_animal == null,
		"out of sight and off the trail: to the last spot, then idle")
	FogOfWar.active = null
	fog.free()
	_free(w)


## An AI of tribe 0 with a site, a manned hut and `idle` idle braves around (40, 64).
func _hunting_ai(w: Dictionary, idle: int) -> AIController:
	_site(w, Vector2i(40, 64))
	for cell in [Vector2i(30, 50), Vector2i(30, 60)]:
		var hut: Hut = w.bm.place(HUT_SCENE, w.tribes[0], cell, 0, true) as Hut
		hut.upgrade_stage = Balance.HUT_CREW_PER_STAGE.size() - 1
		for i in range(6):
			hut.admit_crew(w.um.spawn_unit(BRAVE_SCENE, 0, hut.center_world()))
	for i in range(idle):
		w.um.spawn_unit(BRAVE_SCENE, 0, _at(w, Vector2i(38 + i % 5, 70 + i / 5)))
	var ai: AIController = AIController.new()
	ai.setup(w.tribes[0], w.tc, w.um, w.bm, w.tm, w.nav, Vector2i(40, 64))
	return ai


func _herd(w: Dictionary, n: int, at: Vector2i) -> Array[Animal]:
	var h: int = w.am._new_herd()
	var out: Array[Animal] = []
	for i in range(n):
		out.append(w.am.add_animal(Animal.Kind.MONKEY, _at(w, at + Vector2i(i * 2, 0)), h))
	return out


func _hunters_of(w: Dictionary) -> Array[Animal]:
	var out: Array[Animal] = []
	for u in w.um.units:
		if u.hunt_animal != null:
			out.append(u.hunt_animal)
	return out


func test_the_ai_hunts_but_leaves_every_herd_two() -> void:
	var w: Dictionary = _world()
	var ai: AIController = _hunting_ai(w, 14)
	var herd: Array[Animal] = _herd(w, 4, Vector2i(70, 64))
	check(not w.tribes[0].meat_paused(), "the tribe has room to grow")
	ai._tick_hunt(ai.build_tick_cache(), {})
	var quarries: Array[Animal] = _hunters_of(w)
	# 12 hut people: one meat covers ten, the two left are not worth a second hunter.
	check(quarries.size() == 1 and quarries[0] in herd, "one brave goes for the 12 hut people (%d)" % quarries.size())
	ai._tick_hunt(ai.build_tick_cache(), {})
	check(_hunters_of(w).size() == 1, "none more while the first is out")
	check(_until(w, 60.0, func() -> bool: return w.tribes[0].hunt_meat_delivered == 1),
		"the prey reaches the site")
	check(w.tribes[0].hunt_buffs.size() == 1, "and becomes a buff")
	ai._tick_hunt(ai.build_tick_cache(), {})
	check(_hunters_of(w).is_empty(), "covered: no hunt")
	w.tribes[0].hunt_buffs = PackedFloat32Array()
	for i in range(herd.size()):   # they fled beyond AI_HUNT_RADIUS: back to their place
		if herd[i].is_alive():
			herd[i].position = _at(w, Vector2i(70 + i * 2, 64))
	_step(w)
	ai._tick_hunt(ai.build_tick_cache(), {})
	check(_hunters_of(w).size() == 1, "the buff ran out: the third animal may go")
	AnimalHarm.hurt(_hunters_of(w)[0], 999)   # someone else got it
	_step(w)
	check(_hunters_of(w).is_empty(), "an AI hunter does not take the next of the herd")
	ai._tick_hunt(ai.build_tick_cache(), {})
	check(_hunters_of(w).is_empty() and w.am.alive_count() == 2, "the last two stay and breed")
	ai.free()
	_free(w)


func test_the_ai_does_not_hunt_in_danger_or_without_braves_to_spare() -> void:
	var w: Dictionary = _world()
	var ai: AIController = _hunting_ai(w, 14)
	_herd(w, 4, Vector2i(70, 64))
	var foe: Unit = w.um.spawn_unit(WARRIOR_SCENE, 1, _at(w, Vector2i(74, 76)))
	ai._tick_hunt(ai.build_tick_cache(), {})
	check(_hunters_of(w).is_empty(), "an enemy near the herd: no hunt")
	foe.position = _at(w, Vector2i(120, 64))
	foe._sync_soa_pos()
	w.um.tick(DT)
	ai._tick_hunt(ai.build_tick_cache(), {})
	check(_hunters_of(w).size() == 1, "the enemy is gone: the hunt starts")
	ai._tick_hunt(ai.build_tick_cache(), {"count": 1})
	check(_hunters_of(w).is_empty(), "the village is threatened: the hunter is called back")
	ai.personality.economy_brave_share = 1.0
	ai._tick_hunt(ai.build_tick_cache(), {})
	check(_hunters_of(w).is_empty(), "the economy crew is not complete: no hunt")
	ai.free()
	_free(w)


func test_the_ai_hunts_only_near_home_and_in_sight() -> void:
	var w: Dictionary = _world()
	var ai: AIController = _hunting_ai(w, 14)
	_herd(w, 4, Vector2i(112, 64))
	ai._tick_hunt(ai.build_tick_cache(), {})
	check(_hunters_of(w).is_empty(), "a herd 72 m away is too far")
	_herd(w, 4, Vector2i(80, 64))
	var fog: FogOfWar = _fog(w)
	fog.refresh_all()
	ai._tick_hunt(ai.build_tick_cache(), {})
	check(_hunters_of(w).is_empty(), "a herd in the fog is unknown to the AI")
	w.um.spawn_unit(BRAVE_SCENE, 0, _at(w, Vector2i(66, 64)))
	fog.refresh_all()
	ai._tick_hunt(ai.build_tick_cache(), {})
	check(_hunters_of(w).size() == 1, "seen by one of its units it is hunted")
	FogOfWar.active = null
	fog.free()
	ai.free()
	_free(w)


# --- "Tiere jagen" in an area (key L, user request 2026-12-21) ------------------------------

func _braves(w: Dictionary, n: int, at: Vector2i) -> Array[Unit]:
	var out: Array[Unit] = []
	for i in range(n):
		out.append(w.um.spawn_unit(BRAVE_SCENE, 0, _at(w, at + Vector2i(i, 0))))
	return out


## `n` manned huts (six people each) out of the way: somebody to eat the meat.
func _people(w: Dictionary, n: int) -> void:
	for h in range(n):
		var hut: Hut = w.bm.place(HUT_SCENE, w.tribes[0], Vector2i(12 + (h % 2) * 10, 12 + (h / 2) * 10), 0, true) as Hut
		hut.upgrade_instantly(Balance.HUT_CREW_PER_STAGE.size() - 1)
		for i in range(6):
			hut.admit_crew(w.um.spawn_unit(BRAVE_SCENE, 0, hut.center_world()))


func test_an_area_hunt_goes_on_until_the_herd_is_gone() -> void:
	var w: Dictionary = _world()
	_site(w, Vector2i(40, 64))
	_people(w, 6)   # 36 people: more than three animals feed
	var herd: Array[Animal] = _herd(w, 3, Vector2i(64, 64))
	var far: Array[Animal] = _herd(w, 2, Vector2i(64, 118))
	var braves: Array[Unit] = _braves(w, 2, Vector2i(54, 64))
	var war: Unit = w.um.spawn_unit(WARRIOR_SCENE, 0, _at(w, Vector2i(50, 70)))
	var units: Array[Unit] = [braves[0], braves[1], war]
	var area: Rect2 = Rect2(58.0, 58.0, 14.0, 14.0)
	check(w.tc.order_hunt_area(units, area) == 2, "the braves take it, a warrior does not")
	check(war.state == Unit.State.IDLE, "the warrior stays")
	check(braves[0].hunt_animal != null and braves[1].hunt_animal != null
		and braves[0].hunt_animal != braves[1].hunt_animal, "they spread over the animals")
	check(braves[0].hunt_animal.hunters == 1, "every animal counts its hunters")
	check(_until(w, 150.0, func() -> bool: return w.tribes[0].hunt_meat_delivered == 3),
		"all three come home, although they fled out of the area (%d)" % w.tribes[0].hunt_meat_delivered)
	var idle: Callable = func() -> bool:
		return braves[0].state == Unit.State.IDLE and braves[1].state == Unit.State.IDLE
	check(_until(w, 40.0, idle), "then the braves stand idle")
	check(not (braves[0] as Brave).has_hunt_area(), "the order is over")
	check(far[0].is_alive() and far[1].is_alive(), "a herd elsewhere is left alone")
	check(herd[0].hunters == 0 and far[0].hunters == 0, "no hunter is left counted")
	_free(w)


func test_an_area_hunt_goes_on_while_everyone_has_meat() -> void:
	# User spec 2026-12-22: no pause any more, spare meat renews the oldest hunt buff.
	var w: Dictionary = _world()
	_site(w, Vector2i(40, 64))
	_people(w, 1)   # 6 people: one meat covers them
	var herd: Array[Animal] = _herd(w, 4, Vector2i(64, 64))
	var braves: Array[Unit] = _braves(w, 3, Vector2i(54, 64))
	var t: Tribe = w.tribes[0]
	check(w.tc.order_hunt_area(braves, Rect2(58.0, 58.0, 16.0, 14.0)) == 3, "all three take the order")
	check(braves.all(func(b: Unit) -> bool: return b.hunt_animal != null), "and all three go at once")
	check(_until(w, 120.0, func() -> bool: return t.hunt_meat_delivered >= 1), "the first meat")
	t.tick_meat(50.0)   # (this world does not tick its tribes)
	var before: int = t.hunt_meat_delivered
	check(t.hunt_buffs.size() == 1 and t.hunt_buffs[0] < 41.0, "everyone is covered, 40 s left")
	check(_until(w, 180.0, func() -> bool: return t.hunt_meat_delivered > before), "the hunt goes on")
	check(t.hunt_buffs.size() == 1 and is_equal_approx(t.hunt_buffs[0], Balance.MEAT_BUFF_TIME),
		"and renews the one buff (%s)" % t.hunt_buffs)
	check(_until(w, 240.0, func() -> bool: return t.hunt_meat_delivered == herd.size()),
		"until all four are brought home (%d)" % t.hunt_meat_delivered)
	var all_idle: Callable = func() -> bool:
		return braves.all(func(b: Unit) -> bool: return b.state == Unit.State.IDLE)
	check(_until(w, 60.0, all_idle), "no animal left: the order is over")
	_free(w)


func test_an_area_without_animals_is_searched_and_then_dropped() -> void:
	var w: Dictionary = _world()
	_site(w, Vector2i(40, 64))
	_people(w, 2)
	var b: Brave = _braves(w, 1, Vector2i(50, 64))[0] as Brave
	check(b.order_hunt_area(Rect2(66.0, 58.0, 12.0, 12.0), PackedVector2Array(), PackedInt32Array()),
		"taken without an animal in sight")
	check(_until(w, 30.0, func() -> bool: return b.state == Unit.State.IDLE), "it gives up")
	check(_flat(b.position - _at(w, Vector2i(72, 64))) < 3.0, "after a look at the middle of the area")
	_free(w)


func test_an_area_in_the_water_does_not_hold_the_brave() -> void:
	var w: Dictionary = _world()
	for z in range(50, 78):
		for x in range(76, 100):
			w.td.heights[z * (w.td.size + 1) + x] = 0.0
	w.nav.update_region(Rect2i(70, 45, 40, 40))
	_people(w, 2)
	var b: Brave = _braves(w, 1, Vector2i(66, 64))[0] as Brave
	b.order_hunt_area(Rect2(80.0, 56.0, 14.0, 14.0), PackedVector2Array(), PackedInt32Array())
	check(_until(w, 40.0, func() -> bool: return b.state == Unit.State.IDLE),
		"the middle cannot be reached: the hunt ends")
	_free(w)


func test_any_other_order_ends_the_area_hunt_and_shift_waits_for_it() -> void:
	var w: Dictionary = _world()
	_site(w, Vector2i(40, 64))
	_people(w, 4)
	var herd: Array[Animal] = _herd(w, 1, Vector2i(62, 64))
	var b: Brave = _braves(w, 1, Vector2i(54, 64))[0] as Brave
	w.tc.order_hunt_area([b] as Array[Unit], Rect2(56.0, 58.0, 14.0, 14.0))
	b.order_move(_at(w, Vector2i(50, 80)), true)
	check(b.state == Unit.State.HUNT and b.order_queue.size() == 1, "a Shift move waits behind the hunt")
	check(_until(w, 90.0, func() -> bool: return b.state == Unit.State.MOVE),
		"and comes once the area is hunted out")
	check(not herd[0].is_alive() and w.tribes[0].hunt_meat_delivered == 1, "with the prey brought home first")
	_herd(w, 1, Vector2i(62, 64))
	w.tc.order_hunt_area([b] as Array[Unit], Rect2(56.0, 58.0, 14.0, 14.0))
	b.order_move(_at(w, Vector2i(50, 80)))
	check(b.state == Unit.State.MOVE and not b.has_hunt_area() and b.hunt_animal == null,
		"a plain move drops the order")
	_free(w)


func test_an_accepted_order_rings_the_animal() -> void:
	var w: Dictionary = _world()
	var herd: Array[Animal] = _herd(w, 2, Vector2i(64, 64))
	var ring: TreeMarkRenderer = TreeMarkRenderer.new()
	ring._ready()
	ring.flash_animals(herd)
	ring.flash_animals([herd[0]] as Array[Animal])
	check(ring.active_marks() == 2, "one ring per animal, a second order restarts it")
	herd[0].position += Vector3(3, 0, 0)
	ring.advance(0.01)
	check((ring._marks[0][0] as Vector3).is_equal_approx(
		herd[0].position + TreeMarkRenderer.ANIMAL_RING_LIFT), "the ring runs along")
	AnimalHarm.hurt(herd[1], 999)
	ring.flash_animals([herd[1]] as Array[Animal])
	ring.advance(TreeMarkRenderer.TOTAL_TIME)
	check(ring.active_marks() == 0, "it blinks and is gone, a dead animal gets none")
	ring.free()
	_free(w)


# --- Save game (stage 6) ------------------------------------------------------------------

func _snapshot_ctx(w: Dictionary) -> SnapshotContext:
	var ctx: SnapshotContext = SnapshotContext.new()
	ctx.terrain_data = w.td
	ctx.nav_grid = w.nav
	ctx.tribes = w.tribes
	ctx.unit_manager = w.um
	ctx.building_manager = w.bm
	ctx.tree_manager = w.tm
	ctx.wood_pile_manager = w.wpm
	ctx.match_config = MatchConfig.skirmish(1)
	ctx.animals = w.am
	return ctx


func test_hunt_prey_and_area_survive_saving() -> void:
	var w: Dictionary = _world()
	_site(w, Vector2i(40, 64))
	_people(w, 5)
	var herd: Array[Animal] = _herd(w, 4, Vector2i(66, 64))
	var b: Array[Unit] = _braves(w, 3, Vector2i(56, 60))
	var war: Unit = w.um.spawn_unit(WARRIOR_SCENE, 0, _at(w, Vector2i(56, 70)))
	var area: Rect2 = Rect2(60.0, 58.0, 16.0, 14.0)
	w.tc.order_hunt_area([b[0], b[1]] as Array[Unit], area)
	b[2].order_attack_animal(herd[3])
	war.order_attack_animal(herd[3])
	(b[1] as Brave)._on_hunt_kill(b[1].hunt_animal)   # prey in hand
	var data: Dictionary = GameSnapshot.capture(_snapshot_ctx(w))
	var quarry: int = b[0].hunt_animal.id
	var fourth: int = herd[3].id
	_free(w)

	var w2: Dictionary = _world()
	var restored: Dictionary = GameSnapshot.apply(data, _snapshot_ctx(w2))
	w2.am.load_state(data["animals"])
	GameSnapshot.restore_hunts(data, restored["units"])
	var u: Array = restored["units"].slice(30)   # behind the hut people
	check(u.size() == 4 and not u.has(null), "all units are back")
	var a: Brave = u[0] as Brave
	check(a.state == Unit.State.HUNT and a.hunt_animal != null and a.hunt_animal.id == quarry
		and a.hunt_area == area and a.hunt_area_herds.size() == 1, "hunter with its quarry and area")
	var p: Brave = u[1] as Brave
	check(p.state == Unit.State.HUNT and p.hunt_prey and p.has_hunt_area(), "the prey is still in hand")
	check((u[2] as Unit).hunt_animal != null and u[2].hunt_animal.id == fourth
		and not (u[2] as Brave).has_hunt_area(), "a single hunt")
	check((u[3] as Unit).state == Unit.State.HUNT and u[3].hunt_animal.id == fourth, "a warrior's attack")
	var was: PackedStringArray = GameSnapshot.fingerprint(data)
	var now: PackedStringArray = GameSnapshot.fingerprint(GameSnapshot.capture(_snapshot_ctx(w2)))
	check(now == was, "saved again it is the same")
	check(_until(w2, 40.0, func() -> bool: return w2.tribes[0].hunt_meat_delivered >= 1),
		"the prey comes home after loading")
	_free(w2)


func test_the_click_layer_matches() -> void:
	check(SelectionManager.ANIMAL_MASK == AnimalManager.COLLISION_LAYER,
		"the right-click looks on the animals' layer")
	check(AnimalHarm.visible_to(0, Vector3.ZERO), "without fog everything is in sight")


## Stage 4: the prey becomes the breeding buff the moment it is handed in.
func test_the_prey_becomes_the_hunt_buff() -> void:
	var w: Dictionary = _world()
	_site(w, Vector2i(56, 64))
	var hut: Hut = w.bm.place(HUT_SCENE, w.tribes[0], Vector2i(40, 90), 0, true) as Hut
	hut.manual_crew_override = 2
	for i in range(2):
		hut.admit_crew(w.um.spawn_unit(BRAVE_SCENE, 0, hut.center_world()))
	var monkey: Animal = w.am.add_animal(Animal.Kind.MONKEY, _at(w, Vector2i(70, 64)))
	var b: Brave = w.um.spawn_unit(BRAVE_SCENE, 0, _at(w, Vector2i(68, 64))) as Brave
	b.order_attack_animal(monkey)
	check(_until(w, 30.0, func() -> bool: return b.hunt_prey), "the monkey is caught")
	check(w.tribes[0].hunt_buffs.is_empty(), "no buff on the way home")
	check(_until(w, 30.0, func() -> bool: return w.tribes[0].hunt_buffs.size() == 1), "handed in: a buff")
	check(is_equal_approx(w.tribes[0].meat_breeding_bonus, 0.25), "+25 %% for the hut people (%.2f)" % \
		w.tribes[0].meat_breeding_bonus)
	_free(w)


func _flat(v: Vector3) -> float:
	return Vector2(v.x, v.z).length()
