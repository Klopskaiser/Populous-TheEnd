extends TestBase

## Verstärkter Wachturm since 2026-12-28 (user spec): the crew stays through destruction
## stages 1 and 2, a storm still throws it out at once; the Bolzenwerfer on the rotating
## platform (TowerBallista) and its bolts that burst where they strike steeply (TowerBolt).

const TICK: float = 0.05

const RTOWER_SCENE: PackedScene = preload("res://scenes/buildings/reinforced_watchtower.tscn")
const HUT_SCENE: PackedScene = preload("res://scenes/buildings/hut.tscn")
const BRAVE_SCENE: PackedScene = preload("res://scenes/units/brave.tscn")
const WARRIOR_SCENE: PackedScene = preload("res://scenes/units/warrior.tscn")
const FIREWARRIOR_SCENE: PackedScene = preload("res://scenes/units/firewarrior.tscn")
const PREACHER_SCENE: PackedScene = preload("res://scenes/units/preacher.tscn")


func _make_world() -> Dictionary:
	var td: TerrainData = TerrainData.new()
	for i in range(td.heights.size()):
		td.heights[i] = 5.0
	var nav: NavGrid = NavGrid.new(td)
	var tribe0: Tribe = Tribe.new(0)
	var tribe1: Tribe = Tribe.new(1)
	var wpm: WoodPileManager = WoodPileManager.new()
	wpm.setup(td)
	var um: UnitManager = UnitManager.new()
	um.setup(td, nav, [tribe0, tribe1] as Array[Tribe], null, wpm)
	var bm: BuildingManager = BuildingManager.new()
	bm.setup(td, nav, um, wpm)
	um.building_manager = bm
	return {"td": td, "nav": nav, "tribe0": tribe0, "tribe1": tribe1,
		"um": um, "bm": bm, "wpm": wpm}


func _free_world(w: Dictionary) -> void:
	w.bm.free()
	w.um.free()
	w.wpm.free()


func _tower(w: Dictionary) -> ReinforcedWatchtower:
	return w.bm.place(RTOWER_SCENE, w.tribe0, Vector2i(60, 60), 0, true) as ReinforcedWatchtower


func _man(w: Dictionary, t: Watchtower, scenes: Array) -> Array:
	var out: Array = []
	for s in scenes:
		var u: Unit = w.um.spawn_unit(s, 0, t.edge_spawn_position())
		check(t.admit_crew(u), "crew admitted")
		out.append(u)
	return out


## An enemy `dist` metres from the tower's axis in direction `angle` (0 = +z).
func _enemy(w: Dictionary, t: Building, dist: float, angle: float = 0.0,
		scene: PackedScene = BRAVE_SCENE) -> Unit:
	var at: Vector3 = t.center_world() + Vector3(sin(angle), 0.0, cos(angle)) * dist
	var u: Unit = w.um.spawn_unit(scene, 1, at)
	u.max_health = 5000
	u.health = 5000
	return u


## Ticks the tower and the bolts only: the targets stand still.
func _run(w: Dictionary, t: Building, seconds: float, done: Callable = Callable()) -> float:
	var at: float = 0.0
	while at < seconds:
		w.um.tick(TICK)
		t.tick(TICK)
		at += TICK
		if done.is_valid() and done.call():
			break
	return at


# --- Crew and damage -------------------------------------------------------------

func test_the_crew_stays_until_the_third_stage() -> void:
	var w: Dictionary = _make_world()
	var t: ReinforcedWatchtower = _tower(w)
	check(ReinforcedWatchtower.BOARD_COST == 7 and t.wood_cost == 7, "costs 7 boards")
	var crew: Array = _man(w, t, [WARRIOR_SCENE, FIREWARRIOR_SCENE, FIREWARRIOR_SCENE])
	t.apply_destruction_stages(1)
	check(t.destruction_stage() == 1 and t.crew_count() == 3, "stage 1: everybody stays")
	check(t.wards_spells() and t.ballista_manned(), "stage 1: ward and Bolzenwerfer work on")
	t.apply_destruction_stages(1)
	check(t.destruction_stage() == 2 and t.crew_count() == 3, "stage 2: everybody stays")
	t.take_damage(int(t.max_health * 0.29), Building.DMG_RANGED)
	check(t.crew_count() == 3, "still stage 2 (%d)" % t.destruction_stage())
	t.take_damage(int(t.max_health * 0.02))
	check(t.destruction_stage() == 3 and t.crew_count() == 0, "stage 3: out")
	check(not t.is_usable() and not t.admit_crew(crew[0]), "stage 3: nobody gets in")
	for u in crew:
		check(not u.garrison_housed, "back in the world")
	_free_world(w)


func test_a_damaged_tower_takes_crew_and_is_repaired() -> void:
	var w: Dictionary = _make_world()
	var t: ReinforcedWatchtower = _tower(w)
	t.apply_destruction_stages(2)
	_man(w, t, [WARRIOR_SCENE])
	check(t.crew_count() == 1, "a tower at stage 2 can be manned")
	var brave: Unit = w.um.spawn_unit(BRAVE_SCENE, 0, t.entrance_world())
	check(GameCursor.building_badge(t, [brave] as Array[Unit], false) == GameCursor.Badge.HAMMER,
		"braves see the hammer")
	check(t.wants_more_repair_wood() and t.repair_wood_missing() == 4, "repair owes boards (%d)"
		% t.repair_wood_missing())
	_free_world(w)


func test_a_catapult_stone_throws_nobody_out_before_stage_three() -> void:
	var w: Dictionary = _make_world()
	var t: ReinforcedWatchtower = _tower(w)
	var crew: Array = _man(w, t, [WARRIOR_SCENE, FIREWARRIOR_SCENE])
	check(t.holds_occupants_after(1) and t.holds_occupants_after(2) and not t.holds_occupants_after(3),
		"holds two stages")
	for i in range(3):
		var shot: SiegeShot = SiegeShot.new()
		shot.tribe_id = 1
		shot.unit_manager = w.um
		shot.building_manager = w.bm
		shot.terrain_data = w.td
		shot.target_pos = t.center_world()
		shot._impact()
		w.um.tick(TICK)   # include the stone's lava puddle
		for u in crew:
			if i < 2:
				check(u.health == u.max_health and not u.is_burning(), "stone and lava spare the crew")
				check(u.state == Unit.State.GARRISON, "the shockwave cannot topple the crew")
			else:
				check(not u.garrison_housed and u.health < u.max_health, "the ejecting stone hurts")
		check(t.crew_count() == (2 if i < 2 else 0), "stone %d: %d in the tower" % [i + 1, t.crew_count()])
		shot.free()
	_free_world(w)


func test_a_storm_throws_the_crew_out_of_a_whole_tower_every_time() -> void:
	var w: Dictionary = _make_world()
	var t: ReinforcedWatchtower = _tower(w)
	var crew: Array = _man(w, t, [WARRIOR_SCENE, WARRIOR_SCENE])
	t.begin_storm()
	check(t.crew_count() == 0 and t.health == t.max_health, "out at once, tower whole")
	for u in crew:
		check(u.state != Unit.State.DEAD, "alive")
		u._set_state(Unit.State.IDLE)
		check(t.admit_crew(u), "back in after the storm was beaten off")
	t.begin_storm()
	check(t.crew_count() == 0, "the next storm throws them out again")
	_free_world(w)


# --- Bolzenwerfer ----------------------------------------------------------------

func test_the_first_two_man_the_ballista_and_the_third_fights_on() -> void:
	var w: Dictionary = _make_world()
	var t: ReinforcedWatchtower = _tower(w)
	_man(w, t, [FIREWARRIOR_SCENE])
	var foe: Unit = _enemy(w, t, 9.0)
	_run(w, t, 1.0)
	check(t.ballista_manned() and t.ballista.ammo < TowerBallista.MAGAZINE, "one alone fires it")
	check(not t._fire_cd.has(t.crew[0]), "and throws no fireballs")
	_man(w, t, [PREACHER_SCENE, FIREWARRIOR_SCENE])
	t._fire_cd.clear()
	_run(w, t, 2.0)
	check(t.ballista_manned() and t.ballista.ammo < TowerBallista.MAGAZINE, "two fire it")
	check(not t._fire_cd.has(t.crew[0]) and t._fire_cd.has(t.crew[2]), "gunners do not throw, the third does")
	check(foe.state != Unit.State.SIT, "a preacher at the crossbow does not preach")
	check(foe.health < 5000, "the enemy is hit")
	_free_world(w)


func test_rate_magazine_and_reload_like_the_ausf_b() -> void:
	check(is_equal_approx(TowerBallista.SHOT_INTERVAL, Balance.STEAM_TANK_CROSSBOW_SHOT_INTERVAL)
		and TowerBallista.MAGAZINE == Balance.STEAM_TANK_CROSSBOW_MAGAZINE
		and is_equal_approx(TowerBallista.RELOAD_TIME, Balance.STEAM_TANK_CROSSBOW_RELOAD_TIME),
		"values of the Ausf. B")
	var w: Dictionary = _make_world()
	var t: ReinforcedWatchtower = _tower(w)
	_man(w, t, [WARRIOR_SCENE, WARRIOR_SCENE])
	_enemy(w, t, 8.0).max_health = 100000
	w.tribe1.units[0].health = 100000
	w.tribe1.units[0].push_immune = true
	var spent: float = _run(w, t, 30.0, func() -> bool: return t.ballista.ammo <= 0)
	check(t.ballista.is_reloading(), "empty: reloads")
	check(spent > 9.0 and spent < 13.0, "25 bolts in about 10 s (%.1f)" % spent)
	var pause: float = _run(w, t, 5.0, func() -> bool: return t.ballista.ammo > 0)
	check(absf(pause - 3.0) < 0.3, "3 s reload (%.2f)" % pause)
	_free_world(w)


func test_one_alone_fires_and_reloads_at_half_the_rate() -> void:
	var w: Dictionary = _make_world()
	var t: ReinforcedWatchtower = _tower(w)
	_man(w, t, [WARRIOR_SCENE])
	var foe: Unit = _enemy(w, t, 8.0)
	foe.max_health = 100000
	foe.health = 100000
	foe.push_immune = true
	var spent: float = _run(w, t, 40.0, func() -> bool: return t.ballista.ammo <= 0)
	check(spent > 19.0 and spent < 23.0, "25 bolts in about 20 s (%.1f)" % spent)
	var pause: float = _run(w, t, 10.0, func() -> bool: return t.ballista.ammo > 0)
	check(absf(pause - 6.0) < 0.4, "6 s reload (%.2f)" % pause)
	_run(w, t, 40.0, func() -> bool: return t.ballista.ammo <= 0)
	_run(w, t, 2.0)
	_man(w, t, [WARRIOR_SCENE])
	pause = _run(w, t, 10.0, func() -> bool: return t.ballista.ammo > 0)
	check(absf(pause - 2.0) < 0.4, "a second one joining finishes the reload at full pace (%.2f)" % pause)
	_free_world(w)


func test_the_third_has_the_tower_range() -> void:
	var w: Dictionary = _make_world()
	var t: ReinforcedWatchtower = _tower(w)
	_man(w, t, [WARRIOR_SCENE, WARRIOR_SCENE, FIREWARRIOR_SCENE])
	_enemy(w, t, Balance.FIREWARRIOR_FIRE_RANGE + 2.0)
	_run(w, t, 1.0)
	check(t._fire_cd.has(t.crew[2]) and float(t._fire_cd[t.crew[2]]) > 0.0, "throws beyond his own range")
	_free_world(w)


func test_range_all_around_and_down_to_the_wall() -> void:
	for angle in [0.0, 1.9, PI, -1.2]:
		for dist in [1.9, 4.0, 14.5]:
			var w: Dictionary = _make_world()
			var t: ReinforcedWatchtower = _tower(w)
			_man(w, t, [WARRIOR_SCENE, WARRIOR_SCENE])
			var foe: Unit = _enemy(w, t, dist, angle)
			_run(w, t, 3.0, func() -> bool: return foe.health < 5000)
			check(foe.health < 5000, "hits at %.1f m, %.0f degrees" % [dist, rad_to_deg(angle)])
			_free_world(w)
	var w2: Dictionary = _make_world()
	var t2: ReinforcedWatchtower = _tower(w2)
	_man(w2, t2, [WARRIOR_SCENE, WARRIOR_SCENE])
	_enemy(w2, t2, 15.6)
	_run(w2, t2, 2.0)
	check(t2.ballista.ammo == TowerBallista.MAGAZINE, "out of range beyond 15 m")
	_free_world(w2)


func test_a_building_in_the_line_is_not_shot_at() -> void:
	var w: Dictionary = _make_world()
	var t: ReinforcedWatchtower = _tower(w)
	_man(w, t, [WARRIOR_SCENE, WARRIOR_SCENE])
	var hut: Building = w.bm.place(HUT_SCENE, w.tribe0, Vector2i(60, 69), 0, true)
	var foe: Unit = _enemy(w, t, hut.center_world().z - t.center_world().z + float(hut.footprint.y) * 0.5 + 0.5)
	_run(w, t, 1.5)
	check(t.ballista.target == null and foe.health == 5000, "own hut in between: no shot")
	_free_world(w)


# --- Bolt ------------------------------------------------------------------------

func _bolt(w: Dictionary, t: ReinforcedWatchtower, gunner, dist: float,
		height: float = 0.0) -> TowerBolt:
	var from: Vector3 = t.center_world() + Vector3(0.0, 6.7, 1.5)
	var b: TowerBolt = TowerBolt.new()
	b.setup_from_tower(t, gunner, from, t.center_world() + Vector3(0.0, height, dist), 13.5)
	w.um.register_projectile(b)
	return b


func _fly(b: TowerBolt) -> void:
	for i in range(400):
		if b.done:
			return
		b.tick(0.02)


func test_bolt_damage_against_buildings_and_armour() -> void:
	for scene in [preload("res://scenes/units/crossbow_flak.tscn"),
			preload("res://scenes/units/steam_tank_crossbow.tscn"), WARRIOR_SCENE, FIREWARRIOR_SCENE]:
		var w := _make_world()
		var tower := _tower(w)
		var at := tower.center_world()
		var shooter: Unit = w.um.spawn_unit(scene, 0, at)
		var tank: Unit = w.um.spawn_unit(preload("res://scenes/units/steam_tank_cannon.tscn"),
			1, at + Vector3.BACK * 7.0)
		var hut: Building = w.bm.place(HUT_SCENE, w.tribe1, Vector2i(59, 69), 0, true)
		for target in [tank, hut]:
			var b: FlakBolt
			if shooter is CrewedVehicle:
				b = FlakBolt.new()
				b.setup(shooter, at + Vector3(0, FlakBolt.FLY_HEIGHT, 2), target.position, 14.0)
				w.um.register_projectile(b)
			else:
				b = _bolt(w, tower, shooter, 10.0)
			for i in 100:
				if b.done:
					break
				b.tick(0.02)
			var expected := 5 if target == hut else 10
			check(target.health == target.max_health - expected, "%s deals %d to %s" % [
				shooter.unit_kind(), expected, target.name])
			if target == tank:
				if b is TowerBolt:
					var burst := _bolt(w, tower, shooter, 6.0)
					burst.position = tank.position
					burst._burst()
					check(tank.health == tank.max_health - 20, "a tower burst also deals 10")
					burst.done = true
				tank.position.x += 8.0
				tank._sync_soa_pos()
		_free_world(w)


func test_a_steep_bolt_bursts_and_a_flat_one_glides() -> void:
	var w: Dictionary = _make_world()
	var t: ReinforcedWatchtower = _tower(w)
	var gunner: Unit = _man(w, t, [WARRIOR_SCENE])[0]
	var c: Vector3 = t.center_world()
	# Beside the impact, off the flight line: only the burst reaches the first two.
	var near: Unit = _enemy(w, t, Vector2(0.9, 6.0).length(), atan2(0.9, 6.0))
	var behind: Unit = _enemy(w, t, 6.8)
	var far: Unit = _enemy(w, t, Vector2(1.3, 6.0).length(), atan2(-1.3, 6.0))
	w.um._rebuild_grid()
	var b: TowerBolt = _bolt(w, t, gunner, 6.0)
	_fly(b)
	check(b.burst_at != Vector3.INF and absf(b.burst_at.z - c.z - 6.0) < 0.3, "bursts where it was aimed")
	check(near.health == 5000 - 10 and behind.health == 5000 - 10, "10 damage within 1 m (%d, %d)"
		% [5000 - near.health, 5000 - behind.health])
	check(far.health == 5000, "nothing beyond 1 m")
	var flat: TowerBolt = _bolt(w, t, gunner, 14.0, FlakBolt.FLY_HEIGHT)
	_fly(flat)
	check(flat.burst_at == Vector3.INF and not flat.descending, "a flat bolt glides")
	check(flat._travel >= 13.4, "to the end of the range (%.1f)" % flat._travel)
	_free_world(w)


func test_the_burst_shoves_or_rolls_like_a_direct_hit() -> void:
	var w: Dictionary = _make_world()
	var t: ReinforcedWatchtower = _tower(w)
	var gunner: Unit = _man(w, t, [WARRIOR_SCENE])[0]
	var moved: int = 0
	var rolled: int = 0
	for i in range(60):
		var foe: Unit = _enemy(w, t, 6.7)
		w.um._rebuild_grid()
		_fly(_bolt(w, t, gunner, 6.0))
		if foe.state == Unit.State.ROLL:
			rolled += 1
		elif foe._knockback_remaining != Vector3.ZERO:
			moved += 1
		foe._die()
		w.um.tick(0.0)
	check(rolled > 3 and moved > 10, "rolls (%d) and shoves (%d) of 60" % [rolled, moved])
	_free_world(w)


func test_save_keeps_the_magazine_and_aim() -> void:
	var w: Dictionary = _make_world()
	var t: ReinforcedWatchtower = _tower(w)
	t.ballista.ammo = 7
	t.ballista.yaw = 1.25
	t.ballista.reload_left = 0.5
	var copy: TowerBallista = TowerBallista.new(t)
	copy.from_save(t.ballista.to_save())
	check(copy.ammo == 7 and is_equal_approx(copy.yaw, 1.25) and is_equal_approx(copy.reload_left, 0.5), "round trip")
	copy.from_save([])
	check(copy.ammo == 7, "an old save leaves it alone")
	_free_world(w)


func test_the_info_line_names_magazine_and_pace() -> void:
	var w: Dictionary = _make_world()
	var t: ReinforcedWatchtower = _tower(w)
	check(Sidebar._ballista_info(t).contains("unbesetzt"), "nobody: the line says so")
	_man(w, t, [FIREWARRIOR_SCENE])
	check(Sidebar._ballista_info(t).contains("25/25, halbe Rate"), "one alone: half the pace")
	_man(w, t, [FIREWARRIOR_SCENE])
	check(Sidebar._ballista_info(t).ends_with("Bolzen: 25/25"), "two: the line shows the magazine")
	_free_world(w)
