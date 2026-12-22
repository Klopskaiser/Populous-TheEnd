extends TestBase

## Zauber 19 "Stampede" und die Plagetiere (Nutzervorgabe 2026-12-22): Obergrenze ein Tier je
## zwei Baeume (Plage das Vierfache, Lebende bleiben), achtfache Vermehrung und zehnfaches
## Wachstum, doppelte Lebenspunkte, keine Scheu, der naechste Baum wird gefressen, Junge
## eines Plagetiers sind Plage, und wer sie angreift, wird gebissen.

const HUT_SCENE: PackedScene = preload("res://scenes/buildings/hut.tscn")
const BRAVE_SCENE: PackedScene = preload("res://scenes/units/brave.tscn")
const WARRIOR_SCENE: PackedScene = preload("res://scenes/units/warrior.tscn")
const DT: float = 1.0 / 30.0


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
	var am: AnimalManager = AnimalManager.new()
	am.setup(td, nav, um, bm, tm, 4242)
	var ctx: SpellContext = SpellContext.new()
	ctx.terrain_data = td
	ctx.nav_grid = nav
	ctx.unit_manager = um
	ctx.building_manager = bm
	ctx.tree_manager = tm
	return {"td": td, "nav": nav, "tribes": tribes, "tm": tm, "wpm": wpm, "um": um, "bm": bm,
		"am": am, "ctx": ctx}


func _free(w: Dictionary) -> void:
	w.am.free()
	w.bm.free()
	w.um.free()
	w.wpm.free()
	w.tm.free()


func _at(w: Dictionary, x: int, z: int) -> Vector3:
	return w.nav.cell_to_world(Vector2i(x, z))


func _dist(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()


func _grove(w: Dictionary, step: int = 6) -> void:
	for z in range(8, w.td.size - 8, step):
		for x in range(8, w.td.size - 8, step):
			if w.td.in_disc(Vector2i(x, z)):
				w.tm.spawn_tree(Vector2i(x, z), 3)


func _run(w: Dictionary, seconds: float) -> void:
	for i in range(int(seconds / DT)):
		w.am.tick(DT)


func _plague(w: Dictionary, kind: Animal.Kind, pos: Vector3, herd: int = -1) -> Animal:
	var a: Animal = w.am.add_animal(kind, pos, herd)
	w.am.make_plague(a)
	return a


# --- Values and spell --------------------------------------------------------------------

func test_values_follow_the_user_spec() -> void:
	var s: StampedeSpell = StampedeSpell.new()
	check(s.id == &"stampede" and s.max_charges == 3 and s.charge_cost == 200.0 and s.cast_range == 11.0,
		"3 charges, 200 mana, 11 m")
	check(not Tribe.SPELL_PREREQUISITES.has(&"stampede"), "not locked")
	var slot: int = SpellTargeting.HOTKEY_SPELLS.find(&"stampede")
	check(slot >= 0 and InputMap.has_action("cast_spell_%d" % (slot + 1)), "hotkey action exists")
	check(Sidebar.default_spell_entries()[slot]["id"] == &"stampede", "same place in the spell bar")
	check(Handbook._spell_text(&"stampede").contains("20 Plagetiere"), "handbook text")
	for id in [&"aggressive", &"economic", &"defensive"]:
		var p: AIPersonality = AIPersonality.from_id(id)
		check(not p.spell_goals.has(&"stampede") and not p.spell_reserve.has(&"stampede"),
			"%s: the AI leaves it alone" % id)
	var h: HypnosisSpell = HypnosisSpell.new()
	check(h.max_charges == 2 and h.charge_cost == 240.0, "hypnosis: 2 charges, 240 mana")


func test_the_spell_brings_ten_monkeys_and_ten_deer() -> void:
	var w: Dictionary = _world()
	var tribe: Tribe = w.tribes[0]
	tribe.set_spells(Spell.create_player_set())
	var s: Spell = tribe.get_spell(&"stampede")
	s.charges = 3
	var at: Vector3 = _at(w, 64, 64)
	check(s.cast(tribe, at, w.ctx) and s.charges == 2, "cast, one charge spent (a world without any trees)")
	var monkeys: int = 0
	var good: bool = true
	for a: Animal in w.am.animals:
		monkeys += 1 if a.is_monkey() else 0
		good = good and a.plague and a.is_grown() and _dist(a.position, at) <= Balance.STAMPEDE_RADIUS + 5.0 \
			and a.health == Animal.max_health_of(a.kind) * 2 and a.max_health == a.health
	check(w.am.animals.size() == 20 and monkeys == 10, "20 animals, half monkeys (%d / %d)" % [monkeys, w.am.animals.size()])
	check(good, "all plague, grown, at the target, with twice the hit points")
	var pairs: bool = true
	for herd in w.am.herds:
		pairs = pairs and (herd as Array).size() >= 2
	check(pairs, "no herd without a partner")
	_free(w)


func test_over_water_the_charge_stays() -> void:
	var w: Dictionary = _world()
	for i in range(w.td.heights.size()):
		w.td.heights[i] = 0.0
	w.nav.update_region(Rect2i(0, 0, w.td.size, w.td.size))
	var s: StampedeSpell = StampedeSpell.new()
	s.charges = 1
	check(not s.cast(w.tribes[0], _at(w, 64, 64), w.ctx) and s.charges == 1, "no room: refused, charge kept")
	check(w.am.animals.is_empty(), "no animal in the sea")
	_free(w)


# --- Cap ---------------------------------------------------------------------------------

func test_the_trees_set_the_cap_and_the_living_stay() -> void:
	var w: Dictionary = _world()
	check(w.am.animal_cap() == 0, "no trees, no births")
	for i in range(9):
		w.tm.spawn_tree(Vector2i(40 + i * 4, 60), 3)
	check(w.am.animal_cap() == 4 and w.am.animal_cap(true) == 16, "9 trees: 4 wild, four times as many plague")
	var h: int = w.am.add_animal(Animal.Kind.STAG, _at(w, 58, 62)).herd
	for i in range(3):
		w.am.add_animal(Animal.Kind.DEER, _at(w, 59 + i, 62), h)
	check(w.am.birth_mother(h) == null, "4 of 4: no birth")
	while w.tm.trees.size() > 2:
		w.tm.fell_tree(w.tm.trees[0])
	_run(w, 5.0)
	check(w.am.animal_cap() == 1 and w.am.alive_count() == 4, "the wood shrank, the animals stay")
	_free(w)


func test_settling_stops_at_the_cap() -> void:
	var w: Dictionary = _world()
	for z in range(3):
		for x in range(4):
			w.tm.spawn_tree(Vector2i(50 + x * 3, 50 + z * 3), 3)
	w.am.spawn_herds(12)
	check(w.am.animals.size() > 0 and w.am.animals.size() <= 6, "12 trees: at most 6 (%d)" % w.am.animals.size())
	_free(w)


# --- Behaviour ---------------------------------------------------------------------------

func test_plague_animals_fear_nobody_and_mind_no_building() -> void:
	var w: Dictionary = _world()
	_grove(w)
	var a: Animal = _plague(w, Animal.Kind.DEER, _at(w, 60, 60))
	w.am.add_animal(Animal.Kind.DEER, _at(w, 63, 60), a.herd)
	var wild: Animal = w.am.herds[a.herd][1]
	w.um.spawn_unit(BRAVE_SCENE, 0, _at(w, 57, 60))
	_run(w, 0.4)
	check(wild.state == Animal.State.FLEE, "the wild one of the herd runs")
	check(a.state != Animal.State.FLEE, "the plague animal stays, alarm or not")
	w.am.ignite(a, a.position + Vector3(1, 0, 0))
	check(a.state == Animal.State.FLEE and a.is_moving(), "only its own fire drives it")
	_free(w)
	w = _world()
	_grove(w)
	w.bm.place(HUT_SCENE, w.tribes[0], Vector2i(66, 60), 0, true)
	var h: int = _plague(w, Animal.Kind.STAG, _at(w, 60, 60)).herd
	_plague(w, Animal.Kind.DEER, _at(w, 61, 60), h)
	check(w.am.birth_mother(h) != null, "a hut next door does not stop their births")
	_free(w)


func test_they_breed_eight_and_grow_ten_times_as_fast() -> void:
	var w: Dictionary = _world()
	_grove(w)
	var h: int = _plague(w, Animal.Kind.STAG, _at(w, 60, 60)).herd
	_plague(w, Animal.Kind.DEER, _at(w, 61, 60), h)
	w.am._birth_timers[h] = 0.0
	w.am.tick(DT)
	var t: float = w.am._birth_timers[h]
	check(t >= Balance.ANIMAL_BIRTH_TIME_MIN / 8.0 - 0.1 and t <= Balance.ANIMAL_BIRTH_TIME_MAX / 8.0,
		"next birth in an eighth of the time (%.1f s)" % t)
	var young: Animal = w.am.give_birth(w.am.herds[h][1])
	check(young != null and young.plague and young.max_health == Animal.max_health_of(young.kind, true),
		"their young one is plague")
	_run(w, Balance.ANIMAL_GROW_TIME / 10.0 - 1.0)
	check(not young.is_grown(), "still young shortly before a tenth of the time")
	_run(w, 2.0)
	check(young.is_grown(), "then grown")
	_free(w)


func test_one_plague_parent_is_enough() -> void:
	var w: Dictionary = _world()
	_grove(w)
	# In one herd: a wild hind and a plague stag.
	var h: int = _plague(w, Animal.Kind.STAG, _at(w, 40, 60)).herd
	var hind: Animal = w.am.add_animal(Animal.Kind.DEER, _at(w, 41, 60), h)
	var young: Animal = w.am.give_birth(hind)
	check(young != null and young.plague and not hind.plague, "a plague stag: plague young, she stays wild")
	# Across herds: a lone wild hind near a plague stag of another herd.
	var lone: Animal = w.am.add_animal(Animal.Kind.DEER, _at(w, 80, 60))
	check(w.am.birth_mother(lone.herd) == null, "alone she gets no young")
	_plague(w, Animal.Kind.STAG, _at(w, 85, 60))
	check(w.am.birth_mother(lone.herd) == lone and w.am.plague_birth(lone), "a plague stag 5 m away will do")
	# Another species does not count, nor a wild herd on its own.
	var m: Animal = w.am.add_animal(Animal.Kind.MONKEY, _at(w, 84, 62))
	w.am.add_animal(Animal.Kind.MONKEY, _at(w, 84, 63), m.herd)
	check(not w.am.plague_birth(m), "deer and monkeys do not mix")
	_free(w)


func test_the_nearest_tree_is_eaten_however_far_and_whoever_claims_it() -> void:
	var w: Dictionary = _world()
	w.am.fixed_capacity = 20
	var near: TreeResource = w.tm.spawn_tree(Vector2i(80, 60), 3)
	w.tm.spawn_tree(Vector2i(100, 60), 3)
	var brave: Unit = w.um.spawn_unit(BRAVE_SCENE, 0, _at(w, 20, 60))
	near.claimers.append(brave)
	# A wall of water between: the straight way is blocked, a path leads around.
	for z in range(50, 72):
		for x in range(68, 71):
			w.td.heights[z * w.td.verts + x] = 0.0
	w.nav.update_region(Rect2i(60, 44, 20, 34))
	var h: int = _plague(w, Animal.Kind.STAG, _at(w, 60, 60)).herd
	var hind: Animal = _plague(w, Animal.Kind.DEER, _at(w, 61, 60), h)
	check(not w.am.line_free(hind.position, near.position), "setup: no straight way")
	check(w.am.start_feeding(h) == hind and hind.feed_tree == near, "she sets off for the nearest tree, 20 m off")
	check(not hind.path.is_empty(), "along a path")
	var wood: int = near.wood_yield()
	var dry: bool = true
	for i in range(int(60.0 / DT)):
		w.am.tick(DT)
		dry = dry and w.nav.is_cell_walkable(w.nav.world_to_cell(hind.position))
		if near.wood_yield() < wood:
			break
	check(dry, "on walkable ground all the way")
	check(near.wood_yield() == wood - 2, "she eats two wood of it, claimed or not")
	check(w.am.alive_count() == 3, "and gives birth there")
	near.claimers.clear()
	_free(w)


func _wood(w: Dictionary) -> int:
	var sum: int = 0
	for tree: TreeResource in w.tm.trees:
		sum += tree.wood_yield()
	return sum


func test_the_plague_eats_wood_until_its_cap() -> void:
	var w: Dictionary = _world()
	for z in range(4):
		for x in range(5):
			w.tm.spawn_tree(Vector2i(54 + x * 4, 54 + z * 4), 3)
	var wood: int = _wood(w)
	w.am.spawn_plague(_at(w, 60, 62), 20)
	var most: int = 0
	for i in range(int(600.0 / 0.1)):
		w.am.tick(0.1)
		most = maxi(most, w.am.alive_count())
	check(w.am.alive_count() > 30, "it multiplied (%d)" % w.am.alive_count())
	# Two wood each, one from a tree that had no more; and a mother that ate while another
	# herd took the last room gets no young.
	var eaten: int = wood - _wood(w)
	var born: int = w.am.alive_count() - 20
	check(eaten > born and eaten <= 2 * (born + w.am.herds.size()), "about two wood for each young one (%d eaten, %d born)" % [eaten, born])
	check(w.tm.trees.size() < 20, "the first trees are gone")
	check(most > 20 and most <= 40, "never past four times the cap of 20 trees (%d)" % most)
	var alone: int = 0
	for herd in w.am.herds:
		if (herd as Array).size() > Balance.ANIMAL_MONKEY_HERD_MAX + 1:
			alone += 1
	check(alone == 0, "their herds split")
	_free(w)


func test_the_last_wood_of_a_tree_is_enough() -> void:
	var w: Dictionary = _world()
	w.am.fixed_capacity = 20
	var tree: TreeResource = w.tm.spawn_tree(Vector2i(64, 60), 3)
	while tree.wood_yield() > 1:
		tree.harvest_one()
	var h: int = _plague(w, Animal.Kind.STAG, _at(w, 60, 60)).herd
	_plague(w, Animal.Kind.DEER, _at(w, 61, 60), h)
	check(w.am.start_feeding(h) != null, "setup: she goes to the tree with one wood")
	_run(w, 12.0)
	check(w.am.alive_count() == 3 and w.tm.trees.is_empty(), "a young one all the same, and the tree is gone")
	# A wild mother keeps to one wood.
	var full: TreeResource = w.tm.spawn_tree(Vector2i(34, 60), 3)
	var wood: int = full.wood_yield()
	check(w.tm.browse_tree(full) == 1 and full.wood_yield() == wood - 1, "wild animals eat one")
	_free(w)


# --- Fighting back -----------------------------------------------------------------------

func test_a_struck_plague_animal_bites_back() -> void:
	var w: Dictionary = _world()
	var a: Animal = _plague(w, Animal.Kind.DEER, _at(w, 60, 60))
	var foe: Unit = w.um.spawn_unit(WARRIOR_SCENE, 0, _at(w, 66, 60))
	var full: int = foe.health
	_run(w, 1.0)
	check(foe.health == full, "left alone it leaves alone")
	w.am.hurt(a, 5, foe)
	check(a.state == Animal.State.FIGHT and a.foe == foe, "struck, it goes for the warrior")
	_run(w, 2.0)
	check(_dist(a.position, foe.position) <= Balance.HUNT_MELEE_REACH + 0.1, "it closes in")
	check(a.anim_name() == Animal.ANIM_ATTACK, "with the attack sheet while it stands and strikes")
	var before: int = foe.health
	check((full - before) > 0 and (full - before) % Balance.MELEE_PUNCH == 0, "bites of a brave's punch (%d)" % (full - before))
	_run(w, Balance.ATTACK_COOLDOWN * 5.0)
	check(absi((before - foe.health) / Balance.MELEE_PUNCH - 5) <= 1, "at a brave's pace")
	foe.position = _at(w, 100, 60)
	_run(w, 0.5)
	check(a.state != Animal.State.FIGHT and a.foe == null, "it lets go of one that got away")
	var wild: Animal = w.am.add_animal(Animal.Kind.DEER, _at(w, 40, 40))
	var foe2: Unit = w.um.spawn_unit(BRAVE_SCENE, 0, _at(w, 42, 40))
	w.am.hurt(wild, 5, foe2)
	check(wild.state == Animal.State.FLEE, "a wild one still runs")
	_free(w)


func test_an_idle_victim_defends_itself() -> void:
	var w: Dictionary = _world()
	var a: Animal = _plague(w, Animal.Kind.STAG, _at(w, 60, 60))
	var foe: Unit = w.um.spawn_unit(WARRIOR_SCENE, 0, _at(w, 61, 60))
	w.am.hurt(a, 1, foe)
	_run(w, 0.2)
	check(foe.state == Unit.State.HUNT and foe.hunt_animal == a, "the bitten warrior strikes back")
	_free(w)


func test_spells_and_vehicles_have_no_foe_to_bite() -> void:
	var w: Dictionary = _world()
	var a: Animal = _plague(w, Animal.Kind.DEER, _at(w, 60, 60))
	w.am.hurt(a, 5, null, a.position + Vector3(1, 0, 0))
	check(a.state == Animal.State.GRAZE, "harm without a striker: neither flight nor fight")
	var foe: Unit = w.um.spawn_unit(WARRIOR_SCENE, 0, _at(w, 63, 60))
	w.am.throw_animal(a, Vector3(0, 4, 0))
	w.am.hurt(a, 1, foe)
	check(a.state == Animal.State.FLY, "in the air it only remembers him")
	var fought: bool = false
	for i in range(int(5.0 / DT)):
		w.am.tick(DT)
		fought = fought or a.state == Animal.State.FIGHT
	check(fought, "and goes for him once it is up again")
	_free(w)


# --- Tornado (all animals) ------------------------------------------------------------------

func test_the_tornado_whirls_animals_like_units() -> void:
	var w: Dictionary = _world()
	var deer: Animal = w.am.add_animal(Animal.Kind.DEER, _at(w, 60, 60))
	var brave: Unit = w.um.spawn_unit(BRAVE_SCENE, 0, _at(w, 61, 60))
	var vortex: TornadoVortex = TornadoVortex.new()
	vortex.setup(0, _at(w, 60, 61), w.um, w.td, w.bm)
	vortex._redirect = 999.0
	vortex._drift = Vector3.ZERO
	vortex.tick(DT)
	check(deer.state == Animal.State.FLY and deer.carrier == vortex and brave.throw_carrier == vortex,
		"both ride the funnel")
	var round_trip: float = 0.0
	var last: float = atan2(deer.position.z - vortex.position.z, deer.position.x - vortex.position.x)
	var same: bool = true
	var highest: float = 0.0
	while deer.carrier != null and round_trip < 100.0:
		vortex.tick(DT)
		w.am.tick(DT)
		if deer.carrier == null:
			break
		var now: float = atan2(deer.position.z - vortex.position.z, deer.position.x - vortex.position.x)
		round_trip += absf(angle_difference(last, now))
		last = now
		highest = maxf(highest, deer.lift)
		same = same and brave.throw_carrier == vortex and absf(brave.position.y - (deer.position.y + deer.lift)) < 0.01
	check(round_trip > TAU, "round and round it goes (%.1f turns)" % (round_trip / TAU))
	check(absf(highest - vortex.top_height) < 0.3, "up to the tip (%.1f m)" % highest)
	check(same, "level with the brave all the way")
	check(deer.velocity.length() > 10.0 and deer.fall_damage == TornadoVortex.FALL_DAMAGE, "then flung out")
	vortex.done = true
	var hp: int = deer.health
	_run(w, 6.0)
	check(deer.health < hp and deer.state != Animal.State.FLY, "it comes down and is hurt")
	vortex.free()
	_free(w)


func test_a_vanished_tornado_drops_its_animals() -> void:
	var w: Dictionary = _world()
	var a: Animal = _plague(w, Animal.Kind.MONKEY, _at(w, 60, 60))
	var vortex: TornadoVortex = TornadoVortex.new()
	vortex.setup(0, _at(w, 60, 60), w.um, w.td, w.bm)
	vortex.tick(DT)
	for i in range(15):
		vortex.tick(DT)
		w.am.tick(DT)
	check(a.lift > 2.0, "setup: it hangs in the funnel")
	vortex.free()
	_run(w, 5.0)
	check(a.state != Animal.State.FLY and a.lift <= 0.001, "gone in mid-air: it falls and lands")
	_free(w)


func test_the_attack_sheets_are_loaded() -> void:
	var w: Dictionary = _world()
	var r: AnimalRenderer = AnimalRenderer.new()
	r.setup(w.am)
	for kind in Animal.SPRITE_KINDS:
		check(r.animations_of(kind).has(Animal.ANIM_ATTACK), "%s has its attack sheet" % kind)
		var info: Array = r._kinds[kind].table[Animal.ANIM_ATTACK][0]
		check(is_equal_approx(float(info[1]) / float(info[2]), Balance.PLAGUE_FIGHT_COOLDOWN), "one blow lasts one cooldown")
	r.free()
	_free(w)


# --- Save game and renderer ---------------------------------------------------------------

func test_plague_survives_a_save() -> void:
	var w: Dictionary = _world()
	_grove(w)
	w.am.spawn_plague(_at(w, 60, 60), 20)
	w.am.add_animal(Animal.Kind.DEER, _at(w, 30, 60))
	_run(w, 6.0)
	var foe: Unit = w.um.spawn_unit(WARRIOR_SCENE, 0, _at(w, 90, 60))
	var fighter: Animal = w.am.animals[0]
	foe.position = fighter.position + Vector3(6, 0, 0)
	w.am.hurt(fighter, 3, foe)
	var data: Dictionary = w.am.save_state()
	var again: AnimalManager = AnimalManager.new()
	again.setup(w.td, w.nav, w.um, w.bm, w.tm, 1)
	again.load_state(data)
	check(str(again.save_state()) == str(data), "identical after the round trip")
	var plague: int = 0
	for b: Animal in again.animals:
		plague += 1 if b.plague else 0
	check(plague == again.animals.size() - 1, "plague stays plague, the wild one wild")
	check(again.animals[0].health == fighter.health and again.animals[0].max_health == fighter.max_health,
		"hit points above a wild animal's are kept")
	check(again.animals[0].state == Animal.State.GRAZE, "a fight is over after loading")
	again.free()
	_free(w)


func test_the_renderer_grows_with_the_plague() -> void:
	var w: Dictionary = _world()
	var r: AnimalRenderer = AnimalRenderer.new()
	r.setup(w.am)
	for i in range(8):
		w.am.spawn_plague(_at(w, 50 + i * 3, 60), 20)
	for a: Animal in w.am.animals:
		r._register(a)
	var held: int = 0
	for a: Animal in w.am.animals:
		held += 1 if a._render_slot >= 0 else 0
	check(w.am.animals.size() == 160 and held == 160, "160 animals, all drawn (%d)" % held)
	var k: Dictionary = r._kinds[&"monkey"]
	check((k.mm as MultiMesh).instance_count >= 80 and (k.mm as MultiMesh).visible_instance_count == 80, "80 monkeys in one mesh")
	r.free()
	_free(w)
