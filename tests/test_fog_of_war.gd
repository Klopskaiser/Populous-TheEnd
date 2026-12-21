extends TestBase

## Fog of war (user spec 2026-12-20, FogOfWar): sight radii, explored land, the memory of
## enemy buildings (ghosts), start knowledge, save game, and that the AI decides only on
## what its tribe sees.

const HUT_SCENE: PackedScene = preload("res://scenes/buildings/hut.tscn")
const SITE_SCENE: PackedScene = preload("res://scenes/buildings/reincarnation_site.tscn")
const WATCHTOWER_SCENE: PackedScene = preload("res://scenes/buildings/watchtower.tscn")
const BRAVE_SCENE: PackedScene = preload("res://scenes/units/brave.tscn")
const WARRIOR_SCENE: PackedScene = preload("res://scenes/units/warrior.tscn")
const SHAMAN_SCENE: PackedScene = preload("res://scenes/units/shaman.tscn")
const CATAPULT_SCENE: PackedScene = preload("res://scenes/units/siege_engine.tscn")


func _make_world() -> Dictionary:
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
	var tc: TribeCommands = TribeCommands.new()
	tc.setup(nav, bm, um, tm)
	var fog: FogOfWar = FogOfWar.new()
	fog.setup(td.size, tribes, um, bm, true)
	return {"td": td, "nav": nav, "tribes": tribes, "unit_manager": um,
		"building_manager": bm, "tree_manager": tm, "wood_pile_manager": wpm,
		"commands": tc, "fog": fog}


func _free_world(w: Dictionary) -> void:
	w.fog.free()
	w.commands.free()
	w.tree_manager.free()
	w.wood_pile_manager.free()
	w.building_manager.free()
	w.unit_manager.free()


func _at(x: float, z: float) -> Vector3:
	return Vector3(x, 5.0, z)


func _make_ai(w: Dictionary, tribe: Tribe, anchor: Vector2i, with_fog: bool) -> AIController:
	var ai: AIController = AIController.new()
	ai.setup(tribe, w.commands, w.unit_manager, w.building_manager, w.tree_manager, w.nav,
		anchor)
	ai.fog = w.fog if with_fog else null
	return ai


# --- Sight ---------------------------------------------------------------------------

func test_sight_values_follow_the_user_spec() -> void:
	check_near(Balance.FOG_SIGHT_UNIT, 10.0, "foot units see 10 m")
	check_near(Balance.FOG_SIGHT_SHAMAN, 15.0, "the shaman sees 15 m")
	check_near(Balance.FOG_SIGHT_WATCHTOWER, 15.0, "the watchtower sees 15 m")
	check_near(Balance.FOG_SIGHT_BUILDING_MARGIN, 8.0, "buildings see 8 m past their footprint")
	var w: Dictionary = _make_world()
	var brave: Unit = w.unit_manager.spawn_unit(BRAVE_SCENE, 0, _at(40, 40))
	var shaman: Unit = w.unit_manager.spawn_unit(SHAMAN_SCENE, 0, _at(60, 40))
	var catapult: Unit = w.unit_manager.spawn_unit(CATAPULT_SCENE, 0, _at(80, 40))
	check_near(FogOfWar.sight_of(brave), 10.0, "brave: 10 m")
	check_near(FogOfWar.sight_of(shaman), 15.0, "shaman: 15 m")
	check_near(FogOfWar.sight_of(catapult), 0.0, "an unmanned catapult sees nothing")
	check(Balance.SIEGE_FIRE_RANGE >= Balance.FOG_SIGHT_VEHICLE_MIN,
		"a manned catapult sees its range (16 m), more than the vehicle minimum")
	check(Balance.FIRERAM_FIRE_RANGE < Balance.FOG_SIGHT_VEHICLE_MIN,
		"the fire ram's 5 m range is lifted to the 10 m minimum")
	_free_world(w)


func test_a_unit_sees_its_radius_and_not_beyond() -> void:
	var w: Dictionary = _make_world()
	var fog: FogOfWar = w.fog
	w.unit_manager.spawn_unit(BRAVE_SCENE, 0, _at(40, 40))
	var near_foe: Unit = w.unit_manager.spawn_unit(WARRIOR_SCENE, 1, _at(46, 40))
	var far_foe: Unit = w.unit_manager.spawn_unit(WARRIOR_SCENE, 1, _at(56, 40))
	fog.refresh_tribe(0)
	fog.refresh_tribe(1)
	check(fog.sees_unit(0, near_foe), "an enemy 6 m off is in sight")
	check(not fog.sees_unit(0, far_foe), "an enemy 16 m off is not")
	check(fog.sees_unit(1, far_foe), "own units are always known")
	check(not fog.is_visible(0, _at(100, 100)), "far away land is not in sight")
	check(fog.hides_unit(far_foe), "the player view hides the enemy out of sight")
	check(not fog.hides_unit(near_foe), "and shows the one in sight")
	_free_world(w)


func test_the_shaman_sees_farther_than_a_brave() -> void:
	var w: Dictionary = _make_world()
	var fog: FogOfWar = w.fog
	w.unit_manager.spawn_unit(SHAMAN_SCENE, 0, _at(40, 40))
	fog.refresh_tribe(0)
	check(fog.is_visible(0, _at(53, 40)), "13 m from the shaman is in sight")
	check(not fog.is_visible(0, _at(58, 40)), "18 m is not")
	_free_world(w)


func test_explored_land_stays_but_sight_moves_on() -> void:
	var w: Dictionary = _make_world()
	var fog: FogOfWar = w.fog
	var brave: Unit = w.unit_manager.spawn_unit(BRAVE_SCENE, 0, _at(30, 30))
	fog.refresh_tribe(0)
	check(fog.is_visible(0, _at(32, 30)) and fog.is_explored(0, _at(32, 30)),
		"seen land is visible and explored")
	brave.position = _at(90, 90)
	fog.refresh_tribe(0)
	check(not fog.is_visible(0, _at(32, 30)), "the fog closes again when the sight leaves")
	check(fog.is_explored(0, _at(32, 30)), "but the land stays explored")
	check(not fog.is_explored(0, _at(60, 20)), "land nobody saw stays unexplored")
	check(fog.is_visible(0, _at(92, 90)), "the new spot is in sight")
	_free_world(w)


func test_buildings_see_past_their_footprint_and_the_tower_farther() -> void:
	var w: Dictionary = _make_world()
	var fog: FogOfWar = w.fog
	var hut: Building = w.building_manager.place(HUT_SCENE, w.tribes[0], Vector2i(30, 30), 0, true)
	var tower: Building = w.building_manager.place(WATCHTOWER_SCENE, w.tribes[0],
		Vector2i(90, 90), 0, true)
	check(not tower.under_construction, "precondition: the tower is finished")
	fog.refresh_tribe(0)
	var fp: Rect2i = hut.footprint_rect()
	var mid_z: float = float(fp.position.y) + float(fp.size.y) * 0.5
	check(fog.is_visible(0, _at(float(fp.end.x) + 6.0, mid_z)), "6 m past the hut is in sight")
	check(not fog.is_visible(0, _at(float(fp.end.x) + 12.0, mid_z)), "12 m past it is not")
	var c: Vector3 = tower.center_world()
	check(fog.is_visible(0, _at(c.x + 13.0, c.z)), "13 m from the tower is in sight")
	check(not fog.is_visible(0, _at(c.x + 19.0, c.z)), "19 m is not")
	_free_world(w)


func test_many_units_on_one_spot_are_stamped_once() -> void:
	var w: Dictionary = _make_world()
	var fog: FogOfWar = w.fog
	for i in range(200):
		w.unit_manager.spawn_unit(BRAVE_SCENE, 0, _at(50.0 + float(i % 2) * 0.3, 50.0))
	fog.refresh_tribe(0)
	check(fog.dbg_stamped <= 4, "200 braves on one cell cost a handful of stamps (%d)"
		% fog.dbg_stamped)
	check(fog.dbg_deduped >= 196, "the rest are skipped (%d)" % fog.dbg_deduped)
	_free_world(w)


# --- Memory of enemy buildings -------------------------------------------------------

func test_a_seen_building_is_remembered_and_its_ruin_stays_a_ghost() -> void:
	var w: Dictionary = _make_world()
	var fog: FogOfWar = w.fog
	var hut: Building = w.building_manager.place(HUT_SCENE, w.tribes[1], Vector2i(60, 60), 0, true)
	var scout: Unit = w.unit_manager.spawn_unit(BRAVE_SCENE, 0, _at(55, 58))
	check(not fog.knows_building(0, hut), "unseen enemy building is unknown")
	fog.refresh_tribe(0)
	check(fog.knows_building(0, hut), "seen once, it is known")
	check(fog.player_shows_building(hut), "and drawn for the player")
	scout.position = _at(20, 20)
	fog.refresh_tribe(0)
	check(fog.knows_building(0, hut), "out of sight it stays known")
	hut.destroy()
	fog.refresh_tribe(0)
	var ghosts: int = 0
	for rec in fog.memory_of(0):
		if FogOfWar.is_ghost(rec):
			ghosts += 1
	check(ghosts == 1, "destroyed out of sight, it stays as a ghost")
	scout.position = _at(58, 58)
	fog.refresh_tribe(0)
	check(fog.memory_of(0).is_empty(), "seeing the empty spot forgets the ghost")
	hut.free()
	_free_world(w)


func test_buildings_of_an_eliminated_tribe_are_forgotten() -> void:
	var w: Dictionary = _make_world()
	var fog: FogOfWar = w.fog
	w.building_manager.place(HUT_SCENE, w.tribes[1], Vector2i(60, 60), 0, true)
	var scout: Unit = w.unit_manager.spawn_unit(BRAVE_SCENE, 0, _at(55, 58))
	fog.refresh_tribe(0)
	check(fog.memory_of(0).size() == 1, "precondition: the hut is remembered")
	scout.position = _at(20, 20)
	w.tribes[1].eliminate()
	fog.refresh_tribe(0)
	check(fog.memory_of(0).is_empty(), "the fall of a tribe razes its memory everywhere")
	_free_world(w)


func test_start_knowledge_is_the_enemy_reincarnation_site() -> void:
	var w: Dictionary = _make_world()
	var fog: FogOfWar = w.fog
	var own: Building = w.building_manager.place(SITE_SCENE, w.tribes[0], Vector2i(20, 20), 0, true)
	var theirs: Building = w.building_manager.place(SITE_SCENE, w.tribes[1], Vector2i(100, 100),
		0, true)
	fog.reveal_start_sites()
	check(fog.knows_building(0, theirs), "the player knows the enemy site")
	check(fog.knows_building(1, own), "the AI knows the player's site")
	check(fog.is_explored(0, theirs.center_world()), "its ground is explored")
	check(not fog.is_explored(0, _at(theirs.center_world().x + 20.0, theirs.center_world().z)),
		"the land around it stays unexplored")
	_free_world(w)


func test_without_fog_everything_is_known() -> void:
	var w: Dictionary = _make_world()
	var fog: FogOfWar = FogOfWar.new()
	fog.setup(w.td.size, w.tribes, w.unit_manager, w.building_manager, false)
	var foe: Unit = w.unit_manager.spawn_unit(WARRIOR_SCENE, 1, _at(100, 100))
	var hut: Building = w.building_manager.place(HUT_SCENE, w.tribes[1], Vector2i(60, 60), 0, true)
	check(fog.is_visible(0, _at(100, 100)), "disabled fog: everything visible")
	check(fog.sees_unit(0, foe) and not fog.hides_unit(foe), "every enemy unit is seen")
	check(fog.knows_building(0, hut), "every building is known")
	fog.free()
	_free_world(w)


# --- Save game -----------------------------------------------------------------------

func test_explored_land_and_memory_survive_a_save() -> void:
	var w: Dictionary = _make_world()
	var fog: FogOfWar = w.fog
	var hut: Building = w.building_manager.place(HUT_SCENE, w.tribes[1], Vector2i(60, 60), 0, true)
	var gone: Building = w.building_manager.place(HUT_SCENE, w.tribes[1], Vector2i(80, 60), 0, true)
	var scout: Unit = w.unit_manager.spawn_unit(BRAVE_SCENE, 0, _at(72, 60))
	fog.refresh_tribe(0)
	check(fog.memory_of(0).size() == 2, "precondition: both huts seen")
	fog.refresh_tribe(0)
	scout.position = _at(20, 20)
	gone.destroy()
	fog.refresh_tribe(0)
	var index: Dictionary = {hut: 0}
	var data: Dictionary = fog.save_state(index)
	var again: FogOfWar = FogOfWar.new()
	again.setup(w.td.size, w.tribes, w.unit_manager, w.building_manager, true)
	again.load_state(data, [hut])
	check(again.is_explored(0, _at(70, 60)), "explored land is back")
	check(not again.is_explored(0, _at(110, 110)), "unexplored stays unexplored")
	check(again.knows_building(0, hut), "the remembered building is known again")
	var ghosts: int = 0
	for rec in again.memory_of(0):
		if FogOfWar.is_ghost(rec):
			ghosts += 1
	check(ghosts == 1, "the ghost is back")
	var before: PackedStringArray = FogOfWar.fingerprint_lines(data)
	var after: PackedStringArray = FogOfWar.fingerprint_lines(again.save_state(index))
	check(before == after, "the fingerprint is identical after the round trip (%s / %s)"
		% [before, after])
	again.free()
	gone.free()
	_free_world(w)


func test_skirmish_has_fog_and_survival_has_none() -> void:
	check(MatchConfig.skirmish(2).fog_of_war, "skirmish: fog on")
	check(not MatchConfig.survival().fog_of_war, "survival: no fog")
	check(not MatchConfig.start_mission().fog_of_war, "start mission: no fog")
	var old: Dictionary = MatchConfig.skirmish(1).to_dict()
	old.erase("fog_of_war")
	check(MatchConfig.from_dict(old).fog_of_war, "an old skirmish save gets the fog")
	check(MatchConfig.from_dict(MatchConfig.skirmish(3).to_dict()).fog_of_war,
		"the flag survives the save")


# --- The AI decides on its tribe's sight ---------------------------------------------

func test_ai_does_not_see_a_raider_out_of_sight() -> void:
	var w: Dictionary = _make_world()
	var ai_tribe: Tribe = w.tribes[1]
	var anchor: Vector2i = Vector2i(64, 64)
	w.building_manager.place(SITE_SCENE, ai_tribe, anchor, 0, true)
	w.unit_manager.spawn_unit(BRAVE_SCENE, 1, w.nav.cell_to_world(anchor + Vector2i(2, 0)))
	w.unit_manager.spawn_unit(WARRIOR_SCENE, 0, w.nav.cell_to_world(anchor + Vector2i(26, 0)))
	var blind: AIController = _make_ai(w, ai_tribe, anchor, false)
	check(not blind._detect_threat().is_empty(),
		"precondition: without fog the raider 26 m out counts as a threat")
	var ai: AIController = _make_ai(w, ai_tribe, anchor, true)
	w.fog.refresh_tribe(1)
	check(ai._detect_threat().is_empty(), "with fog the AI does not know about him")
	var close: Unit = w.unit_manager.spawn_unit(WARRIOR_SCENE, 0,
		w.nav.cell_to_world(anchor + Vector2i(6, 0)))
	w.fog.refresh_tribe(1)
	check(ai._detect_threat().get("enemy") == close, "the one in sight is the threat")
	blind.free()
	ai.free()
	_free_world(w)


func test_ai_marches_on_what_it_remembers() -> void:
	var w: Dictionary = _make_world()
	var ai_tribe: Tribe = w.tribes[1]
	var anchor: Vector2i = Vector2i(100, 100)
	w.building_manager.place(SITE_SCENE, ai_tribe, anchor, 0, true)
	var player_site: Building = w.building_manager.place(SITE_SCENE, w.tribes[0],
		Vector2i(20, 20), 0, true)
	var hut: Building = w.building_manager.place(HUT_SCENE, w.tribes[0], Vector2i(40, 30), 0, true)
	var blind: AIController = _make_ai(w, ai_tribe, anchor, false)
	check(blind._nearest_target_of(0).distance_to(hut.center_world()) < 0.5,
		"precondition: without fog the wave goes for the hut")
	var ai: AIController = _make_ai(w, ai_tribe, anchor, true)
	w.fog.reveal_start_sites()
	w.fog.refresh_tribe(1)
	check(ai._nearest_target_of(0).distance_to(player_site.center_world()) < 0.5,
		"with fog it only knows the reincarnation site and marches there")
	check(ai._tribe_target_distances().has(0), "the tribe is still a target")
	var scout: Unit = w.unit_manager.spawn_unit(BRAVE_SCENE, 1, hut.center_world() + Vector3(3, 0, 0))
	w.fog.refresh_tribe(1)
	check(ai._nearest_target_of(0).distance_to(hut.center_world()) < 0.5,
		"once seen, the hut is the target")
	scout.position = _at(110, 110)
	w.fog.refresh_tribe(1)
	check(ai._nearest_target_of(0).distance_to(hut.center_world()) < 0.5,
		"and stays the target out of sight (memory)")
	blind.free()
	ai.free()
	_free_world(w)


func test_ai_values_spells_only_on_seen_foes() -> void:
	var w: Dictionary = _make_world()
	var ai_tribe: Tribe = w.tribes[1]
	var anchor: Vector2i = Vector2i(100, 100)
	var foe_pos: Vector3 = _at(40, 40)
	for i in range(4):
		w.unit_manager.spawn_unit(WARRIOR_SCENE, 0, foe_pos + Vector3(float(i) * 0.5, 0, 0))
	var ai: AIController = _make_ai(w, ai_tribe, anchor, true)
	w.fog.refresh_tribe(1)
	check(ai._spell_value_at(foe_pos, 4.0) == 0.0, "unseen foes are worth nothing")
	w.unit_manager.spawn_unit(SHAMAN_SCENE, 1, foe_pos + Vector3(-9, 0, 0))
	w.fog.refresh_tribe(1)
	check(ai._spell_value_at(foe_pos, 4.0) > 0.0, "in the shaman's sight they count")
	ai.free()
	_free_world(w)
