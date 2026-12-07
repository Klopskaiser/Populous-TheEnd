extends TestBase

## Headless tests for phase 6: the shaman respawn at the reincarnation site —
## countdown only while she is dead, exactly one new shaman, no respawn
## without a site. Phase 10d added the circle's invulnerability and its
## self-destruction once the tribe has no follower left.

const TICK: float = 0.5

const SITE_SCENE: PackedScene = preload("res://scenes/buildings/reincarnation_site.tscn")
const SHAMAN_SCENE: PackedScene = preload("res://scenes/units/shaman.tscn")
const BRAVE_SCENE: PackedScene = preload("res://scenes/units/brave.tscn")


func _flat_terrain(h: float = 5.0) -> TerrainData:
	var td: TerrainData = TerrainData.new()
	for i in range(td.heights.size()):
		td.heights[i] = h
	return td


func _make_world() -> Dictionary:
	var td: TerrainData = _flat_terrain()
	var nav: NavGrid = NavGrid.new(td)
	var tribe0: Tribe = Tribe.new(0)
	var um: UnitManager = UnitManager.new()
	um.setup(td, nav, [tribe0] as Array[Tribe])
	var bm: BuildingManager = BuildingManager.new()
	bm.setup(td, nav, um)
	return {"td": td, "nav": nav, "tribe0": tribe0, "unit_manager": um, "bm": bm}


func _free_world(w: Dictionary) -> void:
	w.bm.free()
	w.unit_manager.free()


func _living_shamans(w: Dictionary) -> int:
	var count: int = 0
	for u in w.unit_manager.units:
		if is_instance_valid(u) and u.unit_kind() == &"shaman" \
				and u.state != Unit.State.DEAD:
			count += 1
	return count


func test_respawn_after_timer() -> void:
	var w: Dictionary = _make_world()
	var site: ReincarnationSite = w.bm.place(SITE_SCENE, w.tribe0, Vector2i(30, 30), 0, true)
	var shaman: Unit = w.unit_manager.spawn_unit(SHAMAN_SCENE, 0, Vector3(40, 0, 40))
	w.bm.tick(TICK)
	check(not site.respawn_pending, "no countdown while the shaman lives")
	shaman.take_damage(9999)
	check(w.tribe0.shaman == null, "tribe.shaman cleared on death")
	# Just before the timer expires: still no new shaman.
	var elapsed: float = 0.0
	while elapsed < ReincarnationSite.RESPAWN_TIME - 1.0:
		w.bm.tick(TICK)
		elapsed += TICK
	check(site.respawn_pending, "countdown runs while she is dead")
	check(site.respawn_remaining() > 0.0, "remaining time exposed for the UI")
	check(_living_shamans(w) == 0, "no early respawn")
	# Let it expire.
	for i in range(6):
		w.bm.tick(TICK)
	check(_living_shamans(w) == 1, "exactly one new shaman after the timer")
	check(w.tribe0.shaman != null and w.tribe0.shaman.state != Unit.State.DEAD,
		"tribe.shaman set again")
	var dist: float = Vector2(w.tribe0.shaman.position.x - site.center_world().x,
		w.tribe0.shaman.position.z - site.center_world().z).length()
	check(dist < 6.0, "respawned at the site")
	# The site never spawns a second one while she lives.
	for i in range(60):
		w.bm.tick(TICK)
	check(_living_shamans(w) == 1, "never two shamans")
	_free_world(w)


func test_no_respawn_without_site() -> void:
	var w: Dictionary = _make_world()
	var site: ReincarnationSite = w.bm.place(SITE_SCENE, w.tribe0, Vector2i(30, 30), 0, true)
	var shaman: Unit = w.unit_manager.spawn_unit(SHAMAN_SCENE, 0, Vector3(40, 0, 40))
	site.destroy()
	shaman.take_damage(9999)
	var elapsed: float = 0.0
	while elapsed < ReincarnationSite.RESPAWN_TIME * 2.0:
		w.bm.tick(TICK)
		elapsed += TICK
	check(_living_shamans(w) == 0, "destroyed site -> no respawn")
	check(w.tribe0.shaman == null, "shaman stays dead")
	_free_world(w)


## Phase 10d: the circle is invulnerable — no damage source touches it, so it can
## never be "damaged but standing" any more. It stays usable and keeps
## reincarnating no matter what is thrown at it.
func test_site_is_invulnerable_and_keeps_reincarnating() -> void:
	var w: Dictionary = _make_world()
	var site: ReincarnationSite = w.bm.place(SITE_SCENE, w.tribe0, Vector2i(30, 30), 0, true)
	var brave: Unit = w.unit_manager.spawn_unit(BRAVE_SCENE, 0, Vector3(35, 0, 35))
	var shaman: Unit = w.unit_manager.spawn_unit(SHAMAN_SCENE, 0, Vector3(40, 0, 40))
	var hp: int = site.health
	site.apply_destruction_stages(3)
	site.take_damage(site.max_health * 10)
	site.add_lava_contact(Balance.LAVA_BUILDING_STAGE_TIME * 5.0)
	check(site.health == hp, "no damage source reduces the circle's HP")
	check(site.is_usable(), "the circle stays usable through everything")
	shaman.take_damage(9999)
	var elapsed: float = 0.0
	while elapsed < ReincarnationSite.RESPAWN_TIME + 2.0:
		w.bm.tick(TICK)
		brave.tick(TICK)
		elapsed += TICK
	check(_living_shamans(w) == 1, "the battered circle still reincarnates her")
	_free_world(w)


## Phase 10d: with no follower left the circle gives itself up — the shaman alone
## does not count. That is what makes the tribe eliminable at all.
func test_site_self_destructs_without_followers() -> void:
	var w: Dictionary = _make_world()
	var site: ReincarnationSite = w.bm.place(SITE_SCENE, w.tribe0, Vector2i(30, 30), 0, true)
	var brave: Unit = w.unit_manager.spawn_unit(BRAVE_SCENE, 0, Vector3(35, 0, 35))
	var shaman: Unit = w.unit_manager.spawn_unit(SHAMAN_SCENE, 0, Vector3(40, 0, 40))
	w.bm.tick(TICK)
	check(site.health > 0, "the circle stands while a brave lives")
	check(shaman.state != Unit.State.DEAD, "the shaman is alive for this test")
	brave.take_damage(9999)
	w.bm.tick(TICK)
	check(site.health <= 0, "last follower gone -> the circle destroys itself")
	_free_world(w)


## The latch: a site placed BEFORE the tribe's braves exist (match setup order)
## must not sink on its first tick.
func test_fresh_site_does_not_self_destruct_before_units_exist() -> void:
	var w: Dictionary = _make_world()
	var site: ReincarnationSite = w.bm.place(SITE_SCENE, w.tribe0, Vector2i(30, 30), 0, true)
	for i in range(10):
		w.bm.tick(TICK)
	check(site.health > 0, "an empty tribe's fresh circle survives (setup order)")
	var brave: Unit = w.unit_manager.spawn_unit(BRAVE_SCENE, 0, Vector3(35, 0, 35))
	w.bm.tick(TICK)
	check(site.health > 0, "still standing once a follower arrived")
	brave.take_damage(9999)
	w.bm.tick(TICK)
	check(site.health <= 0, "and it sinks when that follower dies")
	_free_world(w)


## User report 2026-11-15: red had no follower left, but its circle kept standing;
## a hut had been started as a building site. The circle must sink no matter what
## else the tribe still owns — an unfinished building, a living shaman, a dead one.
func test_site_sinks_although_a_building_site_is_left() -> void:
	for shaman_alive in [true, false]:
		var w: Dictionary = _make_world()
		var site: ReincarnationSite = w.bm.place(SITE_SCENE, w.tribe0, Vector2i(30, 30), 0, true)
		var shaman: Unit = w.unit_manager.spawn_unit(SHAMAN_SCENE, 0, Vector3(40, 0, 40))
		var builder: Unit = w.unit_manager.spawn_unit(BRAVE_SCENE, 0, Vector3(46, 0, 46))
		var hut: Building = w.bm.place(
			preload("res://scenes/buildings/hut.tscn"), w.tribe0, Vector2i(48, 48), 0, false)
		check(hut != null and hut.under_construction, "a hut is started as a building site")
		builder.order_build(hut)
		for i in range(20):
			w.bm.tick(TICK)
			w.unit_manager.tick(TICK)
			for u in w.unit_manager.units.duplicate():
				if is_instance_valid(u):
					u.tick(TICK)
		check(site.health > 0, "the circle stands while the builder lives")
		if not shaman_alive:
			shaman.take_damage(99999)
		builder.take_damage(99999)
		for i in range(4):
			w.bm.tick(TICK)
		check(site.health <= 0,
			"last follower gone -> the circle sinks, building site or not (shaman alive: %s)"
				% shaman_alive)
		_free_world(w)


## Die Simulationsseite desselben Reports: mit der Niederlage reisst
## Tribe.eliminate ALLES ab — auch den unverwundbaren Kreis und eine Baustelle,
## in die noch kein Holz geliefert wurde.
func test_elimination_razes_the_circle_and_a_bare_building_site() -> void:
	var w: Dictionary = _make_world()
	var site: ReincarnationSite = w.bm.place(SITE_SCENE, w.tribe0, Vector2i(30, 30), 0, true)
	var hut: Building = w.bm.place(
		preload("res://scenes/buildings/hut.tscn"), w.tribe0, Vector2i(48, 48), 0, false)
	check(hut.under_construction and hut.health >= 1, "a bare building site has at least 1 HP")
	w.tribe0.eliminate()
	check(site.health <= 0 and site._destroyed, "the circle is razed with the tribe")
	check(hut.health <= 0 and hut._destroyed, "and so is the bare building site")
	check(w.tribe0.buildings.is_empty(), "the tribe owns nothing any more")
	_free_world(w)


# --- Gelaende um den Kreis (Nutzervorgabe 2026-12-06) ------------------------------------------------
# Erscheint die Schamanin, wird der Kreis zuerst aus dem Wasser gehoben (mindestens 1 m ueber dem Meer),
# dann wird das Gelaende im Umkreis von 7 m auf seine Hoehe gebracht.

func test_level_plan_brings_7_m_around_the_circle_to_its_height_with_a_bank() -> void:
	var td: TerrainData = _flat_terrain(5.0)
	td.set_vertex_height(34, 31, 8.0)    # 2,5 m from the middle (31,5 / 31,5): 3 m too high
	td.set_vertex_height(29, 31, 3.0)    # 2,5 m: 2 m too low -> raised
	td.set_vertex_height(41, 31, 12.0)   # 9,5 m: in the bank (2,5 m out) -> down to about 7,5
	td.set_vertex_height(70, 70, 12.0)   # far off: untouched
	var centre: Vector3 = Vector3(31.5, 5.0, 31.5)
	var plan: Dictionary = ReincarnationSite.level_plan(td, centre, Rect2i(30, 30, 3, 3), 5.0, 7.0, 1.0)
	var got: Dictionary = {}
	for i in range((plan.indices as PackedInt32Array).size()):
		got[plan.indices[i]] = plan.targets[i]
	check(is_equal_approx(float(got.get(31 * td.verts + 34, -1.0)), 5.0), "too high within 7 m: lowered to the circle")
	check(is_equal_approx(float(got.get(31 * td.verts + 29, -1.0)), 5.0), "too low within 7 m: raised to the circle")
	var bank_d: float = Vector2(41.0 - 31.5, 31.0 - 31.5).length()
	check(absf(float(got.get(31 * td.verts + 41, -1.0)) - (5.0 + (bank_d - 7.0))) < 0.001,
		"in the bank: at most 1 m per metre above the circle")
	check(not got.has(70 * td.verts + 70), "far off nothing changes")
	# Another building stays as it is.
	var blocked: Array[Rect2i] = [Rect2i(33, 30, 2, 2)]
	var spared: Dictionary = ReincarnationSite.level_plan(td, centre, Rect2i(30, 30, 3, 3), 5.0, 7.0, 1.0, blocked)
	check(not (spared.indices as PackedInt32Array).has(31 * td.verts + 34), "a vertex of another building is left alone")


func test_the_circle_rises_out_of_the_water_and_levels_its_surroundings_when_she_appears() -> void:
	var w: Dictionary = _make_world()
	# The circle and everything within 12 m sank below the waterline (2,0).
	for vz in range(18, 46):
		for vx in range(18, 46):
			if Vector2(float(vx) - 31.5, float(vz) - 31.5).length() <= 12.0:
				w.td.set_vertex_height(vx, vz, 1.2)
	var ctx: SpellContext = SpellContext.new()
	ctx.terrain_data = w.td
	ctx.nav_grid = w.nav
	ctx.unit_manager = w.unit_manager
	ctx.building_manager = w.bm
	w.bm.spell_context = ctx
	var site: ReincarnationSite = w.bm.place(SITE_SCENE, w.tribe0, Vector2i(30, 30), 0, true)
	check(site.building_manager == w.bm, "(the circle knows its manager)")
	var lift: float = TerrainData.SEA_LEVEL + Balance.REINCARNATION_MIN_ABOVE_WATER
	check(is_equal_approx(site.level_height(), lift), "a sunken circle: lifted to 1 m above the sea (%.2f)" % site.level_height())
	var elapsed: float = 0.0
	while _living_shamans(w) == 0 and elapsed < ReincarnationSite.RESPAWN_TIME + 5.0:
		w.bm.tick(TICK)
		w.unit_manager.tick(TICK)
		elapsed += TICK
	for i in range(4):
		w.unit_manager.tick(TICK)
	check(_living_shamans(w) == 1, "the shaman appears")
	var off: int = 0
	for vz in range(20, 44):
		for vx in range(20, 44):
			if Vector2(float(vx) - 31.5, float(vz) - 31.5).length() <= 7.0 \
					and absf(w.td.heights[vz * w.td.verts + vx] - lift) > 0.01:
				off += 1
	check(off == 0, "everything within 7 m stands at the height of the lifted circle (%d off)" % off)
	check(w.tribe0.shaman != null and w.tribe0.shaman.position.y >= lift - 0.05,
		"she stands on dry ground (y %.2f)" % (w.tribe0.shaman.position.y if w.tribe0.shaman else -1.0))
	check(absf(site.position.y - lift) < 0.05, "the circle itself sits on the lifted ground")
	_free_world(w)


func test_a_dry_circle_keeps_its_height_and_levels_around_it() -> void:
	var w: Dictionary = _make_world()
	w.td.set_vertex_height(35, 31, 7.5)   # a bump 3,5 m off the middle
	var ctx: SpellContext = SpellContext.new()
	ctx.terrain_data = w.td
	ctx.nav_grid = w.nav
	ctx.unit_manager = w.unit_manager
	ctx.building_manager = w.bm
	w.bm.spell_context = ctx
	var site: ReincarnationSite = w.bm.place(SITE_SCENE, w.tribe0, Vector2i(30, 30), 0, true)
	check(is_equal_approx(site.level_height(), 5.0), "on dry ground the circle keeps its own height")
	var elapsed: float = 0.0
	while _living_shamans(w) == 0 and elapsed < ReincarnationSite.RESPAWN_TIME + 5.0:
		w.bm.tick(TICK)
		w.unit_manager.tick(TICK)
		elapsed += TICK
	for i in range(4):
		w.unit_manager.tick(TICK)
	check(absf(w.td.heights[31 * w.td.verts + 35] - 5.0) < 0.01, "the bump within 7 m is levelled")
	_free_world(w)
