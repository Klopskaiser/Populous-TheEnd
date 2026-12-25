extends TestBase

## Gaben von Feenkoenigin und Drachenmaid (Nutzervorgabe 2026-12-21): beide 1,1-mal so gross;
## Fee: Tierzucht doppelt so schnell (Bewegung in test_shaman_movement, Bau in test_build_time);
## Drachenmaid: Saegewerk doppelt so schnell, dauerhafter Feuerschutz und der Feueratem — der
## Flammenstoss einer Feuerramme mit vier Leuten (FlameBurst), der eigene Leute verschont
## (Panzerreparatur in test_steam_tank).

const TICK: float = 0.05

const SHAMAN_SCENE: PackedScene = preload("res://scenes/units/shaman.tscn")
const BRAVE_SCENE: PackedScene = preload("res://scenes/units/brave.tscn")
const HUT_SCENE: PackedScene = preload("res://scenes/buildings/hut.tscn")


func _make_world(kind: StringName) -> Dictionary:
	var td: TerrainData = TerrainData.new()
	for i in range(td.heights.size()):
		td.heights[i] = 5.0
	var nav: NavGrid = NavGrid.new(td)
	var tribe: Tribe = Tribe.new(0)
	tribe.shaman_kind = kind
	var enemy: Tribe = Tribe.new(1)
	enemy.shaman_kind = ShamanKind.LAMIA
	var tm: TreeManager = TreeManager.new()
	tm.setup(td, nav)
	var wpm: WoodPileManager = WoodPileManager.new()
	wpm.setup(td)
	var um: UnitManager = UnitManager.new()
	um.setup(td, nav, [tribe, enemy] as Array[Tribe], tm, wpm)
	var bm: BuildingManager = BuildingManager.new()
	bm.setup(td, nav, um, wpm)
	um.building_manager = bm
	return {"td": td, "nav": nav, "tribe": tribe, "enemy": enemy, "um": um, "bm": bm,
		"tm": tm, "wpm": wpm}


func _free_world(w: Dictionary) -> void:
	w.bm.free()
	w.um.free()
	w.tm.free()
	w.wpm.free()


func _tick(w: Dictionary, seconds: float) -> void:
	for i in range(int(round(seconds / TICK))):
		w.bm.tick(TICK)
		w.um.tick_units(TICK)
		w.um.tick(TICK)


func _spawn(w: Dictionary, scene: PackedScene, at: Vector3, tribe_id: int = 0) -> Unit:
	return w.um.spawn_unit(scene, tribe_id, at)


# --- Both ---------------------------------------------------------------------------------------

func test_both_are_a_tenth_taller() -> void:
	for kind in [ShamanKind.FAIRY_QUEEN, ShamanKind.DRAGON_MAID, ShamanKind.LAMIA]:
		var w: Dictionary = _make_world(kind)
		var s: Shaman = _spawn(w, SHAMAN_SCENE, Vector3(60, 5, 60)) as Shaman
		var mult: float = 1.0 if kind == ShamanKind.LAMIA else 1.1
		check_near(s.sprite_scale(), Balance.SHAMAN_SPRITE_SCALE * mult, "%s: sprite scale" % kind, 0.0001)
		check_near(s.render_scale_for(w.tribe), Balance.SHAMAN_SPRITE_SCALE * mult,
			"%s: the renderer reads the same before add_unit" % kind, 0.0001)
		check_near(s.figure_height(), Balance.SHAMAN_SPRITE_SCALE * mult * Balance.UNIT_FIGURE_HEIGHT_AT_SCALE_1,
			"%s: figure height %.2f m" % [kind, s.figure_height()], 0.0001)
		_free_world(w)


func test_building_speeds() -> void:
	var fairy: Tribe = Tribe.new(0)
	fairy.shaman_kind = ShamanKind.FAIRY_QUEEN
	var dragon: Tribe = Tribe.new(1)
	dragon.shaman_kind = ShamanKind.DRAGON_MAID
	check(is_equal_approx(fairy.building_speed(&"animal_farm"), 2.0), "fairy: animal farm x2")
	check(is_equal_approx(fairy.building_speed(&"sawmill"), 1.0), "fairy: sawmill x1")
	check(is_equal_approx(dragon.building_speed(&"sawmill"), 2.0), "dragon maid: sawmill x2")
	check(is_equal_approx(dragon.building_speed(&"animal_farm"), 1.0), "dragon maid: animal farm x1")
	check(is_equal_approx(dragon.tank_repair_mult(), Balance.DRAGON_TANK_REPAIR_MULT)
		and is_equal_approx(fairy.tank_repair_mult(), 1.0), "only the dragon maid repairs tanks faster")
	check(fairy.hut_upgrade_discount() == Balance.FAIRY_HUT_UPGRADE_DISCOUNT
		and dragon.hut_upgrade_discount() == 0, "only the fairy builds huts cheaper")
	check(is_zero_approx(fairy.build_finish_time())
		and is_equal_approx(dragon.build_finish_time(), Balance.BUILD_FINISH_TIME),
		"only the fairy skips the finish")


# --- Dragon maid: fire ----------------------------------------------------------------------------

func test_dragon_maid_is_fire_proof() -> void:
	for kind in [ShamanKind.DRAGON_MAID, ShamanKind.LAMIA]:
		var w: Dictionary = _make_world(kind)
		var s: Shaman = _spawn(w, SHAMAN_SCENE, Vector3(60, 5, 60)) as Shaman
		s.ignite(s.position + Vector3(1, 0, 0))
		check(s.is_burning(), "%s burns" % kind)
		if kind == ShamanKind.DRAGON_MAID:
			check(s.effective_burn_dps() <= Balance.BUFF_FIRE_RESIST_DPS_CAP + 0.001,
				"the dragon maid burns at most %.0f HP/s (%.1f)"
					% [Balance.BUFF_FIRE_RESIST_DPS_CAP, s.effective_burn_dps()])
		else:
			check(s.effective_burn_dps() > Balance.BUFF_FIRE_RESIST_DPS_CAP,
				"others burn as before (%.1f)" % s.effective_burn_dps())
		_free_world(w)


func test_breath_hits_the_enemy_in_the_cone_and_spares_her_own() -> void:
	var w: Dictionary = _make_world(ShamanKind.DRAGON_MAID)
	var s: Shaman = _spawn(w, SHAMAN_SCENE, Vector3(60, 5, 60)) as Shaman
	check(s.breathes_fire() and s._is_ranged(), "she fights from range")
	var foe: Unit = _spawn(w, BRAVE_SCENE, Vector3(63, 5, 60), 1)
	var friend: Unit = _spawn(w, BRAVE_SCENE, Vector3(62, 5, 60.4), 0)
	var far: Unit = _spawn(w, BRAVE_SCENE, Vector3(68, 5, 60), 1)
	var hp_foe: int = foe.health
	var hp_friend: int = friend.health
	var hp_far: int = far.health
	s.order_attack(foe)
	var started: bool = false
	for i in range(20):
		_tick(w, TICK)
		if s._breath_time > 0.0:
			started = true
			break
	check(started, "she opens a breath on the foe 3 m away")
	check(s.attack_anim == Shaman.BREATH_ANIM, "with the breath animation (%s)" % s.attack_anim)
	_tick(w, 0.3)
	check(foe.health <= hp_foe - Balance.FIRERAM_BURST_DAMAGE,
		"the foe takes the burst's %d (%d -> %d)" % [Balance.FIRERAM_BURST_DAMAGE, hp_foe, foe.health])
	check(foe.is_burning() or foe.state == Unit.State.DEAD, "and burns")
	check(friend.health == hp_friend and not friend.is_burning(), "her own brave in the cone is spared")
	check(far.health == hp_far and not far.is_burning(), "8 m away nothing happens")
	_free_world(w)


func test_breath_lasts_and_reloads_like_a_full_fire_ram() -> void:
	var w: Dictionary = _make_world(ShamanKind.DRAGON_MAID)
	var s: Shaman = _spawn(w, SHAMAN_SCENE, Vector3(60, 5, 60)) as Shaman
	var foe: Unit = _spawn(w, BRAVE_SCENE, Vector3(63, 5, 60), 1)
	foe.max_health = 100000
	foe.health = 100000
	s._face_point(foe.position)
	s._breathe_at(foe.position)
	check(s._breath_seq == 1 and is_equal_approx(s._breath_time, Balance.FIRERAM_FLAME_DURATION),
		"a breath of %.1f s" % Balance.FIRERAM_FLAME_DURATION)
	s._breathe_at(foe.position)
	check(s._breath_seq == 1, "no second breath while one runs")
	for i in range(int(round((Balance.FIRERAM_FLAME_DURATION + 0.05) / TICK))):
		s._tick_breath(TICK)
	check(is_zero_approx(s._breath_time), "the breath is over")
	check(s._breath_reload > Balance.FIRERAM_COOLDOWN_FULL_CREW - 2.0 * TICK
		and s._breath_reload <= Balance.FIRERAM_COOLDOWN_FULL_CREW,
		"then %.1f s to reload (%.2f)" % [Balance.FIRERAM_COOLDOWN_FULL_CREW, s._breath_reload])
	s._breathe_at(foe.position)
	check(s._breath_seq == 1, "no breath while reloading")
	for i in range(int(round(Balance.FIRERAM_COOLDOWN_FULL_CREW / TICK)) + 1):
		s._tick_breath(TICK)
	s._breathe_at(foe.position)
	check(s._breath_seq == 2, "after the reload the next breath")
	check(s.fire_attack_key() != "", "each breath has its own fire key")
	_free_world(w)


func test_breath_sets_enemy_buildings_in_lava_contact() -> void:
	var w: Dictionary = _make_world(ShamanKind.DRAGON_MAID)
	var hut: Building = w.bm.place(HUT_SCENE, w.enemy, Vector2i(66, 60), 0, true)
	var own: Building = w.bm.place(HUT_SCENE, w.tribe, Vector2i(60, 66), 0, true)
	var s: Shaman = _spawn(w, SHAMAN_SCENE, Vector3(58, 5, 62)) as Shaman
	s.order_attack_building(hut)
	var touched: bool = false
	for i in range(int(8.0 / TICK)):
		_tick(w, TICK)
		if hut._lava_contact_accum > 0.0 or hut.health < hut.max_health:
			touched = true
			break
	check(touched, "the enemy hut gets lava contact from her breath")
	check(own._lava_contact_accum == 0.0 and own.health == own.max_health, "her own hut does not")
	_free_world(w)


func test_breath_does_not_reach_the_air() -> void:
	var w: Dictionary = _make_world(ShamanKind.DRAGON_MAID)
	var s: Shaman = _spawn(w, SHAMAN_SCENE, Vector3(60, 5, 60)) as Shaman
	var foe: Unit = _spawn(w, BRAVE_SCENE, Vector3(63, 5, 60), 1)
	foe.throw_airborne(Vector3(0.0, 8.0, 0.0), 0, true)
	check(foe.is_airborne(), "the foe is in the air")
	s.order_attack(foe)
	check(s.attack_target != foe, "she does not take a target in the air")
	_free_world(w)


## Nutzervorgabe 2026-12-22: ihre Flammen sind in der Welt zu sehen (FlameJet), vom Maul zum Boden.
func test_breath_shows_flames_in_the_world() -> void:
	check(is_equal_approx(FlameJet.breath_height(0.0, 1.65), 1.65), "the jet starts at her mouth")
	check(FlameJet.breath_height(0.3, 1.65) < 1.65 and FlameJet.breath_height(0.3, 1.65) > 0.0, "falls")
	check(is_zero_approx(FlameJet.breath_height(FlameJet.BREATH_GROUND_SHARE, 1.65))
		and is_zero_approx(FlameJet.breath_height(1.0, 1.65)), "and runs along the ground")
	var w: Dictionary = _make_world(ShamanKind.DRAGON_MAID)
	var s: Shaman = _spawn(w, SHAMAN_SCENE, Vector3(60, 5, 60)) as Shaman
	s._breathe_at(Vector3(63, 5, 60))
	check(s._breath_jet == null, "outside the tree (headless worlds) nothing is drawn")
	s._breath_jet = FlameJet.create(s, FlameJet.BREATH_QUADS)
	s._breath_jet.visible = true
	s._breath_time = 0.5
	s._place_breath_jet()
	check(s._breath_jet.multimesh.instance_count == FlameJet.BREATH_QUADS, "a chain of tongues")
	for i in range(FlameJet.BREATH_QUADS):
		for share in [0.0, 0.5, 1.0]:
			var at: float = lerpf(Shaman.BREATH_MOUTH_FORWARD, FlameBurst.RANGE, share)
			check(absf(FlameJet.breath_across(i, at, share)) <= FlameBurst.half_width(at),
				"tongue %d stays in the burning cone at %.1f m" % [i, at])
	# The open mouth of the sheet repeats while the breath lasts.
	s.anim_base_name = Shaman.BREATH_ANIM
	s.anim_start_ms = Time.get_ticks_msec() - 700
	s._hold_breath_pose()
	check(absi(Time.get_ticks_msec() - s.anim_start_ms - Shaman.BREATH_ANIM_OPEN_MS) < 50,
		"past the open frames the sheet goes back to the first of them")
	s.take_damage(99999)
	s.tick(TICK)
	check(not s._breath_jet.visible, "her death puts the flames out")
	_free_world(w)


## One attack only (user spec 2026-12-23): between two breaths she stands calm instead of repeating
## the sheet without flames, and draws breath right before the next jet.
func test_she_stands_calm_between_two_breaths() -> void:
	var w: Dictionary = _make_world(ShamanKind.DRAGON_MAID)
	var s: Shaman = _spawn(w, SHAMAN_SCENE, Vector3(60, 5, 60)) as Shaman
	s.attack_anim = Shaman.BREATH_ANIM
	s.state = Unit.State.ATTACK
	s._in_melee = true
	s._breath_time = 0.5
	check(s._anim_base() == Shaman.BREATH_ANIM, "breathing: the breath sheet")
	s._breath_time = 0.0
	for step: Array in [[Balance.FIRERAM_COOLDOWN_FULL_CREW - 0.05, Shaman.BREATH_ANIM, "her mouth closes"],
			[Balance.FIRERAM_COOLDOWN_FULL_CREW * 0.5, &"idle", "she stands calm"],
			[0.2, Shaman.BREATH_ANIM, "she draws breath"]]:
		s._breath_reload = step[0]
		check(s._anim_base() == step[1], "%.2f s before the next jet: %s (%s)" % [step[0], step[2], s._anim_base()])
	_free_world(w)


## Nutzervorgabe 2026-12-25: auch ihr Feueratem misst eine Golemin zum Rand des Zielkreises, wie die Feuerramme.
func test_dragon_maid_breathes_at_a_golem_by_her_rim() -> void:
	var w: Dictionary = _make_world(ShamanKind.DRAGON_MAID)
	var g: Golem = _spawn(w, load("res://scenes/units/golem.tscn"), Vector3(40, 5, 64), 1) as Golem
	while g.height_m() < 79.0:
		g._credit_kill()
	g._stretch_queued = false
	g.snap_shown_size()
	var at: Vector3 = g.position
	var s: Shaman = _spawn(w, SHAMAN_SCENE, at + Vector3(g.target_radius() + 7.0, 0, 0)) as Shaman
	s.max_health = 100000
	s.health = 100000
	s.order_attack(g)
	for i in range(100):
		g.state = Unit.State.IDLE
		g.attack_target = null
		g.position = at
		g._sync_soa_pos()
		_tick(w, TICK)
	check(int(g.damage_taken.get(&"shaman", 0)) > 0 and g.is_burning(), "her flames reach the golem (%s)" % g.damage_taken)
	check(s.reach_dist_to(g) >= 3.0, "from in front of the rim (%.1f m)" % s.reach_dist_to(g))
	_free_world(w)
