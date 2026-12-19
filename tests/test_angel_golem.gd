extends TestBase

## Zauber 17 "Engelsgolemin beschwören" (Nutzervorgabe 2026-12-19): die vierte Golemin, der Ballettgolem.
## Stufe 1 ohne neue Mechanik: eine normale Golemin, die mit 6 m beginnt (Groessenfaktor x 6 / 4,725, die
## Stufenwerte mit 1,31 Stufen Vorsprung), Wachstum und Lebenszeit wie die Golemin, Lauftempo und
## Haltungswechsel 20 % schneller. Werte in Balance.ANGEL_GOLEM_*.

const GOLEM_SCENE: PackedScene = preload("res://scenes/units/golem.tscn")
const ANGEL_SCENE: PackedScene = preload("res://scenes/units/angel_golem.tscn")


func _make_world() -> Dictionary:
	var td: TerrainData = TerrainData.new()
	for i in range(td.heights.size()):
		td.heights[i] = 5.0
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
	t0.set_spells(Spell.create_player_set())
	t1.set_spells(Spell.create_default_set())
	return {"td": td, "nav": nav, "t0": t0, "t1": t1, "um": um, "bm": bm, "tm": tm, "wpm": wpm, "ctx": ctx}


func _free_world(w: Dictionary) -> void:
	w.tm.free()
	w.wpm.free()
	w.bm.free()
	w.um.free()


func _pair() -> Array:
	var g: Golem = GOLEM_SCENE.instantiate() as Golem
	var a: AngelGolem = ANGEL_SCENE.instantiate() as AngelGolem
	return [g, a]


func test_spell_summons_her_at_six_metres() -> void:
	var w: Dictionary = _make_world()
	var spell: Spell = w.t0.get_spell(&"angel_golem")
	check(spell != null and spell is AngelGolemSpell, "the full set carries the angel golem")
	check(w.t1.get_spell(&"angel_golem") == null, "the default set (the tests' base) does not")
	var golem: Spell = w.t0.get_spell(&"golem")
	check(is_equal_approx(spell.charge_cost, golem.charge_cost) and spell.max_charges == golem.max_charges
		and is_equal_approx(spell.cast_range, golem.cast_range), "for now costs, charges and range of the golem")
	spell.charges = 1
	check(spell.cast(w.t0, Vector3(50, 5, 50), w.ctx), "the cast succeeds")
	var found: AngelGolem = null
	for u in w.um.units:
		if u is AngelGolem:
			found = u
	check(found != null and found.tribe_id == 0, "an angel golem of the caster appeared")
	if found != null:
		check(found is Golem and found.unit_kind() == &"golem", "she IS a golem")
		check(found.display_name() == "Engelsgolemin", "with her own name")
		check(found.status_text().begins_with("Engelsgolemin   Stufe 0/7"), "the panel names her")
		check_near(found.height_m(), 6.0, "6 m tall")
		check(found.level == 0 and found.kills == 0, "level 0, no kills")
		check(found.health == 835 and found.max_health == 835, "835 LP (800 + 5 x the 7 kills to 6 m)")
		check(found.terrain_ctx == w.ctx, "and got the spell context")
	_free_world(w)


func test_values_are_the_golems_at_six_metres() -> void:
	var p: Array = _pair()
	var g: Golem = p[0]
	var a: AngelGolem = p[1]
	check_near(AngelGolem.start_levels(), 1.3103, "6 m lie 1,31 golem levels above the golem's start", 0.001)
	check(AngelGolem.start_kills() == 7, "7 kills on the way (5 + 0,31 x 6)")
	check(a.attack_damage(Golem.ATTACK_SLAM) == g.attack_damage(Golem.ATTACK_SLAM) + 7, "slam +7")
	check(a.attack_damage(Golem.ATTACK_DRUM) == g.attack_damage(Golem.ATTACK_DRUM) + 10, "drum +10")
	check_near(a.regen_per_second(), 6.0 + 3.0 * AngelGolem.start_levels(), "healing 9,9 LP/s")
	check(a.max_targets() == Balance.GOLEM_MAX_TARGETS[1], "level 1's target count")
	check_near(a.reach_factor(), g.reach_factor() * pow(1.1, AngelGolem.start_levels()), "areas 1,1^1,31")
	check(a.tramples() and not g.tramples(), "she tramples from the start, the fresh golem not yet")
	check(not a.overdrive_capable(), "no overdrive")
	check(a.has_lifetime(), "a lifetime like the golem's")
	g.free()
	a.free()


func test_twenty_percent_faster_movement() -> void:
	var p: Array = _pair()
	var g: Golem = p[0]
	var a: AngelGolem = p[1]
	var same: float = Golem.speed_for_size(a.size_factor())
	check_near(a.current_speed(), same * 1.2, "walks 20 % faster than a golem of her size")
	check_near(a.speed, a.current_speed(), "and her unit speed is that")
	var plain_stance: float = minf(Balance.GOLEM_STANCE_SWITCH_TIME * sqrt(a.size_factor()),
		Balance.GOLEM_STANCE_SWITCH_MAX)
	check_near(a.stance_switch_time(), plain_stance / 1.2, "crouching 1 / 1,2 of the time")
	check_near(a.crab_switch_time() * 1.2,
		Balance.GOLEM_CRAB_SWITCH_TIME * sqrt(a.tempo_height() / Balance.GOLEM_SIT_REF_HEIGHT), "crab stand too")
	check_near(a.sit_switch_time() * 1.2,
		Balance.GOLEM_SIT_TIME * sqrt(a.tempo_height() / Balance.GOLEM_SIT_REF_HEIGHT), "sitting down too")
	g.free()
	a.free()


func test_growth_is_the_golems_from_six_metres() -> void:
	var a: AngelGolem = ANGEL_SCENE.instantiate() as AngelGolem
	var g: Golem = GOLEM_SCENE.instantiate() as Golem
	for i in range(Golem.kills_for_level(1)):
		a._credit_kill()
		g._credit_kill()
	check(a.level == 1 and g.level == 1, "the same kills to level 1")
	check_near(a.height_m(), 6.0 * 1.2, "and 1,2 times as tall: 7,2 m")
	check(a.max_health == 835 + 5 * Golem.kills_for_level(1), "+5 health limit per kill as the golem")
	while a.level < Balance.GOLEM_MAX_LEVEL:
		a._credit_kill()
	check(a.is_giant(), "level 7: the giant")
	check_near(a.height_m(), 6.0 * Golem.size_factor_for(Balance.GOLEM_MAX_LEVEL), "21,5 m")
	for i in range(Golem.kills_for_growth_steps(Golem.max_growth_steps())):
		a._credit_kill()
	check_near(a.height_m(), Balance.GOLEM_MAX_HEIGHT, "never beyond the golem's 80 m")
	check(a.is_full_size(), "full-grown after the golem's kills")
	a.free()
	g.free()


func test_her_model() -> void:
	var a: AngelGolem = ANGEL_SCENE.instantiate() as AngelGolem
	check(a.model_file() == "models/units/golem_angel.glb", "the ballet golem")
	check(ResourceLoader.exists("res://assets/models/units/golem_angel.glb"), "the file is there")
	check_near(a.rise_depth(), a.height_m() + 0.2, "she rises from her own depth")
	a.free()
