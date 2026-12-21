extends TestBase

## KI je Schamanin (Phase 10n Schritt 6, plans/10n_shaman_kinds.md): erst das Wesen,
## darueber legt AIPersonality.apply_shaman die Schamaninnen-Schicht —
## Werwoelfin mehr Krieger und eine Foersterei mehr, Harpie fruehe Werkstatt und
## Werft, Fuchsmagierin Ritualkammern mit Opfertakt und Golem-Zauber vorn, Lamia
## frueher Tempel und mehr Prediger und Feuerkrieger. Die Kasernenrechnung nimmt
## das Tempo des Stammes.

const BRAVE_SCENE: PackedScene = preload("res://scenes/units/brave.tscn")
const CHAMBER_SCENE: PackedScene = preload("res://scenes/buildings/ritual_chamber.tscn")
const TEMPLE_SCENE: PackedScene = preload("res://scenes/buildings/temple.tscn")
const WATCHTOWER_SCENE: PackedScene = preload("res://scenes/buildings/watchtower.tscn")


func _flat_terrain(h: float = 5.0) -> TerrainData:
	var td: TerrainData = TerrainData.new()
	for i in range(td.heights.size()):
		td.heights[i] = h
	return td


func _make_world(kind: StringName) -> Dictionary:
	var td: TerrainData = _flat_terrain()
	var nav: NavGrid = NavGrid.new(td)
	var tribe: Tribe = Tribe.new(0)
	tribe.shaman_kind = kind
	var enemy: Tribe = Tribe.new(1)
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
	return {"td": td, "nav": nav, "tribe": tribe, "enemy": enemy, "unit_manager": um,
		"bm": bm, "tm": tm, "wpm": wpm, "commands": tc}


func _free_world(w: Dictionary) -> void:
	w.commands.free()
	w.tm.free()
	w.bm.free()
	w.unit_manager.free()
	w.wpm.free()


func _make_ai(w: Dictionary) -> AIController:
	var ai: AIController = AIController.new()
	ai.setup(w.tribe, w.commands, w.unit_manager, w.bm, w.tm, w.nav, Vector2i(30, 30))
	return ai


func _shares_sum(p: AIPersonality) -> float:
	return p.share_warrior + p.share_firewarrior + p.share_preacher


## Counts of a tribe whose first temple stands (all early rungs done).
func _temple_counts() -> Dictionary:
	return {"hut": 6, "warrior_camp": 1, "wood_depot": 1, "firewarrior_camp": 1,
		"temple": 1, "braves": 30, "population": 40, "housing_capacity": 200}


# --- Personality layer (pure) -----------------------------------------------------

func test_classic_changes_nothing() -> void:
	for id in AIPersonality.IDS:
		var plain: AIPersonality = AIPersonality.from_id(id)
		var p: AIPersonality = AIPersonality.from_id(id)
		p.apply_shaman(ShamanKind.CLASSIC)
		check(p.shaman == &"classic" and p.share_warrior == plain.share_warrior
			and p.share_preacher == plain.share_preacher and not p.early_temple
			and not p.early_vehicles and p.ritual_chambers == 0
			and p.extra_foresters == 0 and p.extra_shops == 0
			and p.spell_goals == plain.spell_goals,
			"%s: the classic shaman leaves the personality as it is" % id)


func test_werewolf_layer() -> void:
	for id in AIPersonality.IDS:
		var plain: AIPersonality = AIPersonality.from_id(id)
		var p: AIPersonality = AIPersonality.from_id(id)
		p.apply_shaman(ShamanKind.WEREWOLF)
		check(is_equal_approx(p.share_warrior, plain.share_warrior + 0.1)
			and is_equal_approx(p.share_firewarrior, plain.share_firewarrior - 0.1)
			and is_equal_approx(p.share_preacher, plain.share_preacher),
			"%s: +0,1 warriors at the expense of firewarriors" % id)
		check(is_equal_approx(_shares_sum(p), 1.0), "%s: the mix still adds up" % id)
		check(p.extra_foresters == 1, "%s: one forester more" % id)
		check(p.kind == plain.kind and p.first_wave == plain.first_wave,
			"%s: the personality stays" % id)


func test_layer_applies_once() -> void:
	var p: AIPersonality = AIPersonality.aggressive()
	p.apply_shaman(ShamanKind.WEREWOLF)
	var once: float = p.share_warrior
	p.apply_shaman(ShamanKind.WEREWOLF)
	p.apply_shaman(ShamanKind.LAMIA)
	check(p.share_warrior == once and p.shaman == ShamanKind.WEREWOLF and not p.early_temple,
		"a second apply_shaman changes nothing")


func test_harpy_layer() -> void:
	var p: AIPersonality = AIPersonality.economic()
	p.apply_shaman(ShamanKind.HARPY)
	check(p.early_vehicles and p.extra_shops == 1, "harpy: early vehicles, one shop more")
	check(p.share_warrior == AIPersonality.economic().share_warrior, "harpy: army mix as is")


func test_fox_mage_layer() -> void:
	for id in AIPersonality.IDS:
		var plain: AIPersonality = AIPersonality.from_id(id)
		var p: AIPersonality = AIPersonality.from_id(id)
		p.apply_shaman(ShamanKind.FOX_MAGE)
		check(p.ritual_chambers == 2, "%s: fox mage builds ritual chambers" % id)
		check(p.spell_goals[0] == &"golem" and p.spell_goals[1] == &"demon_golem",
			"%s: the golem spells come first (%s)" % [id, str(p.spell_goals)])
		check(p.spell_goals.size() == plain.spell_goals.size()
			+ (0 if plain.spell_goals.has(&"golem") else 1)
			+ (0 if plain.spell_goals.has(&"demon_golem") else 1),
			"%s: no goal twice, none lost" % id)
		for goal in plain.spell_goals:
			check(p.spell_goals.has(goal), "%s: keeps %s" % [id, goal])
	var f: AIPersonality = AIPersonality.aggressive()
	f.apply_shaman(ShamanKind.FOX_MAGE)
	check(f.ritual_target(40) == 1 and f.ritual_target(Balance.AI_RITUAL_SECOND_POP) == 2,
		"one chamber, a second from %d followers" % Balance.AI_RITUAL_SECOND_POP)
	check(AIPersonality.aggressive().ritual_target(500) == Balance.AI_GOLEM_KEY_CHAMBERS,
		"without her: only the golem key (2026-12-20, before none)")


func test_lamia_layer() -> void:
	for id in AIPersonality.IDS:
		var plain: AIPersonality = AIPersonality.from_id(id)
		var p: AIPersonality = AIPersonality.from_id(id)
		p.apply_shaman(ShamanKind.LAMIA)
		check(p.early_temple, "%s: the temple early" % id)
		check(p.share_preacher > plain.share_preacher
			and p.share_firewarrior > plain.share_firewarrior
			and p.share_warrior < plain.share_warrior,
			"%s: more preachers and firewarriors, fewer warriors (%.2f/%.2f/%.2f)" % [
				id, p.share_warrior, p.share_firewarrior, p.share_preacher])
		check(p.share_warrior >= Balance.AI_SHAMAN_SHARE_MIN - 0.0001,
			"%s: warriors keep their minimum" % id)
		check(is_equal_approx(_shares_sum(p), 1.0), "%s: the mix still adds up" % id)


# --- Build order and targets (pure) ------------------------------------------------

func test_faster_camps_need_fewer_of_them() -> void:
	# 120 braves/min, half of them warriors: 60/min at 30/min per barracks (2 s) =
	# 2 camps; the werewolf's barracks train 60/min -> 1.
	var shares: Array = [0.5, 0.25, 0.25]
	var plain: Dictionary = AIState.camp_targets(120.0, shares)
	var wolf: Dictionary = AIState.camp_targets(120.0, shares, {&"warrior_camp": 2.0})
	check(int(plain[&"warrior_camp"]) == 2 and int(wolf[&"warrior_camp"]) == 1,
		"werewolf: half the barracks (%d -> %d)" % [plain[&"warrior_camp"], wolf[&"warrior_camp"]])
	check(int(wolf[&"temple"]) == int(plain[&"temple"]), "the other camps unchanged")
	var big: Dictionary = AIState.camp_targets(120.0, [0.2, 0.4, 0.4])
	var lamia: Dictionary = AIState.camp_targets(120.0, [0.2, 0.4, 0.4],
		{&"temple": 2.0, &"firewarrior_camp": 2.0})
	check(int(lamia[&"temple"]) < int(big[&"temple"])
		and int(lamia[&"firewarrior_camp"]) < int(big[&"firewarrior_camp"]),
		"lamia: fewer temples and fire temples for the same stream")


func test_extra_foresters_and_shops() -> void:
	check(AIState.forester_target(10, 1) == AIState.forester_target(10) + 1,
		"one forester more")
	check(AIState.forester_target(1000, 1) == Balance.AI_MAX_FORESTERS + 1,
		"also above the cap")
	check(AIState.workshop_target(10, 1) == AIState.workshop_target(10) + 1,
		"one shop more")
	check(AIState.workshop_target(1000, 1) == Balance.AI_MAX_SHOPS_PER_KIND + 1,
		"also above the cap")


func test_lamia_builds_her_temple_early() -> void:
	var c: Dictionary = {"hut": 6, "warrior_camp": 1, "wood_depot": 1,
		"firewarrior_camp": 1, "target_huts": 12, "braves": 30, "population": 40,
		"housing_capacity": 200}
	check(AIState.next_building_kind(c) == &"hut", "without her: more huts first")
	c["early_temple"] = true
	check(AIState.next_building_kind(c) == &"temple", "lamia: the temple right away")
	c["temple"] = 1
	check(AIState.next_building_kind(c) == &"hut", "then the huts")


func test_harpy_builds_workshop_and_wharf_after_the_temple() -> void:
	# A brave stream that still wants more camps: without her the camps come first,
	# the shops only at the end of the ladder (or from AI_FIRST_SHOPS_POP on).
	var c: Dictionary = _temple_counts()
	c["brave_stream"] = 120.0
	var plain: StringName = AIState.next_building_kind(c)
	check(plain != &"workshop" and plain != &"training_hall",
		"without her: camps before the shops (%s)" % plain)
	c["early_vehicles"] = true
	check(AIState.next_building_kind(c) == &"workshop", "harpy: the workshop first")
	c["workshop"] = 1
	check(AIState.next_building_kind(c) == &"training_hall", "then the training hall")
	c["training_hall"] = 1
	check(AIState.next_building_kind(c) != &"airship_wharf",
		"no wharf while the hall is a site")
	c["training_hall_ready"] = 1
	check(AIState.next_building_kind(c) == &"airship_wharf", "then the wharf")


func test_fox_mage_builds_her_ritual_chamber() -> void:
	var c: Dictionary = _temple_counts()
	check(AIState.next_building_kind(c) != &"ritual_chamber", "without her: never")
	c["ritual_target"] = 1
	check(AIState.next_building_kind(c) == &"watchtower",
		"no finished watchtower yet: the key tower first (2026-12-21)")
	c["watchtower"] = 1
	check(AIState.next_building_kind(c) != &"ritual_chamber",
		"not before the watchtower is finished")
	c["ritual_unlocked"] = true
	check(AIState.next_building_kind(c) == &"ritual_chamber", "fox mage: after the temple")
	c["ritual_chamber"] = 1
	check(AIState.next_building_kind(c) != &"ritual_chamber", "one is enough for now")


func test_ritual_batch() -> void:
	check(AIState.ritual_batch(30, 10, false, false, false, 4) == Balance.AI_RITUAL_BATCH,
		"surplus braves go in (capped per tick)")
	check(AIState.ritual_batch(11, 10, false, false, false, 4) == 1, "only the surplus")
	check(AIState.ritual_batch(10, 10, true, false, false, 4) == 0,
		"never below the economy crew")
	check(AIState.ritual_batch(30, 10, true, false, true, 4) == 0,
		"never under a serious threat")
	check(AIState.ritual_batch(30, 10, false, true, false, 4) == 0,
		"not while a wave is gathered ...")
	check(AIState.ritual_batch(30, 10, true, true, false, 4) > 0,
		"... unless the housing is full")
	check(AIState.ritual_batch(30, 10, false, false, false, 0) == 0, "not with full queues")


# --- Controller -------------------------------------------------------------------

func test_controller_applies_the_tribe_shaman() -> void:
	var w: Dictionary = _make_world(ShamanKind.FOX_MAGE)
	var ai: AIController = _make_ai(w)
	check(ai.personality.ritual_chambers == 2, "setup lays the shaman over the default")
	ai.apply_personality(AIPersonality.economic())
	check(ai.personality.kind == AIPersonality.Kind.ECONOMIC
		and ai.personality.ritual_chambers == 2, "and over the chosen personality")
	var saved: Dictionary = ai.save_state()
	var loaded: AIController = _make_ai(w)
	loaded.load_state(saved)
	check(loaded.personality.kind == AIPersonality.Kind.ECONOMIC
		and loaded.personality.shaman == ShamanKind.FOX_MAGE,
		"a loaded AI gets its shaman layer again")
	ai.free()
	loaded.free()
	_free_world(w)


func test_ritual_tick_sends_surplus_braves() -> void:
	var w: Dictionary = _make_world(ShamanKind.FOX_MAGE)
	var ai: AIController = _make_ai(w)
	var chamber: RitualChamber = w.bm.place(CHAMBER_SCENE, w.tribe, Vector2i(30, 30), 0, true) \
		as RitualChamber
	for i in range(Balance.AI_MIN_ECONOMY_BRAVES + 6):
		w.unit_manager.spawn_unit(BRAVE_SCENE, 0, w.nav.cell_to_world(Vector2i(36 + i % 5, 36 + i / 5)))
	ai.state = AIState.State.BUILD
	var cache: AIController.TickCache = ai.build_tick_cache()
	check(cache.ritual_chambers.size() == 1 and cache.planned[&"ritual_chamber"] == 1,
		"the cache knows the chamber")
	ai._tick_ritual(cache, false)
	check(chamber.queue_load() == Balance.AI_RITUAL_BATCH,
		"surplus braves go into the chamber (%d)" % chamber.queue_load())
	check(ai.sacrifices_ordered == Balance.AI_RITUAL_BATCH, "counted for the diagnosis")
	# Gathering a wave without full housing (no huts at all here): nobody.
	var before: int = chamber.queue_load()
	ai.state = AIState.State.TRAIN
	ai._tick_ritual(ai.build_tick_cache(), false)
	check(chamber.queue_load() == before, "no sacrifice while a wave is gathered")
	ai.state = AIState.State.BUILD
	ai._tick_ritual(ai.build_tick_cache(), true)
	check(chamber.queue_load() == before, "none under a serious threat")
	ai.free()
	_free_world(w)


func test_no_ritual_tick_without_the_fox_mage() -> void:
	var w: Dictionary = _make_world(ShamanKind.WEREWOLF)
	var ai: AIController = _make_ai(w)
	var chamber: RitualChamber = w.bm.place(CHAMBER_SCENE, w.tribe, Vector2i(30, 30), 0, true) \
		as RitualChamber
	for i in range(Balance.AI_MIN_ECONOMY_BRAVES + 6):
		w.unit_manager.spawn_unit(BRAVE_SCENE, 0, w.nav.cell_to_world(Vector2i(36 + i % 5, 36 + i / 5)))
	ai.state = AIState.State.BUILD
	ai._tick_ritual(ai.build_tick_cache(), false)
	check(chamber.queue_load() == 0, "other shamans never sacrifice")
	ai.free()
	_free_world(w)


## Since 2026-12-21: temple -> watchtower -> ritual chamber.
func test_a_finished_watchtower_unlocks_the_chamber() -> void:
	var w: Dictionary = _make_world(ShamanKind.FOX_MAGE)
	var ai: AIController = _make_ai(w)
	check(not w.tribe.building_unlocked(&"ritual_chamber"), "locked without a tower")
	w.bm.place(TEMPLE_SCENE, w.tribe, Vector2i(30, 30), 0, true)
	check(not w.tribe.building_unlocked(&"ritual_chamber"), "a temple alone is not enough")
	check(w.tribe.building_unlocked(&"watchtower"), "it unlocks the watchtower")
	w.bm.place(WATCHTOWER_SCENE, w.tribe, Vector2i(40, 30), 0, true)
	check(w.tribe.building_unlocked(&"ritual_chamber"), "a finished watchtower unlocks it")
	ai.free()
	_free_world(w)


func test_every_buildable_kind_has_scene_and_footprint() -> void:
	# The ritual chamber once had a scene but no footprint: _tick_build crashed the
	# first time the fox mage's AI wanted one (diag_ai_match, 2026-12-12).
	for kind in AIController.BUILD_SCENES.keys():
		check(AIController.BUILD_FOOTPRINTS.has(kind), "%s: footprint known" % kind)
	for kind in AIController.BUILD_FOOTPRINTS.keys():
		check(AIController.BUILD_SCENES.has(kind), "%s: scene known" % kind)
