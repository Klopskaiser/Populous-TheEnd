extends TestBase

## Zaubersperre und Balancing (Nutzervorgabe 2026-12-20): the four golem spells hold
## ONE charge and charge only while a finished ritual chamber stands, tree growth
## only with a finished forester; the forester itself needs a finished barracks.
## Locked spells take no mana, stored charges stay castable. The AI builds one
## ritual chamber as the golem key and leaves locked spells out of its charge plan.

const TICK: float = 0.1

const WARRIOR_CAMP_SCENE: PackedScene = preload("res://scenes/buildings/warrior_camp.tscn")
const FORESTER_SCENE: PackedScene = preload("res://scenes/buildings/forester.tscn")
const RITUAL_CHAMBER_SCENE: PackedScene = preload("res://scenes/buildings/ritual_chamber.tscn")

const GOLEM_SPELLS: Array[StringName] = [&"golem", &"demon_golem", &"genesis_golem", &"angel_golem"]
## The golem spells the ritual chamber unlocks (the genesis golem follows the animal farm
## since 2026-12-21).
const CHAMBER_SPELLS: Array[StringName] = [&"golem", &"demon_golem", &"angel_golem"]
## Need a finished forester (Stampede since 2026-12-29).
const FORESTER_SPELLS: Array[StringName] = [&"tree_growth", &"stampede"]
const ANIMAL_FARM_SCENE: PackedScene = preload("res://scenes/buildings/animal_farm.tscn")


func _flat_terrain(h: float = 5.0) -> TerrainData:
	var td: TerrainData = TerrainData.new()
	for i in range(td.heights.size()):
		td.heights[i] = h
	return td


func _make_world() -> Dictionary:
	var td: TerrainData = _flat_terrain()
	var nav: NavGrid = NavGrid.new(td)
	var tribe0: Tribe = Tribe.new(0)
	var tribe1: Tribe = Tribe.new(1)
	var tm: TreeManager = TreeManager.new()
	tm.setup(td, nav)
	var wpm: WoodPileManager = WoodPileManager.new()
	wpm.setup(td)
	var um: UnitManager = UnitManager.new()
	um.setup(td, nav, [tribe0, tribe1] as Array[Tribe], tm, wpm)
	var bm: BuildingManager = BuildingManager.new()
	bm.setup(td, nav, um, wpm)
	um.building_manager = bm
	var tc: TribeCommands = TribeCommands.new()
	tc.setup(nav, bm, um, tm)
	tribe0.set_spells(Spell.create_player_set())
	return {"td": td, "nav": nav, "tribe": tribe0, "tribe1": tribe1,
		"unit_manager": um, "building_manager": bm, "tree_manager": tm,
		"wood_pile_manager": wpm, "commands": tc}


func _free_world(w: Dictionary) -> void:
	w.commands.free()
	w.tree_manager.free()
	w.wood_pile_manager.free()
	w.building_manager.free()
	w.unit_manager.free()


func _tick_world(w: Dictionary) -> void:
	w.building_manager.tick(TICK)
	w.unit_manager.tick(TICK)
	(w.tribe as Tribe).tick(TICK)


# --- Values ----------------------------------------------------------------------------

func test_golem_spells_hold_one_charge() -> void:
	var by_id: Dictionary = {}
	for s in Spell.create_player_set():
		by_id[s.id] = s
	for id in GOLEM_SPELLS:
		check(by_id.has(id) and (by_id[id] as Spell).max_charges == 1,
			"%s holds one charge" % id)
	for e in Sidebar.default_spell_entries():
		if e["id"] == &"genesis_golem":
			# Since 2026-12-21 the genesis golem follows the animal farm.
			check(int(e["max_charges"]) == 1 and String(e.get("requires", "")) == "Tierzucht",
				"sidebar: genesis golem one pip, needs the animal farm")
		elif e["id"] in GOLEM_SPELLS:
			check(int(e["max_charges"]) == 1 and String(e.get("requires", "")) == "Ritualkammer",
				"sidebar: %s one pip, needs the ritual chamber" % e["id"])
		elif e["id"] in FORESTER_SPELLS:
			check(String(e.get("requires", "")) == "Försterei", "sidebar: %s needs the forester" % e["id"])
		elif e["id"] == &"god_vision":
			# Göttervision (2026-12-22, test_god_vision.gd).
			check(String(e.get("requires", "")) == "Verstärkter Wachturm",
				"sidebar: Göttervision needs the reinforced watchtower")
		else:
			check(not e.has("requires"), "sidebar: %s has no prerequisite" % e["id"])


# --- Spell locks -----------------------------------------------------------------------

func test_locks_follow_the_buildings() -> void:
	var w: Dictionary = _make_world()
	var t: Tribe = w.tribe
	for id in GOLEM_SPELLS:
		check(t.get_spell(id).locked and not t.spell_unlocked(id), "%s locked at the start" % id)
	for id in FORESTER_SPELLS:
		check(t.get_spell(id).locked, "%s locked at the start" % id)
	check(not t.get_spell(&"fireball").locked and t.spell_unlocked(&"fireball"),
		"fireball has no prerequisite")
	t.grant_bonus_mana(20000.0)
	check(t.get_spell(&"golem").charges == 0 and t.get_spell(&"golem").charge_mana == 0.0,
		"a locked golem spell takes no mana")
	check(t.get_spell(&"fireball").is_full(), "the open spells charge")
	check(t.seconds_to_next_charge(t.get_spell(&"golem")) == INF, "no forecast while locked")

	# A chamber under construction does not count.
	var site: Building = w.building_manager.place(RITUAL_CHAMBER_SCENE, t, Vector2i(30, 30), 0, false)
	_tick_world(w)
	check(site.under_construction and t.get_spell(&"golem").locked,
		"a chamber under construction does not unlock")
	var chamber: Building = w.building_manager.place(RITUAL_CHAMBER_SCENE, t, Vector2i(40, 30), 0, true)
	_tick_world(w)
	for id in CHAMBER_SPELLS:
		check(not t.get_spell(id).locked, "%s unlocked by a finished chamber" % id)
	check(t.get_spell(&"genesis_golem").locked, "the chamber does not unlock the genesis golem")
	for id in FORESTER_SPELLS:
		check(t.get_spell(id).locked, "the chamber does not unlock %s" % id)
	t.grant_bonus_mana(20000.0)
	check(t.get_spell(&"golem").charges == 1, "now the golem spell charges (one charge)")

	# The chamber falls: locked again, the stored charge stays castable.
	t.get_spell(&"demon_golem").charges = 0
	t.get_spell(&"demon_golem").charge_mana = 100.0
	chamber.take_damage(999999)
	for i in range(3):
		_tick_world(w)
	check(t.get_spell(&"golem").locked, "the chamber fell: locked again")
	check(t.get_spell(&"golem").charges == 1, "the stored charge stays")
	t.grant_bonus_mana(20000.0)
	check(is_equal_approx(t.get_spell(&"demon_golem").charge_mana, 100.0),
		"the partial fill is kept and does not grow")

	# Tree growth and (user spec 2026-12-29) Stampede: a finished forester.
	w.building_manager.place(FORESTER_SCENE, t, Vector2i(60, 60), 0, true)
	_tick_world(w)
	for id in FORESTER_SPELLS:
		check(not t.get_spell(id).locked, "a finished forester unlocks %s" % id)
	check(t.get_spell(&"genesis_golem").locked, "the forester does not unlock the genesis golem")

	# Genesis golem (user spec 2026-12-21): a finished animal farm, no ritual chamber needed.
	var farm: Building = w.building_manager.place(ANIMAL_FARM_SCENE, t, Vector2i(80, 40), 0, true)
	_tick_world(w)
	check(farm != null and not t.get_spell(&"genesis_golem").locked and t.spell_unlocked(&"genesis_golem"),
		"a finished animal farm unlocks the genesis golem")
	check(t.get_spell(&"golem").locked, "the farm does not unlock the other golems")
	_free_world(w)


func test_refresh_sets_the_lock() -> void:
	var w: Dictionary = _make_world()
	var t: Tribe = w.tribe
	var golem: Spell = t.get_spell(&"golem")
	golem.locked = false
	t.refresh_spell_locks()
	check(golem.locked, "refresh sets the lock from the buildings")
	t.refresh_spell_locks()
	check(golem.locked, "and keeps it")
	_free_world(w)


# --- Forester behind the barracks ------------------------------------------------------

func test_forester_needs_a_barracks() -> void:
	var w: Dictionary = _make_world()
	var t: Tribe = w.tribe
	check(not t.building_unlocked(&"forester"), "no barracks: forester locked")
	check(w.commands.place_building(t, FORESTER_SCENE, Vector2i(30, 30)) == null,
		"placing a forester is refused")
	var site: Building = w.building_manager.place(WARRIOR_CAMP_SCENE, t, Vector2i(50, 30), 0, false)
	check(site.under_construction and not t.building_unlocked(&"forester"),
		"a barracks under construction does not unlock it")
	w.building_manager.place(WARRIOR_CAMP_SCENE, t, Vector2i(60, 30), 0, true)
	check(t.building_unlocked(&"forester"), "a finished barracks unlocks the forester")
	check(w.commands.place_building(t, FORESTER_SCENE, Vector2i(30, 60)) != null,
		"now the forester can be placed")
	_free_world(w)


# --- AI --------------------------------------------------------------------------------

func test_ai_builds_the_golem_key() -> void:
	check(AIPersonality.aggressive().ritual_target(40) == Balance.AI_GOLEM_KEY_CHAMBERS,
		"without the fox mage: one chamber as the golem key")
	check(AIPersonality.economic().ritual_chambers == 0,
		"but no sacrifices (ritual_chambers stays 0)")


func test_ai_forester_waits_for_the_barracks() -> void:
	var c: Dictionary = {"hut": 1, "warrior_camp": 1, "wood_depot": 1, "wood_thin": true,
		"forester": 0, "forester_unlocked": false, "braves": 10, "population": 10,
		"housing_capacity": 0}
	check(AIState.next_building_kind(c) != &"forester",
		"barracks still a site: the forester waits, the ladder goes on")
	c["forester_unlocked"] = true
	check(AIState.next_building_kind(c) == &"forester", "barracks finished: forester")
