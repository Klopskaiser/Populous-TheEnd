extends TestBase

## Zauber 18 "Göttervision" (Nutzervorgabe 2026-12-22): 2 Ladungen, teurer als das Erdbeben,
## Reichweite unbegrenzt; am Zielpunkt GOD_VISION_SECONDS lang ein Kreis von
## GOD_VISION_RADIUS aufgedeckt, als stünde dort eine eigene Einheit (FogOfWar.add_eye).
## Lädt nur mit einem fertigen verstärkten Wachturm. Ohne Nebel schlägt er fehl.

const TICK: float = 0.1

const SHAMAN_SCENE: PackedScene = preload("res://scenes/units/shaman.tscn")
const BRAVE_SCENE: PackedScene = preload("res://scenes/units/brave.tscn")
const HUT_SCENE: PackedScene = preload("res://scenes/buildings/hut.tscn")
const RTOWER_SCENE: PackedScene = preload("res://scenes/buildings/reinforced_watchtower.tscn")


func _make_world(with_fog: bool = true) -> Dictionary:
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
	var fog: FogOfWar = FogOfWar.new()
	fog.setup(td.size, tribes, um, bm, with_fog)
	var ctx: SpellContext = SpellContext.new()
	ctx.terrain_data = td
	ctx.nav_grid = nav
	ctx.unit_manager = um
	ctx.building_manager = bm
	ctx.tree_manager = tm
	ctx.fog = fog
	tc.spell_context = ctx
	tribes[0].set_spells(Spell.create_player_set())
	return {"td": td, "nav": nav, "tribes": tribes, "unit_manager": um, "building_manager": bm,
		"tree_manager": tm, "wood_pile_manager": wpm, "commands": tc, "fog": fog, "ctx": ctx}


func _free_world(w: Dictionary) -> void:
	w.fog.free()
	w.commands.free()
	w.tree_manager.free()
	w.wood_pile_manager.free()
	w.building_manager.free()
	w.unit_manager.free()


func _at(x: float, z: float) -> Vector3:
	return Vector3(x, 5.0, z)


func _spell(w: Dictionary) -> Spell:
	return (w.tribes[0] as Tribe).get_spell(&"god_vision")


func test_values_follow_the_user_spec() -> void:
	var s: GodVisionSpell = GodVisionSpell.new()
	check(s.id == &"god_vision" and s.display_name_de == "Göttervision", "id and name")
	check(s.max_charges == 2, "2 charges")
	check(s.charge_cost > Balance.SPELL_EARTHQUAKE_CHARGE_COST, "costs more than the earthquake")
	check(s.unlimited_range() and is_inf(s.cast_range), "unlimited range")
	check(not EarthquakeSpell.new().unlimited_range(), "an ordinary spell has a range")
	check(Balance.GOD_VISION_RADIUS == 20.0 and Balance.GOD_VISION_SECONDS == 10.0, "20 m for 10 s")
	var in_set: bool = false
	for sp in Spell.create_player_set():
		in_set = in_set or sp.id == &"god_vision"
	check(in_set, "every tribe's full set has it")
	check(Tribe.SPELL_PREREQUISITES.get(&"god_vision", []) == [&"reinforced_watchtower"],
		"locked behind the reinforced watchtower")
	var entry: Dictionary = {}
	for e in Sidebar.default_spell_entries():
		if e["id"] == &"god_vision":
			entry = e
	check(int(entry.get("max_charges", 0)) == 2 and String(entry.get("hotkey", "")) == "O"
		and String(entry.get("requires", "")) == "Verstärkter Wachturm", "sidebar: 2 pips, key O, requires")
	var slot: int = SpellTargeting.HOTKEY_SPELLS.find(&"god_vision")
	check(slot >= 0 and InputMap.has_action("cast_spell_%d" % (slot + 1)), "hotkey action exists")
	check(SpellTargeting.area_rings(&"god_vision").size() == 1
		and is_equal_approx(float(SpellTargeting.area_rings(&"god_vision")[0][0]), 20.0),
		"the aim cursor shows the 20 m circle")


func test_it_charges_only_with_a_finished_reinforced_watchtower() -> void:
	var w: Dictionary = _make_world()
	var tribe: Tribe = w.tribes[0]
	tribe.refresh_spell_locks()
	check(_spell(w).locked, "locked without a reinforced watchtower")
	var site: Building = w.building_manager.place(RTOWER_SCENE, tribe, Vector2i(40, 40), 0, false)
	tribe.refresh_spell_locks()
	check(_spell(w).locked, "a construction site does not unlock it")
	site.destroy()
	w.building_manager.place(RTOWER_SCENE, tribe, Vector2i(60, 40), 0, true)
	tribe.refresh_spell_locks()
	check(not _spell(w).locked, "a finished reinforced watchtower unlocks it")
	_free_world(w)


func test_the_target_is_seen_for_ten_seconds_like_a_unit() -> void:
	var w: Dictionary = _make_world()
	var fog: FogOfWar = w.fog
	var target: Vector3 = _at(100, 64)
	var near: Unit = w.unit_manager.spawn_unit(BRAVE_SCENE, 1, _at(100 + 15, 64))
	var far: Unit = w.unit_manager.spawn_unit(BRAVE_SCENE, 1, _at(100 - 26, 64))
	var hut: Building = w.building_manager.place(HUT_SCENE, w.tribes[1], Vector2i(98, 72), 0, true)
	fog.refresh_tribe(0)
	check(not fog.is_visible(0, target) and not fog.sees_unit(0, near), "precondition: all dark")
	var spell: Spell = _spell(w)
	spell.charges = 1
	check(spell.cast(w.tribes[0], target, w.ctx), "the cast succeeds")
	check(spell.charges == 0, "one charge spent")
	check(fog.is_visible(0, target), "the target is in sight at once")
	check(fog.sees_unit(0, near), "an enemy 15 m away is seen")
	check(not fog.sees_unit(0, far), "one 26 m away is not")
	check(fog.knows_building(0, hut), "a building in the circle is remembered")
	check(not fog.is_visible(1, target), "only the caster sees it")
	for i in range(int(Balance.GOD_VISION_SECONDS / TICK) - 5):
		fog.tick(TICK)
	fog.refresh_tribe(0)
	check(fog.is_visible(0, target), "still in sight shortly before the 10 s")
	for i in range(10):
		fog.tick(TICK)
	fog.refresh_tribe(0)
	check(not fog.is_visible(0, target) and not fog.sees_unit(0, near), "dark again after 10 s")
	check(fog.is_explored(0, target), "but explored")
	check(fog.knows_building(0, hut), "and the building stays known")
	_free_world(w)


func test_the_shaman_casts_where_she_stands() -> void:
	var w: Dictionary = _make_world()
	var tribe: Tribe = w.tribes[0]
	var shaman: Unit = w.unit_manager.spawn_unit(SHAMAN_SCENE, 0, _at(30, 64))
	var start: Vector3 = shaman.position
	var spell: Spell = _spell(w)
	spell.charges = 2
	var target: Vector3 = _at(105, 64)   # 75 m away, far beyond any other spell
	check(w.commands.cast_spell(tribe, &"god_vision", target), "the order is accepted")
	for i in range(30):
		if spell.charges < 2:
			break
		shaman.tick(TICK)
		w.unit_manager.tick(TICK)
	check(spell.charges == 1, "cast after the wind-up")
	check(shaman._flat_dist(shaman.position, start) < 0.2, "she did not walk")
	check((w.fog as FogOfWar).is_visible(0, target), "the far target is in sight")
	_free_world(w)


func test_without_fog_it_fails_and_keeps_the_charge() -> void:
	var w: Dictionary = _make_world(false)
	var prior: FogOfWar = FogOfWar.active
	FogOfWar.active = null
	var spell: Spell = _spell(w)
	spell.charges = 1
	check(not spell.cast(w.tribes[0], _at(100, 64), w.ctx), "no fog: the cast fails")
	check(spell.charges == 1, "the charge stays")
	FogOfWar.active = prior
	_free_world(w)


func test_a_running_vision_survives_a_save() -> void:
	var w: Dictionary = _make_world()
	var fog: FogOfWar = w.fog
	var target: Vector3 = _at(100, 64)
	var spell: Spell = _spell(w)
	spell.charges = 1
	spell.cast(w.tribes[0], target, w.ctx)
	for i in range(30):
		fog.tick(TICK)
	var data: Dictionary = fog.save_state({})
	var again: FogOfWar = FogOfWar.new()
	again.setup(w.td.size, w.tribes, w.unit_manager, w.building_manager, true)
	again.load_state(data, [])
	check(again.is_visible(0, target), "the vision is back after loading")
	check(FogOfWar.fingerprint_lines(data) == FogOfWar.fingerprint_lines(again.save_state({})),
		"identical fingerprint after the round trip")
	for i in range(int((Balance.GOD_VISION_SECONDS - 3.0) / TICK) + 5):
		again.tick(TICK)
	again.refresh_tribe(0)
	check(not again.is_visible(0, target), "and it ends on time")
	again.free()
	_free_world(w)
