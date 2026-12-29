extends TestBase

## Hirschkrieger and Naturhain (user spec 2026-12-29): two braves become one Hirschkrieger,
## 200 HP, 6 m/s, four times a brave's blows, a bigger target and drawing; the building costs
## 20 wood, takes 5 s and follows the Tierzucht. Plus ejection and the save game.

const TICK: float = 0.05
const MAX_TICKS: int = 4000

const GROVE_SCENE: PackedScene = preload("res://scenes/buildings/nature_grove.tscn")
const FARM_SCENE: PackedScene = preload("res://scenes/buildings/animal_farm.tscn")
const BRAVE_SCENE: PackedScene = preload("res://scenes/units/brave.tscn")
const WARRIOR_SCENE: PackedScene = preload("res://scenes/units/warrior.tscn")
const STAG_SCENE: PackedScene = preload("res://scenes/units/stag_warrior.tscn")
const PREACHER_SCENE: PackedScene = preload("res://scenes/units/preacher.tscn")


func _make_world(heights: PackedFloat32Array = PackedFloat32Array()) -> Dictionary:
	var td: TerrainData = TerrainData.new()
	for i in range(td.heights.size()):
		td.heights[i] = 5.0
	if not heights.is_empty():
		td.heights = heights.duplicate()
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
	var sc: SpellContext = SpellContext.new()
	sc.terrain_data = td
	sc.nav_grid = nav
	sc.unit_manager = um
	sc.building_manager = bm
	sc.tree_manager = tm
	sc.wood_pile_manager = wpm
	tc.spell_context = sc
	var ctx: SnapshotContext = SnapshotContext.new()
	ctx.terrain_data = td
	ctx.nav_grid = nav
	ctx.unit_manager = um
	ctx.building_manager = bm
	ctx.tree_manager = tm
	ctx.wood_pile_manager = wpm
	ctx.tribe_commands = tc
	ctx.spell_context = sc
	ctx.tribes = tribes
	ctx.match_config = MatchConfig.skirmish(1, MapGenerator.DEFAULT_MAP)
	return {"td": td, "nav": nav, "tribes": tribes, "tribe": tribes[0], "tm": tm, "wpm": wpm,
		"um": um, "bm": bm, "tc": tc, "ctx": ctx}


func _free_world(w: Dictionary) -> void:
	w.tc.free()
	w.tm.free()
	w.wpm.free()
	w.bm.free()
	w.um.free()


func _run(w: Dictionary, building: Building, done: Callable, limit: int = MAX_TICKS) -> int:
	for i in range(limit):
		if done.call():
			return i
		for unit in w.um.units.duplicate():
			if is_instance_valid(unit):
				unit.tick(TICK)
		building.tick(TICK)
	return limit


func _grove(w: Dictionary) -> NatureGrove:
	return w.bm.place(GROVE_SCENE, w.tribe, Vector2i(40, 40), 0, true) as NatureGrove


func _brave(w: Dictionary, cell: Vector2i) -> Brave:
	return w.um.spawn_unit(BRAVE_SCENE, 0, w.nav.cell_to_world(cell)) as Brave


func _stags(w: Dictionary) -> Array[Unit]:
	return w.tribe.units.filter(func(u: Unit) -> bool: return u is StagWarrior)


func test_values() -> void:
	var stag: Unit = STAG_SCENE.instantiate() as Unit
	check(stag is StagWarrior and stag.unit_kind() == &"stag_warrior", "a kind of its own")
	check(stag.max_health == 200 and stag.health == 200, "200 HP")
	check_near(stag.speed, 6.0, "6 m/s")
	check(stag.melee_damage(&"punch") == 4 * Unit.MELEE_PUNCH
		and stag.melee_damage(&"kick") == 4 * Unit.MELEE_KICK, "four times the blows of a brave")
	check_near(stag.sprite_scale(), 1.5 * Balance.UNIT_SPRITE_SCALE, "drawn 1.5 times as big")
	check(stag.target_radius() > 0.0 and stag.target_radius() < 1.0
		and is_equal_approx(stag.body_hit_radius(), stag.target_radius()), "a bigger target than a man")
	check(stag.counts_population, "counts as one head")
	for i in range(300):
		if stag._roll_attack_kind() == &"shove":
			check(false, "he never shoves")
			break
	stag.free()
	var grove: Building = GROVE_SCENE.instantiate() as Building
	check(grove.wood_cost == 20 and grove.footprint == Vector2i(5, 5) and not grove.builds_with_boards(),
		"the Naturhain: 20 wood, 5 x 5")
	check_near((grove as NatureGrove).training_time, 5.0, "5 s of training")
	check(grove.asset_kind() == &"nature_grove" and grove.display_name() == "Naturhain", "its names")
	grove.free()


func test_sheets_cover_every_animation() -> void:
	var manifest: Dictionary = UnitSpriteLibrary.manifest_of(&"stag_warrior")
	for anim in ["stand", "idle", "walk", "punch", "kick", "sit", "roll", "drown", "airborne", "dead_back", "dead_front"]:
		check(ResourceLoader.exists("res://assets/units/stag_warrior/%s.png" % anim), "sheet %s" % anim)
	check(not manifest.is_empty() and &"stag_warrior" in UnitRenderer.KINDS, "in the atlas")


func test_needs_the_animal_farm() -> void:
	var w: Dictionary = _make_world()
	check(not w.tribe.building_unlocked(&"nature_grove"), "locked without a Tierzucht")
	var farm: Building = w.bm.place(FARM_SCENE, w.tribe, Vector2i(60, 40), 0, true)
	check(w.tribe.building_unlocked(&"nature_grove"), "a finished Tierzucht unlocks it")
	farm.destroy()
	check(not w.tribe.building_unlocked(&"nature_grove"), "and locks it again when it falls")
	_free_world(w)


func test_two_braves_become_one() -> void:
	var w: Dictionary = _make_world()
	var grove: NatureGrove = _grove(w)
	grove.rally_point = w.nav.cell_to_world(Vector2i(60, 45))
	var braves: Array[Unit] = [_brave(w, Vector2i(42, 50)), _brave(w, Vector2i(43, 50))]
	w.tc.order_train(grove, braves)
	var used: int = _run(w, grove, func() -> bool: return grove._bay_ready())
	check(used < MAX_TICKS, "both walked in")
	check(grove.inside().size() == 2 and grove.incoming.is_empty() and grove.crew_display_filled() == 2
		and grove.crew_display_capacity() == 2 and grove.queue_load() == 2, "two inside")
	for b in braves:
		check(not b.in_world and b.is_held_out_of_world(), "out of the world, but held (no orphan)")
	check(w.tribe.population() == 2, "both still count")
	check(grove.is_working() and grove.production_progress() >= 0.0, "it works")
	var ticks: int = _run(w, grove, func() -> bool: return not _stags(w).is_empty())
	check_near(float(ticks) * TICK, 5.0, "5 s inside", 0.2)
	check(_stags(w).size() == 1 and w.tribe.population() == 1 and w.tribe.units.size() == 1,
		"one Hirschkrieger for two braves")
	check(grove.inside().is_empty() and not grove.is_working(), "the bay is free again")
	check(_stags(w)[0].waypoint_queue.size() >= 1, "he walks to the rally point")
	_free_world(w)


func test_a_single_brave_waits_outside() -> void:
	var w: Dictionary = _make_world()
	var grove: NatureGrove = _grove(w)
	var first: Brave = _brave(w, Vector2i(42, 50))
	w.tc.order_train(grove, [first] as Array[Unit])
	_run(w, grove, func() -> bool: return false, 300)
	check(first.train_reached_slot and first.in_world and grove.inside().is_empty()
		and not grove.is_working(), "he stands at the door, in the world")
	var second: Brave = _brave(w, Vector2i(42, 50))
	w.tc.order_train(grove, [second] as Array[Unit])
	_run(w, grove, func() -> bool: return not _stags(w).is_empty())
	check(_stags(w).size() == 1 and w.tribe.population() == 1, "with a second one the training starts")
	_free_world(w)


func test_three_braves_leave_one_waiting() -> void:
	var w: Dictionary = _make_world()
	var grove: NatureGrove = _grove(w)
	var braves: Array[Unit] = []
	for i in range(3):
		braves.append(_brave(w, Vector2i(42 + i, 50)))
	w.tc.order_train(grove, braves)
	_run(w, grove, func() -> bool: return not _stags(w).is_empty())
	_run(w, grove, func() -> bool: return false, 200)
	check(_stags(w).size() == 1 and grove.incoming.size() == 1 and grove.inside().is_empty()
		and w.tribe.population() == 2, "the third still waits outside")
	_free_world(w)


func test_damage_throws_both_out_alive() -> void:
	var w: Dictionary = _make_world()
	var grove: NatureGrove = _grove(w)
	var braves: Array[Unit] = [_brave(w, Vector2i(42, 50)), _brave(w, Vector2i(43, 50))]
	w.tc.order_train(grove, braves)
	_run(w, grove, func() -> bool: return grove._bay_ready())
	check(grove.has_occupants(), "somebody to throw out")
	grove.apply_destruction_stages(1)
	check(grove.inside().is_empty() and not grove.has_occupants(), "nobody inside any more")
	for b in braves:
		check(b in w.um.units and b.in_world and b.state != Unit.State.TRAIN and b.state != Unit.State.DEAD,
			"back in the world, alive")
	check(w.tribe.population() == 2, "nobody lost")
	_free_world(w)


## Losing one of the two inside keeps the other: the next brave at the door joins him.
func test_a_lost_partner_is_replaced() -> void:
	var w: Dictionary = _make_world()
	var grove: NatureGrove = _grove(w)
	var braves: Array[Unit] = [_brave(w, Vector2i(42, 50)), _brave(w, Vector2i(43, 50))]
	w.tc.order_train(grove, braves)
	_run(w, grove, func() -> bool: return grove._bay_ready())
	var gone: Brave = grove.trainee
	var stays: Brave = grove.partner
	grove.remove_trainee(gone)
	check(gone.in_world and grove.trainee == stays and grove.partner == null and not grove.is_working(),
		"one steps out, the other keeps his place and the training rests")
	var third: Brave = _brave(w, Vector2i(42, 50))
	w.tc.order_train(grove, [third] as Array[Unit])
	_run(w, grove, func() -> bool: return grove._bay_ready())
	check(grove.trainee == stays and grove.partner == third, "the next one joins him")
	_free_world(w)


## Attackers and arrows measure to his rim: a warrior strikes from farther off.
func test_he_is_struck_at_his_rim() -> void:
	var w: Dictionary = _make_world()
	var stag: Unit = w.um.spawn_unit(STAG_SCENE, 0, w.nav.cell_to_world(Vector2i(30, 30)))
	var foe: Unit = w.um.spawn_unit(WARRIOR_SCENE, 1, stag.position + Vector3(2.0, 0, 0))
	check_near(foe.reach_dist_to(stag), 2.0 - Balance.STAG_WARRIOR_BODY_RADIUS, "distance to the rim")
	check_near(stag.reach_dist_to(foe), 2.0, "a man is a point")
	check_near(w.um.soa_reach[stag._idx], Balance.STAG_WARRIOR_BODY_RADIUS, "the kernels know it", 0.0001)
	_free_world(w)


## Conversion-resistant like a vehicle's technicians (user spec 2026-12-29): he sits down only
## after BUFF_CONVERT_RESIST_DELAY seconds of one preacher's sermon, then it runs as usual.
func test_he_resists_the_sermon_at_first() -> void:
	var w: Dictionary = _make_world()
	var at: Vector3 = w.nav.cell_to_world(Vector2i(30, 30))
	var stag: Unit = w.um.spawn_unit(STAG_SCENE, 0, at)
	var man: Unit = w.um.spawn_unit(WARRIOR_SCENE, 0, at + Vector3(0, 0, 10))
	var p: Unit = w.um.spawn_unit(PREACHER_SCENE, 1, at + Vector3(2, 0, 0))
	check(stag.is_conversion_resistant() and not man.is_conversion_resistant(), "he is, the warrior is not")
	check(man.begin_conversion(p, 5.0), "a warrior sits down at once")
	check(not stag.begin_conversion(p, 5.0) and stag.sermon_warming_for(p), "he does not, the sermon warms up")
	var t: float = 0.0
	while t < Balance.BUFF_CONVERT_RESIST_DELAY + 1.0:
		stag._tick_buffs(TICK)
		t += TICK
		if stag.begin_conversion(p, 5.0):
			break
	check_near(t, Balance.BUFF_CONVERT_RESIST_DELAY, "after the delay he sits", TICK * 2.0)
	check(stag.state == Unit.State.SIT and stag.converting_preacher == p, "and the conversion runs")
	_free_world(w)


func test_listener_limit_per_preacher_including_warmup() -> void:
	var w := _make_world()
	var at: Vector3 = w.nav.cell_to_world(Vector2i(30, 30))
	var p: Unit = w.um.spawn_unit(PREACHER_SCENE, 1, at)
	var other: Unit = w.um.spawn_unit(PREACHER_SCENE, 1, at)
	var stag: Unit = w.um.spawn_unit(STAG_SCENE, 0, at)
	check(Balance.PREACHER_MAX_TARGETS == 10, "ten listeners per preacher")
	for i in range(Balance.PREACHER_MAX_TARGETS - 1):
		var brave: Unit = w.um.spawn_unit(BRAVE_SCENE, 0, at)
		check(brave.begin_conversion(p, 5.0), "there is room for listener %d" % (i + 1))
	for i in 2:
		stag.begin_conversion(p, 5.0)
	check(stag.sermon_warming_for(p), "the stag occupies the last slot")
	var extra: Unit = w.um.spawn_unit(BRAVE_SCENE, 0, at)
	check(not extra.begin_conversion(p, 5.0), "no room for another listener")
	check(extra.begin_conversion(other, 5.0), "a second preacher has its own slots")
	extra.reset_conversion()
	stag.reset_sermon()
	check(extra.begin_conversion(p, 5.0), "a broken warm-up releases a slot")
	extra.convert_to_tribe(p.tribe)
	stag.begin_conversion(p, 5.0)
	check(stag.sermon_warming_for(p), "a finished conversion releases a slot")
	_free_world(w)


## A rival nearby is no reason to abandon a convertible. Only once the stag
## is gone does the preacher have to fight the rival.
func test_sermon_has_priority_over_a_closer_rival() -> void:
	var w: Dictionary = _make_world()
	var at: Vector3 = w.nav.cell_to_world(Vector2i(30, 30))
	var p: Preacher = w.um.spawn_unit(PREACHER_SCENE, 1, at) as Preacher
	var rival: Unit = w.um.spawn_unit(PREACHER_SCENE, 0, at + Vector3(2, 0, 0))
	var stag: Unit = w.um.spawn_unit(STAG_SCENE, 0, at + Vector3(4, 0, 0))
	p._engage_on_sight(1.0)
	check(p.state == Unit.State.CAST and p._convert_target == stag, "the stag takes priority")
	p._refresh_conversion()
	check(stag.sermon_warming_for(p), "the rival's presence alone does not interrupt")
	stag.convert_to_tribe(p.tribe)
	p._refresh_conversion()
	check(p.state == Unit.State.ATTACK and p.attack_target == rival, "only the rival remains")
	_free_world(w)


func test_direct_hit_breaks_sermon_and_forces_defence() -> void:
	var w: Dictionary = _make_world()
	var at: Vector3 = w.nav.cell_to_world(Vector2i(30, 30))
	var p: Preacher = w.um.spawn_unit(PREACHER_SCENE, 1, at) as Preacher
	var stag: Unit = w.um.spawn_unit(STAG_SCENE, 0, at + Vector3(1, 0, 0))
	var brave: Unit = w.um.spawn_unit(BRAVE_SCENE, 0, at + Vector3(3, 0, 0))
	var shooter: Unit = w.um.spawn_unit(preload("res://scenes/units/firewarrior.tscn"),
		0, at + Vector3(7, 0, 0))
	p._engage_on_sight(1.0)
	p._refresh_conversion()
	check(stag.sermon_warming_for(p) and brave.state == Unit.State.SIT, "both hear the sermon")
	p.take_damage(5, shooter)
	brave._tick_sit(TICK)
	check(p.state == Unit.State.CAST and brave.conversion_progress > 0.0, "ranged damage alone is harmless to the sermon")
	stag.order_attack(p)
	stag._tick_attack(TICK)
	check(p.state == Unit.State.ATTACK and p.attack_target == stag, "the first blow forces defence")
	brave._tick_sit(TICK)
	stag._tick_buffs(TICK)
	check(brave.state != Unit.State.SIT and brave.conversion_progress == 0.0, "the listener stands up")
	check(not stag.sermon_warming_for(p), "the interrupted warm-up no longer reserves the stag")
	p.order_attack(brave)
	check(p.state == Unit.State.ATTACK and p.attack_target == stag, "orders cannot restart a sermon in melee")
	_free_world(w)


## One Hirschkrieger beats a warrior, most of the time two at once.
func test_he_beats_a_warrior() -> void:
	var w: Dictionary = _make_world()
	var at: Vector3 = w.nav.cell_to_world(Vector2i(30, 30))
	var stag: Unit = w.um.spawn_unit(STAG_SCENE, 0, at)
	var foe: Unit = w.um.spawn_unit(WARRIOR_SCENE, 1, at + Vector3(1.5, 0, 0))
	for i in range(1200):
		if foe.state == Unit.State.DEAD or stag.state == Unit.State.DEAD:
			break
		for u in w.um.units.duplicate():
			if is_instance_valid(u):
				u.tick(TICK)
		w.um.tick(TICK)
	check(foe.state == Unit.State.DEAD and stag.health > 0, "he wins against one warrior")
	_free_world(w)


func test_save_game_keeps_both_inside() -> void:
	var a: Dictionary = _make_world()
	var grove: NatureGrove = _grove(a)
	var braves: Array[Unit] = [_brave(a, Vector2i(42, 50)), _brave(a, Vector2i(43, 50)), _brave(a, Vector2i(44, 50))]
	a.tc.order_train(grove, braves)
	_run(a, grove, func() -> bool: return grove._bay_ready())
	grove._train_timer = 2.5
	var stag: Unit = a.um.spawn_unit(STAG_SCENE, 0, a.nav.cell_to_world(Vector2i(60, 60)))
	stag.health = 77
	var data: Dictionary = GameSnapshot.capture(a.ctx)
	var b: Dictionary = _make_world(a.td.heights)
	GameSnapshot.apply(data, b.ctx)
	var again: NatureGrove = null
	for x in b.bm.buildings:
		if x is NatureGrove:
			again = x
	check(again != null and again.inside().size() == 2 and again.incoming.size() == 1,
		"two inside, one in the line")
	check_near(again._train_timer, 2.5, "with the remaining time")
	check(b.tribe.population() == 4 and _stags(b).size() == 1 and _stags(b)[0].health == 77,
		"and the Hirschkrieger with his health")
	check(GameSnapshot.fingerprint(GameSnapshot.capture(b.ctx)) == GameSnapshot.fingerprint(data),
		"the same fingerprint")
	_free_world(a)
	_free_world(b)
