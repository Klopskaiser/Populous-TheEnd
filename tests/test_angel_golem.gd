extends TestBase

## Zauber 17 "Engelsgolemin beschwören" (Nutzervorgabe 2026-12-19): die vierte Golemin, der Ballettgolem.
## Seit 2026-12-21 eigene Stufen: sie waechst nur durch Ritualkammer-Opfer (31 Stufen, 6 m x 1,15 bis 60 m,
## dann +10 m bis 80 m und seit 2026-12-22 +5 m bis 140 m; 10, 11, ... 40 Opfer je Stufe), Leben 1200 + 60 und Heilung 10 + 3 je Stufe, Schaden
## der Startgolemin + 3 je Stufe (Trommeln + 4) bis 70 / 100 / 110 / 70, Ziele 5 + 2 je Stufe, Schlagflaechen
## x 0,85 im Radius gegen die gleich grosse Golemin, Lebenszeit immer, Riesin ab 30 m, gehaertet ab 60 m, in jeder Groesse 20 % schneller
## (Laufen, Drehen, Haltungswechsel). Werte in Balance.ANGEL_GOLEM_*.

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


## Puts her straight on stage `s` (with the sacrifices it takes).
func _to_stage(a: AngelGolem, s: int) -> void:
	a.sacrifices = AngelGolem.sacrifices_for_stages(s)
	a.growth_steps = s
	a.max_health = a.max_health_cap()
	a._apply_speed()


func test_spell_summons_her_at_six_metres() -> void:
	var w: Dictionary = _make_world()
	var spell: Spell = w.t0.get_spell(&"angel_golem")
	check(spell != null and spell is AngelGolemSpell, "the full set carries the angel golem")
	check(w.t1.get_spell(&"angel_golem") == null, "the default set (the tests' base) does not")
	var golem: Spell = w.t0.get_spell(&"golem")
	check(is_equal_approx(spell.charge_cost, 1000.0), "1000 mana a charge (user spec 2026-12-21)")
	check(spell.max_charges == golem.max_charges and is_equal_approx(spell.cast_range, golem.cast_range),
		"charges and range of the golem")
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
		check(found.status_text().begins_with("Engelsgolemin   Stufe 0/31   noch 10 Opfer bis Stufe 1"),
			"the panel names her stage and the sacrifices to the next: %s" % found.status_text().get_slice("\n", 0))
		check(found.status_text().contains("Opfer: 0"), "and counts her sacrifices")
		check_near(found.height_m(), 6.0, "6 m tall")
		check(found.level == 0 and found.kills == 0 and found.sacrifices == 0, "level 0, no kills, no sacrifices")
		check(found.health == 1200 and found.max_health == 1200, "1200 LP")
		check(found.terrain_ctx == w.ctx, "and got the spell context")
	_free_world(w)


func test_stage_table() -> void:
	check(AngelGolem.max_stages() == 31, "31 stages")
	check(AngelGolem.fast_stages() == 17, "17 of them with 15 %% (to 60 m)")
	check_near(AngelGolem.height_for_stage(1), 6.9, "stage 1: 6,9 m", 0.001)
	check_near(AngelGolem.height_for_stage(16), 6.0 * pow(1.15, 16.0), "stage 16: 56,2 m", 0.001)
	check_near(AngelGolem.height_for_stage(17), 60.0, "stage 17: 60 m (the 15 %% stop there)")
	check_near(AngelGolem.height_for_stage(18), 70.0, "then +10 m a stage")
	check(AngelGolem.slow_from_stage() == 19, "80 m at stage 19")
	check_near(AngelGolem.height_for_stage(19), 80.0, "stage 19: 80 m")
	check_near(AngelGolem.height_for_stage(20), 85.0, "from there +5 m a stage")
	check_near(AngelGolem.height_for_stage(30), 135.0, "stage 30: 135 m")
	check_near(AngelGolem.height_for_stage(31), 140.0, "stage 31: 140 m")
	check_near(AngelGolem.height_for_stage(40), 140.0, "never taller")
	check(AngelGolem.height_for_stage(11) < 30.0 and AngelGolem.height_for_stage(12) >= 30.0,
		"30 m at stage 12 (32,1 m)")
	check(AngelGolem.sacrifices_for_stage(1) == 10 and AngelGolem.sacrifices_for_stage(2) == 11
		and AngelGolem.sacrifices_for_stage(31) == 40, "10, 11 ... 40 sacrifices a stage")
	check(AngelGolem.sacrifices_for_stages(31) == 775, "775 to 140 m")
	check(AngelGolem.stage_for_sacrifices(9) == 0 and AngelGolem.stage_for_sacrifices(10) == 1
		and AngelGolem.stage_for_sacrifices(20) == 1 and AngelGolem.stage_for_sacrifices(21) == 2
		and AngelGolem.stage_for_sacrifices(5000) == 31, "the stage follows the sacrifices")


func test_sacrifices_grow_and_heal_her() -> void:
	var a: AngelGolem = ANGEL_SCENE.instantiate() as AngelGolem
	a.health = 500
	var life: float = a.life_left
	for i in range(9):
		a.credit_sacrifice()
	check(a.growth_steps == 0 and a.sacrifices == 9, "nine sacrifices: no stage yet")
	check(a.health == 590, "every sacrifice heals 10 at once")
	check_near(a.life_left, life + 63.0, "and buys 7 s each")
	a.credit_sacrifice()
	check(a.growth_steps == 1 and a.panel_stage() == 1, "the tenth: stage 1")
	check_near(a.height_m(), 6.9, "15 %% taller", 0.001)
	check(a.max_health == 1260, "+60 health limit")
	check(a.health == 590 + 10 + 200, "the stage heals 200 more")
	check(a._stretch_queued, "the stage plays the growth stretch")
	check_near(a.regen_per_second(), 13.0, "+3 LP/s")
	check(a.status_text().contains("Stufe 1/31   noch 11 Opfer bis Stufe 2"), "the panel: 11 to the next")
	a.free()


## Nutzervorgabe 2026-12-29: Kills bringen ihr nichts, weder Heilung noch Lebenszeit noch Wachstum.
func test_kills_bring_her_nothing() -> void:
	var a: AngelGolem = ANGEL_SCENE.instantiate() as AngelGolem
	a.health = 500
	var life: float = a.life_left
	for i in range(100):
		a._credit_kill()
	check(a.kills == 100, "her kills are counted")
	check(a.level == 0 and a.growth_steps == 0 and is_equal_approx(a.height_m(), 6.0), "but she does not grow")
	check(a.max_health == 1200, "nor does her health limit")
	check(a.health == 500, "no kill heals her")
	check_near(a.life_left, life, "nor buys her time")
	a.credit_sacrifice()
	check(a.health == 500 + Balance.ANGEL_GOLEM_SACRIFICE_HEAL, "a sacrifice does heal her")
	check_near(a.life_left, life + Balance.ANGEL_GOLEM_SACRIFICE_LIFE, "and buys her time")
	a.free()


func test_values_by_stage() -> void:
	var p: Array = _pair()
	var g: Golem = p[0]
	var a: AngelGolem = p[1]
	for s in [0, 12, 31]:
		_to_stage(a, s)
		check(a.max_health_cap() == 1200 + 60 * s, "stage %d: %d health" % [s, 1200 + 60 * s])
		check_near(a.regen_per_second(), 10.0 + 3.0 * float(s), "stage %d: healing" % s)
		check(a.has_lifetime() and a.tramples() and not a.is_full_size(),
			"stage %d: lifetime, trampling, never the full-size bonuses" % s)
	check(a.max_health_cap() == 3060 and is_equal_approx(a.regen_per_second(), 103.0), "140 m: 3060 LP, 103 LP/s")
	_to_stage(a, 11)
	check(not a.is_giant() and not a.can_sit(), "stage 11 (27,9 m): no giant yet")
	_to_stage(a, 12)
	check(a.is_giant() and a.can_sit() and a.body_scaled(), "stage 12 (32,1 m): the giant's package, she sits")
	_to_stage(a, 16)
	check(not a.is_hardened(), "stage 16 (56 m): not hardened")
	check(a.lightning_damage(100) == int(round(100.0 * Balance.GOLEM_LIGHTNING_MULT)), "lightning still double")
	_to_stage(a, 17)
	check(a.is_hardened() and not a.is_full_size(), "60 m: hardened, without the full-size bonuses")
	check(a.lightning_damage(100) == 100, "plain lightning")
	check_near(a.burn_damage_per_second(), Balance.GOLEM_BURN_DPS, "fire capped")
	_to_stage(a, 6)
	check(not a.can_strike_air(), "13,9 m: no airships yet")
	_to_stage(a, 7)
	check(a.can_strike_air(), "16 m: past the golem's level-6 size, she swats airships")
	check(not a.overdrive_capable(), "no overdrive")
	check_near(a.mana_upkeep_share(), 0.10, "10 %% of the income")
	check_near(a.mana_upkeep_flat(), 4.0, "plus 4 mana a second")
	check_near(a.mana_upkeep_rate(), 4.0, "without a tribe: the flat part")
	g.free()
	a.free()


## Nutzervorgabe 2026-12-21: je Stufe +3 (Trommeln +4) bis 70 / 100 / 110 / 70, Trampeln aus der Hoehe.
func test_damage_by_stage() -> void:
	var p: Array = _pair()
	var g: Golem = p[0]
	var a: AngelGolem = p[1]
	var expect: Dictionary = {
		0: [25, 45, 42, 25], 1: [28, 48, 46, 28], 10: [55, 75, 82, 55], 14: [67, 87, 98, 67],
		15: [70, 90, 102, 70], 17: [70, 96, 110, 70], 18: [70, 99, 110, 70], 19: [70, 100, 110, 70],
		31: [70, 100, 110, 70]}
	var kinds: Array = [Golem.ATTACK_SLAM, Golem.ATTACK_KICK, Golem.ATTACK_DRUM, Golem.ATTACK_SWAT]
	for s in expect:
		_to_stage(a, s)
		for i in range(kinds.size()):
			check(a.attack_damage(kinds[i]) == expect[s][i],
				"stage %d: %s %d (got %d)" % [s, kinds[i], expect[s][i], a.attack_damage(kinds[i])])
		check(a.trample_damage() == Golem.trample_damage_for_height(a.height_m()),
			"stage %d: trampling from the height" % s)
	_to_stage(a, 31)
	check(a.trample_damage() == Golem.trample_damage_for_height(140.0) and a.trample_damage() < 75,
		"140 m: trampling %d, less than the 75 of 200 m" % a.trample_damage())
	var drum: int = 0
	for h in range(Golem.DRUM_HITS.size()):
		drum += a.drum_hit_damage(h)
	check(drum == 110, "the drum's hits add up to 110")
	g.free()
	a.free()


## Seated: only stages that began at 30 m or more, never past the standing cap.
func test_sit_damage_growth() -> void:
	var a: AngelGolem = ANGEL_SCENE.instantiate() as AngelGolem
	_to_stage(a, 12)
	check(a.sit_steps() == 0 and is_zero_approx(a.sit_damage_growth(&"slam")), "stage 12 (27,9 -> 32,1 m): nothing")
	_to_stage(a, 13)
	check(a.sit_steps() == 1, "stage 13 began at 32,1 m")
	check_near(a.sit_damage_growth(&"slam"), 3.0, "+3 slam")
	check_near(a.sit_damage_growth(&"drum"), 4.0, "+4 drum")
	check(is_zero_approx(a.sit_damage_growth(Golem.CATEGORY_TRAMPLE)), "trampling: from the height")
	_to_stage(a, 31)
	check(a.sit_steps() == 19, "140 m: 19 stages at 30 m or more")
	check_near(a.sit_damage_growth(&"slam"), 45.0, "slam capped (25 + 45 = 70)")
	check_near(a.sit_damage_growth(&"kick"), 55.0, "kick capped (45 + 55 = 100)")
	check_near(a.sit_damage_growth(&"drum"), 68.0, "drum capped (42 + 68 = 110)")
	check_near(a.sit_damage_growth(&"swat"), 45.0, "swat capped (25 + 45 = 70)")
	a.free()


## Nutzervorgabe 2026-12-21: +2 Ziele je Stufe.
func test_targets_by_stage() -> void:
	var a: AngelGolem = ANGEL_SCENE.instantiate() as AngelGolem
	for s in [0, 1, 7, 17, 19, 31]:
		_to_stage(a, s)
		check(a.max_targets() == 5 + 2 * s, "stage %d: %d targets" % [s, 5 + 2 * s])
	_to_stage(a, 31)
	check(a.max_targets_of(Golem.ATTACK_STOMP) == 134 and a.max_targets_of(Golem.ATTACK_KICK) == 40,
		"140 m: the jump 134, the kick 40")
	a.free()


## Nutzervorgabe 2026-12-21: Radius und Breite der Schlagflaechen x 0,85 gegen die gleich grosse Golemin, in
## jeder Groesse. Below 30 m her curve over the height meets the golem's at all its own heights.
func test_areas_are_the_same_sized_golems_times_085() -> void:
	var p: Array = _pair()
	var g: Golem = p[0]
	var a: AngelGolem = p[1]
	for lvl in range(Balance.GOLEM_MAX_LEVEL + 1):
		var s: float = Golem.size_factor_for(lvl)
		check_near(AngelGolem.golemin_reach_for_size(s), Golem.reach_factor_for(lvl),
			"level %d: the golem's reach curve" % lvl, 0.0001)
	g.level = Balance.GOLEM_MAX_LEVEL
	for steps in [1, 4, 7]:
		g.growth_steps = steps
		check(g.height_m() < Balance.GOLEM_BODY_SCALE_HEIGHT, "growth step %d below 30 m" % steps)
		check_near(AngelGolem.golemin_reach_for_size(g.size_factor()), g.reach_factor(),
			"growth step %d: the golem's lane width" % steps, 0.0001)
		check_near(AngelGolem.golemin_slam_for_size(g.size_factor()), g.slam_scale(),
			"growth step %d: the golem's slam circle" % steps, 0.0001)
	_to_stage(a, 0)
	check_near(a.reach_factor(), 0.85 * pow(6.0 / Balance.GOLEM_HEIGHT, log(1.1) / log(1.2)),
		"6 m: the golem's curve x 0,85", 0.0001)
	check_near(a.slam_radius(), 0.85 * Golem.SLAM_RADIUS * pow(6.0 / Balance.GOLEM_HEIGHT, log(1.1) / log(1.2)),
		"6 m: slam radius x 0,85", 0.0001)
	_to_stage(a, 10)
	check(not a.body_scaled(), "24,3 m: not yet with the body")
	check_near(a.reach_factor(), 0.85 * AngelGolem.golemin_reach_for_size(a.size_factor()), "24 m: x 0,85", 0.0001)
	check_near(a.slam_scale(), 0.85 * AngelGolem.golemin_slam_for_size(a.size_factor()), "24 m: circle x 0,85", 0.0001)
	# From 30 m both with the body: the same ratio to the size.
	g.growth_steps = 15
	for s in [12, 17, 31]:
		_to_stage(a, s)
		check(a.body_scaled() and g.body_scaled(), "stage %d: with the body" % s)
		check_near(a.reach_factor() / a.size_factor(), 0.85 * g.reach_factor() / g.size_factor(),
			"stage %d: lane x 0,85 of the same-sized golem" % s, 0.0001)
		check_near(a.slam_scale() / a.size_factor(), 0.85 * g.slam_scale() / g.size_factor(),
			"stage %d: circle x 0,85" % s, 0.0001)
		check_near(a.trample_radius() / a.size_factor(), g.trample_radius() / g.size_factor(),
			"stage %d: the trample circle stays at the body" % s, 0.0001)
	for key in [&"sit_stomp", &"sit_wipe", &"sit_hand_slam"]:
		check_near(a.sit_area_factor(key), 0.85 * g.sit_area_factor(key), "%s: x 0,85" % key, 0.0001)
	g.free()
	a.free()


## Nutzervorgabe 2026-12-21: in JEDER Groesse 20 % schneller — Laufen und Drehen x 1,2, Haltungswechsel,
## Hinsetzen und Krebsgang x 0,8; die Zeiten der Golemin enden bei 120 m (GOLEM_TEMPO_MAX_HEIGHT).
func test_twenty_percent_faster_at_every_size() -> void:
	var a: AngelGolem = ANGEL_SCENE.instantiate() as AngelGolem
	for s in [0, 5, 12, 17, 22, 26, 31]:
		_to_stage(a, s)
		var h: float = a.height_m()
		var th: float = minf(h, 120.0)
		check_near(a.current_speed(), Golem.speed_for_size(a.size_factor()) * 1.2,
			"%.0f m: walks 20 %% faster" % h, 0.0001)
		check_near(a.speed, a.current_speed(), "%.0f m: her unit speed is that" % h, 0.0001)
		check_near(a.turn_rate(), Golem.standing_turn_rate(th) * 1.2, "%.0f m: turns 20 %% faster" % h, 0.0001)
		check_near(a.stance_switch_time(), minf(0.4 * sqrt(th / Balance.GOLEM_HEIGHT), 2.0) * 0.8,
			"%.0f m: crouching takes 80 %%" % h, 0.0001)
		check_near(a.sit_switch_time(), Balance.GOLEM_SIT_TIME * sqrt(th / 30.0) * 0.8,
			"%.0f m: sitting down too" % h, 0.0001)
		check_near(a.crab_switch_time(), Balance.GOLEM_CRAB_SWITCH_TIME * sqrt(th / 30.0) * 0.8,
			"%.0f m: the crab stand too" % h, 0.0001)
		check_near(a.strike_cooldown(), lerpf(1.8, 3.0, maxf((th - 4.725) / (80.0 - 4.725), 0.0)),
			"%.0f m: attacks at the golem's rhythm" % h, 0.0001)
	check_near(a.stance_switch_time(), 1.6, "140 m: 1,6 s instead of the golem's 2 s")
	check_near(a.sit_switch_time(), 4.8, "140 m: sits down in 4,8 s instead of 6 s", 0.001)
	a.free()


## Nutzervorgabe 2026-12-29: ihr Sprung kommt 20 % schneller als der der gleich grossen Golemin (der Clip mit
## ihm), alle anderen Angriffe im Takt der Golemin.
func test_her_jump_is_faster() -> void:
	var a: AngelGolem = ANGEL_SCENE.instantiate() as AngelGolem
	for s in [0, 8, 19, 31]:
		_to_stage(a, s)
		var rhythm: float = a.strike_cooldown() / Golem.STRIKE_COOLDOWN
		check_near(a.cooldown_for(Golem.ATTACK_STOMP), rhythm * 0.8, "stage %d: the jump takes 80 %%" % s, 0.0001)
		check_near(a.attack_duration(Golem.ATTACK_STOMP), a.cooldown_for(Golem.ATTACK_STOMP),
			"stage %d: its clip fills that time" % s, 0.0001)
		check_near(a.cooldown_for(Golem.ATTACK_SLAM), rhythm * 1.25, "stage %d: the slam as before" % s, 0.0001)
		check_near(a.cooldown_for(Golem.ATTACK_DRUM), rhythm * 1.8, "stage %d: the drum as before" % s, 0.0001)
		check_near(a.cooldown_for(Golem.ATTACK_KICK), rhythm * 1.8, "stage %d: the kick as before" % s, 0.0001)
	a.free()


## Nutzervorgabe 2026-12-29: keine 3 s Mindestzeit zwischen zwei Haltungswechseln, und sie richtet sich aus der
## gebueckten Haltung auf, um (wieder) zu springen. Springen kann sie weiter nur aus dem Stand. Die Golemin
## springt aus der Hocke nie.
func test_she_gets_up_to_jump_again() -> void:
	for angel in [true, false]:
		var w: Dictionary = _make_world()
		var g: Golem = w.um.spawn_unit(ANGEL_SCENE if angel else GOLEM_SCENE, 0, Vector3(64, 5, 64)) as Golem
		if angel:
			_to_stage(g as AngelGolem, 14)
		else:
			g.level = Balance.GOLEM_MAX_LEVEL
			g.growth_steps = 9
		g._stretch_queued = false
		g.facing = Vector3(0, 0, 1)
		g._heading = Vector3(0, 0, 1)
		g.stance = Golem.STANCE_CROUCH
		g._stance_age = 0.0   # she only just bent down
		check_near(g.stomp_plan_value(), 0.0, "nobody around: no reason to jump")
		# A crowd at both her SIDES: inside the jump's circle, out of reach of hands and kick.
		var foes: Array[Unit] = []
		for i in range(16):
			var u: Unit = w.um.spawn_unit(preload("res://scenes/units/warrior.tscn"), 1,
				Vector3(64.0 + g.stomp_radius() * (0.85 if i % 2 == 0 else -0.85), 5, 62.0 + 0.4 * float(i / 2)))
			u.max_health = 100000
			u.health = 100000
			foes.append(u)
		# ... and one ahead, so the hands have something to strike too.
		var ahead: Unit = w.um.spawn_unit(preload("res://scenes/units/warrior.tscn"), 1,
			Vector3(64, 5, 64.0 + Golem.SLAM_FORWARD * g.limb_factor()))
		ahead.max_health = 100000
		ahead.health = 100000
		w.um.tick(0.05)
		check(g.attack_worth(Golem.ATTACK_SLAM) > 0.0 and g.attack_worth(Golem.ATTACK_STOMP) > 0.0,
			"hands and jump both strike something")
		check(not g.can_stomp(), "crouched she cannot jump")
		check(g.stance_settled() == angel, "only the angel golem needs no waiting time")
		g._begin_attack(ahead)
		g._in_melee = true
		if not angel:
			g._stance_age = 1000.0
			check(g._choose_attack() != Golem.ATTACK_STOMP, "the golem never plans the jump from the crouch")
			_free_world(w)
			continue
		# The plan from the crouch pays the whole getting-up.
		var n: float = float(Balance.GOLEM_STANCE_PLAN_ATTACKS)
		var down: float = 0.0
		for kind in [Golem.ATTACK_SLAM, Golem.ATTACK_DRUM]:
			down = maxf(down, (g.attack_worth(Golem.ATTACK_STOMP) + n * g.attack_worth(kind))
				/ (g.stance_switch_time() + g.cooldown_for(Golem.ATTACK_STOMP) + n * g.cooldown_for(kind)))
		var up: float = (g.attack_worth(Golem.ATTACK_STOMP) + n * g.attack_worth(Golem.ATTACK_KICK)) \
			/ (2.0 * g.stance_switch_time() + g.cooldown_for(Golem.ATTACK_STOMP) + n * g.cooldown_for(Golem.ATTACK_KICK))
		check_near(g.stomp_plan_value(), maxf(down, up), "getting up + jump + three attacks", 0.001)
		check(g._choose_attack() == Golem.ATTACK_STOMP, "the crowd at her sides: the jump is her best plan")
		g._attack_or_switch()
		check(g.is_switching_stance() and g._stance_target == Golem.STANCE_STAND and g._pending_attack == &"",
			"she gets up first — nothing is struck yet")
		g._tick_stance(g.stance_switch_time() + 0.01)
		check(g.stance == Golem.STANCE_STAND and g.can_stomp(), "standing she may jump at once")
		g._attack_or_switch()
		check(g._pending_attack == Golem.ATTACK_STOMP, "and she jumps")
		# After the landing she gets up for the next jump.
		var again: bool = false
		for i in range(60):
			g._tick_pending_attack(0.05)
			g._tick_stance(0.05)
			g._tick_stretch(0.05)   # (runs the attack's clip out)
			if g.stance == Golem.STANCE_CROUCH and g.is_switching_stance():
				again = true
				break
		check(foes[0].health < 100000, "the landing struck the crowd")
		check(again and g._stance_target == Golem.STANCE_STAND, "then she gets up again to jump once more")
		g.stomp_enabled = false
		check(not g.may_plan_stomp(), "switched off: no jump")
		_free_world(w)


func test_her_model() -> void:
	var a: AngelGolem = ANGEL_SCENE.instantiate() as AngelGolem
	check(a.model_file() == "models/units/golem_angel.glb", "the ballet golem")
	check(ResourceLoader.exists("res://assets/models/units/golem_angel.glb"), "the file is there")
	check_near(a.rise_depth(), a.height_m() + 0.2, "she rises from her own depth")
	check(AngelGolem.max_body_radius() > DemonGolem.max_body_radius(), "the catapult's widest body is hers")
	a.free()
