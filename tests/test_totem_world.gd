extends TestBase

## Headless tests for the volcano world (user spec 2026-12-10): the map "Vulkanwelt"
## with its own look, the indestructible Totem that takes sacrifices, and TotemWorld
## (a clock per tribe, volcanoes creeping up on the settlement without a sacrifice,
## the restless middle that is levelled again, the AI's own sacrifice, save state).

const TICK: float = 0.1
const MAX_TICKS: int = 4000

const TOTEM_SCENE: PackedScene = preload("res://scenes/buildings/totem.tscn")
const HUT_SCENE: PackedScene = preload("res://scenes/buildings/hut.tscn")
const BRAVE_SCENE: PackedScene = preload("res://scenes/units/brave.tscn")

const ANCHORS: Array[Vector2i] = [Vector2i(36, 64), Vector2i(92, 64)]
## Where the test world puts each totem (next to its base; on the real map it stands
## at the plain's edge, MapGenerator.volcano_totem_site).
const TOTEM_OFFSET: Vector2i = Vector2i(8, -3)


func _flat_terrain(h: float = MapGenerator.VOLC_CENTER_HEIGHT) -> TerrainData:
	var td: TerrainData = TerrainData.new()
	for i in range(td.heights.size()):
		td.heights[i] = h
	return td


## Two tribes on flat ground, each with a hut and a totem; TotemWorld on top.
func _make_world() -> Dictionary:
	var td: TerrainData = _flat_terrain()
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
	var ctx: SpellContext = SpellContext.new()
	ctx.terrain_data = td
	ctx.nav_grid = nav
	ctx.unit_manager = um
	ctx.building_manager = bm
	ctx.tree_manager = tm
	ctx.wood_pile_manager = wpm
	tc.spell_context = ctx
	var totems: Array[Totem] = []
	for tribe in tribes:
		bm.place(HUT_SCENE, tribe, ANCHORS[tribe.id] + Vector2i(-8, -3), 0, true)
		totems.append(bm.place(TOTEM_SCENE, tribe,
			ANCHORS[tribe.id] + TOTEM_OFFSET, 0, true) as Totem)
	var world: TotemWorld = TotemWorld.new()
	world.setup(tribes, um, bm, tc, ctx, ANCHORS, 4711)
	return {"td": td, "nav": nav, "tribes": tribes, "unit_manager": um,
		"building_manager": bm, "tree_manager": tm, "wood_pile_manager": wpm,
		"commands": tc, "ctx": ctx, "totems": totems, "world": world}


func _free_world(w: Dictionary) -> void:
	w.world.free()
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
	w.world.tick(TICK)


## Only the clocks (no unit or projectile ticks): `seconds` of world time.
func _run_clock(w: Dictionary, seconds: float) -> void:
	for i in range(int(round(seconds / TICK))):
		w.world.tick(TICK)


func _spawn_braves(w: Dictionary, tribe_id: int, count: int) -> Array[Unit]:
	var braves: Array[Unit] = []
	for i in range(count):
		braves.append(w.unit_manager.spawn_unit(BRAVE_SCENE, tribe_id,
			w.nav.cell_to_world(ANCHORS[tribe_id] + Vector2i(i, 7))))
	return braves


## Sends one brave of the tribe into its totem and ticks until it is gone.
func _sacrifice(w: Dictionary, tribe_id: int) -> int:
	var tribe: Tribe = w.tribes[tribe_id]
	var braves: Array[Unit] = _spawn_braves(w, tribe_id, 1)
	w.commands.order_train(w.totems[tribe_id], braves)
	var before: int = tribe.totem_sacrifices
	var ticks: int = 0
	while tribe.totem_sacrifices == before and ticks < MAX_TICKS:
		_tick_world(w)
		ticks += 1
	return ticks


## Records TotemWorld.erupted: [tribe id, position] per eruption.
func _watch_eruptions(w: Dictionary) -> Array:
	var log: Array = []
	w.world.erupted.connect(func(id: int, at: Vector3) -> void: log.append([id, at]))
	return log


func _for_tribe(log: Array, tribe_id: int) -> Array:
	return log.filter(func(e: Array) -> bool: return e[0] == tribe_id)


# --- The map -------------------------------------------------------------------------

func test_map_is_registered() -> void:
	var id: String = MapGenerator.VOLCANO_WORLD
	check(id in MapGenerator.map_ids(), "the volcano world is on the map list")
	check(MapGenerator.display_name(id) == "Vulkanwelt", "named in German")
	check(MapGenerator.map_size(id) == 2 * MapGenerator.STANDARD_SIZE, "twice the standard size")
	check(MapGenerator.has_totems(id), "it runs the totem rules")
	check(not MapGenerator.has_totems("island"), "the island does not")
	check(MainMenu._map_description(id) != "", "the menu describes it")


func test_map_shape() -> void:
	var td: TerrainData = MapGenerator.create_terrain(MapGenerator.VOLCANO_WORLD, 1337)
	var nav: NavGrid = NavGrid.new(td)
	var c: Vector2 = MapGenerator.volcano_center(td)
	var r: float = MapGenerator.volcano_center_radius(td)
	check(r > 20.0 and r < 40.0, "the middle is a plain of about 29 m radius (%.1f)" % r)
	# The ash plain is dead flat.
	var lo: float = INF
	var hi: float = -INF
	for i in range(64):
		var a: float = TAU * float(i) / 64.0
		for f in [0.0, 0.5, 0.95]:
			var h: float = td.get_height(c.x + cos(a) * r * f, c.y + sin(a) * r * f)
			lo = minf(lo, h)
			hi = maxf(hi, h)
	check_near(lo, MapGenerator.VOLC_CENTER_HEIGHT, "the plain lies at its height", 0.01)
	check_near(hi, MapGenerator.VOLC_CENTER_HEIGHT, "all of it", 0.01)
	# Four bases on dry, walkable, fairly level ground, far from each other.
	var anchors: Array[Vector2i] = MapGenerator.spawn_anchors(td, MapGenerator.VOLCANO_WORLD, 4)
	check(anchors.size() == 4, "four base anchors")
	for i in range(anchors.size()):
		var a: Vector2i = anchors[i]
		check(nav.is_cell_walkable(a), "anchor %d is walkable" % i)
		check(td.cell_height(a) > TerrainData.SEA_LEVEL + 1.0, "anchor %d is dry land" % i)
		var span_lo: float = INF
		var span_hi: float = -INF
		for dz in range(-12, 13):
			for dx in range(-12, 13):
				var h: float = td.cell_height(a + Vector2i(dx, dz))
				span_lo = minf(span_lo, h)
				span_hi = maxf(span_hi, h)
		check(span_hi - span_lo < 1.0, "the ground around anchor %d is level (%.2f)" % [i, span_hi - span_lo])
		for j in range(i):
			check(Vector2(a - anchors[j]).length() > 100.0, "anchors %d and %d are far apart" % [i, j])
		check(not nav.find_path(nav.cell_to_world(a), Vector3(c.x, 0.0, c.y)).is_empty(),
			"anchor %d reaches the middle on foot" % i)
	# Sea all around the continent, and the four lakes.
	var rim: float = td.rim_radius()
	var wet: int = 0
	for i in range(32):
		var a: float = TAU * float(i) / 32.0
		if td.get_height(c.x + cos(a) * (rim - 4.0), c.y + sin(a) * (rim - 4.0)) < TerrainData.SEA_LEVEL:
			wet += 1
	check(wet == 32, "the sea runs around the whole rim (%d/32)" % wet)
	for a in [PI * 0.25, PI * 0.75, PI * 1.25, PI * 1.75]:
		var lake: Vector2 = c + Vector2(cos(a), sin(a)) * float(td.size) * MapGenerator.VOLC_LAKE_D_F
		check(td.get_height(lake.x, lake.y) < TerrainData.SEA_LEVEL, "a lake lies on each diagonal")


func test_look() -> void:
	var plain: WorldLook = WorldLook.for_map("island")
	check(plain.water_deep == Terrain.COLOR_WATER, "other maps keep the blue sea")
	check(plain.sky_texture == "" and plain.water_tint_texture == "", "and the plain starfield")
	check(plain.minimap_water == Minimap.COLOR_WATER, "and the blue minimap water")
	var look: WorldLook = WorldLook.for_map(MapGenerator.VOLCANO_WORLD)
	check(look.water_deep.r > 0.15 and look.water_deep.b < 0.05, "the volcano world's sea is red")
	check(look.minimap_water.r > look.minimap_water.b * 3.0, "on the minimap too")
	check(AssetLibrary.texture(look.water_tint_texture) != null, "the blood water texture exists")
	check(AssetLibrary.texture(look.sky_texture) != null, "the nebula sky texture exists")
	var water: Color = Minimap.height_to_color(TerrainData.SEA_LEVEL - 1.0,
		look.minimap_water, look.minimap_water_deep)
	check(water.r > water.b, "Minimap.height_to_color takes the map's water colours")
	check(Minimap.height_to_color(TerrainData.SEA_LEVEL - 1.0).b > 0.3, "the default stays blue")
	# The sky material is shared by all matches: a plain look resets every uniform.
	var mat: ShaderMaterial = ShaderMaterial.new()
	mat.shader = load("res://shaders/starfield.gdshader")
	look.apply_sky(mat)
	check(mat.get_shader_parameter("use_nebula_tex") == true, "the nebula is switched on")
	check(mat.get_shader_parameter("nebula_tex") != null, "with its panorama")
	plain.apply_sky(mat)
	check(mat.get_shader_parameter("use_nebula_tex") == false, "a plain map switches it off again")
	check(mat.get_shader_parameter("sky_top") == null, "and returns to the shader's defaults")


# --- The totem -----------------------------------------------------------------------

func test_totem_numbers() -> void:
	var t: Totem = TOTEM_SCENE.instantiate() as Totem
	check(t.display_name() == "Totem", "named")
	check(t.footprint == Balance.TOTEM_FOOTPRINT, "footprint from Balance")
	check(t.wood_cost == 0, "costs nothing: nobody builds it")
	check(t.produces == null, "nobody comes out")
	check_near(t.training_mana_rate(), 0.0, "the sacrifice costs no mana")
	check(not t.is_attackable(), "no attack target for anybody")
	t.free()
	for e in Sidebar.default_build_entries():
		check(e.id != &"totem", "not in the build menu")


func test_totem_is_indestructible() -> void:
	var w: Dictionary = _make_world()
	var totem: Totem = w.totems[0]
	var hp: int = totem.health
	totem.take_damage(100000)
	totem.apply_destruction_stages(3)
	for i in range(200):
		totem.add_lava_contact(1.0)
		w.building_manager.tick(TICK)
	check(totem.health == hp and totem.is_usable(), "damage, spell stages and lava do nothing")
	check(not w.commands.demolish_building(w.tribes[0], totem), "it cannot be torn down")
	check(not totem.demolishing, "no demolition started")
	# A volcano right under it: the foundation breaks, the totem stays.
	var c: Vector3 = totem.center_world()
	var plan: Dictionary = VolcanoSpell.cone_targets(w.td, Vector2(c.x + 3.0, c.z))
	var idx: PackedInt32Array = plan.indices
	for i in range(idx.size()):
		w.td.heights[idx[i]] = plan.targets[i]
	w.ctx.apply_terrain_change(plan.rect)
	check(is_instance_valid(totem) and totem.health == hp and not totem._destroyed,
		"a broken foundation does not shatter it")
	# The hut next to a second cone is not so lucky (the rule itself still works).
	var hut: Building = null
	for b in w.tribes[0].buildings:
		if b is Hut:
			hut = b
	var hc: Vector3 = hut.center_world()
	plan = VolcanoSpell.cone_targets(w.td, Vector2(hc.x + 3.0, hc.z))
	idx = plan.indices
	for i in range(idx.size()):
		w.td.heights[idx[i]] = plan.targets[i]
	w.ctx.apply_terrain_change(plan.rect)
	check(hut.health <= 0, "an ordinary building bursts on such ground")
	_free_world(w)


func test_totem_goes_down_with_its_tribe() -> void:
	var w: Dictionary = _make_world()
	var totem: Totem = w.totems[1]
	w.tribes[1].eliminate()
	check(totem._destroyed, "an eliminated tribe's totem sinks with everything else")
	check(w.world.totem_of(w.tribes[1]) == null, "the world no longer finds it")
	_free_world(w)


func test_sacrifice_takes_the_follower() -> void:
	var w: Dictionary = _make_world()
	var tribe: Tribe = w.tribes[0]
	var braves: Array[Unit] = _spawn_braves(w, 0, 3)
	var mana: float = tribe.mana
	w.commands.order_train(w.totems[0], [braves[0]] as Array[Unit])
	var ticks: int = 0
	while tribe.totem_sacrifices == 0 and ticks < MAX_TICKS:
		_tick_world(w)
		ticks += 1
	check(tribe.totem_sacrifices == 1, "the sacrifice was counted (after %d ticks)" % ticks)
	# 2026-12-12: it counts as he walks in; he stays inside for the 3:50.
	check(w.totems[0].trainee == braves[0], "counted the moment he is inside")
	check_near(w.totems[0].sacrifice_time_left(), Balance.TOTEM_SACRIFICE_TIME, "his time inside begins", 0.5)
	var inside: int = 0
	while is_instance_valid(w.totems[0].trainee) and inside < MAX_TICKS:
		_tick_world(w)
		inside += 1
	check_near(float(inside) * TICK, Balance.TOTEM_SACRIFICE_TIME, "he stays inside for 3:50", 0.5)
	check(tribe.totem_sacrifices == 1, "and is not counted twice")
	check(not is_instance_valid(braves[0]) or braves[0].is_queued_for_deletion(),
		"the follower is gone")
	check(not (braves[0] in tribe.units), "and no longer one of the tribe")
	check(is_instance_valid(braves[1]) and braves[1] in tribe.units, "the others are untouched")
	check(tribe.mana >= mana, "it cost no mana")
	check(w.tribes[1].totem_sacrifices == 0, "the other tribe's count is its own")
	_free_world(w)


func test_enemy_followers_cannot_use_a_totem() -> void:
	var w: Dictionary = _make_world()
	var foreign: Array[Unit] = _spawn_braves(w, 1, 1)
	w.commands.order_train(w.totems[0], foreign)
	check((foreign[0] as Brave).train_target == null, "a totem only takes its own tribe")
	_free_world(w)


# --- The clocks ----------------------------------------------------------------------

func test_numbers() -> void:
	check_near(Balance.TOTEM_CALM_TIME, 240.0, "about four minutes of calm")
	check(Balance.TOTEM_UNREST_INTERVAL >= 30.0, "the volcanoes come slowly")
	check(Balance.TOTEM_UNREST_START_DISTANCE > Balance.TOTEM_UNREST_MIN_DISTANCE, "and nearer over time")
	check(Balance.TOTEM_SAFE_RADIUS > VolcanoSpell.RADIUS + 3.0, "never onto a totem")
	check(Balance.TOTEM_CENTER_SMOOTH_DELAY > VolcanoSpell.DURATION + VolcanoZone.LIFETIME,
		"the middle is levelled only after the eruption is over")
	check(Balance.TOTEM_CENTER_INTERVAL_MIN
		> Balance.TOTEM_CENTER_SMOOTH_DELAY + Balance.TOTEM_CENTER_SMOOTH_DURATION,
		"and before the next one breaks out")


func test_the_world_is_calm_at_first() -> void:
	var w: Dictionary = _make_world()
	var log: Array = _watch_eruptions(w)
	check_near(w.world.calm_left(0), Balance.TOTEM_CALM_TIME, "the clock starts full")
	check(not w.world.is_unrest(0), "no unrest at the start")
	_run_clock(w, Balance.TOTEM_CALM_TIME - 5.0)
	check(not w.world.is_unrest(0), "still calm shortly before the time is up")
	check_near(w.world.calm_left(0), 5.0, "the clock ran down", 0.2)
	check(_for_tribe(log, 0).is_empty() and _for_tribe(log, 1).is_empty(),
		"no volcano near any settlement while it is calm")
	check(w.totems[0].mood == Totem.Mood.WARNING, "the totem warns in the last minute")
	_free_world(w)


func test_without_a_sacrifice_the_volcanoes_come() -> void:
	var w: Dictionary = _make_world()
	var log: Array = _watch_eruptions(w)
	var started: Array = []
	w.world.unrest_started.connect(func(id: int) -> void: started.append(id))
	_run_clock(w, Balance.TOTEM_CALM_TIME + 1.0)
	check(w.world.is_unrest(0) and w.world.is_unrest(1), "the time is up for both tribes")
	check(started.size() == 2, "the unrest was announced once per tribe")
	check(w.totems[0].mood == Totem.Mood.ANGRY, "the totem is angry")
	check(_for_tribe(log, 0).is_empty(), "the first volcano takes a moment")
	_run_clock(w, Balance.TOTEM_UNREST_FIRST_DELAY)
	check(_for_tribe(log, 0).size() == 1, "then the first one breaks out")
	check(_for_tribe(log, 1).size() == 1, "the enemy gets its own")
	# Slowly: one per interval.
	_run_clock(w, Balance.TOTEM_UNREST_INTERVAL * 3.0)
	check(_for_tribe(log, 0).size() == 4, "one more per interval (%d)" % _for_tribe(log, 0).size())
	check(w.world.eruption_count(0) == 4, "the world counts them")
	_free_world(w)


func test_volcanoes_come_nearer() -> void:
	check_near(TotemWorld.eruption_distance(0.0), Balance.TOTEM_UNREST_START_DISTANCE, "far at first")
	check_near(TotemWorld.eruption_distance(Balance.TOTEM_UNREST_APPROACH_TIME),
		Balance.TOTEM_UNREST_MIN_DISTANCE, "at the settlement in the end")
	check_near(TotemWorld.eruption_distance(Balance.TOTEM_UNREST_APPROACH_TIME * 5.0),
		Balance.TOTEM_UNREST_MIN_DISTANCE, "and no nearer than that")
	var w: Dictionary = _make_world()
	var log: Array = _watch_eruptions(w)
	_run_clock(w, Balance.TOTEM_CALM_TIME + Balance.TOTEM_UNREST_APPROACH_TIME + 30.0)
	var mine: Array = _for_tribe(log, 0)
	check(mine.size() >= 6, "a long unrest throws up many volcanoes (%d)" % mine.size())
	var centre: Vector2 = w.world.settlement_center(w.tribes[0])
	var first: float = Vector2(mine[0][1].x, mine[0][1].z).distance_to(centre)
	var last: float = Vector2(mine[-1][1].x, mine[-1][1].z).distance_to(centre)
	check(first > 40.0, "the first one stands well outside (%.1f m)" % first)
	check(last < 25.0, "the last one in the settlement (%.1f m)" % last)
	var nearer: int = 0
	for i in range(1, mine.size()):
		var a: float = Vector2(mine[i - 1][1].x, mine[i - 1][1].z).distance_to(centre)
		var b: float = Vector2(mine[i][1].x, mine[i][1].z).distance_to(centre)
		if b < a + 0.5:
			nearer += 1
	check(nearer >= mine.size() - 2, "nearly every one is nearer than the one before")
	# Never onto a totem, always on dry land inside the disc.
	for e in log:
		var p: Vector2 = Vector2(e[1].x, e[1].z)
		check(w.td.has_ground(p.x, p.y), "an eruption stands on the disc")
		for totem: Totem in w.totems:
			var tc: Vector3 = totem.center_world()
			check(Vector2(tc.x, tc.z).distance_to(p) >= Balance.TOTEM_SAFE_RADIUS - 0.01,
				"and keeps clear of every totem")
	_free_world(w)


func test_a_sacrifice_calms_the_world() -> void:
	var w: Dictionary = _make_world()
	var log: Array = _watch_eruptions(w)
	var calmed: Array = []
	w.world.sacrificed.connect(func(id: int) -> void: calmed.append(id))
	_run_clock(w, Balance.TOTEM_CALM_TIME + Balance.TOTEM_UNREST_FIRST_DELAY + 1.0)
	check(w.world.is_unrest(0) and _for_tribe(log, 0).size() == 1, "the unrest is on")
	_sacrifice(w, 0)
	_tick_world(w)
	check(calmed == [0], "the sacrifice was noticed")
	check(not w.world.is_unrest(0), "the unrest is over")
	check(w.world.calm_left(0) > Balance.TOTEM_CALM_TIME - 1.0, "the clock is wound up again")
	check_near(w.world.unrest_time(0), 0.0, "the unrest starts from the beginning next time")
	check(w.totems[0].mood == Totem.Mood.CALM, "the totem is calm")
	check(w.world.is_unrest(1), "the other tribe's unrest goes on")
	var mine: int = _for_tribe(log, 0).size()
	var theirs: int = _for_tribe(log, 1).size()
	_run_clock(w, Balance.TOTEM_UNREST_INTERVAL * 2.0)
	check(_for_tribe(log, 0).size() == mine, "no more volcanoes for the tribe that sacrificed")
	check(_for_tribe(log, 1).size() > theirs, "more for the one that did not")
	_free_world(w)


func test_a_sacrifice_in_time_keeps_it_calm() -> void:
	var w: Dictionary = _make_world()
	var log: Array = _watch_eruptions(w)
	_run_clock(w, Balance.TOTEM_CALM_TIME * 0.5)
	_sacrifice(w, 0)
	_tick_world(w)
	check(w.world.calm_left(0) > Balance.TOTEM_CALM_TIME - 1.0, "a sacrifice winds the clock up to the full time")
	_run_clock(w, Balance.TOTEM_CALM_TIME - 10.0)
	check(not w.world.is_unrest(0), "calm for another four minutes")
	check(_for_tribe(log, 0).is_empty(), "no volcano for this tribe")
	check(w.world.is_unrest(1), "while the other one's time ran out long ago")
	_free_world(w)


func test_an_eliminated_tribe_has_no_clock() -> void:
	var w: Dictionary = _make_world()
	var log: Array = _watch_eruptions(w)
	w.tribes[1].eliminate()
	_run_clock(w, Balance.TOTEM_CALM_TIME + Balance.TOTEM_UNREST_INTERVAL * 3.0)
	check(not w.world.is_unrest(1), "no unrest for a tribe that is out")
	check(_for_tribe(log, 1).is_empty(), "and no volcanoes on its ruins")
	check(_for_tribe(log, 0).size() >= 2, "the living tribe still gets its own")
	_free_world(w)


func test_settlement_center() -> void:
	var w: Dictionary = _make_world()
	var tribe: Tribe = w.tribes[0]
	var hut_c: Vector3 = Vector3.ZERO
	for b in tribe.buildings:
		if b is Hut:
			hut_c = b.center_world()
	var c: Vector2 = w.world.settlement_center(tribe)
	check_near(c.x, hut_c.x, "the settlement's middle is the mean of its buildings", 0.01)
	check_near(c.y, hut_c.z, "the totem itself does not count", 0.01)
	var second: Building = w.building_manager.place(HUT_SCENE, tribe, ANCHORS[0] + Vector2i(4, 8), 0, true)
	c = w.world.settlement_center(tribe)
	check_near(c.x, (hut_c.x + second.center_world().x) * 0.5, "two huts: half-way between", 0.01)
	_free_world(w)


# --- The middle ----------------------------------------------------------------------

func test_the_middle_erupts_whatever_the_tribes_do() -> void:
	var w: Dictionary = _make_world()
	var log: Array = _watch_eruptions(w)
	_run_clock(w, Balance.TOTEM_CENTER_FIRST_DELAY - 1.0)
	check(log.is_empty(), "quiet before the first delay")
	_run_clock(w, 2.0)
	var mid: Array = _for_tribe(log, TotemWorld.NEUTRAL_TRIBE)
	check(mid.size() == 1, "then the middle breaks out, long before any clock runs out")
	var c: Vector2 = MapGenerator.volcano_center(w.td)
	var r: float = MapGenerator.volcano_center_radius(w.td)
	var p: Vector2 = Vector2(mid[0][1].x, mid[0][1].z)
	check(p.distance_to(c) <= r - VolcanoSpell.RADIUS, "the cone stays on the plain (%.1f of %.1f)" % [p.distance_to(c), r])
	_run_clock(w, Balance.TOTEM_CENTER_INTERVAL_MAX * 3.0 - 61.0)
	mid = _for_tribe(log, TotemWorld.NEUTRAL_TRIBE)
	check(mid.size() >= 3 and mid.size() <= 5, "and again every 70 to 110 s (%d)" % mid.size())
	_free_world(w)


func test_the_middle_is_levelled_again() -> void:
	var w: Dictionary = _make_world()
	var td: TerrainData = w.td
	var c: Vector2 = MapGenerator.volcano_center(td)
	check((TotemWorld.center_plan(td).indices as PackedInt32Array).is_empty(), "a flat plain needs no levelling")
	var log: Array = _watch_eruptions(w)
	# Full simulation: the cone grows, the lava runs, then the plain is levelled.
	var ticks: int = int((Balance.TOTEM_CENTER_FIRST_DELAY + VolcanoSpell.DURATION + 2.0) / TICK)
	for i in range(ticks):
		w.unit_manager.tick(TICK)
		w.world.tick(TICK)
	var site: Vector3 = _for_tribe(log, TotemWorld.NEUTRAL_TRIBE)[0][1]
	var top: float = -INF
	for dz in range(-8, 9):
		for dx in range(-8, 9):
			top = maxf(top, td.get_height(site.x + float(dx), site.z + float(dz)))
	check(top > MapGenerator.VOLC_CENTER_HEIGHT + VolcanoSpell.PEAK * 0.8,
		"a mountain stands in the middle (%.1f m high)" % (top - MapGenerator.VOLC_CENTER_HEIGHT))
	ticks = int((Balance.TOTEM_CENTER_SMOOTH_DELAY + Balance.TOTEM_CENTER_SMOOTH_DURATION + 1.0) / TICK)
	for i in range(ticks):
		w.unit_manager.tick(TICK)
		w.world.tick(TICK)
	var hi: float = -INF
	var lo: float = INF
	var r: float = MapGenerator.volcano_center_radius(td)
	for vz in range(int(c.y - r), int(c.y + r) + 1):
		for vx in range(int(c.x - r), int(c.x + r) + 1):
			if Vector2(float(vx), float(vz)).distance_to(c) > r:
				continue
			hi = maxf(hi, td.vertex_height(vx, vz))
			lo = minf(lo, td.vertex_height(vx, vz))
	check_near(hi, MapGenerator.VOLC_CENTER_HEIGHT, "the plain is flat again before the next eruption", 0.02)
	check_near(lo, MapGenerator.VOLC_CENTER_HEIGHT, "nowhere dug out either", 0.02)
	check(_for_tribe(log, TotemWorld.NEUTRAL_TRIBE).size() == 1, "all of that between two eruptions")
	check(td.is_scorched(Vector2i(int(site.x), int(site.z))), "the lava left the ground there burnt")
	_free_world(w)


# --- The AI --------------------------------------------------------------------------

func test_ai_tribe_sacrifices_by_itself() -> void:
	var w: Dictionary = _make_world()
	w.world.ai_tribes = [1] as Array[int]
	var log: Array = _watch_eruptions(w)
	_spawn_braves(w, 0, 4)
	_spawn_braves(w, 1, 4)
	# Up to shortly after the first clock has run out.
	var ticks: int = int((Balance.TOTEM_CALM_TIME + Balance.TOTEM_UNREST_FIRST_DELAY + 5.0) / TICK)
	for i in range(ticks):
		_tick_world(w)
	check(w.tribes[1].totem_sacrifices == 1, "the AI tribe sent exactly one follower in time (%d)"
		% w.tribes[1].totem_sacrifices)
	check(not w.world.is_unrest(1), "so its world stays calm")
	check(_for_tribe(log, 1).is_empty(), "and no volcano troubles it")
	check(w.tribes[0].totem_sacrifices == 0, "nobody sacrifices for the player")
	check(w.world.is_unrest(0) and _for_tribe(log, 0).size() == 1, "the player's unrest began")
	_free_world(w)


func test_ai_tribe_without_braves_is_hit_too() -> void:
	var w: Dictionary = _make_world()
	w.world.ai_tribes = [1] as Array[int]
	var log: Array = _watch_eruptions(w)
	_run_clock(w, Balance.TOTEM_CALM_TIME + Balance.TOTEM_UNREST_FIRST_DELAY + 1.0)
	check(w.world.is_unrest(1), "an AI tribe with nobody to send falls into unrest")
	check(_for_tribe(log, 1).size() == 1, "and gets its volcano like anyone else")
	_free_world(w)


# --- Save game & display ---------------------------------------------------------------

func test_save_state_round_trip() -> void:
	var w: Dictionary = _make_world()
	_run_clock(w, Balance.TOTEM_CALM_TIME + Balance.TOTEM_UNREST_FIRST_DELAY + 20.0)
	var state: Dictionary = w.world.save_state()
	var other: Dictionary = _make_world()
	other.world.load_state(state)
	check_near(other.world.calm_left(0), w.world.calm_left(0), "the clock comes back")
	check(other.world.is_unrest(0) == w.world.is_unrest(0), "the unrest too")
	check_near(other.world.unrest_time(0), w.world.unrest_time(0), "with its age")
	check(other.world.eruption_count(0) == w.world.eruption_count(0), "and its count")
	check_near(other.world.center_time_left(), w.world.center_time_left(), "the middle's timer as well")
	check(other.totems[0].mood == Totem.Mood.ANGRY, "the loaded totem shows its mood")
	# Both worlds go on identically (same RNG state): same eruption sites.
	var log_a: Array = _watch_eruptions(w)
	var log_b: Array = _watch_eruptions(other)
	_run_clock(w, 200.0)
	_run_clock(other, 200.0)
	check(log_a.size() == log_b.size() and log_a.size() > 0, "the same number of eruptions afterwards (%d)" % log_a.size())
	var same: bool = log_a.size() == log_b.size()
	for i in range(mini(log_a.size(), log_b.size())):
		if log_a[i][0] != log_b[i][0] or not (log_a[i][1] as Vector3).is_equal_approx(log_b[i][1]):
			same = false
	check(same, "at the same places")
	_free_world(other)
	_free_world(w)


func test_snapshot_carries_the_world() -> void:
	var w: Dictionary = _make_world()
	w.tribes[0].totem_sacrifices = 3
	var ctx: SnapshotContext = SnapshotContext.new()
	ctx.terrain_data = w.td
	ctx.nav_grid = w.nav
	ctx.unit_manager = w.unit_manager
	ctx.building_manager = w.building_manager
	ctx.tree_manager = w.tree_manager
	ctx.wood_pile_manager = w.wood_pile_manager
	ctx.tribe_commands = w.commands
	ctx.spell_context = w.ctx
	ctx.tribes = w.tribes
	ctx.match_config = MatchConfig.skirmish(1, MapGenerator.VOLCANO_WORLD)
	ctx.map_id = MapGenerator.VOLCANO_WORLD
	ctx.totem_world = w.world
	var data: Dictionary = GameSnapshot.capture(ctx)
	check(data.has("totem_world"), "the snapshot holds the world's clocks")
	check(int((data["tribes"][0] as Dictionary).get("totem_sacrifices", -1)) == 3, "and the tribe's sacrifices")
	var totems: int = 0
	for b in data["buildings"]:
		if String((b as Dictionary).get("scene", "")).ends_with("totem.tscn"):
			totems += 1
	check(totems == 2, "both totems are saved as buildings")
	var has_line: bool = false
	for line in GameSnapshot.fingerprint(data):
		if line.begins_with("totem_world "):
			has_line = true
	check(has_line, "the fingerprint covers the clocks")
	_free_world(w)


func test_hud_texts() -> void:
	check(TotemHud.title_text(192.0, false) == "Totem: Opfer in 3:12", "the countdown")
	check(TotemHud.title_text(0.0, true) == "Das Totem zürnt", "the unrest")
	check(TotemHud.status_text(200.0, false, 0.0) == "Die Welt ist ruhig", "calm")
	check(TotemHud.status_text(30.0, false, 0.0).begins_with("Schicke einen Gefolgsmann"), "the warning")
	var unrest: String = TotemHud.status_text(0.0, true, 75.0)
	check(unrest.contains("1:15"), "how long the unrest lasts")
	check(unrest.contains("%d m" % int(round(TotemWorld.eruption_distance(75.0)))), "and how near the next volcano is")


# --- 2026-12-12: the totem at the edge of the middle, 3:50 inside --------------------
# (At the end of the file: these run units and TotemWorld for minutes.)

func test_totem_stands_at_the_edge_of_the_middle() -> void:
	var td: TerrainData = MapGenerator.create_terrain(MapGenerator.VOLCANO_WORLD, 1337)
	var nav: NavGrid = NavGrid.new(td)
	var c: Vector2 = MapGenerator.volcano_center(td)
	var r: float = MapGenerator.volcano_center_radius(td)
	var half_diag: float = Vector2(Balance.TOTEM_FOOTPRINT).length() * 0.5 * TerrainData.CELL_SIZE
	# Farthest a cone of the middle may stand from the centre (TotemWorld._tick_center).
	var reach: float = r - VolcanoSpell.RADIUS - 1.0
	var anchors: Array[Vector2i] = MapGenerator.spawn_anchors(td, MapGenerator.VOLCANO_WORLD, 4)
	for i in range(anchors.size()):
		var site: Vector2 = MapGenerator.volcano_totem_site(td, anchors[i])
		var d: float = site.distance_to(c)
		check(d - half_diag > r, "totem %d stands outside the ash plain (%.1f m > %.1f m)" % [i, d - half_diag, r])
		check(d < Vector2(anchors[i]).distance_to(c) * 0.5, "totem %d is far nearer the middle than its base" % i)
		# The nearest cone the middle may throw up: no closer than the safe radius.
		var nearest: float = maxf(d - reach, Balance.TOTEM_SAFE_RADIUS)
		check(nearest <= VolcanoZone.BOMB_FAR - 3.0,
			"lava bombs of the middle reach the line at totem %d (cone %.1f m away)" % [i, nearest])
		check(nearest >= Balance.TOTEM_SAFE_RADIUS, "but no cone rises on the totem itself")
		var cell: Vector2i = MapGenerator.volcano_totem_cell(td, anchors[i], Balance.TOTEM_FOOTPRINT)
		var mid: Vector2 = (Vector2(cell) + Vector2(Balance.TOTEM_FOOTPRINT) * 0.5) * TerrainData.CELL_SIZE
		check(mid.distance_to(site) < 1.0, "the footprint is centred on the site %d" % i)
		var lo: float = INF
		var hi: float = -INF
		for dz in range(-4, 5):
			for dx in range(-4, 5):
				var h: float = td.cell_height(cell + Vector2i(1 + dx, 1 + dz))
				lo = minf(lo, h)
				hi = maxf(hi, h)
		check(hi - lo < 0.3, "the totem's pad %d is level (%.2f)" % [i, hi - lo])
		check(nav.is_cell_walkable(cell), "and dry, walkable ground")
		check(not nav.find_path(nav.cell_to_world(anchors[i]), nav.cell_to_world(cell + Vector2i(-2, -2))).is_empty()
			or not nav.find_path(nav.cell_to_world(anchors[i]), nav.cell_to_world(cell + Vector2i(4, 4))).is_empty(),
			"the base reaches its totem on foot (%d)" % i)


func test_numbers_of_the_long_sacrifice() -> void:
	check_near(Balance.TOTEM_SACRIFICE_TIME, 230.0, "3 min 50 s inside the totem")
	check(Balance.TOTEM_SACRIFICE_TIME < Balance.TOTEM_CALM_TIME,
		"shorter than the calm, so a line keeps the world quiet")
	var t: Totem = TOTEM_SCENE.instantiate() as Totem
	check_near(t.training_time, Balance.TOTEM_SACRIFICE_TIME, "the totem's training time")
	check_near(t.work_speed(), 1.0, "the shaman's building speed does not shorten it")
	t.free()


func test_a_line_at_the_totem_keeps_the_world_calm() -> void:
	var w: Dictionary = _make_world()
	# The small test map's middle lies right next to the line: its lava bombs would
	# knock the waiting brave out of it (as they may on the real map, 2026-12-12).
	w.world._center_timer = 1.0e9
	var log: Array = _watch_eruptions(w)
	var tribe: Tribe = w.tribes[0]
	var braves: Array[Unit] = _spawn_braves(w, 0, 2)
	w.commands.order_train(w.totems[0], braves)
	var ticks: int = 0
	while tribe.totem_sacrifices == 0 and ticks < MAX_TICKS:
		_tick_world(w)
		ticks += 1
	check(tribe.totem_sacrifices == 1 and w.totems[0].trainee == braves[0], "the first walks in and counts")
	check(w.totems[0].incoming.size() == 1, "the second waits in line")
	var span: int = int((Balance.TOTEM_SACRIFICE_TIME + 5.0) / TICK)
	for i in range(span):
		_tick_world(w)
	check(tribe.totem_sacrifices == 2 and w.totems[0].trainee == braves[1],
		"when the first is gone the second walks in and counts (%d)" % tribe.totem_sacrifices)
	check(w.world.calm_left(0) > Balance.TOTEM_CALM_TIME - 10.0, "the clock is wound up again")
	check(not w.world.is_unrest(0) and _for_tribe(log, 0).is_empty(), "no unrest in between")
	_free_world(w)


func test_ai_queues_behind_the_one_inside() -> void:
	var w: Dictionary = _make_world()
	w.world.ai_tribes = [1] as Array[int]
	w.world._center_timer = 1.0e9
	var log: Array = _watch_eruptions(w)
	_spawn_braves(w, 1, 4)
	var ticks: int = int((Balance.TOTEM_CALM_TIME * 2.0 + 20.0) / TICK)
	var max_queue: int = 0
	for i in range(ticks):
		_tick_world(w)
		max_queue = maxi(max_queue, w.totems[1].incoming.size())
	check(w.tribes[1].totem_sacrifices >= 2, "the AI sacrificed again while the first was inside (%d)"
		% w.tribes[1].totem_sacrifices)
	check(max_queue <= 1, "never more than one waiting at a time (%d)" % max_queue)
	check(_for_tribe(log, 1).is_empty() and not w.world.is_unrest(1), "and its world stayed calm")
	_free_world(w)


# --- Look (user spec 2026-12-25) -------------------------------------------------------------

## A real sacrifice wakes the totem and nothing else does: waiting braves are no work.
func test_the_totem_works_while_a_sacrifice_is_inside() -> void:
	var w: Dictionary = _make_world()
	w.world._center_timer = 1.0e9
	var totem: Totem = w.totems[0]
	totem._create_visuals()   # headless worlds build none
	check(not totem.is_working(), "nobody inside: at rest")
	var braves: Array[Unit] = _spawn_braves(w, 0, 1)
	w.commands.order_train(totem, braves)
	_tick_world(w)
	check(totem.incoming.size() == 1 and not totem.is_working(), "one on the way: still at rest")
	var ticks: int = 0
	while totem.trainee == null and ticks < MAX_TICKS:
		_tick_world(w)
		ticks += 1
	check(totem.is_working(), "one inside: at work")
	var look: TotemLook = TotemLook.new()
	look.totem = totem
	for i in range(40):
		look._process(TICK)
	check_near(look._awake, 1.0, "awake after WAKE_TIME")
	var top: Node3D = look._parts.get(TotemLook.PART_TOP)
	check(top != null and top.position.y > TotemLook.LIFT, "the top head floats")
	check(totem._core_material.emission_energy_multiplier > 0.0, "the joints glow")
	for i in range(int(Balance.TOTEM_SACRIFICE_TIME / TICK) + 5):
		_tick_world(w)
	check(not totem.is_working(), "the follower is gone: the work is over")
	for i in range(40):
		look._process(TICK)
	for part in look._parts:
		check((look._parts[part] as Node3D).transform.is_equal_approx(look._rest[part]),
			"%s rests exactly as built" % part)
	check_near(totem._core_material.emission_energy_multiplier, 0.0, "the joints are dark again")
	check_near(totem._eye_material.emission_energy_multiplier, Totem.MOOD_ENERGY[totem.mood],
		"the eyes show the plain mood again")
	look.free()
	_free_world(w)


func test_the_model_has_its_parts_and_shows_the_mood() -> void:
	var t: Totem = TOTEM_SCENE.instantiate() as Totem
	t._create_visuals()
	check(t._has_custom_model, "totem.glb loads")
	for part in [TotemLook.PART_MIDDLE, TotemLook.PART_TOP, TotemLook.PART_WING_L, TotemLook.PART_WING_R]:
		check(t._mesh_root.find_child(part, true, false) is Node3D, "the model has %s" % part)
	var eyes: int = 0
	var core: int = 0
	for mi in t._mesh_root.find_children("*", "MeshInstance3D", true, false):
		for i in range((mi as MeshInstance3D).mesh.get_surface_count()):
			var mat: Material = (mi as MeshInstance3D).get_surface_override_material(i)
			eyes += 1 if mat == t._eye_material else 0
			core += 1 if mat == t._core_material else 0
	check(eyes == 3 and core == 3, "three pairs of eyes, three glowing joints (%d, %d)" % [eyes, core])
	t.set_mood(Totem.Mood.ANGRY)
	check(t._eye_material.emission == Totem.MOOD_COLORS[Totem.Mood.ANGRY], "the eyes turn red with the mood")
	t.free()
