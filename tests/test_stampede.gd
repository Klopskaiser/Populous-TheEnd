extends TestBase

## Zauber 19 "Stampede" und die Plagetiere (Nutzervorgabe 2026-12-22): Obergrenze ein Tier je
## zwei Baeume (Plage das Vierfache, Lebende bleiben), siebenfache Vermehrung und
## siebenfaches Wachstum, doppelte Lebenspunkte, keine Scheu, der naechste Baum wird gefressen, Junge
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
	am.setup(td, nav, um, bm, tm, 4242, wpm)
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
	check(s.id == &"stampede" and s.max_charges == 4 and s.charge_cost == 170.0 and s.cast_range == 11.0,
		"4 charges, 170 mana, 11 m")
	check(Tribe.SPELL_PREREQUISITES.get(&"stampede", []) == [&"forester"], "charges only with a forester")
	var slot: int = SpellTargeting.HOTKEY_SPELLS.find(&"stampede")
	check(slot >= 0 and InputMap.has_action("cast_spell_%d" % (slot + 1)), "hotkey action exists")
	check(Sidebar.default_spell_entries()[slot]["id"] == &"stampede", "same place in the spell bar")
	check(Handbook._spell_text(&"stampede").contains("16 Plagetiere"), "handbook text")
	for id in [&"aggressive", &"economic", &"defensive"]:
		var p: AIPersonality = AIPersonality.from_id(id)
		check(not p.spell_goals.has(&"stampede") and not p.spell_reserve.has(&"stampede"),
			"%s: the AI leaves it alone" % id)
	var h: HypnosisSpell = HypnosisSpell.new()
	check(h.max_charges == 2 and h.charge_cost == 240.0, "hypnosis: 2 charges, 240 mana")


func test_the_spell_brings_eight_monkeys_and_eight_deer() -> void:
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
	check(w.am.animals.size() == 16 and monkeys == 8, "16 animals, half monkeys (%d / %d)" % [monkeys, w.am.animals.size()])
	check(good, "all plague, grown, at the target, with twice the hit points")
	var pairs: bool = true
	for herd in w.am.herds:
		pairs = pairs and (herd as Array).size() >= 2
	check(pairs, "no herd without a partner")
	_free(w)


func test_they_appear_in_scattered_clusters_and_make_for_the_trees() -> void:
	var w: Dictionary = _world()
	_grove(w, 12)
	var at: Vector3 = _at(w, 64, 64)
	w.am.spawn_plague(at, Balance.STAMPEDE_ANIMALS)
	var far: float = 0.0
	var tight: bool = true
	var off: int = 0
	for herd: Array in w.am.herds:
		for a: Animal in herd:
			far = maxf(far, _dist(a.position, at))
			tight = tight and _dist(a.position, herd[0].position) <= 8.01
			off += 1 if a.state == Animal.State.WANDER else 0
	check(far > 7.0 and far <= Balance.STAMPEDE_RADIUS + 4.0, "spread over the field (%.1f m)" % far)
	check(tight and w.am.herds.size() == 4, "each herd a cluster of its own")
	check(off == 16, "every one sets off at once (%d)" % off)
	var before: Array[float] = []
	for a: Animal in w.am.animals:
		before.append(_tree_dist(w, a.position))
	_run(w, 8.0)
	var near: int = 0
	for a: Animal in w.am.animals.slice(0, 16):
		near += 1 if _tree_dist(w, a.position) <= 2.5 else 0
	check(near >= 14, "eight seconds later they stand at the trees (%d of 16)" % near)
	_free(w)


func _tree_dist(w: Dictionary, p: Vector3) -> float:
	var best: float = INF
	for t: TreeResource in w.tm.trees:
		best = minf(best, _dist(t.position, p))
	return best


func test_a_big_herd_sends_two_or_three_mothers() -> void:
	check(AnimalManager.second_mother_chance(3) == 0.0 and AnimalManager.second_mother_chance(4) == 0.2
		and AnimalManager.second_mother_chance(5) == 1.0 and AnimalManager.second_mother_chance(7) == 1.0,
		"a second one never up to 3 animals, 20 % at 4, always from 5")
	check(AnimalManager.third_mother_chance(4) == 0.0 and AnimalManager.third_mother_chance(5) == 0.5
		and AnimalManager.third_mother_chance(7) == 1.0, "a third one: 50 % at 5, always from 6")
	for size in [4, 5, 6]:
		var mothers: Array[int] = [0, 0, 0, 0]
		var shared: int = 0
		for i in range(200):
			var w: Dictionary = _pair_world if not _pair_world.is_empty() else _make_pair_world()
			_clear_animals(w)
			var h: int = w.am.add_animal(Animal.Kind.MONKEY, _at(w, 60, 60)).herd
			for k in range(size - 1):
				w.am.add_animal(Animal.Kind.MONKEY, _at(w, 61 + k, 60), h)
			w.am._birth_timers[h] = 0.0
			w.am._tick_population(DT)
			var trees: Dictionary = {}
			var feeding: int = 0
			for b: Animal in w.am.herds[h]:
				if b.state == Animal.State.FEED:
					feeding += 1
					trees[b.feed_tree] = true
			mothers[mini(feeding, 3)] += 1
			shared += feeding - trees.size()
		check(shared == 0, "%d animals: each mother has a tree of her own" % size)
		if size == 4:
			check(mothers[1] + mothers[2] == 200 and absi(mothers[2] - 40) < 18, "4 animals: one, at times two (%s)" % [mothers])
		elif size == 5:
			check(mothers[2] + mothers[3] == 200 and absi(mothers[3] - 100) < 22, "5 animals: two or three (%s)" % [mothers])
		else:
			check(mothers[3] == 200, "6 animals: three (%s)" % [mothers])
	_free(_pair_world)
	_pair_world = {}


func test_all_three_mothers_get_their_young() -> void:
	var w: Dictionary = _world()
	_grove(w)
	w.am.fixed_capacity = 50
	var h: int = w.am.add_animal(Animal.Kind.MONKEY, _at(w, 60, 60)).herd
	for k in range(5):
		w.am.add_animal(Animal.Kind.MONKEY, _at(w, 61 + k, 60), h)
	w.am._birth_timers[h] = 0.0
	w.am._tick_population(DT)
	w.am._birth_timers[h] = 1000.0
	_run(w, 25.0)
	check(w.am.alive_count() == 9, "six monkeys, three young ones (%d animals)" % w.am.alive_count())
	check(w.am.herds.size() == 2, "and the herd split")
	_free(w)


var _pair_world: Dictionary = {}


func _make_pair_world() -> Dictionary:
	_pair_world = _world()
	_grove(_pair_world)
	_pair_world.am.fixed_capacity = 50
	return _pair_world


func _clear_animals(w: Dictionary) -> void:
	for a: Animal in w.am.animals:
		if a.body != null:
			a.body.free()
	w.am.animals.clear()
	w.am.herds.clear()
	w.am._birth_timers.clear()
	w.am._harm_dirty = true


func test_both_mothers_get_their_young() -> void:
	var w: Dictionary = _world()
	_grove(w)
	w.am.fixed_capacity = 50
	var h: int = w.am.add_animal(Animal.Kind.STAG, _at(w, 59, 60)).herd
	for k in range(3):
		w.am.add_animal(Animal.Kind.DEER, _at(w, 60 + k, 61), h)
	check(w.am.start_feeding(h) != null and w.am.start_feeding(h) == null, "one at a time as a rule")
	check(w.am.start_feeding(h, true) != null, "a second one on purpose")
	w.am._birth_timers[h] = 1000.0
	_run(w, 20.0)
	check(w.am.alive_count() == 6, "two young ones (%d animals)" % w.am.alive_count())
	_free(w)


func test_plague_meat_is_rare() -> void:
	var w: Dictionary = _world()
	var wild: Animal = w.am.add_animal(Animal.Kind.DEER, _at(w, 60, 60))
	var plague: Animal = _plague(w, Animal.Kind.DEER, _at(w, 62, 60))
	var a: int = 0
	var b: int = 0
	for i in range(1000):
		a += 1 if AnimalHarm.yields_meat(wild) else 0
		b += 1 if AnimalHarm.yields_meat(plague) else 0
	check(a == 1000 and b > 65 and b < 135, "wild always, plague in one of ten (%d of 1000)" % b)
	# A brave whose kill has no meat goes for the next of the herd instead of walking home.
	_plague(w, Animal.Kind.DEER, _at(w, 64, 60), plague.herd)
	var brave: Brave = w.um.spawn_unit(BRAVE_SCENE, 0, _at(w, 61, 60)) as Brave
	brave.order_attack_animal(plague)
	for s in range(100):   # a seed whose next draw is "no meat"
		w.am._rng.seed = s
		if w.am._rng.randf() >= Balance.PLAGUE_MEAT_CHANCE:
			w.am._rng.seed = s
			break
	var next: Animal = w.am.herds[plague.herd][1]
	w.am.hurt(plague, 1000, brave)
	brave._on_hunt_kill(plague)
	check(not brave.hunt_prey and brave.hunt_animal == next, "no prey in hand, on to the next")
	_free(w)


# --- Kills -------------------------------------------------------------------------------

func test_animals_count_as_kills_for_the_werewolf_not_for_golems() -> void:
	var w: Dictionary = _world()
	(w.tribes[0] as Tribe).shaman_kind = ShamanKind.WEREWOLF
	var wolf: Shaman = w.um.spawn_unit(preload("res://scenes/units/shaman.tscn"), 0, _at(w, 60, 60)) as Shaman
	wolf.health = 50
	var deer: Animal = w.am.add_animal(Animal.Kind.DEER, _at(w, 61, 60))
	w.am.hurt(deer, 1000, wolf)
	check(wolf.health == 50 + Balance.WEREWOLF_KILL_HEAL and wolf._kill_heals.size() == 1, "a deer heals her like a unit")
	# Struck by her, dead later of the fire.
	var monkey: Animal = w.am.add_animal(Animal.Kind.MONKEY, _at(w, 62, 60))
	w.am.hurt(monkey, 1, wolf)
	w.am.hurt(monkey, 1000)
	check(wolf._kill_heals.size() == 2, "also one that dies later of her blow")
	var other: Animal = w.am.add_animal(Animal.Kind.MONKEY, _at(w, 63, 60))
	w.am.hurt(other, 1000, w.um.spawn_unit(BRAVE_SCENE, 0, _at(w, 64, 60)))
	check(wolf._kill_heals.size() == 2, "a brave's kill is not hers")
	(w.tribes[0] as Tribe).shaman_kind = ShamanKind.LAMIA
	w.am.hurt(w.am.add_animal(Animal.Kind.DEER, _at(w, 61, 62)), 1000, wolf)
	check(wolf._kill_heals.size() == 2, "nor does it heal another shaman")
	for scene in ["golem", "demon_golem", "genesis_golem", "angel_golem"]:
		var g: Golem = w.um.spawn_unit(load("res://scenes/units/%s.tscn" % scene), 0, _at(w, 80, 80)) as Golem
		g.health -= 50
		var before: Array = [g.health, g.kills, g.max_health]
		w.am.hurt(w.am.add_animal(Animal.Kind.DEER, _at(w, 81, 80)), 1000, g)
		check([g.health, g.kills, g.max_health] == before, "%s: an animal is no kill" % scene)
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


func test_they_breed_and_grow_seven_times_as_fast() -> void:
	var w: Dictionary = _world()
	_grove(w)
	var h: int = _plague(w, Animal.Kind.STAG, _at(w, 60, 60)).herd
	_plague(w, Animal.Kind.DEER, _at(w, 61, 60), h)
	w.am._birth_timers[h] = 0.0
	w.am.tick(DT)
	var t: float = w.am._birth_timers[h]
	check(t >= Balance.ANIMAL_BIRTH_TIME_MIN / 7.0 - 0.1 and t <= Balance.ANIMAL_BIRTH_TIME_MAX / 7.0,
		"next birth in a seventh of the time (%.1f s)" % t)
	var young: Animal = w.am.give_birth(w.am.herds[h][1])
	check(young != null and young.plague and young.max_health == Animal.max_health_of(young.kind, true),
		"their young one is plague")
	_run(w, Balance.ANIMAL_GROW_TIME / 7.0 - 1.0)
	check(not young.is_grown(), "still young shortly before a seventh of the time")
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
		if (herd as Array).size() > Balance.ANIMAL_MONKEY_HERD_MAX + 3:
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


# --- Wood piles (user spec 2026-12-28) ------------------------------------------------------

## A plague pair near `cell` that may have young; returns the hind.
func _pair(w: Dictionary, cell: Vector2i) -> Animal:
	w.am.fixed_capacity = 20
	var h: int = _plague(w, Animal.Kind.STAG, _at(w, cell.x, cell.y)).herd
	return _plague(w, Animal.Kind.DEER, _at(w, cell.x + 1, cell.y), h)


func test_they_eat_from_a_wood_pile_but_leave_the_boards() -> void:
	var w: Dictionary = _world()
	w.tm.spawn_tree(Vector2i(80, 60), 3)
	var pile: WoodPile = w.wpm.create_pile_at(_at(w, 66, 60))
	w.wpm.add_to_pile(pile, 3)
	w.wpm.add_to_pile(pile, 2, true)
	var planks: WoodPile = w.wpm.create_pile_at(_at(w, 63, 60))
	w.wpm.add_to_pile(planks, 5, true)
	var hind: Animal = _pair(w, Vector2i(60, 60))
	check(w.am.start_feeding(hind.herd) == hind and hind.feed_pile == pile and hind.feed_tree == null,
		"past the boards to the nearest pile with wood, nearer than the tree")
	w.am._birth_timers[hind.herd] = 1000.0
	_run(w, 12.0)
	check(pile.amount == 1 and pile.boards == 2, "two wood eaten, the boards stay (%d / %d)" % [pile.amount, pile.boards])
	check(w.am.alive_count() == 3 and hind.food() == null, "and a young one is born")
	check(w.am.start_feeding(hind.herd) != null, "she goes for the last log")
	w.am._birth_timers[hind.herd] = 1000.0
	_run(w, 12.0)
	check(w.am.alive_count() == 4 and pile.amount == 0 and pile.boards == 2, "one is enough, the boards still stay")
	var next: Animal = w.am.start_feeding(hind.herd)
	check(next != null and next.feed_pile == null and next.feed_tree != null, "only boards left: on to the tree")
	check(planks.boards == 5, "a pile of boards is never touched")
	_free(w)


func test_they_eat_a_buildings_stock() -> void:
	for scene in ["wood_depot", "animal_farm"]:
		for turn in range(4):
			var w: Dictionary = _world()
			var b: Building = w.bm.place(load("res://scenes/buildings/%s.tscn" % scene), w.tribes[0],
				Vector2i(66, 58), turn, true)
			check(b != null, "setup: %s stands" % scene)
			if b == null:
				_free(w)
				continue
			b.call("store_wood" if b is WoodDepot else "_store_wood", 25)
			var before: int = w.wpm.total_wood()
			var good: bool = before > 0
			for pile: WoodPile in w.wpm.piles:
				var spot: Vector3 = w.am._spot_beside(pile, _at(w, 60, 60), false)
				good = good and spot != Vector3.INF and w.nav.same_island(spot, _at(w, 60, 60))
			check(good, "%s turned %d: each of its piles can be reached" % [scene, turn])
			var hind: Animal = _pair(w, Vector2i(58, 60))
			check(w.am.start_feeding(hind.herd) == hind and hind.feed_pile != null, "%s: she goes for the stock" % scene)
			w.am._birth_timers[hind.herd] = 1000.0
			_run(w, 16.0)
			check(w.wpm.total_wood() == before - 2 and w.am.alive_count() == 3,
				"%s: two wood of the stock for one young (%d of %d left)" % [scene, w.wpm.total_wood(), before])
			_free(w)


func test_a_pile_used_up_or_burning_feeds_nobody() -> void:
	var w: Dictionary = _world()
	var pile: WoodPile = w.wpm.create_pile_at(_at(w, 66, 60))
	w.wpm.add_to_pile(pile, 2)
	var hind: Animal = _pair(w, Vector2i(60, 60))
	check(w.am.start_feeding(hind.herd) == hind, "setup: she sets off")
	w.am._birth_timers[hind.herd] = 1000.0
	w.wpm.take_from_pile(pile, 2)   # a brave was faster: the pile is freed
	_run(w, 12.0)
	check(hind.state != Animal.State.FEED and hind.food() == null and w.am.alive_count() == 2, "no wood, no young")
	var fire: WoodPile = w.wpm.create_pile_at(_at(w, 66, 60))
	w.wpm.add_to_pile(fire, 5)
	fire.ignite()
	check(w.am.start_feeding(hind.herd) == null, "they keep off a burning pile")
	_free(w)


func test_wild_animals_leave_the_piles_alone() -> void:
	var w: Dictionary = _world()
	w.am.fixed_capacity = 20
	w.wpm.add_to_pile(w.wpm.create_pile_at(_at(w, 63, 60)), 5)
	var h: int = w.am.add_animal(Animal.Kind.STAG, _at(w, 60, 60)).herd
	w.am.add_animal(Animal.Kind.DEER, _at(w, 61, 60), h)
	check(w.am.start_feeding(h) == null, "a pile is no food for them")
	_free(w)


func test_feeding_at_a_pile_survives_a_save() -> void:
	var w: Dictionary = _world()
	var pile: WoodPile = w.wpm.create_pile_at(_at(w, 66, 60))
	w.wpm.add_to_pile(pile, 5)
	var hind: Animal = _pair(w, Vector2i(60, 60))
	w.am.start_feeding(hind.herd)
	var data: Dictionary = w.am.save_state()
	var again: AnimalManager = AnimalManager.new()
	again.setup(w.td, w.nav, w.um, w.bm, w.tm, 1, w.wpm)
	again.load_state(data)
	check(str(again.save_state()) == str(data), "identical after the round trip")
	check(again.animals[1].state == Animal.State.FEED and again.animals[1].feed_pile == pile, "she still goes for her pile")
	again.free()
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


func test_plague_monkeys_hit_as_hard_as_a_kick() -> void:
	var w: Dictionary = _world()
	var a: Animal = _plague(w, Animal.Kind.MONKEY, _at(w, 60, 60))
	var foe: Unit = w.um.spawn_unit(WARRIOR_SCENE, 0, _at(w, 61, 60))
	var full: int = foe.health
	w.am.hurt(a, 5, foe)
	w.am.tick(DT)
	check(full - foe.health == Balance.MELEE_KICK and Balance.MELEE_KICK > Balance.MELEE_PUNCH,
		"one blow is a brave's kick (%d)" % (full - foe.health))
	_free(w)


func test_an_idle_victim_defends_itself() -> void:
	var w: Dictionary = _world()
	var a: Animal = _plague(w, Animal.Kind.STAG, _at(w, 60, 60))
	var foe: Unit = w.um.spawn_unit(WARRIOR_SCENE, 0, _at(w, 61, 60))
	w.am.hurt(a, 1, foe)
	_run(w, 0.2)
	check(foe.state == Unit.State.HUNT and foe.hunt_animal == a, "the bitten warrior strikes back")
	_free(w)


func test_spells_have_no_foe_to_bite() -> void:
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


# --- Vehicles and the defence of the bitten (user spec 2026-12-28) ---------------------------

const VEHICLES: String = "res://scenes/units/%s.tscn"


## Units, projectiles and animals together (a real fight).
func _fight(w: Dictionary, seconds: float, until: Callable = Callable()) -> bool:
	for i in range(int(seconds / DT)):
		for u in w.um.units.duplicate():
			if is_instance_valid(u):
				u.tick(DT)
		w.um.tick(DT)
		w.am.tick(DT)
		if until.is_valid() and until.call():
			return true
	return false


func _vehicle(w: Dictionary, scene: String, cell: Vector2i, member: String = "brave", n: int = -1) -> CrewedVehicle:
	var v: CrewedVehicle = w.um.spawn_unit(load(VEHICLES % scene), 0, _at(w, cell.x, cell.y)) as CrewedVehicle
	for i in range(v.max_crew if n < 0 else n):
		var u: Unit = w.um.spawn_unit(load(VEHICLES % member), 0, v.position)
		u.order_crew(v)
		v.on_crew_boarded(u)
	return v


func _hp(crew: Array) -> int:
	var sum: int = 0
	for m in crew:
		sum += m.health if is_instance_valid(m) else 0
	return sum


func test_struck_by_a_vehicle_it_goes_for_the_crew_outside() -> void:
	for scene in ["siege_engine", "fire_ram", "crossbow_flak"]:
		var w: Dictionary = _world()
		var v: CrewedVehicle = _vehicle(w, scene, Vector2i(60, 60))
		var crew: Array = v.crew.duplicate()
		_fight(w, 0.5)   # to their posts
		var a: Animal = _plague(w, Animal.Kind.STAG, _at(w, 68, 60))
		w.am.hurt(a, 1, v)
		var nearest: float = INF
		for m in crew:
			nearest = minf(nearest, _dist(m.position, a.position))
		check(a.state == Animal.State.FIGHT and a.foe in crew and a.foe_vehicle == v
			and is_equal_approx(_dist(a.foe.position, a.position), nearest), "%s: the nearest of its crew" % scene)
		var full: int = _hp(crew)
		_run(w, 4.0)   # the animals alone: nobody shoots back here
		check(_hp(crew) < full, "%s: and bites" % scene)
		var first: Unit = a.foe
		first.take_damage(1000)
		w.am.tick(DT)
		check(a.state == Animal.State.FIGHT and a.foe != first and a.foe in crew, "%s: then the next one" % scene)
		for m in crew:
			if is_instance_valid(m) and m.state != Unit.State.DEAD:
				m.take_damage(1000)
		w.am.tick(DT)
		check(a.state != Animal.State.FIGHT and a.foe == null and a.foe_vehicle == null, "%s: the empty machine is no foe" % scene)
		_free(w)


func test_a_steam_tank_is_bitten_itself() -> void:
	for scene in ["steam_tank_cannon", "steam_tank_crossbow"]:
		var w: Dictionary = _world()
		var tank: CrewedVehicle = _vehicle(w, scene, Vector2i(60, 60), "technician")
		_fight(w, 0.2)
		for off in [Vector3(9, 0, 0), Vector3(0, 0, 9)]:
			var a: Animal = _plague(w, Animal.Kind.STAG, tank.position + off)
			w.am.hurt(a, 1, tank)
			check(a.state == Animal.State.FIGHT and a.foe == tank, "%s: it goes for the tank" % scene)
			var full: int = tank.health
			_run(w, 4.0)
			check(tank.health < full, "%s: and bites the hull" % scene)
			check(_dist(tank.nearest_hull_point(a.position), a.position) <= Balance.HUNT_MELEE_REACH + 0.05
				and not tank.body_covers(a.position), "%s: from beside it" % scene)
			w.am.hurt(a, 1000)
		_free(w)


func test_an_airship_and_its_passengers_are_out_of_reach() -> void:
	var w: Dictionary = _world()
	var ship: CrewedVehicle = _vehicle(w, "airship", Vector2i(60, 60), "firewarrior", 2)
	var a: Animal = _plague(w, Animal.Kind.DEER, _at(w, 63, 60))
	w.am.hurt(a, 1, ship)
	w.am.hurt(a, 1, ship.crew[0])
	check(a.state != Animal.State.FIGHT and a.foe == null, "nobody to bite")
	_free(w)


## The crew's machine meets the charging animal with fire, without an order.
func test_vehicles_fire_at_the_attacking_animal() -> void:
	for c in [["siege_engine", "brave", 14], ["fire_ram", "brave", 10], ["crossbow_flak", "brave", 12],
			["steam_tank_cannon", "technician", 12], ["steam_tank_crossbow", "technician", 12]]:
		var w: Dictionary = _world()
		var v: CrewedVehicle = _vehicle(w, c[0], Vector2i(60, 60), c[1])
		_fight(w, 0.5)
		var a: Animal = _plague(w, Animal.Kind.STAG, _at(w, 60 + c[2], 60))
		w.am.hurt(a, 1, v)
		var fired: Array = [false]
		var dead: bool = _fight(w, 40.0, func() -> bool:
			fired[0] = fired[0] or (v.state == Unit.State.HUNT and v.hunt_animal == a)
			return not a.is_alive())
		check(fired[0], "%s takes aim at it" % c[0])
		check(dead, "%s: the animal is killed" % c[0])
		_fight(w, 2.0)
		check(v.state == Unit.State.IDLE and v.hunt_animal == null, "%s stands idle after" % c[0])
		var posts: int = 0
		for m in v.crew:
			posts += 1 if is_instance_valid(m) and m.state == Unit.State.CREW else 0
		check(posts == v.crew.size() and posts >= v.max_crew / 2, "%s: the crew is at its posts (%d)" % [c[0], posts])
		_free(w)


func test_crew_fights_by_hand_when_the_machine_cannot_fire() -> void:
	var w: Dictionary = _world()
	var v: CrewedVehicle = _vehicle(w, "siege_engine", Vector2i(60, 60))
	_fight(w, 0.5)
	var member: Unit = v.crew[0]
	var a: Animal = _plague(w, Animal.Kind.DEER, member.position + (member.position - v.position).normalized())
	check((v as SiegeEngine).too_close(a.position), "setup: inside the minimum range")
	w.am.hurt(a, 1, v)
	var by_hand: Array = [false]
	var killed: bool = _fight(w, 40.0, func() -> bool:
		for m in v.crew:
			by_hand[0] = by_hand[0] or (is_instance_valid(m) and m.state == Unit.State.HUNT and m.hunt_animal == a)
		return not a.is_alive())
	check(by_hand[0] and killed, "the crew strikes back until it is dead")
	_fight(w, 2.0)
	var posts: int = 0
	for m in v.crew:
		posts += 1 if m.state == Unit.State.CREW else 0
	check(posts == v.max_crew and member.siege_engine == v, "together, so nobody falls, and all return to their posts (%d)" % posts)
	_free(w)


func test_a_defence_does_not_end_the_march_or_the_siege() -> void:
	var w: Dictionary = _world()
	var goal: Vector3 = _at(w, 90, 60)
	var foe: Unit = w.um.spawn_unit(WARRIOR_SCENE, 0, _at(w, 60, 60))
	foe.order_move(goal, false, true)
	_fight(w, 0.5)
	var a: Animal = _plague(w, Animal.Kind.DEER, foe.position + Vector3(1.0, 0, 1.0))
	w.am.hurt(a, 1, foe)
	check(_fight(w, 5.0, func() -> bool: return foe.state == Unit.State.HUNT), "on an attack-move he turns on it")
	_fight(w, 60.0, func() -> bool: return _dist(foe.position, goal) < 1.5)
	check(not a.is_alive() and _dist(foe.position, goal) < 1.5, "kills it and marches on to his goal")
	# A plain move: he runs on, only every third bite makes him turn.
	foe.order_move(_at(w, 60, 60))
	var b: Animal = _plague(w, Animal.Kind.MONKEY, _at(w, 30, 30))
	foe.defend_against_animal(b, false)
	foe.defend_against_animal(b, true)
	foe.defend_against_animal(b, true)
	check(foe.state == Unit.State.MOVE, "a fleeing unit keeps running at first")
	foe.defend_against_animal(b, true)
	check(foe.state == Unit.State.HUNT, "the third bite makes it turn")
	# Busy with an enemy unit: that one first.
	var enemy: Unit = w.um.spawn_unit(WARRIOR_SCENE, 1, foe.position + Vector3(1, 0, 0))
	foe.order_attack(enemy)
	foe.defend_against_animal(b, true)
	check(foe.state == Unit.State.ATTACK and foe.attack_target == enemy, "whoever has a target keeps it")
	# At a building: the animal first, then the building again.
	var hut: Building = w.bm.place(HUT_SCENE, w.tribes[1], Vector2i(40, 90), 0, true)
	var fw: Unit = w.um.spawn_unit(load(VEHICLES % "firewarrior"), 0, _at(w, 42, 84))
	fw.order_attack_building(hut)
	var c: Animal = _plague(w, Animal.Kind.DEER, _at(w, 46, 84))
	fw.defend_against_animal(c, false)
	check(fw.state == Unit.State.HUNT and fw.hunt_animal == c, "off the building")
	w.am.hurt(c, 1000)
	fw.tick(DT)
	check(fw.state == Unit.State.ATTACK and fw.attack_building == hut, "and back to it")
	_free(w)


func test_a_driving_tank_fires_at_the_animal_and_drives_on() -> void:
	var w: Dictionary = _world()
	var tank: CrewedVehicle = _vehicle(w, "steam_tank_crossbow", Vector2i(40, 60), "technician")
	_fight(w, 0.2)
	tank.order_move(_at(w, 90, 60))
	_fight(w, 1.0)
	var a: Animal = _plague(w, Animal.Kind.STAG, tank.position + Vector3(9, 0, 1))
	w.am.hurt(a, 1, tank)
	var moving: Array = [true]
	var dead: bool = _fight(w, 14.0, func() -> bool:
		moving[0] = moving[0] and tank.state == Unit.State.MOVE
		return not a.is_alive())
	check(dead, "it shoots the attacker")
	check(moving[0], "and never stops for it")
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
