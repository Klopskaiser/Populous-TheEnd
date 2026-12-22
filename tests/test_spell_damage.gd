extends TestBase

## Damage spells against golems, vehicles and animals (user spec 2026-12-22): the swarm (10 a second,
## animals count as enemies, no harm to vehicles), lava once a second (golems 40) measured at the body,
## the tornado's damage to golems, area spells at the golem's hit circle and the longer cast range.

const BRAVE_SCENE: PackedScene = preload("res://scenes/units/brave.tscn")
const SHAMAN_SCENE: PackedScene = preload("res://scenes/units/shaman.tscn")
const GOLEM_SCENE: PackedScene = preload("res://scenes/units/golem.tscn")
const CANNON_TANK: PackedScene = preload("res://scenes/units/steam_tank_cannon.tscn")
const FIRE_RAM_SCENE: PackedScene = preload("res://scenes/units/fire_ram.tscn")
const SIEGE_SCENE: PackedScene = preload("res://scenes/units/siege_engine.tscn")
const TICK: float = 0.05




func _flat(h: float = 5.0) -> TerrainData:
	var td: TerrainData = TerrainData.new()
	for i in range(td.heights.size()):
		td.heights[i] = h
	return td


func _world() -> Dictionary:
	var td: TerrainData = _flat()
	var nav: NavGrid = NavGrid.new(td)
	var t0: Tribe = Tribe.new(0)
	var t1: Tribe = Tribe.new(1)
	var tm: TreeManager = TreeManager.new()
	tm.setup(td, nav)
	var wpm: WoodPileManager = WoodPileManager.new()
	wpm.setup(td)
	var um: UnitManager = UnitManager.new()
	um.setup(td, nav, [t0, t1] as Array[Tribe], tm, wpm)
	var bm: BuildingManager = BuildingManager.new()
	bm.setup(td, nav, um, wpm)
	um.building_manager = bm
	var ctx: SpellContext = SpellContext.new()
	ctx.terrain_data = td
	ctx.nav_grid = nav
	ctx.unit_manager = um
	ctx.building_manager = bm
	ctx.tree_manager = tm
	ctx.wood_pile_manager = wpm
	var am: AnimalManager = AnimalManager.new()
	am.setup(td, nav, um, bm, tm, 4242)
	return {"td": td, "nav": nav, "t0": t0, "t1": t1, "tm": tm, "wpm": wpm, "um": um,
		"bm": bm, "ctx": ctx, "am": am}


func _free(w: Dictionary) -> void:
	w.am.free()
	w.bm.free()
	w.um.free()
	w.wpm.free()
	w.tm.free()


## An animal at `at` with 1000 hit points, so every hit shows in full.
func _beast(w: Dictionary, at: Vector3) -> Animal:
	var a: Animal = w.am.add_animal(Animal.Kind.DEER, at)
	a.max_health = 1000
	a.health = 1000
	return a


func _golem(w: Dictionary, at: Vector3, height: float = 0.0, tribe_id: int = 1) -> Golem:
	var g: Golem = w.um.spawn_unit(GOLEM_SCENE, tribe_id, at) as Golem
	while g.height_m() < height and not g.is_full_size():
		g._credit_kill()
	g._stretch_queued = false
	g.snap_shown_size()
	g.max_health = 100000
	g.health = 100000
	return g


## Lava contact checks every 0,25 s for `seconds`, with the burn ticking in between.
func _bathe(u: Unit, seconds: float, source = null) -> void:
	for i in range(int(round(seconds / 0.25))):
		u.lava_contact(u.position, source)
		for k in range(5):
			u._tick_burning(0.05)


# --- Swarm -----------------------------------------------------------------------------------------

func test_swarm_stings_for_ten_a_second_but_no_vehicle() -> void:
	var w: Dictionary = _world()
	var at: Vector3 = Vector3(40, 5, 40)
	var shaman: Unit = w.um.spawn_unit(SHAMAN_SCENE, 1, at)
	var tank: SteamTank = w.um.spawn_unit(CANNON_TANK, 1, at + Vector3(1, 0, 0)) as SteamTank
	var big: Golem = _golem(w, at + Vector3(12, 0, 0), 80.0)
	check(big.hit_radius() > 10.0, "setup: the giant's body reaches in (%.1f m)" % big.hit_radius())
	w.um.tick(TICK)
	var cloud: SwarmCloud = SwarmCloud.new()
	cloud.setup(0, at, w.um, w.td)
	var tank_hp: int = tank.health
	for i in range(int(Balance.SWARM_LIFETIME)):
		cloud._sting_nearby()
	check(shaman.max_health - shaman.health == 100, "ten stings cost 100 (%d)" % (shaman.max_health - shaman.health))
	check(tank.health == tank_hp, "the steam tank is unharmed")
	check(100000 - big.health == 100, "a giant is stung at her body")
	cloud.free()
	_free(w)


func test_swarm_heads_for_animals_and_scares_them() -> void:
	var w: Dictionary = _world()
	for i in range(4):
		_beast(w, Vector3(47 + 0.5 * i, 5, 40))
	w.um.tick(TICK)
	var c: Vector3 = SwarmCloud.find_crowd(w.um, Vector3(40, 5, 40))
	check(c != Vector3.INF and c.x > 46.5, "a herd is a crowd it heads for (%s)" % str(c))
	var plague: Animal = _beast(w, Vector3(60.5, 5, 60.5))
	w.am.make_plague(plague)
	AnimalHarm.damage_in_radius(plague.position, 1.0, 1)
	check(plague.state != Animal.State.FLEE, "a plague animal stands its ground when hurt")
	var cloud: SwarmCloud = SwarmCloud.new()
	cloud.setup(0, plague.position + Vector3(1, 0, 0), w.um, w.td)
	cloud._panic_nearby()
	check(plague.state == Animal.State.FLEE and plague.target.x < plague.position.x, "but it runs from the swarm")
	cloud.free()
	_free(w)


# --- Lava ------------------------------------------------------------------------------------------

func test_lava_hits_once_a_second_and_golems_harder() -> void:
	var w: Dictionary = _world()
	var shaman: Unit = w.um.spawn_unit(SHAMAN_SCENE, 1, Vector3(40, 5, 40))
	shaman.max_health = 1000
	shaman.health = 1000
	_bathe(shaman, 5.0)
	check(shaman.health == 1000 - 5 * 20, "5 s in lava: five hits of 20 and no burn on top (%d)" % (1000 - shaman.health))
	for i in range(100):
		shaman._tick_burning(0.05)
	check(absi(1000 - shaman.health - 160) <= 7, "out of it the burn runs its course, about 60 more (%d)" % (1000 - shaman.health))
	var g: Golem = _golem(w, Vector3(60, 5, 60))
	_bathe(g, 10.0)
	check(g.health == 100000 - 400, "the golem loses 40 a second, without a limit (%d)" % (100000 - g.health))
	var full: Golem = _golem(w, Vector3(90, 5, 90), 100.0)
	check(full.is_hardened(), "setup: hardened")
	_bathe(full, 3.0)
	check(full.health == 100000 - 120, "the hardened one too")
	_free(w)


func test_fire_resistance_still_caps_the_lava() -> void:
	var w: Dictionary = _world()
	var brave: Unit = w.um.spawn_unit(BRAVE_SCENE, 1, Vector3(40, 5, 40))
	brave.apply_buff(Unit.BUFF_FIRE_RESIST, 60.0)
	check(brave.is_fire_resistant(), "setup: fire resistant")
	_bathe(brave, 3.0)
	check(brave.max_health - brave.health == 20 + 5 + 5, "20 at the first touch, then 5 a second (%d)" % (brave.max_health - brave.health))
	_free(w)


func test_lava_touches_the_body_of_golems_and_vehicles() -> void:
	var w: Dictionary = _world()
	var lava: Vector3 = Vector3(40, 5, 40)
	var brave: Unit = w.um.spawn_unit(BRAVE_SCENE, 1, lava + Vector3(0, 0, 2.5))
	var big: Golem = _golem(w, lava + Vector3(9, 0, 0), 60.0)
	var far: Golem = _golem(w, lava + Vector3(0, 0, -40), 60.0)
	var tank: SteamTank = w.um.spawn_unit(CANNON_TANK, 1, lava + Vector3(-3.5, 0, 0)) as SteamTank
	tank._heading = Vector3(1, 0, 0)   # nose toward the lava: 3,5 - 1,85 m < 2 m
	var side: SteamTank = w.um.spawn_unit(CANNON_TANK, 1, lava + Vector3(0, 0, -3.5)) as SteamTank
	side._heading = Vector3(1, 0, 0)   # broadside: 3,5 - 1,3 m > 2 m
	w.um.tick(TICK)
	LavaCommon.ignite_all(w.um, lava, 2.0, null)
	check(big.is_burning(), "the golem's body reaches into the lava, her middle does not")
	check(not far.is_burning(), "one farther off is untouched")
	check(tank.health < tank.max_health, "the tank's nose stands in it")
	check(side.health == side.max_health, "the other tank's flank does not")
	check(not brave.is_burning(), "a brave still counts by the point he stands on")
	var g2: Golem = _golem(w, Vector3(80, 5, 43.0), 20.0)
	var flow: LavaFlow = LavaFlow.new()
	flow.setup(Vector3(80, 5, 40), Vector3(1, 0, 0), w.um, w.td)
	for i in range(12):
		flow.tick(0.1)
	check(g2.hit_radius() > 2.3 and g2.is_burning(), "a lava stream touches the body as well (%.1f m)" % g2.hit_radius())
	flow.free()
	_free(w)


func test_lava_costs_a_vehicle_at_most_one_hit_a_second() -> void:
	var w: Dictionary = _world()
	var ram: FireRam = w.um.spawn_unit(FIRE_RAM_SCENE, 1, Vector3(40, 5, 40)) as FireRam
	for i in range(4):
		ram.lava_contact(ram.position)   # the volcano's vent: no source, checked every 0,2 s
	check(ram._fire_hits == 1, "several checks within a second: one life (%d)" % ram._fire_hits)
	ram._lava_wait = 0.0
	var pool: Node3D = Node3D.new()
	var other: Node3D = Node3D.new()
	ram.lava_contact(ram.position, pool)
	check(ram._fire_hits == 2, "a second later the next one")
	ram._lava_wait = 0.0
	ram.lava_contact(ram.position, pool)
	check(ram._fire_hits == 2 and ram._lava_wait <= 0.0, "the same puddle costs only one, and blocks no other lava")
	ram.lava_contact(ram.position, other)
	check(ram.state == Unit.State.DEAD, "a third lava destroys the ram")
	pool.free()
	other.free()
	_free(w)


# --- Tornado ---------------------------------------------------------------------------------------

func test_tornado_batters_golems_it_touches() -> void:
	var w: Dictionary = _world()
	var at: Vector3 = Vector3(64, 5, 64)
	var near: Golem = _golem(w, at + Vector3(9, 0, 0), 60.0)
	var full: Golem = _golem(w, at + Vector3(0, 0, 10), 100.0)
	var far: Golem = _golem(w, at + Vector3(-5, 0, 0))
	check(near.hit_radius() > 7.0 and not near.is_hardened() and full.is_hardened(), "setup")
	var results: Array[int] = []
	for spell: Spell in [TornadoSpell.new(), SupertornadoSpell.new()]:
		near.health = 100000
		check(spell.execute(w.t0, at, w.ctx), "setup: cast")
		var vortex: TornadoVortex = w.um.projectiles[0]
		w.um.projectiles.clear()
		vortex._redirect = 999.0
		for i in range(80):   # 4 s
			vortex._life = vortex.lifetime   # stays parked on the cast point
			vortex.tick(TICK)
		results.append(100000 - near.health)
	check(absi(results[0] - 80) <= 4, "the tornado: 20 a second (%d in 4 s)" % results[0])
	check(absi(results[1] - 120) <= 6, "the big funnel: 30 a second (%d in 4 s)" % results[1])
	check(full.health == 100000, "a hardened golem shrugs it off")
	check(near.state != Unit.State.THROWN, "and nobody whirls her up")
	check(far.hit_radius() < 1.0, "(a small one 5 m off)")
	_free(w)


# --- Area spells at the hit circle, cast range ---------------------------------------------------

func test_fireball_and_firestorm_hit_a_golems_body() -> void:
	var w: Dictionary = _world()
	var at: Vector3 = Vector3(64, 5, 64)
	var g: Golem = _golem(w, at, 60.0)
	w.um.tick(TICK)
	var bolt: FireballBolt = FireballBolt.new()
	bolt.setup(0, at, at + Vector3(g.hit_radius() + 0.5, 0, 0), null, w.um, w.td)
	bolt._explode()
	check(100000 - g.health == Balance.FIREBALL_DIRECT_DAMAGE, "half a metre beside her body: a direct hit")
	g.health = 100000
	bolt.target_pos = at + Vector3(g.hit_radius() + 2.5, 0, 0)
	bolt._explode()
	check(100000 - g.health == Balance.FIREBALL_SPLASH_DAMAGE, "2,5 m beside it: the splash")
	g.health = 100000
	bolt.target_pos = at + Vector3(g.hit_radius() + 3.2, 0, 0)
	bolt._explode()
	check(g.health == 100000, "beyond the splash radius nothing")
	bolt.free()
	# Aimed at her, the ball bursts at her body, not in the middle.
	var chase: FireballBolt = FireballBolt.new()
	chase.setup(0, at + Vector3(15, 0, 0), at, null, w.um, w.td)
	chase.chase_target = g
	for i in range(100):
		if not chase.done:
			chase.tick(TICK)
	check(chase.done and g.health == 100000 - Balance.FIREBALL_DIRECT_DAMAGE
		and absf(chase.target_pos.x - at.x - g.hit_radius()) < 0.1, "a ball aimed at her bursts at her hit circle")
	chase.free()
	# The whole rain falls on a giant.
	g.health = 100000
	check(FirestormSpell.new().execute(w.t0, at, w.ctx), "setup: firestorm")
	for i in range(480):
		w.um.tick(TICK)
	var lost: int = 100000 - g.health
	print("    Feuerregen auf 60-m-Golemin (Einschlaege und Kontakt, ohne Brand): %d" % lost)
	check(lost > 900, "nearly every stone strikes her (%d)" % lost)
	_free(w)


func test_cast_range_counts_to_the_golems_hit_circle() -> void:
	var w: Dictionary = _world()
	var g: Golem = _golem(w, Vector3(64, 5, 64), 60.0)
	var r: float = g.hit_radius()
	var shaman: Shaman = w.um.spawn_unit(SHAMAN_SCENE, 0, Vector3(64, 5, 64)) as Shaman
	w.t0.shaman = shaman
	var spell: FireballSpell = FireballSpell.new()
	spell.charges = 1
	shaman.position = g.position + Vector3(r + spell.cast_range - 0.5, 0, 0)
	check(shaman.order_cast(spell, g.position, w.ctx), "setup: the order")
	for i in range(60):
		shaman.tick(TICK)
	check(spell.charges == 0 and absf(shaman.position.x - g.position.x - r - spell.cast_range + 0.5) < 0.1,
		"she casts from where she stands, %.1f m from the golem's middle" % (r + spell.cast_range - 0.5))
	spell.charges = 1
	shaman.position = g.position + Vector3(r + spell.cast_range + 6.0, 0, 0)
	check(shaman.order_cast(spell, g.position, w.ctx, g), "setup: locked onto her from farther off")
	for i in range(200):
		shaman.tick(TICK)
	var d: float = shaman.position.x - g.position.x - r
	check(spell.charges == 0 and d < spell.cast_range + 0.1 and d > spell.cast_range * 0.7,
		"she walks only until her body is in range (%.1f m)" % d)
	var flat: FlattenSpell = FlattenSpell.new()
	check(shaman.aimed_golem(g.position, flat, null, w.ctx) == null, "terrain spells keep their plain range")
	check(shaman.aimed_golem(g.position + Vector3(r + 1.0, 0, 0), spell, null, w.ctx) == null,
		"beside her body it is the plain range too")
	_free(w)
