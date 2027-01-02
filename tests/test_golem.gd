extends TestBase

## Zauber 13 "Golem beschwören" (2026-09-06): beschwoert am Zielpunkt eine
## grosse, zeitlich begrenzte Riesin mit Flaechen-Nahkampf. Diese Datei nagelt
## die Nutzer-Spezifikation fest: 800 LP, 3,5 m/s, Reichweite 3 m, ZWEI Angriffe
## (2026-11-15) — Handschlag = Kreis rundherum (25 Schaden, je 30 %
## Hochwirbeln/Rollen), Tritt = Schneise nach vorn (45 Schaden, jeder
## Ueberlebende fliegt weit) —, beide mit Ausholzeit, 1 Gebaeudestufe je
## Angriff, 1,8 s Takt, keine Kampfgruppen, 180 s Lebenszeit (+6 s je Kill),
## Stufen 0-6 (alle 6 Kills; s. den Abschnitt "Stufen" unten),
## immun gegen Bekehrung/Hypnose/Panik/Wurf/Rollen, brennt nur mit 5 Schaden/s.

const GameStateScript: GDScript = preload("res://scripts/core/game_state.gd")
const BRAVE_SCENE: PackedScene = preload("res://scenes/units/brave.tscn")
const WARRIOR_SCENE: PackedScene = preload("res://scenes/units/warrior.tscn")
const PREACHER_SCENE: PackedScene = preload("res://scenes/units/preacher.tscn")
const GOLEM_SCENE: PackedScene = preload("res://scenes/units/golem.tscn")
const HUT_SCENE: PackedScene = preload("res://scenes/buildings/hut.tscn")
const AIRSHIP_SCENE: PackedScene = preload("res://scenes/units/airship.tscn")

const TICK: float = 0.1


func _flat_terrain(h: float = 5.0) -> TerrainData:
	var td: TerrainData = TerrainData.new()
	for i in range(td.heights.size()):
		td.heights[i] = h
	return td


func _make_world(height: float = 5.0) -> Dictionary:
	var td: TerrainData = _flat_terrain(height)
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
	var tc: TribeCommands = TribeCommands.new()
	tc.setup(nav, bm, um, tm)
	var ctx: SpellContext = SpellContext.new()
	ctx.terrain_data = td
	ctx.nav_grid = nav
	ctx.unit_manager = um
	ctx.building_manager = bm
	ctx.tree_manager = tm
	ctx.wood_pile_manager = wpm
	tc.spell_context = ctx
	t0.set_spells(Spell.create_default_set())
	t1.set_spells(Spell.create_default_set())
	return {"td": td, "nav": nav, "t0": t0, "t1": t1, "um": um, "bm": bm,
		"tm": tm, "wpm": wpm, "commands": tc, "ctx": ctx}


func _free_world(w: Dictionary) -> void:
	w.commands.free()
	w.tm.free()
	w.wpm.free()
	w.bm.free()
	w.um.free()


func _tick_world(w: Dictionary) -> void:
	w.bm.tick(TICK)
	for u in w.um.units.duplicate():
		if is_instance_valid(u):
			u.tick(TICK)
	w.um.tick(TICK)


func _spawn(w: Dictionary, scene: PackedScene, tribe_id: int, at: Vector3) -> Unit:
	return w.um.spawn_unit(scene, tribe_id, at)


func _golem(w: Dictionary, tribe_id: int, at: Vector3) -> Golem:
	return _spawn(w, GOLEM_SCENE, tribe_id, at) as Golem


func _golems(w: Dictionary, tribe_id: int) -> Array:
	var out: Array = []
	for u in w.um.units:
		if is_instance_valid(u) and u is Golem and u.tribe_id == tribe_id \
				and u.state != Unit.State.DEAD:
			out.append(u)
	return out


# --- Beschwoerung -------------------------------------------------------------------

func test_summon_spawns_a_golem_and_spends_a_charge() -> void:
	var w: Dictionary = _make_world()
	var spell: Spell = w.t0.get_spell(&"golem")
	check(spell != null and spell is GolemSpell, "the default set carries the golem spell")
	check(spell.max_charges == 1 and is_equal_approx(spell.charge_cost, 800.0)
		and is_equal_approx(spell.cast_range, 10.0),
		"1 Ladung (2026-12-20, vorher 2), 800 Mana (2026-11-18, vorher 900), 10 m")
	spell.charges = 1
	var pop: int = w.t0.population()
	var rate: float = w.t0.mana_rate()
	check(spell.cast(w.t0, Vector3(50, 5, 50), w.ctx), "the cast succeeds")
	check(spell.charges == 0, "the one charge spent")
	var golems: Array = _golems(w, 0)
	check(golems.size() == 1, "exactly one golem appeared")
	if golems.size() == 1:
		var g: Golem = golems[0]
		check(g.tribe_id == 0 and g in w.t0.units, "it belongs to the caster")
		check(Vector2(g.position.x - 50.0, g.position.z - 50.0).length() < 1.5,
			"it stands at (or right next to) the target point")
		check(g.health == 800 and is_equal_approx(g.speed, 3.5), "800 LP, 3,5 m/s")
	check(w.t0.population() == pop, "a golem is not population")
	check(is_equal_approx(w.t0.mana_rate(), rate), "and produces no mana")
	_free_world(w)


func test_summon_fails_without_ground_and_keeps_the_charge() -> void:
	var w: Dictionary = _make_world(0.0)   # everything under water: nowhere to stand
	var spell: Spell = w.t0.get_spell(&"golem")
	spell.charges = 1
	check(not spell.cast(w.t0, Vector3(50, 0, 50), w.ctx), "no walkable cell -> no golem")
	check(spell.charges == 1, "the charge is kept")
	check(_golems(w, 0).is_empty(), "nothing was spawned")
	_free_world(w)


func test_lone_golem_does_not_keep_a_tribe_alive() -> void:
	var w: Dictionary = _make_world()
	_golem(w, 1, Vector3(50, 5, 50))
	check(GameStateScript.is_tribe_defeated(w.t1),
		"a tribe with nothing but a golem is out (it is no follower)")
	_free_world(w)


# --- Kampf ohne Gruppen -------------------------------------------------------------

func test_golem_engages_without_a_melee_seat() -> void:
	var w: Dictionary = _make_world()
	var g: Golem = _golem(w, 0, Vector3(50, 5, 50))
	var foes: Array[Unit] = []
	for i in range(4):
		var f: Unit = _spawn(w, WARRIOR_SCENE, 1, Vector3(55.0 + float(i) * 0.6, 5, 50.0 + float(i) * 0.6))
		f.max_health = 100000
		f.health = 100000
		foes.append(f)
	var ticks: int = 0
	while g.state != Unit.State.ATTACK and ticks < 100:
		_tick_world(w)
		ticks += 1
	check(g.state == Unit.State.ATTACK and g.attack_target != null,
		"the golem picks a fight on its own (%d ticks)" % ticks)
	for i in range(40):
		_tick_world(w)
	var seated: bool = g.combat_group != null and g.combat_group.attacker_index(g) >= 0
	check(not seated, "it never takes a seat in a melee group (no 3-attacker ring)")
	check(g.combat_group == null or g.combat_group.defender == g,
		"any group it is in is the one the enemies formed ON it")
	check(g.state != Unit.State.DEAD and g.health > 0, "four warriors do not kill it quickly")
	_free_world(w)


## HANDSCHLAG: Kreis mit 2,6 m Radius um den Aufschlagpunkt 1,2 m vor dem Golem —
## Schaden RUNDHERUM, also auch neben und hinter ihm.
## Golem bei (50, 50), Blick +Z: Aufschlagpunkt (50, 51,2).
func test_slam_hits_a_circle_around_the_golem_and_spares_friends() -> void:
	var w: Dictionary = _make_world()
	var g: Golem = _golem(w, 0, Vector3(50, 5, 50))
	g.facing = Vector3(0, 0, 1)
	var in_front: Unit = _spawn(w, BRAVE_SCENE, 1, Vector3(50.0, 5, 52.5))    # 1,3 m vom Aufschlag
	var beside: Unit = _spawn(w, BRAVE_SCENE, 1, Vector3(51.8, 5, 50.0))      # daneben, 2,16 m
	var behind: Unit = _spawn(w, BRAVE_SCENE, 1, Vector3(50.0, 5, 48.7))      # dahinter, 2,5 m
	var diagonal: Unit = _spawn(w, BRAVE_SCENE, 1, Vector3(51.8, 5, 52.6))    # schraeg vorn, 2,28 m
	var out_front: Unit = _spawn(w, BRAVE_SCENE, 1, Vector3(50.0, 5, 53.9))   # 2,7 m > 2,6
	var out_back: Unit = _spawn(w, BRAVE_SCENE, 1, Vector3(50.0, 5, 48.5))    # 2,7 m dahinter
	var out_side: Unit = _spawn(w, BRAVE_SCENE, 1, Vector3(52.7, 5, 51.2))    # 2,7 m daneben
	var friend: Unit = _spawn(w, BRAVE_SCENE, 0, Vector3(50.0, 5, 52.0))
	for u in [in_front, beside, behind, diagonal, out_front, out_back, out_side, friend]:
		u.max_health = 1000
		u.health = 1000
	g._smash()
	var hit: int = 1000 - int(Golem.stand_attack(Golem.ATTACK_SLAM)["damage"])
	check(in_front.health == hit, "in front of the golem takes GOLEM_SLAM_DAMAGE")
	check(beside.health == hit, "beside the golem counts (damage all AROUND)")
	check(behind.health == hit, "behind the golem counts too")
	check(diagonal.health == hit, "2,28 m from the impact point is inside the circle")
	check(out_front.health == 1000, "2,7 m ahead of the impact point is outside")
	check(out_back.health == 1000, "2,7 m behind the impact point is outside")
	check(out_side.health == 1000, "2,7 m aside is outside")
	check(friend.health == 1000, "own units in the area are never hit")
	check(Golem.in_slam_area(1.2, 2.6) and Golem.in_slam_area(3.8, 0.0)
		and not Golem.in_slam_area(3.81, 0.0) and not Golem.in_slam_area(1.2, 2.61),
		"the slam predicate has the documented edges")
	_free_world(w)


## TRITT: Schneise 1,8 m breit, vom Golem 4,25 m nach vorn UND — das Bein holt
## aus — 70 % davon (2,98 m) nach hinten. Mehr Schaden als der Handschlag,
## weniger Flaeche, und JEDER Ueberlebende fliegt: vorn in Trittrichtung, hinten
## nach hinten weg.
func test_kick_hits_a_lane_ahead_and_behind_and_throws_everyone() -> void:
	var w: Dictionary = _make_world()
	var g: Golem = _golem(w, 0, Vector3(50, 5, 50))
	g.facing = Vector3(0, 0, 1)
	g.knock_height_override = 53.0   # the throw chance by size: 100 % from 53 m (here only the throw is under test)
	# The right leg kicks (2026-11-18: each leg has its own lane, kick_leg_offset beside her
	# middle — right is -x when she faces +z). Sideways distances count from that lane's middle.
	g.kick_side = 1.0
	var lx: float = 50.0 - g.kick_leg_offset()
	var near: Unit = _spawn(w, BRAVE_SCENE, 1, Vector3(lx, 5, 51.0))        # along 1,0
	var far: Unit = _spawn(w, BRAVE_SCENE, 1, Vector3(lx, 5, 54.2))         # along 4,2
	var edge: Unit = _spawn(w, BRAVE_SCENE, 1, Vector3(lx - 0.8, 5, 53.0))  # side 0,8
	var out_side: Unit = _spawn(w, BRAVE_SCENE, 1, Vector3(lx - 1.0, 5, 53.0))   # side 1,0 > 0,9
	var out_far: Unit = _spawn(w, BRAVE_SCENE, 1, Vector3(lx, 5, 54.5))     # along 4,5 > 4,25
	var out_back: Unit = _spawn(w, BRAVE_SCENE, 1, Vector3(lx, 5, 46.8))    # along -3,2 < -2,98
	var friend: Unit = _spawn(w, BRAVE_SCENE, 0, Vector3(lx, 5, 52.0))
	for u in [near, far, edge, out_side, out_far, out_back, friend]:
		u.max_health = 1000
		u.health = 1000
	g._kick()
	var hit: int = 1000 - int(Golem.stand_attack(Golem.ATTACK_KICK)["damage"])
	check(near.health == hit and far.health == hit, "the whole lane ahead takes GOLEM_KICK_DAMAGE")
	check(edge.health == hit, "0,8 m aside is inside the 1,8-m-wide lane")
	# (The kick strikes three targets at level 0: the one behind her gets a kick of
	# its own — the three in front are in the air by then.)
	var behind: Unit = _spawn(w, BRAVE_SCENE, 1, Vector3(lx, 5, 47.5))      # along -2,5: the backswing
	behind.max_health = 1000
	behind.health = 1000
	var all_thrown: bool = true
	var all_forward: bool = true
	for u in [near, far, edge]:
		all_thrown = all_thrown and u.state == Unit.State.THROWN
		all_forward = all_forward and u._throw_velocity.z > 0.0 \
			and absf(u._throw_velocity.x) < 0.01
	g._kick()
	check(behind.health == hit, "2,5 m BEHIND her the backswing hits too")
	check(out_side.health == 1000, "1,0 m aside is outside the lane")
	check(out_far.health == 1000, "4,5 m ahead is beyond the lane (4,25 m)")
	check(out_back.health == 1000, "3,2 m behind is beyond the backswing (2,98 m)")
	check(friend.health == 1000, "own units in the lane are never hit")
	check(all_thrown, "at 100 percent EVERY survivor of the kick is thrown (lots of knockback)")
	check(all_forward, "in front they fly along the kick, not sideways")
	check(behind.state == Unit.State.THROWN and behind._throw_velocity.z < 0.0,
		"the one behind her flies off backward")
	var len: float = Balance.GOLEM_KICK_LENGTH
	var back: float = len * Balance.GOLEM_KICK_BACK_SHARE
	check(is_equal_approx(len, 4.25) and is_equal_approx(Balance.GOLEM_KICK_BACK_SHARE, 0.7),
		"15 percent less in front (4,25 m), 70 percent of that behind")
	check(Golem.in_kick_lane(len, 0.9) and Golem.in_kick_lane(-back, 0.0)
		and not Golem.in_kick_lane(len + 0.01, 0.0) and not Golem.in_kick_lane(2.0, 0.91)
		and not Golem.in_kick_lane(-back - 0.01, 0.0),
		"the lane predicate has the documented edges")
	# User spec: more damage and knockback, but less area than the slam.
	check(int(Golem.stand_attack(Golem.ATTACK_KICK)["damage"]) > int(Golem.stand_attack(Golem.ATTACK_SLAM)["damage"]), "the kick hurts more than the slam")
	check(Balance.GOLEM_KICK_PUSH > Balance.GOLEM_LIFT_PUSH * 2.0, "and throws much further")
	var lane_area: float = float(Golem.stand_attack(Golem.ATTACK_KICK)["area"]) * (len + back)
	var slam_area: float = PI * Golem.SLAM_RADIUS * Golem.SLAM_RADIUS
	check(lane_area < slam_area, "but still covers less area than the slam (%.1f vs %.1f m2)"
		% [lane_area, slam_area])
	_free_world(w)


## Nutzervorgaben 2026-11-15: die STATUR einer Figur so gross wie der Wachturm
## (Schaft 4,2 m, Plattform bis 4,75 m, Zinnen bis 5,25 m) — aber 10 % NIEDRIGER,
## bei gleicher Breite und Tiefe (sie wirkte zu schlank). Das 4-m-Modell wird
## entsprechend ungleich skaliert.
func test_golem_has_the_build_of_the_watchtower_but_is_a_tenth_shorter() -> void:
	check_near(Balance.GOLEM_BUILD_HEIGHT, 5.25, "the build is that of a watchtower-high figure")
	check_near(Balance.GOLEM_HEIGHT, Balance.GOLEM_BUILD_HEIGHT * 0.9,
		"the height is 10 percent less")
	check_near(Golem.MODEL_SCALE * Golem.MODEL_HEIGHT, Balance.GOLEM_BUILD_HEIGHT,
		"width and depth of the 4-m model scale with the build")
	check_near(Golem.MODEL_SCALE_Y * Golem.MODEL_HEIGHT, Balance.GOLEM_HEIGHT,
		"its height scales with the real height")
	var g: Golem = GOLEM_SCENE.instantiate() as Golem
	# Nutzervorgabe 2026-12-06 (verfeinertes Modell): der Golem selbst wird nicht mehr gestaucht —
	# gleichmaessig mit der Hoehe skaliert. Die Flaechen behalten ihre Groesse (body_width_scale).
	check(g.model_scale().is_equal_approx(Vector3.ONE * Golem.MODEL_SCALE_Y),
		"the golem's own model is scaled evenly since 2026-12-06 (no squash)")
	check_near(g.body_width_scale(), g.model_scale().x, "the balance counts the model's body width (body_scale 1 since 2026-12-07; before the squashed build's)")
	check_near(Balance.GOLEM_BODY_ANCHOR_WIDTH, 8.704786 * Balance.GOLEM_HEIGHT / Balance.GOLEM_BUILD_HEIGHT,
		"her anchor width shrank with it (her values unchanged)", 0.000001)
	check_near(g.body_footprint_scale(), Balance.GOLEM_FINE_BODY_SCALE,
		"her footprint (target circle, sit areas) is 5 % smaller than the squashed build's (2026-12-06)")
	check_near(g.walk_clip_speed(), 2.658 * g.model_scale().z, "the walk stride follows the model")
	check_near(g.pick_size_m().y, Balance.GOLEM_HEIGHT, "and is clickable over its whole height")
	check(g.pick_size_m().x < 3.0, "its body is slim (the old golem was 4 m wide)")
	# The body box is 75 percent of the earlier 2,3 x 1,8 m (user 2026-11-15) — and
	# with it the trample radius and the ground the giant levels.
	check_near(Balance.GOLEM_BODY_HALF_WIDTH, 1.15 * 0.75 * 0.9,
		"body box: 75 percent of the old width, then another 10 percent less")
	check_near(Balance.GOLEM_BODY_HALF_DEPTH, 0.9 * 0.75 * 0.9, "and the same for the depth")
	check_near(g.trample_radius(), Balance.GOLEM_BODY_HALF_WIDTH, "the trample radius is the body box")
	# Since 2026-11-16 he levels only where others can strike him: his target
	# radius, half the radius of the selection ring (user spec).
	check_near(g.target_radius(), g.selection_ring_radius() * 0.5 * Balance.GOLEM_FINE_BODY_SCALE,
		"the target radius is half the selection ring's radius (times her footprint 0,95 since 2026-12-06)")
	check_near(g.flatten_radius(), g.target_radius(), "and so is the ground he levels")
	g.free()


## Feind mit `hp` Leben an (x, z).
func _foe(w: Dictionary, x: float, z: float, hp: int) -> Unit:
	var u: Unit = _spawn(w, BRAVE_SCENE, 1, Vector3(x, 5, z))
	u.max_health = maxi(hp, u.max_health)
	u.health = hp
	return u


## Angriffswahl nach SCHADEN (Nutzervorgabe 2026-11-16): es gewinnt der Angriff
## mit dem meisten erwarteten Schaden je Sekunde — was er jetzt treffen wuerde,
## ohne Ueberschaden, geteilt durch seine Abklingzeit (plus ein Drittel des
## Haltungswechsels, wenn er dafuer die Haltung wechseln muesste).
func test_attack_choice_follows_the_expected_damage_per_second() -> void:
	var w: Dictionary = _make_world()
	var g: Golem = _golem(w, 0, Vector3(50, 5, 50))
	g.facing = Vector3(0, 0, 1)
	check(g._choose_attack() == Golem.ATTACK_KICK, "nobody around: the default is the kick")
	# The clock of each attack, standing and crouched (level 0).
	var third: float = Balance.GOLEM_STANCE_SWITCH_TIME / float(Balance.GOLEM_STANCE_PLAN_ATTACKS)
	check_near(g.attack_time(Golem.ATTACK_KICK), 1.8, "standing: the kick costs its 1,8 s")
	check_near(g.attack_time(Golem.ATTACK_SLAM), 1.25 + third,
		"standing: the slam costs 1,25 s plus a third of the bending (%.2f)" % g.attack_time(Golem.ATTACK_SLAM))
	check_near(g.attack_time(Golem.ATTACK_DRUM), 1.8 + third, "and the drum 1,8 s plus that third")
	# One healthy enemy in front: all three would hit it — the kick does most per second.
	var one: Unit = _foe(w, 50.0, 51.5, 1000)
	check_near(g.attack_value(Golem.ATTACK_KICK), 45.0 / 1.8, "one target: kick 25,0 damage per second")
	check_near(g.attack_value(Golem.ATTACK_SLAM), 25.0 / (1.25 + third), "slam 17,9")
	check_near(g.attack_value(Golem.ATTACK_DRUM), 42.0 / (1.8 + third), "drum 21,5")
	check(g._choose_attack() == Golem.ATTACK_KICK, "one target, standing: she kicks")
	# A second healthy enemy beside the lane, inside the circle: two hits beat one.
	var two: Unit = _foe(w, 51.6, 51.2, 1000)
	check(g._victims(Golem.ATTACK_KICK).size() == 1 and g._victims(Golem.ATTACK_SLAM).size() == 2,
		"one enemy in the lane, two in the circle")
	check(g._choose_attack() == Golem.ATTACK_DRUM,
		"two healthy targets in the circle against one in the lane: worth bending down, and drumming")
	# The same two, almost dead: no overkill counts — the quick slam does most.
	one.health = 20
	two.health = 20
	check_near(g.attack_worth(Golem.ATTACK_DRUM), 40.0, "two targets with 20 HP are worth 40, not 80")
	check(g._choose_attack() == Golem.ATTACK_SLAM, "weak targets: the quick slam instead of the drum")
	# The turning point between slam and drum, crouched (no switch in either):
	# 25/1,25 = 20,0 against min(42, hp)/1,8 — equal at 36 HP.
	g.stance = Golem.STANCE_CROUCH
	one.health = 30
	two.health = 30
	check(g._choose_attack() == Golem.ATTACK_SLAM, "30 HP left: slam (20,0 against 16,7 per target)")
	one.health = 40
	two.health = 40
	check(g._choose_attack() == Golem.ATTACK_DRUM, "40 HP left: drum (22,2 against 20,0)")
	# Crouched with ONE healthy target: the drum (23,3) now just beats the kick
	# (23,1 incl. a third of getting up) — she stays down.
	two.position = Vector3(90, 5, 90)
	two._sync_soa_pos()
	one.health = 1000
	check_near(g.attack_value(Golem.ATTACK_KICK), 45.0 / (1.8 + third), "crouched, one target: kick 23,1")
	check_near(g.attack_value(Golem.ATTACK_DRUM), 42.0 / 1.8, "drum 23,3")
	check(g._choose_attack() == Golem.ATTACK_DRUM, "crouched, a single healthy target: she stays down and drums")
	# Standing with the same single target the kick wins (25,0 against 21,5): the
	# stance she is in has the edge.
	g.stance = Golem.STANCE_STAND
	check(g._choose_attack() == Golem.ATTACK_KICK, "standing, the same target: the kick")
	_free_world(w)


## Ausholzeit: der Angriff wird angesetzt (Animation laeuft), der Schaden faellt
## erst beim Aufschlag. Waehrenddessen bleibt sie stehen.
func test_attack_lands_after_its_wind_up() -> void:
	var w: Dictionary = _make_world()
	var g: Golem = _golem(w, 0, Vector3(50, 5, 50))
	var foe: Unit = _spawn(w, WARRIOR_SCENE, 1, Vector3(50, 5, 52))
	foe.max_health = 100000
	foe.health = 100000
	g.order_attack(foe)
	var ticks: int = 0
	while g._pending_attack == &"" and ticks < 60:
		_tick_world(w)
		ticks += 1
	check(g._pending_attack == Golem.ATTACK_KICK, "a single target is kicked (%d ticks)" % ticks)
	check(g.attack_anim == Golem.ATTACK_KICK, "the attack names its animation")
	check(foe.health == 100000, "winding up does no damage yet")
	var at: Vector3 = g.position
	# Kick wind-up at level 0 (since 2026-11-19 the clip fills the cooldown): 0,5 / 1,2 of 1,8 s = 0,75 s;
	# the tick that set it already counted 0,1 s of it.
	for i in range(6):
		_tick_world(w)
	check(foe.health == 100000, "0,7 s in: still winding up")
	check(g.position.is_equal_approx(at), "she stands still while winding up")
	for i in range(1):
		_tick_world(w)
	check(foe.health == 100000 - int(Golem.stand_attack(Golem.ATTACK_KICK)["damage"]), "the kick lands after its wind-up (0,75 s)")
	check(g._pending_attack == &"", "and the wind-up is over")
	check(is_equal_approx(Golem.attack_windup(Golem.ATTACK_SLAM), Golem.attack_windup(Golem.ATTACK_SLAM))
		and Golem.attack_windup(Golem.ATTACK_SLAM) < Balance.GOLEM_STRIKE_COOLDOWN
		and Golem.attack_windup(Golem.ATTACK_KICK) < Balance.GOLEM_STRIKE_COOLDOWN,
		"both wind-ups fit inside the attack cooldown")
	_free_world(w)


## Zielwahl (Nutzerfeedback): wer in Reichweite steht, wird geschlagen — dem
## weggeschleuderten Ziel wird erst nachgelaufen, wenn niemand mehr nah ist.
func test_golem_turns_on_the_nearest_enemy_in_reach_before_chasing() -> void:
	var w: Dictionary = _make_world()
	var g: Golem = _golem(w, 0, Vector3(50, 5, 50))
	var far: Unit = _spawn(w, WARRIOR_SCENE, 1, Vector3(57, 5, 50))    # 7 m: out of reach
	var near: Unit = _spawn(w, WARRIOR_SCENE, 1, Vector3(52, 5, 50))   # 2 m: in reach
	for u in [far, near]:
		u.max_health = 100000
		u.health = 100000
	g._begin_attack(far)   # picked by herself (an ORDERED target is kept, see test_an_ordered_target_is_kept_while_others_fight_around_her)
	check(g.attack_target == far, "locked onto the far one")
	_tick_world(w)
	check(g.attack_target == near, "...but turns on the enemy already in reach")
	# Nobody in reach any more: now it chases.
	near.take_damage(1000000)
	_tick_world(w)
	for i in range(20):
		_tick_world(w)
	check(g.attack_target == far, "with nobody near it goes for the far one")
	# Measured on the golem, not on the distance: the warrior runs at her as well.
	# (Until 2026-11-16 she kicked it away and had to follow it further; a golem
	# under 8 m throws nobody now.)
	check(g.position.x > 51.0, "and walks toward it (x %.1f)" % g.position.x)
	check(far.health < 100000, "and strikes it")
	_free_world(w)


func _flat_dist(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()


func test_smash_throws_or_rolls_a_quarter_each_away_from_the_golem() -> void:
	var w: Dictionary = _make_world()
	var g: Golem = _golem(w, 0, Vector3(50, 5, 50))
	g.facing = Vector3(0, 0, 1)
	g.knock_height_override = 28.0   # 24 percent whirled up, 24 percent rolled (size rule 2026-11-16)
	var lifted: int = 0
	var rolled: int = 0
	var untouched: int = 0
	var trials: int = 200
	# ONE aggregated assertion for the direction (not one per lifted victim): the
	# number of lifts is random, and a check() inside the loop would make the
	# suite's assertion count drift from run to run.
	var all_away: bool = true
	for i in range(trials):
		var v: Unit = _spawn(w, BRAVE_SCENE, 1, Vector3(50.0, 5, 51.5))
		v.max_health = 1000
		v.health = 1000
		g._smash()
		if v.state == Unit.State.THROWN:
			lifted += 1
			all_away = all_away and v._throw_velocity.z > 0.0
		elif v.state == Unit.State.ROLL:
			rolled += 1
		else:
			untouched += 1
		v.take_damage(100000)   # clear the field for the next trial
		w.um.tick(TICK)
	check(all_away, "every lifted victim flies AWAY from the golem (+Z)")
	check(lifted > trials * 0.14 and lifted < trials * 0.34,
		"about 24 percent are whirled up (%d of %d)" % [lifted, trials])
	check(rolled > trials * 0.14 and rolled < trials * 0.34,
		"about 24 percent are sent rolling (%d of %d)" % [rolled, trials])
	check(untouched > trials * 0.40, "the rest just take the hit (%d of %d)" % [untouched, trials])
	_free_world(w)


func test_smash_takes_a_stage_off_enemy_buildings_only() -> void:
	var w: Dictionary = _make_world()
	# Enemy hut right in front of a tribe-0 golem facing +Z.
	var hut: Building = w.bm.place(HUT_SCENE, w.t1, Vector2i(48, 52), 0, true)
	check(hut != null, "the enemy hut stands")
	var g: Golem = _golem(w, 0, Vector3(50, 5, 50))
	g.facing = Vector3(0, 0, 1)
	var before: int = hut.health
	var struck: Dictionary = g._smash()
	check(struck.has(hut), "the hut lies in the slam's circle")
	check(hut.health == before - Golem.building_damage_for(g.attack_damage(Golem.ATTACK_SLAM)),
		"one strike = half the slam's damage in hit points (2026-11-18; %d)" % (before - hut.health))
	# The owner's own golem never damages the owner's hut.
	var own: Golem = _golem(w, 1, Vector3(50, 5, 46))
	own.facing = Vector3(0, 0, 1)
	var mid: int = hut.health
	own._smash()
	check(hut.health == mid, "an own building is never struck")
	_free_world(w)


## Ein Gebaeude nimmt seit 2026-11-18 Lebenspunkte: die Haelfte dessen, was der Angriff einer Einheit
## naehme. Gegen ein einzelnes Gebaeude gewinnt damit der Angriff mit den meisten Lebenspunkten je
## Sekunde — auf Stufe 0 der Tritt (22 alle 1,8 s gegen 12 alle 1,25 s).
func test_building_assault_from_outside_one_stage_per_attack() -> void:
	var w: Dictionary = _make_world()
	var hut: Building = w.bm.place(HUT_SCENE, w.t1, Vector2i(48, 54), 0, true)
	var g: Golem = _golem(w, 0, Vector3(50, 5, 48))
	var before: int = hut.health
	g.order_attack_building(hut)
	check(g.attack_building == hut and g.state == Unit.State.ATTACK, "the order is taken")
	var ticks: int = 0
	while hut.health == before and ticks < 300:
		_tick_world(w)
		ticks += 1
	var kick: int = Golem.building_damage_for(g.attack_damage(Golem.ATTACK_KICK))
	check(hut.health == before - kick, "the golem walks up and kicks: half the kick's damage (%d ticks, %d)" % [ticks, before - hut.health])
	check(hut.destruction_stage() == 0, "no stage yet: that takes 30 percent of its hit points")
	check(g.state != Unit.State.RAID and g.in_world, "it strikes from OUTSIDE (never a raider)")
	check(g.stance == Golem.STANCE_STAND, "standing: the kick takes the most hit points a second")
	var after_first: int = hut.health
	for i in range(11):   # 1,1 s: still reloading
		_tick_world(w)
	check(hut.health == after_first, "no second blow inside the kick's 1,8-s cooldown")
	for i in range(9):   # past 1,8 s
		_tick_world(w)
	check(hut.health == after_first - kick, "the second blow lands after the cooldown")
	_free_world(w)


func test_airborne_targets_are_refused() -> void:
	var w: Dictionary = _make_world()
	var g: Golem = _golem(w, 0, Vector3(50, 5, 50))
	var flyer: Unit = _spawn(w, BRAVE_SCENE, 1, Vector3(52, 5, 50))
	flyer.throw_airborne(Vector3(0, 0, 0) + Vector3.UP * 6.0)
	check(flyer.is_airborne(), "the victim is in the air")
	g._begin_attack(flyer)
	check(g.attack_target == null, "melee cannot reach a flyer — no lock")
	_free_world(w)


# --- Lebenszeit ---------------------------------------------------------------------

func test_lifetime_runs_out_and_kills_extend_it() -> void:
	var w: Dictionary = _make_world()
	var g: Golem = _golem(w, 0, Vector3(50, 5, 50))
	check(is_equal_approx(g.life_left, Balance.GOLEM_LIFETIME), "starts with 180 s")
	g.facing = Vector3(0, 0, 1)
	var weak: Unit = _spawn(w, BRAVE_SCENE, 1, Vector3(50, 5, 52.5))
	weak.health = 10
	g._smash()
	check(weak.state == Unit.State.DEAD, "the strike killed the weak brave")
	check(g.kills == 1, "the kill is credited")
	check(is_equal_approx(g.life_left, Balance.GOLEM_LIFETIME + Balance.GOLEM_LIFE_PER_KILL)
		and is_equal_approx(Balance.GOLEM_LIFE_PER_KILL, 6.0),
		"and buys 6 more seconds")
	g.life_left = 1.0
	for i in range(12):
		g.tick(TICK)
	check(g.state == Unit.State.DEAD, "at zero the golem crumbles")
	check(g.death_sfx_key() == &"golem_death", "with its own death sound")
	_free_world(w)


## Ein Kill hebt die Lebensobergrenze um GOLEM_MAX_HP_PER_KILL (5) und heilt um
## GOLEM_HP_PER_KILL (10) — bis zur Obergrenze (Nutzervorgabe 2026-11-15: die
## Grenze bleibt, sonst heilte er sich passiv unendlich hoch).
func test_kills_raise_the_health_limit_and_heal_up_to_it() -> void:
	var w: Dictionary = _make_world()
	var g: Golem = _golem(w, 0, Vector3(50, 5, 50))
	g.facing = Vector3(0, 0, 1)
	var start_max: int = g.max_health
	check(start_max == Balance.GOLEM_HP, "starts with GOLEM_HP as its limit")
	g.health = start_max - 30
	var weak: Unit = _spawn(w, BRAVE_SCENE, 1, Vector3(50, 5, 52.5))
	weak.health = 5
	g._smash()
	check(weak.state == Unit.State.DEAD, "the strike killed the brave")
	check(g.max_health == start_max + Balance.GOLEM_MAX_HP_PER_KILL
		and Balance.GOLEM_MAX_HP_PER_KILL == 5, "the kill raised the health limit by 5")
	check(g.health == start_max - 30 + Balance.GOLEM_HP_PER_KILL
		and Balance.GOLEM_HP_PER_KILL == 15, "and healed exactly 15 (user spec 2026-11-18, before 10)")

	# Nearly full: the heal stops at the (raised) limit.
	g.health = g.max_health - 2
	var weak2: Unit = _spawn(w, BRAVE_SCENE, 1, Vector3(50, 5, 52.5))
	weak2.health = 5
	g._smash()
	check(weak2.state == Unit.State.DEAD, "the second brave died too")
	check(g.max_health == start_max + 2 * Balance.GOLEM_MAX_HP_PER_KILL,
		"the limit rose again")
	check(g.health == g.max_health, "and the heal is capped at the raised limit")

	# A strike that kills nobody changes neither.
	g.health = g.max_health - 40
	var limit: int = g.max_health
	var tough: Unit = _spawn(w, BRAVE_SCENE, 1, Vector3(50, 5, 52.5))
	tough.max_health = 1000
	tough.health = 1000
	g._smash()
	check(tough.state != Unit.State.DEAD, "the tough one survived")
	check(g.health == limit - 40 and g.max_health == limit,
		"a strike without a kill heals nothing and raises nothing")
	_free_world(w)


# --- Stufen (Nutzervorgabe 2026-11-15) ------------------------------------------------

## Bringt den Golem ueber gutgeschriebene Kills auf die Stufe.
func _level_to(g: Golem, target: int) -> void:
	while g.level < target:
		g._credit_kill()


## Die Stufen brauchen 5, 6, 7, 7, 8, 9 und 45 Kills (Balance.GOLEM_LEVEL_KILLS;
## aufsummiert 5, 11, 18, 25, 33, 42, 62). Jeder Aufstieg bringt 20 s Lebenszeit
## (zusaetzlich zu den 6 s je Kill).
func test_levels_follow_the_kills_up_to_seven() -> void:
	var w: Dictionary = _make_world()
	var g: Golem = _golem(w, 0, Vector3(50, 5, 50))
	check(g.level == 0 and is_equal_approx(g.size_factor(), 1.0), "a fresh golem is level 0")
	check(Balance.GOLEM_LEVEL_KILLS == ([5, 6, 7, 7, 8, 9, 20] as Array[int]),
		"kills per level: 5, 6, 7, 7, 8, 9 and 20 for the giant")
	for i in range(4):
		g._credit_kill()
	check(g.level == 0, "four kills are not a level yet")
	var before: float = g.life_left
	g._credit_kill()
	check(g.level == 1, "the fifth kill makes level 1")
	check_near(g.life_left, before + Balance.GOLEM_LIFE_PER_KILL + Balance.GOLEM_LEVEL_LIFETIME,
		"the level-up adds 20 s on top of the kill's 6 s")
	var sums: Array = [0, 5, 11, 18, 25, 33, 42, 62]
	var sums_ok: bool = true
	for lvl in range(1, 8):
		sums_ok = sums_ok and Golem.kills_for_level(lvl) == sums[lvl] \
			and Golem.level_for_kills(sums[lvl] - 1) == lvl - 1 \
			and Golem.level_for_kills(sums[lvl]) == lvl
	check(sums_ok, "the levels are reached after 5, 11, 18, 25, 33, 42 and 62 kills")
	check(Golem.level_for_kills(1000) == 7, "level 7 is the last one")
	while g.kills < 61:
		g._credit_kill()
	check(g.level == 6, "61 kills: still level 6")
	g._credit_kill()
	check(g.level == 7 and Balance.GOLEM_MAX_LEVEL == 7, "the 62nd kill makes level 7")
	_free_world(w)


## Je Stufe wird der KOERPER 20 % groesser als davor (1,2 hoch Stufe), Reichweite
## und Wirkflaechen aber nur 10 % (1,1 hoch Stufe — Nutzervorgabe: langsamer als
## die Groesse). Der Schaden steigt um 5, das Tempo mit der Wurzel der Groesse.
func test_levels_grow_size_reach_area_damage_and_speed() -> void:
	var w: Dictionary = _make_world()
	var g: Golem = _golem(w, 0, Vector3(50, 5, 50))
	g.facing = Vector3(0, 0, 1)
	check_near(g.reach(), Balance.GOLEM_REACH, "level 0 has the base reach")
	check(g.attack_damage(Golem.ATTACK_SLAM) == int(Golem.stand_attack(Golem.ATTACK_SLAM)["damage"])
		and g.attack_damage(Golem.ATTACK_KICK) == int(Golem.stand_attack(Golem.ATTACK_KICK)["damage"]),
		"level 0 has the base damage")
	check_near(g.speed, Balance.GOLEM_SPEED, "level 0 has the base speed")
	var r2: float = pow(1.0 + Balance.GOLEM_LEVEL_REACH_GROWTH, 2.0)   # 1,21
	# 3,0 m beside the impact point: outside the 2,6-m circle of level 0, inside
	# the 3,15-m circle of level 2.
	var bystander: Unit = _spawn(w, BRAVE_SCENE, 1,
		Vector3(53.0, 5, 50.0 + Balance.GOLEM_SLAM_FORWARD * r2))
	bystander.max_health = 1000
	bystander.health = 1000
	g._smash()
	check(bystander.health == 1000, "at level 0 the slam does not reach 3 m")

	_level_to(g, 2)
	check_near(g.size_factor(), 1.44, "level 2: the body is 1,2 x 1,2 = 44 percent bigger")
	check_near(g.reach_factor(), 1.21, "but reach and areas only 1,1 x 1,1 = 21 percent")
	check_near(g.reach(), Balance.GOLEM_REACH * g.limb_factor(), "the reach follows the limbs, not the areas")
	check(g.limb_factor() > r2 and g.limb_factor() < g.size_factor(),
		"the limbs grow faster than the areas and a little slower than the body (%.2f)" % g.limb_factor())
	check(g.attack_damage(Golem.ATTACK_SLAM) == int(Golem.stand_attack(Golem.ATTACK_SLAM)["damage"]) + 10
		and g.attack_damage(Golem.ATTACK_KICK) == int(Golem.stand_attack(Golem.ATTACK_KICK)["damage"]) + 10
		and g.trample_damage() == maxi(1, int(round(g.height_m() / Balance.GOLEM_TRAMPLE_HEIGHT_PER_DAMAGE))),
		"every level adds 5 damage flat to the attacks; trampling follows the size")
	check_near(g.speed, Balance.GOLEM_SPEED * sqrt(1.44), "the speed grows with the root of the SIZE")
	check(Golem.in_slam_area(1.2 * r2, 2.6 * r2, r2)
		and not Golem.in_slam_area(1.2 * r2, 2.6 * r2 + 0.01, r2)
		and Golem.in_kick_lane(Balance.GOLEM_KICK_LENGTH * r2, 0.9 * r2, r2)
		and not Golem.in_kick_lane(Balance.GOLEM_KICK_LENGTH * r2 + 0.01, 0.0, r2),
		"both strike areas scale with the reach factor")
	g._smash()
	check(bystander.health == 1000 - (int(Golem.stand_attack(Golem.ATTACK_SLAM)["damage"]) + 10),
		"at level 2 the slam reaches 3 m and hits for 35")

	_level_to(g, Balance.GOLEM_FINAL_BONUS_LEVEL)
	var s6: float = pow(1.0 + Balance.GOLEM_LEVEL_GROWTH, 6.0)         # 2,986
	var r6: float = pow(1.0 + Balance.GOLEM_LEVEL_REACH_GROWTH, 6.0)   # 1,772
	check_near(g.size_factor(), s6, "level 6: the body is 1,2 ^ 6 = 2,99 times the starting size")
	check_near(g.pick_size_m().y, Balance.GOLEM_HEIGHT * s6, "and as much taller (15,7 m)")
	check_near(g.reach_factor(), r6, "the strike areas are 1,1 ^ 6 = 1,77 times the base")
	check(r6 < s6 * 0.65, "the areas grow clearly slower than the body")
	check_near(g.reach(), Balance.GOLEM_REACH * Golem.limb_factor_for(s6),
		"the reach follows the limbs (%.1f m at level 6)" % g.reach())
	check_near(g.speed, Balance.GOLEM_SPEED * sqrt(s6), "speed at level 6 (%.2f m/s)" % g.speed)
	var dmg6: int = g.attack_damage(Golem.ATTACK_KICK)

	# Level 7, the giant (user spec 2026-11-17): a level like the others — 20 percent
	# bigger, reach and areas 10 percent, +5 damage, the regeneration +3/s.
	_level_to(g, 7)
	check_near(g.size_factor(), s6 * 1.2, "level 7: the body is 20 percent bigger than at 6 (16,9 m)")
	check_near(g.reach_factor(), r6 * 1.1, "reach and areas are 10 percent bigger than at 6")
	check_near(g.speed, Balance.GOLEM_SPEED * sqrt(s6 * 1.2), "the speed follows the size")
	check(g.attack_damage(Golem.ATTACK_KICK) == dmg6 + 5
		and g.attack_damage(Golem.ATTACK_SLAM) == int(Golem.stand_attack(Golem.ATTACK_SLAM)["damage"]) + 35
		and g.trample_damage() == 6,
		"level 7 adds 5 damage like the others; trampling is 16,9 m / (80/30) = 6")
	g.health = 100
	g._tick_level_regen(1.0)
	check(g.health == 127, "level 7 heals 6 + 21 per second (3 more than level 6)")
	check(g.max_health == Balance.GOLEM_MAX_HP_CAP + Balance.GOLEM_GIANT_MAX_HP and g.max_health == 1040,
		"its health limit is 1000 + 40 (user spec 2026-11-19)")
	_free_world(w)


## Grundheilung 6 LP/s schon auf Stufe 0 (Nutzervorgabe 2026-11-18), dazu ab Stufe 1 3 Leben je Sekunde und
## Stufe — bis zur Lebensobergrenze, nie darueber; die Erholung gewoehnlicher Einheiten gilt nicht.
func test_level_regeneration_heals_three_per_second_and_level() -> void:
	var w: Dictionary = _make_world()
	var g: Golem = _golem(w, 0, Vector3(50, 5, 50))
	g.health = 500
	g._tick_level_regen(1.0)
	check(g.health == 506, "level 0 heals its base 6 per second")
	_level_to(g, 1)
	g.health = 500
	g._tick_level_regen(1.0)
	check(g.health == 509, "level 1 heals 6 + 3 per second")
	_level_to(g, 4)
	g.health = 500
	for i in range(10):
		g._tick_level_regen(TICK)
	check(g.health == 518, "level 4 heals 6 + 12 per second (in 0,1-s ticks)")
	# The ordinary units' rest healing (5/s after 8 s out of combat) does not apply to her.
	var lone: Golem = _golem(w, 0, Vector3(90, 5, 90))
	lone.health = 300
	var before: int = lone.health
	for i in range(int(12.0 / TICK)):
		lone._tick_regen(TICK)
	check(lone.health == before, "no rest healing of ordinary units (12 s out of combat: %d)" % (lone.health - before))
	g.health = g.max_health - 5
	g._tick_level_regen(1.0)
	check(g.health == g.max_health, "the regeneration stops at the health limit")
	g._tick_level_regen(5.0)
	check(g.health == g.max_health, "and never heals past it")
	_free_world(w)


## Ab Stufe 1 ignoriert er die Kollision mit Einheiten: er nimmt an der
## Abstandsregelung nicht mehr teil und schiebt niemanden weg.
func test_from_level_one_the_golem_ignores_unit_collision() -> void:
	var w: Dictionary = _make_world()
	var g: Golem = _golem(w, 0, Vector3(50, 5, 50))
	check(not g.ignores_unit_collision()
		and w.um.soa_flags[g._idx] & UnitManager.FLAG_NO_COLLISION == 0,
		"level 0 still collides")
	_level_to(g, 1)
	check(g.ignores_unit_collision()
		and w.um.soa_flags[g._idx] & UnitManager.FLAG_NO_COLLISION != 0,
		"level 1 switches the collision off (flag mirrored to the manager)")
	# A brave standing right on him is not pushed out from under him.
	var on_him: Unit = _spawn(w, BRAVE_SCENE, 1, Vector3(50.1, 5, 50))
	var at: Vector3 = on_him.position
	for i in range(30):
		w.um.tick(TICK)
	check(_flat_dist(on_him.position, at) < 0.01, "a unit standing on him stays where it is")
	check(_flat_dist(g.position, Vector3(50, 5, 50)) < 0.01, "and he is not pushed either")
	_free_world(w)


## Trampeln (ab Stufe 1): Feinde unter seinem Koerper nehmen Schaden, solange er
## LAEUFT — nie im Stehen, nie eigene Einheiten, dasselbe Opfer hoechstens einmal
## je GOLEM_TRAMPLE_INTERVAL.
func test_trample_hurts_enemies_under_a_walking_golem_only() -> void:
	var w: Dictionary = _make_world()
	var g: Golem = _golem(w, 0, Vector3(50, 5, 50))
	var under: Unit = _spawn(w, BRAVE_SCENE, 1, Vector3(50.5, 5, 50))
	var friend: Unit = _spawn(w, BRAVE_SCENE, 0, Vector3(49.5, 5, 50))
	var beside: Unit = _spawn(w, BRAVE_SCENE, 1, Vector3(53, 5, 50))
	for u in [under, friend, beside]:
		u.max_health = 1000
		u.health = 1000
	var step: Vector3 = Vector3(0.4, 0, 0)   # 0,4 m in 0,1 s = 4 m/s
	# Level 0 never tramples, however fast he walks.
	g._tick_pos = g.position - step
	g._tick_trample(TICK)
	check(under.health == 1000, "a level-0 golem does not trample")
	_level_to(g, 1)
	# Standing still: nothing.
	g._tick_pos = g.position
	g._tick_trample(TICK)
	check(under.health == 1000, "a standing golem tramples nobody")
	# Walking: the enemy under him is hit, friend and bystander are not.
	g._tick_pos = g.position - step
	g._tick_trample(TICK)
	# Trample damage = body height in metres / (80/30), rounded, at least 1 (user spec;
	# 30 at 80 m since 2026-11-23, before 25).
	var hit: int = g.trample_damage()
	check(hit == 2 and is_equal_approx(Balance.GOLEM_TRAMPLE_HEIGHT_PER_DAMAGE, 80.0 / 30.0),
		"at level 1 (5,7 m tall) trampling does 2 damage")
	check(under.health == 1000 - hit, "the enemy under the walking golem takes the trample damage")
	check(friend.health == 1000, "own units are never trampled")
	check(beside.health == 1000, "3 m aside is not under his body")
	# The same victim only once per interval.
	g._tick_pos = g.position - step
	g._tick_trample(TICK)
	check(under.health == 1000 - hit, "no second hit inside the trample interval")
	for i in range(int(Balance.GOLEM_TRAMPLE_INTERVAL / TICK) + 1):
		g._tick_pos = g.position - step
		g._tick_trample(TICK)
	check(under.health == 1000 - 2 * hit, "after the interval he is trampled again")
	# A trampled-down enemy is a kill like any other.
	var kills_before: int = g.kills
	var weak: Unit = _spawn(w, BRAVE_SCENE, 1, Vector3(50, 5, 50.5))
	weak.health = 1
	g._tick_pos = g.position - step
	g._tick_trample(TICK)
	check(weak.state == Unit.State.DEAD and g.kills == kills_before + 1,
		"trampling an enemy to death counts as a kill")
	_free_world(w)


## Bemanntes Luftschiff des Stammes `tribe_id` ueber `pos` (ein Brave an Bord,
## sonst waere es neutral und fuer niemanden ein Ziel).
func _crewed_airship(w: Dictionary, tribe_id: int, pos: Vector3) -> Airship:
	var ship: Airship = _spawn(w, AIRSHIP_SCENE, tribe_id, pos) as Airship
	for i in range(80):   # climbs to its cruise height
		_tick_world(w)
	var pilot: Unit = _spawn(w, BRAVE_SCENE, tribe_id,
		Vector3(ship.position.x + 1.0, 0.0, ship.position.z))
	pilot.order_crew(ship)
	var ticks: int = 0
	while not pilot.siege_boarded and ticks < 600:
		_tick_world(w)
		ticks += 1
	return ship


## Stufe 5: der Golem schlaegt auch nach Luftschiffen — in seiner normalen
## Reichweite (flach gemessen), mit einem eigenen Schlag nach oben. Zwei Treffer
## zerstoeren das Schiff, wie beim Katapult (AIRSHIP_HULL_HITS).
func test_max_level_golem_swats_airships_out_of_the_sky() -> void:
	var w: Dictionary = _make_world()
	var ship: Airship = _crewed_airship(w, 1, Vector3(50, 5, 50))
	check(ship.auto_attackable() and ship.flies and ship.position.y > 8.0,
		"a crewed enemy airship is up (%.1f m)" % ship.position.y)
	var g: Golem = _golem(w, 0, Vector3(ship.position.x + 3.0, 5, ship.position.z))
	_level_to(g, Balance.GOLEM_FINAL_BONUS_LEVEL - 1)
	check(not g.can_strike_air() and g._airship_in_reach() == null,
		"below the maximum level airships are out of his league")
	_level_to(g, Balance.GOLEM_FINAL_BONUS_LEVEL)
	check(g.can_strike_air(), "the maximum level can strike the air")
	check(g._airship_in_reach() == ship, "an enemy airship 3 m away (flat) is in reach")
	# Same reach as on the ground, measured flat.
	g.position = Vector3(ship.position.x + g.reach() + 0.5, 5, ship.position.z)
	g._sync_soa_pos()
	check(g._airship_in_reach() == null, "half a metre beyond reach() it is not")
	g.position = Vector3(ship.position.x + 3.0, 5, ship.position.z)
	g._sync_soa_pos()
	# He winds up on his own, with the upward strike.
	var ticks: int = 0
	while g._pending_attack == &"" and ticks < 40:
		g.tick(TICK)
		ticks += 1
	check(g._pending_attack == Golem.ATTACK_SWAT and g._pending_airship == ship,
		"he winds up the swat at the airship (%d ticks)" % ticks)
	check(ship._hull_hits == 0, "winding up does not hit yet")
	for i in range(int(g.current_windup(Golem.ATTACK_SWAT) / TICK) + 1):
		g.tick(TICK)
	check(ship._hull_hits == 1 and ship.state != Unit.State.DEAD,
		"the first swat is one hull hit (the ship burns but flies)")
	check(Balance.AIRSHIP_HULL_HITS == 2, "an airship has two hull hits, as against the catapult")
	check(g._land_swat(ship) and ship.state == Unit.State.DEAD,
		"the second swat brings it down")
	check(not g._land_swat(ship), "a wreck is not hit again")
	_free_world(w)


## Der Luftschlag trifft nur feindliche, bemannte Schiffe.
## Nutzervorgabe 2026-12-06: der Luftschlag im Stehen holt erst aus, wenn sie zum Luftschiff gedreht ist (wie jeder
## gerichtete Angriff, GOLEM_ATTACK_ALIGN_DEG) - vorher traf sie ein Schiff genau hinter sich sofort.
func test_swat_waits_until_she_has_turned_to_the_airship() -> void:
	var w: Dictionary = _make_world()
	var ship: Airship = _crewed_airship(w, 1, Vector3(50, 5, 50))
	var g: Golem = _golem(w, 0, Vector3(ship.position.x, 5, ship.position.z + 3.0))
	_level_to(g, Balance.GOLEM_FINAL_BONUS_LEVEL)
	g._stretch_queued = false
	g.facing = Vector3(0, 0, 1)   # her back to the ship (it lies at -z)
	g._heading = Vector3(0, 0, 1)   # the body really points there (snap_heading leaves it to the facing)
	check(g._airship_in_reach() == ship, "(the ship is in reach, right behind her)")
	check(not g._swat(ship) and g._pending_attack == &"", "facing away she does not wind up the swat")
	var ticks: int = 0
	var wound_up_turned: bool = false
	while g._pending_attack == &"" and ticks < 60:
		g.tick(TICK)
		ticks += 1
		if g._pending_attack == Golem.ATTACK_SWAT:
			var to: Vector3 = (ship.position - g.position) * Vector3(1, 0, 1)
			wound_up_turned = g.heading().dot(to.normalized()) >= cos(deg_to_rad(Balance.GOLEM_ATTACK_ALIGN_DEG)) - 0.001
	check(g._pending_attack == Golem.ATTACK_SWAT and g._pending_airship == ship,
		"she turns and then winds up the swat (%d ticks)" % ticks)
	check(wound_up_turned, "only once she faces the ship within %.0f degrees" % Balance.GOLEM_ATTACK_ALIGN_DEG)
	var need: float = deg_to_rad(180.0 - Balance.GOLEM_ATTACK_ALIGN_DEG) / g.turn_rate()
	check(float(ticks) * TICK >= need - TICK - 0.001,
		"the turn takes its time: %.1f s (%.1f s at %.0f degrees/s)" % [float(ticks) * TICK, need, rad_to_deg(g.turn_rate())])
	for i in range(int(g.current_windup(Golem.ATTACK_SWAT) / TICK) + 1):
		g.tick(TICK)
	check(ship._hull_hits == 1, "and the swat lands")
	_free_world(w)


func test_swat_spares_own_and_neutral_airships() -> void:
	var w: Dictionary = _make_world()
	var own: Airship = _crewed_airship(w, 0, Vector3(40, 5, 40))
	var g: Golem = _golem(w, 0, Vector3(own.position.x + 2.0, 5, own.position.z))
	_level_to(g, Balance.GOLEM_FINAL_BONUS_LEVEL)
	check(g._airship_in_reach() == null, "an own airship is no target")
	check(not g._land_swat(own) and own._hull_hits == 0, "and a swat aimed at it does nothing")
	var empty: Airship = _spawn(w, AIRSHIP_SCENE, 1, Vector3(60, 5, 60)) as Airship
	g.position = Vector3(empty.position.x + 2.0, 5, empty.position.z)
	g._sync_soa_pos()
	check(empty.is_neutral() and g._airship_in_reach() == null,
		"an uncrewed (neutral) enemy airship is nobody's target")
	_free_world(w)


## Nutzer-Bugmeldung 2026-11-15: der Gigant senkte das Gelaende auf seinem ganzen
## Weg auf das Niveau ab, auf dem er losgelaufen war ("immer auf Uferniveau"),
## weil seine eigene Mulde als tiefste Stelle unter ihm zaehlte und mitwanderte.
## Massgeblich ist das tiefste NATUERLICHE Gelaende in dem Feld, auf dem er steht.
func test_giant_levels_to_the_local_ground_and_does_not_drag_the_low_level_along() -> void:
	var w: Dictionary = _make_world(8.0)
	# A long slope rising along x: 5 m at x = 30, +0,3 m per metre.
	for vz in range(w.td.verts):
		for vx in range(30, 91):
			w.td.set_vertex_height(vx, vz, 5.0 + 0.3 * float(vx - 30))
	w.nav.update_region(Rect2i(0, 0, w.td.size, w.td.size))
	var g: Golem = _golem(w, 0, Vector3(40, w.td.get_height(40.0, 50.0), 50))
	g.terrain_ctx = w.ctx
	_level_to(g, 7)
	var r: float = g.flatten_radius()
	var start_level: float = 5.0 + 0.3 * (40.0 - r - 30.0)   # lowest ground under him at the start
	# He walks 20 m UP the slope in steps, pausing on each.
	for step in range(10):
		var x: float = 42.0 + float(step) * 2.0
		g.position = Vector3(x, w.td.get_height(x, 50.0), 50)
		g._sync_soa_pos()
		for i in range(30):
			_tick_world(w)
	var lowest_here: float = INF
	for vz in range(40, 61):
		for vx in range(40, 81):
			if Vector2(float(vx) - g.position.x, float(vz) - g.position.z).length() <= r:
				lowest_here = minf(lowest_here, w.td.heights[vz * w.td.verts + vx])
	# Each vertex was covered by footprints centred up to one radius behind it, and
	# each of those levelled to ITS lowest natural ground (another radius behind):
	# so the floor can lie as low as the natural ground three radii behind his
	# centre — but never lower, however far he has come.
	var natural_floor: float = 5.0 + 0.3 * (g.position.x - 3.0 * r - 30.0)
	check(lowest_here > start_level + 3.0,
		"20 m up the slope the ground under him is NOT cut down to where he started (%.1f vs %.1f m)"
			% [lowest_here, start_level])
	check(lowest_here >= natural_floor - 0.1,
		"it never lies below the natural ground his own body has covered (%.1f, floor %.1f m)"
			% [lowest_here, natural_floor])
	# The static plan: a pit he dug earlier does not set the level.
	var natural: Dictionary = {}
	var pit: int = 50 * w.td.verts + 20
	natural[pit] = 8.0
	w.td.heights[pit] = 2.0   # lowered by him earlier; the natural ground there is 8,0
	w.td.heights[50 * w.td.verts + 21] = 9.0   # a bump next to it
	var plan: Dictionary = Golem.flatten_plan(w.td, Vector3(20, 8, 50), 3.0, 1.0, 0.25, INF, natural)
	var lowest_target: float = INF
	for t in (plan.targets as PackedFloat32Array):
		lowest_target = minf(lowest_target, t)
	check((plan.indices as PackedInt32Array).size() > 0 and lowest_target >= 7.99,
		"the bump comes down to the NATURAL level (8,0), not to the old pit (2,0)")
	_free_world(w)


## Nach Stufe 7 waechst der Gigant weiter: alle 20 Kills 8 % groesser (aufgezinst),
## Wirkflaechen 1,96 %, das Tempo nur geringfuegig — bis 80 m (Nutzer 2026-11-17).
## Je Schritt +18 Lebensobergrenze; Dauerheilung und Schaden steigen nicht mehr.
func test_giant_keeps_growing_beyond_level_seven_up_to_eighty_metres() -> void:
	var w: Dictionary = _make_world()
	var g: Golem = _golem(w, 0, Vector3(50, 5, 50))
	_level_to(g, 7)
	check(g.growth_steps == 0, "level 7 just reached: no growth step yet")
	var size7: float = g.size_factor()
	var reach7: float = g.reach()
	var trample7: float = g.trample_radius()
	var speed7: float = g.speed
	var dmg7: int = g.attack_damage(Golem.ATTACK_KICK)
	check(Golem.kills_for_growth_step(1) == 21 and Golem.kills_for_growth_step(2) == 22
		and Golem.kills_for_growth_step(6) == 27 and Golem.kills_for_growth_step(21) == 73,
		"each growth step 8 % more kills than the one before, rounded down: 21, 22 ... 27 ... 73 (user spec 2026-11-18)")
	check(Golem.kills_for_level(Balance.GOLEM_MAX_LEVEL) + Golem.kills_for_growth_steps(21) == 912,
		"80 m after 912 kills")
	for i in range(Golem.kills_for_growth_step(1) - 1):
		g._credit_kill()
	check(g.growth_steps == 0 and is_equal_approx(g.size_factor(), size7),
		"20 more kills: nothing yet")
	g._credit_kill()
	check(g.growth_steps == 1 and g.level == 7, "the 21st kill is one growth step (still level 7)")
	check_near(g.size_factor(), size7 * 1.08, "the body is 8 percent bigger")
	check_near(g.reach(), Balance.GOLEM_REACH * Golem.limb_factor_for(size7 * 1.08),
		"the reach grows with the limbs", 0.0005)
	check(g.reach() > reach7 * 1.06 and g.reach() < reach7 * 1.08,
		"between 6 and 8 percent a step (%.3f)" % (g.reach() / reach7))
	check_near(g.reach_factor(), Golem.reach_factor_for(7) * 1.019645, "the strike areas 1,96 percent", 0.0005)
	check_near(g.trample_radius(), trample7 * 1.08, "the body radius grows with the BODY (8 percent)", 0.0005)
	check(g.speed > speed7 and g.speed < speed7 * 1.01, "the speed rises only slightly (%.3f)" % g.speed)
	for i in range(Golem.kills_for_growth_step(2)):
		g._credit_kill()
	check_near(g.size_factor(), size7 * 1.08 * 1.08, "the growth compounds", 0.0005)
	check(g.attack_damage(Golem.ATTACK_KICK) == dmg7, "the damage stays where it was")
	check(g.max_health == Balance.GOLEM_MAX_HP_CAP + Balance.GOLEM_GIANT_MAX_HP + 2 * Balance.GOLEM_GROWTH_MAX_HP
		and Balance.GOLEM_GROWTH_MAX_HP == 40,
		"every growth step lifts the health limit by 40 (two steps: 1120)")
	check_near(g.regen_per_second(), 33.0, "the regeneration grows by 3 per step (6 + 21 + 6 = 33)")
	g.health = 100
	g._tick_level_regen(1.0)
	check(g.health == 133, "one second heals 33")
	# The cap: 80 m, however many kills follow.
	g.kills += 5000
	g._credit_kill()
	check_near(g.pick_size_m().y, Balance.GOLEM_MAX_HEIGHT, "the figure stops at 80 m", 0.01)
	check(g.growth_steps == Golem.max_growth_steps() and Golem.max_growth_steps() == 21,
		"that is 21 growth steps (420 kills beyond level 7)")
	var top_speed: float = g.speed
	g.kills += 5000
	g._credit_kill()
	check(is_equal_approx(g.speed, top_speed) and g.speed < 9.0,
		"areas and speed stop growing with it (%.2f m/s)" % g.speed)
	_free_world(w)


## Der Angriffstakt waechst langsam mit der Koerperhoehe: 1,8 s bei Startgroesse,
## 3 s bei 80 m (Nutzer 2026-11-17; vorher 4 s bei 100 m). Die Animationen werden entsprechend langsamer, dauern aber nie
## laenger als die Abklingzeit ihres Angriffs.
func test_attack_cooldown_and_animations_slow_down_with_the_size() -> void:
	var w: Dictionary = _make_world()
	var g: Golem = _golem(w, 0, Vector3(50, 5, 50))
	check_near(g.strike_cooldown(), Balance.GOLEM_STRIKE_COOLDOWN, "level 0 attacks every 1,8 s")
	# Every clip fills its cooldown (user spec 2026-11-19): no idling, the impact at its share of the clip.
	for kind in [Golem.ATTACK_SLAM, Golem.ATTACK_KICK, Golem.ATTACK_SWAT, Golem.ATTACK_DRUM, Golem.ATTACK_STOMP]:
		check_near(g.attack_duration(kind), g.cooldown_for(kind), "level 0: the %s clip fills its cooldown" % kind)
	check_near(g.current_windup(Golem.ATTACK_KICK), 0.75, "level 0 lands the kick at 0,5 / 1,2 of its 1,8 s")
	_level_to(g, 7)
	check(g.strike_cooldown() > 1.95 and g.strike_cooldown() < 2.05,
		"level 7 (16,9 m): the cooldown has grown only a little (%.2f s)" % g.strike_cooldown())
	var fits: bool = true
	for kind in [Golem.ATTACK_SLAM, Golem.ATTACK_KICK, Golem.ATTACK_SWAT, Golem.ATTACK_DRUM]:
		fits = fits and absf(g.attack_duration(kind) - g.cooldown_for(kind)) < 0.0001 \
			and g.current_windup(kind) < g.cooldown_for(kind)
	check(fits, "at level 7 every attack animation fills its cooldown")
	check_near(Golem.clip_length(Golem.ATTACK_KICK) / g.attack_speed(Golem.ATTACK_KICK),
		g.strike_cooldown(), "the giant's kick fills the whole cooldown — no idling in between")
	_grow_to_the_end(g)
	check_near(g.strike_cooldown(), Balance.GOLEM_STRIKE_COOLDOWN_MAX, "at 80 m: one attack every 3 s")
	check(Balance.GOLEM_STRIKE_COOLDOWN_MAX == 3.0, "the documented 3 s")
	check_near(Golem.clip_length(Golem.ATTACK_KICK) / g.attack_speed(Golem.ATTACK_KICK), 3.0,
		"and the kick animation stretches over those 3 s")
	# In play: after a kick the next attack waits for the grown cooldown.
	g._wind_up(Golem.ATTACK_KICK)
	check_near(g._attack_cooldown, 3.0, "winding up sets the attack cooldown of the current size")
	_free_world(w)


## Drehrate: der Koerper folgt der Blickrichtung — schnell bei Startgroesse,
## bei 100 m nur noch mit 70 % der Feuerrammen-Drehrate. Angegriffen wird erst,
## wenn er zum Ziel gedreht ist; beim Drehen laeuft er langsamer.
func test_body_turns_slower_the_bigger_the_golem_is() -> void:
	var w: Dictionary = _make_world()
	var g: Golem = _golem(w, 0, Vector3(50, 5, 50))
	# User spec 2026-11-19: the 80-m rate with the root of the size (was linear from 8 rad/s).
	check_near(g.turn_rate(), Balance.FIRERAM_TURN_RATE * Balance.GOLEM_TURN_RATE_FULL_SHARE * sqrt(Balance.GOLEM_MAX_HEIGHT / Balance.GOLEM_HEIGHT),
		"a fresh golem turns at the 80-m rate x root(80 m / her height) (%.0f deg/s)" % rad_to_deg(g.turn_rate()))
	check_near(Golem.standing_turn_rate(20.0) * sqrt(20.0), Golem.standing_turn_rate(45.0) * sqrt(45.0), "rate x root of the height stays the same", 0.000001)
	g.facing = Vector3(0, 0, 1)
	g.tick(TICK)
	check(g.heading().dot(Vector3(0, 0, 1)) > 0.999, "the first tick takes the facing as it is")
	g.facing = Vector3(0, 0, -1)
	check(g.heading().dot(Vector3(0, 0, 1)) > 0.999 and not g.is_turned_to_facing(),
		"a new facing does not turn the body at once")
	check(g._heading_frame()[0].dot(Vector3(0, 0, 1)) > 0.999, "attacks still land where the body points")
	check_near(g._slope_speed(0.0), g.speed * Balance.GOLEM_TURN_MIN_SPEED_SHARE,
		"turned away from where he wants to go he only creeps")
	var ticks_small: int = 0
	while not g.is_turned_to_facing() and ticks_small < 200:
		g._slew_heading(TICK)
		ticks_small += 1
	_grow_to_the_end(g)
	check_near(g.turn_rate(), Balance.FIRERAM_TURN_RATE * 0.7,
		"full grown: 70 percent of the fire ram's rate again (10 percent quicker, user spec 2026-11-19; %.2f rad/s)" % g.turn_rate())
	g.facing = Vector3(0, 0, 1)
	var ticks_big: int = 0
	while not g.is_turned_to_facing() and ticks_big < 400:
		g._slew_heading(TICK)
		ticks_big += 1
	# Root of the size since 2026-11-19: 80 m / 4,73 m -> 4,1 times the time (was linear, more than 4 x).
	check(ticks_big > ticks_small * 3,
		"the half turn takes the giant far longer (%d ticks instead of %d)" % [ticks_big, ticks_small])
	check_near(float(ticks_big) * TICK, (PI - deg_to_rad(Balance.GOLEM_ATTACK_ALIGN_DEG)) / g.turn_rate(),
		"exactly the angle divided by the rate", TICK * 1.5)
	g._heading = Vector3(0, 0, 1)
	check_near(g._slope_speed(0.0), g.speed, "aligned again he walks at full speed")
	_free_world(w)
	# In play: an enemy behind the full-grown giant is not struck before he has turned
	# — by the DIRECTED attacks; the stomp needs no aim (test_the_stomp_needs_no_turn).
	var w2: Dictionary = _make_world()
	var g2: Golem = _golem(w2, 0, Vector3(50, 5, 50))
	g2.stomp_enabled = false
	_grow_to_the_end(g2)
	g2.facing = Vector3(0, 0, 1)
	g2.tick(TICK)
	var foe: Unit = _spawn(w2, BRAVE_SCENE, 1, Vector3(50, 5, 44))
	foe.max_health = 100000
	foe.health = 100000
	g2.order_attack(foe)
	var wound_up_at: int = -1
	for i in range(200):
		g2.tick(TICK)
		if g2._pending_attack != &"" and wound_up_at < 0:
			wound_up_at = i
			break
	check(wound_up_at > int(1.0 / TICK),
		"he needs well over a second to turn before he winds up (tick %d)" % wound_up_at)
	# Since 2026-11-19 a kick may come before: once the lane of one leg sweeps over the target
	# while he turns, he kicks it from there and holds his heading (_kick_while_turning).
	check(g2.is_turned_to_facing() or (g2._pending_attack == Golem.ATTACK_KICK and g2._kick_holds_heading),
		"and he is turned to the target when he does, or kicks it with a lane that reaches it (%s)" % g2._pending_attack)
	_free_world(w2)


## Der Sprung braucht kein Anvisieren (Nutzervorgabe 2026-11-16): steht der Feind
## hinter dem Riesen, springt er sofort, statt sich erst umzudrehen — die Wahl
## rechnet die Drehzeit jedem gerichteten Angriff an, dem Sprung nicht.
func test_the_stomp_needs_no_turn() -> void:
	var w: Dictionary = _make_world()
	var g: Golem = _golem(w, 0, Vector3(50, 5, 50))
	_grow_to_the_end(g)
	for i in range(100):   # let the stretch after the growth play out first
		if not g.is_stretching() and not g._stretch_queued:
			break
		g.tick(TICK)
	g.facing = Vector3(0, 0, 1)
	g.snap_heading()
	g.tick(TICK)
	var foe: Unit = _spawn(w, BRAVE_SCENE, 1, Vector3(50, 5, 44))
	foe.max_health = 100000
	foe.health = 100000
	g.order_attack(foe)
	var first: StringName = &""
	var turned: bool = true
	var at: int = -1
	for i in range(200):
		g.tick(TICK)
		if g._pending_attack != &"":
			first = g._pending_attack
			turned = g.is_turned_to_facing()
			at = i
			break
	check(first == Golem.ATTACK_STOMP, "the first attack is the stomp (got %s)" % first)
	check(not turned, "struck while still turned away from the target")
	check(g.turn_time_needed() > 1.0, "a directed attack would have waited over a second")
	check(at >= 0 and at < int(1.0 / TICK), "so he strikes within the first second (tick %d)" % at)
	_free_world(w)


## TROMMELN: drei Schlaege auf den Boden (links, rechts, links) statt eines
## Handschlags, wenn das mehr Schaden je Sekunde bringt. Jeder Schlag 14 (zusammen 42),
## Hochwirbeln/Rollen und Gebaeudestufe nur beim letzten Schlag; Abklingzeit ist
## der normale Angriffstakt.
func test_drum_lands_three_hits_and_is_chosen_for_big_crowds() -> void:
	var w: Dictionary = _make_world()
	var g: Golem = _golem(w, 0, Vector3(50, 5, 50))
	g.facing = Vector3(0, 0, 1)
	check((int(Golem.stand_attack(Golem.ATTACK_DRUM)["damage"]) / Golem.DRUM_HITS.size()) == 14 and g.drum_hit_damage(0) == 14
		and g.drum_hit_damage(1) == 14 and g.drum_hit_damage(2) == 14
		and g.attack_damage(Golem.ATTACK_DRUM) == 42,
		"level 0: every hit does 14, 42 in all")
	check_near(g.cooldown_for(Golem.ATTACK_DRUM), g.strike_cooldown(),
		"the drum's cooldown is the plain attack rhythm (1,8 s), not the crouch's shorter one")
	check_near(g.cooldown_for(Golem.ATTACK_DRUM), 1.8, "1,8 s at the starting size")
	# Per level: +1 for every hit, on top of the flat +5 for the whole attack.
	var lv: Golem = _golem(w, 0, Vector3(20, 5, 20))
	_level_to(lv, 1)
	check(lv.drum_hit_damage(0) == 16 and lv.drum_hit_damage(1) == 16 and lv.drum_hit_damage(2) == 18
		and lv.attack_damage(Golem.ATTACK_DRUM) == 50,
		"level 1: 14 + 1 per hit, and the flat 5 split 1 + 1 + 3 — 16 / 16 / 18 = 50")
	_level_to(lv, 6)
	check(lv.drum_hit_damage(0) == 30 and lv.drum_hit_damage(2) == 30
		and lv.attack_damage(Golem.ATTACK_DRUM) == 90,
		"level 6: 14 + 6 + 10 = 30 per hit, 90 in all (+8 per level)")
	_level_to(lv, 7)
	check(lv.attack_damage(Golem.ATTACK_DRUM) == 98, "level 7 adds 8 like every level (14 + 7 + 35/3 per hit, 98)")
	lv.position = Vector3(20, 5, 90)
	lv._sync_soa_pos()
	check(Golem.clip_length(Golem.ATTACK_DRUM) <= g.cooldown_for(Golem.ATTACK_DRUM),
		"long enough for the whole crouched drum clip (1,7 s)")
	var hut: Building = w.bm.place(HUT_SCENE, w.t1, Vector2i(48, 53), 0, true)
	var crowd: Array = []
	for i in range(4):
		# beside the kick's lane (0,9 m to each side), inside the slam's circle
		var u: Unit = _spawn(w, BRAVE_SCENE, 1,
			Vector3(50.0 + (1.3 + 0.5 * float(i / 2)) * (1.0 if i % 2 == 0 else -1.0), 5, 51.2))
		u.max_health = 100000
		u.health = 100000
		crowd.append(u)
	check(g._victims(Golem.ATTACK_SLAM).size() == 4 and g._victims(Golem.ATTACK_KICK).is_empty(),
		"four healthy enemies in the circle, none in the kick's lane")
	check(g._choose_attack() == Golem.ATTACK_DRUM,
		"healthy targets in the circle: the drum does the most damage per second")
	g._wind_up(g._choose_attack())
	check(g._pending_attack == Golem.ATTACK_DRUM
		and is_equal_approx(g._pending_time, Golem.DRUM_HITS[0] * 1.8 / 1.7)
		and Golem.DRUM_HITS == ([0.35, 0.8, 1.25] as Array[float]),
		"from the crouch the first hit lands 0,37 s after the start (the 1,7-s clip fills 1,8 s)")
	var hit_times: Array = []
	var seen: int = 100000
	var thrown_early: bool = false
	var t: float = 0.0
	for i in range(40):
		g._tick_pending_attack(TICK)
		t += TICK
		var now: int = crowd[0].health
		if now < seen:
			hit_times.append(t)
			if hit_times.size() < 3:
				for u in crowd:
					thrown_early = thrown_early or u.state == Unit.State.THROWN \
						or u.state == Unit.State.ROLL
				check(hut.max_health - hut.health == 7 * hit_times.size(), "hit %d: the building loses half of it, every hit (%d)" % [hit_times.size(), hut.max_health - hut.health])
			seen = now
	check(hit_times.size() == 3, "three hits landed (%d)" % hit_times.size())
	if hit_times.size() == 3:
		var k: float = 1.8 / 1.7   # the clip stretched over the drum's cooldown
		check(absf(hit_times[0] - 0.35 * k) < 0.11 and absf(hit_times[1] - 0.8 * k) < 0.11
			and absf(hit_times[2] - 1.25 * k) < 0.11,
			"at 0,37 / 0,85 / 1,32 s (%.2f / %.2f / %.2f)" % [hit_times[0], hit_times[1], hit_times[2]])
	check(crowd[0].health == 100000 - 42, "each unit took 42 in all")
	check(not thrown_early, "the first two hits only hurt, nobody is thrown yet")
	check(hut.max_health - hut.health == 21, "the building lost 3 x 7 hit points (2026-11-18)")
	check(g._pending_attack == &"", "after the third hit the drum is over")
	_free_world(w)
	# Weak targets: the quick slam (no overkill counted).
	var w2: Dictionary = _make_world()
	var g2: Golem = _golem(w2, 0, Vector3(50, 5, 50))
	g2.facing = Vector3(0, 0, 1)
	for i in range(3):
		_foe(w2, 51.4 + 0.4 * float(i), 51.2, 20)
	check(g2._choose_attack() == Golem.ATTACK_SLAM, "three targets with 20 HP: the plain slam")
	_free_world(w2)


## Eigene Schneise je Bein (Nutzervorgabe 2026-11-18): ab 30 m beruehren sich die Schneisen in der
## Mitte, darunter ueberlappen sie; getreten wird mit dem Bein, das mehr trifft.
func test_each_leg_kicks_into_its_own_lane() -> void:
	var w: Dictionary = _make_world()
	var g: Golem = _golem(w, 0, Vector3(50, 5, 50))
	g.facing = Vector3(0, 0, 1)
	var half: float = Golem.KICK_HALF_WIDTH * g.reach_factor()
	check(g.kick_leg_offset() > 0.0 and g.kick_leg_offset() < half, "level 0: the lanes overlap (offset %.2f, half width %.2f)" % [g.kick_leg_offset(), half])
	# A foe well to her left (+x when she faces +z): the left leg kicks.
	var left_foe: Unit = _foe(w, 50.0 + g.kick_leg_offset() + half * 0.8, 52.0, 1000)
	check(g.attack_worth(Golem.ATTACK_KICK) > 0.0 and g.kick_side < 0.0, "a foe on her left: the left leg")
	left_foe.health = 0
	left_foe.state = Unit.State.DEAD
	var a: Unit = _foe(w, 50.0 - g.kick_leg_offset() - half * 0.8, 52.0, 1000)
	var b: Unit = _foe(w, 50.0 - g.kick_leg_offset() - half * 0.5, 53.0, 1000)
	g.attack_worth(Golem.ATTACK_KICK)
	check(g.kick_side > 0.0, "two on her right: the right leg")
	g._wind_up(Golem.ATTACK_KICK)
	check(g._clip_for(Golem.ATTACK_KICK) == Golem.ATTACK_KICK, "(and the right leg's clip)")
	_free_world(w)
	var big: Golem = GOLEM_SCENE.instantiate() as Golem
	while not big.can_sit():
		big._credit_kill()
	check_near(big.kick_leg_offset(), Golem.KICK_HALF_WIDTH * big.reach_factor(), "31,3 m: the two lanes just touch in the middle")
	# From 30 m on the lane follows the clip (2026-11-22): as far as the toe ahead, as far as the leg swings back.
	# Since 2026-12-06 to the toe of HER model as it is shown (19,95 / 13,61 m before, measured on the old model).
	check_near(big._kick_extent().x, 18.73, "31,3 m: ahead to the toe of the kicking shoe (%.2f m)" % big._kick_extent().x, 0.01)
	check_near(big._kick_extent().y, 12.39, "31,3 m: behind as far as the leg swings back (%.2f m)" % big._kick_extent().y, 0.01)
	# Since 2026-12-06 the golem has its own model (no longer squashed): its toe and leg, scaled like the model.
	var ms: float = big.model_scale().z * big.size_factor()
	check_near(big._kick_extent().x, Balance.GOLEM_FINE_KICK_ANIM_TOE * ms, "the toe measured in her 4-m model, scaled like the model", 0.001)
	check_near(big._kick_extent().y, Balance.GOLEM_FINE_KICK_ANIM_BACK * ms, "the leg measured in her 4-m model, scaled like the model", 0.001)
	big.free()


## Clipwahl: der Tritt wechselt das Bein; der Schlag nach einem Luftschiff
## richtet sich nach dessen Hoehe am Koerper (oben: swat, Brust bis Huefte:
## swipe, darunter: Tritt).
func test_attack_clips_alternate_legs_and_follow_the_airships_height() -> void:
	var w: Dictionary = _make_world()
	var g: Golem = _golem(w, 0, Vector3(50, 5, 50))
	# Each leg has its own lane (2026-11-18): the clip follows the leg; with nothing to choose
	# between them, the legs take turns.
	g.kick_side = 1.0
	check(g._clip_for(Golem.ATTACK_KICK) == Golem.ATTACK_KICK, "right leg: kick")
	g.kick_side = -1.0
	check(g._clip_for(Golem.ATTACK_KICK) == Golem.CLIP_KICK_LEFT, "left leg: kick_l")
	g._wind_up(Golem.ATTACK_KICK)
	var first: float = g.kick_side
	g._pending_attack = &""
	g._wind_up(Golem.ATTACK_KICK)
	check(g.kick_side != first, "the kick alternates between the right and the left leg")
	g._pending_attack = &""
	check(g._clip_for(Golem.ATTACK_SLAM) == Golem.CLIP_SLAM_LOW
		and g._clip_for(Golem.ATTACK_DRUM) == Golem.CLIP_DRUM_LOW,
		"slam and drum play their crouched clips")
	var ship: Airship = _spawn(w, AIRSHIP_SCENE, 1, Vector3(50, 5, 53)) as Airship
	_level_to(g, 6)
	var h: float = g.height_m()
	ship.position.y = g.position.y + h * 0.95
	check(g._clip_for(Golem.ATTACK_SWAT, ship) == Golem.ATTACK_SWAT, "a ship above her head: the upward strike")
	ship.position.y = g.position.y + Balance.AIRSHIP_FLY_HEIGHT
	check(g._clip_for(Golem.ATTACK_SWAT, ship) == Golem.CLIP_SWIPE,
		"level 6 (14 m), ship at 10 m: chest height, the level swipe")
	_grow_to_the_end(g)
	var low: StringName = g._clip_for(Golem.ATTACK_SWAT, ship)
	check(low == Golem.ATTACK_KICK or low == Golem.CLIP_KICK_LEFT,
		"the 100-m giant kicks at a ship at 10 m")
	check_near(g.current_windup(Golem.ATTACK_SWAT), Golem.attack_windup(Golem.ATTACK_SWAT) / g.attack_speed(Golem.ATTACK_SWAT),
		"whichever clip: the strike keeps the swat's timing")
	_free_world(w)


## Ab Stufe 7 trampelt der Gigant auch Gebaeude nieder: seit 2026-11-18 je
## GOLEM_TRAMPLE_BUILDING_INTERVAL die Haelfte des Trampelschadens in Lebenspunkten
## je feindlichem Gebaeude unter seinem Koerper, solange er laeuft.
func test_giant_tramples_buildings_every_interval() -> void:
	var w: Dictionary = _make_world()
	var hut: Building = w.bm.place(HUT_SCENE, w.t1, Vector2i(48, 48), 0, true)
	var own_hut: Building = w.bm.place(HUT_SCENE, w.t0, Vector2i(48, 56), 0, true)
	var g: Golem = _golem(w, 0, Vector3(50, 5, 50))
	var step: Vector3 = Vector3(0.4, 0, 0)
	_level_to(g, 6)
	g._tick_pos = g.position - step
	g._tick_trample(TICK)
	check(hut.destruction_stage() == 0, "a level-6 golem does not trample buildings")
	_level_to(g, 7)
	g._tick_pos = g.position
	g._tick_trample(TICK)
	check(hut.destruction_stage() == 0, "the giant standing still tramples nothing")
	g._tick_pos = g.position - step
	g._tick_trample(TICK)
	var td: int = Golem.building_damage_for(g.trample_damage())
	check(hut.max_health - hut.health == td, "walking over it takes half the trampling damage off the hut (%d)" % td)
	g._tick_pos = g.position - step
	g._tick_trample(TICK)
	check(hut.max_health - hut.health == td, "not again inside the interval")
	for i in range(int(Balance.GOLEM_TRAMPLE_BUILDING_INTERVAL / TICK) + 1):
		g._tick_pos = g.position - step
		g._tick_trample(TICK)
	check(hut.max_health - hut.health == 2 * td, "after the interval the next")
	g.position = Vector3(50, 5, 58)
	g._sync_soa_pos()
	g._tick_pos = g.position - step
	g._tick_trample(TICK)
	check(own_hut.destruction_stage() == 0, "own buildings are never trampled")
	_free_world(w)


## Hoehenunterschied des Gelaendes unter dem Koerper des Golems.
func _spread_under(w: Dictionary, g: Golem) -> float:
	var lo: float = INF
	var hi: float = -INF
	var r: float = g.flatten_radius()
	for vz in range(maxi(int(g.position.z - r) - 1, 0), mini(int(g.position.z + r) + 2, w.td.verts)):
		for vx in range(maxi(int(g.position.x - r) - 1, 0), mini(int(g.position.x + r) + 2, w.td.verts)):
			if Vector2(float(vx) - g.position.x, float(vz) - g.position.z).length() <= r:
				lo = minf(lo, w.td.heights[vz * w.td.verts + vx])
				hi = maxf(hi, w.td.heights[vz * w.td.verts + vx])
	return hi - lo


## Ohne Angriffsbefehl losgeschickt, laeuft der Golem zum Ziel und laesst sich
## unterwegs verpruegeln, statt bei jedem Gefecht stehen zu bleiben. Im
## Angriffsmove und im Stand wehrt er sich wie bisher.
func test_golem_on_a_plain_move_ignores_being_beaten() -> void:
	var w: Dictionary = _make_world()
	var g: Golem = _golem(w, 0, Vector3(50, 5, 50))
	var foe: Unit = _spawn(w, WARRIOR_SCENE, 1, Vector3(50.6, 5, 50))
	foe.max_health = 100000
	foe.health = 100000
	g.order_move(Vector3(80, 5, 50), false, false)
	for i in range(Unit.FLEE_RETALIATE_HITS * 3):
		g._maybe_retaliate(foe)
	check(g.state == Unit.State.MOVE and g.attack_target == null,
		"nine melee hits on a plain move: he keeps walking")
	g.order_move(Vector3(80, 5, 50), false, true)
	g._maybe_retaliate(foe)
	check(g.attack_target == foe, "on an attack-move he turns on the attacker at once")
	var idle: Golem = _golem(w, 0, Vector3(30, 5, 30))
	var foe2: Unit = _spawn(w, WARRIOR_SCENE, 1, Vector3(30.6, 5, 30))
	idle._maybe_retaliate(foe2)
	check(idle.attack_target == foe2, "standing still he defends himself")
	_free_world(w)


## Die Lebensobergrenze steigt je Kill um 5, aber hoechstens auf 1000.
func test_health_limit_stops_at_one_thousand() -> void:
	var w: Dictionary = _make_world()
	var g: Golem = _golem(w, 0, Vector3(50, 5, 50))
	for i in range(39):
		g._credit_kill()
	check(g.max_health == 995, "39 kills: 800 + 39 x 5 = 995")
	g._credit_kill()
	check(g.max_health == 1000, "the 40th kill reaches 1000")
	for i in range(20):
		g._credit_kill()
	check(g.max_health == 1000, "and it never goes beyond that")
	_free_world(w)


## Ein vom Golem zerstoertes GEBAEUDE zaehlt als ein Kill (Nutzervorgabe).
func test_a_destroyed_building_counts_as_one_kill() -> void:
	var w: Dictionary = _make_world()
	var hut: Building = w.bm.place(HUT_SCENE, w.t1, Vector2i(48, 52), 0, true)
	var g: Golem = _golem(w, 0, Vector3(50, 5, 50))
	g.facing = Vector3(0, 0, 1)
	g._smash()
	check(g.kills == 0 and is_instance_valid(hut) and hut.health > 0,
		"damaging a building is not a kill yet")
	hut.health = 1
	var life: float = g.life_left
	g._smash()
	check(not is_instance_valid(hut) or hut.health <= 0, "the hut is destroyed")
	check(g.kills == 1, "and counts as exactly one kill")
	check_near(g.life_left, life + Balance.GOLEM_LIFE_PER_KILL, "with the usual 6 s of life")
	_free_world(w)


## Stufe 7: wo der Gigant steht, wird der Boden EBEN — auf die tiefste Stelle
## unter seinem Koerper. Ringsum bleibt eine begehbare Boeschung; es wird nur
## gesenkt, nie gehoben.
func test_flatten_plan_levels_to_the_lowest_ground_with_a_walkable_bank() -> void:
	var w: Dictionary = _make_world(8.0)
	# A dip under him: lowest vertex 6,5 at (50, 50), rising all around.
	for vz in range(44, 57):
		for vx in range(44, 57):
			var d: float = Vector2(float(vx) - 50.0, float(vz) - 50.0).length()
			w.td.set_vertex_height(vx, vz, minf(8.0, 6.5 + 0.4 * d))
	var at: Vector3 = Vector3(50, 6.5, 50)
	var plan: Dictionary = Golem.flatten_plan(w.td, at, 3.0, 1.0, 0.25)
	var indices: PackedInt32Array = plan.indices
	var targets: PackedFloat32Array = plan.targets
	check(indices.size() > 10, "there is ground to level (%d vertices)" % indices.size())
	var raised: int = 0
	var off_plate: int = 0
	var too_steep: int = 0
	for i in range(indices.size()):
		var vx: int = indices[i] % w.td.verts
		var vz: int = indices[i] / w.td.verts
		var d: float = Vector2(float(vx) - 50.0, float(vz) - 50.0).length()
		if targets[i] > w.td.heights[indices[i]] + 0.0001:
			raised += 1
		if d <= 3.0 and absf(targets[i] - 6.5) > 0.0001:
			off_plate += 1
		if d > 3.0 and targets[i] > 6.5 + (d - 3.0) * 1.0 + 0.0001:
			too_steep += 1
	check(raised == 0, "the ground is only ever lowered")
	check(off_plate == 0, "under the body everything goes to the LOWEST spot (6,5)")
	check(too_steep == 0, "around it the bank rises at most 1 m per metre (walkable)")
	# Gradual: with a step limit no vertex sinks further than that in one step.
	var slow: Dictionary = Golem.flatten_plan(w.td, at, 3.0, 1.0, 0.25, 0.15)
	var deepest: float = 0.0
	for i in range((slow.indices as PackedInt32Array).size()):
		deepest = maxf(deepest, w.td.heights[slow.indices[i]] - slow.targets[i])
	check((slow.indices as PackedInt32Array).size() > 10 and deepest <= 0.1501,
		"one step lowers the ground by at most the step limit (%.3f m)" % deepest)
	# The waterline guard: nothing sinks below the floor, and ground that already
	# lies below it (sea bed) is left exactly as it is — neither lowered nor raised.
	w.td.set_vertex_height(70, 70, 0.5)    # sea bed
	w.td.set_vertex_height(71, 70, 1.0)    # sea bed
	w.td.set_vertex_height(70, 71, 6.0)    # a dune right next to it
	var wet: Dictionary = Golem.flatten_plan(w.td, Vector3(70, 2, 70), 3.0, 1.0, 0.25, INF, {},
		TerrainData.SEA_LEVEL + Balance.GOLEM_FLATTEN_ABOVE_WATER)
	var below_floor: int = 0
	var sea_bed_touched: int = 0
	for i in range((wet.indices as PackedInt32Array).size()):
		if wet.targets[i] < TerrainData.SEA_LEVEL + Balance.GOLEM_FLATTEN_ABOVE_WATER - 0.0001:
			below_floor += 1
		if w.td.heights[wet.indices[i]] <= TerrainData.SEA_LEVEL:
			sea_bed_touched += 1
	check((wet.indices as PackedInt32Array).size() > 5 and below_floor == 0,
		"at the shore nothing is lowered below the waterline")
	check(sea_bed_touched == 0, "and the sea bed itself is not touched (neither lowered nor raised)")
	# Level ground: nothing to do.
	var flat: Dictionary = Golem.flatten_plan(w.td, Vector3(20, 8, 20), 3.0, 1.0, 0.25)
	check((flat.indices as PackedInt32Array).is_empty(), "level ground is left alone")
	_free_world(w)


## ...und im Spiel: erst ab 30 m Koerperhoehe (Nutzervorgabe 2026-11-18; vorher ab Stufe 7).
func test_only_the_level_seven_giant_levels_the_ground() -> void:
	var w: Dictionary = _make_world(8.0)
	for vz in range(40, 61):
		for vx in range(40, 61):
			w.td.set_vertex_height(vx, vz, 8.0 + 0.6 * sin(float(vx) * 1.3) * cos(float(vz) * 1.1))
	w.nav.update_region(Rect2i(0, 0, w.td.size, w.td.size))
	var g: Golem = _golem(w, 0, Vector3(50, w.td.get_height(50.0, 50.0), 50))
	g.terrain_ctx = w.ctx
	_level_to(g, 7)
	check(not g.flattens(), "(level 7, 16,9 m: below 30 m)")
	for i in range(30):
		_tick_world(w)
	check(not (Golem.flatten_plan(w.td, g.position, g.flatten_radius(), 1.0, 0.25).indices
		as PackedInt32Array).is_empty(), "a 17-m golem leaves the bumpy ground as it is")
	while not g.flattens():
		g._credit_kill()
	g._stretch_queued = false
	check(g.height_m() >= 30.0, "from 30 m on she levels (%.1f m)" % g.height_m())
	var before: float = _spread_under(w, g)
	for i in range(15):
		_tick_world(w)
	var soon: float = _spread_under(w, g)
	check(soon < before - 0.05 and soon > 0.3,
		"after 1,5 s the ground has only begun to sink (%.2f -> %.2f m): gradual" % [before, soon])
	for i in range(360):
		_tick_world(w)
	var lo: float = INF
	var hi: float = -INF
	var r: float = g.flatten_radius()
	for vz in range(40, 61):
		for vx in range(40, 61):
			if Vector2(float(vx) - g.position.x, float(vz) - g.position.z).length() <= r:
				lo = minf(lo, w.td.heights[vz * w.td.verts + vx])
				hi = maxf(hi, w.td.heights[vz * w.td.verts + vx])
	check(hi - lo < 0.26, "after a while the ground under the giant is level (spread %.3f m)" % (hi - lo))
	check(absf(g.position.y - lo) < 0.05, "and he stands on it")
	_free_world(w)


## Hoechste Stufe: er VERFOLGT Luftschiffe, wenn er untaetig ist und sie zu Fuss
## erreichen kann — und schlaegt sie dann herunter.
func test_max_level_golem_chases_a_reachable_airship() -> void:
	var w: Dictionary = _make_world()
	var ship: Airship = _crewed_airship(w, 1, Vector3(50, 5, 50))
	var start: Vector3 = Vector3(ship.position.x + 18.0, 5, ship.position.z)
	var g: Golem = _golem(w, 0, start)
	_level_to(g, Balance.GOLEM_FINAL_BONUS_LEVEL - 1)
	for i in range(15):
		g.tick(TICK)
	check(g.state == Unit.State.IDLE and _flat_dist(g.position, start) < 0.01,
		"below the maximum level he ignores the airship 18 m away")
	_level_to(g, Balance.GOLEM_FINAL_BONUS_LEVEL)
	check(g._airship_in_reach() == null and g._chase_target() == ship,
		"out of reach, but inside the chase radius and reachable on foot")
	var ticks: int = 0
	while ship.state != Unit.State.DEAD and ticks < 400:
		_tick_world(w)
		ticks += 1
	check(_flat_dist(g.position, start) > 5.0, "he walked after it")
	check(ship.state == Unit.State.DEAD, "and swatted it out of the sky (%d ticks)" % ticks)
	_free_world(w)


## Die Verfolgung endet bei einem Befehl von aussen und beginnt gar nicht erst
## fuer ein Schiff ausserhalb des Radius oder ueber unerreichbarem Grund.
func test_airship_chase_respects_orders_range_and_reachability() -> void:
	var w: Dictionary = _make_world()
	# Open water east of x = 80: nothing there is reachable on foot.
	for z in range(w.td.verts):
		for x in range(80, w.td.verts):
			w.td.heights[z * w.td.verts + x] = 0.0
	w.nav.update_region(Rect2i(0, 0, w.td.size, w.td.size))
	var over_water: Airship = _crewed_airship(w, 1, Vector3(70, 5, 50))
	over_water.position = Vector3(95.0, over_water.position.y, 50.0)
	over_water._sync_soa_pos()
	var g: Golem = _golem(w, 0, Vector3(76, 5, 50))
	_level_to(g, Balance.GOLEM_FINAL_BONUS_LEVEL)
	check(_flat_dist(g.position, over_water.position) < Balance.GOLEM_AIR_CHASE_RADIUS,
		"the ship over the water is inside the chase radius")
	check(g._chase_point(over_water) == Vector3.INF and g._chase_target() == null,
		"but 15 m out over open water it cannot be reached on foot")
	# A ship over land, but beyond the chase radius.
	var far: Airship = _crewed_airship(w, 1, Vector3(30, 5, 20))
	g.position = Vector3(30.0 + Balance.GOLEM_AIR_CHASE_RADIUS + 3.0, 5, 20)
	g._sync_soa_pos()
	check(g._chase_target() == null, "a ship beyond the chase radius is left alone")
	# In range: he starts chasing; an order from outside ends the chase.
	g.position = Vector3(30.0 + 15.0, 5, 20)
	g._sync_soa_pos()
	for i in range(10):
		g.tick(TICK)
	check(g._chase_ship == far and g.state == Unit.State.MOVE, "15 m away he starts the chase")
	g.order_move(Vector3(60, 5, 60), false, false)
	check(g._chase_ship == null, "a move order from outside ends the chase")
	_free_world(w)


## Der Golem steigt auf KEIN Luftschiff (Nutzer-Bugmeldung 2026-11-15) — auf
## keiner Stufe, auch nicht auf ein eigenes oder ein leeres zum Kapern.
func test_golem_never_boards_an_airship() -> void:
	var w: Dictionary = _make_world()
	var own: Airship = _spawn(w, AIRSHIP_SCENE, 0, Vector3(50, 5, 50)) as Airship
	var empty_enemy: Airship = _spawn(w, AIRSHIP_SCENE, 1, Vector3(60, 5, 50)) as Airship
	var g: Golem = _golem(w, 0, Vector3(52, 5, 50))
	for lvl in [0, Balance.GOLEM_FINAL_BONUS_LEVEL]:
		_level_to(g, lvl)
		for ship in [own, empty_enemy]:
			check(not ship.accepts_crew_unit(g), "level %d: the airship refuses the golem" % lvl)
			g.order_crew(ship)
			check(g.state != Unit.State.CREW and g.siege_engine != ship and not g.siege_boarded,
				"level %d: the boarding order does nothing" % lvl)
	var brave: Unit = _spawn(w, BRAVE_SCENE, 0, Vector3(51, 5, 50))
	check(own.accepts_crew_unit(brave), "a brave may still board")
	_free_world(w)


## Hoechste Stufe: keine Lebenszeitbegrenzung mehr.
func test_max_level_ends_the_lifetime_limit() -> void:
	var w: Dictionary = _make_world()
	var mortal: Golem = _golem(w, 0, Vector3(40, 5, 40))
	_level_to(mortal, Balance.GOLEM_FINAL_BONUS_LEVEL - 1)
	mortal.life_left = 0.5
	var eternal: Golem = _golem(w, 0, Vector3(60, 5, 60))
	_level_to(eternal, Balance.GOLEM_FINAL_BONUS_LEVEL)
	eternal.life_left = 0.5
	for i in range(12):
		mortal.tick(TICK)
		eternal.tick(TICK)
	check(mortal.state == Unit.State.DEAD, "a level-5 golem still crumbles when its time is up")
	check(eternal.state != Unit.State.DEAD, "a level-6 golem no longer crumbles")
	check_near(eternal.life_left, 0.5, "its lifetime does not run down any more")
	_free_world(w)


# --- Immunitaeten -------------------------------------------------------------------

func test_immunities() -> void:
	var w: Dictionary = _make_world()
	var g: Golem = _golem(w, 0, Vector3(50, 5, 50))
	var preacher: Unit = _spawn(w, PREACHER_SCENE, 1, Vector3(52, 5, 50))
	preacher._set_state(Unit.State.CAST)
	check(not g.begin_conversion(preacher, 10.0), "a preacher cannot convert it")
	check(g.is_conversion_immune(), "conversion-immune")
	check(not g.hypnotize(w.t1, 30.0) and g.tribe_id == 0, "hypnosis does not take")
	check(HypnosisSpell.units_in_square(w.um, g.position, 1).is_empty(),
		"the hypnosis spell does not even pick it")
	g.start_panic(g.position + Vector3(1, 0, 0))
	check(g.state != Unit.State.PANIC, "no panic")
	g.throw_airborne(Vector3(3, 0, 0) + Vector3.UP * 5.0)
	check(g.state != Unit.State.THROWN, "cannot be thrown")
	g.start_roll(Vector3(1, 0, 0), 2.0, 5.0)
	check(g.state != Unit.State.ROLL, "cannot be rolled")
	check(not g.can_crew_siege() and not g.can_garrison(), "neither crew nor garrison")
	check(g.is_targetable(), "but it IS a normal attack target")
	g.take_damage(50)
	check(g.health == 750, "and takes normal damage")
	check(not g.renders_as_sprite() and g.pick_size_m().x > 0.0,
		"drawn as a 3D model with a hull-sized pick rect")
	_free_world(w)


## Feuer ist wieder ein Konter: voller Brandschaden (15/s), aber keine Panik.
## Nur der ausgewachsene Golem (100 m) ist feuerresistent (5/s).
func test_fire_burns_at_full_rate_without_panic_until_full_size() -> void:
	var w: Dictionary = _make_world()
	var g: Golem = _golem(w, 0, Vector3(50, 5, 50))
	g.ignite(g.position)
	check(g.is_burning(), "fire does catch")
	check(g.state != Unit.State.PANIC, "but the golem does not panic")
	var after_contact: int = g.health
	check(after_contact == 800 - Balance.LAVA_CONTACT_DAMAGE, "the lava contact hit applies")
	for i in range(10):   # 1 s of burning
		g.tick(TICK)
	check(g.health == after_contact - 15 + 6, "one second of fire costs the full 15 HP, her base healing gives 6 back (lost %d)"
		% [after_contact - g.health])
	check(g.state != Unit.State.PANIC, "still no panic while alight")
	check_near(g.burn_damage_per_second(), 15.0, "burns like every unit")
	_grow_to_the_end(g)
	check(g.is_full_size(), "grown to 100 m")
	check_near(g.burn_damage_per_second(), Balance.GOLEM_BURN_DPS,
		"the full-grown golem is fire-resistant (5 per second)")
	_free_world(w)


## Blitz macht doppelten Schaden am Golem — am ausgewachsenen nur den normalen.
func test_lightning_strikes_the_golem_twice_as_hard() -> void:
	var w: Dictionary = _make_world()
	var g: Golem = _golem(w, 0, Vector3(50, 5, 50))
	check(g.lightning_damage(Balance.LIGHTNING_UNIT_DAMAGE) == 2 * Balance.LIGHTNING_UNIT_DAMAGE,
		"twice the bolt's damage")
	var before: int = g.health
	var spell: LightningSpell = LightningSpell.new()
	check(spell.execute(w.t1, g.position, w.ctx), "the enemy bolt strikes the golem")
	check(g.health == before - 2 * Balance.LIGHTNING_UNIT_DAMAGE,
		"the cast takes %d HP off him" % [2 * Balance.LIGHTNING_UNIT_DAMAGE])
	var brave: Unit = _spawn(w, BRAVE_SCENE, 0, Vector3(20, 5, 20))
	check(brave.lightning_damage(240) == 240, "everyone else takes the plain damage")
	_grow_to_the_end(g)
	check(g.lightning_damage(Balance.LIGHTNING_UNIT_DAMAGE) == Balance.LIGHTNING_UNIT_DAMAGE,
		"the full-grown golem takes only the plain bolt")
	_free_world(w)


## Katapult: ein Volltreffer macht umso mehr Schaden, je groesser der Golem ist —
## vom normalen Schockschaden (30) bei Startgroesse bis 80 kurz vor 80 m; der ausgewachsene nimmt
## hoechstens 40. Getroffen wird sein KOERPER, nicht nur sein Mittelpunkt.
func test_catapult_hits_hurt_more_the_bigger_the_golem_is() -> void:
	var w: Dictionary = _make_world()
	var g: Golem = _golem(w, 0, Vector3(60, 5, 60))
	var shock: int = Balance.SIEGE_SHOT_SHOCK_DAMAGE
	check(Golem.siege_damage_for_height(shock, Balance.GOLEM_HEIGHT) == shock
		and Golem.siege_damage_for_height(shock, 79.9) == Balance.GOLEM_SIEGE_DAMAGE_MAX
		and Balance.GOLEM_SIEGE_DAMAGE_MAX == 80,
		"from the plain 30 at the starting size (2026-12-06, before 20 / 15) up to 80 just below 80 m")
	check(g.siege_shock_damage(shock, 0.0) == shock, "a fresh golem takes the plain shock damage")
	_level_to(g, 7)
	g.health = g.max_health
	var expect7: int = Golem.siege_damage_for_height(shock, g.height_m())
	check(expect7 > shock and expect7 == 38, "level 7 (16,9 m): %d per direct hit (30 with the old 20)" % expect7)
	# A real shot: the stone lands 2 m beside his centre — inside his body circle (2,8 m).
	var shot: SiegeShot = SiegeShot.new()
	shot.setup(1, Vector3(40, 5, 60), g.position + Vector3(2.0, 0, 0), null, w.um, w.td, w.bm)
	while not shot.done:
		shot.tick(TICK)
	check(g.health == g.max_health - expect7,
		"a stone landing inside his body is a direct hit (lost %d)" % [g.max_health - g.health])
	shot.free()
	# Just outside the body, inside the shock ring: the plain damage. Further out: nothing.
	check(g.siege_shock_damage(shock, g.trample_radius() + 1.0) == shock,
		"a graze by the shock ring does the plain damage")
	g.health = g.max_health
	var far_shot: SiegeShot = SiegeShot.new()
	far_shot.setup(1, Vector3(40, 5, 60),
		g.position + Vector3(g.trample_radius() + Balance.SIEGE_SHOT_SHOCK_RADIUS + 1.0, 0, 0),
		null, w.um, w.td, w.bm)
	while not far_shot.done:
		far_shot.tick(TICK)
	check(g.health == g.max_health, "a stone beyond body and shock ring misses him")
	far_shot.free()
	# One growth step before the end: almost 80. Full-grown: capped at 40.
	while g.growth_steps < Golem.max_growth_steps() - 1:
		g._credit_kill()
	var late: int = g.siege_shock_damage(shock, 0.0)
	check(late > 70 and late <= Balance.GOLEM_SIEGE_DAMAGE_MAX and not g.is_full_size(),
		"at %.0f m a direct hit does %d" % [g.height_m(), late])
	_grow_to_the_end(g)
	check(g.is_full_size() and g.siege_shock_damage(shock, 0.0) == Balance.GOLEM_SIEGE_DAMAGE_FULL_SIZE
		and Balance.GOLEM_SIEGE_DAMAGE_FULL_SIZE == 40,
		"the full-grown golem takes at most 40")
	_free_world(w)


# --- Gerade Wege des Giganten (Stufe 7) --------------------------------------------------

## Wartet, bis die Wegsuche geantwortet hat (Warteschlange oder Worker).
func _await_path(w: Dictionary, g: Golem) -> void:
	for i in range(60):
		if g._has_path() or g.state != Unit.State.MOVE:
			return
		_tick_world(w)


## Stufe 6 laeuft um ein Haus herum. Der Gigant (Stufe 7) nimmt die Luftlinie —
## mitten durch das Haus, ohne Abweichung von der Geraden — und trampelt es dabei an.
func test_giant_walks_straight_through_buildings() -> void:
	var w: Dictionary = _make_world()
	var hut: Building = w.bm.place(HUT_SCENE, w.t1, Vector2i(58, 48), 0, true)
	check(w.nav.is_cell_blocked_by_building(Vector2i(59, 50)), "the hut lies on the beeline")
	var g: Golem = _golem(w, 0, Vector3(50, 5, 50))
	var target: Vector3 = Vector3(72, 5, 50)
	_level_to(g, 6)
	check(not g.walks_straight(), "level 6 still walks like everyone else")
	g.order_move(target)
	_await_path(w, g)
	check(g._path.size() > 2, "level 6 gets a detour around the hut (%d waypoints)" % g._path.size())
	g.position = Vector3(50, 5, 50)
	g._sync_soa_pos()
	_level_to(g, 7)
	check(g.walks_straight(), "the giant walks straight")
	g.order_move(target)
	check(g._path.size() == 1 and g._pending_target == Vector3.INF and g.state == Unit.State.MOVE,
		"the giant's route is one straight leg, set at once without the path queue")
	var worst: float = 0.0
	for i in range(600):
		_tick_world(w)
		worst = maxf(worst, absf(g.position.z - 50.0))
		if g.state != Unit.State.MOVE:
			break
	check(worst < 0.05, "he never leaves the beeline (max. %.2f m aside)" % worst)
	check(Vector2(g.position.x - target.x, g.position.z - target.z).length() < 0.5,
		"and arrives at the target behind the hut")
	check(not is_instance_valid(hut) or hut.health < hut.max_health,
		"walking through the hut tramples it (hit points since 2026-11-18)")
	# A target INSIDE a building: he does not stop in there.
	var own: Building = w.bm.place(HUT_SCENE, w.t0, Vector2i(80, 60), 0, true)
	var goal: Vector3 = g._giant_goal(Vector3(82, 5, 62))
	check(is_instance_valid(own) and w.nav.is_cell_walkable(w.nav.world_to_cell(goal)),
		"a target inside a building is moved to the nearest free cell")
	_free_world(w)


## Was den Giganten noch aufhaelt: das Meer und GROSSE Klippen (mehr als 15 %
## seiner Koerperhoehe auf einem Meter Weg). Ein Absatz, an dem Fusseinheiten
## scheitern, ist fuer ihn keiner.
func test_giant_line_stops_only_at_the_sea_and_big_cliffs() -> void:
	var w: Dictionary = _make_world()
	var td: TerrainData = w.td
	var g: Golem = _golem(w, 0, Vector3(50, 5, 50))
	_level_to(g, 7)
	var limit: float = g.giant_step_limit()
	check_near(limit, g.height_m() * Balance.GOLEM_GIANT_STEP_SHARE,
		"the step limit is 15 %% of the body height (%.2f m at level 7)" % limit)
	check_near(Balance.GOLEM_GIANT_STEP_SHARE, 0.15, "15 % (user spec 2026-12-07)")
	var a: Vector3 = Vector3(20, 5, 20)
	var b: Vector3 = Vector3(40, 5, 20)
	check(Golem.giant_line_clear(td, a, b, limit), "level ground is free")
	# A 2-m ledge: too steep for foot units, nothing for the giant (2,5 m at level 7).
	for z in range(14, 27):
		for x in range(30, 34):
			td.set_vertex_height(x, z, 7.0)
	w.nav.update_region(Rect2i(27, 12, 10, 17))
	check(not w.nav.is_cell_walkable(Vector2i(29, 20)), "foot units cannot take the 2-m ledge")
	check(Golem.giant_line_clear(td, a, b, limit), "the giant can")
	# A 9-m cliff stops him too ...
	for z in range(14, 27):
		for x in range(30, 34):
			td.set_vertex_height(x, z, 14.0)
	check(not Golem.giant_line_clear(td, a, b, limit), "a 9-m cliff stops the level-7 giant")
	check(Golem.giant_line_clear(td, a, b, 100.0 * Balance.GOLEM_GIANT_STEP_SHARE),
		"but not one who has grown to 100 m")
	# ... and the sea always does.
	for z in range(14, 27):
		for x in range(30, 34):
			td.set_vertex_height(x, z, 0.5)
	check(not Golem.giant_line_clear(td, a, b, 1000.0), "the sea is never crossed")
	_free_world(w)


## Ist die Luftlinie versperrt (Meeresarm), sucht er den normalen Weg — der wird
## begradigt: wenige gerade Stuecke statt Zickzack am Gitter entlang.
func test_giant_detour_around_water_is_pulled_straight() -> void:
	var w: Dictionary = _make_world()
	for z in range(0, 57):
		for x in range(60, 64):
			w.td.set_vertex_height(x, z, 0.5)
	w.nav.update_region(Rect2i(57, 0, 9, 60))
	var target: Vector3 = Vector3(72, 5, 50)
	var foot: Golem = _golem(w, 0, Vector3(50, 5, 50))
	foot.order_move(target)
	_await_path(w, foot)
	var plain: int = foot._path.size()
	check(plain > 8, "the grid route around the inlet has many waypoints (%d)" % plain)
	foot.position = Vector3(20, 5, 90)
	foot._sync_soa_pos()
	foot.order_move(Vector3(20, 5, 90))
	var g: Golem = _golem(w, 0, Vector3(50, 5, 50))
	_level_to(g, 7)
	g.order_move(target)
	_await_path(w, g)
	check(g._path.size() >= 2 and g._path.size() <= 4,
		"the giant's route has only the bends the water forces (%d legs)" % g._path.size())
	var legs_clear: bool = true
	var from: Vector3 = g.position
	for p in g._path:
		legs_clear = legs_clear and Golem.giant_line_clear(w.td, from, p, g.giant_step_limit())
		from = p
	check(legs_clear, "every leg is a line he can really walk")
	for i in range(900):
		_tick_world(w)
		if g.state != Unit.State.MOVE:
			break
	check(g.state != Unit.State.DEAD and not g.doomed
		and Vector2(g.position.x - target.x, g.position.z - target.z).length() < 0.5,
		"he arrives on the far side without touching the water")
	_free_world(w)


## Besatzungsfeld: ein ausgewaehlter Golem meldet Stufe, Groesse, Leben, Lebenszeit.
func test_status_text_reports_level_size_health_and_lifetime() -> void:
	var w: Dictionary = _make_world()
	var g: Golem = _golem(w, 0, Vector3(50, 5, 50))
	var text: String = g.status_text()
	check(g.display_name() == "Golemin", "the panel title is Golemin")
	var top: int = Balance.GOLEM_MAX_LEVEL + Golem.max_growth_steps()
	check(top == 28, "28 stages to 80 m: the 7 levels and 21 growth steps (user spec 2026-12-21)")
	check(text.contains("Stufe 0/%d" % top)
		and text.contains("noch %d Kills bis Stufe 1" % Balance.GOLEM_LEVEL_KILLS[0]),
		"the stage of all stages and the kills to the next one")
	check(text.contains("Größe: %.1f m" % g.height_m())
		and text.contains("Leben: %d/%d" % [g.health, g.max_health]), "size and health")
	check(text.contains("Lebenszeit: %d s" % int(ceil(g.life_left))), "the lifetime left in seconds")
	check(text.contains("Heilung: 6.0 LP/s") and text.contains("Tempo: %.1f m/s" % g.current_speed()),
		"healing and walking speed, as for every golem (user spec 2026-11-18)")
	check(text.contains("Ziele: %d" % g.max_targets()) and not text.contains("sitzend"),
		"the target cap (user spec 2026-11-23); no seated count while she cannot sit")
	_level_to(g, 7)
	text = g.status_text()
	check(text.contains("Stufe 7/28") and text.contains("Lebenszeit: unbegrenzt")
		and text.contains("noch %d Kills bis Stufe 8" % Golem.kills_for_growth_step(1))
		and text.contains("Größe: %.1f m" % g.height_m()),
		"the giant: unlimited lifetime, kills to the next growth step as the next stage, the new size")
	g._credit_kill()
	while g.growth_steps < 3:
		g._credit_kill()
	check(g.status_text().contains("Stufe 10/28"), "every growth step counts as a stage: level 7 + 3 steps = 10")
	while not g.can_sit():
		g._credit_kill()
	text = g.status_text()
	check(text.contains("Ziele: %d (sitzend %d)" % [g.max_targets(), g.sit_max_targets()])
		and g.sit_max_targets() == int(floor(float(g.max_targets()) * Balance.GOLEM_SIT_MULT_TARGETS + 0.000001)),
		"once she can sit, her seated cap too (x%.1f): %s" % [Balance.GOLEM_SIT_MULT_TARGETS, text.get_slice("\n", 3)])
	_free_world(w)


# --- Aggro, Gebaeude-Handschlag, Koerperkreis, Fahrzeuge (2026-11-15) ---------------------

const CATAPULT_SCENE: PackedScene = preload("res://scenes/units/siege_engine.tscn")
const FIRE_RAM_SCENE: PackedScene = preload("res://scenes/units/fire_ram.tscn")


func _grow_to_the_end(g: Golem) -> void:
	_level_to(g, 7)
	while g.growth_steps < Golem.max_growth_steps():
		g._credit_kill()


## Der Radius, in dem er von sich aus angreift, waechst mit dem Koerper (8 m x
## Groesse), gedeckelt bei GOLEM_AGGRO_MAX.
func test_aggro_radius_grows_with_the_body_up_to_a_cap() -> void:
	var w: Dictionary = _make_world()
	var g: Golem = _golem(w, 0, Vector3(50, 5, 50))
	check_near(g.aggro_radius(), Balance.MELEE_AGGRO_RADIUS, "level 0 has the plain melee aggro radius")
	_level_to(g, 6)
	check_near(g.aggro_radius(), Balance.MELEE_AGGRO_RADIUS * g.size_factor(),
		"level 6: 8 m x size (%.1f m)" % g.aggro_radius())
	_level_to(g, 7)
	check_near(g.aggro_radius(), Balance.MELEE_AGGRO_RADIUS * g.size_factor(),
		"level 7: %.1f m" % g.aggro_radius())
	check(g.aggro_radius() > g.reach() * 3.0, "far beyond his own reach")
	# The giant picks a fight 25 m away on his own; a fresh golem ignores one at 12 m.
	var far: Unit = _spawn(w, BRAVE_SCENE, 1, Vector3(75, 5, 50))
	far.max_health = 100000
	far.health = 100000
	for i in range(60):
		_tick_world(w)
		if g.state == Unit.State.ATTACK:
			break
	check(g.state == Unit.State.ATTACK and g.attack_target == far,
		"the idle giant turns on an enemy 25 m away")
	var fresh: Golem = _golem(w, 0, Vector3(20, 5, 20))
	var near: Unit = _spawn(w, BRAVE_SCENE, 1, Vector3(32, 5, 20))
	near.max_health = 100000
	near.health = 100000
	near.order_hold() if near.has_method("order_hold") else null
	for i in range(30):
		fresh.tick(TICK)
	check(fresh.state == Unit.State.IDLE, "a level-0 golem leaves an enemy 12 m away alone")
	_grow_to_the_end(g)
	check_near(g.aggro_radius(), Balance.GOLEM_AGGRO_MAX, "capped at GOLEM_AGGRO_MAX for the grown giant")
	_free_world(w)


## Bodenangriff auch gegen Gebaeude: stehen mehrere feindliche Gebaeude in seiner Flaeche, bueckt sie
## sich (jedes nimmt Lebenspunkte), statt eines zu treten.
func test_slam_is_chosen_when_three_buildings_stand_in_its_area() -> void:
	var w: Dictionary = _make_world()
	var g: Golem = _golem(w, 0, Vector3(50, 5, 50))
	g.facing = Vector3(0, 0, 1)
	var a: Building = w.bm.place(HUT_SCENE, w.t1, Vector2i(51, 48), 0, true)
	var b: Building = w.bm.place(HUT_SCENE, w.t1, Vector2i(45, 48), 0, true)
	check(a != null and b != null, "two enemy huts beside her")
	# This is about slam against kick; with the stomp on offer she would open with
	# it here (see test_attack_choice_weighs_the_stomp_as_a_plan).
	g.stomp_enabled = false
	check(Golem.stance_for(g._choose_attack()) == Golem.STANCE_CROUCH,
		"two buildings beside her, none in the kick's lane: a ground attack (%s)" % g._choose_attack())
	var c: Building = w.bm.place(HUT_SCENE, w.t1, Vector2i(48, 53), 0, true)
	check(c != null, "a third hut in front of her")
	check(g._buildings_in_area(Golem.ATTACK_SLAM).size() == 3, "all three lie in the slam's area")
	check(Golem.stance_for(g._choose_attack()) == Golem.STANCE_CROUCH, "three buildings: a ground attack, not the kick (%s)" % g._choose_attack())
	var bd: int = Golem.building_damage_for(g.attack_damage(Golem.ATTACK_SLAM))
	g._smash()
	check(a.max_health - a.health == bd and b.max_health - b.health == bd and c.max_health - c.health == bd,
		"the slam takes its hit points off each of the three")
	# One building in front and two enemies beside her: a ground attack beats the kick.
	var w2: Dictionary = _make_world()
	var g2: Golem = _golem(w2, 0, Vector3(50, 5, 50))
	g2.facing = Vector3(0, 0, 1)
	w2.bm.place(HUT_SCENE, w2.t1, Vector2i(48, 53), 0, true)
	_spawn(w2, BRAVE_SCENE, 1, Vector3(51.5, 5, 50.5))
	_spawn(w2, BRAVE_SCENE, 1, Vector3(48.5, 5, 50.5))
	check(g2._choose_attack() != Golem.ATTACK_KICK
		and g2.attack_value(g2._choose_attack()) > g2.attack_value(Golem.ATTACK_KICK),
		"one building plus two enemies beside the lane: a ground attack does more than the kick")
	_free_world(w2)
	_free_world(w)


## Trefferzonen (Nutzervorgabe 2026-11-15):
##  * Der Koerperradius waechst mit dem Koerper, auch nach Stufe 7.
##  * HANDSCHLAG: Kreis um die Haende plus der VORDERE Halbkreis des Koerpers.
##    Hinter ihr, an den Fersen, trifft nur, was der Kreis der Haende erreicht.
##  * TRITT: nur die Schneise. Sie laeuft durch den ganzen Koerperkreis, wird dort
##    aber nicht auf den Koerper verbreitert.
func test_hit_zones_slam_front_half_of_the_body_kick_lane_only() -> void:
	var w: Dictionary = _make_world()
	var g: Golem = _golem(w, 0, Vector3(50, 5, 50))
	g.facing = Vector3(0, 0, 1)
	var forward: Vector3 = Vector3(0, 0, 1)
	var right: Vector3 = Vector3(-1, 0, 0)
	_level_to(g, 7)
	check_near(g.trample_radius(), Balance.GOLEM_BODY_HALF_WIDTH * g.size_factor(),
		"level 7: the body radius is the body box times the size")
	_grow_to_the_end(g)
	var body: float = g.trample_radius()
	check_near(body, Balance.GOLEM_BODY_HALF_WIDTH * g.size_factor(),
		"and it keeps growing with the body beyond level 7 (%.1f m at 100 m)" % body)
	var r: float = g.reach_factor()
	# The hands come down limb_factor() x 1,2 m ahead; since 2026-11-18 the circle around them
	# grows with the body from 30 m on and reaches a little behind her middle at 80 m.
	var hands: float = Balance.GOLEM_SLAM_FORWARD * g.limb_factor()
	var slam_near: float = hands - g.slam_radius()
	var heel_at: float = minf(-0.5, slam_near - 0.5)
	check(-heel_at < body, "(behind the circle of the hands, still under her body: %.1f m)" % heel_at)
	var at: Callable = func(along: float, side: float) -> Vector3:
		return g.position + forward * along + right * side
	# SLAM
	check(not g._in_hit_zone(Golem.ATTACK_SLAM, at.call(1.0, body - 0.5), forward, right),
		"slam: the front half of her body circle no longer counts (2026-11-18), only the hands' circle")
	check(g._in_hit_zone(Golem.ATTACK_SLAM, at.call(hands + g.slam_radius() - 0.2, 0.0), forward, right)
		and not g._in_hit_zone(Golem.ATTACK_SLAM, at.call(hands + g.slam_radius() + 0.5, 0.0), forward, right),
		"slam: ahead as far as the circle of the hands reaches (%.1f m)" % (hands + g.slam_radius()))
	check(not g._in_hit_zone(Golem.ATTACK_SLAM, at.call(heel_at, 0.0), forward, right),
		"slam: at her heels, beyond that circle, nothing is struck although it is under her body")
	check(not g._in_hit_zone(Golem.ATTACK_SLAM, at.call(-1.0, body - 0.5), forward, right),
		"slam: the BACK half of the body circle is not added")
	# KICK
	var half: float = float(Golem.stand_attack(Golem.ATTACK_KICK)["area"]) * 0.5 * r
	g.kick_side = 1.0
	var mid: float = g.kick_leg_offset()   # the right leg's lane
	check(g._in_hit_zone(Golem.ATTACK_KICK, at.call(0.0, mid + half - 0.1), forward, right)
		and not g._in_hit_zone(Golem.ATTACK_KICK, at.call(0.0, mid + half + 0.5), forward, right),
		"kick: only the lane counts, also at the body — it is not widened to the body circle")
	check(g._in_hit_zone(Golem.ATTACK_KICK, at.call(body - 0.2, 0.0), forward, right)
		and g._in_hit_zone(Golem.ATTACK_KICK, at.call(-(body - 0.2), 0.0), forward, right),
		"kick: the lane runs through the whole body circle, ahead and behind")
	var lane: Vector2 = g._kick_extent()
	check_near(lane.x, Balance.GOLEM_KICK_LENGTH * g.kick_limb_factor() * g.kick_front_share(),
		"kick: the lane is as long as her leg reaches, from 30 m to the toe of the clip")
	check(lane.x > body and g._in_hit_zone(Golem.ATTACK_KICK, at.call(lane.x - 0.2, 0.0), forward, right)
		and not g._in_hit_zone(Golem.ATTACK_KICK, at.call(lane.x + 0.5, 0.0), forward, right),
		"kick: and ends there (%.1f m ahead)" % lane.x)
	# In play, at level 7: nobody behind her heels is hurt by the slam.
	var w2: Dictionary = _make_world()
	var g2: Golem = _golem(w2, 0, Vector3(50, 5, 50))
	g2.facing = Vector3(0, 0, 1)
	_level_to(g2, 7)
	var back7: float = g2.slam_radius() \
		- Balance.GOLEM_SLAM_FORWARD * g2.limb_factor()
	check(g2.trample_radius() > back7 + 0.2, "level 7: her body reaches further back than the slam circle")
	var heel: Unit = _spawn(w2, BRAVE_SCENE, 1, Vector3(50, 5, 50.0 - (back7 + 0.2)))
	var front: Unit = _spawn(w2, BRAVE_SCENE, 1, Vector3(50, 5, 52.0))
	for u in [heel, front]:
		u.max_health = 100000
		u.health = 100000
	g2._smash()
	check(front.health < 100000 and heel.health == 100000,
		"the slam hits in front and spares the enemy at her heels")
	g2._kick()
	check(heel.health < 100000, "the kick's backswing lane does reach him")
	_free_world(w2)
	_free_world(w)


## Zielobergrenze: je Schadenstick trifft der Golem hoechstens so viele Ziele, wie
## seine Stufe erlaubt (5, 6, 6, 6, 7, 8, 8, 8; nach Stufe 7 jeder
## Wachstumsschritt eines mehr). Einheiten vor Gebaeuden; das Angriffsziel immer.
func test_target_cap_limits_every_damage_tick() -> void:
	check(Balance.GOLEM_MAX_TARGETS == ([5, 6, 6, 6, 7, 8, 8, 8] as Array[int]),
		"targets per level 0-7: 5, 6, 6, 6, 7, 8, 8, 8")
	check(Golem.max_targets_for(7, 1) == 9 and Golem.max_targets_for(7, 2) == 11
		and Golem.max_targets_for(7, 3) == 12
		and Golem.max_targets_for(7, Golem.max_growth_steps() - 1) == 38
		and Golem.max_targets_for(7, Golem.max_growth_steps()) == 39,
		"beyond level 7 every growth step adds 1,5, summed and rounded down (user spec 2026-11-23), no extra at 80 m (%d at 80 m)"
			% Golem.max_targets_for(7, Golem.max_growth_steps()))
	# --- slam into a crowd: 5 of 9, the attack target among them -----------------
	var w: Dictionary = _make_world()
	var g: Golem = _golem(w, 0, Vector3(50, 5, 50))
	g.facing = Vector3(0, 0, 1)
	var crowd: Array = []
	for i in range(8):
		var ang: float = TAU * float(i) / 8.0
		crowd.append(_spawn(w, BRAVE_SCENE, 1,
			Vector3(50.0 + cos(ang) * 0.9, 5, 51.2 + sin(ang) * 0.9)))
	var target: Unit = _spawn(w, BRAVE_SCENE, 1, Vector3(50.0, 5, 53.6))   # the farthest one
	crowd.append(target)
	for u in crowd:
		u.max_health = 100000
		u.health = 100000
	check(g._victims(Golem.ATTACK_SLAM).size() == 9, "nine enemies stand in the slam's area")
	g._begin_attack(target)
	g._smash()
	var hit: int = 0
	for u in crowd:
		if u.health < 100000:
			hit += 1
	check(hit == 5 and g.max_targets() == 5, "level 0 strikes exactly 5 of them (struck %d)" % hit)
	check(target.health < 100000, "the unit she is attacking is always among them, though it stands farthest")
	_free_world(w)
	# --- units before buildings; the building she attacks always -------------------
	var w2: Dictionary = _make_world()
	var g2: Golem = _golem(w2, 0, Vector3(50, 5, 50))
	g2.facing = Vector3(0, 0, 1)
	var hut: Building = w2.bm.place(HUT_SCENE, w2.t1, Vector2i(48, 53), 0, true)
	var braves: Array = []
	for i in range(6):
		var b: Unit = _spawn(w2, BRAVE_SCENE, 1, Vector3(49.0 + 0.4 * float(i), 5, 51.0 + 0.2 * float(i % 3)))
		b.max_health = 100000
		b.health = 100000
		braves.append(b)
	g2._smash()
	var hit2: int = 0
	for b in braves:
		if b.health < 100000:
			hit2 += 1
	check(hit2 == 5 and hut.destruction_stage() == 0,
		"six enemies and a hut: the 5 slots go to units, the hut is spared (units before buildings)")
	_free_world(w2)
	# (a fresh world: the first slam threw some of them out of the area)
	var w4: Dictionary = _make_world()
	var g4: Golem = _golem(w4, 0, Vector3(50, 5, 50))
	g4.facing = Vector3(0, 0, 1)
	var hut4: Building = w4.bm.place(HUT_SCENE, w4.t1, Vector2i(48, 53), 0, true)
	var braves4: Array = []
	for i in range(6):
		var b4: Unit = _spawn(w4, BRAVE_SCENE, 1, Vector3(49.0 + 0.4 * float(i), 5, 51.0 + 0.2 * float(i % 3)))
		b4.max_health = 100000
		b4.health = 100000
		braves4.append(b4)
	g4.order_attack_building(hut4)
	g4._smash()
	var hit4: int = 0
	for b4 in braves4:
		if b4.health < 100000:
			hit4 += 1
	check(hut4.health < hut4.max_health and hit4 == 4,
		"attacking the hut: it is always struck and takes one slot, 4 units fill the rest (struck %d)" % hit4)
	_free_world(w4)
	# --- trampling: at most max_targets per second -----------------------------------
	var w3: Dictionary = _make_world()
	var g3: Golem = _golem(w3, 0, Vector3(50, 5, 50))
	_level_to(g3, 1)
	var under: Array = []
	for i in range(10):
		var ang3: float = TAU * float(i) / 10.0
		var u3: Unit = _spawn(w3, BRAVE_SCENE, 1, Vector3(50.0 + cos(ang3) * 0.5, 5, 50.0 + sin(ang3) * 0.5))
		u3.max_health = 100000
		u3.health = 100000
		under.append(u3)
	var step: Vector3 = Vector3(0.4, 0, 0)
	var count_hit: Callable = func() -> int:
		var n: int = 0
		for u4 in under:
			if u4.health < 100000:
				n += 1
		return n
	g3._tick_pos = g3.position - step
	g3._tick_trample(TICK)
	check(count_hit.call() == 6 and g3.max_targets() == 6, "level 1 tramples 6 of the 10 under her (%d)" % count_hit.call())
	g3._tick_pos = g3.position - step
	g3._tick_trample(TICK)
	check(count_hit.call() == 6, "and no more in the same second")
	for i in range(int(Balance.GOLEM_TRAMPLE_INTERVAL / TICK) + 1):
		g3._tick_pos = g3.position
		g3._tick_trample(TICK)
	g3._tick_pos = g3.position - step
	g3._tick_trample(TICK)
	var lost: int = 0
	for u5 in under:
		lost += 100000 - u5.health
	check(lost == 12 * g3.trample_damage(),
		"a second later the next 6 hits fall — 12 in all, never more than 6 per second (%d)"
			% [lost / g3.trample_damage()])
	_free_world(w3)


## Ab Stufe 7 treffen Angriffe und Trampeln auch fremde Bodenfahrzeuge, mit deren
## eigenen Schadensstufen: Katapult sofort zerstoert, Feuerramme drei Leben.
func test_giant_wrecks_foreign_vehicles_by_their_own_damage_steps() -> void:
	var w: Dictionary = _make_world()
	var g: Golem = _golem(w, 0, Vector3(50, 5, 50))
	g.facing = Vector3(0, 0, 1)
	var catapult: Unit = _spawn(w, CATAPULT_SCENE, 1, Vector3(50, 5, 53))
	var own: Unit = _spawn(w, CATAPULT_SCENE, 0, Vector3(50.5, 5, 55))
	_level_to(g, 6)
	g._kick()
	check(catapult.state != Unit.State.DEAD, "a level-6 golem's kick does nothing to a vehicle")
	_level_to(g, 7)
	check(g.crushes_vehicle(catapult) and not g.crushes_vehicle(own),
		"the giant wrecks foreign vehicles, never those under his own flag")
	var kills: int = g.kills
	g._kick()
	check(catapult.state == Unit.State.DEAD, "one kick destroys the catapult at once")
	check(own.state != Unit.State.DEAD, "the own catapult in the same lane is spared")
	check(g.kills == kills + 1, "a wrecked vehicle counts as one kill")
	var ram: FireRam = _spawn(w, FIRE_RAM_SCENE, 1, Vector3(50, 5, 54)) as FireRam
	var blows: int = 0
	while ram.state != Unit.State.DEAD and blows < 10:
		g._kick()
		blows += 1
	check(blows == Balance.FIRERAM_FIRE_LIVES, "the fire ram takes %d blows (took %d)"
		% [Balance.FIRERAM_FIRE_LIVES, blows])
	# Trampling: the catapult under his feet is gone at once, the ram loses one
	# life every GOLEM_TRAMPLE_BUILDING_INTERVAL — only while he walks.
	var cat2: Unit = _spawn(w, CATAPULT_SCENE, 1, Vector3(51, 5, 50))
	var ram2: FireRam = _spawn(w, FIRE_RAM_SCENE, 1, Vector3(49, 5, 50)) as FireRam
	var step: Vector3 = Vector3(0.4, 0, 0)
	g._tick_pos = g.position
	g._tick_trample(TICK)
	check(cat2.state != Unit.State.DEAD, "standing still he tramples no vehicle")
	g._tick_pos = g.position - step
	g._tick_trample(TICK)
	check(cat2.state == Unit.State.DEAD, "walking over the catapult wrecks it")
	check(ram2.state != Unit.State.DEAD and ram2._fire_hits == 1, "the ram under him lost one life")
	g._tick_pos = g.position - step
	g._tick_trample(TICK)
	check(ram2._fire_hits == 1, "not again inside the 2-s interval")
	_free_world(w)


# --- Haltung: stehend / gebueckt (2026-11-16) ---------------------------------------------

## Drei feindliche Huetten in der Handschlag-Flaeche des Golems an (50, 50.8);
## zurueck kommt die vordere (das Angriffsziel).
func _three_huts(w: Dictionary) -> Building:
	w.bm.place(HUT_SCENE, w.t1, Vector2i(51, 48), 0, true)
	w.bm.place(HUT_SCENE, w.t1, Vector2i(45, 48), 0, true)
	return w.bm.place(HUT_SCENE, w.t1, Vector2i(48, 53), 0, true)


## Der Golem steht oder ist gebueckt. Bodenangriffe schlaegt er gebueckt: aus dem
## Stand muss er sich erst buecken (0,4 s), danach kommt der Handschlag nach
## 0,35 s und alle 1,25 s wieder — statt 0,8 s Ausholen im 1,8-s-Takt.
func test_stance_crouching_makes_the_ground_attacks_faster() -> void:
	var w: Dictionary = _make_world()
	var g: Golem = _golem(w, 0, Vector3(50, 5, 50.8))
	g.facing = Vector3(0, 0, 1)
	g.stomp_enabled = false   # the plain stance change is tested here; with the stomp she would jump into the crouch
	# Foes of 30 HP beside the kick's lanes, in the slam's circle: the quick slam (no overkill) wins —
	# since 2026-11-18 buildings no longer make the case (they take hit points now).
	var crowd: Array = []
	for i in range(5):   # five: the slam's cap (with six the drum's bigger cap would win)
		var side: float = 1.0 if i % 2 == 0 else -1.0
		crowd.append(_foe(w, 50.0 + side * (1.6 + 0.3 * float(i / 2)), 52.2 + 0.2 * float(i / 2), 30))
	var front: Unit = crowd[0]
	check(g.stance == Golem.STANCE_STAND and Golem.stance_for(Golem.ATTACK_SLAM) == Golem.STANCE_CROUCH
		and Golem.stance_for(Golem.ATTACK_DRUM) == Golem.STANCE_CROUCH
		and Golem.stance_for(Golem.ATTACK_KICK) == Golem.STANCE_STAND
		and Golem.stance_for(Golem.ATTACK_SWAT) == Golem.STANCE_STAND,
		"she starts standing; slam and drum need the crouch, kick and swat the stand")
	check_near(g.stance_switch_time(), Balance.GOLEM_STANCE_SWITCH_TIME, "level 0 switches in 0,4 s")
	check(Balance.GOLEM_STANCE_SWITCH_TIME == 0.4, "the documented 0,4 s")
	check_near(g.cooldown_for(Golem.ATTACK_SLAM),
		float(Golem.stand_attack(Golem.ATTACK_SLAM)["cooldown"]), "the crouched slam comes back after 1,25 s")
	check(float(Golem.stand_attack(Golem.ATTACK_SLAM)["cooldown"]) == 1.25, "the documented 1,25 s")
	check(g.status_text().contains("Haltung: stehend"), "the panel shows the stance")
	g.order_attack(front)
	var t: float = 0.0
	var bent_at: float = -1.0
	var hits: Array = []
	var left: int = 5 * 30
	var saw_switch_without_attack: bool = false
	for i in range(60):
		_tick_world(w)
		t += TICK
		if g.is_switching_stance() and g._pending_attack == &"":
			saw_switch_without_attack = true
		if bent_at < 0.0 and g.stance == Golem.STANCE_CROUCH:
			bent_at = t
		var now: int = 0
		for u in crowd:
			now += maxi(u.health, 0) if is_instance_valid(u) else 0
		if now < left:
			left = now
			hits.append(t)
		if hits.size() >= 2:
			break
	check(saw_switch_without_attack, "foes in the slam's circle only: she bends down first, without striking yet")
	check(hits.size() >= 2, "then the slams land (%d)" % hits.size())
	if hits.size() >= 2:
		check_near(hits[0] - bent_at, Golem.attack_windup(Golem.ATTACK_SLAM),
			"the first slam lands 0,35 s after she is down (%.2f)" % (hits[0] - bent_at), TICK * 1.5)
		check_near(hits[1] - hits[0], g.cooldown_for(Golem.ATTACK_SLAM),
			"the next one follows after 1,25 s — no bending in between (%.2f)" % (hits[1] - hits[0]), TICK * 1.5)
	check(g.stance == Golem.STANCE_CROUCH and g.status_text().contains("Haltung: gebückt"),
		"she stays crouched between the slams")
	check_near(g._slope_speed(0.0), 0.0, "crouched she cannot walk")
	_free_world(w)


## Zum Laufen muss er stehen: ein Bewegungsbefehl laesst ihn sofort aufstehen
## (auch kurz nach dem Buecken), er laeuft aber erst los, wenn er steht.
func test_stance_she_gets_up_before_she_walks() -> void:
	var w: Dictionary = _make_world()
	var g: Golem = _golem(w, 0, Vector3(50, 5, 50))
	g.facing = Vector3(1, 0, 0)
	g.tick(TICK)
	g.stance = Golem.STANCE_CROUCH
	g._stance_age = 0.0
	var start: Vector3 = g.position
	g.order_move(Vector3(70, 5, 50))
	_tick_world(w)
	check(g.is_switching_stance() and g._stance_target == Golem.STANCE_STAND,
		"a move order gets her up at once, although she only just bent down")
	for i in range(3):
		_tick_world(w)
	check(_flat(g.position, start) < 0.01, "while getting up she does not move")
	for i in range(12):
		_tick_world(w)
	check(g.stance == Golem.STANCE_STAND and _flat(g.position, start) > 1.0,
		"once she stands she walks off (%.1f m)" % _flat(g.position, start))
	_free_world(w)


func _flat(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()


## Haltung und Wahl: der Haltungswechsel kostet in der Rechnung ein Drittel seiner
## Zeit — die aktuelle Haltung hat also einen kleinen Vorteil (Hysterese). Und
## freiwillig wechselt sie fruehestens 3 s nach dem letzten Wechsel; bis dahin
## nimmt sie den besten Angriff ihrer Haltung — ausser sie kann aus ihrer Haltung
## gar nichts treffen.
func test_stance_choice_has_hysteresis_and_a_minimum_time() -> void:
	var w: Dictionary = _make_world()
	var g: Golem = _golem(w, 0, Vector3(50, 5, 50))
	g.facing = Vector3(0, 0, 1)
	# A healthy enemy far down the kick's lane, beyond the slam's circle (it
	# reaches 3,8 m ahead, the lane 4,25 m) — and a weak one beside her in the circle.
	var far: Unit = _foe(w, 50.0, 54.1, 100000)
	var weak: Unit = _foe(w, 51.6, 51.2, 10)
	check(g._victims(Golem.ATTACK_KICK) == ([far] as Array[Unit])
		and g._victims(Golem.ATTACK_SLAM) == ([weak] as Array[Unit]),
		"the kick reaches only the far one, the ground attacks only the weak one")
	g.stance = Golem.STANCE_CROUCH
	check(g.attack_time(Golem.ATTACK_KICK) > g.cooldown_for(Golem.ATTACK_KICK)
		and is_equal_approx(g.attack_time(Golem.ATTACK_DRUM), g.cooldown_for(Golem.ATTACK_DRUM)),
		"crouched the kick carries the cost of getting up, the ground attacks do not")
	check(g._choose_attack() == Golem.ATTACK_KICK, "the kick at the healthy one is worth far more")
	# ... but she has only just bent down: she makes do with a ground attack.
	g._stance_age = 0.5
	g._attack_or_switch()
	check(g._pending_attack == Golem.ATTACK_SLAM and not g.is_switching_stance()
		and g.stance == Golem.STANCE_CROUCH,
		"too early to get up again: she slams the weak one from the crouch (%s)" % g._pending_attack)
	g._pending_attack = &""
	# With NOTHING to strike from the crouch the minimum time does not hold her.
	weak.position = Vector3(90, 5, 90)
	weak._sync_soa_pos()
	g._attack_or_switch()
	check(g.is_switching_stance() and g._stance_target == Golem.STANCE_STAND and g._pending_attack == &"",
		"nothing in reach of the ground attacks: she gets up at once, minimum time or not")
	for i in range(int(g.stance_switch_time() / TICK) + 2):
		g._tick_stance(TICK)
	check(g.stance == Golem.STANCE_STAND and not g.is_switching_stance(), "0,4 s later she stands")
	# The ordinary case: settled in the crouch, the better attack needs the stand.
	weak.position = Vector3(51.6, 5, 51.2)
	weak._sync_soa_pos()
	g.stance = Golem.STANCE_CROUCH
	g._stance_age = Balance.GOLEM_STANCE_MIN_TIME + 0.1
	g._attack_or_switch()
	check(g.is_switching_stance() and g._stance_target == Golem.STANCE_STAND,
		"after 3 s in the crouch she gets up for the kick")
	for i in range(int(g.stance_switch_time() / TICK) + 2):
		g._tick_stance(TICK)
	# And the other way round: standing with a crowd beside the lane, but she only just got up.
	for i in range(3):
		_foe(w, 51.4 + 0.4 * float(i), 51.6, 100000)
	check(Golem.stance_for(g._choose_attack()) == Golem.STANCE_CROUCH,
		"a crowd in the circle: a ground attack would be best")
	g._attack_or_switch()
	check(g._pending_attack == Golem.ATTACK_KICK and g.stance == Golem.STANCE_STAND,
		"but she only just got up: she kicks instead of bending down again")
	_free_world(w)


## Der Wechsel dauert mit der Groesse laenger (Wurzel der Groesse, hoechstens 2 s),
## und der Luftschlag geht nur im Stand.
func test_stance_switch_slows_with_size_and_swats_need_the_stand() -> void:
	var w: Dictionary = _make_world()
	var g: Golem = _golem(w, 0, Vector3(50, 5, 50))
	_level_to(g, 7)
	check_near(g.stance_switch_time(), Balance.GOLEM_STANCE_SWITCH_TIME * sqrt(g.size_factor()),
		"level 7 needs %.2f s to bend down or get up" % g.stance_switch_time())
	var ship: Airship = _crewed_airship(w, 1, Vector3(50, 5, 53))
	g.facing = Vector3(0, 0, 1)
	g.stance = Golem.STANCE_CROUCH
	g._stance_age = 0.0
	g._air_cooldown = 0.0
	g._tick_air_strike(TICK)
	check(g._pending_attack == &"", "crouched she does not strike at the airship above her")
	g.stance = Golem.STANCE_STAND
	g._air_cooldown = 0.0
	g._tick_air_strike(TICK)
	check(g._pending_attack == Golem.ATTACK_SWAT and is_instance_valid(ship), "standing she does")
	_grow_to_the_end(g)
	check(g.stance_switch_time() <= Balance.GOLEM_STANCE_SWITCH_MAX and g.stance_switch_time() > 1.6,
		"the 80-m giant: %.2f s, never more than the 2-s cap" % g.stance_switch_time())
	_free_world(w)


# --- Reichweite mit den Gliedern, Sounds (2026-11-16) --------------------------------------

## Die Reichweite waechst mit den Gliedern: Groessenfaktor hoch 0,83 — so, dass
## bei 100 m 60 % des koerperproportionalen Werts herauskommen (38 m statt 63 m;
## vorher 9,9 m). Die Schneise ist so lang, die Haende landen so weit vorn; die
## GROESSE der Flaechen bleibt beim langsamen Wachstum.
func test_reach_grows_with_the_limbs() -> void:
	var w: Dictionary = _make_world()
	var g: Golem = _golem(w, 0, Vector3(50, 5, 50))
	check_near(g.limb_factor(), 1.0, "a fresh golem: limb factor 1")
	check_near(g.reach(), Balance.GOLEM_REACH, "and the base reach of 3 m")
	check(Golem.limb_exponent() > 0.82 and Golem.limb_exponent() < 0.85,
		"the exponent is about 0,83 (%.3f)" % Golem.limb_exponent())
	_level_to(g, 6)
	check(g.reach() > 7.8 and g.reach() < 8.0, "level 6: %.1f m (was 5,3)" % g.reach())
	_level_to(g, 7)
	check(g.reach() > 9.2 and g.reach() < 9.3, "level 7: %.1f m (was 6,6)" % g.reach())
	check_near(g.limb_factor() - 1.0, (pow(g.size_factor(), Golem.limb_exponent()) - 1.0) * 1.1,
		"the gain over a fresh golem is 10 percent more than the plain power law gives", 0.0005)
	check(Balance.GOLEM_LIMB_GROWTH_BONUS == 1.1, "the documented 10 percent")
	check_near(g._kick_extent().x, Balance.GOLEM_KICK_LENGTH * g.kick_limb_factor(),
		"the kick's lane follows its own, slightly slower factor", 0.001)
	# Whatever stands at the edge of her reach, straight ahead, the kick can strike.
	var forward: Vector3 = Vector3(0, 0, 1)
	var right: Vector3 = Vector3(-1, 0, 0)
	g.facing = forward
	check(g._in_hit_zone(Golem.ATTACK_KICK, g.position + forward * g.reach(), forward, right),
		"a target at the edge of the reach lies in the kick's lane")
	check_near(float(Golem.stand_attack(Golem.ATTACK_KICK)["area"]) * g.reach_factor(), 1.8 * Golem.reach_factor_for(7),
		"the lane's WIDTH still follows the slow area growth", 0.001)
	_grow_to_the_end(g)
	check_near(g.limb_factor(), Balance.GOLEM_BODY_LIMB_FACTOR_AT_ANCHOR * g.body_anchor_ratio(),
		"at 80 m: limb factor %.1f, grown with the body from 30 m (2026-11-18)" % g.limb_factor())
	# The curve keeps its anchor at the old 100 m (user spec 2026-11-17): levels 1-6 unchanged.
	var anchor: float = Golem.limb_anchor_size()
	check_near(pow(anchor, Golem.limb_exponent()), Balance.GOLEM_LIMB_SHARE_AT_MAX * anchor,
		"the power law alone gives 60 percent of a body-proportional growth at 100 m", 0.01)
	check(g.reach() > 39.7 and g.reach() < 40.1, "the reach at 80 m is %.1f m (34,5 m before 2026-11-18)" % g.reach())
	check(g.aggro_radius() > g.reach(), "still inside her aggro radius")
	_free_world(w)


## Eigene Sounds: Anwahl und Befehle (UI) und je Angriff ein eigener Aufschlag.
func test_golem_has_its_own_sound_keys() -> void:
	check(SelectionManager.voice_key("select", false, true) == &"select_golem"
		and SelectionManager.voice_key("move", false, true) == &"move_golem",
		"a golem in the selection answers with select_golem / move_golem")
	check(SelectionManager.voice_key("select", true, true) == &"select_shaman",
		"the shaman in the group still overrides")
	check(SelectionManager.voice_key("select", false, false) == &"select_unit"
		and SelectionManager.voice_key("move", false, false) == &"move_unit",
		"without a golem (or without its sound file) the general sound plays")
	check(Golem.strike_sfx_key(Golem.ATTACK_KICK) == &"golem_kick"
		and Golem.strike_sfx_key(Golem.ATTACK_SLAM) == &"golem_slam"
		and Golem.strike_sfx_key(Golem.ATTACK_DRUM) == &"golem_drum"
		and Golem.strike_sfx_key(Golem.ATTACK_SWAT) == &"golem_swat",
		"every attack has its own impact sound")
	check(Golem.strike_sfx_key(&"something") == &"golem_strike", "anything else keeps the common strike sound")


# --- Sound-Kategorien und Schritte (Nutzervorgabe 2026-12-05) -------------------------------

## Jeder Angriff, auch jeder Sitzangriff, hat seinen eigenen Sound; fehlt dessen Datei, spielt
## der seiner Kategorie (Tritt, Handschlag, Stampfer, Wischer), zuletzt golem_strike.
func test_strike_sounds_fall_back_on_their_category() -> void:
	var want: Dictionary = {
		Golem.ATTACK_KICK: [&"golem_kick"],
		Golem.ATTACK_SWAT: [&"golem_swat", &"golem_kick"],
		Golem.ATTACK_SLAM: [&"golem_slam"],
		Golem.ATTACK_DRUM: [&"golem_drum", &"golem_slam"],
		GolemSitCombat.HAND_SLAM_L: [&"golem_sit_hand_slam", &"golem_slam"],
		GolemSitCombat.HAND_SLAM_R: [&"golem_sit_hand_slam", &"golem_slam"],
		GolemSitCombat.CLAP: [&"golem_sit_clap", &"golem_slam"],
		Golem.ATTACK_STOMP: [&"golem_stomp"],
		GolemSitCombat.STOMP_L: [&"golem_sit_stomp", &"golem_stomp"],
		GolemSitCombat.STOMP_R: [&"golem_sit_stomp", &"golem_stomp"],
		GolemSitCombat.DOUBLE_STOMP: [&"golem_sit_double_stomp", &"golem_stomp"],
		GolemSitCombat.HOP: [&"golem_sit_hop", &"golem_stomp"],
		GolemSitCombat.WIPE_L: [&"golem_sit_wipe"],
		GolemSitCombat.WIPE_R: [&"golem_sit_wipe"],
		GolemSitCombat.KICK_L: [&"golem_sit_kick", &"golem_sit_wipe"],
		GolemSitCombat.KICK_R: [&"golem_sit_kick", &"golem_sit_wipe"],
		GolemSitCombat.GROW: [&"golem_sit_kick", &"golem_sit_wipe"],
	}
	for kind in want:
		var expected: Array = (want[kind] as Array).duplicate()
		expected.append(&"golem_strike")
		var got: Array = Golem.strike_sfx_chain(kind)
		check(got == expected, "%s: %s (got %s)" % [kind, expected, got])
	for kind in GolemSitCombat.KINDS:
		check(want.has(kind), "every sit attack has its sound: %s" % kind)
	var chain: Array[StringName] = Golem.strike_sfx_chain(GolemSitCombat.HAND_SLAM_L)
	check(Golem.pick_sfx(chain, _knows([&"golem_sit_hand_slam", &"golem_slam"])) == &"golem_sit_hand_slam",
		"its own file wins")
	check(Golem.pick_sfx(chain, _knows([&"golem_slam", &"golem_strike"])) == &"golem_slam", "else its category")
	check(Golem.pick_sfx(chain, _knows([&"golem_strike"])) == &"golem_strike", "else the common strike")
	check(Golem.pick_sfx(chain, _knows([])) == &"", "no file at all: silent")


func _knows(keys: Array) -> Callable:
	return func(k: StringName) -> bool: return keys.has(k)


## Lautstaerke der Schritte nach der Hoehe: unter 30 m stumm, linear bis 80 m auf 1, nicht hoeher.
func test_step_volume_grows_with_her_height() -> void:
	check_near(GolemSteps.volume(Balance.GOLEM_HEIGHT), 0.0, "at summoning size: silent")
	check_near(GolemSteps.volume(29.9), 0.0, "below 30 m: silent")
	check_near(GolemSteps.volume(30.0), 0.0, "at 30 m it starts from 0")
	check_near(GolemSteps.volume(55.0), 0.5, "halfway at 55 m")
	check_near(GolemSteps.volume(80.0), 1.0, "full at 80 m")
	check_near(GolemSteps.volume(120.0), 1.0, "and no louder above")


## Aufsetzer aus einer Hoehenkurve: einer je Senken, Wackler am Boden zaehlen nicht doppelt; Hand und Fuss
## zugleich (Trab) klingen als einer; die Wiedergabe laeuft vorwaerts, rueckwaerts und ueber das Ende.
func test_step_touchdowns_from_a_curve() -> void:
	var ys: PackedFloat32Array = PackedFloat32Array()
	for i in range(100):
		ys.append(0.5 + 0.5 * cos(TAU * (float(i) / 100.0 - 0.75)))   # lowest at 0.25
	ys[41] = 0.05   # a wobble: back near the ground before the limb was lifted again
	var t: Array = GolemSteps.touchdowns(ys)
	check(t.size() == 1, "one touchdown per dip (got %s)" % [t])
	check(t.size() == 1 and float(t[0]) > 0.1 and float(t[0]) < 0.25, "on the way down (%s)" % [t])
	var merged: Array = GolemSteps.merge([{"phase": 0.32, "hand": true}, {"phase": 0.34, "hand": false},
		{"phase": 0.82, "hand": true}, {"phase": 0.98, "hand": false}, {"phase": 0.99, "hand": true}])
	check(merged.size() == 3 and not merged[0].hand and merged[1].hand and not merged[2].hand,
		"hand and foot together sound once, as the foot (%s)" % [merged])
	var wrap: Array = GolemSteps.merge([{"phase": 0.01, "hand": true}, {"phase": 0.5, "hand": false},
		{"phase": 0.99, "hand": false}])
	check(wrap.size() == 2 and not wrap[0].hand, "also over the loop's end (%s)" % [wrap])
	check(GolemSteps.crossed(0.4, 0.6, 0.49, true) and not GolemSteps.crossed(0.5, 0.6, 0.49, true),
		"forward: only what the frame went over")
	check(GolemSteps.crossed(0.95, 0.05, 0.99, true) and GolemSteps.crossed(0.95, 0.05, 0.01, true),
		"over the loop's end")
	check(GolemSteps.crossed(0.6, 0.4, 0.49, false) and not GolemSteps.crossed(0.6, 0.4, 0.49, true),
		"backward (the crab walk head first)")
	check(not GolemSteps.crossed(0.3, 0.3, 0.3, true), "standing still: nothing")


class FakeAudio extends Node:
	var known: Array = []
	var played: Array = []

	func has_sfx(name: StringName) -> bool:
		return known.has(name)

	func play_sfx(name: StringName, _pos: Vector3, _interval: int = 0, _prio: int = 0, volume: float = 1.0,
			pitch: float = 1.0) -> void:
		played.append([name, volume, pitch])


# --- Golems untereinander, Ausholzeit des Handschlags, Tritt-Obergrenze (2026-11-16) -------

## Golems koennen nicht ineinander stehen: zwei halten die Summe ihrer
## Koerperradien Abstand, der kleinere weicht staerker aus. Mit normalen
## Einheiten kollidieren sie ab Stufe 1 weiterhin nicht.
func test_golems_do_not_stand_inside_one_another() -> void:
	var w: Dictionary = _make_world()
	var a: Golem = _golem(w, 0, Vector3(50, 5, 50))
	var b: Golem = _golem(w, 0, Vector3(50.4, 5, 50))
	_level_to(a, 1)
	_level_to(b, 1)
	check(a.ignores_unit_collision() and b.ignores_unit_collision(),
		"from level 1 on both ignore the ordinary unit collision")
	var need: float = (a.trample_radius() + b.trample_radius()) * Balance.GOLEM_BODY_GAP
	check(_flat(a.position, b.position) < need, "they start overlapping (0,4 m apart, %.2f m needed)" % need)
	for i in range(40):
		_tick_world(w)
	check(_flat(a.position, b.position) >= need - 0.02,
		"after a moment they stand the sum of their body radii apart (%.2f m)" % _flat(a.position, b.position))
	check(a.position.x < 49.8 and b.position.x > 50.6,
		"two golems of the same size both give way (%.2f and %.2f)" % [a.position.x, b.position.x])
	# A giant and a fresh golem, enemy tribes: the small one gives way.
	var big: Golem = _golem(w, 0, Vector3(20, 5, 20))
	_level_to(big, 7)
	var small: Golem = _golem(w, 1, Vector3(21, 5, 20))
	var big_start: Vector3 = big.position
	var small_start: Vector3 = small.position
	var need2: float = big._golem_need(small)   # (knee high: only her legs count, 2026-11-18)
	for i in range(80):
		big._tick_golem_separation(TICK)
		small._tick_golem_separation(TICK)
	check(_flat(big.position, small.position) >= need2 - 0.02,
		"a giant and a fresh golem of another tribe separate too (%.1f m apart)" % _flat(big.position, small.position))
	check(_flat(small.position, small_start) > _flat(big.position, big_start) * 3.0,
		"the smaller body yields far more (%.2f m against %.2f m)"
			% [_flat(small.position, small_start), _flat(big.position, big_start)])
	# An ordinary enemy unit inside a level-1 golem is not pushed out, and does not push.
	var foe: Unit = _foe(w, 80.0, 80.0, 100000)
	var solo: Golem = _golem(w, 0, Vector3(80.2, 5, 80))
	_level_to(solo, 1)
	var solo_start: Vector3 = solo.position
	solo._tick_golem_separation(TICK)
	check(_flat(solo.position, solo_start) < 0.001 and is_instance_valid(foe),
		"ordinary units do not take part in this")
	_free_world(w)


## Buecken und Aufstehen dauern 0,4 s bei Startgroesse und wachsen mit der Wurzel
## der Groesse; der Handschlag holt aus der gebueckten Haltung 0,35 s aus. Aus dem
## Stand landet der erste Handschlag also nach 0,75 s.
func test_bending_takes_four_tenths_and_the_slam_winds_up_035() -> void:
	var w: Dictionary = _make_world()
	var g: Golem = _golem(w, 0, Vector3(50, 5, 50))
	check_near(g.stance_switch_time(), 0.4, "level 0: bending down takes 0,4 s")
	check_near(Golem.attack_windup(Golem.ATTACK_SLAM), 0.35, "the slam's impact lies 0,35 s into its 0,9-s clip")
	# Since 2026-11-19 the clip fills the slam's 1,25 s: the impact at 0,35 / 0,9 of it.
	var slam_windup: float = 1.25 * 0.35 / 0.9
	check_near(g.current_windup(Golem.ATTACK_SLAM), slam_windup, "level 0: the slam lands 0,49 s after its start")
	check_near(g.stance_switch_time() + g.current_windup(Golem.ATTACK_SLAM), 0.4 + slam_windup,
		"from the stand the first slam lands after 0,89 s")
	g._wind_up(Golem.ATTACK_SLAM)
	check_near(g._pending_time, slam_windup, "winding up sets the 0,49 s")
	_level_to(g, 6)
	check(g.stance_switch_time() > 0.68 and g.stance_switch_time() < 0.70,
		"level 6: %.2f s (0,4 x root of the size)" % g.stance_switch_time())
	_level_to(g, 7)
	check(g.stance_switch_time() > 0.75 and g.stance_switch_time() < 0.77, "level 7: %.2f s" % g.stance_switch_time())
	_grow_to_the_end(g)
	check(g.stance_switch_time() > 1.63 and g.stance_switch_time() < 1.66,
		"80 m: %.2f s (below the 2-s cap)" % g.stance_switch_time())
	_free_world(w)


## Der Tritt trifft 40 % weniger Ziele als die Grundzahl (abgerundet): Stufe 0
## 3 statt 5. (Bis 2026-11-16: eines weniger.)
func test_kick_strikes_forty_percent_fewer_targets() -> void:
	var w: Dictionary = _make_world()
	var g: Golem = _golem(w, 0, Vector3(50, 5, 50))
	g.facing = Vector3(0, 0, 1)
	check(g.max_targets_of(Golem.ATTACK_KICK) == 3 and g.max_targets_of(Golem.ATTACK_SLAM) == 5
		and g.max_targets_of(Golem.ATTACK_DRUM) == 6 and g.max_targets() == 5,
		"level 0: the kick strikes 3, the slam 5, the drum 6")
	var lane: Array = []
	for i in range(6):
		lane.append(_foe(w, 50.0 + (0.3 if i % 2 == 0 else -0.3), 50.8 + 0.5 * float(i), 100000))
	check(g._victims(Golem.ATTACK_KICK).size() == 6, "six enemies stand in the kick's lane")
	g._kick()
	var hit: int = 0
	for u in lane:
		if u.health < 100000:
			hit += 1
	check(hit == 3, "the kick strikes exactly three of them (struck %d)" % hit)
	_level_to(g, 7)
	check(g.max_targets_of(Golem.ATTACK_KICK) == 4 and g.max_targets_of(Golem.ATTACK_SLAM) == 8,
		"level 7: 4 against 8")
	_free_world(w)


## Der Radius von Handschlag und Trommeln: bis Stufe 7 das langsame
## Flaechenwachstum (5,8 m), danach gleichmaessig bis 12 m bei 100 m (vorher 8,6 m).
func test_slam_radius_reaches_twelve_metres() -> void:
	var w: Dictionary = _make_world()
	var g: Golem = _golem(w, 0, Vector3(50, 5, 50))
	check_near(g.slam_radius(), Golem.SLAM_RADIUS, "level 0: 2,6 m")
	_level_to(g, 6)
	check_near(g.slam_radius(), Golem.SLAM_RADIUS * Golem.reach_factor_for(6), "level 6: unchanged (4,6 m)")
	_level_to(g, 7)
	var r7: float = g.slam_radius()
	check_near(r7, Golem.SLAM_RADIUS * Golem.reach_factor_for(7), "level 7: unchanged (%.1f m)" % r7)
	for i in range(Golem.kills_for_growth_step(1)):
		g._credit_kill()
	check(g.growth_steps == 1 and g.slam_radius() > r7 * 1.041 and g.slam_radius() < r7 * 1.043,
		"one growth step: about 4,2 percent more (%.3f m)" % g.slam_radius())
	check_near(float(Golem.stand_attack(Golem.ATTACK_KICK)["area"]) * g.reach_factor(), float(Golem.stand_attack(Golem.ATTACK_KICK)["area"]) * Golem.reach_factor_for(7) * 1.019645,
		"the lane's width takes its 1,96 percent", 0.0005)
	_grow_to_the_end(g)
	check_near(g.slam_radius(), Golem.SLAM_RADIUS * Balance.GOLEM_BODY_SLAM_SCALE_AT_ANCHOR * g.body_anchor_ratio(),
		"at 80 m: with the body from 30 m on, about 18 m (%.1f; 12 m before 2026-11-18)" % g.slam_radius(), 0.001)
	check(Balance.GOLEM_SLAM_RADIUS_AT_MAX == 12.0, "the documented 12 m")
	# In play: an enemy 11 m from where the hands land is struck, one at 13 m is not.
	g.facing = Vector3(0, 0, 1)
	var hands: Vector3 = g.position + Vector3(0, 0, 1) * (Balance.GOLEM_SLAM_FORWARD * g.limb_factor())
	check(g._in_hit_zone(Golem.ATTACK_SLAM, hands + Vector3(11.0, 0, 5.0).normalized() * 17.0, Vector3(0, 0, 1), Vector3(-1, 0, 0))
		and not g._in_hit_zone(Golem.ATTACK_SLAM, hands + Vector3(0, 0, 19.0), Vector3(0, 0, 1), Vector3(-1, 0, 0)),
		"17 m from the hands is inside the circle, 19 m outside")
	_free_world(w)


## Der ausgewachsene Golem (80 m): noch einmal +10 Leben/s Dauerheilung, und die Lebensobergrenze bekommt 120
## dazu (Nutzervorgabe 2026-11-19): 6 + 21 + 21 x 3 + 10 = 100 LP/s, 1000 + 40 + 21 x 40 + 120 = 2000 LP.
func test_full_grown_golem_regenerates_ten_more_and_has_2000_hp() -> void:
	var w: Dictionary = _make_world()
	var g: Golem = _golem(w, 0, Vector3(50, 5, 50))
	_level_to(g, 7)
	while g.growth_steps < Golem.max_growth_steps() - 1:
		g._credit_kill()
	check_near(g.regen_per_second(), 27.0 + 3.0 * float(Golem.max_growth_steps() - 1), "one step before the end: 87 per second")
	check(g.max_health == 1040 + (Golem.max_growth_steps() - 1) * 40 and g.max_health == 1840,
		"and 1840 health (%d)" % g.max_health)
	_grow_to_the_end(g)
	check(g.is_full_size(), "grown to 80 m")
	check_near(g.regen_per_second(), 90.0 + Balance.GOLEM_FULL_SIZE_REGEN, "full-grown: 6 + 21 + 63 + 10 = 100 per second")
	check(g.max_health == 1040 + Golem.max_growth_steps() * 40 + 120 and g.max_health == 2000,
		"the health limit is 2000 (%d)" % g.max_health)
	g.health = 100
	g._tick_level_regen(1.0)
	check(g.health == 200, "one second heals 100")
	_free_world(w)


# --- Strecken beim Wachsen (2026-11-16) ----------------------------------------------------

## Waechst der Golem (Stufenaufstieg oder Wachstumsschritt), streckt er sich
## einmal: 1,0 s (bis 2026-11-16: 0,5 s), in denen er weder angreift noch laeuft. Die laufende
## Angriffsanimation wird vorher zu Ende gespielt, er steht danach und darf
## sofort weitermachen — auch sich sofort wieder buecken.
func test_growing_golem_stretches_for_a_second() -> void:
	var w: Dictionary = _make_world()
	var g: Golem = _golem(w, 0, Vector3(50, 5, 50))
	g.facing = Vector3(0, 0, 1)
	check(not g._stretch_queued and not g.is_stretching(), "a fresh golem owes no stretch")
	check_near(Balance.GOLEM_GROW_TIME, 1.0, "the stretch takes a second")
	check_near(Golem.GROW_CLIP_LENGTH, 1.0, "and so does its clip")
	# She winds up a kick; the kill that lifts her to level 1 lands with it.
	g._wind_up(Golem.ATTACK_KICK)
	var clip_time: float = g._attack_anim_left
	check_near(clip_time, 1.8, "the kick's animation fills its 1,8 s at level 0")
	_level_to(g, 1)
	check(g._stretch_queued and g.level == 1, "the level-up owes a stretch")
	var t: float = 0.0
	var started_at: float = -1.0
	var ended_at: float = -1.0
	var rooted: bool = true
	var no_new_attack: bool = true
	for i in range(40):
		g._tick_pending_attack(TICK)
		g._tick_stretch(TICK)
		t += TICK
		if g.is_stretching() and started_at < 0.0:
			started_at = t
		if g.is_stretching():
			rooted = rooted and is_zero_approx(g._slope_speed(0.0))
			no_new_attack = no_new_attack and not g._begin_stance(Golem.STANCE_CROUCH)
		if started_at >= 0.0 and not g.is_stretching() and ended_at < 0.0:
			ended_at = t
	check(started_at >= clip_time - 0.001 and started_at <= clip_time + TICK * 1.5,
		"the stretch waits for the kick's animation to play out (begins at %.1f s)" % started_at)
	check_near(ended_at - started_at, g.grow_time(),
		"and takes about 1 s at this size (%.2f)" % (ended_at - started_at), TICK * 1.5)
	check(rooted, "while stretching she does not walk")
	check(no_new_attack, "nor does she bend down or strike")
	check(g.stance == Golem.STANCE_STAND and g.stance_settled() and not g._stretch_queued,
		"afterwards she stands and may go on at once — bending down included")
	# While the stretch is still owed she begins no new attack.
	var foe: Unit = _foe(w, 50.0, 51.5, 100000)
	g._stretch_queued = true
	g._attack_or_switch()
	check(g._pending_attack == &"" and is_instance_valid(foe), "an owed stretch goes before the next attack")
	# From the crouch she straightens up with it.
	g.stance = Golem.STANCE_CROUCH
	g._attack_anim_left = 0.0
	g._tick_stretch(TICK)
	check(g.is_stretching() and g.stance == Golem.STANCE_STAND, "crouched, she rises into the stretch")
	for i in range(12):
		g._tick_stretch(TICK)
	g._attack_or_switch()
	check(g._pending_attack == Golem.ATTACK_KICK, "after the stretch the attack follows at once")
	# The growth steps beyond level 7 stretch too.
	var giant: Golem = _golem(w, 0, Vector3(20, 5, 20))
	_level_to(giant, 7)
	giant._stretch_queued = false
	for i in range(Golem.kills_for_growth_step(1)):
		giant._credit_kill()
	check(giant.growth_steps == 1 and giant._stretch_queued, "a growth step beyond level 7 owes a stretch as well")
	_free_world(w)


# --- Sprung (stomp), Zielzahl je Angriff, Trampeln auf Gebaeude (2026-11-16) -----------------

## Zielzahl je Angriff: GOLEM_MAX_TARGETS ist die Grundzahl; der Tritt trifft 40 %
## weniger, das Trommeln ein Viertel mehr, der Sprung doppelt so viele (wie das
## Trampeln: Nutzer 2026-11-16, vorher die Haelfte mehr) —
## abgerundet. Handschlag und Trampeln halten sich an die Grundzahl.
func test_every_attack_has_its_share_of_the_target_count() -> void:
	var w: Dictionary = _make_world()
	var g: Golem = _golem(w, 0, Vector3(50, 5, 50))
	check(Golem.target_percent(Golem.ATTACK_KICK) == 60 and Golem.target_percent(Golem.ATTACK_DRUM) == 125
		and Golem.target_percent(Golem.ATTACK_STOMP) == 200, "kick 60 %, drum 125 %, stomp 200 % of the base count")
	var want: Dictionary = {0: [5, 3, 6, 10], 1: [6, 3, 7, 12], 4: [7, 4, 8, 14], 7: [8, 4, 10, 16]}
	for lv in [0, 1, 4, 7]:
		_level_to(g, lv)
		var got: Array = [g.max_targets_of(Golem.ATTACK_SLAM), g.max_targets_of(Golem.ATTACK_KICK),
			g.max_targets_of(Golem.ATTACK_DRUM), g.max_targets_of(Golem.ATTACK_STOMP)]
		check(got == want[lv] and g.max_targets() == want[lv][0],
			"level %d: slam/kick/drum/stomp %s (want %s), trampling the base %d" % [lv, got, want[lv], g.max_targets()])
	_grow_to_the_end(g)
	check(g.max_targets() == 39 and g.max_targets_of(Golem.ATTACK_KICK) == 23
		and g.max_targets_of(Golem.ATTACK_DRUM) == 48 and g.max_targets_of(Golem.ATTACK_STOMP) == 78,
		"80 m: base 39, kick 23, drum 48, stomp 78 (2026-11-23; before 51 / 30 / 63 / 102)")
	_free_world(w)


## SPRUNG: Schaden rundherum um sie selbst — der Trampelradius und zwei Drittel
## mehr —, doppelt so viel wie ein Trampeltick, niemand wird geworfen; eigene
## Einheiten trifft er nie. Danach ist sie gebueckt.
func test_stomp_strikes_all_around_her_with_twice_the_trample_damage() -> void:
	var w: Dictionary = _make_world()
	var g: Golem = _golem(w, 0, Vector3(50, 5, 50))
	g.facing = Vector3(0, 0, 1)
	check_near(float(Golem.stand_attack(Golem.ATTACK_STOMP)["area"]), 5.0 / 3.0, "two thirds more than the trample radius")
	check_near(g.stomp_radius(), g.trample_radius() * 5.0 / 3.0, "the stomp's radius follows the body (%.2f m)" % g.stomp_radius())
	check(g.attack_damage(Golem.ATTACK_STOMP) == 2 * g.trample_damage() and g.attack_damage(Golem.ATTACK_STOMP) == 4,
		"level 0: twice the trample tick = 4")
	var inside: Array = [_foe(w, 50.0, 51.2, 1000), _foe(w, 50.0, 48.8, 1000), _foe(w, 51.2, 50.0, 1000),
		_foe(w, 48.8, 50.0, 1000)]
	var outside: Array = [_foe(w, 50.0, 51.4, 1000), _foe(w, 48.6, 50.0, 1000)]
	var friend: Unit = _spawn(w, BRAVE_SCENE, 0, Vector3(50.5, 5, 50.5))
	friend.max_health = 1000
	friend.health = 1000
	check(g._victims(Golem.ATTACK_STOMP).size() == 4, "four enemies stand inside 1,29 m — ahead, behind, left and right")
	g._land_attack(Golem.ATTACK_STOMP)
	var all_hit: bool = true
	var none_thrown: bool = true
	for u in inside:
		all_hit = all_hit and u.health == 996
		none_thrown = none_thrown and u.state != Unit.State.THROWN and u.state != Unit.State.ROLL
	check(all_hit, "all four take the 4 damage — the one behind her as well")
	check(none_thrown, "the stomp throws nobody")
	check(outside[0].health == 1000 and outside[1].health == 1000, "1,4 m away is outside")
	check(friend.health == 1000, "own units are never hit")
	check(g.stance == Golem.STANCE_CROUCH and g._stomp_landed, "after the landing she is crouched")
	_level_to(g, 7)
	check(g.attack_damage(Golem.ATTACK_STOMP) == 12, "level 7 (16,9 m): 2 x 6 = 12, no level bonus on top")
	check_near(g.stomp_radius(), Balance.GOLEM_BODY_HALF_WIDTH * g.size_factor() * 5.0 / 3.0, "and the circle grows with the body")
	_free_world(w)


## Der Sprung trifft doppelt so viele Ziele wie die Grundzahl (Stufe 0: 10),
## die naechsten zuerst; Gebaeude in seiner Flaeche verlieren eine Stufe.
func test_stomp_strikes_half_again_as_many_targets_and_buildings() -> void:
	var w: Dictionary = _make_world()
	var g: Golem = _golem(w, 0, Vector3(50, 5, 50))
	g.facing = Vector3(0, 0, 1)
	var ring: Array = []
	for i in range(12):
		var a: float = TAU * float(i) / 12.0
		ring.append(_foe(w, 50.0 + cos(a) * (0.5 + 0.05 * float(i)), 50.0 + sin(a) * (0.5 + 0.05 * float(i)), 1000))
	check(g._victims(Golem.ATTACK_STOMP).size() == 12, "twelve enemies stand inside the stomp's circle")
	g._land_attack(Golem.ATTACK_STOMP)
	var hit: int = 0
	for u in ring:
		if u.health < 1000:
			hit += 1
	check(hit == 10, "the stomp strikes exactly ten of them (struck %d)" % hit)
	check(ring[10].health == 1000 and ring[11].health == 1000, "the two farthest are spared")
	var w2: Dictionary = _make_world()
	var g2: Golem = _golem(w2, 0, Vector3(50, 5, 50))
	g2.facing = Vector3(0, 0, 1)
	var a_hut: Building = w2.bm.place(HUT_SCENE, w2.t1, Vector2i(51, 48), 0, true)
	var b_hut: Building = w2.bm.place(HUT_SCENE, w2.t1, Vector2i(45, 48), 0, true)
	var far_hut: Building = w2.bm.place(HUT_SCENE, w2.t1, Vector2i(48, 56), 0, true)
	check(g2._buildings_in_area(Golem.ATTACK_STOMP).size() == 2, "two huts stand inside the stomp's circle, the third does not")
	var sd: int = Golem.building_damage_for(g2.attack_damage(Golem.ATTACK_STOMP))
	g2._land_attack(Golem.ATTACK_STOMP)
	check(a_hut.max_health - a_hut.health == sd and b_hut.max_health - b_hut.health == sd and far_hut.health == far_hut.max_health,
		"both lose half the stomp's damage in hit points (2026-11-18), the hut farther away nothing")
	_free_world(w2)
	_free_world(w)


## Der Sprung geht nur aus dem Stand. Der Schaden faellt bei der Landung (0,6 s),
## der Clip faengt den Sprung danach in die gebueckte Haltung ab (bis 1,0 s) —
## das gehoert zum Angriff. Steht sie im Kampf und ihr bester Angriff ist ein
## Bodenangriff, bleibt sie unten und schlaegt ohne Haltungswechsel weiter.
func test_stomp_lands_after_the_jump_and_leaves_her_crouched() -> void:
	var w: Dictionary = _make_world()
	var g: Golem = _golem(w, 0, Vector3(50, 5, 50))
	g.facing = Vector3(0, 0, 1)
	check(Golem.stance_for(Golem.ATTACK_STOMP) == Golem.STANCE_STAND and g.can_stomp(), "the stomp is struck standing")
	check_near(Golem.attack_windup(Golem.ATTACK_STOMP), 0.6, "the landing comes 0,6 s after the start")
	check_near(g.cooldown_for(Golem.ATTACK_STOMP), 1.0, "its cooldown is the clip's length (1,0 s)")
	check_near(Golem.clip_length(Golem.ATTACK_STOMP), 1.0, "the clip takes 1,0 s")
	check(Golem.ATTACK_CLIPS.has(Golem.ATTACK_STOMP) and Golem.strike_sfx_key(Golem.ATTACK_STOMP) == &"golem_stomp",
		"it is an attack clip with its own sound")
	g.stance = Golem.STANCE_CROUCH
	check(not g.can_stomp(), "crouched she cannot jump")
	g.stance = Golem.STANCE_STAND
	g._stance_age = 0.0
	check(not g.can_stomp(), "nor right after a stance change")
	g._stance_age = 1000.0
	var foe: Unit = _foe(w, 50.0, 51.0, 100000)
	g._begin_attack(foe)
	g._in_melee = true
	g._wind_up(Golem.ATTACK_STOMP)
	check(g.stance == Golem.STANCE_STAND and g._pending_attack == Golem.ATTACK_STOMP, "she takes off standing")
	check_near(g._attack_anim_left, 1.0, "the whole attack takes 1,0 s")
	check_near(g._attack_cooldown, 1.0, "and the next one may follow right after it")
	var t: float = 0.0
	var hit_at: float = -1.0
	var stood_in_the_air: bool = true
	var got_up_early: bool = false
	for i in range(15):
		if hit_at < 0.0:
			stood_in_the_air = stood_in_the_air and g.stance == Golem.STANCE_STAND
		g._tick_pending_attack(TICK)
		g._tick_stance(TICK)
		g._tick_stretch(TICK)
		t += TICK
		if hit_at < 0.0 and foe.health < 100000:
			hit_at = t
			check(g.stance == Golem.STANCE_CROUCH, "with the landing she is crouched")
		if hit_at >= 0.0 and g.is_switching_stance():
			got_up_early = true
	check_near(hit_at, 0.6, "the damage falls at the landing (%.1f s)" % hit_at, TICK * 1.5)
	check(stood_in_the_air, "until then she counts as standing")
	check(foe.health == 100000 - g.attack_damage(Golem.ATTACK_STOMP), "one landing, one damage tick")
	check(not got_up_early and g.stance == Golem.STANCE_CROUCH and not g._stomp_landed,
		"in the fight, with a ground attack as her best: she stays down")
	check_near(g._slope_speed(0.0), 0.0, "and crouched she is rooted")
	g._attack_or_switch()
	check(g._pending_attack == Golem.ATTACK_DRUM and not g.is_switching_stance(),
		"the ground attack follows without a stance switch")
	_free_world(w)


## Hat sie nach dem Sprung nichts mehr zu schlagen (oder muss sie laufen), richtet
## sie sich sofort wieder auf: das dauert so lange wie ein Haltungswechsel und
## wartet nicht auf die Mindestzeit der Haltung — aber erst, wenn der Clip
## ausgelaufen ist.
func test_stomp_gets_her_up_again_when_nothing_is_left_to_strike() -> void:
	var w: Dictionary = _make_world()
	var g: Golem = _golem(w, 0, Vector3(50, 5, 50))
	g.facing = Vector3(0, 0, 1)
	g._wind_up(Golem.ATTACK_STOMP)
	var t: float = 0.0
	var crouched_at: float = -1.0
	var up_began: float = -1.0
	var stood_at: float = -1.0
	for i in range(30):
		g._tick_pending_attack(TICK)
		g._tick_stance(TICK)
		g._tick_stretch(TICK)
		t += TICK
		if crouched_at < 0.0 and g.stance == Golem.STANCE_CROUCH:
			crouched_at = t
		if up_began < 0.0 and g.is_switching_stance():
			up_began = t
			check(g._stance_target == Golem.STANCE_STAND and not g.stance_settled(),
				"she gets up although the stance has not settled — it belongs to the attack")
		if up_began >= 0.0 and stood_at < 0.0 and g.stance == Golem.STANCE_STAND and not g.is_switching_stance():
			stood_at = t
	check_near(crouched_at, 0.6, "crouched from the landing on (%.1f s)" % crouched_at, TICK * 1.5)
	check(up_began >= 1.0 - 0.001 and up_began <= 1.0 + TICK * 2.5,
		"the getting-up waits for the clip to settle (begins at %.1f s)" % up_began)
	check_near(stood_at - up_began, g.stance_switch_time(),
		"and takes as long as a stance switch (%.2f s)" % (stood_at - up_began), TICK * 1.5)
	_free_world(w)


## Die Wahl mit dem Sprung, als Plan gerechnet (Einleitung + 3 Angriffe, Schaden
## je Sekunde): der Sprung kostet seine Abklingzeit, bringt seinen eigenen
## Schaden und endet gebueckt. Er wird nur erwogen, wenn er selbst etwas trifft.
func test_attack_choice_weighs_the_stomp_as_a_plan() -> void:
	var w: Dictionary = _make_world()
	var g: Golem = _golem(w, 0, Vector3(50, 5, 50))
	g.facing = Vector3(0, 0, 1)
	check_near(g.stomp_plan_value(), 0.0, "nobody around: the stomp is worth nothing")
	# One healthy enemy 3 m ahead: in reach of kick and slam, outside the stomp.
	var far: Unit = _foe(w, 50.0, 53.0, 100000)
	check_near(g.attack_worth(Golem.ATTACK_STOMP), 0.0, "an enemy 3 m ahead is outside the stomp's circle")
	check_near(g.stomp_plan_value(), 0.0, "a stomp that strikes nothing is never weighed — she does not jump just to get down")
	check(g._choose_attack() == Golem.ATTACK_KICK, "so she kicks")
	far.health = 0
	far.state = Unit.State.DEAD
	# Ten weak foes (4 HP) close around her — inside the stomp's circle and the slam's. (Until
	# 2026-11-18 two huts made the case; buildings take hit points now and the stomp's few points
	# hardly scratch them.)
	for i in range(10):
		var a: float = TAU * float(i) / 10.0
		_foe(w, 50.0 + cos(a) * 0.9, 50.0 + sin(a) * 0.9, 4)
	var lead: float = g.attack_worth(Golem.ATTACK_STOMP)
	check_near(lead, 10.0 * float(g.attack_damage(Golem.ATTACK_STOMP)), "the stomp strikes all ten")
	var n: float = float(Balance.GOLEM_STANCE_PLAN_ATTACKS)
	var plan: float = 0.0
	for kind in [Golem.ATTACK_SLAM, Golem.ATTACK_DRUM]:
		plan = maxf(plan, (lead + n * g.attack_worth(kind)) / (maxf(g.cooldown_for(Golem.ATTACK_STOMP), g.turn_time_needed()) + n * g.cooldown_for(kind)))
	check(g.stomp_plan_value() >= plan - 0.0001, "stomp, then three ground attacks: %.1f per second" % plan)
	check_near(g.attack_value(Golem.ATTACK_STOMP), g.stomp_plan_value(), "attack_value reports the plan")
	check(g.stomp_plan_value() > g.attack_value(Golem.ATTACK_SLAM) and g.stomp_plan_value() > g.attack_value(Golem.ATTACK_DRUM),
		"that beats bending down first")
	check(g._choose_attack() == Golem.ATTACK_STOMP, "she opens with the stomp")
	g._stance_age = 0.0
	check(g._choose_attack() != Golem.ATTACK_STOMP, "right after a stance change she does not jump")
	g._stance_age = 1000.0
	g.stomp_enabled = false
	check(g._choose_attack() != Golem.ATTACK_STOMP, "switched off: no stomp")
	g.stomp_enabled = true
	g.stance = Golem.STANCE_CROUCH
	check(g._choose_attack() != Golem.ATTACK_STOMP, "crouched the stomp is not on offer")
	_free_world(w)


## Im Ablauf: zwischen schwachen Feinden oeffnet sie mit dem Sprung, bleibt unten und schlaegt mit einem
## Bodenangriff weiter — ohne einen einzigen Haltungswechsel. (Bis 2026-11-18 mit zwei Huetten.)
func test_stomp_opens_the_assault_and_the_slams_follow_without_a_switch() -> void:
	var w: Dictionary = _make_world()
	var g: Golem = _golem(w, 0, Vector3(50, 5, 50))
	g.facing = Vector3(0, 0, 1)
	var ring: Array = []
	var hp: int = 2 * g.attack_damage(Golem.ATTACK_STOMP)   # (the stomp leaves them half: the slams follow)
	for i in range(10):
		var a: float = TAU * float(i) / 10.0
		ring.append(_foe(w, 50.0 + cos(a) * 0.9, 50.0 + sin(a) * 0.9, hp))
	g.order_attack(ring[0])
	var saw_stomp: bool = false
	var saw_ground: bool = false
	var saw_switch: bool = false
	var hurt_by_stomp: bool = false
	for i in range(70):
		_tick_world(w)
		if g._pending_attack == Golem.ATTACK_STOMP:
			saw_stomp = true
		if g._pending_attack == Golem.ATTACK_SLAM or g._pending_attack == Golem.ATTACK_DRUM:
			saw_ground = true
		if g.is_switching_stance():
			saw_switch = true
		if saw_stomp and not saw_ground and g._pending_attack == &"" and not hurt_by_stomp:
			hurt_by_stomp = true
			for u in ring:
				hurt_by_stomp = hurt_by_stomp and is_instance_valid(u) and u.health < hp
		var alive: int = 0
		for u in ring:
			if is_instance_valid(u) and u.state != Unit.State.DEAD:
				alive += 1
		if alive == 0:
			break
	check(saw_stomp, "she opens with the stomp")
	check(hurt_by_stomp, "its landing hurts all ten")
	check(saw_ground and not saw_switch, "then she strikes from the crouch — no stance switch at all")
	_free_world(w)


## Tritt-Schneise (2026-11-16): bei 100 m 10 % kuerzer als der Gliederfaktor
## allein ergaebe (der Anker bleibt seit 2026-11-17 bei 100 m: bei 80 m knapp 10 %),
## auf Stufe 0 unveraendert; vorn wie hinten.
func test_kick_lane_is_ten_percent_shorter_at_the_top() -> void:
	var w: Dictionary = _make_world()
	var g: Golem = _golem(w, 0, Vector3(50, 5, 50))
	check_near(g.kick_limb_factor(), 1.0, "level 0: unchanged")
	check_near(g._kick_extent().x, Balance.GOLEM_KICK_LENGTH, "4,25 m ahead")
	_level_to(g, 7)
	check(g.kick_limb_factor() < g.limb_factor() and g.kick_limb_factor() > 1.0,
		"level 7: shorter than the limbs alone (%.2f against %.2f)" % [g.kick_limb_factor(), g.limb_factor()])
	_grow_to_the_end(g)
	var top: float = Golem.limb_factor_for(Golem.limb_anchor_size())
	check_near(1.0 + (top - 1.0) * Golem.kick_growth_share(), 0.9 * top, "100 m: 90 percent of the limb factor", 0.0001)
	check_near(g.kick_limb_factor() / g.limb_factor(), Balance.GOLEM_BODY_KICK_LIMB_AT_ANCHOR / Balance.GOLEM_BODY_LIMB_FACTOR_AT_ANCHOR,
		"80 m: the share it has at 31,3 m, both grow with the body (%.4f)" % (g.kick_limb_factor() / g.limb_factor()), 0.0001)
	var lane: Vector2 = g._kick_extent()
	check_near(lane.x, Balance.GOLEM_KICK_LENGTH * g.kick_limb_factor() * g.kick_front_share(), "%.1f m ahead" % lane.x, 0.001)
	check_near(lane.y, Balance.GOLEM_KICK_LENGTH * Balance.GOLEM_KICK_BACK_SHARE * g.kick_limb_factor() * g.kick_back_share(),
		"%.1f m behind" % lane.y, 0.001)
	check(lane.x > g.reach(), "still longer than her reach (%.1f m)" % g.reach())
	_free_world(w)


## Trommeln (2026-11-16): sein Kreis ist auf allen Stufen 10 % groesser als der
## des Handschlags, um denselben Mittelpunkt.
func test_drum_circle_is_ten_percent_larger_than_the_slam() -> void:
	var w: Dictionary = _make_world()
	var g: Golem = _golem(w, 0, Vector3(50, 5, 50))
	g.facing = Vector3(0, 0, 1)
	g.snap_heading()
	var forward: Vector3 = Vector3(0, 0, 1)
	var right: Vector3 = Vector3(-1, 0, 0)
	for lv in [0, 3, 6, 7]:
		_level_to(g, lv)
		check_near(g.ground_radius(Golem.ATTACK_DRUM), 1.1 * g.slam_radius(), "level %d: drum %.2f m, slam %.2f m"
			% [lv, g.ground_radius(Golem.ATTACK_DRUM), g.slam_radius()], 0.0001)
		check_near(g.ground_radius(Golem.ATTACK_SLAM), g.slam_radius(), "and the slam keeps its own")
		var tip: float = Balance.GOLEM_SLAM_FORWARD * g.limb_factor() + g.slam_radius() + 0.05 * g.slam_radius()
		var p: Vector3 = g.position + forward * tip
		check(g._in_hit_zone(Golem.ATTACK_DRUM, p, forward, right) and not g._in_hit_zone(Golem.ATTACK_SLAM, p, forward, right),
			"level %d: 5 percent beyond the slam's edge the drum still strikes, the slam does not" % lv)
	_grow_to_the_end(g)
	check_near(g.ground_radius(Golem.ATTACK_DRUM), 1.1 * g.slam_radius(), "80 m: the drum still 10 percent larger (%.1f m)" % g.ground_radius(Golem.ATTACK_DRUM), 0.001)
	_free_world(w)


# --- Rueckstoss nach Groesse (Nutzervorgabe 2026-11-16) -----------------------------

## Unter 8 m wirft und rollt nichts; ab 8 m steigt jede Chance stufenweise: Tritt
## +10 % je 5 m (bis jeden), Handschlag werfen und rollen je +8 % je 10 m (Grenze je
## 40 %), Trommeln nur rollen, +8 % je 10 m ohne eigene Grenze.
func test_knockback_chances_climb_with_the_size() -> void:
	var c: Callable = func(h: float, step: float, per: float, cap: float) -> float:
		return Golem.knock_chance(h, step, per, cap)
	var k: Array = [Balance.GOLEM_KICK_THROW_STEP_M, Balance.GOLEM_KICK_THROW_PER_STEP, Balance.GOLEM_KICK_THROW_MAX]
	var sl: Array = [Balance.GOLEM_SLAM_LIFT_STEP_M, Balance.GOLEM_SLAM_LIFT_PER_STEP, Balance.GOLEM_SLAM_LIFT_MAX]
	var sr: Array = [Balance.GOLEM_SLAM_ROLL_STEP_M, Balance.GOLEM_SLAM_ROLL_PER_STEP, Balance.GOLEM_SLAM_ROLL_MAX]
	var dr: Array = [Balance.GOLEM_DRUM_ROLL_STEP_M, Balance.GOLEM_DRUM_ROLL_PER_STEP, Balance.GOLEM_DRUM_ROLL_MAX]
	for h in [2.0, 4.725, 7.99]:
		check(c.call(h, k[0], k[1], k[2]) == 0.0 and c.call(h, sl[0], sl[1], sl[2]) == 0.0
			and c.call(h, sr[0], sr[1], sr[2]) == 0.0 and c.call(h, dr[0], dr[1], dr[2]) == 0.0,
			"%.2f m: nothing is thrown or rolled" % h)
	check_near(c.call(8.0, k[0], k[1], k[2]), 0.10, "kick: 8 m 10 %")
	check_near(c.call(12.9, k[0], k[1], k[2]), 0.10, "kick: 12,9 m still 10 %")
	check_near(c.call(13.0, k[0], k[1], k[2]), 0.20, "kick: 13 m 20 %")
	check_near(c.call(48.0, k[0], k[1], k[2]), 0.90, "kick: 48 m 90 %")
	check_near(c.call(53.0, k[0], k[1], k[2]), 1.0, "kick: from 53 m every survivor")
	check_near(c.call(100.0, k[0], k[1], k[2]), 1.0, "kick: no more than 100 %")
	check_near(c.call(8.0, sl[0], sl[1], sl[2]), 0.08, "slam throw: 8 m 8 %")
	check_near(c.call(18.0, sl[0], sl[1], sl[2]), 0.16, "slam throw: 18 m 16 %")
	check_near(c.call(48.0, sl[0], sl[1], sl[2]), 0.40, "slam throw: 48 m 40 %")
	check_near(c.call(100.0, sl[0], sl[1], sl[2]), 0.40, "slam throw: capped at 40 %")
	check_near(c.call(38.0, sr[0], sr[1], sr[2]), 0.32, "slam roll: 38 m 32 %")
	check_near(c.call(100.0, sr[0], sr[1], sr[2]), 0.40, "slam roll: capped at 40 %")
	check_near(c.call(98.0, dr[0], dr[1], dr[2]), 0.80, "drum roll: 98 m 80 %")
	check_near(c.call(118.0, dr[0], dr[1], dr[2]), 0.96, "drum roll: 118 m 96 % (no cap of its own)")
	check_near(c.call(128.0, dr[0], dr[1], dr[2]), 1.0, "drum roll: from 128 m every survivor")


func test_a_small_golem_throws_and_rolls_nobody() -> void:
	var w: Dictionary = _make_world()
	var g: Golem = _golem(w, 0, Vector3(50, 5, 50))
	g.facing = Vector3(0, 0, 1)
	check(g.height_m() < Balance.GOLEM_KNOCK_MIN_HEIGHT, "a fresh golem is below 8 m")
	check(g.kick_throw_chance() == 0.0 and g.slam_lift_chance() == 0.0 and g.slam_roll_chance() == 0.0
		and g.drum_roll_chance() == 0.0, "all its chances are 0")
	var still: bool = true
	for i in range(20):
		var v: Unit = _spawn(w, BRAVE_SCENE, 1, Vector3(50.0, 5, 51.5))
		v.max_health = 1000
		v.health = 1000
		g._smash()
		g._kick()
		g._land_attack(Golem.ATTACK_DRUM, Golem.DRUM_HITS.size() - 1)
		still = still and v.state != Unit.State.THROWN and v.state != Unit.State.ROLL and v.health < 1000
		v.take_damage(100000)
		w.um.tick(TICK)
	check(still, "slam, kick and drum hurt, but nobody flies or rolls")
	_free_world(w)


func test_the_chances_follow_the_golems_own_height() -> void:
	var w: Dictionary = _make_world()
	var g: Golem = _golem(w, 0, Vector3(50, 5, 50))
	_level_to(g, 3)   # 8,2 m
	check(g.height_m() >= 8.0 and g.height_m() < 13.0, "level 3 is just above 8 m (%.1f m)" % g.height_m())
	check_near(g.kick_throw_chance(), 0.10, "kick 10 %")
	check_near(g.slam_lift_chance(), 0.08, "slam throw 8 %")
	check_near(g.slam_roll_chance(), 0.08, "slam roll 8 %")
	check_near(g.drum_roll_chance(), 0.08, "drum roll 8 %")
	_level_to(g, 7)   # 16,9 m
	check_near(g.kick_throw_chance(), 0.20, "the giant (16,9 m): kick 20 %")
	check_near(g.slam_lift_chance(), 0.08, "slam throw 8 %")
	check_near(g.drum_roll_chance(), 0.08, "drum roll 8 %")
	_free_world(w)


func test_drum_never_throws_and_rolls_by_its_chance() -> void:
	var w: Dictionary = _make_world()
	var g: Golem = _golem(w, 0, Vector3(50, 5, 50))
	g.facing = Vector3(0, 0, 1)
	g.knock_height_override = 128.0   # drum roll 100 %
	var thrown: bool = false
	var all_rolled: bool = true
	for i in range(10):
		var v: Unit = _spawn(w, BRAVE_SCENE, 1, Vector3(50.0, 5, 51.5))
		v.max_health = 1000
		v.health = 1000
		g._land_attack(Golem.ATTACK_DRUM, Golem.DRUM_HITS.size() - 1)
		thrown = thrown or v.state == Unit.State.THROWN
		all_rolled = all_rolled and v.state == Unit.State.ROLL
		v.take_damage(100000)
		w.um.tick(TICK)
	check(not thrown, "the drum never throws")
	check(all_rolled, "at 100 percent every survivor of its last hit rolls")
	_free_world(w)


## Bugmeldung 2026-11-16: zum Ziel geschickt, drehte sich der Golem manchmal erst in
## die falsche Richtung. Der Weg aus der Warteschlange begann mit der Mitte seiner
## eigenen Zelle — stand er davor, lag sie hinter ihm.
func test_a_queued_path_does_not_turn_her_the_wrong_way_first() -> void:
	var w: Dictionary = _make_world()
	var g: Golem = _golem(w, 0, Vector3(50.5, 5, 50.9))   # in front of the centre of her cell
	g.facing = Vector3(0, 0, 1)
	g.snap_heading()
	g._slew_heading(0.0)
	var target: Vector3 = Vector3(60, 5, 70)   # ahead and to the left
	var path: PackedVector3Array = w.nav.find_path(g.position, target)
	check(w.nav.world_to_cell(path[0]) == w.nav.world_to_cell(g.position),
		"the raw path starts in her own cell (the case of the report)")
	var cells: PackedVector2Array = PackedVector2Array()
	for p in path:
		var cell: Vector2i = w.nav.world_to_cell(p)
		cells.append(Vector2(cell.x, cell.y))
	g._pending_target = target
	g._path_request_id += 1
	g._set_state(Unit.State.MOVE)
	g._apply_worker_path(g._path_request_id, cells)
	check(w.nav.world_to_cell(g._path[0]) != w.nav.world_to_cell(g.position),
		"the queued path no longer starts in her own cell")
	var want: float = atan2(target.x - g.position.x, target.z - g.position.z)
	var away: float = 0.0
	var worst: float = 0.0
	var prev: float = absf(wrapf(want - atan2(g.heading().x, g.heading().z), -PI, PI))
	for i in range(30):
		g.tick(0.05)
		var now: float = absf(wrapf(want - atan2(g.heading().x, g.heading().z), -PI, PI))
		if now > prev + 0.001:
			away += now - prev
		prev = now
		worst = maxf(worst, now)
	# She follows the grid path (first a diagonal, then straight on — both ahead of her on the left); since
	# she turns with the root of her size (2026-11-19, 300 instead of 458 deg/s) that adds up to ~53 degrees.
	# The bug turned her round to the cell centre behind her.
	check(away < deg_to_rad(70.0), "she does not swing away from the goal first (%.0f degrees)" % rad_to_deg(away))
	check(worst < deg_to_rad(60.0), "never more than 60 degrees off the goal (%.0f)" % rad_to_deg(worst))
	_free_world(w)


# --- Befehle haben Vorrang (Bugmeldung 2026-11-16) ------------------------------------

## Ein Angriffsbefehl auf eine bestimmte Einheit wurde ignoriert, wenn andere um sie
## herum kaempften: der Golem wechselte jedes Mal auf den Naechsten in Reichweite.
## Ein Golem wird nicht im Nahkampf gebunden - das befohlene Ziel bleibt.
func test_an_ordered_target_is_kept_while_others_fight_around_her() -> void:
	var w: Dictionary = _make_world()
	var g: Golem = _golem(w, 0, Vector3(50, 5, 50))
	var far: Unit = _spawn(w, WARRIOR_SCENE, 1, Vector3(58, 5, 50))    # 8 m: out of reach
	var near: Array = []
	for at in [Vector3(51.5, 5, 50), Vector3(50, 5, 51.8), Vector3(50, 5, 48.2)]:
		near.append(_spawn(w, WARRIOR_SCENE, 1, at))                     # in reach, fighting her
	for u in near + [far]:
		u.max_health = 100000
		u.health = 100000
	for u in near:
		u.order_attack(g)
	far.order_move(Vector3(58, 5, 50))   # stands still: she has to walk to it
	w.commands.order_attack([g] as Array[Unit], far)
	check(g.attack_target == far and g._target_ordered, "ordered onto the far one")
	var kept: bool = true
	var start: float = _flat_dist(g.position, far.position)
	for i in range(30):
		_tick_world(w)
		kept = kept and g.attack_target == far
	check(kept, "she keeps the ordered target the whole time (target now %s)" % [g.attack_target])
	check(_flat_dist(g.position, far.position) < start - 0.5,
		"and walks toward it through the crowd (%.1f m left of %.1f)" % [_flat_dist(g.position, far.position), start])
	_free_world(w)


## Bugmeldung 2026-11-16: "bueckt sich, steht wieder auf und tritt". Jeder Zielwechsel
## setzte den Nahkampf-Merker zurueck, und die Haltung las das als "muss laufen" — hier
## der Wechsel auf einen Feind in Reichweite, weil das alte Ziel ausser Reichweite stand.
func test_a_target_switch_in_reach_keeps_her_crouched() -> void:
	var w: Dictionary = _make_world()
	var g: Golem = _golem(w, 0, Vector3(50, 5, 50))
	g.stomp_enabled = false
	var far: Unit = _spawn(w, WARRIOR_SCENE, 1, Vector3(58, 5, 50))    # 8 m: out of reach
	var near: Unit = _spawn(w, WARRIOR_SCENE, 1, Vector3(51.5, 5, 50))  # 1,5 m: in reach
	for u in [far, near]:
		u.max_health = 100000
		u.health = 100000
		u.order_move(u.position)
	g._begin_attack(far)
	g.facing = Vector3(1, 0, 0)
	g.snap_heading()
	g.stance = Golem.STANCE_CROUCH
	g._stance_target = Golem.STANCE_CROUCH
	g._stance_age = 0.5   # just bent down: the stance's minimum time is not over
	g._in_melee = true
	g.tick(TICK)
	check(g.attack_target == near, "she switches to the enemy in reach")
	check(g.stance == Golem.STANCE_CROUCH and not g.is_switching_stance(),
		"and stays crouched (no getting up for a target right in front of her)")
	var kinds: Array = []
	for i in range(40):
		g.tick(TICK)
		if g._pending_attack != &"" and not kinds.has(g._pending_attack):
			kinds.append(g._pending_attack)
	check(not kinds.has(Golem.ATTACK_KICK) and not kinds.is_empty(),
		"she strikes from the crouch, no kick (%s)" % [kinds])
	_free_world(w)


## Derselbe Fehler auf dem zweiten Weg: das Ziel stirbt, die Zielwahl nimmt das naechste.
func test_she_stays_crouched_when_her_target_dies_and_the_next_stands_close() -> void:
	var w: Dictionary = _make_world()
	var g: Golem = _golem(w, 0, Vector3(50, 5, 50))
	g.stomp_enabled = false
	var first: Unit = _spawn(w, WARRIOR_SCENE, 1, Vector3(51.5, 5, 50))
	var second: Unit = _spawn(w, WARRIOR_SCENE, 1, Vector3(51.2, 5, 51.0))
	second.max_health = 100000
	second.health = 100000
	for u in [first, second]:
		u.order_move(u.position)
	g._begin_attack(first)
	g.facing = Vector3(1, 0, 0)
	g.snap_heading()
	g.stance = Golem.STANCE_CROUCH
	g._stance_target = Golem.STANCE_CROUCH
	g._stance_age = 0.5
	g._in_melee = true
	first.take_damage(100000, g)
	g.tick(TICK)
	check(g.attack_target == second, "she takes on the next enemy")
	check(g.stance == Golem.STANCE_CROUCH and not g.is_switching_stance(), "and stays crouched")
	_free_world(w)


# --- Expliziter Gebaeudeangriff (Bugmeldung 2026-11-16) -------------------------------

## Bei einem BEFOHLENEN Gebaeudeangriff griff der Golem Einheiten an, die gar nicht
## beim Gebaeude standen. Jetzt nur noch Einheiten in seiner Reichweite des Gebaeudes.
func test_an_ordered_building_assault_only_fights_units_near_the_building() -> void:
	var w: Dictionary = _make_world()
	var g: Golem = _golem(w, 0, Vector3(50, 5, 50))
	var hut: Building = w.bm.place(HUT_SCENE, w.t1, Vector2i(48, 55), 0, true)
	check(hut != null, "an enemy hut stands ahead")
	var away: Unit = _spawn(w, WARRIOR_SCENE, 1, Vector3(43, 5, 49))    # 7 m aside of her, far from the hut
	away.max_health = 100000
	away.health = 100000
	away.order_move(away.position)
	w.commands.order_attack_building([g] as Array[Unit], hut)
	check(g.has_ordered_building(), "ordered onto the hut")
	check(hut.footprint_distance_to(Vector2(away.position.x, away.position.z)) > g.reach(),
		"the warrior stands out of her reach of the hut")
	var ignored: bool = true
	for i in range(40):
		_tick_world(w)
		ignored = ignored and g.attack_target != away
	check(ignored and g.attack_building == hut, "she leaves the warrior alone and keeps to the hut")
	check(hut.health < hut.max_health, "and strikes the hut")
	# A unit right at the hut is fought (her blows land there anyway).
	var guard: Unit = _spawn(w, WARRIOR_SCENE, 1, hut.center_world() + Vector3(-2.5, 0, 0))
	guard.max_health = 100000
	guard.health = 100000
	guard.order_move(guard.position)
	check(hut.footprint_distance_to(Vector2(guard.position.x, guard.position.z)) <= g.reach(),
		"the guard stands in her reach of the hut")
	var fought: bool = false
	for i in range(40):
		_tick_world(w)
		fought = fought or g.attack_target == guard
	check(fought, "the guard at the hut is fought")
	# It runs off: she drops it and goes back to the hut.
	guard.position = Vector3(30, 5, 50)
	guard._sync_soa_pos()
	for i in range(3):
		_tick_world(w)
	check(g.attack_target != guard and g.attack_building == hut, "a guard that leaves the hut is let go")
	_free_world(w)


## Ein Gebaeude, das sie sich SELBST ausgesucht hat, weicht wie bisher jedem Feind im
## Aggro-Radius.
func test_a_building_she_picked_herself_gives_way_to_units() -> void:
	var w: Dictionary = _make_world()
	var g: Golem = _golem(w, 0, Vector3(50, 5, 50))
	var hut: Building = w.bm.place(HUT_SCENE, w.t1, Vector2i(48, 55), 0, true)
	var away: Unit = _spawn(w, WARRIOR_SCENE, 1, Vector3(44, 5, 50))
	away.max_health = 100000
	away.health = 100000
	away.order_move(away.position)
	g._begin_attack_building(hut)
	check(not g.has_ordered_building(), "picked by herself, not ordered")
	var fought: bool = false
	for i in range(40):
		_tick_world(w)
		fought = fought or g.attack_target == away
	check(fought, "the warrior in her aggro radius comes first")
	_free_world(w)


# --- Ufer (Bugfix 2026-11-16) ---------------------------------------------------------

## Ufer: Meer ab x = 55 (1,4 m), davor faellt das Land ab. Die Zelle x = 54 ist
## begehbar (Eckmittel ueber dem Meer), hat aber Punkte auf Wasserhoehe.
func _shore_world() -> Dictionary:
	var w: Dictionary = _make_world(5.0)
	for vz in range(w.td.verts):
		for vx in range(55, w.td.verts):
			w.td.set_vertex_height(vx, vz, 1.4)
		w.td.set_vertex_height(54, vz, 2.8)
		w.td.set_vertex_height(53, vz, 3.8)
		w.td.set_vertex_height(52, vz, 4.6)
	w.nav.update_region(Rect2i(0, 0, w.td.size, w.td.size))
	return w


## Nutzerbericht: Golems laufen ohne Kampf am Wasser entlang und sterben. Ursache:
## das Einebnen des Riesen senkte das Ufer unter ihm bis unter die Wasserlinie, und
## die Gelaendepruefung danach ertraenkte ihn. Jetzt bleibt das Ufer stehen.
func test_a_giant_levelling_along_the_shore_does_not_drown() -> void:
	var w: Dictionary = _shore_world()
	check(w.nav.is_cell_walkable(Vector2i(54, 50)), "the shore cell is walkable")
	var g: Golem = _golem(w, 0, Vector3(54.5, w.td.get_height(54.5, 50.5), 50.5))
	g.terrain_ctx = w.ctx
	while not g.flattens():   # from 30 m on (2026-11-18)
		g._credit_kill()
	g._stretch_queued = false
	g.order_move(Vector3(54.5, 2.1, 80.5), false, false)
	for i in range(300):
		_tick_world(w)
	check(g.state != Unit.State.DEAD, "30 s of levelling and walking along the shore: alive")
	var shore_kept: bool = true
	for vz in range(45, 85):
		shore_kept = shore_kept and absf(w.td.heights[vz * w.td.verts + 54] - 2.8) < 0.001
	check(shore_kept, "the vertices at the water are not lowered")
	var lowered: bool = false
	for vz in range(45, 85):
		lowered = lowered or w.td.heights[vz * w.td.verts + 53] < 3.8 - 0.05
	check(lowered, "further inland she still levels along her way")
	_free_world(w)


## Nasse Fuesse am Ufer ertraenken einen Golem nicht mehr, wenn nebenan das
## Gelaende geaendert wird — einen Krieger an derselben Stelle schon (unveraendert).
## Versinkt das Land unter dem Golem aber wirklich, ertrinkt er weiter.
func test_a_golem_wading_at_the_shore_survives_terrain_changes_but_not_sunken_land() -> void:
	var w: Dictionary = _shore_world()
	var spot: Vector3 = Vector3(54.9, 0.0, 50.5)
	spot.y = w.td.get_height(spot.x, spot.z)
	check(spot.y <= TerrainData.SEA_LEVEL + Unit.WATER_EPS, "his feet are at the waterline")
	var g: Golem = _golem(w, 0, spot)
	var foe: Unit = _spawn(w, WARRIOR_SCENE, 1, spot + Vector3(0, 0, 3))
	w.ctx.apply_terrain_change(Rect2i(50, 46, 8, 10))
	check(g.state != Unit.State.DEAD, "a terrain change nearby: the golem wades on")
	check(foe.state == Unit.State.DEAD, "a warrior at the waterline still drowns")
	for vz in range(48, 54):
		for vx in range(52, 58):
			w.td.set_vertex_height(vx, vz, TerrainData.SEA_LEVEL - Balance.GOLEM_DROWN_DEPTH - 0.2)
	w.ctx.apply_terrain_change(Rect2i(52, 48, 6, 6))
	check(g.state == Unit.State.DEAD, "the land under him sunk deep: he drowns")
	_free_world(w)


## Das Trommeln sind drei Schlaege mit je eigener Zielauswahl: was der erste
## toetet, ersetzt der naechste durch weitere Einheiten in der Flaeche. Die Wahl
## rechnete es frueher wie EINEN Schlag mit dem Gesamtschaden auf eine Zielzahl
## (Bugfix 2026-11-16, Untersuchung "Daemon trommelt nicht mehr").
func test_the_drum_is_valued_hit_by_hit_against_a_weak_crowd() -> void:
	var w: Dictionary = _make_world()
	var g: Golem = _golem(w, 0, Vector3(50, 5, 50))
	g.stance = Golem.STANCE_CROUCH
	var impact: Vector3 = g.position + g.heading() * (Golem.SLAM_FORWARD * g.limb_factor())
	for i in range(12):
		var b: Unit = _spawn(w, BRAVE_SCENE, 1,
			impact + Vector3(cos(float(i)) * 0.6, 0, sin(float(i)) * 0.6))
		b.health = 10
	var cap: int = g.max_targets_of(Golem.ATTACK_DRUM)
	check(cap == 6, "six targets per drum hit at level 0 (got %d)" % cap)
	check_near(g.attack_worth(Golem.ATTACK_DRUM), 120.0,
		"hits one and two take six fresh braves each (12 x 10), the third finds no one", 0.001)
	check_near(g.attack_worth(Golem.ATTACK_SLAM), 50.0, "the slam: five braves", 0.001)
	_free_world(w)


# --- Zielradius und Zielpunkte (Nutzervorgabe 2026-11-16) -----------------------------

## Zwei Golems mit einem Bewegungsbefehl: ihre Zielpunkte liegen so weit
## auseinander, dass sich ihre Koerper nicht beruehren (vorher feste Packabstaende
## von 0,55 m — die Golems liefen sich in den Weg). Gilt auch fuer ungleiche Groessen.
func test_golems_sent_together_get_goals_clear_of_each_other() -> void:
	var w: Dictionary = _make_world()
	var big: Golem = _golem(w, 0, Vector3(30, 5, 30))
	var small: Golem = _golem(w, 0, Vector3(34, 5, 30))
	var third: Golem = _golem(w, 0, Vector3(30, 5, 34))
	var brave: Unit = _spawn(w, BRAVE_SCENE, 0, Vector3(32, 5, 32))
	_level_to(big, 6)
	_level_to(third, 3)
	var sel: Array[Unit] = [big, small, third, brave]
	var sent: int = w.commands.order_move(sel, Vector3(60, 5, 60))
	check(sent == 4, "all four get the order (got %d)" % sent)
	var gs: Array[Golem] = [big, small, third]
	var apart: bool = true
	for a in range(gs.size()):
		for b in range(a + 1, gs.size()):
			var need: float = (gs[a].trample_radius() + gs[b].trample_radius()) * Balance.GOLEM_BODY_GAP
			var ga: Vector3 = gs[a].waypoint_queue.back()
			var gb: Vector3 = gs[b].waypoint_queue.back()
			if Vector2(ga.x - gb.x, ga.z - gb.z).length() < need:
				apart = false
	check(apart, "no two golem goals closer than their two bodies")
	check(Vector2(big.waypoint_queue.back().x - 60.0, big.waypoint_queue.back().z - 60.0).length() < 0.01,
		"the biggest takes the clicked point")
	check(brave.state == Unit.State.MOVE, "the brave marches as before")
	_free_world(w)


## Angreifer schlagen den Golem vom Rand seines Zielradius aus (die Haelfte des
## Auswahlkreises), statt sich unter ihm zu draengen — im Objektcode wie in der
## Kampfschleife des UnitManagers. Gewoehnliche Einheiten haben Radius 0.
func test_attackers_strike_a_golem_from_the_edge_of_his_target_radius() -> void:
	var w: Dictionary = _make_world()
	var g: Golem = _golem(w, 0, Vector3(50, 5, 50))
	_level_to(g, 7)
	var tr: float = g.target_radius()
	check(tr > 1.4, "the giant is a big target (%.2f m)" % tr)
	check_near(w.um.soa_reach[g._idx], tr, "the manager keeps the radius in step", 0.0001)
	var foe: Unit = _spawn(w, WARRIOR_SCENE, 1, Vector3(50 + tr + 1.0, 5, 50))
	check(foe.target_radius() == 0.0, "an ordinary unit is a point")
	check_near(foe.reach_dist_to(g), 1.0, "measured to the edge of his circle", 0.001)
	check(foe.reach_dist_to(g) <= Balance.MELEE_RANGE, "so the warrior is already in melee range")
	check_near(_flat_len(g.melee_slot_position(0) - g.position), Unit.MELEE_SLOT_RADIUS + tr,
		"his melee slots lie outside the circle", 0.001)
	foe.max_health = 100000
	foe.health = 100000
	g.max_health = 100000
	g.health = 100000
	g.stance = Golem.STANCE_STAND
	foe.order_attack(g)
	var start_hp: int = g.health
	for i in range(60):
		foe.tick(TICK)   # only the warrior: the golem must not strike back here
		w.um.tick(TICK)
	check(g.health < start_hp, "the warrior hits him from out there")
	check(_flat_len(foe.position - g.position) > tr, "and never steps inside the circle")
	_free_world(w)


func _flat_len(v: Vector3) -> float:
	return Vector2(v.x, v.z).length()


# --- Bewegungsfreiheit unter Golems, Anlauf in Schlagdistanz (2026-11-17) ---------------

## Laesst Stretch und Haltungswechsel nach einem Stufenaufstieg auslaufen.
func _settle(w: Dictionary, ticks: int = 25) -> void:
	for i in range(ticks):
		_tick_world(w)


## Ist der Zielort von Golems belegt, gilt der Marsch nah davor als angekommen —
## die drei Golems dort werden nicht weggeschoben (Nutzervorgabe 2026-11-17).
func test_a_march_onto_golems_ends_close_to_them() -> void:
	var w: Dictionary = _make_world()
	var goal: Vector3 = Vector3(70, 5, 64)
	var blockers: Array[Golem] = []
	var probe: Golem = _golem(w, 0, Vector3(20, 5, 20))
	_level_to(probe, 3)
	var r: float = probe.trample_radius()
	for k in range(3):
		var ang: float = TAU * float(k) / 3.0
		var at: Vector3 = goal + Vector3(cos(ang), 0.0, sin(ang)) * (2.0 * r / sqrt(3.0) + 0.05)
		var b: Golem = _golem(w, 0, at)
		_level_to(b, 3)
		blockers.append(b)
	var mover: Golem = probe
	mover.position = Vector3(40, 5, 64)
	mover.snap_heading()
	_settle(w)
	var starts: Array[Vector3] = []
	for b in blockers:
		starts.append(b.position)
	mover.order_move(goal)
	var ticks: int = 0
	while mover.state == Unit.State.MOVE and ticks < 300:
		_tick_world(w)
		ticks += 1
	check(mover.state == Unit.State.IDLE, "the march ends although the goal is taken (%d ticks)" % ticks)
	var need: float = 2.0 * r * Balance.GOLEM_BODY_GAP
	check(_flat(mover.position, goal) <= need + r * Balance.GOLEM_BLOCKED_ARRIVE_BODIES + 0.1,
		"she stops close to it (%.2f m from the goal)" % _flat(mover.position, goal))
	var pushed: float = 0.0
	for k in range(3):
		pushed = maxf(pushed, _flat(blockers[k].position, starts[k]))
	for i in range(20):
		_tick_world(w)
	check(pushed < 0.3, "the golems on the spot are not shoved away (at most %.2f m)" % pushed)
	check(mover.blocked_goal_reached(goal) and not mover.blocked_goal_reached(Vector3(20, 5, 100)),
		"blocked_goal_reached: only a goal other golems stand on counts")
	_free_world(w)


## Ein untaetiger Golem, der einem laufenden im Weg steht, tritt zur Seite —
## quer zu dessen Laufrichtung — statt vor ihm hergeschoben zu werden.
func test_an_idle_golem_steps_aside_for_a_walking_one() -> void:
	var w: Dictionary = _make_world()
	var walker: Golem = _golem(w, 0, Vector3(40, 5, 64))
	var idle: Golem = _golem(w, 0, Vector3(52, 5, 64))
	_level_to(walker, 2)
	_level_to(idle, 2)
	_settle(w)
	var start: Vector3 = idle.position
	var goal: Vector3 = Vector3(66, 5, 64)
	walker.order_move(goal)
	var ticks: int = 0
	while walker.state == Unit.State.MOVE and ticks < 200:
		_tick_world(w)
		ticks += 1
	check(_flat(walker.position, goal) < 0.5, "the walker gets to its goal (%.2f m off, %d ticks)"
		% [_flat(walker.position, goal), ticks])
	var side: float = absf(idle.position.z - start.z)
	var along: float = absf(idle.position.x - start.x)
	check(side > 1.0 and side > along * 2.0,
		"the idle golem stepped aside (%.2f m across, %.2f m along the course)" % [side, along])
	var need: float = walker.trample_radius() + idle.trample_radius()
	check(side <= need + 0.5, "no farther than needed (%.2f m, %.2f m clear)" % [side, need])
	_free_world(w)


## Muss sie zum Ziel hinlaufen, laeuft sie bis in Schlagdistanz heran (das Ziel
## liegt dann im Kreis des Handschlags), nicht nur bis an den Rand ihrer
## Reichweite.
func test_walking_up_she_closes_in_to_strike_distance() -> void:
	var w: Dictionary = _make_world()
	var g: Golem = _golem(w, 0, Vector3(30, 5, 64))
	_level_to(g, 6)
	_settle(w)
	var foe: Unit = _foe(w, 60.0, 64.0, 100000)
	check(g.strike_distance() < g.reach() - 1.5,
		"level 6: strike distance %.1f m, reach %.1f m" % [g.strike_distance(), g.reach()])
	g.order_attack(foe)
	var ticks: int = 0
	while g._pending_attack == &"" and ticks < 200:
		_tick_world(w)
		ticks += 1
	var d: float = _flat(g.position, foe.position)
	check(g._pending_attack != &"", "she strikes (%d ticks)" % ticks)
	check(d <= g.strike_distance() + 0.3, "having walked in to %.2f m (strike distance %.2f m)"
		% [d, g.strike_distance()])
	_free_world(w)


## Aus dem Stand greift sie weiter auf volle Reichweite an — sie laeuft nicht hin.
func test_standing_she_still_strikes_at_full_reach() -> void:
	var w: Dictionary = _make_world()
	var g: Golem = _golem(w, 0, Vector3(50, 5, 64))
	_level_to(g, 6)
	_settle(w)
	var foe: Unit = _foe(w, 50.0 + g.reach() - 0.5, 64.0, 100000)
	var at: Vector3 = g.position
	g.order_attack(foe)
	var ticks: int = 0
	while g._pending_attack == &"" and ticks < 60:
		_tick_world(w)
		ticks += 1
	check(g._pending_attack != &"", "she strikes (%d ticks)" % ticks)
	check(_flat(g.position, at) < 0.05, "without taking a step (%.2f m)" % _flat(g.position, at))
	_free_world(w)


## Steht beim Heranlaufen ein anderer Golem im Weg, reicht die volle Reichweite:
## sie schiebt ihn nicht weg, um naeher heranzukommen.
func test_a_golem_in_the_way_leaves_her_the_full_reach() -> void:
	var w: Dictionary = _make_world()
	var g: Golem = _golem(w, 0, Vector3(30, 5, 64))
	var other: Golem = _golem(w, 0, Vector3(20, 5, 100))
	_level_to(g, 6)
	_level_to(other, 6)
	_settle(w)
	var need: float = g.trample_radius() + other.trample_radius()
	var foe_x: float = 60.0
	# Where she first has the foe in reach, the other golem is already touching her.
	other.position = Vector3(foe_x - g.reach() + need + 0.3, 5, 64)
	var other_start: Vector3 = other.position
	# The other golem only stands in the way: no scan of its own (its scan phase hangs on its instance id,
	# so in the full run it sometimes went for the foe itself and walked off).
	other._target_search_timer = 1.0e9
	var foe: Unit = _foe(w, foe_x, 64.0, 100000)
	g.order_attack(foe)
	var ticks: int = 0
	while g._pending_attack == &"" and ticks < 200:
		_tick_world(w)
		ticks += 1
	var d: float = _flat(g.position, foe.position)
	check(g._pending_attack != &"", "she strikes (%d ticks)" % ticks)
	check(d > g.strike_distance() + 1.0 and d <= g.reach() + 0.05,
		"from the edge of her reach (%.2f m; reach %.2f, strike distance %.2f)"
			% [d, g.reach(), g.strike_distance()])
	check(_flat(other.position, other_start) < 0.3,
		"the golem in the way was not shoved (%.2f m)" % _flat(other.position, other_start))
	_free_world(w)


# --- Sitzen (Nutzervorgabe 2026-11-17, plans/10l_golem_sitting.md, erste Stufe) ------
# Dritte Haltung fuer alle Golems ab 30 m, nur ueber die gebueckte erreichbar und
# nur von Hand (Taste V / Seitenleiste). Im Sitzen keine Befehle, keine Bewegung,
# keine Angriffe; Sitzschaden auf das, was beim Aufsetzen unter dem Po steht.

func _run_stance(w: Dictionary, g: Golem, limit: int = 400) -> int:
	var ticks: int = 0
	while g.is_switching_stance() and ticks < limit:
		_tick_world(w)
		ticks += 1
	return ticks


## A golem grown to at least 30 m (the first growth step past it: 31,3 m).
func _sit_golem(w: Dictionary, tribe_id: int, at: Vector3) -> Golem:
	var g: Golem = _golem(w, tribe_id, at)
	while not g.can_sit():
		g._credit_kill()
	g._stretch_queued = false
	g.health = g.max_health
	g.facing = Vector3(0, 0, 1)
	g.snap_heading()
	g.tick(TICK)
	return g


## Asks her to sit and runs the world until she sits (or the limit).
func _sit_until_seated(w: Dictionary, g: Golem, limit: int = 400) -> bool:
	if not g.sit_down():
		return false
	var ticks: int = 0
	while not (g.is_sitting() and not g.is_switching_stance()) and ticks < limit:
		_tick_world(w)
		ticks += 1
	return g.is_sitting()


func test_sitting_needs_thirty_metres_and_works_for_every_golem() -> void:
	var w: Dictionary = _make_world()
	var small: Golem = _golem(w, 0, Vector3(30, 5, 30))
	small.tick(TICK)
	check(not small.can_sit() and not small.sit_down(), "a fresh golem (4,7 m) cannot sit")
	_level_to(small, 7)
	check(not small.can_sit(), "the giant (16,9 m) cannot yet")
	var g: Golem = _sit_golem(w, 0, Vector3(64, 5, 90))
	check(g.height_m() >= 30.0 and g.can_sit(), "from 30 m she can (%.1f m)" % g.height_m())
	var demon: DemonGolem = _spawn(w, load("res://scenes/units/demon_golem.tscn"), 0,
		Vector3(30, 5, 100)) as DemonGolem
	while demon.height_m() < 29.0:
		demon._credit_kill()
	check(not demon.can_sit(), "the demon golem at 29 m cannot")
	while demon.height_m() < 30.0:
		demon._credit_kill()
	check(demon.can_sit(), "at 32 m he can (%.0f m)" % demon.height_m())
	check_near(demon.sit_switch_time(), Balance.GOLEM_SIT_TIME * sqrt(demon.height_m() / 30.0) * 0.85,
		"and sits down 15 % faster than the golem of his size", 0.0001)
	var genesis: GenesisGolem = _spawn(w, load("res://scenes/units/genesis_golem.tscn"), 0,
		Vector3(100, 5, 30)) as GenesisGolem
	genesis.credit_brave(1000.0)
	check(genesis.height_m() >= 30.0 and genesis.can_sit(), "the Genesis golem on stage 8 (33 m) can too")
	_free_world(w)


## Stehen -> buecken -> sitzen, zurueck denselben Weg und am Ende stehend. Im Sitzen
## liegt ihr Standpunkt auf der Mitte der Sitzflaeche (hinter den Fuessen); beim
## Aufstehen kehrt er auf die Fuesse zurueck.
func test_sitting_goes_through_the_crouch_and_back() -> void:
	var w: Dictionary = _make_world()
	var g: Golem = _sit_golem(w, 0, Vector3(64, 5, 90))
	var feet: Vector3 = g.position
	check(g.sit_down(), "she takes the request to sit")
	check(g.is_sit_locked() and not g.can_take_orders(), "from now on she is sit-locked")
	_tick_world(w)
	check(g.is_switching_stance() and g._stance_target == Golem.STANCE_CROUCH, "first she bends down")
	_run_stance(w, g)
	_tick_world(w)
	check(g.is_switching_stance() and g._stance_target == Golem.STANCE_SIT,
		"then she sits down at once")
	check_near(g._stance_switch, Balance.GOLEM_SIT_TIME * sqrt(g.height_m() / 30.0),
		"sitting down takes 3 s x root(height / 30 m) (%.2f s)" % g.sit_switch_time(), 0.001)
	check(_flat(g.position, feet) < 0.01, "on the way down her feet stay where they are")
	_run_stance(w, g)
	check(g.is_sitting() and g.stance_name() == "sitzend", "she sits")
	var back: float = g.seat_back_m()
	check(back > 10.0 and back < 11.5, "the seat lies %.1f m behind her feet" % back)
	check_near(_flat(g.position, feet), back, "her position now is the middle of the seat", 0.01)
	check(g.position.z < feet.z, "behind her (she faces +z)")
	for i in range(300):
		_tick_world(w)
	check(g.is_sitting() and _flat(g.position, feet - Vector3(0, 0, back)) < 0.01,
		"with nothing happening she stays seated, on the spot, for 30 s")
	check(g.stand_up(), "called up")
	_tick_world(w)
	check(g.is_switching_stance() and g._stance_target == Golem.STANCE_CROUCH,
		"she gets up into the crouch first")
	check(_flat(g.position, feet) < 0.01, "back on her feet")
	var up_ticks: int = _run_stance(w, g)
	check_near(float(up_ticks + 1) * TICK, g.sit_switch_time(),
		"getting up takes as long as sitting down", TICK * 1.5)
	_tick_world(w)
	check(g.is_switching_stance() and g._stance_target == Golem.STANCE_STAND,
		"and straight on to standing")
	check(g.is_sit_locked(), "still locked until she stands")
	_run_stance(w, g)
	check(g.stance == Golem.STANCE_STAND and not g.is_sit_locked() and g.can_take_orders(),
		"she stands and takes orders again")
	check(_flat(g.position, feet) < 0.01, "where she stood before")
	_free_world(w)


## Im Sitzen ignoriert sie Bewegungs- und Angriffsbefehle und greift von sich aus
## nichts an; nur "Aufstehen" wirkt. Getroffen bleibt sie sitzen.
func test_seated_she_takes_no_orders_and_strikes_nothing() -> void:
	var w: Dictionary = _make_world()
	var g: Golem = _sit_golem(w, 0, Vector3(64, 5, 90))
	check(_sit_until_seated(w, g), "she sits")
	var seat: Vector3 = g.position
	var foe: Unit = _foe(w, 64.0, 99.0, 100000)
	var sel: Array[Unit] = [g]
	check(w.commands.order_move(sel, Vector3(64, 5, 40)) == 0, "a move order reaches nobody")
	w.commands.order_attack(sel, foe)
	g.order_move(Vector3(64, 5, 40))
	g.order_attack(foe)
	for i in range(100):
		_tick_world(w)
		g.take_damage(1, foe)
	check(g.is_sitting() and _flat(g.position, seat) < 0.01, "she stays seated on the spot")
	check(g.attack_target == null and g._pending_attack == &"",
		"no standing attack, no target from orders (her limbs strike on their own, GolemSitCombat)")
	check(g.state == Unit.State.IDLE, "she stays idle")
	_free_world(w)


## Taste V: setzt die gewaehlten Golems hin, sitzt einer, stehen alle auf. Zu kleine
## Golems antworten nicht.
func test_key_v_toggles_sitting() -> void:
	var w: Dictionary = _make_world()
	var g: Golem = _sit_golem(w, 0, Vector3(64, 5, 90))
	var small: Golem = _golem(w, 0, Vector3(20, 5, 20))
	small.tick(TICK)
	var sel: Array[Unit] = [g, small]
	check(w.commands.toggle_golem_sit(sel) == 1, "V: the big one sits down, the small one cannot")
	check(g._wants_sit and not small._wants_sit, "only the big one")
	check(w.commands.order_move(sel, Vector3(20, 5, 60)) == 1, "a move order now reaches only the small one")
	_tick_world(w)
	_tick_world(w)
	check(g.is_switching_stance(), "she is bending down")
	check(w.commands.toggle_golem_sit(sel) == 1, "V again: she gets up (even on her way down)")
	check(not g._wants_sit and g.is_sit_locked(), "and stays locked until she stands")
	_run_stance(w, g)
	_tick_world(w)
	_run_stance(w, g)
	check(g.stance == Golem.STANCE_STAND and not g.is_sit_locked(), "standing, free again")
	_free_world(w)


## Hinsetzen schaut nur nach dem Gelaende (Nutzervorgabe 2026-11-23, wie das Hinsetzen aus dem Krebsgang):
## Gebaeude an oder unter der Sitzflaeche halten sie nicht ab und lassen sie nicht ausruecken; feindliche
## Gebaeude darunter nehmen dieselben Sitzschaden-Ticks wie aus dem Krebsgang (je Tick den halben
## Sitzschaden), eigene nichts. Das Gelaende laesst sie weiter bis zu einem halben Koerperradius ausruecken.
func test_sit_down_looks_at_terrain_only() -> void:
	var w: Dictionary = _make_world()
	var g: Golem = _sit_golem(w, 0, Vector3(64, 5, 90))
	var seat: Vector3 = g.position - g.heading() * g.seat_back_m()
	check(g.seat_free(seat, g.heading(), g.seat_half_extent()), "her seat is free on open ground")
	# An enemy hut under the middle of the seat, an own hut at its edge (as in the crab-walk test).
	var hut: Building = w.bm.place(HUT_SCENE, w.t1, Vector2i(int(seat.x) - 1, int(seat.z) - 1), 0, true)
	var own: Building = w.bm.place(HUT_SCENE, w.t0, Vector2i(int(seat.x) - 4, int(seat.z) - 1), 0, true)
	check(hut != null and own != null, "an enemy hut under the seat, an own one at its edge")
	check(not g.seat_free(seat, g.heading(), g.seat_half_extent()), "the seat touches them")
	var feet: Vector3 = g.find_seat()
	check(feet != Vector3.INF and _flat(feet, g.position) < 0.01, "find_seat: her own spot, buildings do not count")
	check(_flat(g.seat_spot_near(seat), seat) < 0.01, "the same spot the crab walk would sit down on")
	var hp: int = hut.health
	var own_hp: int = own.health
	g.sit_attacks_enabled = false   # only the sit damage here
	check(w.commands.order_golem_sit([g] as Array[Unit]) == 1, "the sit order (key V, AI) takes")
	var ticks: int = 0
	while not (g.is_sitting() and not g.is_switching_stance()) and ticks < 400:
		_tick_world(w)
		ticks += 1
	check(g.is_sitting() and _flat(g.position, seat) < 0.05, "she sits on the huts (%.2f m off)" % _flat(g.position, seat))
	check(g.sit_buildings().has(hut) and not g.sit_buildings().has(own), "the enemy hut is under her, her own does not count")
	var dmg: int = g.building_damage_for(Balance.GOLEM_SIT_DAMAGE_MULT * g.trample_damage())
	check(hut.health == hp - dmg, "the enemy hut takes half the sit damage at once (%d -> %d)" % [hp, hut.health])
	for i in range(int(Balance.GOLEM_SIT_DAMAGE_INTERVAL / TICK) + 1):
		_tick_world(w)
	check(hut.health == hp - 2 * dmg, "and again after 5 s, like from the crab walk (%d)" % hut.health)
	check(own.health == own_hp, "her own hut nothing")
	# The terrain still counts: a pillar under her left hand moves her aside on the way down.
	var g2: Golem = _sit_golem(w, 0, Vector3(30, 5, 50))
	var fwd2: Vector3 = g2.heading()
	var seat2: Vector3 = g2.position - fwd2 * g2.seat_back_m()
	_set_ground(w, g2.sit_contacts(seat2, fwd2)[2], 0.5, 45.0)
	check(not g2.sit_pose_ok(seat2, fwd2), "a cliff under her hand where she stands")
	var feet2: Vector3 = g2.find_seat()
	check(feet2 != Vector3.INF and _flat(feet2, g2.position) > 0.01 \
			and _flat(feet2, g2.position) <= g2.trample_radius() * 0.5 + 0.01,
		"a possible seat within half her body radius (%.2f m aside)" % (_flat(feet2, g2.position) if feet2 != Vector3.INF else -1.0))
	check(_sit_until_seated(w, g2), "she sits down there")
	check(_flat(g2.position + g2.heading() * g2.seat_back_m(), feet2) < 0.05,
		"her feet moved onto the possible spot while she bent down")
	_free_world(w)


## Sitzschaden: wer beim Aufsetzen unter dem Po steht — gleich welcher Stamm —, nimmt
## 4 x Trampelschaden, sofort und alle 5 s. Wer herauslaeuft, faellt heraus; wer
## spaeter kommt, wird nicht getroffen. Eigene Opfer zaehlen nicht als Kill.
func test_sit_damage_hits_who_was_under_her_when_she_sat_down() -> void:
	var w: Dictionary = _make_world()
	var g: Golem = _sit_golem(w, 0, Vector3(64, 5, 90))
	var seat: Vector3 = g.position - g.heading() * g.seat_back_m()
	var dmg: int = Balance.GOLEM_SIT_DAMAGE_MULT * g.trample_damage()
	check(dmg == 4 * g.trample_damage() and dmg >= 36, "4 x the trample damage (%d)" % dmg)
	var foe: Unit = _foe(w, seat.x + 1.0, seat.z, 1000)
	var leaver: Unit = _foe(w, seat.x - 1.0, seat.z + 1.0, 1000)
	var friend: Unit = _spawn(w, BRAVE_SCENE, 0, Vector3(seat.x, 5, seat.z - 1.0))
	friend.max_health = 1000
	friend.health = 1000
	var beside: Unit = _foe(w, seat.x + 6.0, seat.z, 1000)
	var weak: Unit = _foe(w, seat.x, seat.z + 0.5, dmg)
	g.sit_attacks_enabled = false   # only the sit damage here
	var kills: int = g.kills
	check(g.sit_down(), "she sits down on them")
	var ticks: int = 0
	while not (g.is_sitting() and not g.is_switching_stance()) and ticks < 400:
		g.tick(TICK)
		ticks += 1
	check(g.is_sitting(), "she sits")
	check(foe.health == 1000 - dmg and friend.health == 1000 - dmg and leaver.health == 1000 - dmg,
		"everyone under the seat takes it at once, her own tribe as well")
	check(beside.health == 1000, "6 m aside is not under her")
	check(weak.state == Unit.State.DEAD or weak.doomed, "the weak enemy dies")
	check(g.kills == kills + 1, "an enemy killed by sitting counts")
	# The leaver walks out, a newcomer walks in.
	leaver.position = Vector3(seat.x + 15.0, 5, seat.z)
	var late: Unit = _foe(w, seat.x - 1.0, seat.z - 1.0, 1000)
	friend.health = dmg   # the next tick kills the friend
	for i in range(int(Balance.GOLEM_SIT_DAMAGE_INTERVAL / TICK) + 1):
		g.tick(TICK)
	check(foe.health == 1000 - 2 * dmg, "after 5 s the next tick (%d)" % foe.health)
	check(leaver.health == 1000 - dmg, "who walked out takes nothing more")
	check(late.health == 1000, "who came later takes nothing")
	check(friend.state == Unit.State.DEAD or friend.doomed, "the own brave dies too")
	check(g.kills == kills + 1, "but her own victim counts as no kill")
	leaver.position = Vector3(seat.x - 1.0, 5, seat.z + 1.0)
	for i in range(int(Balance.GOLEM_SIT_DAMAGE_INTERVAL / TICK) + 1):
		g.tick(TICK)
	check(leaver.health == 1000 - dmg, "and coming back does not bring it back")
	_free_world(w)


## Feindliche Bodenfahrzeuge unter der Sitzflaeche nehmen Schaden (wie unter dem
## Trampeln), eigene nicht.
func test_sit_damage_wrecks_enemy_vehicles_under_her() -> void:
	var w: Dictionary = _make_world()
	var g: Golem = _sit_golem(w, 0, Vector3(64, 5, 90))
	var seat: Vector3 = g.position - g.heading() * g.seat_back_m()
	var catapult: Unit = _spawn(w, CATAPULT_SCENE, 1, Vector3(seat.x + 1.0, 5, seat.z))
	var own: Unit = _spawn(w, CATAPULT_SCENE, 0, Vector3(seat.x - 1.5, 5, seat.z))
	check(g.sit_down(), "she sits down")
	var ticks: int = 0
	while not (g.is_sitting() and not g.is_switching_stance()) and ticks < 400:
		g.tick(TICK)
		ticks += 1
	check(catapult.state == Unit.State.DEAD, "the enemy catapult under her is wrecked")
	check(own.state != Unit.State.DEAD, "her own is spared")
	_free_world(w)


## Im Sitzen ist sie das groessere Ziel (Zielradius x 2), auch im UnitManager.
func test_seated_her_target_radius_doubles() -> void:
	var w: Dictionary = _make_world()
	var g: Golem = _sit_golem(w, 0, Vector3(64, 5, 90))
	var standing: float = g.target_radius()
	check(_sit_until_seated(w, g), "she sits")
	check_near(g.target_radius(), standing * Balance.GOLEM_SIT_TARGET_RADIUS_FACTOR, "1,8 times the target radius (2,0 until 2026-11-20)")
	check_near(w.um.soa_reach[g._idx], g.target_radius(), "the manager knows", 0.0001)
	g.stand_up()
	_tick_world(w)
	check_near(g.target_radius(), standing, "back to normal once she is up from the sit")
	_free_world(w)


## Waechst sie im Sitzen, bleibt sie sitzen (kein Strecken); die Sitzflaeche waechst
## nicht mit.
func test_growing_while_seated_keeps_her_seated() -> void:
	var w: Dictionary = _make_world()
	var g: Golem = _sit_golem(w, 0, Vector3(64, 5, 90))
	check(_sit_until_seated(w, g), "she sits")
	var half: Vector2 = g._seat_half
	var steps: int = g.growth_steps
	while g.kills < Golem.kills_for_level(Balance.GOLEM_MAX_LEVEL) + Golem.kills_for_growth_steps(steps + 1):
		g._credit_kill()
	check(g.growth_steps == steps + 1, "she grows a step")
	for i in range(30):
		_tick_world(w)
	check(g.is_sitting() and not g.is_switching_stance() and not g.is_stretching(),
		"she stays seated, without stretching")
	check(not g._stretch_queued, "the stretch is done with")
	check(g._seat_half == half, "the seat for the sit damage does not grow")
	_free_world(w)


## Ein anderer Golem schiebt die Sitzende nicht; er weicht ganz aus.
func test_a_sitting_golem_is_not_pushed() -> void:
	var w: Dictionary = _make_world()
	var g: Golem = _sit_golem(w, 0, Vector3(64, 5, 100))
	check(_sit_until_seated(w, g), "she sits")
	var seat: Vector3 = g.position
	var other: Golem = _golem(w, 0, seat + Vector3(1.0, 0, 0))
	other.tick(TICK)
	for i in range(40):
		_tick_world(w)
	check(_flat(g.position, seat) < 0.01, "the sitting golem stays put")
	check(_flat(other.position, seat) >= g._golem_need(other) - 0.05,
		"the other one moved out of her body (%.2f m)" % _flat(other.position, seat))
	_free_world(w)


## Lowers (or raises) every terrain vertex in the square of half side `half` around
## `at` to `h` (test helper for uneven ground under the seat).
func _set_ground(w: Dictionary, at: Vector3, half: float, h: float) -> void:
	var td: TerrainData = w.td
	for vz in range(int(floor(at.z - half)), int(ceil(at.z + half)) + 1):
		for vx in range(int(floor(at.x - half)), int(ceil(at.x + half)) + 1):
			td.heights[vz * td.verts + vx] = h


## Hoehe im Sitzen (Nutzer 2026-11-17): liegt der Sitz tiefer als die Fuesse, sinkt
## die Figur nicht ab (Arme und Beine verschwaenden im Boden) — hoeher darf sie liegen.
func test_seated_she_never_lies_lower_than_the_ground_under_her() -> void:
	var w: Dictionary = _make_world()
	var g: Golem = _sit_golem(w, 0, Vector3(64, 5, 90))
	var seat: Vector3 = g.position - g.heading() * g.seat_back_m()
	_set_ground(w, seat, 4.0, 3.0)   # a hollow under the seat, 2 m below her feet
	check(_sit_until_seated(w, g), "she sits (no terrain context: no levelling)")
	check(g.position.y >= 5.0 - 0.001, "she lies at the height of her feet, not in the hollow (%.2f)" % g.position.y)
	g.settle_on_ground(2.0)
	check(g.position.y >= 5.0 - 0.001, "sinking ground does not take her down")
	g.settle_on_ground(6.0)
	check_near(g.position.y, 6.0, "rising ground lifts her")
	g.stand_up()
	_tick_world(w)
	check_near(g.position.y, 5.0, "getting up she stands on her feet's ground again", 0.01)
	_free_world(w)


## Einebnen beim Sitzen (Nutzervorgaben 2026-11-18): beim Hinsetzen sofort der Auswahlkreis um
## die Sitzmitte, danach nach und nach der Rest der Figur — nur abgesenkt, nie angehoben;
## Gebaeude bleiben stehen, wie sie stehen.
func test_sitting_down_evens_out_the_ground_under_her() -> void:
	var w: Dictionary = _make_world()
	var g: Golem = _sit_golem(w, 0, Vector3(64, 5, 90))
	g.terrain_ctx = w.ctx
	var s: float = g.model_scale().z * g.size_factor()
	var fwd: Vector3 = g.heading()
	var seat: Vector3 = g.position - fwd * g.seat_back_m()
	var hands: Vector3 = g.position - fwd * (g.sit_hand_back() * s)
	var ring: float = g.selection_ring_radius()
	var side: Vector3 = Vector3(fwd.z, 0.0, -fwd.x) * (ring * 0.5)
	check(seat.distance_to(hands) > ring, "(her hands lie outside the selection circle)")
	_set_ground(w, seat, 2.0, 3.5)          # a hollow under the seat
	_set_ground(w, seat + side, 1.0, 6.5)   # a bump in the selection circle
	_set_ground(w, hands, 1.5, 6.5)         # a bump under her hands
	var hut: Building = w.bm.place(HUT_SCENE, w.t0, Vector2i(80, 70), 0, true)   # her own: she does not turn to it
	var hut_corner: int = 70 * w.td.verts + 80
	var hut_h: float = w.td.heights[hut_corner]
	check(_sit_until_seated(w, g), "she sits")
	for i in range(10):
		_tick_world(w)
	var in_ring: Vector3 = seat + side
	check_near(w.td.get_height(in_ring.x, in_ring.z), 5.0, "the bump in her selection circle came down at once", 0.05)
	check_near(w.td.get_height(seat.x, seat.z), 3.5, "the hollow under the seat stays (nothing is raised)", 0.01)
	var early: float = w.td.get_height(hands.x, hands.z)
	check(early > 5.5, "the bump under her hands only begins to sink (%.2f m)" % early)
	for i in range(250):
		_tick_world(w)
	check_near(w.td.get_height(hands.x, hands.z), 5.0, "after a while it has come down to her feet' level", 0.05)
	check_near(g.position.y, 5.0, "and she lies on her feet's level, not on the old bump (%.2f)" % g.position.y, 0.05)
	check(hut == null or is_equal_approx(w.td.heights[hut_corner], hut_h), "the ground under a building stays")
	_free_world(w)


## Der Auswahlkreis (ihr Standpunkt) wechselt 0,5 s vor dem Aufsetzen auf die
## Sitzmitte; der Sitzschaden faellt erst beim Aufsetzen.
func test_the_ring_moves_onto_the_seat_half_a_second_early() -> void:
	var w: Dictionary = _make_world()
	var g: Golem = _sit_golem(w, 0, Vector3(64, 5, 90))
	var feet: Vector3 = g.position
	var seat: Vector3 = feet - g.heading() * g.seat_back_m()
	var foe: Unit = _foe(w, seat.x, seat.z, 1000)
	check(g.sit_down(), "she sits down")
	var moved_at: float = -1.0
	var hit_at: float = -1.0
	var t: float = 0.0
	while not g.is_sitting() and t < 10.0:
		g.tick(TICK)
		t += TICK
		if moved_at < 0.0 and _flat(g.position, seat) < 0.01:
			moved_at = t
		if hit_at < 0.0 and foe.health < 1000:
			hit_at = t
	check(moved_at > 0.0 and hit_at > 0.0, "both happened (%.1f / %.1f s)" % [moved_at, hit_at])
	check_near(hit_at - moved_at, Balance.GOLEM_SIT_SEAT_LEAD, "the position moved 0,5 s before the touch-down", TICK * 1.5)
	_free_world(w)


# --- Sitzangriffe (Vorarbeit 2026-11-17, GolemSitCombat / GolemSitAnim) ---------------
# Zwei Kanaele (Beine, Arme); jeder Angriff trifft, wo sein Clip das Glied hinsetzt (seit
# 2026-11-17); grosse Angriffe sperren beide; Drehen im Sitzen ohne Angriffe.

## A seated golem (facing +z) and her sit combat, the world otherwise frozen.
func _seated(w: Dictionary) -> Golem:
	var g: Golem = _sit_golem(w, 0, Vector3(64, 5, 70))
	_sit_until_seated(w, g)
	g.sit_combat = GolemSitCombat.new(g)
	return g


## A seated demon golem (old model: hands closer to the seat than the feet), like _seated.
## A demon golem with the old model's hands, closer in than his feet (Balance.GOLEM_SIT_HAND_BACK; every
## model since 2026-12-07 rests them further out) — only for the turning test.
class OldHandsDemon extends DemonGolem:
	func sit_hand_back() -> float:
		return Balance.GOLEM_SIT_HAND_BACK


func _seated_demon(w: Dictionary, old_hands: bool = false) -> Golem:
	var scene: PackedScene = load("res://scenes/units/demon_golem.tscn")
	if old_hands:
		var proto: Node3D = OldHandsDemon.new()
		scene = PackedScene.new()
		scene.pack(proto)
		proto.free()
	var g: Golem = _spawn(w, scene, 0, Vector3(64, 5, 70)) as Golem
	while not g.can_sit():
		g._credit_kill()
	g._stretch_queued = false
	g.health = g.max_health
	g.facing = Vector3(0, 0, 1)
	g.snap_heading()
	g.tick(TICK)
	_sit_until_seated(w, g)
	g.sit_combat = GolemSitCombat.new(g)
	return g


## Ticks only the golem until `cond` holds (or the limit).
func _tick_golem_until(g: Golem, cond: Callable, limit: int = 200) -> int:
	var n: int = 0
	while not cond.call() and n < limit:
		g.tick(TICK)
		n += 1
	return n


## 1. Fuss-Stampfer (Nutzervorgabe 2026-11-17): Aufschlag, wo der Schuh landet, Kreis mittlerer
## Groesse, der nicht hinter die Ferse des ruhenden Schuhs reicht; schnell, Werte des Handschlags.
func test_sit_stomp_lands_where_the_foot_comes_down() -> void:
	var w: Dictionary = _make_world()
	var g: Golem = _seated(w)
	var c: GolemSitCombat = g.sit_combat
	var f: Vector3 = c.feet_point()
	var fwd: Vector3 = g.heading()
	check_near(_flat(f, g.position), g.seat_back_m(), "the feet rest in front of the seat", 0.01)
	check(c.left().x > 0.9, "facing +z her left is +x (as in the model)")
	var fl: Vector3 = c.foot_point(1.0)
	var sl: Vector3 = c.stomp_point(1.0)
	check((fl - f).dot(c.left()) > 0.0 and (sl - fl).dot(fwd) > 0.0 and (sl - fl).dot(c.left()) > 0.0,
		"the left shoe lands ahead of and outside its resting place")
	var r: float = c.stomp_radius()
	check(r < g.slam_radius(), "a medium circle (%.1f m, slam %.1f m)" % [r, g.slam_radius()])
	check(c.in_area(GolemSitCombat.STOMP_L, sl + fwd * (r * 0.9)) and not c.in_area(GolemSitCombat.STOMP_L, sl + fwd * (r + 0.5)),
		"the circle around that spot")
	var heel: float = Balance.GOLEM_SIT_HEEL_BACK * g.model_scale().z * g.size_factor()
	var behind: Vector3 = sl - fwd * ((sl - f).dot(fwd) + heel + 0.05)
	check(not c.in_area(GolemSitCombat.STOMP_L, behind), "nothing behind the resting shoe's heel")
	check(is_equal_approx(c.cooldown_of(GolemSitCombat.STOMP_L), float(GolemSitCombat.sit_attack(GolemSitCombat.STOMP_L)["cooldown"])
			* g.sit_rhythm() * Balance.GOLEM_SIT_MULT_COOLDOWN),
		"quick: its own cooldown at 30 m, grown with her rhythm, times the sit factor")
	var foe: Unit = _foe(w, sl.x + r * 0.5, sl.z, 100000)
	_tick_golem_until(g, func() -> bool: return c.pending[GolemSitCombat.CH_LEGS] != &"")
	check(c.pending[GolemSitCombat.CH_LEGS] == GolemSitCombat.STOMP_L, "the LEFT foot stomps (%s)" % c.pending[GolemSitCombat.CH_LEGS])
	check(c.pending[GolemSitCombat.CH_ARMS] == &"", "the arms reach nothing there")
	_tick_golem_until(g, func() -> bool: return foe.health < 100000)
	check(foe.health == 100000 - c.damage(GolemSitCombat.STOMP_L) and c.damage(GolemSitCombat.STOMP_L) == 60,
		"it lands on the foe with its own damage: its value at 30 m, category slam (%d at 31,3 m)" % (100000 - foe.health))
	_free_world(w)


## 5. Arm-Wischer: ein Kegel neben ihr auf seiner Seite, etwas hinter den Ruecken; Schaden
## und Zielzahl des Luftschlags. Ein Arm je Seite.
func test_sit_wipe_strikes_a_cone_beside_her_one_arm_each_side() -> void:
	var w: Dictionary = _make_world()
	var g: Golem = _seated(w)
	var c: GolemSitCombat = g.sit_combat
	var fwd: Vector3 = g.heading()
	var hl: Vector3 = c.hand_point(1.0)
	var hr: Vector3 = c.hand_point(-1.0)
	check(hl.x > g.position.x and hr.x < g.position.x and hl.z < g.position.z,
		"the hands rest beside and behind her hips")
	var reach: float = g.reach()
	var out_left: Vector3 = g.position + c.left() * (reach * 0.7)
	check(c.in_area(GolemSitCombat.WIPE_L, out_left) and not c.in_area(GolemSitCombat.WIPE_R, out_left),
		"straight out to the left: the left arm, not the right")
	var a: float = deg_to_rad(20.0)
	check(c.in_area(GolemSitCombat.WIPE_L, g.position + (c.left() * cos(a) - fwd * sin(a)) * reach * 0.7),
		"a little behind her back: yes")
	a = deg_to_rad(50.0)
	check(not c.in_area(GolemSitCombat.WIPE_L, g.position + (c.left() * cos(a) - fwd * sin(a)) * reach * 0.7),
		"far behind: no")
	check(not c.in_area(GolemSitCombat.WIPE_L, g.position + fwd * (reach * 0.7)), "straight ahead: no")
	var pelvis: float = Balance.GOLEM_SIT_WIPE_FRONT * g.model_scale().z * g.size_factor()
	var front: float = pelvis + reach * 0.6 * tan(deg_to_rad(Balance.GOLEM_SIT_WIPE_FRONT_DEG))   # the front edge leans 5 degrees forward
	check(c.in_area(GolemSitCombat.WIPE_L, g.position + c.left() * (reach * 0.6) + fwd * (front - 0.3))
		and not c.in_area(GolemSitCombat.WIPE_L, g.position + c.left() * (reach * 0.6) + fwd * (front + 0.5)),
		"it ends at her pelvis, leaning 5 degrees forward, not out at her legs")
	check(not c.in_area(GolemSitCombat.WIPE_L, g.position + c.left() * (reach + 0.5)), "beyond reach: no")
	var foe: Unit = _foe(w, g.position.x - reach * 0.6, g.position.z - 1.0, 100000)
	_tick_golem_until(g, func() -> bool: return c.pending[GolemSitCombat.CH_ARMS] != &"")
	check(c.pending[GolemSitCombat.CH_ARMS] == GolemSitCombat.WIPE_R, "the RIGHT arm wipes (%s)" % c.pending[GolemSitCombat.CH_ARMS])
	check(c.pending[GolemSitCombat.CH_LEGS] == &"", "only one arm, the legs stay")
	_tick_golem_until(g, func() -> bool: return foe.health < 100000)
	check(foe.health == 100000 - g.attack_damage(Golem.ATTACK_SWAT), "the swat's damage (%d)" % (100000 - foe.health))
	_free_world(w)


func test_sit_legs_and_arms_strike_at_the_same_time() -> void:
	var w: Dictionary = _make_world()
	var g: Golem = _seated(w)
	var c: GolemSitCombat = g.sit_combat
	var sl: Vector3 = c.stomp_point(1.0)
	_foe(w, sl.x, sl.z, 100000)
	_foe(w, g.position.x - g.reach() * 0.6, g.position.z - 1.0, 100000)
	var both: bool = false
	for i in range(40):
		g.tick(TICK)
		if c.pending[GolemSitCombat.CH_LEGS] != &"" and c.pending[GolemSitCombat.CH_ARMS] != &"" \
				and c.pending[GolemSitCombat.CH_LEGS] != c.pending[GolemSitCombat.CH_ARMS]:
			both = true
	check(both, "a foot and an arm wound up at once")
	_free_world(w)


## 2. Bein strecken: je Bein eine Schneise vom Koerper bis zur Spitze des gestreckten Schuhs,
## so schmal wie das Bein. Ein Feind unter dem rechten Knie: das rechte Bein (dort war vorher
## ein toter Winkel). Werte des Tritts.
func test_sit_leg_lane_runs_from_her_body_to_the_stretched_foot() -> void:
	var w: Dictionary = _make_world()
	var g: Golem = _seated(w)
	var c: GolemSitCombat = g.sit_combat
	var fwd: Vector3 = g.heading()
	var sz: float = g.model_scale().z * g.size_factor()
	var sx: float = g.model_scale().x * g.size_factor()
	var mid_r: Vector3 = c.impact_point(GolemSitCombat.KICK_R)
	check(c.in_kick_lane(mid_r + fwd * (g.sit_kick_to() * sz * 0.9), -1.0)
		and not c.in_kick_lane(mid_r + fwd * (g.sit_kick_to() * sz + 0.5), -1.0), "it ends just beyond the tip of the stretched shoe")
	check_near(g.sit_kick_to() * sz, 8.70, "8,7 m ahead of her feet at 31,3 m (since 2026-12-07 her new sit posture: the toe lies at 0,97 m of the 4-m model; 2026-12-06 1,26, before 1,03)", 0.05)
	check(g.sit_kick_to() * sz > c._ahead_of_feet(c.stomp_point(-1.0)) + c.stomp_radius(),
		"it reaches further ahead than the foot stomp")
	check(c.in_kick_lane(mid_r - fwd * (g.sit_kick_from() * sz * 0.9), -1.0)
		and not c.in_kick_lane(mid_r - fwd * (g.sit_kick_from() * sz + 0.5), -1.0), "it starts at her hip")
	check(not c.in_kick_lane(mid_r - c.left() * (float(GolemSitCombat.sit_attack(GolemSitCombat.KICK_R)["area"]) * 0.5 * sx + 0.3), -1.0),
		"as narrow as the leg")
	var knee: Vector3 = mid_r - fwd * (g.sit_kick_from() * sz * 0.5)
	check(c.in_kick_lane(knee, -1.0) and not c.in_kick_lane(knee, 1.0)
		and not c.in_area(GolemSitCombat.STOMP_R, knee) and not c.in_area(GolemSitCombat.WIPE_R, knee),
		"under her right knee: only the right leg's lane")
	var foe: Unit = _foe(w, knee.x, knee.z, 100000)
	_tick_golem_until(g, func() -> bool: return c.pending[GolemSitCombat.CH_LEGS] != &"")
	var kind: StringName = c.pending[GolemSitCombat.CH_LEGS]
	check(kind == GolemSitCombat.KICK_R, "she stretches the RIGHT leg (%s)" % kind)
	check(GolemSitCombat.channels_of(kind) == ([GolemSitCombat.CH_LEGS] as Array[int]), "the arms stay free for it")
	_tick_golem_until(g, func() -> bool: return foe.health < 100000)
	check(foe.health == 100000 - c.damage(GolemSitCombat.KICK_R) and c.damage(GolemSitCombat.KICK_R) == 80,
		"its own damage at 30 m, category kick (80 at 31,3 m)")
	_free_world(w)


## 3./4./6. Die Werte der grossen Angriffe (Nutzervorgabe 2026-11-17).
func test_sit_big_attacks_take_the_users_values() -> void:
	var w: Dictionary = _make_world()
	var g: Golem = _seated(w)
	var c: GolemSitCombat = g.sit_combat
	var hop: StringName = GolemSitCombat.HOP
	check(c.damage(hop) == g.attack_damage(Golem.ATTACK_STOMP)
		and c.max_targets(hop) == int(floor(float(g.max_targets()) * 2.0 * Balance.GOLEM_SIT_MULT_TARGETS + 0.000001)),
		"po clap: damage of the jump, 200 %% targets times the sit factor (%d)" % c.max_targets(hop))
	# (user spec 2026-11-18: first 0,2 s slower at 30 m, then 0,15 s faster again; values of the
	# attack table since 2026-11-19 — pinned here at her first seated size, 31,3 m)
	check_near(g.height_m(), 31.337, "her first seated size", 0.01)
	check_near(c.cooldown_of(hop), 1.132050, "its cooldown at 31,3 m: 1,13 s (sit factor 0,8; %.4f s)" % c.cooldown_of(hop), 0.0001)
	check_near(c.windup_of(hop), 0.566025, "its wind-up at 31,3 m: 0,57 s, half its clip of its cooldown (%.4f s)" % c.windup_of(hop), 0.0001)
	var hop_r: float = c.hop_radius()
	check_near(hop_r, 6.602754 * Balance.GOLEM_FINE_BODY_SCALE, "its circle at 31,3 m: 6,27 m (sit area factor 1; -5 %, then -10 %, user spec 2026-11-20; footprint 0,95 2026-12-06)", 0.0001)
	check(c.in_area(hop, g.position + g.heading() * (hop_r * 0.95)) and not c.in_area(hop, g.position + g.heading() * (hop_r + 0.5)),
		"the circle around the seat")
	var ds: StringName = GolemSitCombat.DOUBLE_STOMP
	check(c.damage(ds) > g.attack_damage(Golem.ATTACK_SWAT) and c.max_targets(ds) == int(floor(float(g.max_targets()) * 1.3 * Balance.GOLEM_SIT_MULT_TARGETS + 0.000001)),
		"double stomp: more than the swat, 130 %% of her base targets times the sit factor (%d)" % c.max_targets(ds))
	check_near(c.cooldown_of(ds), 1.738987, "its cooldown at 31,3 m: 1,74 s (-0,05 s in the table, 2026-11-20)", 0.0001)
	check_near(c.cooldown_of(GolemSitCombat.CLAP), 1.641008, "the hand stomp behind: 1,64 s at 31,3 m", 0.0001)
	check(c.in_area(ds, c.feet_point() - g.heading() * 1.0), "it reaches a little behind the feet")
	check(not c.in_area(ds, c.feet_point() + g.heading() * (c.double_stomp_radius() * 0.9)), "and not as far ahead as before")
	var clap: StringName = GolemSitCombat.CLAP
	check(c.damage(clap) == 90 and c.damage(ds) == 95
		and c.cooldown_of(clap) < g.cooldown_for(Golem.ATTACK_DRUM) and c.cooldown_of(clap) > g.cooldown_for(Golem.ATTACK_SLAM),
		"category drum, + 7 x 8: hand stomp behind 34 -> 90, double stomp 39 -> 95 at 31,3 m; the clap's cooldown shorter (%.2f s)" % c.cooldown_of(clap))
	check_near(c.clap_radius(), 6.016 * Balance.GOLEM_FINE_BODY_SCALE * 0.9, "5,14 m at her first sit size (6,67 m, then 6,33 m: -5 % twice, user spec 2026-11-20; footprint 0,95 and -10 % 2026-12-06)", 0.01)
	check(c.in_area(clap, c.hand_point(1.0)) and not c.in_area(clap, g.position + g.heading() * 1.0),
		"only behind her: at the hands yes, ahead of the seat no")
	_free_world(w)


## Angriffstabelle (Nutzervorgabe 2026-11-19): jeder Sitzangriff rechnet seine eigenen Grundwerte
## aus Balance.GOLEM_SIT_ATTACKS mit dem Takt hoch und nimmt die Sitzfaktoren GOLEM_SIT_MULT_* —
## ohne Ausnahme; die Standangriffe ihre Werte aus GOLEM_STAND_ATTACKS. Bei allen drei Golems.
func test_every_attack_takes_its_row_of_the_attack_table() -> void:
	var scenes: Array = [GOLEM_SCENE, load("res://scenes/units/demon_golem.tscn"),
		load("res://scenes/units/genesis_golem.tscn")]
	for scene in scenes:
		var g: Golem = (scene as PackedScene).instantiate() as Golem
		if g is GenesisGolem:
			(g as GenesisGolem).wood_growth_m = 30.0
		else:
			while g.height_m() < 40.0:
				g._credit_kill()
		var rhythm: float = g.strike_cooldown() / Balance.GOLEM_STRIKE_COOLDOWN
		for kind in Balance.GOLEM_STAND_ATTACKS:
			var row: Dictionary = Golem.stand_attack(kind)
			check_near(g.cooldown_for(kind), float(row["cooldown"]) * rhythm, "%s %s: cooldown from the table" % [g.unit_kind(), kind], 0.000001)
			check_near(g.attack_duration(kind), g.cooldown_for(kind), "%s: the clip fills the cooldown" % kind, 0.000001)
			check_near(g.current_windup(kind) / g.cooldown_for(kind), Golem.attack_windup(kind) / Golem.clip_length(kind),
				"%s: the impact at its share of the clip" % kind, 0.000001)
			check(g.max_targets_of(kind) == maxi(g.max_targets() * int(row["targets"]) / 100, 1), "%s: targets from the table" % kind)
		var c: GolemSitCombat = GolemSitCombat.new(g)
		for kind in GolemSitCombat.TABLE_KEY:
			var row: Dictionary = GolemSitCombat.sit_attack(kind)
			check_near(c.cooldown_of(kind), float(row["cooldown"]) * g.sit_rhythm() * Balance.GOLEM_SIT_MULT_COOLDOWN
				* float(g.sit_mod()["cooldown"]), "%s: cooldown = table (30 m) x her rhythm over the golem's at 30 m x sit factors" % kind, 0.000001)
			check_near(c.windup_of(kind) / c.cooldown_of(kind),
				float(GolemSitAnim.SIT_CLIP_IMPACT[kind]) / float(GolemSitAnim.SIT_CLIP_LENGTH[kind]),
				"%s: the clip fills the cooldown, the impact at its share" % kind, 0.000001)
			check(c.max_targets(kind) == maxi(int(floor(float(g.max_targets()) * float(row["targets"]) / 100.0
				* Balance.GOLEM_SIT_MULT_TARGETS + 0.000001)), 1), "%s: targets from the table x sit factor" % kind)
		for kind in [GolemSitCombat.STOMP_L, GolemSitCombat.WIPE_L, GolemSitCombat.HAND_SLAM_L, GolemSitCombat.HOP,
				GolemSitCombat.DOUBLE_STOMP, GolemSitCombat.CLAP]:
			check_near(c.area_of(kind), float(GolemSitCombat.sit_attack(kind)["area"]) * g.sit_body_ratio()
				* Balance.GOLEM_SIT_MULT_AREA * float(g.sit_mod()["area"]) * g.sit_area_factor(GolemSitCombat.TABLE_KEY[kind]),
				"%s: area = table (30 m) x her body over the golem's at 30 m x sit factors x her own factor" % kind, 0.000001)
		var head: Dictionary = Balance.GOLEM_SIT_ATTACKS[&"crab_headbutt"]
		check_near(g.crab_headbutt_cooldown(), float(head["cooldown"]) * g.sit_rhythm() * Balance.GOLEM_SIT_MULT_COOLDOWN,
			"%s: the headbutt has its own row too" % g.unit_kind(), 0.000001)
		check_near(g.crab_air_radius(), float(head["area"]) * g.sit_body_ratio() * Balance.GOLEM_SIT_MULT_AREA, "(its zone's radius)", 0.000001)
		g.free()
	check_near(Golem.sit_ref_body_width(), Golem.MODEL_SCALE_Y * 30.0 / Balance.GOLEM_HEIGHT, "areas refer to the golem's body at 30 m (the model's width since 2026-12-07)")
	# Every attack's damage is its own (user spec 2026-11-19): standing, base value (level 0) + the golem's
	# bonus for its category, flat; seated, its value at 30 m — the normal golem gains nothing on top (his
	# damage stops growing after level 7). Trample: a multiple of the trample damage.
	var gl: Golem = GOLEM_SCENE.instantiate() as Golem
	while gl.height_m() < 40.0:
		gl._credit_kill()
	var sc: GolemSitCombat = GolemSitCombat.new(gl)
	for kind in GolemSitCombat.TABLE_KEY:
		var row: Dictionary = GolemSitCombat.sit_attack(kind)
		if row["category"] == Golem.CATEGORY_TRAMPLE:
			check(sc.damage(kind) == roundi(float(row["damage"]) * gl.trample_damage()), "%s: a multiple of the trample damage" % kind)
		else:
			check(sc.damage(kind) == roundi(float(row["damage"])), "%s: its value at 30 m, %d" % [kind, sc.damage(kind)])
	for kind in [Golem.ATTACK_SLAM, Golem.ATTACK_KICK, Golem.ATTACK_DRUM, Golem.ATTACK_SWAT]:
		var row: Dictionary = Golem.stand_attack(kind)
		check(gl.attack_damage(kind) == int(row["damage"]) + 7 * int(Balance.GOLEM_LEVEL_DAMAGE[row["category"]]),
			"%s: own base + 7 x its category's bonus" % kind)
	gl.free()


## 80 m (Nutzervorgabe 2026-11-19): der ausgewachsene Golem bekommt je Kategorie noch einmal Schaden dazu —
## Handschlag +5, Tritt +10, Trommeln +8 —, im Stand wie im Sitzen; eine Stufe davor noch nicht.
func test_full_grown_golem_strikes_harder_by_category() -> void:
	var g: Golem = GOLEM_SCENE.instantiate() as Golem
	while g.growth_steps < Golem.max_growth_steps() - 1:
		g._credit_kill()
	var c: GolemSitCombat = GolemSitCombat.new(g)
	check(not g.is_full_size() and g.attack_damage(Golem.ATTACK_SLAM) == 60 and g.attack_damage(Golem.ATTACK_KICK) == 80
		and g.attack_damage(Golem.ATTACK_DRUM) == 98 and c.damage(GolemSitCombat.KICK_L) == 80,
		"one step before 80 m: no bonus yet")
	while not g.is_full_size():
		g._credit_kill()
	check(g.attack_damage(Golem.ATTACK_SLAM) == 65 and g.attack_damage(Golem.ATTACK_KICK) == 90
		and g.attack_damage(Golem.ATTACK_DRUM) == 106 and g.attack_damage(Golem.ATTACK_SWAT) == 60,
		"80 m standing: slam 65, kick 90, drum 106, the swat unchanged")
	check(g.drum_hit_damage(0) == 35 and g.drum_hit_damage(1) == 35 and g.drum_hit_damage(2) == 36, "the drum's hits 35 / 35 / 36")
	check(c.damage(GolemSitCombat.STOMP_L) == 65 and c.damage(GolemSitCombat.HAND_SLAM_R) == 80 and c.damage(GolemSitCombat.KICK_R) == 90
		and c.damage(GolemSitCombat.DOUBLE_STOMP) == 103 and c.damage(GolemSitCombat.CLAP) == 98 and c.damage(GolemSitCombat.WIPE_L) == 60,
		"seated by the same categories: foot stomp 65, side hand slam 80, leg 90, double stomp 103, hand stomp 98, wipe 60")
	check_near(Balance.GOLEM_SIT_MULT_COOLDOWN, 0.8, "seated attacks come back 20 % quicker (user spec 2026-11-19)")
	g.free()

## Sitzschaden ab 30 m (Nutzervorgabe 2026-11-19): alle Golems beginnen mit den Werten der Sitz-Tabelle; nur
## Wachstumsstufen, die bei mindestens 30 m beginnen, bringen etwas dazu (Daemonengolem: 29 -> 32 m nichts,
## 32 -> 35 m seine 2,25 fuer den Handschlag); Abklingzeit und Flaeche wachsen weiter wie bisher.
func test_sit_damage_counts_only_growth_from_thirty_metres() -> void:
	var d: DemonGolem = (load("res://scenes/units/demon_golem.tscn") as PackedScene).instantiate() as DemonGolem
	while d.height_m() < 31.9:
		d._credit_kill()
	check_near(d.height_m(), 32.0, "(the demon golem at his first sit size)")
	var c: GolemSitCombat = GolemSitCombat.new(d)
	check(d.sit_steps() == 0, "the step 29 -> 32 m does not count")
	# Seated the demon golem always does 30 % less (user spec 2026-11-22, DEMON_GOLEM_SIT_MOD).
	check(c.damage(GolemSitCombat.STOMP_L) == roundi(60.0 * 0.7) and c.damage(GolemSitCombat.DOUBLE_STOMP) == roundi(95.0 * 0.7),
		"he starts with the table's values, 30 %% less (%d / %d)" % [c.damage(GolemSitCombat.STOMP_L), c.damage(GolemSitCombat.DOUBLE_STOMP)])
	d._credit_kill()
	while d.height_m() < 34.9:
		d._credit_kill()
	check(d.sit_steps() == 1, "32 -> 35 m counts")
	check(c.damage(GolemSitCombat.STOMP_L) == roundi((60.0 + Balance.DEMON_GOLEM_GROWTH_SLAM_DAMAGE) * 0.7)
		and c.damage(GolemSitCombat.DOUBLE_STOMP) == roundi((95.0 + Balance.DEMON_GOLEM_GROWTH_DRUM_DAMAGE) * 0.7),
		"his growth per step by category from there, 30 % less")
	var same: Golem = _golem_of_height(d.height_m())
	check(c.cooldown_of(GolemSitCombat.STOMP_L) < GolemSitCombat.new(same).cooldown_of(GolemSitCombat.STOMP_L) * 0.9,
		"and he stays 15 % quicker than the golem")
	same.free()
	d.free()
	var e: GenesisGolem = (load("res://scenes/units/genesis_golem.tscn") as PackedScene).instantiate() as GenesisGolem
	while e.stage < 8:
		e._stage_up()
	check_near(e.height_m(), GenesisGolem.sit_ref_height(), "(the genesis golem at stage 8, 33 m)")
	check(GolemSitCombat.new(e).damage(GolemSitCombat.KICK_L) == 80, "the genesis golem starts with them too")
	e.free()


## A normal golem grown until it is at least `h` tall (helper).
func _golem_of_height(h: float) -> Golem:
	var g: Golem = GOLEM_SCENE.instantiate() as Golem
	while g.height_m() < h - 0.001 and not g.is_full_size():
		g._credit_kill()
	return g

func test_sit_big_attacks_take_both_channels() -> void:
	var w: Dictionary = _make_world()
	var g: Golem = _seated(w)
	var c: GolemSitCombat = g.sit_combat
	for kind in [GolemSitCombat.HOP, GolemSitCombat.CLAP, GolemSitCombat.DOUBLE_STOMP]:
		check(GolemSitCombat.channels_of(kind).size() == 2, "%s takes (or blocks) both channels" % kind)
	check(GolemSitCombat.layer_of(GolemSitCombat.HOP) == GolemSitAnim.LAYER_FULL
		and GolemSitCombat.layer_of(GolemSitCombat.STOMP_L) == GolemSitAnim.LAYER_LEGS
		and GolemSitCombat.layer_of(GolemSitCombat.WIPE_R) == GolemSitAnim.LAYER_ARMS, "and plays on the body layer")
	# A crowd around her feet: the double stomp beats a single foot.
	var f: Vector3 = c.feet_point()
	var crowd: Array = []
	for i in range(8):
		crowd.append(_foe(w, f.x + float(i % 4) - 1.5, f.z + 1.0 + float(i / 4), 100000))
	_tick_golem_until(g, func() -> bool: return c.is_busy())
	check(c.pending[GolemSitCombat.CH_LEGS] == GolemSitCombat.DOUBLE_STOMP
		and c.pending[GolemSitCombat.CH_ARMS] == GolemSitCombat.DOUBLE_STOMP,
		"a crowd at her feet: the double stomp, arms blocked (%s / %s)" % [c.pending[0], c.pending[1]])
	check(not c.channel_free(GolemSitCombat.CH_ARMS), "the arms are not free meanwhile")
	_tick_golem_until(g, func() -> bool: return not c.is_busy())
	var hit: int = 0
	for u in crowd:
		if u.health < 100000:
			hit += 1
	check(hit == mini(8, c.max_targets(GolemSitCombat.DOUBLE_STOMP)), "it strikes the crowd (%d)" % hit)
	# The hop strikes around the seat, the clap beside her hands.
	var seat_foe: Unit = _foe(w, g.position.x + g.seat_half_extent().x * 1.5, g.position.z, 100000)
	check(c.in_area(GolemSitCombat.HOP, seat_foe.position, Vector3.INF), "the hop's area is twice the seat")
	check(c.in_area(GolemSitCombat.CLAP, c.hand_point(1.0) + Vector3(1, 0, 0), Vector3.INF)
		and not c.in_area(GolemSitCombat.CLAP, c.feet_point(), Vector3.INF), "the clap lands beside her hands")
	_free_world(w)


## Sitzangriffe treffen feindliche Gebaeude: seit 2026-11-18 mit Lebenspunkten, der Haelfte dessen, was der
## Angriff einer Einheit naehme (wie im Stand); eigene nie.
func test_sit_attacks_take_a_stage_off_enemy_buildings_only() -> void:
	var w: Dictionary = _make_world()
	var g: Golem = _seated(w)
	var c: GolemSitCombat = g.sit_combat
	var sl: Vector3 = c.stomp_point(1.0)
	var sr: Vector3 = c.stomp_point(-1.0)
	var hut: Building = w.bm.place(HUT_SCENE, w.t1, Vector2i(int(sl.x), int(sl.z) + 2), 0, true)
	var own: Building = w.bm.place(HUT_SCENE, w.t0, Vector2i(int(sr.x) - 4, int(sr.z) + 2), 0, true)
	check(hut != null and own != null, "an enemy hut ahead on her left, her own on the right")
	check(c.building_in_area(GolemSitCombat.STOMP_L, hut), "the left foot's circle touches the enemy hut")
	var own_hp: int = own.health
	_tick_golem_until(g, func() -> bool: return not c.last_struck_buildings.is_empty())
	var kind: StringName = c.last_struck_buildings.keys()[0]
	check(hut.max_health - hut.health == Golem.building_damage_for(c.damage(kind)),
		"one strike = half its damage in hit points (%s: %d)" % [kind, hut.max_health - hut.health])
	for k in c.last_struck_buildings:
		check(not (c.last_struck_buildings[k] as Array).has(own), "never her own building (%s)" % k)
	check(own.health == own_hp, "her own hut is untouched")
	_free_world(w)


## Fahrzeuge im Sitzen (Nutzervorgabe 2026-11-18): die Sitzangriffe treffen feindliche Bodenfahrzeuge wie die
## Schlaege der Riesin im Stand — das Katapult ist sofort hin. (Luftschiffe nie.)
func test_sit_attacks_wreck_enemy_ground_vehicles() -> void:
	var w: Dictionary = _make_world()
	var g: Golem = _seated(w)
	var c: GolemSitCombat = g.sit_combat
	var sl: Vector3 = c.stomp_point(1.0)
	var cat: Unit = _spawn(w, CATAPULT_SCENE, 1, Vector3(sl.x, 5, sl.z))
	var own: Unit = _spawn(w, CATAPULT_SCENE, 0, Vector3(c.stomp_point(-1.0).x, 5, c.stomp_point(-1.0).z))
	check(c.in_area(GolemSitCombat.STOMP_L, cat.position), "(an enemy catapult in the left foot's circle)")
	_tick_golem_until(g, func() -> bool: return not is_instance_valid(cat) or cat.state == Unit.State.DEAD, 60)
	check(not is_instance_valid(cat) or cat.state == Unit.State.DEAD, "the stomp wrecks it")
	check(is_instance_valid(own) and own.state != Unit.State.DEAD, "her own catapult is spared")
	_free_world(w)


## Ein einzelner Feind zwischen den Schuhen oder hinter ihr wird getroffen (Nutzermeldung
## 2026-11-17: zwischen den Schuhen stand einer unbehelligt). Die Bein-Schneisen reichen bis
## zur Mitte; erreicht kein Einzelangriff etwas, kommen die grossen auch fuer ein Ziel.
func test_sit_no_blind_spot_between_the_shoes_or_behind_her() -> void:
	var w: Dictionary = _make_world()
	var g: Golem = _seated(w)
	var c: GolemSitCombat = g.sit_combat
	var mid: Vector3 = c.feet_point() - g.heading() * 2.0
	check(c.in_kick_lane(mid, 1.0) and c.in_kick_lane(mid, -1.0), "between the shoes: both legs' lanes")
	var foe: Unit = _foe(w, mid.x, mid.z, 100000)
	_tick_golem_until(g, func() -> bool: return foe.health < 100000)
	check(foe.health < 100000, "the foe between her shoes is struck")
	foe.health = 0
	foe.state = Unit.State.DEAD
	var w2: Dictionary = _make_world()
	var g2: Golem = _seated(w2)
	var c2: GolemSitCombat = g2.sit_combat
	var back: Vector3 = g2.position - g2.heading() * 3.0
	var single: bool = false
	for kind in [GolemSitCombat.STOMP_L, GolemSitCombat.STOMP_R, GolemSitCombat.KICK_L, GolemSitCombat.KICK_R,
			GolemSitCombat.WIPE_L, GolemSitCombat.WIPE_R]:
		single = single or c2.in_area(kind, back)
	check(not single, "right behind her hips no single attack reaches")
	var lone: Unit = _foe(w2, back.x, back.z, 100000)
	_tick_golem_until(g2, func() -> bool: return lone.health < 100000)
	check(lone.health < 100000, "a lone foe there is struck by a big attack (%s)" % str(c2.last_struck.keys()))
	_free_world(w2)
	_free_world(w)


## Waechst sie im Sitzen, treffen die gestreckten Beine wie der Tritt, in beiden
## Bein-Schneisen zugleich (Nutzervorgabe 2026-11-17).
func test_sit_growing_strikes_like_the_kick_in_both_lanes() -> void:
	var w: Dictionary = _make_world()
	var g: Golem = _seated(w)
	var c: GolemSitCombat = g.sit_combat
	var fwd: Vector3 = g.heading()
	var kl: Vector3 = c.impact_point(GolemSitCombat.KICK_L) - fwd * 3.0
	var kr: Vector3 = c.impact_point(GolemSitCombat.KICK_R) - fwd * 3.0
	var off: Vector3 = g.position + c.left() * (g.reach() * 0.7)   # beside her: the wipe's, not a leg's
	var a: Unit = _foe(w, kl.x, kl.z, 100000)
	var b: Unit = _foe(w, kr.x, kr.z, 100000)
	var o: Unit = _foe(w, off.x, off.z, 100000)
	check(c.damage(GolemSitCombat.GROW) == g.trample_damage()
		and c.max_targets(GolemSitCombat.GROW) == 2 * g.max_targets_of(Golem.ATTACK_KICK),
		"one trample tick's damage (user spec 2026-11-17), both lanes' targets")
	g._queue_stretch()
	g.tick(TICK)
	check(c._grow_left > 0.0, "growing on the seat owes the stretch's strike")
	c._land(GolemSitCombat.GROW, Vector3.INF)
	var dmg: int = g.trample_damage()
	check(a.health == 100000 - dmg and b.health == 100000 - dmg, "both legs' lanes are struck (%d)" % dmg)
	check(o.health == 100000, "beside her nothing")
	_free_world(w)


## Turm- und Deckschuetzen messen zum RAND des Zielkreises eines grossen Koerpers, wie die
## Schuetzen am Boden (Nutzermeldung 2026-11-17: Turm und Luftschiff schossen nicht auf eine
## sitzende Golemin, deren Mitte 11 m hinter den Fuessen ausser Reichweite lag).
func test_tower_and_airship_shoot_at_a_big_body_by_its_rim() -> void:
	var w: Dictionary = _make_world()
	var g: Golem = _seated(w)
	var r: float = g.target_radius()
	check(r > 2.0, "seated she is a big target (radius %.1f m)" % r)
	var tower: Watchtower = w.bm.place(load("res://scenes/buildings/watchtower.tscn"), w.t1, Vector2i(8, 8), 0, true) as Watchtower
	var reach_t: float = Firewarrior.FIRE_RANGE + Watchtower.TOWER_RANGE_BONUS
	var from_t: Vector3 = g.position - Vector3(reach_t + r * 0.5, 0.0, 0.0)
	w.um.tick(TICK)
	check(tower._nearest_enemy(from_t, reach_t) == g, "the tower's gunner aims at her: her rim is in reach, her middle is not")
	check(tower._nearest_enemy(g.position - Vector3(reach_t + r + 1.0, 0.0, 0.0), reach_t) == null, "beyond her rim: not")
	var reach_a: float = Firewarrior.FIRE_RANGE + Airship.RANGE_BONUS
	var ship: Airship = _spawn(w, AIRSHIP_SCENE, 1, g.position + Vector3(reach_a + r * 0.5, 5.0, 0.0)) as Airship
	w.um.tick(TICK)
	check(ship._best_enemy(reach_a) == g, "the airship's deck aims at her the same way")
	_free_world(w)


## Erreicht nichts ihre Glieder und steht kein Feind im Aggro-Radius, dreht sie sich zum
## naechsten feindlichen Gebaeude (Nutzermeldung 2026-11-17: zur Luftschiffwerft neben ihr
## drehte sie sich nie).
func test_sitting_she_turns_toward_an_enemy_building() -> void:
	var w: Dictionary = _make_world()
	var g: Golem = _seated(w)
	var c: GolemSitCombat = g.sit_combat
	var at: Vector3 = g.position + Vector3(0.0, 0.0, -g.reach() - 12.0)   # straight behind her, out of every zone
	var hut: Building = w.bm.place(HUT_SCENE, w.t1, Vector2i(int(at.x) - 2, int(at.z) - 2), 0, true)
	check(hut != null, "an enemy hut behind her")
	var reached: bool = false
	for kind in GolemSitCombat.KINDS:
		reached = reached or c.building_in_area(kind, hut)
	check(not reached, "no sit attack reaches it from here")
	_tick_golem_until(g, func() -> bool: return c.turning, 20)
	check(c.turning, "she turns toward it")
	_free_world(w)


## Waehrend des Drehens kein Angriff, es sei denn, die Lage aendert sich (Nutzervorgabe 2026-11-18):
## laeuft ihr ein Feind unter den Po, hoert sie auf zu drehen und greift an.
func test_sitting_the_po_clap_comes_while_she_turns() -> void:
	var w: Dictionary = _make_world()
	var g: Golem = _seated(w)
	var c: GolemSitCombat = g.sit_combat
	var far: Unit = _foe(w, g.position.x + 6.0, g.position.z - 17.0, 100000)   # behind her on the left
	_tick_golem_until(g, func() -> bool: return c.turning, 20)
	check(c.turning, "she turns toward the far foe")
	var under: Vector3 = g.position + g.heading() * 1.0
	var near: Unit = _foe(w, under.x, under.z, 100000)
	check(c.in_area(GolemSitCombat.HOP, near.position), "a foe under her, in the po clap's circle")
	_tick_golem_until(g, func() -> bool: return not c.turning, 10)
	check(not c.turning, "the situation changed: she stops turning")
	_tick_golem_until(g, func() -> bool: return c.is_busy(), 10)
	check(c.is_busy() and not c.turning, "and strikes the foe under her (%s)" % str(c.pending))
	check(far.health == 100000, "(the far one untouched)")
	_free_world(w)


## Stirbt das Ziel, zu dem sie sich dreht, hoert sie auf zu drehen (Nutzermeldung 2026-11-18:
## sie drehte sich weiter auf ein totes Ziel).
func test_sitting_she_stops_turning_when_the_target_is_gone() -> void:
	var w: Dictionary = _make_world()
	var g: Golem = _seated(w)
	var c: GolemSitCombat = g.sit_combat
	var foe: Unit = _foe(w, g.position.x + 6.0, g.position.z - 17.0, 100000)
	_tick_golem_until(g, func() -> bool: return c.turning, 20)
	check(c.turning, "she turns toward it")
	g.tick(TICK)
	var heading_then: Vector3 = g.heading()
	foe.health = 0
	foe.state = Unit.State.DEAD
	g.tick(TICK)
	g.tick(TICK)
	check(not c.turning, "the target died: she stops turning")
	# (one tick of her turn may still pass while the death is noticed: at most her turn rate x TICK)
	check(g.heading().angle_to(heading_then) < deg_to_rad(5.0) + g.turn_rate() * TICK,
		"and stays facing where she was (%.1f deg)" % rad_to_deg(g.heading().angle_to(heading_then)))
	_free_world(w)


## Die Drehung zaehlt in der Wahl (Nutzervorgabe 2026-11-18): trifft sie nach einer Drehung
## deutlich mehr, dreht sie sich dafuer — die Drehzeit als Vorlauf angerechnet wie im Stand.
func test_sitting_she_turns_for_a_much_better_attack() -> void:
	var w: Dictionary = _make_world()
	var g: Golem = _seated(w)
	var c: GolemSitCombat = g.sit_combat
	var fwd: Vector3 = g.heading()
	# Behind her (since the sit area factor became 1 on 2026-11-19 her left wipe reaches a quarter turn's spot).
	var turned: Vector3 = -fwd
	var saved: Vector3 = g._heading
	g._heading = turned
	var there: Vector3 = c.stomp_point(1.0)
	g._heading = saved
	# Since 2026-12-06 (her own model: the hands rest further back) the hand stomp reaches that spot: move it
	# away from her until no zone touches the group around it (it stays well inside the stomp after the turn).
	var away: Vector3 = (there - g.position).normalized()
	for step in range(12):
		var touched: bool = false
		for i in range(6):
			var a: float = TAU * float(i) / 6.0
			for k in GolemSitCombat.TABLE_KEY:
				touched = touched or c.in_area(k, there + Vector3(cos(a), 0.0, sin(a)))
		if not touched:
			break
		there += away * 0.5
	var reached: bool = false
	for k in GolemSitCombat.TABLE_KEY:
		reached = reached or c.in_area(k, there)
	check(not reached, "(the spot lies outside every zone as she sits now)")
	var lone: Unit = _foe(w, g.position.x - c.left().x * g.reach() * 0.6, g.position.z - c.left().z * g.reach() * 0.6, 100000)
	check(c.in_area(GolemSitCombat.WIPE_R, lone.position), "(one foe in her right wipe)")
	var group: Array[Unit] = []
	for i in range(6):
		var a: float = TAU * float(i) / 6.0
		group.append(_foe(w, there.x + cos(a) * 1.0, there.z + sin(a) * 1.0, 100000))
	_tick_golem_until(g, func() -> bool: return c.turning, 40)
	check(c.turning, "six foes a quarter turn away: she turns for them")
	# Toward a heading whose plan strikes the group (since 2026-11-18 — smaller foot stomps further back — that
	# may be the hand stomp behind her rather than the foot stomp after a quarter turn).
	var then: Vector3 = g._heading
	g._heading = c._turn_dir
	var plan: Dictionary = c._plan(c._foes_around(), [], 0.0, true)
	g._heading = then
	var struck: int = 0
	for part in plan.parts:
		if not part.is_empty():
			for u in part.hit:
				if group.has(u):
					struck += 1
	check(struck >= 5, "toward a plan that strikes the group (%d of 6, %s)" % [struck, str(plan.parts[0].get("kind", "-"))])
	check(c._turn_goal == null and c._turn_targets.size() >= 5, "she keeps what that plan strikes")
	# They die: she stops turning.
	for u in group:
		u.health = 0
		u.state = Unit.State.DEAD
	_tick_golem_until(g, func() -> bool: return not c.turning, 4)   # her next think
	check(not c.turning, "they are dead: she stops turning")
	_free_world(w)


## ... aber nicht fuer ein einzelnes Ziel, wenn sie schon eines erreicht: die Drehzeit frisst den Vorteil.
func test_sitting_she_does_not_turn_for_one_more_foe() -> void:
	var w: Dictionary = _make_world()
	var g: Golem = _seated(w)
	var c: GolemSitCombat = g.sit_combat
	var fwd: Vector3 = g.heading()
	var saved: Vector3 = g._heading
	g._heading = -fwd   # half a turn
	var there: Vector3 = c.stomp_point(1.0)
	g._heading = saved
	var here: Vector3 = c.stomp_point(1.0)
	# Since 2026-12-06 (her own model: the hands rest further back) the hand stomp reaches that spot: a little
	# further away from her, until no zone does.
	var away: Vector3 = (there - g.position).normalized()
	for step in range(12):
		var touched: bool = false
		for kind in GolemSitCombat.KINDS:
			touched = touched or (kind != GolemSitCombat.GROW and c.in_area(kind, there))
		if not touched:
			break
		there += away * 0.5
	_foe(w, here.x, here.z, 100000)   # in her left foot stomp
	_foe(w, there.x, there.z, 100000)   # where it would come down after half a turn
	for kind in GolemSitCombat.KINDS:
		if kind != GolemSitCombat.GROW and c.in_area(kind, there):
			check(false, "(the second one is out of her reach now: %s)" % kind)
	var turned: bool = false
	var wiped: bool = false
	for i in range(40):   # a whole round over the headings and more
		g.tick(TICK)
		turned = turned or c.turning
		wiped = wiped or c.pending[GolemSitCombat.CH_LEGS] == GolemSitCombat.STOMP_L
	check(wiped and not turned, "she stomps the one in reach and does not turn for the other")
	_free_world(w)


## Flaechen und Reichweiten im Stand: unter 30 m wie bisher, ab 30 m genau mit dem Koerper
## (Nutzervorgabe 2026-11-18) — mit den Anteilen des normalen Golems bei 31,3 m, alle drei Golems.
func test_standing_areas_grow_with_the_body_from_thirty_metres() -> void:
	var g: Golem = GOLEM_SCENE.instantiate() as Golem
	check_near(g.reach(), Golem.REACH, "fresh: the reach as before (3 m)")
	check_near(g.slam_radius(), Golem.SLAM_RADIUS, "and the slam's circle (2,6 m)")
	while g.level < Balance.GOLEM_MAX_LEVEL:
		g._credit_kill()
	check(not g.body_scaled(), "(16,9 m: below 30 m)")
	check_near(g.reach_factor(), g._base_reach_factor(), "level 7: its own slow growth")
	check_near(g.limb_factor(), g._base_limb_factor(), "and its own limbs")
	while not g.can_sit():
		g._credit_kill()
	check(g.body_scaled(), "31,3 m: body-scaled")
	check_near(g.reach_factor(), g._base_reach_factor(), "at 31,3 m no jump: lane width", 0.0001)
	check_near(g.slam_scale(), g._base_slam_scale(), "slam", 0.0001)
	check_near(g.limb_factor(), g._base_limb_factor(), "reach", 0.0001)
	check_near(g.kick_limb_factor(), 1.0 + (g._base_limb_factor() - 1.0) * Golem.kick_growth_share(), "lane length", 0.0001)
	var w31: float = g.body_width_scale() * g.size_factor()
	var shares: Array[float] = [g.reach() / w31, g.slam_radius() / w31, g._kick_extent().x / w31]
	while not g.is_full_size():
		g._credit_kill()
	var w80: float = g.body_width_scale() * g.size_factor()
	check_near(g.reach() / w80, shares[0], "80 m: the reach keeps its share of the body", 0.0001)
	check_near(g.slam_radius() / w80, shares[1], "the slam's circle too", 0.0001)
	check_near(g._kick_extent().x / w80, shares[2], "and the kick's lane", 0.0001)
	g.free()
	var s: GenesisGolem = (load("res://scenes/units/genesis_golem.tscn") as PackedScene).instantiate() as GenesisGolem
	s.wood_growth_m = 100.0
	var ws: float = s.body_width_scale() * s.size_factor()
	check_near(s.reach() / ws, shares[0], "the genesis golem at 100 m: the same share of his body", 0.0001)
	check_near(s.slam_radius() / ws, shares[1], "(slam)", 0.0001)
	s.free()


## Alle Sitzzonen wachsen genau mit dem Koerper (Nutzervorgabe 2026-11-18): die Aufteilung bleibt
## ueber alle Groessen und bei allen drei Golems gleich; in der ersten Sitzgroesse aendert sich nichts.
func test_sit_zones_grow_exactly_with_the_body() -> void:
	var g: Golem = GOLEM_SCENE.instantiate() as Golem
	while not g.can_sit():
		g._credit_kill()
	var c: GolemSitCombat = GolemSitCombat.new(g)
	# Since 2026-12-06 the sit areas follow her body's footprint (sit_body_ratio x GOLEM_FINE_BODY_SCALE 0,95)
	# (4,696824 / 15,646365 / 6,016330 m with the squashed build).
	var fp: float = Balance.GOLEM_FINE_BODY_SCALE
	check_near(c.stomp_radius(), 4.696824 * fp, "first seated size: the foot stomp (%.2f m; sit area factor 1, -5 %% 2026-11-20, footprint 2026-12-06)" % c.stomp_radius(), 0.001)
	# Her own factors (Balance.GOLEM_FINE_SIT_AREA, user spec 2026-12-06): wipe and hand stomp -10 %, side hand slam +10 %.
	check(is_equal_approx(g.sit_area_factor(&"sit_wipe"), 0.9) and is_equal_approx(g.sit_area_factor(&"sit_clap"), 0.9)
		and is_equal_approx(g.sit_area_factor(&"sit_hand_slam"), 1.1) and g.sit_area_factor(&"sit_stomp") == 1.0,
		"her own sit area factors: wipe 0,9, hand stomp 0,9, side hand slam 1,1, the rest 1")
	check_near(c.wipe_reach(), 15.646365 * fp * 0.9, "the wipe (%.2f m)" % c.wipe_reach(), 0.001)
	check_near(c.clap_radius(), 6.016330 * fp * 0.9, "the hand stomp (%.2f m)" % c.clap_radius(), 0.001)
	var hand_out: float = (c.hand_point(1.0) - g.position).dot(c.left())
	var clap_out: float = (c.clap_point(1.0) - g.position).dot(c.left())
	check_near(clap_out, hand_out * Balance.GOLEM_SIT_CLAP_SIDE_SHARE, "its circles lie closer together than the hands (%.1f instead of %.1f m out)" % [clap_out, hand_out], 0.001)
	check_near((c.clap_point(1.0) - g.position).dot(c.forward()), (c.hand_point(1.0) - g.position).dot(c.forward()), "as far behind her as the hands", 0.001)
	check(c.in_area(GolemSitCombat.CLAP, c.clap_point(-1.0)) and c.in_area(GolemSitCombat.CLAP, c.clap_point(1.0)), "both circles strike")
	check_near(c.hand_slam_radius(), 3.460779 * fp * 1.1, "the side hand slam (%.2f m)" % c.hand_slam_radius(), 0.001)
	check_near(c.double_stomp_radius(), 6.618005 * fp, "the double stomp (-5 %, 2026-11-20)", 0.001)
	var at_first: Array = _sit_zone_shares(g, c)
	while not g.is_full_size():
		g._credit_kill()
	var at_full: Array = _sit_zone_shares(g, c)
	for i in range(at_first.size()):
		check_near(at_full[i], at_first[i], "80 m: zone %d keeps its share of the body (%.3f)" % [i, at_full[i]], 0.0005)
	check_near(g.reach(), 0.499 * 80.0, "standing too: 80 m reach about 40 m (%.1f)" % g.reach(), 0.2)
	check_near(g.slam_radius(), 0.225 * 80.0, "the slam's circle about 18 m (%.1f)" % g.slam_radius(), 0.2)
	g.free()
	var d: DemonGolem = (load("res://scenes/units/demon_golem.tscn") as PackedScene).instantiate() as DemonGolem
	while not d.can_sit():
		d.growth_steps += 1
	var dc: GolemSitCombat = GolemSitCombat.new(d)
	var d_first: Array = _sit_zone_shares(d, dc)
	while d.height_m() < 118.0:
		d.growth_steps += 1
	var d_top: Array = _sit_zone_shares(d, dc)
	# The areas (0-4) take the same share of the body; the places (5, 6) hang on each model's own measures since
	# 2026-12-06 (the golem has the refined model) and keep their share as he grows.
	for i in range(at_first.size()):
		if i < 5:
			check_near(d_first[i], at_first[i], "the demon golem: zone %d, same share of his body" % i, 0.0005)
		check_near(d_top[i], d_first[i], "and at %.0f m" % d.height_m(), 0.0005)
	d.free()
	var s: GenesisGolem = (load("res://scenes/units/genesis_golem.tscn") as PackedScene).instantiate() as GenesisGolem
	s.wood_growth_m = 100.0
	var sc: GolemSitCombat = GolemSitCombat.new(s)
	var s_top: Array = _sit_zone_shares(s, sc)
	for i in range(5):
		check_near(s_top[i], at_first[i], "the genesis golem at 100 m: zone %d, same share" % i, 0.0005)
	s.free()


## Every sit zone measured in the model's width at her size.
func _sit_zone_shares(g: Golem, c: GolemSitCombat) -> Array:
	c._ck = [Vector3.INF, Vector3.INF, -1.0]
	var sx: float = g.body_width_scale() * g.body_footprint_scale() * g.size_factor()   # the areas: build x footprint (sit_body_ratio, 2026-12-06)
	var sz: float = c._sz()
	# The wipe and the hand stomp without the golem's own factors (sit_area_factor): the shares of the table compare.
	return [c.stomp_radius() / sx, c.wipe_reach() / sx / g.sit_area_factor(&"sit_wipe"),
		c.clap_radius() / sx / g.sit_area_factor(&"sit_clap"), c.double_stomp_radius() / sx,
		c.hop_radius() / sx, g.seat_back_m() / sz, (g.sit_kick_from() + g.sit_kick_to()) * sz / sz]


## Ab 30 m ertrinken Golems nicht und laufen durchs Wasser (Nutzervorgabe 2026-11-18); darunter nicht.
func test_from_thirty_metres_golems_wade_through_water() -> void:
	var w: Dictionary = _shore_world()
	var small: Golem = _golem(w, 0, Vector3(45.5, 5, 40.5))
	_level_to(small, 7)
	small._stretch_queued = false
	check(not small.crosses_water(), "(17 m: not yet)")
	check(w.commands.order_move([small] as Array[Unit], Vector3(75.5, 1.4, 40.5)) == 0,
		"a 17-m golem is not sent into open water")
	var big: Golem = _golem(w, 0, Vector3(45.5, 5, 60.5))
	while not big.crosses_water():
		big._credit_kill()
	big._stretch_queued = false
	check(big.height_m() >= 30.0, "(%.1f m)" % big.height_m())
	check(Golem.giant_line_clear(w.td, big.position, Vector3(75.5, 1.4, 60.5), big.giant_step_limit(), true)
		and not Golem.giant_line_clear(w.td, big.position, Vector3(75.5, 1.4, 60.5), big.giant_step_limit()),
		"the straight line into the sea: clear only with water allowed")
	check(w.commands.order_move([big] as Array[Unit], Vector3(75.5, 1.4, 60.5)) == 1, "a 31-m golem takes the order")
	for i in range(200):
		_tick_world(w)
		if big.position.x > 74.0:
			break
	check(big.position.x > 74.0, "she walks into the sea (x %.1f)" % big.position.x)
	check(big.state != Unit.State.DEAD and not big.is_flooded_on(w.td), "and does not drown there")
	_free_world(w)


## Terrain beim Hinsetzen (Nutzervorgabe 2026-11-18): Haende und Fuesse muessen auf Boden aufsetzen,
## den sie erklimmen koennte — an einer Klippe setzt sie sich nicht.
func test_she_does_not_sit_down_where_a_hand_would_rest_on_a_cliff() -> void:
	var w: Dictionary = _make_world()
	var g: Golem = _sit_golem(w, 0, Vector3(64, 5, 90))
	var fwd: Vector3 = g.heading()
	var seat: Vector3 = g.position - fwd * g.seat_back_m()
	check(g.sit_pose_ok(seat, fwd), "flat ground: she could sit")
	var hand: Vector3 = g.sit_contacts(seat, fwd)[2]
	_set_ground(w, hand, 6.0, 45.0)   # a 40-m block under her left hand (and the spots around)
	check(not g.sit_pose_ok(seat, fwd), "a 40-m cliff between seat and hand: no")
	g.sit_down()
	for i in range(150):
		_tick_world(w)
	check(not g.is_sitting(), "she does not sit down there")
	_free_world(w)


## Drehen im Sitzen nur ueber moegliche Richtungen (Nutzervorgabe 2026-11-18): ist der kurze Weg
## blockiert, dreht sie sich den langen Weg herum; ist die Zielrichtung selbst unmoeglich, gar nicht.
## Since 2026-12-07 every golem has the refined model (the demon golem too): seated, the hands rest a little
## further from the seat (1,39 at 4 m) than the feet (1,32), so on the long way round the lines to the hands
## sweep every spot a foot meets on the short way — a pillar under a foot blocks both ways, and one under a
## hand blocks only narrow stretches (narrower than the 10-degree samples of the turn). The turning logic is
## the same for all; it is tested with the old model's hands, closer in (OldHandsDemon, Balance.GOLEM_SIT_HAND_BACK).
func test_seated_she_turns_only_through_possible_headings() -> void:
	var w: Dictionary = _make_world()
	var g: Golem = _seated_demon(w, true)
	var c: GolemSitCombat = g.sit_combat
	var at: Callable = func(deg: float) -> Vector3:
		var a: float = deg_to_rad(deg)
		return Vector3(sin(a), 0.0, cos(a))
	check(g.heading().angle_to(at.call(0.0)) < 0.01, "(she faces +z, angle 0)")
	check_near(g.sit_hand_back(), Balance.GOLEM_SIT_HAND_BACK, "(the old model's hands, closer in)")
	# A tall pillar where one of her feet would rest at +45 degrees (the other foot meets it a
	# little further on — both on the short way; a pillar under a hand would block both ways).
	# It moves outward until only her foot meets it.
	var foot45: Vector3 = g.sit_contacts(g.position, at.call(45.0))[0]
	var outward: Vector3 = Vector3(foot45.x - g.position.x, 0.0, foot45.z - g.position.z).normalized()
	var ground0: float = (w.td as TerrainData).get_height(foot45.x, foot45.z)
	var pillar: Vector3 = foot45
	for step in range(8):
		pillar = foot45 + outward * (0.25 * float(step))
		_set_ground(w, pillar, 0.5, 45.0)   # narrow: her hands, closer in, never touch it
		if not g.sit_heading_ok(at.call(45.0)) and float(c.turn_way(at.call(90.0), c.free_arc()).sign) == -1.0:
			break
		_set_ground(w, pillar, 0.5, ground0)
	check(not g.sit_heading_ok(at.call(45.0)), "at +45 degrees her foot would rest on the pillar")
	check(g.sit_heading_ok(at.call(0.0)) and g.sit_heading_ok(at.call(90.0)), "0 and +90 degrees are fine")
	var way: Dictionary = c.turn_way(at.call(90.0), c.free_arc())
	check(way.sign == -1.0 and absf(rad_to_deg(float(way.angle)) - 270.0) < 0.5,
		"to +90 degrees she turns the long way round (%s)" % str(way))
	# A foe out at +90 degrees, beyond every zone but within their scan: she turns toward it — the long way.
	var foe_at: Vector3 = g.position + at.call(90.0) * 30.0
	_foe(w, foe_at.x, foe_at.z, 100000)
	_tick_golem_until(g, func() -> bool: return c.turning, 20)
	check(c.turning and c._turn_sign == -1.0, "she turns the long way round toward the foe")
	var crossed: bool = false
	for i in range(600):
		g.tick(TICK)
		var a: float = rad_to_deg(atan2(g.heading().x, g.heading().z))
		crossed = crossed or (a > 30.0 and a < 60.0)
		if not c.turning:
			break
	check(not crossed, "never through the blocked headings")
	check(g.heading().angle_to(at.call(90.0)) < deg_to_rad(5.0), "and arrives at +90 degrees")
	_free_world(w)


func test_seated_she_does_not_turn_toward_an_impossible_heading() -> void:
	var w: Dictionary = _make_world()
	var g: Golem = _seated(w)
	var c: GolemSitCombat = g.sit_combat
	var east: Vector3 = Vector3(1, 0, 0)
	var pillar: Vector3 = g.sit_contacts(g.position, east)[2]
	_set_ground(w, pillar, 1.0, 45.0)
	check(not g.sit_heading_ok(east), "facing +x her hand would rest on the pillar")
	check(c.turn_way(east, c.free_arc()).sign == 0.0, "so she cannot turn there")
	var foe_at: Vector3 = g.position + east * 30.0
	_foe(w, foe_at.x, foe_at.z, 100000)
	for i in range(20):
		g.tick(TICK)
	check(not c.turning, "a foe that way: she does not turn (and cannot strike it)")
	_free_world(w)


## Kleine Golems an grossen (Nutzervorgabe 2026-11-18): wer hoechstens bis zu den Knien des anderen
## reicht, haelt nur Abstand zu dessen Beinbereich (60 % seines Koerperradius).
func test_a_knee_high_golem_meets_only_the_big_ones_legs() -> void:
	var w: Dictionary = _make_world()
	var big: Golem = _golem(w, 0, Vector3(40, 5, 40))
	while not big.is_full_size():
		big._credit_kill()
	var small: Golem = _golem(w, 1, Vector3(70, 5, 70))
	_level_to(small, 6)
	check(small.height_m() <= big.height_m() * Balance.GOLEM_KNEE_HEIGHT_SHARE, "(%.1f m next to %.1f m: knee high)" % [small.height_m(), big.height_m()])
	var legs: float = (small.trample_radius() + big.trample_radius() * Balance.GOLEM_LEG_RADIUS_SHARE) * Balance.GOLEM_BODY_GAP
	check_near(small._golem_need(big), legs, "the small one keeps clear of the legs only (%.1f m)" % legs)
	check_near(big._golem_need(small), legs, "the same distance for both")
	var mid: Golem = _golem(w, 1, Vector3(90, 5, 40))
	while mid.height_m() < big.height_m() * 0.5:
		mid._credit_kill()
	check_near(mid._golem_need(big), (mid.trample_radius() + big.trample_radius()) * Balance.GOLEM_BODY_GAP,
		"a golem half as tall keeps the whole body's distance")
	# In play: closer than the whole body's distance, but clear of the legs — nobody is pushed.
	small.position = big.position + Vector3(legs + 0.5, 0, 0)
	var at: Vector3 = small.position
	for i in range(20):
		small._tick_golem_separation(TICK)
	check(small.position.distance_to(at) < 0.01, "standing at her legs, the small one is not pushed away")
	_free_world(w)


## Kein grundloses Drehen (Bugmeldung 2026-11-18): zu einem Feind, den nach dem Drehen keine Zone
## erreichen koennte, dreht sie sich nicht.
func test_seated_she_does_not_turn_toward_a_foe_no_zone_could_reach() -> void:
	var w: Dictionary = _make_world()
	var g: Golem = _seated(w)
	var c: GolemSitCombat = g.sit_combat
	var far: Vector3 = g.position + Vector3(1, 0, 0) * (c._scan_radius() + 8.0)
	check(_flat(far, g.position) < g.aggro_radius(), "(the foe stands within her aggro radius)")
	_foe(w, far.x, far.z, 100000)
	for i in range(30):
		g.tick(TICK)
	check(not c.turning and g.heading().angle_to(Vector3(0, 0, 1)) < 0.01, "beyond every zone: she does not turn")
	_free_world(w)


## Wird die Sitzlage unmoeglich (gewachsen, Boden veraendert), dreht sie sich, bis sie wieder sitzen
## kann — gibt es keine moegliche Richtung, steht sie auf (Nutzervorgabe 2026-11-18).
func test_seated_she_turns_out_of_an_impossible_pose_or_gets_up() -> void:
	var w: Dictionary = _make_world()
	var g: Golem = _seated(w)
	var c: GolemSitCombat = g.sit_combat
	var foot: Vector3 = g.sit_contacts(g.position, g.heading())[0]
	_set_ground(w, foot, 0.5, 45.0)
	check(not g.sit_heading_ok(g.heading()), "a pillar under her foot: this pose is impossible now")
	_tick_golem_until(g, func() -> bool: return c.turning, 10)
	check(c.turning and c._turn_escape, "she turns out of it")
	_tick_golem_until(g, func() -> bool: return not c.turning, 300)
	check(g.sit_heading_ok(g.heading()) and g.is_sitting(), "and sits where she can")
	_free_world(w)
	# All round impossible: a wall where her feet and hands rest, in every direction.
	var w2: Dictionary = _make_world()
	var g2: Golem = _seated(w2)
	var c2: GolemSitCombat = g2.sit_combat
	var near_r: float = INF
	var far_r: float = 0.0
	for p in g2.sit_contacts(g2.position, g2.heading()):
		near_r = minf(near_r, _flat(p, g2.position))
		far_r = maxf(far_r, _flat(p, g2.position))
	var td: TerrainData = w2.td
	for vz in range(td.verts):
		for vx in range(td.verts):
			var d: float = Vector2(float(vx) - g2.position.x, float(vz) - g2.position.z).length()
			if d >= near_r - 1.0 and d <= far_r + 1.0:
				td.heights[vz * td.verts + vx] = 45.0
	check(not g2.sit_heading_ok(g2.heading()), "(a wall all round)")
	for i in range(10):
		g2.tick(TICK)
	check(not g2._wants_sit, "no heading works: she gets up")
	_free_world(w2)


## Dreht sie sich fuer einen besseren Plan, kommt zwischendurch kein Angriff (Nutzervorgabe 2026-11-18).
func test_seated_she_does_not_strike_while_she_turns() -> void:
	var w: Dictionary = _make_world()
	var g: Golem = _seated(w)
	var c: GolemSitCombat = g.sit_combat
	var fwd: Vector3 = g.heading()
	var turned: Vector3 = -fwd   # behind her: no zone reaches there (her wipe reaches a quarter turn's spot)
	var saved: Vector3 = g._heading
	g._heading = turned
	var there: Vector3 = c.stomp_point(1.0)
	g._heading = saved
	# Since 2026-12-06 (golem no longer squashed, hands and feet a tenth closer, circles as big as before) the
	# hand stomp reaches that spot: move it away from her until no zone touches the group.
	var away: Vector3 = (there - g.position).normalized()
	var spots: Array[Vector3] = []
	for step in range(12):
		spots.clear()
		for i in range(6):
			var a: float = TAU * float(i) / 6.0
			spots.append(there + Vector3(cos(a), 0.0, sin(a)))
		var touched: bool = false
		for k in GolemSitCombat.TABLE_KEY:
			for q in spots:
				touched = touched or c.in_area(k, q)
		if not touched:
			break
		there += away * 0.5
	for q in spots:
		_foe(w, q.x, q.z, 100000)
	_tick_golem_until(g, func() -> bool: return c.turning, 40)
	check(c.turning, "six foes a quarter turn away: she turns")
	var struck: bool = false
	var ticks: int = 0
	while c.turning and ticks < 300:
		g.tick(TICK)
		ticks += 1
		struck = struck or (c.turning and c.is_busy())
	check(not struck, "no attack on the way")
	_free_world(w)


## Bugmeldung 2026-11-18: sie drehte manchmal genau falsch herum. Laeuft das Ziel, zu dem sie sich
## dreht, auf die andere Seite ihrer Blickrichtung, dreht sie den kurzen Weg dorthin — nicht weiter
## die ganze Runde in der ersten Richtung.
func test_seated_she_turns_the_short_way_when_the_target_crosses() -> void:
	var w: Dictionary = _make_world()
	var g: Golem = _seated(w)
	var c: GolemSitCombat = g.sit_combat
	var at: Callable = func(deg: float) -> Vector3:
		var a: float = deg_to_rad(deg)
		return Vector3(sin(a), 0.0, cos(a))
	var p: Vector3 = g.position + at.call(60.0) * 30.0
	var foe: Unit = _foe(w, p.x, p.z, 100000)
	_tick_golem_until(g, func() -> bool: return c.turning, 20)
	check(c.turning and c._turn_sign > 0.0, "she turns toward +60 degrees")
	for i in range(2):   # (still on her way: tripled turn rate since 2026-11-19)
		g.tick(TICK)
	check(c.turning, "(still turning when it crosses)")
	var q: Vector3 = g.position + at.call(-40.0) * 30.0
	foe.position = q
	foe._sync_soa_pos()
	var worst: float = 0.0
	for i in range(300):
		g.tick(TICK)
		var a: float = rad_to_deg(atan2(g.heading().x, g.heading().z))
		worst = maxf(worst, absf(a))
		if not c.turning:
			break
	check(worst < 90.0, "it ran across to -40 degrees: she turns back the short way (never past %.0f degrees)" % worst)
	check(g.heading().angle_to(at.call(-40.0)) < deg_to_rad(5.0), "and faces it (%.1f deg off)" % rad_to_deg(g.heading().angle_to(at.call(-40.0))))
	_free_world(w)


## Dauer des Streckens mit der Groesse (Nutzervorgabe 2026-11-18): 1 s bei Startgroesse, leicht exponentiell
## bis 4 s bei 120 m — am Anfang waechst sie kaum.
func test_the_stretch_takes_longer_the_bigger_she_is() -> void:
	check_near(Golem.grow_time_for(Balance.GOLEM_HEIGHT), 1.0, "starting size: 1 s")
	check_near(Golem.grow_time_for(2.0), 1.0, "smaller (the 2-m demon golem): still 1 s")
	check_near(Golem.grow_time_for(120.0), 4.0, "120 m: 4 s")
	var mid: float = Golem.grow_time_for((Balance.GOLEM_HEIGHT + 120.0) * 0.5)
	check(mid < 2.5 and mid > 1.0, "half way it is still well below the straight line (%.2f s)" % mid)
	check(Golem.grow_time_for(30.0) < 1.5, "30 m: hardly longer (%.2f s)" % Golem.grow_time_for(30.0))


## Im Sitzen reiht sich das Strecken ein (Nutzervorgabe 2026-11-18): erst wenn kein Angriff mehr aussteht;
## solange es aussteht und laeuft, kommt kein neuer Angriff.
func test_seated_the_stretch_queues_behind_her_attacks() -> void:
	var w: Dictionary = _make_world()
	var g: Golem = _seated(w)
	var c: GolemSitCombat = g.sit_combat
	var sl: Vector3 = c.stomp_point(1.0)
	_foe(w, sl.x, sl.z, 100000)
	_tick_golem_until(g, func() -> bool: return c.is_busy(), 20)
	check(c.is_busy(), "(she winds up a stomp)")
	g._queue_stretch()
	g.tick(TICK)
	check(not g.sit_stretching() and g._stretch_queued, "the stretch waits while the attack is wound up")
	_tick_golem_until(g, func() -> bool: return g.sit_stretching(), 30)
	check(g.sit_stretching() and not c.is_busy(), "it starts once the attack has landed")
	var struck: bool = false
	var ticks: int = 0
	while g.sit_stretching() and ticks < 100:
		g.tick(TICK)
		ticks += 1
		# (A channel that came free during the stretch strikes in the very tick it ends: no idle after it.)
		struck = struck or g.sit_stretching() and (c.pending[GolemSitCombat.CH_LEGS] != &"" or c.pending[GolemSitCombat.CH_ARMS] != &"")
	check(not struck, "no attack while she stretches")
	check_near(float(ticks) * TICK, g.grow_time(), "it takes her stretch time (%.1f s)" % (float(ticks) * TICK), TICK * 1.5)
	_free_world(w)


## Erreicht kein Glied einen Feind, dreht sie sich langsam zu ihm (um den Po) — und
## greift waehrenddessen nicht an.
func test_sitting_she_turns_slowly_toward_an_enemy_out_of_reach() -> void:
	var w: Dictionary = _make_world()
	var g: Golem = _seated(w)
	var c: GolemSitCombat = g.sit_combat
	var seat: Vector3 = g.position
	# Behind her on the left (160 degrees off her heading, 18 m): no arm's cone and not the
	# hand stomp behind her reach it; once she faces it, her foot and leg do.
	var foe: Unit = _foe(w, seat.x + 6.0, seat.z - 17.0, 100000)
	var reaches: bool = false
	for kind in [GolemSitCombat.STOMP_L, GolemSitCombat.STOMP_R, GolemSitCombat.KICK_L, GolemSitCombat.KICK_R,
			GolemSitCombat.WIPE_L, GolemSitCombat.WIPE_R]:
		reaches = reaches or c.in_area(kind, foe.position)
	check(not reaches, "no limb reaches the foe")
	g.tick(TICK)
	g.tick(TICK)
	g.tick(TICK)
	check(c.turning and g.is_sit_turning(), "she turns toward it")
	check(g._sit_base_clip() == GolemSitAnim.CLIP_TURN_L, "to the left: sit_turn_l")
	# In a fight the combat rest would hold arms, legs and head still — the turn clip moves just those
	# (user report 2026-11-19: the turn animation was gone). While she turns it stays off.
	c._since_attack = [0.0, 0.0]
	c._attack_cycle = [1.0, 1.0]
	check(c.rest_wanted(GolemSitCombat.CH_LEGS) and c.rest_wanted(GolemSitCombat.CH_ARMS), "(just struck: the channels want their rest)")
	check(not g.sit_rest_wanted(GolemSitCombat.CH_LEGS) and not g.sit_rest_wanted(GolemSitCombat.CH_ARMS),
		"turning: no combat rest over the turn clip")
	if g._anim != null and g._anim.has_animation(GolemSitAnim.CLIP_TURN_L):
		check(g._anim.get_animation(GolemSitAnim.CLIP_TURN_L).loop_mode == Animation.LOOP_LINEAR,
			"the turn clip loops (it froze after one pass)")
	check_near(g.turn_rate(), Golem.sit_turn_rate_at(g.height_m()), "the seated turn rate of her height")
	# User spec 2026-11-19: 31,2 deg/s at 80 m, with the root of the size below and above (was linear
	# from 99 deg/s at 30 m — far too quick there).
	check_near(rad_to_deg(Golem.sit_turn_rate_at(80.0)), 28.08, "80 m: 28,1 deg/s (-10 %, 2026-11-19)", 0.01)
	# Flatter than the root since 2026-11-20: at 30 m 20 % slower than with the root, at 80 m the same.
	check_near(rad_to_deg(Golem.sit_turn_rate_at(30.0)), 28.08 * sqrt(80.0 / 30.0) * 0.8 * 0.9, "30 m: 33,0 deg/s, 80 % of the root law, then -10 % (2026-11-20)", 0.05)
	check_near(Golem.sit_turn_rate_at(45.0) * pow(45.0, Balance.GOLEM_SIT_TURN_EXPONENT), Golem.sit_turn_rate_at(60.0) * pow(60.0, Balance.GOLEM_SIT_TURN_EXPONENT),
		"rate x height to the power of the exponent stays the same", 0.000001)
	check_near(rad_to_deg(Golem.sit_turn_rate_at(120.0)), 28.08 * pow(80.0 / 120.0, Balance.GOLEM_SIT_TURN_EXPONENT), "beyond 80 m on by the same law (25,1 deg/s at 120 m)", 0.01)
	check_near(Golem.sit_turn_rate_at(20.0), Golem.sit_turn_rate_at(Balance.GOLEM_SIT_MIN_HEIGHT), "below the sit height as at it")
	# The turn clip steps at the real turn rate, so the feet do not slide (user spec 2026-11-19).
	check_near(rad_to_deg(GolemSitAnim.TURN_CLIP_RATE), 11.94, "the turn clip at 1x: 11,9 deg/s under the feet", 0.01)
	if g._sit_anim != null and g._sit_anim.is_active():
		g.tick(TICK)
		check_near(g._sit_anim.turn_speed(), minf(g.turn_rate() / GolemSitAnim.TURN_CLIP_RATE,
			Balance.GOLEM_SIT_TURN_CLIP_MAX_LOOPS * g._sit_anim.turn_clip_length()),
			"the turn clip plays at turn rate / clip rate (%.2fx)" % g._sit_anim.turn_speed(), 0.3)
	var struck: bool = false
	var ticks: int = 0
	while c.turning and ticks < 400:
		g.tick(TICK)
		ticks += 1
		struck = struck or (c.turning and c.is_busy())
	check(not c.turning, "she has turned (%.1f s)" % (float(ticks) * TICK))
	check(not struck, "no attack while turning")
	check(_flat(g.position, seat) < 0.01, "she turned about her hips, on the spot")
	check(g._seat_fwd.is_equal_approx(g.heading()), "the seat turned with her")
	_tick_golem_until(g, func() -> bool: return foe.health < 100000, 100)
	check(foe.health < 100000, "then a limb reaches it")
	_free_world(w)


## Die Animationsebenen: Beine, Arme und Koerper getrennt; ohne die Clips bleibt der
## Baum aus. Seit 2026-11-17 bringt das Modell die Clips mit (sit_stomp_l ...); fehlen
## sie einem Modell, laeuft der Test mit einem Ersatzclip (der Tritt als sit_stomp_l).
func test_sit_animation_layers_filter_legs_and_arms() -> void:
	var root: Node3D = (load("res://assets/models/units/golem.glb") as PackedScene).instantiate()
	(Engine.get_main_loop() as SceneTree).root.add_child(root)
	var player: AnimationPlayer = root.find_children("*", "AnimationPlayer", true, false)[0]
	var layers: GolemSitAnim = GolemSitAnim.new(player)
	var has_clips: bool = player.has_animation(&"sit_stomp_l")
	check(layers.tree != null, "the tree is built")
	check(layers.usable() == has_clips, "it is in use exactly when the model brings sit attack clips")
	# Seit 2026-11-21 bringt das Modell die Zehenknochen mit (leftToes, rightToes: der Schuh
	# knickt in grow und walk am Ballen) - sie zaehlen zu den Beinen: 8 statt 6 Spuren.
	# Seit 2026-12-26 dazu je Bein zwei Streckknochen am Knoechel (left/rightFootFront, ...Back): 12.
	check(layers.leg_paths.size() == 12 and layers.arm_paths.size() == 8,
		"12 leg and 8 arm tracks (%d / %d)" % [layers.leg_paths.size(), layers.arm_paths.size()])
	for bone in ["leftFootFront", "leftFootBack", "rightFootFront", "rightFootBack"]:
		check(layers.leg_paths.any(func(path: NodePath) -> bool: return str(path).ends_with(":" + bone)),
			"the ankle bone %s moves with the legs" % bone)
	var legs: AnimationNodeOneShot = layers._blend.get_node(&"legs") as AnimationNodeOneShot
	var arms: AnimationNodeOneShot = layers._blend.get_node(&"arms") as AnimationNodeOneShot
	var leg_path: NodePath = layers.leg_paths[0]
	var arm_path: NodePath = layers.arm_paths[0]
	check(legs.is_path_filtered(leg_path) and not legs.is_path_filtered(arm_path), "the leg layer moves only legs")
	check(arms.is_path_filtered(arm_path) and not arms.is_path_filtered(leg_path), "the arm layer moves only arms")
	check(layers.head_paths.size() == 2 and arms.is_path_filtered(layers.head_paths[0])
		and arms.is_path_filtered(layers.head_paths[1]) and not legs.is_path_filtered(layers.head_paths[0]),
		"... and neck and head (%d tracks): the head turns with the wipe" % layers.head_paths.size())
	check(not (layers._blend.get_node(&"full") as AnimationNodeOneShot).filter_enabled, "the body layer moves everything")
	var arm_torso: AnimationNodeOneShot = layers._blend.get_node(&"arm_torso") as AnimationNodeOneShot
	check(layers.torso_paths.size() >= 2 and arm_torso.is_path_filtered(layers.torso_paths[0])
		and arm_torso.is_path_filtered(arm_path) and arm_torso.is_path_filtered(layers.head_paths[1])
		and not arm_torso.is_path_filtered(leg_path) and not arms.is_path_filtered(layers.torso_paths[0]),
		"the arm+torso layer (side hand slam): arms, upper body (%d tracks), neck and head, no legs; the wipe's layer keeps the upper body still" % layers.torso_paths.size())
	if not has_clips:
		var lib: AnimationLibrary = player.get_animation_library(&"")
		lib.add_animation(&"sit_stomp_l", player.get_animation(&"kick").duplicate())
	check(layers.usable(), "with a sit clip the layers come into use")
	layers.set_active(true)
	check(layers.fire(GolemSitAnim.LAYER_LEGS, &"sit_stomp_l", 0.7), "the stomp fires on the leg layer")
	check(not layers.fire(GolemSitAnim.LAYER_ARMS, &"sit_no_such_clip", 0.35), "a missing clip does not")
	layers.tree.advance(0.05)
	check(layers.layer_running(GolemSitAnim.LAYER_LEGS) and not layers.layer_running(GolemSitAnim.LAYER_ARMS),
		"the leg layer runs, the arm layer does not")
	check_near(float(layers.tree.get("parameters/legs_speed/scale")), 0.35 / 0.7,
		"played so that the impact meets the wind-up", 0.0001)
	if player.has_animation(GolemSitAnim.CLIP_TURN_L):
		layers.set_base(GolemSitAnim.CLIP_TURN_L)
		layers.tree.advance(0.05)
		check(String(layers.tree.get("parameters/base/current_state")) == "turn_l",
			"turning: the base blends over to sit_turn_l (%s)" % str(layers.tree.get("parameters/base/current_state")))
	root.queue_free()


## KAMPFRUHE (Nutzermeldung 2026-11-19): zwischen zwei Angriffen spielte sit_idle durch — der Kopf zuckte in
## die Idle-Bewegung und wurde beim naechsten Angriff wieder herausgerissen. Im Kampf halten Beine bzw. Arme
## mit Nacken, Kopf und Oberkoerper die Ruhehaltung (erstes Bild von sit_idle, darin beginnen und enden
## alle Sitzangriffsclips); ein- und ausgeblendet.
func test_sit_combat_rest_holds_the_rest_pose_of_its_limbs() -> void:
	var root: Node3D = (load("res://assets/models/units/golem.glb") as PackedScene).instantiate()
	(Engine.get_main_loop() as SceneTree).root.add_child(root)
	var player: AnimationPlayer = root.find_children("*", "AnimationPlayer", true, false)[0]
	var layers: GolemSitAnim = GolemSitAnim.new(player)
	var rest_legs: AnimationNodeBlend2 = layers._blend.get_node(&"rest_legs") as AnimationNodeBlend2
	var rest_arms: AnimationNodeBlend2 = layers._blend.get_node(&"rest_arms") as AnimationNodeBlend2
	var leg_path: NodePath = layers.leg_paths[0]
	var head_path: NodePath = layers.head_paths[layers.head_paths.size() - 1]
	check(rest_legs.is_path_filtered(leg_path) and not rest_legs.is_path_filtered(head_path), "the leg rest holds only the legs")
	check(rest_arms.is_path_filtered(head_path) and rest_arms.is_path_filtered(layers.arm_paths[0])
		and rest_arms.is_path_filtered(layers.torso_paths[0]) and not rest_arms.is_path_filtered(leg_path),
		"the arm rest holds arms, neck, head and upper body, no legs")
	layers.update_rest(false, true, GolemSitAnim.REST_FADE_IN * 0.5)
	check_near(layers.rest_amount(GolemSitAnim.REST_ARMS), 0.5, "it blends in over REST_FADE_IN", 0.001)
	check_near(layers.rest_amount(GolemSitAnim.REST_LEGS), 0.0, "the legs stay with the idle")
	check_near(float(layers.tree.get("parameters/rest_arms/blend_amount")), 0.5, "the tree takes it", 0.001)
	check_near(float(layers.tree.get("parameters/rest_arms_hold/scale")), 0.0, "the rest pose stands still (frame 0)")
	# (The poses themselves only show with real frames: tests/diag_golem_sit_rest_pose.gd measures the head.)
	layers.update_rest(false, true, 1.0)
	layers.update_rest(false, false, GolemSitAnim.REST_FADE_OUT * 0.5)
	check_near(layers.rest_amount(GolemSitAnim.REST_ARMS), 0.5, "and blends out more slowly, over REST_FADE_OUT", 0.001)
	root.queue_free()


## Kampfruhe und Takt im Sitzkampf: Beine wie Arme wollen die Ruhehaltung, solange eines ihrer Angriffe
## einen Feind erreicht oder ihr letzter Angriff weniger als COMBAT_REST_HOLD nach seiner Abklingzeit
## zurueckliegt. Ein frei gewordener Kanal waehlt sofort neu (nicht erst im 0,25-s-Takt), es bleibt keine
## Luecke zwischen zwei Angriffen.
func test_sit_combat_rest_and_attacks_follow_without_a_gap() -> void:
	var w: Dictionary = _make_world()
	var g: Golem = _seated(w)
	var c: GolemSitCombat = g.sit_combat
	var legs: int = GolemSitCombat.CH_LEGS
	check(not c.rest_wanted(legs) and not c.rest_wanted(GolemSitCombat.CH_ARMS), "no foe, no attack: the idle plays")
	var sl: Vector3 = c.stomp_point(1.0)
	var foe: Unit = _foe(w, sl.x + c.stomp_radius() * 0.5, sl.z, 100000)
	_tick_golem_until(g, func() -> bool: return c.pending[legs] != &"")
	check(c.rest_wanted(legs), "a leg attack wound up: the legs hold the rest pose")
	var cd: float = c.cooldown_of(c.pending[legs])
	_tick_golem_until(g, func() -> bool: return c.pending[legs] == &"")
	var n: int = _tick_golem_until(g, func() -> bool: return c.pending[legs] != &"")
	check(c.pending[legs] != &"", "she strikes again")
	check(c._since_attack[legs] < TICK + 0.0001 and float(n) * TICK > 0.0,
		"the next one starts the tick her legs come free")
	check(c._attack_cycle[legs] <= cd + 0.0001, "after the cooldown (%.2f s)" % cd)
	check(c.rest_wanted(legs), "still in combat: the legs keep the rest pose")
	foe.position = g.position + Vector3(200, 0, 0)   # far out of reach
	_tick_golem_until(g, func() -> bool: return c.pending[legs] == &"")
	_tick_golem_until(g, func() -> bool: return not c.rest_wanted(legs),
		int(ceil((cd + GolemSitCombat.COMBAT_REST_HOLD + 1.0) / TICK)))
	check(not c.rest_wanted(legs), "nothing in reach any more: after COMBAT_REST_HOLD the idle comes back")
	check(c._since_attack[legs] >= c._attack_cycle[legs] + GolemSitCombat.COMBAT_REST_HOLD - TICK,
		"not before the hold ran out (%.2f s after the attack)" % c._since_attack[legs])
	_free_world(w)


# --- Krebsgang (Nutzervorgabe 2026-11-18) -----------------------------------------------

## Eine sitzende Golemin bei (64, 40), Blick +z, mit dem Schalter "Stationaer" aus.
func _crab_golem(w: Dictionary, at: Vector3 = Vector3(64, 5, 40)) -> Golem:
	var g: Golem = _sit_golem(w, 0, at)
	g.sit_attacks_enabled = false
	_sit_until_seated(w, g)
	g.set_sit_stationary(false)
	return g


## Laeuft die Welt, bis `cond` gilt (oder das Limit); gibt die Zahl der Ticks zurueck.
func _run_until(w: Dictionary, cond: Callable, limit: int = 2000) -> int:
	var ticks: int = 0
	while not cond.call() and ticks < limit:
		_tick_world(w)
		ticks += 1
	return ticks


## Schalter "Stationaer": ein frischer Golem ist stationaer (wie bisher, Bewegungsbefehle im Sitzen
## prallen ab); aus, nimmt die Sitzende Bewegungsbefehle an.
func test_crab_switch_stationary_decides_whether_she_takes_orders() -> void:
	var w: Dictionary = _make_world()
	var g: Golem = _sit_golem(w, 0, Vector3(64, 5, 40))
	check(g.sit_stationary, "a fresh golem is stationary")
	check(_sit_until_seated(w, g), "she sits")
	var sel: Array[Unit] = [g]
	check(w.commands.order_move(sel, Vector3(64, 5, 70)) == 0 and g.sit_refuses_orders(),
		"stationary: the move order reaches nobody")
	check(w.commands.set_golem_stationary(sel, false) == 1 and not g.sit_stationary, "switched off")
	check(not g.sit_refuses_orders() and not g.can_take_orders(),
		"now move and attack orders reach her (the unit logic still may not start anything on its own)")
	check(w.commands.order_move(sel, Vector3(64, 5, 70)) == 1, "the move order reaches her")
	_tick_world(w)
	check(g._crab == Golem.CRAB_UP and g.is_sitting(), "she lifts her bottom (crab_up), still in the sit stance")
	check_near(g._crab_time, g.crab_switch_time(), "crab_up takes crab_switch_time()", 0.0001)
	g.set_sit_stationary(true)
	_run_until(w, func() -> bool: return not g.is_crabbing(), 200)
	check(g.is_sitting() and not g.is_crabbing() and g.crab_goal() == Vector3.INF,
		"switched on again during the crawl: she sits down where she is")
	_free_world(w)


## Bewegungsbefehl im Sitzen: crab_up -> Krebsgang zum Ziel (ein Drittel des Lauftempos, Fuesse voran)
## -> crab_down -> sitzt wieder; der Sitzschaden trifft, wer am neuen Platz darunter liegt.
func test_crab_walk_follows_a_move_order_and_sits_again() -> void:
	var w: Dictionary = _make_world()
	var g: Golem = _crab_golem(w)
	var start: Vector3 = g.position
	var goal: Vector3 = Vector3(64, 5, start.z + 30.0)
	g.order_move(goal)
	_run_until(w, func() -> bool: return g._crab == Golem.CRAB_STAND, 100)
	check(g._crab == Golem.CRAB_STAND, "in the crab stand")
	_run_until(w, func() -> bool: return g.state == Unit.State.MOVE, 20)
	for i in range(5):
		_tick_world(w)
	var a: Vector3 = g.position
	for i in range(10):
		_tick_world(w)
	var v: float = _flat(g.position, a) / (10.0 * TICK)
	check_near(v, g.current_speed() * Balance.GOLEM_CRAB_SPEED_SHARE, "she crawls at %d %% of her walking speed (%.2f m/s)" % [roundi(Balance.GOLEM_CRAB_SPEED_SHARE * 100.0), v], 0.05)
	check(g.heading().dot(Vector3(0, 0, 1)) > 0.99 and g.position.z > a.z, "feet first, the way she faces")
	check(g._seat_center == g.position, "her middle moves with her (the seat layout follows)")
	# Someone at the goal, under the new seat.
	var victim: Unit = _foe(w, goal.x, goal.z, 100000)
	_run_until(w, func() -> bool: return not g.is_crabbing(), 2000)
	check(g.is_sitting() and not g.is_crabbing() and not g.is_switching_stance(), "she sits again")
	check(_flat(g.position, goal) < 1.0, "at the goal (%.2f m off)" % _flat(g.position, goal))
	check(g.sit_victims().has(victim) and victim.health < 100000,
		"the sit damage strikes who is under the new seat")
	check_near(g.target_radius(), g.selection_ring_radius() * Balance.GOLEM_TARGET_RADIUS_SHARE
		* Balance.GOLEM_SIT_TARGET_RADIUS_FACTOR * g.body_footprint_scale(), "seated again: the seated target radius", 0.001)
	_free_world(w)


## Im Krebsstand ist der Koerper Kollisions- und Trefferkreis: groesser als im Stand, auch fuer den
## UnitManager, das Katapult und den Abstand der Golems.
func test_crab_stand_body_is_the_collision_and_hit_circle() -> void:
	var w: Dictionary = _make_world()
	var g: Golem = _crab_golem(w)
	var seated_radius: float = g.target_radius()
	check(g.collision_radius() == g.trample_radius(), "seated: the body circle as before")
	g.order_move(g.position + Vector3(0, 0, 40))
	_run_until(w, func() -> bool: return g._crab == Golem.CRAB_STAND, 100)
	var body: float = g.crab_body_radius()
	check_near(body, Balance.GOLEM_CRAB_BODY_RADIUS * g.model_scale().z * g.size_factor(), "the crab body radius")
	check(body > g.trample_radius() and body > seated_radius, "bigger than her body circle and her seated target radius")
	check_near(g.collision_radius(), body, "collision circle = her whole body")
	check_near(g.target_radius(), body, "hit circle the same (user spec)")
	check_near(w.um.soa_reach[g._idx], body, "the manager knows", 0.0001)
	check_near(g.body_hit_radius(), body, "the catapult hits all of her")
	var other: Golem = _golem(w, 0, Vector3(20, 5, 20))
	check_near(g._golem_need(other), Golem.golem_pair_need(body, g.height_m(), other.trample_radius(), other.height_m()),
		"other golems keep clear of her whole body")
	check(not g.is_rooted(), "in the crab stand she can be pushed like a walker")
	_free_world(w)


## Trampeln im Krebsgang: nur unter den vier Gliedern (nicht unter dem Bauch), die Zielobergrenze
## gilt fuer alle vier zusammen; eigene Einheiten nie.
func test_crab_walk_tramples_under_the_four_limbs_with_one_cap() -> void:
	var w: Dictionary = _make_world()
	var g: Golem = _crab_golem(w)
	g.order_move(g.position + Vector3(0, 0, 40))
	_run_until(w, func() -> bool: return g._crab == Golem.CRAB_STAND, 100)
	check(g.crab_walking(), "crawling")
	var limbs: Array[Vector3] = g.crab_contacts()
	var r: float = g.crab_limb_radius()
	check(r > 1.0 and r < g.trample_radius(), "a limb treads a smaller circle than the body (%.2f m)" % r)
	var belly: Unit = _foe(w, g.position.x, g.position.z, 1000)
	var foot: Unit = _foe(w, limbs[0].x, limbs[0].z, 1000)
	var hand: Unit = _foe(w, limbs[3].x, limbs[3].z, 1000)
	var own: Unit = _spawn(w, BRAVE_SCENE, 0, Vector3(limbs[1].x, 5, limbs[1].z))
	g._tick_pos = g.position - Vector3(0, 0, 1)
	g._tick_trample(TICK)
	check(foot.health < 1000 and hand.health < 1000, "under a foot and under a hand: trampled")
	check(belly.health == 1000, "under her belly: not")
	check(own.health == own.max_health, "her own: never")
	# The cap counts for all four limbs together.
	g._trampled.clear()
	var crowd: Array[Unit] = []
	for i in range(g.max_targets() + 4):
		var p: Vector3 = limbs[i % 4]
		crowd.append(_foe(w, p.x + 0.1 * float(i / 4), p.z, 1000))
	g._tick_pos = g.position - Vector3(0, 0, 1)
	g._tick_trample(TICK)
	var hit: int = 0
	for u in crowd:
		if u.health < 1000:
			hit += 1
	check(hit == g.max_targets() - 2, "the cap holds for all four limbs (%d hit, cap %d, 2 places still taken)" % [hit, g.max_targets()])
	_free_world(w)


## Angriffsbefehl im Sitzen: sie krabbelt, bis ein Sitzangriff das Ziel erreicht, setzt sich und
## greift an. Ohne Befehl krabbelt sie zu Feinden in Aggro-Reichweite, die sie im Sitzen nicht
## erreicht; stationaer nicht.
func test_crab_walk_takes_her_within_reach_of_a_target() -> void:
	var w: Dictionary = _make_world()
	var g: Golem = _crab_golem(w)
	var foe: Unit = _foe(w, 64.0, g.position.z + 45.0, 100000)
	check(not g._crab_reaches(foe) and _flat(g.position, foe.position) < g.aggro_radius(),
		"a foe in her aggro radius, out of her reach from the seat")
	var sel: Array[Unit] = [g]
	w.commands.order_attack(sel, foe)
	check(g.crab_target() == foe and g._crab_focus == foe, "she means to crawl to it")
	_run_until(w, func() -> bool: return g.is_crabbing(), 20)
	_run_until(w, func() -> bool: return not g.is_crabbing(), 2000)
	check(g.is_sitting() and g._crab_reaches(foe), "she sat down within reach of it")
	# Of her own accord: a stationary one stays, a mobile one crawls.
	var w2: Dictionary = _make_world()
	var still: Golem = _sit_golem(w2, 0, Vector3(64, 5, 40))
	_sit_until_seated(w2, still)
	var far: Unit = _foe(w2, 64.0, still.position.z + 45.0, 100000)
	for i in range(30):
		_tick_world(w2)
	check(not still.is_crabbing() and still.crab_target() == null, "stationary: she stays seated")
	still.set_sit_stationary(false)
	_run_until(w2, func() -> bool: return still.is_crabbing(), 40)
	check(still.is_crabbing() and still.crab_target() == far, "not stationary: she crawls toward the foe")
	_free_world(w)
	_free_world(w2)


## Aus dem Krebsgang darf sie sich auf Gebaeude setzen; feindliche Gebaeude unter der Sitzflaeche
## nehmen je Sitzschaden-Tick die Haelfte davon in Lebenspunkten, eigene nichts.
func test_crab_walk_sits_down_on_buildings() -> void:
	var w: Dictionary = _make_world()
	var g: Golem = _crab_golem(w)
	var goal: Vector3 = Vector3(64, 5, g.position.z + 25.0)
	var hut: Building = w.bm.place(HUT_SCENE, w.t1, Vector2i(int(goal.x) + 1, int(goal.z) - 1), 0, true)
	var own: Building = w.bm.place(HUT_SCENE, w.t0, Vector2i(int(goal.x) - 4, int(goal.z) - 1), 0, true)
	check(hut != null and own != null, "an enemy and an own hut at the goal")
	check(not g.seat_free(goal, Vector3(0, 0, 1), g.seat_half_extent()), "the seat at the goal touches them")
	g.order_move(goal)
	_run_until(w, func() -> bool: return g._crab == Golem.CRAB_DOWN, 2000)
	var hp: int = hut.health   # (her feet may have trampled it on the way)
	var own_hp: int = own.health
	_run_until(w, func() -> bool: return not g.is_crabbing(), 200)
	check(g.is_sitting() and _flat(g.position, goal) < 1.5, "she sat down on them (%.2f m off)" % _flat(g.position, goal))
	check(g.sit_buildings().has(hut) and not g.sit_buildings().has(own), "the enemy hut is under her, her own does not count")
	var dmg: int = g.building_damage_for(Balance.GOLEM_SIT_DAMAGE_MULT * g.trample_damage())
	check(hut.health == hp - dmg, "the enemy hut takes half the sit damage (%d -> %d)" % [hp, hut.health])
	check(own.health == own_hp, "her own hut nothing")
	_free_world(w)


## Ruft man sie im Krebsgang auf (Aufstehen), setzt sie sich erst und steht dann auf.
func test_crab_stand_up_sits_down_first() -> void:
	var w: Dictionary = _make_world()
	var g: Golem = _crab_golem(w)
	g.order_move(g.position + Vector3(0, 0, 40))
	_run_until(w, func() -> bool: return g.crab_walking() and g.state == Unit.State.MOVE, 100)
	check(g.stand_up(), "called up while crawling")
	_tick_world(w)
	check(g._crab == Golem.CRAB_DOWN and g.state == Unit.State.IDLE, "she stops and sits down first")
	_run_until(w, func() -> bool: return g.stance == Golem.STANCE_STAND and not g.is_sit_locked(), 400)
	check(g.stance == Golem.STANCE_STAND and not g.is_sit_locked() and not g.is_crabbing(), "then she stands")
	_free_world(w)


## Zeppelin-Zerstoerer: nur im Krebsstand, Zielbereich hinter dem Kopf. Der einzige Weg, aus dem
## Sitzen ein Luftschiff zu treffen — stationaer bleibt sie sitzen und trifft es nie.
func test_crab_strike_behind_her_head_brings_airships_down() -> void:
	var w: Dictionary = _make_world()
	var g: Golem = _sit_golem(w, 0, Vector3(64, 5, 70))
	_sit_until_seated(w, g)
	var behind: Vector3 = g.crab_air_center()
	check(_flat(behind, g.position) > g.seat_back_m(), "the area lies behind her head (%.1f m behind her middle)"
		% _flat(behind, g.position))
	var ship: Airship = _crewed_airship(w, 1, Vector3(behind.x, 5, behind.z))
	check(ship.auto_attackable(), "a crewed enemy airship behind her")
	for i in range(40):
		_tick_world(w)
	check(ship._hull_hits == 0 and not g.is_crabbing(), "stationary: seated she cannot strike it")
	g.set_sit_stationary(false)
	_run_until(w, func() -> bool: return g.crab_air_pending(), 200)
	check(g.crab_air_pending() and g._crab == Golem.CRAB_STAND, "not stationary: up into the crab stand, she winds up")
	check_near(g._crab_air_time + TICK, g.cooldown_for(Golem.ATTACK_SWAT) * Balance.GOLEM_CRAB_AIR_IMPACT / Golem.CRAB_HEADBUTT_LENGTH,
		"its clip fills the swat's cooldown, the impact at its share", TICK + 0.0001)
	check(g.in_crab_air_zone(ship.position), "the ship is in the area behind her head")
	_run_until(w, func() -> bool: return ship.state == Unit.State.DEAD, 400)
	check(ship.state == Unit.State.DEAD, "two strikes bring it down (%d hull hits)" % ship._hull_hits)
	_run_until(w, func() -> bool: return not g.is_crabbing(), 400)
	check(g.is_sitting() and not g.is_crabbing(), "nothing left to strike: she sits down again")
	_free_world(w)


## Ein Luftschiff in Aggro-Reichweite vor ihr (Bugmeldung 2026-11-18: sie fand keinen Weg, es hinter
## den Kopf zu bekommen): sie krabbelt heran, bis es so weit weg ist wie die Zone hinter ihrem Kopf,
## dreht ihm den Ruecken zu und schlaegt. Sehr nah krabbelt sie von ihm weg.
func test_crab_strike_she_gets_an_airship_behind_her_head() -> void:
	var w: Dictionary = _make_world()
	var g: Golem = _crab_golem(w)
	g.sit_attacks_enabled = true
	var ship: Airship = _crewed_airship(w, 1, Vector3(64, 5, g.position.z + 35.0))
	check(_flat(g.position, ship.position) <= g.aggro_radius(), "the ship is in her aggro radius")
	var plan: Array = g._crab_ship_goal(ship)
	var back: float = g.crab_air_back() * g.model_scale().z * g.size_factor()
	check(plan[0] != Vector3.INF and absf(_flat(plan[0], ship.position) - back) < 0.01 and plan[0].z < ship.position.z,
		"her goal lies short of the ship, as far from it as the area lies behind her")
	_run_until(w, func() -> bool: return g.crab_air_pending() or ship._hull_hits > 0, 1500)
	check(g.crab_air_pending() or ship._hull_hits > 0, "she gets it behind her head and strikes")
	check(g.in_crab_air_zone(ship.position), "the ship lies in the area behind her head")
	check(g.heading().dot(Vector3(0, 0, 1)) < 0.0, "she turned her back to it")
	check(g.position.z < ship.position.z, "without crawling under it")
	# Close by (about the area's distance): she only turns her back; very close she crawls away.
	g.position = Vector3(ship.position.x, g.position.y, ship.position.z - back)
	check(g._crab_ship_goal(ship)[0] == Vector3.INF and (g._crab_ship_goal(ship)[1] as Vector3).dot(Vector3(0, 0, -1)) > 0.99,
		"at the area's distance she only turns her back to it")
	g.position = Vector3(ship.position.x, g.position.y, ship.position.z - back * 0.3)
	var away: Array = g._crab_ship_goal(ship)
	check(away[0] != Vector3.INF and (away[1] as Vector3).dot(Vector3(0, 0, -1)) > 0.99, "very close she crawls away from it")
	_free_world(w)


## Vorrang (Bugmeldung 2026-11-18): steht ein Feind in Reichweite ihrer Sitzangriffe, steht sie fuer ein
## Luftschiff nicht auf; krabbelt sie von selbst einem Luftschiff nach und kommt ein Feind in Reichweite,
## setzt sie sich und kaempft.
func test_crab_foes_in_reach_go_before_an_airship() -> void:
	var w: Dictionary = _make_world()
	var g: Golem = _crab_golem(w)
	g.sit_attacks_enabled = true
	var ship: Airship = _crewed_airship(w, 1, Vector3(64, 5, g.position.z + 35.0))
	var feet: Vector3 = g.position + g.heading() * g.seat_back_m()
	var foe: Unit = _foe(w, feet.x, feet.z + 2.0, 100000)
	check(g._crab_reaches(foe), "a foe within reach of her sit attacks")
	for i in range(40):
		_tick_world(w)
	check(not g.is_crabbing() and foe.health < 100000, "she stays seated and strikes the foe (no crab walk for the ship)")
	foe.health = 1
	foe.take_damage(10, ship)
	_run_until(w, func() -> bool: return g._crab == Golem.CRAB_STAND and g.state == Unit.State.MOVE, 200)
	check(g.crab_target() == ship, "nothing in reach any more: she goes after the airship")
	var back_to_ship: Vector3 = Vector3(0, 0, -1)   # the ship lies at +z: she crawls with her back to it
	_run_until(w, func() -> bool: return g.heading().dot(back_to_ship) > 0.99, 100)
	var at: Vector3 = g.position + g.heading() * (g.seat_back_m() + 2.0)
	var second: Unit = _foe(w, at.x, at.z, 100000)
	_run_until(w, func() -> bool: return g._crab == Golem.CRAB_DOWN or not g.is_crabbing(), 20)
	check(g._crab == Golem.CRAB_DOWN or not g.is_crabbing(), "a foe comes within reach: she sits down to fight")
	check(g.crab_target() == null, "the airship is no longer her goal")
	check(second != null, "(foe placed)")
	_free_world(w)


## Herankommende abwarten (Nutzermeldung 2026-11-19: sie stand fuer einen Feind knapp ausserhalb des Suchradius auf,
## krabbelte ihm entgegen und setzte sich, sobald er ankam — 5 s ohne Angriff): kommt ein Feind naeher, bleibt sie
## sitzen, bis er in Reichweite ist — auch mit einem Luftschiff in der Naehe; steht er still, krabbelt sie hin.
func test_crab_lets_a_foe_coming_closer_come() -> void:
	for with_ship in [false, true]:
		var w: Dictionary = _make_world()
		var g: Golem = _crab_golem(w)
		g.sit_attacks_enabled = true
		if with_ship:
			_crewed_airship(w, 1, Vector3(g.position.x + 20.0, 5, g.position.z - 20.0))
		var far: float = g.sit_combat._scan_radius() + 3.0 if g.sit_combat != null else 37.0
		var foe: Unit = _foe(w, g.position.x, g.position.z + far, 100000)
		check(_flat(g.position, foe.position) < g.aggro_radius(), "(the foe is in her aggro radius, beyond the scan radius)")
		foe.order_move(g.position, false, true)
		var got_up: bool = false
		var ticks: int = 0
		while foe.health == 100000 and ticks < 300:
			_tick_world(w)
			ticks += 1
			got_up = got_up or g.is_crabbing()
		check(not got_up, "%s: she stays seated while it comes" % ("with an airship near" if with_ship else "no airship"))
		check(foe.health < 100000, "and strikes it when it arrives (%.1f s)" % (float(ticks) * TICK))
		_free_world(w)
	# A foe that stands still out of reach: she crawls to it.
	var w2: Dictionary = _make_world()
	var g2: Golem = _crab_golem(w2)
	g2.sit_attacks_enabled = true
	var still: Unit = _foe(w2, g2.position.x, g2.position.z + 37.0, 100000)
	_run_until(w2, func() -> bool: return g2.is_crabbing(), 100)
	check(g2.is_crabbing() and g2.crab_target() == still, "a foe standing still: she crawls to it")
	_free_world(w2)

## BEFOHLENER ZEPPELINANGRIFF IM SITZEN (Nutzermeldung 2026-11-19): der Rechtsklick auf ein Luftschiff ging
## an einen Deck-Passagier, den der Krebsgang fuer eine Einheit am Boden hielt — sie setzte sich "in
## Reichweite" und kaempfte darunter weiter. Jetzt wird das Schiff selbst ihr Ziel: auch mit einem Feind in
## Reichweite ihrer Sitzangriffe steht sie auf, krabbelt hin, ohne sich zwischendurch zu setzen, und schlaegt.
func test_crab_ordered_attack_on_an_airship_brings_it_down() -> void:
	var w: Dictionary = _make_world()
	var g: Golem = _crab_golem(w)
	g.sit_attacks_enabled = true
	var ship: Airship = _crewed_airship(w, 1, Vector3(64, 5, g.position.z + 35.0))
	var passenger: Unit = null
	for m in ship.crew:
		if is_instance_valid(m) and m.rides_airborne():
			passenger = m
	check(passenger != null and Golem.airship_of_rider(passenger) == ship, "a passenger rides on its deck")
	var feet: Vector3 = g.position + g.heading() * g.seat_back_m()
	var foe: Unit = _foe(w, feet.x, feet.z + 2.0, 100000)
	check(g._crab_reaches(foe), "a foe within reach of her sit attacks")
	# The player clicks on the passenger (or the ship: the same way through TribeCommands).
	w.commands.order_attack([g] as Array[Unit], passenger)
	check(g.crab_target() == ship and g._crab_focus == ship, "the order goes to the ship itself, not the passenger")
	_run_until(w, func() -> bool: return g._crab == Golem.CRAB_STAND and g.state == Unit.State.MOVE, 300)
	check(g._crab == Golem.CRAB_STAND and g.state == Unit.State.MOVE, "she gets up and crawls toward it, the foe beside her")
	var sat: bool = false
	var ticks: int = 0
	# (Until the ship is wrecked: falling it is no target any more, and she sits down again.)
	while ship._hull_hits < Balance.AIRSHIP_HULL_HITS and ticks < 1500:
		_tick_world(w)
		ticks += 1
		sat = sat or g._crab == Golem.CRAB_DOWN and ship._hull_hits < Balance.AIRSHIP_HULL_HITS   # (wrecked: she may sit)
	check(not sat, "she does not sit down on the way")
	check(ship._hull_hits >= Balance.AIRSHIP_HULL_HITS, "her headbutt brings it down (%d ticks, %d hull hits)" % [ticks, ship._hull_hits])
	_free_world(w)


## Schon im Krebsgang: ein Angriffsbefehl auf ein Luftschiff (Klick aufs Schiff) laesst sie nicht erst hinsetzen
## (Nutzermeldung 2026-11-19), auch wenn ein Feind in Reichweite ihrer Sitzangriffe kommt.
func test_crab_already_walking_takes_the_airship_order_without_sitting() -> void:
	var w: Dictionary = _make_world()
	var g: Golem = _crab_golem(w)
	g.sit_attacks_enabled = true
	var ship: Airship = _crewed_airship(w, 1, Vector3(64, 5, g.position.z + 40.0))
	g.order_move(g.position + Vector3(-12, 0, 0))
	_run_until(w, func() -> bool: return g._crab == Golem.CRAB_STAND and g.state == Unit.State.MOVE, 300)
	check(g._crab == Golem.CRAB_STAND and g.state == Unit.State.MOVE, "(she crawls to a move goal)")
	var near: Vector3 = g.position + g.heading() * (g.seat_back_m() + 2.0)
	var foe: Unit = _foe(w, near.x, near.z, 100000)
	w.commands.order_attack([g] as Array[Unit], ship)
	check(g.crab_target() == ship, "the ship is her goal now")
	var sat: bool = false
	var ticks: int = 0
	while ship._hull_hits < Balance.AIRSHIP_HULL_HITS and ticks < 1500:
		_tick_world(w)
		ticks += 1
		sat = sat or g._crab == Golem.CRAB_DOWN and ship._hull_hits < Balance.AIRSHIP_HULL_HITS   # (wrecked: she may sit)
	check(not sat, "she does not sit down first")
	check(ship._hull_hits >= Balance.AIRSHIP_HULL_HITS, "and brings it down (%d ticks)" % ticks)
	check(foe != null, "(foe placed)")
	_free_world(w)


## Im Stand (sobald sie Luftschiffe schlagen kann): der Befehl schickt sie unter das Schiff — auch ausserhalb
## des Verfolgungsradius und an Feinden vorbei —, sie schlaegt es herunter; ein anderer Befehl beendet das.
## Kann sie die Luft noch nicht treffen, nimmt sie den Befehl nicht an.
func test_standing_ordered_attack_on_an_airship_swats_it() -> void:
	var w: Dictionary = _make_world()
	var ship: Airship = _crewed_airship(w, 1, Vector3(40, 5, 50))
	var g: Golem = _golem(w, 0, Vector3(40.0 + Balance.GOLEM_AIR_CHASE_RADIUS + 8.0, 5, 50))
	check(not g.order_attack_airship(ship), "below the maximum level she cannot strike the air: no order")
	_level_to(g, Balance.GOLEM_FINAL_BONUS_LEVEL)
	check(g._chase_target() == null, "the ship lies beyond her own chase radius")
	var foe: Unit = _foe(w, g.position.x - 6.0, 52.0, 100000)
	w.commands.order_attack([g] as Array[Unit], ship)
	check(g._ordered_ship == ship and g.state == Unit.State.MOVE, "ordered: she walks after it")
	var ticks: int = _run_until(w, func() -> bool: return ship.state == Unit.State.DEAD, 600)
	check(ship.state == Unit.State.DEAD, "and swats it out of the sky (%d ticks)" % ticks)
	check(g._ordered_ship == null or not is_instance_valid(g._ordered_ship) or g._ordered_ship.state == Unit.State.DEAD,
		"the order is done with it")
	var other: Airship = _crewed_airship(w, 1, Vector3(40, 5, 20))
	g.order_attack_airship(other)
	g.order_move(Vector3(70, 5, 70))
	check(g._ordered_ship == null, "a move order ends the airship order")
	check(foe != null, "(foe placed)")
	_free_world(w)


## Steht sie im Krebsstand 4 s still und ist nichts in ihrer Aggro-Reichweite zum Angreifen, setzt sie
## sich hin (Nutzervorgabe 2026-11-18).
func test_crab_idle_four_seconds_without_foes_she_sits_down() -> void:
	var w: Dictionary = _make_world()
	var g: Golem = _crab_golem(w)
	var ship: Airship = _crewed_airship(w, 1, Vector3(64, 5, 120))
	g.order_move(g.position + Vector3(0, 0, 3))
	_run_until(w, func() -> bool: return g._crab == Golem.CRAB_STAND, 100)
	check(_flat(g.position, ship.position) > g.aggro_radius(), "the ship lies beyond her aggro radius")
	# She stands still with a goal she does not go after (a far airship, no re-aim for now).
	g._crab_goal = Vector3.INF
	g._crab_stop()
	g._crab_target = ship
	g._crab_aimed = ship.position
	g._crab_repath = 1000.0
	var ticks: int = _run_until(w, func() -> bool: return g._crab != Golem.CRAB_STAND, 100)
	check_near(float(ticks) * TICK, Balance.GOLEM_CRAB_IDLE_SIT_TIME, "after 4 s standing idle she sits down", TICK * 1.5)
	check(g._crab == Golem.CRAB_DOWN, "crab_down")
	_free_world(w)


## Tod im Sitzen und im Krebsstand: Clip sit_death statt death (der Sitz-Versatz des Modells bleibt).
## Die neuen Clips sind im Modell, crab_idle und crab_walk laufen in Schleife.
func test_dying_seated_plays_sit_death() -> void:
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	for f in ["res://scenes/units/golem.tscn", "res://scenes/units/demon_golem.tscn", "res://scenes/units/genesis_golem.tscn"]:
		var g: Golem = (load(f) as PackedScene).instantiate() as Golem
		tree.root.add_child(g)
		if g._model == null:
			g._create_model()   # (inside the test runner the root is not ready yet: no _ready)
		check(g._anim != null, "%s: the model has its clips" % f)
		for clip in [Golem.CLIP_SIT_DEATH, Golem.CLIP_CRAB_UP, Golem.CLIP_CRAB_IDLE, Golem.CLIP_CRAB_WALK, Golem.CLIP_CRAB_DOWN,
				Golem.CLIP_CRAB_HEADBUTT, Golem.CLIP_CRAB_TURN_L, Golem.CLIP_CRAB_TURN_R]:
			check(g._anim.has_animation(clip), "%s has %s" % [f.get_file(), clip])
		check(g._anim.get_animation(Golem.CLIP_CRAB_TURN_L).loop_mode == Animation.LOOP_LINEAR
			and g._anim.get_animation(Golem.CLIP_CRAB_TURN_R).loop_mode == Animation.LOOP_LINEAR, "crab_turn_l / _r loop")
		check(g._anim.get_animation(Golem.CLIP_CRAB_WALK).loop_mode == Animation.LOOP_LINEAR
			and g._anim.get_animation(Golem.CLIP_CRAB_IDLE).loop_mode == Animation.LOOP_LINEAR, "crab_idle / crab_walk loop")
		check(g.death_clip() == Golem.CLIP_DEATH, "standing she dies with death")
		g.stance = Golem.STANCE_SIT
		check(g.death_clip() == Golem.CLIP_SIT_DEATH, "seated (and in the crab stand) with sit_death")
		g.queue_free()


## Die Schrittweite von crab_walk je Modell (sonst rutschen Haende und Fuesse); Tempo ein Drittel.
func test_crab_walk_strides_per_model() -> void:
	var g: Golem = Golem.new()
	var d: DemonGolem = DemonGolem.new()
	var gen: GenesisGolem = GenesisGolem.new()
	check_near(g.crab_clip_speed(), 1.029 * g.model_scale().z, "golem 1,029 m per loop at 4 m")
	check_near(d.crab_clip_speed(), 1.020 * d.model_scale().z, "demon golem 1,020 m (his refined model, 2026-12-07; before 0,997)")
	check_near(gen.crab_clip_speed(), 1.042 * gen.model_scale().z, "genesis golem 1,042 m (the HD golem's shoe, 2026-12-23; before 1,038)")
	check_near(Balance.GOLEM_CRAB_SPEED_SHARE, 0.5, "50 % of the walking speed (user spec 2026-11-20; 40 % before)")
	g.free()
	d.free()
	gen.free()


## Bugfix 2026-11-18 (Spieltest): sitzend, nicht stationaer, ein Feindgebaeude in Aggro-Reichweite ausser
## Reichweite der Sitzangriffe — die Einheitenlogik startete einen Gebaeudeangriff (Zustand ATTACK), richtete
## sie jeden Tick auf das Gebaeude aus, die Sitzlogik drehte dagegen: Dauerdrehung auf der Stelle. Jetzt kein
## Gebaeudeangriff im Sitzen; sie krabbelt hin.
func test_seated_no_endless_turn_toward_a_building() -> void:
	var w: Dictionary = _make_world()
	var g: Golem = _sit_golem(w, 0, Vector3(64, 5, 64))
	_sit_until_seated(w, g)
	g.set_sit_stationary(false)
	var a: float = deg_to_rad(110.0)
	var at: Vector3 = g.position + Vector3(sin(a), 0, cos(a)) * 40.0
	var hut: Building = w.bm.place(HUT_SCENE, w.t1, Vector2i(int(at.x), int(at.z)), 0, true)
	check(hut != null and hut.footprint_distance_to(Vector2(g.position.x, g.position.z)) < g.aggro_radius(),
		"an enemy hut in her aggro radius")
	var crawled: bool = false
	for i in range(600):
		_tick_world(w)
		if g.attack_building != null or g.state == Unit.State.ATTACK:
			check(false, "no building assault while she sits (tick %d)" % i)
			break
		if g.crab_target() == hut:
			crawled = true
	check(crawled, "she crawls toward the hut")
	_free_world(w)


## Sicherung: haengt eine Drehung im Sitzen fest (der Koerper kommt nicht voran), bricht sie nach
## GOLEM_SIT_TURN_STALL_TIME ab und dreht GOLEM_SIT_TURN_BLOCK_TIME nicht neu.
func test_seated_a_hanging_turn_is_given_up() -> void:
	var w: Dictionary = _make_world()
	var g: Golem = _sit_golem(w, 0, Vector3(64, 5, 64))
	_sit_until_seated(w, g)
	var foe: Unit = _foe(w, g.position.x - 20.0, g.position.z - 5.0, 100000)
	_run_until(w, func() -> bool: return g.sit_combat != null and g.sit_combat.turning, 40)
	check(g.sit_combat.turning, "she turns toward the foe beside her")
	var frozen: Vector3 = g.heading()
	var ticks: int = 0
	while g.sit_combat.turning and ticks < 60:
		g._heading = frozen   # something holds her body (as the old building assault did)
		_tick_world(w)
		ticks += 1
	check(not g.sit_combat.turning, "the hanging turn is given up (%d ticks)" % ticks)
	check_near(float(ticks) * TICK, Balance.GOLEM_SIT_TURN_STALL_TIME, "after the stall time", 0.35)
	check(g.sit_combat.turn_block > 0.0, "and no new turn for a while")
	check(foe != null, "(foe placed)")
	_free_world(w)


## Rueckwaerts krabbeln (Nutzervorgabe 2026-11-18): ein Ziel hinter ihr erreicht sie Kopf voran, ohne sich
## umzudrehen; ein Ziel vor ihr Fuesse voran.
func test_crab_walks_backward_to_save_a_turn() -> void:
	var w: Dictionary = _make_world()
	var g: Golem = _crab_golem(w, Vector3(64, 5, 90))
	var start: Vector3 = g.position
	g.order_move(start - Vector3(0, 0, 25))
	_run_until(w, func() -> bool: return g.crab_walking() and g.state == Unit.State.MOVE, 100)
	for i in range(20):
		_tick_world(w)
	check(g._crab_backward, "the goal behind her: she crawls backward")
	check(g.heading().dot(Vector3(0, 0, 1)) > 0.99, "without turning round")
	check(g.position.z < start.z - 1.0, "and moves toward the goal, head first")
	var a: Vector3 = g.position
	for i in range(10):
		_tick_world(w)
	check_near(_flat(g.position, a) / (10.0 * TICK), g.current_speed() * Balance.GOLEM_CRAB_SPEED_SHARE, "as fast as forward", 0.05)
	_run_until(w, func() -> bool: return not g.is_crabbing(), 2000)
	check(g.is_sitting() and _flat(g.position, start - Vector3(0, 0, 25)) < 1.0, "she sits at the goal")
	check(g.heading().dot(Vector3(0, 0, 1)) > 0.99, "still facing as before")
	g.order_move(g.position + Vector3(0, 0, 20))
	_run_until(w, func() -> bool: return g.crab_walking() and g.state == Unit.State.MOVE, 100)
	for i in range(5):
		_tick_world(w)
	check(not g._crab_backward, "a goal ahead: feet first")
	_free_world(w)


## Angriffswahl (Nutzervorgabe 2026-11-18): ein Gebaeudetreffer zaehlt halb so viel wie derselbe Treffer gegen
## eine Einheit — im Stand und im Sitz.
func test_building_hits_count_half_in_the_attack_choice() -> void:
	var w: Dictionary = _make_world()
	var g: Golem = _golem(w, 0, Vector3(40, 5, 40))
	g.facing = Vector3(0, 0, 1)
	g.snap_heading()
	g.tick(TICK)
	check_near(Balance.GOLEM_BUILDING_VALUE_SHARE, 0.5, "half")
	for kind in [Golem.ATTACK_KICK, Golem.ATTACK_SLAM, Golem.ATTACK_DRUM]:
		var unit_worth: float = 0.0
		if kind == Golem.ATTACK_DRUM:
			for hit in range(Golem.DRUM_HITS.size()):
				unit_worth += float(g.drum_hit_damage(hit))
		else:
			unit_worth = float(g.attack_damage(kind))
		check_near(g.building_value(kind), unit_worth * 0.5, "%s: a building counts half a unit hit" % kind, 0.0001)
	var s: Golem = _sit_golem(w, 0, Vector3(64, 5, 100))
	_sit_until_seated(w, s)
	var c: GolemSitCombat = s.sit_combat if s.sit_combat != null else GolemSitCombat.new(s)
	var foe: Unit = _foe(w, 10, 10, 100000)
	var hut: Building = w.bm.place(HUT_SCENE, w.t1, Vector2i(10, 120), 0, true)
	var none: Array[Unit] = []
	var one: Array[Unit] = [foe]
	for kind in [GolemSitCombat.STOMP_L, GolemSitCombat.WIPE_R, GolemSitCombat.HOP]:
		var vu: float = c._value(kind, one)
		var vb: float = c._value(kind, none, [hut])
		check_near(vb, vu * 0.5, "seated %s: a building counts half a unit hit" % kind, 0.0001)
	_free_world(w)


## Spieltest 2026-11-18: ein Luftschiff in Aggro-Reichweite geht Gebaeuden in Reichweite der Sitzangriffe vor
## (sie zerlegte eine Huette, waehrend das Schiff sie beschoss); Einheiten in Reichweite gehen weiter vor.
func test_crab_an_airship_goes_before_a_building_in_reach() -> void:
	var w: Dictionary = _make_world()
	var g: Golem = _sit_golem(w, 0, Vector3(64, 5, 50))
	_sit_until_seated(w, g)
	g.set_sit_stationary(false)
	var feet: Vector3 = g.position + g.heading() * g.seat_back_m()
	var hut: Building = w.bm.place(HUT_SCENE, w.t1, Vector2i(int(feet.x) - 1, int(feet.z) + 2), 0, true)
	hut.max_health = 100000
	hut.health = 100000
	check(g._crab_reaches(hut), "a hut within reach of her sit attacks")
	var ship: Airship = _crewed_airship(w, 1, g.position + Vector3(-25, 0, -5))
	check(ship.auto_attackable() and _flat(ship.position, g.position) < g.aggro_radius(), "a crewed airship in her aggro radius")
	_run_until(w, func() -> bool: return g.crab_target() == ship, 60)
	check(g.crab_target() == ship, "she goes after the airship, not on battering the hut")
	_run_until(w, func() -> bool: return ship._hull_hits > 0, 900)
	check(ship._hull_hits > 0, "and strikes it")
	_free_world(w)


## Am Kartenrand: liegt der naechste Anflugpunkt (Schiff hinter dem Kopf) ausserhalb der Scheibe, nimmt sie einen
## anderen rund um das Schiff (Spieltest 2026-11-18: sie fand keinen Weg und sass herum).
func test_crab_airship_approach_avoids_the_rim() -> void:
	var w: Dictionary = _make_world()
	var g: Golem = _sit_golem(w, 0, Vector3(64, 5, 70))
	g.facing = Vector3(0, 0, -1)
	g.snap_heading()
	# 2026-12-07: 2 m further in (was 112) — with the refined models' sit posture her hands rest further back and
	# at 112 they would lie off the disc (she could not sit there at all).
	g.position = Vector3(64, 5, 110)
	g._sync_soa_pos()
	g.tick(TICK)
	check(_sit_until_seated(w, g), "she sits near the rim, facing the middle")
	g.set_sit_stationary(false)
	var ship: Airship = _crewed_airship(w, 1, Vector3(g.position.x, 5, g.position.z - 8.0))
	var back: float = g.crab_air_back() * g.model_scale().z * g.size_factor()
	var plain: Vector3 = Vector3(ship.position.x, g.position.y, ship.position.z) \
		+ Vector3(g.position.x - ship.position.x, 0, g.position.z - ship.position.z).normalized() * back
	check(not g._crab_spot_on_disc(plain), "the plain spot behind the ship lies over the rim")
	var plan: Array = g._crab_ship_goal(ship)
	check(plan[0] != Vector3.INF and g._crab_spot_on_disc(plan[0]), "she picks another spot round the ship")
	check_near(_flat(plan[0], ship.position), back, "the area's distance from it", 0.01)
	_run_until(w, func() -> bool: return ship._hull_hits > 0, 1500)
	check(ship._hull_hits > 0, "and gets it behind her head")
	_free_world(w)


## Bugmeldung 2026-11-18 (SCRIPT ERROR "previously freed" in _alive_at / _crab_target_alive): das Ziel einer
## Drehung, ein Krabbelziel, der Fokus eines Befehls oder ein Luftschiff mit angesetztem Schlag wird mitten im
## Geschehen freigegeben (Leiche versunken, Wrack weg). Nichts davon darf den Tick abbrechen.
func _vanish(w: Dictionary, u: Unit) -> void:
	w.um.unregister(u)
	u.free()


func test_sitting_golem_copes_with_freed_targets() -> void:
	var w: Dictionary = _make_world()
	var g: Golem = _sit_golem(w, 0, Vector3(64, 5, 64))
	_sit_until_seated(w, g)
	# 1. The one she turns to.
	var side: Unit = _foe(w, g.position.x - 20.0, g.position.z - 5.0, 100000)
	_run_until(w, func() -> bool: return g.sit_combat != null and g.sit_combat.turning, 40)
	check(g.sit_combat.turning and g.sit_combat._turn_goal == side, "she turns toward the foe beside her")
	_vanish(w, side)
	_tick_world(w)
	_tick_world(w)
	check(not g.sit_combat.turning, "it is freed: the turn ends (no script error)")
	# 2. Her focus (an ordered target).
	g.set_sit_stationary(false)
	var ordered: Unit = _foe(w, g.position.x, g.position.z + 45.0, 100000)
	g._crab_focus = ordered
	_vanish(w, ordered)
	var none: Array[Unit] = []
	g.sit_nothing_in_reach(none)
	check(g.crab_target() == null and g._crab_focus == null, "a freed focus is dropped")
	# 3. The target she crawls to.
	var far: Unit = _foe(w, g.position.x, g.position.z + 45.0, 100000)
	g.crab_to(Vector3.INF, far)
	_run_until(w, func() -> bool: return g._crab == Golem.CRAB_STAND, 100)
	check(g._crab == Golem.CRAB_STAND, "crawling toward a foe")
	_vanish(w, far)
	_run_until(w, func() -> bool: return not g.is_crabbing(), 200)
	check(g.is_sitting() and not g.is_crabbing() and g.crab_target() == null, "it is freed: she sits down again")
	# 4. An airship freed while the strike behind her head is wound up.
	var ship: Airship = _crewed_airship(w, 1, g.crab_air_center())
	g.crab_to(Vector3.INF, ship)
	_run_until(w, func() -> bool: return g.crab_air_pending(), 200)
	check(g.crab_air_pending(), "the strike at the airship is wound up")
	for u in w.um.units.duplicate():
		if is_instance_valid(u) and u is Unit and (u as Unit).siege_engine == ship:
			_vanish(w, u)
	_vanish(w, ship)
	_tick_world(w)
	check(not g.crab_air_pending(), "the ship is freed: the strike is dropped (no script error)")
	_run_until(w, func() -> bool: return not g.is_crabbing(), 300)
	check(g.is_sitting() and not g.is_crabbing(), "and she sits down again")
	_free_world(w)


## Spieltest 2026-11-18: im Krebsgang dreht sie sich so schnell wie im Sitzen.
func test_crab_turns_as_slowly_as_seated() -> void:
	var w: Dictionary = _make_world()
	var g: Golem = _crab_golem(w)
	var seated: float = g.turn_rate()
	g.order_move(g.position + Vector3(0, 0, 30))
	_run_until(w, func() -> bool: return g._crab == Golem.CRAB_STAND, 100)
	check_near(g.turn_rate(), seated, "crab stand: the seated turn rate")
	check_near(g.turn_rate(), g.sit_turn_rate(), "(sit_turn_rate)")
	_free_world(w)


## Spieltest 2026-11-18 ("Sitzschaden beim Absetzen viel zu gross"): der Sitzschaden trifft nur die Sitzflaeche;
## die Sitzangriffe kamen aber bei jedem Absetzen sofort, weil das Aufstehen ihre Abklingzeiten zuruecksetzte.
## Jetzt laufen sie beim Krabbeln weiter.
func test_crab_keeps_the_sit_attack_cooldowns() -> void:
	var w: Dictionary = _make_world()
	var g: Golem = _crab_golem(w)
	g.sit_attacks_enabled = true
	_tick_world(w)
	var c: GolemSitCombat = g.sit_combat
	c.cooldown = [30.0, 30.0]
	g.order_move(g.position + Vector3(0, 0, 8))
	_run_until(w, func() -> bool: return g.is_crabbing(), 20)
	var t: int = _run_until(w, func() -> bool: return not g.is_crabbing(), 600)
	check(g.is_sitting() and not g.is_crabbing(), "she crawled and sat down again")
	check(c.cooldown[GolemSitCombat.CH_LEGS] > 0.0 and c.cooldown[GolemSitCombat.CH_ARMS] > 0.0,
		"the cooldowns were not reset (legs %.1f s, arms %.1f s left)" % [c.cooldown[0], c.cooldown[1]])
	check(c.cooldown[GolemSitCombat.CH_LEGS] < 30.0 - float(t) * TICK + 0.5, "and ran on while she crawled")
	# The sit damage itself: only the seat.
	var w2: Dictionary = _make_world()
	var h: Golem = _crab_golem(w2)
	var goal: Vector3 = h.position + Vector3(0, 0, 30)
	var near: Unit = _foe(w2, goal.x + 1.0, goal.z, 10000)
	var off: Unit = _foe(w2, goal.x + h.seat_half_extent().x + 1.5, goal.z, 10000)
	h.order_move(goal)
	_run_until(w2, func() -> bool: return h.is_crabbing(), 20)
	_run_until(w2, func() -> bool: return not h.is_crabbing(), 2000)
	check(h.sit_victims().has(near) and near.health < 10000, "the seat strikes who is on it")
	check(not h.sit_victims().has(off), "not who stands beside it")
	_free_world(w)
	_free_world(w2)


## Spieltest 2026-11-18 (sie stand auf und setzte sich gleich wieder): fuer eine Einheit knapp ausser Reichweite steht
## sie erst nach GOLEM_CRAB_PATIENCE auf, und sie setzt sich erst, wenn die Einheit ein Stueck tief in ihrer Zone liegt.
func test_crab_waits_for_a_foe_nearly_in_reach_and_sits_with_it_well_inside() -> void:
	var w: Dictionary = _make_world()
	var g: Golem = _crab_golem(w, Vector3(64, 5, 30))
	g.sit_attacks_enabled = true
	var feet: Vector3 = g.position + g.heading() * g.seat_back_m()
	var c: GolemSitCombat = GolemSitCombat.new(g)
	var ahead: float = 0.0
	while c.in_area(GolemSitCombat.KICK_L, feet + Vector3(0, 0, ahead + 0.5)) \
			or c.in_area(GolemSitCombat.KICK_R, feet + Vector3(0, 0, ahead + 0.5)) \
			or c.in_area(GolemSitCombat.STOMP_L, feet + Vector3(0, 0, ahead + 0.5)) or ahead < 2.0:
		ahead += 0.5
	var foe: Unit = _foe(w, feet.x + 0.6, feet.z + ahead + 1.5, 100000)
	check(not g._crab_reaches(foe) and _flat(foe.position, g.position) < g.sit_combat._scan_radius() if g.sit_combat
		else true, "a foe just beyond her reach")
	var up: int = _run_until(w, func() -> bool: return g.is_crabbing(), 100)
	check(float(up) * TICK >= Balance.GOLEM_CRAB_PATIENCE - 0.3, "she waits %.1f s before she gets up" % (float(up) * TICK))
	_run_until(w, func() -> bool: return g._crab == Golem.CRAB_DOWN or not g.is_crabbing(), 600)
	check(g._crab_reaches_deep(foe), "she sits down with it well within reach, not at the edge")
	_free_world(w)


## Debugansicht der Sitzzonen (Nutzerwunsch 2026-11-18, Taste G): jeder Umriss umschliesst genau die Zone, in der
## sie trifft (ein Punkt knapp innen liegt in der Zone, knapp aussen meist nicht), und die Reichweitenanzeige
## zeichnet sie fuer eine eigene sitzende Golemin.
func test_sit_zone_debug_outlines_match_the_zones() -> void:
	var w: Dictionary = _make_world()
	var g: Golem = _sit_golem(w, 0, Vector3(64, 5, 64))
	_sit_until_seated(w, g)
	var c: GolemSitCombat = g.sit_combat if g.sit_combat != null else GolemSitCombat.new(g)
	var zones: Array = c.zone_outlines()
	check(zones.size() == 12, "twelve outlines: two stomps, two lanes, two wipes, two side hand slams, po clap, double stomp, two hand stomps")
	for z in zones:
		var kind: StringName = z[0]
		var pts: PackedVector2Array = z[1]
		var centre: Vector2 = Vector2.ZERO
		for q in pts:
			centre += q
		centre /= float(pts.size())
		var inside: int = 0
		var outside: int = 0
		for q in pts:
			var to: Vector2 = (centre - q).normalized()
			var qi: Vector2 = q + to * 0.25
			var qo: Vector2 = q - to * 0.25
			if c.in_area(kind, Vector3(qi.x, 5, qi.y)):
				inside += 1
			if not c.in_area(kind, Vector3(qo.x, 5, qo.y)):
				outside += 1
		check(inside >= int(pts.size() * 0.9), "%s: points just inside are in the zone (%d of %d)" % [kind, inside, pts.size()])
		# 0.7: the two circles of the hand stomp overlap a little more since her hands lie a tenth closer (2026-12-06).
		check(outside >= int(pts.size() * 0.7), "%s: points just outside mostly not (%d of %d)" % [kind, outside, pts.size()])
	var groups: Dictionary = {}
	for z in g.debug_zone_outlines():
		groups[z[0]] = true
	check(groups.has("legs") and groups.has("arms") and groups.has("big") and groups.has("seat"),
		"seated: legs, arms, big attacks and the seat (%s)" % str(groups.keys()))
	var ranges: RangeRenderer = RangeRenderer.new()
	ranges.setup(w.um, 0, w.td)
	ranges._ready()
	ranges.enabled = true
	ranges._process(TICK)
	check(ranges._im.get_surface_count() == 1, "key G draws them (one batched surface)")
	g.set_sit_stationary(false)
	g.order_move(g.position + Vector3(0, 0, 30))
	_run_until(w, func() -> bool: return g._crab == Golem.CRAB_STAND, 100)
	groups.clear()
	for z in g.debug_zone_outlines():
		groups[z[0]] = true
	check(groups.has("body") and groups.has("limb") and groups.has("air") and not groups.has("legs"),
		"crab stand: body, limbs and the airship area (%s)" % str(groups.keys()))
	ranges.free()
	_free_world(w)


## Debugansicht der Standangriffe (Nutzerwunsch 2026-11-21, Taste G wie die Sitzzonen): stehend und gebueckt zeigt
## sie die Schneisen beider Beine, die Kreise von Handschlag und Trommeln, den Sprung und — wenn sie Luftschiffe
## schlagen kann — die Reichweite des Luftschlags. Jeder Umriss umschliesst genau die Flaeche, die _in_hit_zone trifft.
func test_stand_zone_debug_outlines_match_the_hit_zones() -> void:
	var w: Dictionary = _make_world()
	var g: Golem = _golem(w, 0, Vector3(64, 5, 64))
	g.facing = Vector3(0.6, 0, 0.8)
	g.snap_heading()
	var frame: Array[Vector3] = g._heading_frame()
	for stage in [0, Balance.GOLEM_FINAL_BONUS_LEVEL]:
		while g.level < stage:
			g._credit_kill()
		var zones: Array = g.debug_zone_outlines()
		var groups: Dictionary = {}
		for z in zones:
			groups[z[0]] = int(groups.get(z[0], 0)) + 1
		check(int(groups.get("legs", 0)) == 2 and int(groups.get("arms", 0)) == 2 and int(groups.get("big", 0)) == 1,
			"level %d: two kick lanes, slam and drum circle, the stomp (%s)" % [stage, str(groups)])
		check(groups.has("air") == g.can_strike_air(), "level %d: the swat reach only when she can strike airships" % stage)
		var kinds: Array = [Golem.ATTACK_KICK, Golem.ATTACK_KICK, Golem.ATTACK_SLAM, Golem.ATTACK_DRUM, Golem.ATTACK_STOMP]
		for i in range(kinds.size()):
			var kind: StringName = kinds[i]
			g.kick_side = 1.0 if i == 0 else -1.0
			var pts: PackedVector2Array = zones[i][1]
			var centre: Vector2 = Vector2.ZERO
			for q in pts:
				centre += q
			centre /= float(pts.size())
			var inside: int = 0
			var outside: int = 0
			for q in pts:
				var to: Vector2 = (centre - q).normalized()
				var qi: Vector2 = q + to * 0.1
				var qo: Vector2 = q - to * 0.1
				if g._in_hit_zone(kind, Vector3(qi.x, 5, qi.y), frame[0], frame[1]):
					inside += 1
				if not g._in_hit_zone(kind, Vector3(qo.x, 5, qo.y), frame[0], frame[1]):
					outside += 1
			check(inside == pts.size(), "level %d, %s #%d: points just inside are struck (%d of %d)" % [stage, kind, i, inside, pts.size()])
			check(outside == pts.size(), "level %d, %s #%d: points just outside are not (%d of %d)" % [stage, kind, i, outside, pts.size()])
	var ranges: RangeRenderer = RangeRenderer.new()
	ranges.setup(w.um, 0, w.td)
	ranges._ready()
	ranges.enabled = true
	ranges._process(TICK)
	check(ranges._im.get_surface_count() == 1, "key G draws them for a standing golem (one batched surface)")
	ranges.free()
	_free_world(w)


## Drehen im Krebsstand (Nutzervorgabe 2026-11-18): crab_turn_l / crab_turn_r nach der echten Drehrate
## (links = gegen den Uhrzeigersinn von oben, wie sit_turn_l), abgespielt mit Drehrate / 33,3 Grad je
## Durchlauf, damit nichts rutscht; dreht sie beim Krabbeln, gewinnt, was Haende und Fuesse schneller bewegt.
func test_crab_turn_clips_follow_the_turn() -> void:
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	for f in ["res://scenes/units/golem.tscn", "res://scenes/units/demon_golem.tscn", "res://scenes/units/genesis_golem.tscn"]:
		var g: Golem = (load(f) as PackedScene).instantiate() as Golem
		tree.root.add_child(g)
		if g._model == null:
			g._create_model()
		g.stance = Golem.STANCE_SIT
		g._crab = Golem.CRAB_STAND
		var fname: String = f.get_file()
		g._crab_visual(0.0, 0.5)
		check(g._clip == Golem.CLIP_CRAB_TURN_L, "%s: turning left on the spot: crab_turn_l (%s)" % [fname, g._clip])
		check_near(g._anim.speed_scale, 0.5 / Golem.CRAB_TURN_CLIP_ANGLE, "%s: played at turn rate / 33,3 degrees" % fname)
		g._crab_visual(0.0, 0.9)
		check_near(g._anim.speed_scale, Balance.GOLEM_TURN_CLIP_MAX_LOOPS * g._anim.get_animation(Golem.CLIP_CRAB_TURN_L).length,
			"%s: but at most once a second (user spec 2026-11-20)" % fname)
		g._crab_visual(0.0, -0.7)
		check(g._clip == Golem.CLIP_CRAB_TURN_R, "%s: turning right: crab_turn_r" % fname)
		g._crab_visual(0.0, 0.0)
		check(g._clip == Golem.CLIP_CRAB_IDLE, "%s: no turn, no crawl: crab_idle" % fname)
		var reach: float = g.crab_limb_reach()
		check(reach > 0.5 and reach < 3.0, "%s: hands and feet %.2f m from the middle at summoning size" % [fname, reach])
		g._crab_visual(reach * 0.7 * 0.5, 0.7)
		check(g._clip == Golem.CLIP_CRAB_TURN_L, "%s: crawling slowly while turning fast: the turn clip" % fname)
		g._crab_visual(reach * 0.7 * 2.0, 0.7)
		check(g._clip == Golem.CLIP_CRAB_WALK, "%s: crawling fast while turning slowly: the walk clip" % fname)
		g._crab_visual(1.0, 0.01)
		check(g._clip == Golem.CLIP_CRAB_WALK, "%s: a tiny turn does not count" % fname)
		# The visual tick measures the turn from the body's angle (rotation.y = atan2(x, z) of the heading):
		# the angle growing = left, as sit_turn_l; across the +-PI seam too.
		check_near(g._measure_turn(0.0, 0.1), 0.0, "%s: the first tick measures nothing" % fname)
		check_near(g._measure_turn(0.06, 0.1), 0.6, "%s: angle growing: +0,6 rad/s (left)" % fname, 0.0001)
		check_near(g._measure_turn(0.0, 0.1), -0.6, "%s: angle falling: right" % fname, 0.0001)
		g._measure_turn(PI - 0.03, 0.1)
		check_near(g._measure_turn(-PI + 0.03, 0.1), 0.6, "%s: over the seam still left" % fname, 0.0001)
		check(GolemSitAnim.CLIP_TURN_L == &"sit_turn_l" and g._sit_base_clip() == Golem.CLIP_SIT_IDLE,
			"%s: same sign convention as the seated turn (_sit_base_clip: facing angle above heading = left)" % fname)
		g.queue_free()


## Nahkampfgrenze an Golems nach Groesse (Nutzervorgabe 2026-11-18): Ringumfang abgerundet / 0,5 m, davon 30 %,
## abgerundet — frisch beschworen 4, sitzend bei 31,3 m 24; die Plaetze liegen gleichmaessig rund um den Ring;
## gewoehnliche Einheiten behalten ihre 3.
func test_melee_cap_on_a_golem_grows_with_her() -> void:
	var w: Dictionary = _make_world()
	var g: Golem = _golem(w, 0, Vector3(64, 5, 64))
	g.health = 100000
	g.max_health = 100000
	var ring: float = TAU * (Unit.MELEE_SLOT_RADIUS + g.target_radius())
	check(g.max_melee_attackers() == 4, "fresh golem: ring %.1f m -> 8 / 0,5 = 16, 30 %% = 4 (%d)" % [ring,
		g.max_melee_attackers()])
	check(g.melee_slot_count() == g.max_melee_attackers(), "as many seats as attackers")
	var big: Golem = _sit_golem(w, 0, Vector3(30, 5, 100))
	big._seat_center = big.position
	check(big.max_melee_attackers() == 18, "seated at 31,3 m: ring 31,8 m -> 62, 30 %% = 18 (%d; sit target radius x1,6 since 2026-11-20, footprint 0,95 since 2026-12-06: was 19)" % big.max_melee_attackers())
	big._seat_center = Vector3.INF
	check(big.max_melee_attackers() == 13, "standing at 31,3 m: ring 22,0 m -> 44, 30 %% = 13 (%d)" % big.max_melee_attackers())
	var brave: Unit = _spawn(w, BRAVE_SCENE, 1, Vector3(20, 5, 20))
	check(brave.max_melee_attackers() == Unit.MAX_MELEE_ATTACKERS, "an ordinary unit keeps its 3")
	var foes: Array = []
	for i in range(10):
		var a: float = TAU * float(i) / 10.0
		var u: Unit = _spawn(w, WARRIOR_SCENE, 1, g.position + Vector3(sin(a), 0, cos(a)) * 6.0)
		u.health = 100000
		u.max_health = 100000
		u.order_attack(g)
		foes.append(u)
	var peak: int = 0
	for i in range(150):
		_tick_world(w)
		peak = maxi(peak, g.active_melee_attacker_count())
	check(peak == 4, "4 of 10 warriors fight her at once, the rest waits (peak %d)" % peak)
	var r: float = Unit.MELEE_SLOT_RADIUS + g.target_radius()
	var p0: Vector3 = g.melee_slot_position(0)
	var p1: Vector3 = g.melee_slot_position(1)
	check_near(Vector2(p0.x - g.position.x, p0.z - g.position.z).length(), r, "the seats lie on her melee ring")
	check_near(Vector2(p0.x - p1.x, p0.z - p1.z).length(), 2.0 * r * sin(PI / 4.0),
		"four seats evenly round it", 0.01)
	_free_world(w)


## Der Po-Klatscher erreicht im Sitzen jeden, der sie im Nahkampf schlagen kann (Ring Zielradius + Nahkampf-
## reichweite um die Sitzmitte; Nutzervorgabe 2026-11-18) — bei allen drei Golems und jeder Sitzgroesse.
func test_po_clap_reaches_every_melee_attacker() -> void:
	var w: Dictionary = _make_world()
	var golems: Array = [_golem(w, 0, Vector3(64, 5, 64)),
		_spawn(w, load("res://scenes/units/demon_golem.tscn"), 0, Vector3(30, 5, 64)),
		_spawn(w, load("res://scenes/units/genesis_golem.tscn"), 0, Vector3(98, 5, 64))]
	var ge: GenesisGolem = golems[2]
	for i in range(700):
		var any: bool = false
		for gg in golems:
			var g: Golem = gg
			if g is GenesisGolem:
				ge.stage = 8
				ge.wood_growth_m = float(i) * 0.1
			elif g.height_m() < 119.0:
				g._credit_kill()
			if g.height_m() < 30.0:
				continue
			g._seat_center = g.position
			var c: GolemSitCombat = GolemSitCombat.new(g)
			var ring: float = g.target_radius() + Unit.MELEE_RANGE
			if c.hop_radius() < ring:
				check(false, "%s at %.1f m: po clap %.2f m short of the melee ring %.2f m" % [g.unit_kind(), g.height_m(),
					c.hop_radius(), ring])
				any = true
			g._seat_center = Vector3.INF
		if any:
			break
	check(true, "po clap covers the melee ring")
	_free_world(w)


## Handschlag seitlich (Nutzervorgabe 2026-11-18, Clips sit_hand_slam_l/_r): Armangriff in den blinden Fleck aussen
## neben Oberschenkel und Knie — Kreis mit 2/3 des Fuss-Stampfer-Radius um die gemessene Aufschlagstelle, dort trifft
## sonst kein Einzelangriff; mit einem Beinangriff gleichzeitig, auf der Arm-Ebene mit Oberkoerper.
func test_side_hand_slam_strikes_the_blind_spot() -> void:
	var w: Dictionary = _make_world()
	var g: Golem = _sit_golem(w, 0, Vector3(64, 5, 64))
	_sit_until_seated(w, g)
	var c: GolemSitCombat = g.sit_combat if g.sit_combat != null else GolemSitCombat.new(g)
	var sx: float = g.model_scale().x * g.size_factor()
	var sz: float = g.model_scale().z * g.size_factor()
	check_near(c.hand_slam_radius(), 3.460779 * Balance.GOLEM_FINE_BODY_SCALE * 1.1, "radius 3,62 m at 31,3 m (footprint 0,95 and +10 % 2026-12-06; was 2/3 of the foot stomp's plus 5 %; the foot stomp shrank alone, 2026-11-20)", 0.001)
	check(g.height_m() > 31.0 and g.height_m() < 31.5, "(first sit size, %.2f m)" % g.height_m())
	check(c.damage(GolemSitCombat.HAND_SLAM_L) == 75, "75 damage at 31,3 m (%d)" % c.damage(GolemSitCombat.HAND_SLAM_L))
	check_near(c.cooldown_of(GolemSitCombat.HAND_SLAM_R), 1.331481, "cooldown 1,33 s at 31,3 m (sit factor 0,8; -0,1 s in the table, 2026-11-20)", 0.001)
	check_near(c.cooldown_of(GolemSitCombat.WIPE_L), 1.155555, "the wipe's 1,16 s at 31,3 m", 0.001)
	check_near(c.cooldown_of(GolemSitCombat.STOMP_L), 1.196184, "the foot stomp 1,20 s (sit factor 0,8, 2026-11-19)", 0.001)
	for side in [1.0, -1.0]:
		var kind: StringName = GolemSitCombat.HAND_SLAM_L if side > 0.0 else GolemSitCombat.HAND_SLAM_R
		var p: Vector3 = c.hand_slam_point(side)
		var rel: Vector3 = p - c.feet_point()
		check_near(rel.dot(c.left()) * side / sx, 0.92, "%s: 0,92 m to her side (4-m model)" % kind, 0.001)
		check_near(rel.dot(c.forward()) / sz, -0.70, "%s: 0,70 m behind the feet" % kind, 0.001)
		check(c.in_area(kind, p) and not c.in_area(kind, p + c.left() * side * (c.hand_slam_radius() + 0.1)),
			"%s: a circle round the impact" % kind)
		var others: Array = []
		for k in [GolemSitCombat.STOMP_L, GolemSitCombat.STOMP_R, GolemSitCombat.KICK_L, GolemSitCombat.KICK_R,
				GolemSitCombat.WIPE_L, GolemSitCombat.WIPE_R]:
			if c.in_area(k, p):
				others.append(k)
		check(others.is_empty(), "%s: its middle lies in no other single attack's zone (%s)" % [kind, str(others)])
		check(GolemSitCombat.channels_of(kind) == [GolemSitCombat.CH_ARMS], "%s: an arm attack" % kind)
		check(GolemSitCombat.layer_of(kind) == GolemSitAnim.LAYER_ARM_TORSO, "%s: on the arm+torso layer" % kind)
		check(GolemSitCombat.side_of_kind(kind) == side and GolemSitCombat.debug_group(kind) == "arms", "%s: its side" % kind)
	# A foe in the left blind spot: she strikes it with the left hand.
	var foe: Unit = _spawn(w, BRAVE_SCENE, 1, c.hand_slam_point(1.0))
	foe.health = 10000
	foe.max_health = 10000
	var struck: bool = false
	for i in range(40):
		_tick_world(w)
		if c.pending[GolemSitCombat.CH_ARMS] == GolemSitCombat.HAND_SLAM_L:
			struck = true
			break
	check(struck, "a foe in the blind spot draws the side hand slam (arms: %s)" % c.pending[GolemSitCombat.CH_ARMS])
	_free_world(w)


## Bugmeldung 2026-11-18: sitzend, "Stationaer" aus, ignorierte sie manchmal Bewegungsbefehle. (1) Mitten im
## Kampf: sie stand erst auf, wenn kein Sitzangriff mehr ausstand — die Sitzkampf-Logik setzte aber immer wieder
## neue an. Jetzt setzt sie mit einem offenen Befehl nichts Neues an und steht auf, sobald die angesetzten
## gelandet sind. (2) Ein Befehl waehrend des Hinsetzens wurde abgewiesen; jetzt wartet er, bis sie sitzt.
func test_crab_move_order_is_not_lost_in_a_fight_or_while_sitting_down() -> void:
	var w: Dictionary = _make_world()
	var g: Golem = _sit_golem(w, 0, Vector3(64, 5, 50))
	_sit_until_seated(w, g)
	g.set_sit_stationary(false)
	# Sturdy foes all round her, within reach of her sit attacks: she keeps striking.
	for i in range(16):
		var a: float = TAU * float(i) / 16.0
		_foe(w, g.position.x + sin(a) * 7.0, g.position.z + cos(a) * 7.0, 1000000)
	for i in range(30):
		_tick_world(w)
	var c: GolemSitCombat = g.sit_combat
	check(c != null and (c.is_busy() or c.cooldown[0] > 0.0 or c.cooldown[1] > 0.0), "she fights from the seat")
	var sel: Array[Unit] = [g]
	check(w.commands.order_move(sel, Vector3(64, 5, 100)) == 1, "the move order reaches her")
	check(g.crab_order_pending(), "the order waits for the crab walk")
	var ticks: int = _run_until(w, func() -> bool: return g._crab != Golem.CRAB_NONE, 60)
	check(g._crab != Golem.CRAB_NONE, "she gets up into the crab stand within %.1f s (after %d ticks)" % [60.0 * TICK, ticks])
	_free_world(w)
	# On her way down.
	w = _make_world()
	g = _sit_golem(w, 0, Vector3(64, 5, 50))
	g.set_sit_stationary(false)
	check(g.sit_down(), "she sits down")
	for i in range(3):
		_tick_world(w)
	check(not g.is_sitting() or g.is_switching_stance(), "(still on her way down)")
	check(not g.sit_refuses_orders(), "not stationary: the order is taken on her way down too")
	sel = [g]
	var goal: Vector3 = Vector3(64, 5, 90)
	check(w.commands.order_move(sel, goal) == 1, "the move order reaches her")
	_run_until(w, func() -> bool: return g.is_sitting() and not g.is_switching_stance(), 400)
	_run_until(w, func() -> bool: return g._crab != Golem.CRAB_NONE, 40)
	check(g._crab != Golem.CRAB_NONE, "once seated she gets up and crawls")
	_run_until(w, func() -> bool: return not g.is_crabbing(), 3000)
	check(_flat(g.position, goal) < 1.5, "she arrives (%.2f m off)" % _flat(g.position, goal))
	_free_world(w)


## Nutzermeldung 2026-11-18: sie drehte sich und griff anders an, obwohl sich an den Zielen nichts geaendert
## hatte. Die Drehrunde rechnet die Richtungen ueber rund eine Sekunde verteilt; vor dem Losdrehen wird die
## gewaehlte Richtung jetzt frisch nachgerechnet — ist der Grund fuer die Drehung inzwischen weg, dreht sie nicht.
func test_sitting_she_does_not_turn_on_a_stale_plan() -> void:
	var w: Dictionary = _make_world()
	var g: Golem = _seated(w)
	var c: GolemSitCombat = g.sit_combat
	var fwd: Vector3 = g.heading()
	var turned: Vector3 = Vector3(fwd.z, 0.0, -fwd.x)   # a quarter turn to her left
	var saved: Vector3 = g._heading
	g._heading = turned
	var there: Vector3 = c.stomp_point(1.0)
	g._heading = saved
	var lone: Unit = _foe(w, g.position.x - c.left().x * g.reach() * 0.6, g.position.z - c.left().z * g.reach() * 0.6, 100000)
	check(c.in_area(GolemSitCombat.WIPE_R, lone.position), "(one foe in her right wipe)")
	var group: Array[Unit] = []
	for i in range(6):
		var a: float = TAU * float(i) / 6.0
		group.append(_foe(w, there.x + cos(a) * 1.0, there.z + sin(a) * 1.0, 100000))
	# The round finds the group somewhere round her...
	_tick_golem_until(g, func() -> bool: return c._sweep_v > 0.0 and c._sweep_i > 0, 40)
	check(c._sweep_v > 0.0 and not c.turning, "(the round has found a better heading, not turned yet)")
	# ...then the group is gone before the round ends.
	for u in group:
		u.health = 0
		u.state = Unit.State.DEAD
	var turned_once: bool = false
	for i in range(int(2.0 / TICK)):
		g.tick(TICK)
		if c.turning and c._turn_goal == null:
			turned_once = true
	check(not turned_once, "the reason is gone: she does not turn on the old values")
	_free_world(w)


## Tritt ohne Drehung (Nutzervorgabe 2026-11-19): die Schneise reicht auch hinter sie. Steht ihr Ziel in der
## Schneise eines Beins, tritt sie sofort zu statt sich erst umzudrehen, und haelt die Blickrichtung, bis der
## Tritt landet. Liegt es ausserhalb, dreht sie sich wie bisher.
func test_she_kicks_back_without_turning_when_the_lane_reaches() -> void:
	for frac in [0.6, 1.2]:
		var w: Dictionary = _make_world()
		var g: Golem = _golem(w, 0, Vector3(64, 5, 64))
		while g.height_m() < 16.0:
			g._credit_kill()
		g._stretch_queued = false
		g.stomp_enabled = false
		g.facing = Vector3(0, 0, 1)
		g.snap_heading()
		g._slew_heading(0.0)
		var fwd: Vector3 = g.heading()
		var p: Vector3 = g.position - fwd * (g._kick_extent().y * frac)
		var foe: Unit = _foe(w, p.x, p.z, 100000)
		var first: StringName = &""
		var turned_at_first: float = -1.0
		var t: float = 0.0
		while t < 4.0 and foe.health == 100000:
			g.tick(TICK)
			w.um.tick(TICK)
			t += TICK
			if first == &"" and g._pending_attack != &"":
				first = g._pending_attack
				turned_at_first = rad_to_deg(fwd.angle_to(g.heading()))
		var turned_at_hit: float = rad_to_deg(fwd.angle_to(g.heading()))
		if frac < 1.0:
			check(first == Golem.ATTACK_KICK and turned_at_first < 1.0,
				"in the lane behind her: she kicks at once, unturned (%s, %.0f deg)" % [first, turned_at_first])
			check(100000 - foe.health == g.attack_damage(Golem.ATTACK_KICK) and turned_at_hit < 1.0,
				"the kick lands on it, her heading held until then (%d, %.0f deg)" % [100000 - foe.health, turned_at_hit])
		else:
			check(turned_at_first > 150.0, "beyond the lane behind her: she turns first (%.0f deg)" % turned_at_first)
		_free_world(w)


## Rueckstoss im Sitzen (Nutzervorgabe 2026-11-19): mit den Chancen des Stands bei derselben Groesse — Bein
## strecken und der Wachstumsschub wie der Tritt (werfen), Doppelstampfer und Handschlag seitlich wie das Trommeln
## (rollen), der Arm-Wischer wie der Handschlag (werfen oder rollen). Die uebrigen Sitzangriffe machen nur Schaden.
func test_seated_attacks_knock_back_like_their_standing_kin() -> void:
	var w: Dictionary = _make_world()
	var g: Golem = _seated(w)
	var c: GolemSitCombat = g.sit_combat
	g.knock_height_override = 130.0   # kick throws and the drum rolls every survivor
	check(g.kick_throw_chance() == 1.0 and g.drum_roll_chance() == 1.0, "(pinned: kick and drum knock everyone)")
	var expect: Dictionary = {
		GolemSitCombat.KICK_R: Unit.State.THROWN, GolemSitCombat.GROW: Unit.State.THROWN,
		GolemSitCombat.DOUBLE_STOMP: Unit.State.ROLL, GolemSitCombat.HAND_SLAM_R: Unit.State.ROLL,
		GolemSitCombat.STOMP_R: -1, GolemSitCombat.CLAP: -1, GolemSitCombat.HOP: -1}
	for kind in expect:
		var spot: StringName = GolemSitCombat.KICK_R if kind == GolemSitCombat.GROW else kind
		var p: Vector3 = c.impact_point(spot)
		if kind == GolemSitCombat.CLAP:
			p = c.hand_point(1.0)
		var foe: Unit = _foe(w, p.x, p.z, 100000)
		check(c.in_area(spot, foe.position, foe.position), "(%s: the foe stands in its area)" % kind)
		c._land(kind, foe.position if kind != GolemSitCombat.GROW else Vector3.INF)
		check(foe.health < 100000, "%s strikes it" % kind)
		if int(expect[kind]) >= 0:
			check(foe.state == int(expect[kind]), "%s: %s" % [kind, "thrown" if int(expect[kind]) == Unit.State.THROWN else "rolled"])
		else:
			check(foe.state != Unit.State.THROWN and foe.state != Unit.State.ROLL, "%s: only hurt" % kind)
		foe.take_damage(10000000)
	# The arm wipe: the slam's dice — at 31,3 m 24 % whirled up, 24 % rolled.
	g.knock_height_override = -1.0
	check_near(g.slam_lift_chance(), 0.24, "(31,3 m: the slam whirls up 24 %)")
	seed(7)
	var c0: Vector3 = c.impact_point(GolemSitCombat.WIPE_R)
	var foes: Array[Unit] = []
	for i in range(-6, 7):
		for j in range(-6, 7):
			var q: Vector3 = c0 + Vector3(float(i) * 1.1, 0.0, float(j) * 1.1)
			if foes.size() < c.max_targets(GolemSitCombat.WIPE_R) and c.in_area(GolemSitCombat.WIPE_R, q):
				foes.append(_foe(w, q.x, q.z, 100000))
	c._land(GolemSitCombat.WIPE_R, c0)
	var thrown: int = 0
	var rolled: int = 0
	for f in foes:
		thrown += 1 if f.state == Unit.State.THROWN else 0
		rolled += 1 if f.state == Unit.State.ROLL else 0
	check(foes.size() >= 12 and thrown > 0 and rolled > 0 and thrown + rolled < foes.size(),
		"the wipe: some whirled up (%d), some rolled (%d), the rest only hurt (of %d)" % [thrown, rolled, foes.size()])
	_free_world(w)


## Nutzermeldung 2026-11-20: zu einem Gebaeude krabbelte sie nur, bis die Spitze der Beinschneise es beruehrte, und
## setzte sich dort. Jetzt wie bei Einheiten: sie setzt sich erst, wenn es GOLEM_CRAB_REACH_DEPTH tief in einer Zone liegt.
func test_crab_crawls_well_into_reach_of_a_building() -> void:
	var w: Dictionary = _make_world()
	var g: Golem = _crab_golem(w, Vector3(64, 5, 30))
	g.sit_attacks_enabled = true
	var feet: Vector3 = g.position + g.heading() * g.seat_back_m()
	var c: GolemSitCombat = GolemSitCombat.new(g)
	var ahead: float = 2.0
	while c.in_area(GolemSitCombat.KICK_L, feet + Vector3(0, 0, ahead + 0.5)) 			or c.in_area(GolemSitCombat.KICK_R, feet + Vector3(0, 0, ahead + 0.5)) 			or c.in_area(GolemSitCombat.STOMP_L, feet + Vector3(0, 0, ahead + 0.5)):
		ahead += 0.5
	var hut: Building = w.bm.place(HUT_SCENE, w.t1, Vector2i(int(feet.x) - 1, int(feet.z + ahead + 2.0)), 0, true)
	check(hut != null and not g._crab_reaches(hut), "an enemy hut just beyond her reach")
	_run_until(w, func() -> bool: return g.is_crabbing(), 300)
	check(g.is_crabbing(), "she gets up for it")
	_run_until(w, func() -> bool: return g._crab == Golem.CRAB_DOWN or not g.is_crabbing(), 1200)
	check(g._crab_reaches_deep(hut), "she sits down with it well within reach, not at the edge")
	var near: float = hut.footprint_distance_to(Vector2(g.position.x, g.position.z))
	var tip: float = g.seat_back_m() + g.sit_kick_to() * g.sit_combat._sz()
	check(tip - near >= g.seat_back_m() * Balance.GOLEM_CRAB_REACH_DEPTH * 0.9,
		"the hut lies %.1f m inside the tip of her leg's lane (it was 0,1 m before the fix)" % (tip - near))
	_free_world(w)


## Trampeln beim Drehen im Sitzen (Nutzervorgabe 2026-11-20): solange sie sich im Sitzen dreht, nimmt jeder Feind unter
## ihren Fuessen und Haenden Trampelschaden (Kreise wie die Glieder im Krebsgang); im Ruhesitzen nicht, und wer neben
## den Gliedern steht, nicht.
func test_turning_on_the_seat_tramples_under_feet_and_hands() -> void:
	var w: Dictionary = _make_world()
	var g: Golem = _seated(w)
	var c: GolemSitCombat = g.sit_combat
	check(g.tramples(), "(she tramples at her size)")
	var spots: Array[Vector3] = [c.foot_point(1.0), c.foot_point(-1.0), c.hand_point(1.0), c.hand_point(-1.0)]
	var under: Array[Unit] = []
	for p in spots:
		under.append(_foe(w, p.x, p.z, 100000))
	var side: Vector3 = g.position + c.left() * (g.crab_limb_radius() + 2.0)   # beside the seat, under no limb
	var beside: Unit = _foe(w, side.x, side.z, 100000)
	g._tick_pos = g.position
	g._tick_trample(TICK)
	var hurt: int = 0
	for u in under:
		hurt += 1 if u.health < 100000 else 0
	check(hurt == 0 and beside.health == 100000, "sitting still: nothing is trampled")
	c.turning = true
	check(g.sit_turn_tramples(), "turning on the seat she treads")
	g._tick_pos = g.position
	g._tick_trample(TICK)
	for i in range(under.size()):
		check(under[i].health == 100000 - g.trample_damage(), "under limb %d: one trample hit (%d)" % [i, 100000 - under[i].health])
	check(beside.health == 100000, "beside the seat, under no limb: nothing")
	g._tick_pos = g.position
	g._tick_trample(TICK)
	check(under[0].health == 100000 - g.trample_damage(), "the same foe at most once per trample interval")
	c.turning = false
	_free_world(w)
	# The crab stand (user spec 2026-11-20): turning on the spot treads under her four limbs as crawling does.
	var w2: Dictionary = _make_world()
	var h: Golem = _crab_golem(w2)
	h._crab = Golem.CRAB_STAND
	check(h.crab_walking(), "(in the crab stand)")
	var limb: Vector3 = h.crab_contacts()[0]
	var foe: Unit = _foe(w2, limb.x, limb.z, 100000)
	h._tick_pos = h.position
	h._tick_heading = h.heading()
	h._tick_trample(TICK)
	check(foe.health == 100000, "standing still in the crab stand: nothing")
	h._tick_heading = h.heading().rotated(Vector3.UP, deg_to_rad(3.0))
	h._tick_trample(TICK)
	check(foe.health == 100000 - h.trample_damage(), "turning on the spot: the foe under her foot is trampled (%d)" % (100000 - foe.health))
	_free_world(w2)


## Auswahlkreis im Sitzen (Nutzervorgabe 2026-11-20): seit der Sitzfaktor unter 2 liegt, war der Kreis groesser als der
## Zielkreis. Sitzend zeigt er jetzt genau den Zielkreis, stehend bleibt er (dort ist der Zielkreis halb so gross).
func test_seated_selection_ring_shows_the_target_circle() -> void:
	var w: Dictionary = _make_world()
	var g: Golem = _sit_golem(w, 0, Vector3(64, 5, 70))
	var standing: Vector2 = g.selection_ring_extents()
	check_near(standing.x, g.selection_ring_scale(), "standing: the plain ring")
	check_near(g.target_radius(), g.selection_ring_radius() * Balance.GOLEM_TARGET_RADIUS_SHARE * g.body_footprint_scale(), "(standing: the target circle is half of it, times her footprint)")
	_sit_until_seated(w, g)
	var seated: Vector2 = g.selection_ring_extents()
	check_near(seated.x * Golem.SELECTION_RING_MESH_RADIUS, g.target_radius(),
		"seated: the ring's outer edge lies on the target circle (%.2f m)" % g.target_radius(), 0.001)
	check(seated.x < standing.x, "and is smaller than the plain ring (factor 0,5 x %.1f)" % Balance.GOLEM_SIT_TARGET_RADIUS_FACTOR)
	_free_world(w)


## Bugfix 2026-11-22 (Spieltest): ein ~20 m hoher Daemonengolem trat im Stehen nach einem Feuerkrieger
## genau vor sich und traf nie — der stand zwischen den beiden Schneisen. Unter 30 m wuchs der Beinabstand
## mit der Koerperbreite (der Daemon ist 25 % breiter), die Schneise nur langsam; ab ~17 m (Genesis ~19 m)
## klaffte in der Mitte eine Luecke. Jetzt: der Beinabstand ist hoechstens die halbe Schneisenbreite.
## Steht bewusst am Dateiende: jeder Spawn zieht aus dem geseedeten RNG, und davor eingefuegt verschob der
## Test den Strom so, dass test_sitting_she_turns_for_a_much_better_attack (strom-empfindlich) fehlschlug.
func test_kick_lanes_leave_no_gap_in_the_middle() -> void:
	var w: Dictionary = _make_world()
	var d: DemonGolem = _spawn(w, load("res://scenes/units/demon_golem.tscn"), 0, Vector3(64, 5, 64)) as DemonGolem
	while d.height_m() < 19.9:
		d._credit_kill()
	check_near(d.height_m(), 20.0, "(the demon golem at 20 m)")
	d._stretch_queued = false
	d.knock_height_override = 0.0   # no throw dice (keeps the seeded RNG stream of later tests untouched)
	d.stance = Golem.STANCE_STAND
	d.facing = Vector3(0, 0, 1)
	d._heading = Vector3(0, 0, 1)
	var half: float = Golem.KICK_HALF_WIDTH * d.reach_factor()
	check(d.kick_leg_offset() <= half + Balance.GOLEM_KICK_LANE_SLACK,
		"20 m: the legs' lanes touch or overlap (offset %.2f, half width %.2f)" % [d.kick_leg_offset(), half])
	# A fire warrior right in the middle ahead, beyond the hands' circle but inside the lane's length.
	var ahead: float = (Golem.SLAM_FORWARD * d.limb_factor() + d.ground_radius(Golem.ATTACK_DRUM) + d._kick_extent().x) * 0.5
	var fw: Unit = _spawn(w, load("res://scenes/units/firewarrior.tscn"), 1, Vector3(64, 5, 64.0 + ahead))
	fw.max_health = 100000
	fw.health = 100000
	var frame: Array[Vector3] = d._heading_frame()
	for side in [1.0, -1.0]:
		d.kick_side = side
		check(d._in_hit_zone(Golem.ATTACK_KICK, fw.position, frame[0], frame[1]),
			"the target in the middle lies in the lane of the %s leg" % ("right" if side > 0.0 else "left"))
	check(d.attack_worth(Golem.ATTACK_KICK) > 0.0, "so the kick is worth something against it")
	d._kick()
	check(fw.health < 100000, "and the kick lands on it (%d HP left)" % fw.health)
	_free_world(w)
	# No golem has a gap at any size: offset <= half the lane's width.
	# (normal golem up to 80 m, demon golem up to 119 m — he falls apart at 120 —, genesis golem up to 100 m)
	for entry in [["res://scenes/units/golem.tscn", 80.0], ["res://scenes/units/demon_golem.tscn", 119.0],
			["res://scenes/units/genesis_golem.tscn", 100.0]]:
		var path: String = entry[0]
		var g: Golem = (load(path) as PackedScene).instantiate() as Golem
		var worst: float = -INF
		var at: float = 0.0
		for i in range(2000):
			var gap: float = g.kick_leg_offset() - Golem.KICK_HALF_WIDTH * g.reach_factor()
			if gap > worst:
				worst = gap
				at = g.height_m()
			if g.height_m() >= entry[1] - 0.01:
				break   # grown to the end
			if g is GenesisGolem:
				var gen: GenesisGolem = g as GenesisGolem
				if gen.stage < 8:
					gen.credit_brave(1.0)
				else:
					gen.grow_by_wood(200.0)
			else:
				g._credit_kill()
		check(worst <= Balance.GOLEM_KICK_LANE_SLACK,
			"%s: no gap between the lanes at any size (worst %.3f m at %.1f m)" % [path.get_file(), worst, at])
		g.free()


# --- Klein gegen gross, Reichweite gegen Golems (2026-11-23) ------------------------

func _big_dummy(w: Dictionary, tribe_id: int, at: Vector3, height: float) -> Golem:
	var g: Golem = _golem(w, tribe_id, at)
	while g.height_m() < height:
		g._credit_kill()
	g._stretch_queued = false
	g.snap_shown_size()
	g.max_health = 100000
	g.health = 100000
	return g


## Holds a golem in place and idle (it neither walks nor keeps a target).
func _pin(g: Golem, at: Vector3) -> void:
	g.state = Unit.State.IDLE
	g.attack_target = null
	g.position = at
	g._sync_soa_pos()


## Bugmeldung 2026-11-23: kleine Golems konnten grosse nicht angreifen. Sie massen Reichweite und
## Trefferzonen zur Mitte des Ziels, der Abstand der Koerper liess sie aber nie so nah heran — mit
## Angriffsbefehl standen sie davor und schlugen nie zu, ohne Befehl bemerkten sie den Riesen nicht.
## Jetzt zaehlt der Rand seines Zielkreises (Angriff, Zielsuche, Trefferzonen).
func test_a_small_golem_strikes_a_big_one() -> void:
	for ordered in [true, false]:
		var w: Dictionary = _make_world()
		var at: Vector3 = Vector3(60, 5, 60)
		var big: Golem = _big_dummy(w, 0, at, 31.0)
		var small: Golem = _golem(w, 1, at + Vector3(big.target_radius() + 6.0, 0, 0))
		small.max_health = 100000
		small.health = 100000
		check(small._flat_dist(small.position, big.position) > small.aggro_radius()
			and small.reach_dist_to(big) <= small.aggro_radius(),
			"(her middle lies beyond the small one's aggro radius, her rim within)")
		if ordered:
			small.order_attack(big)
		for i in range(200):
			_pin(big, at)
			_tick_world(w)
		var dealt: int = int(big.damage_taken.get(&"golem", 0))
		var label: String = "ordered" if ordered else "on her own"
		check(small.attack_target == big and small.reach_dist_to(big) <= small.reach(),
			"%s: the 4,7-m golem stands within reach of the 31-m one's rim (%.1f m)" % [label, small.reach_dist_to(big)])
		check(dealt > 0, "%s: and strikes her (%d damage in 20 s)" % [label, dealt])
		_free_world(w)


## Nutzervorgabe 2026-11-23: Katapulte und die Feuerkrieger an Deck eines Luftschiffs reichen gegen
## Golems weiter — je volle 10 m Golemhoehe +2 m, nur gegen Golems.
func test_catapult_and_deck_firewarriors_reach_farther_at_big_golems() -> void:
	var w: Dictionary = _make_world()
	var at: Vector3 = Vector3(64, 5, 64)
	var g: Golem = _golem(w, 1, at)
	check_near(Golem.ranged_reach_bonus(g), 0.0, "a fresh golem (4,7 m): no bonus")
	check_near(Golem.ranged_reach_bonus(null), 0.0, "nothing: no bonus")
	g = _big_dummy(w, 1, at + Vector3(0, 0, 30), 31.0)
	check_near(Golem.ranged_reach_bonus(g), 6.0, "%.1f m: +6 m" % g.height_m())
	var brave: Unit = _spawn(w, BRAVE_SCENE, 1, at)
	check_near(Golem.ranged_reach_bonus(brave), 0.0, "a brave: no bonus")
	# The catapult: 16 m, +6 m against her.
	var cat: SiegeEngine = _spawn(w, CATAPULT_SCENE, 0, Vector3(20, 5, 20)) as SiegeEngine
	for k in range(2):
		var crew: Unit = _spawn(w, BRAVE_SCENE, 0, cat.position + Vector3(1, 0, 0))
		crew.order_crew(cat)
		for i in range(300):
			_tick_world(w)
			if crew.siege_boarded:
				break
	check(cat.active_crew_count() >= 2, "(the catapult is manned)")
	# (to the rim of her target circle since 2026-12-25)
	var spot: Vector3 = cat.position + Vector3(cat.fire_range() + 5.0 + g.target_radius(), 0, 0)
	brave.position = cat.position + Vector3(0, 0, cat.fire_range() + 5.0)
	brave._sync_soa_pos()
	_pin(g, spot)
	w.um.tick(TICK)
	check_near(cat.fire_range_vs(g), cat.fire_range() + 6.0, "the catapult's range against her: 16 + 6 m")
	check(cat._nearest_enemy_unit(cat.fire_range()) == g, "her rim is 21 m away: in its range")
	_pin(g, cat.position + Vector3(cat.fire_range() + 6.5 + g.target_radius(), 0, 0))
	w.um.tick(TICK)
	check(cat._nearest_enemy_unit(cat.fire_range()) == null, "22,5 m: out of it (and the brave at 21 m too)")
	var hurt: bool = false
	for i in range(150):
		_pin(g, spot)
		brave.position = cat.position + Vector3(0, 0, cat.fire_range() + 5.0)
		brave._sync_soa_pos()
		_tick_world(w)
		if int(g.damage_taken.get(&"siege", 0)) + int(g.damage_taken.get(&"other", 0)) > 0:
			hurt = true
			break
	check(hurt, "it fires at her from 21 m off her rim and hits (%s)" % str(g.damage_taken))
	# Ordered from far off it drives up and stops with her rim in reach, not her middle.
	var before: int = int(g.damage_taken.get(&"siege", 0)) + int(g.damage_taken.get(&"other", 0))
	brave.position = Vector3(110, 5, 110)
	brave._sync_soa_pos()
	spot = cat.position + Vector3(cat.fire_range_vs(g) + 3.0 + g.target_radius(), 0, 0)
	_pin(g, spot)
	cat.order_attack(g)
	for i in range(200):
		_pin(g, spot)
		_tick_world(w)
	check(cat.reach_dist_to(g) > cat.fire_range_vs(g) - 1.5 and cat.reach_dist_to(g) <= cat.fire_range_vs(g),
		"ordered: it stops %.1f m off her rim (range %.1f)" % [cat.reach_dist_to(g), cat.fire_range_vs(g)])
	check(int(g.damage_taken.get(&"siege", 0)) + int(g.damage_taken.get(&"other", 0)) > before, "and goes on hitting her")
	_free_world(w)
	# The airship's deck firewarriors: 9 + 3 m to her rim, +6 m against her.
	var w2: Dictionary = _make_world()
	var ship: Airship = _spawn(w2, AIRSHIP_SCENE, 0, Vector3(40, 5, 64)) as Airship
	for i in range(80):
		_tick_world(w2)
	var fw: Unit = _spawn(w2, load("res://scenes/units/firewarrior.tscn"), 0, Vector3(41, 5, 64))
	fw.order_crew(ship)
	for i in range(300):
		_tick_world(w2)
		if fw.siege_boarded:
			break
	check(fw.siege_boarded, "(a firewarrior on deck)")
	var g2: Golem = _big_dummy(w2, 1, Vector3(100, 5, 100), 31.0)
	var reach: float = Firewarrior.FIRE_RANGE + Airship.RANGE_BONUS
	var spot2: Vector3 = ship.position + Vector3(reach + 5.0 + g2.target_radius(), 0, 0)
	spot2.y = 5.0
	_pin(g2, spot2)
	w2.um.tick(TICK)
	check(ship._best_enemy(reach) == null, "her rim 17 m away: beyond the plain deck reach (12 m)")
	check(ship._best_enemy(reach, true) == g2, "but within it plus her bonus (18 m)")
	var shot: bool = false
	for i in range(150):
		_pin(g2, spot2)
		_tick_world(w2)
		if int(g2.damage_taken.get(&"firewarrior", 0)) > 0:
			shot = true
			break
	var gap: float = UnitManager.rim_dist(ship.position, g2)
	check(shot and gap > reach, "the deck firewarrior hits her from %.1f m (%s)" % [gap, str(g2.damage_taken)])
	# With a preacher aboard the ordered approach counts to her rim as well (2026-12-25; before: her middle).
	check_near(ship._golem_reach_extra(g2), g2.target_radius() + 6.0, "firewarriors only: rim and bonus")
	var pr: Unit = _spawn(w2, PREACHER_SCENE, 0, Vector3(ship.position.x + 1.0, 5, ship.position.z))
	pr.order_crew(ship)
	for i in range(300):
		_pin(g2, Vector3(110, 5, 20))
		_tick_world(w2)
		if pr.siege_boarded:
			break
	check(pr.siege_boarded, "(a preacher on deck)")
	check_near(ship._golem_reach_extra(g2), g2.target_radius(), "with a preacher: the rim, no bonus")
	check_near(ship._golem_reach_extra(pr), 0.0, "anyone else: nothing")
	_free_world(w2)


## Blitz auf einen grossen Golem (2026-11-23): ein Klick auf seinen Koerper trifft ihn, auch weit von
## seiner Mitte — der Blitz misst zum Rand seines Zielkreises (wie jede Reichweite seit 2026-11-16).
func test_lightning_on_a_big_golems_body_strikes_him() -> void:
	var w: Dictionary = _make_world()
	var at: Vector3 = Vector3(64, 5, 64)
	var g: Golem = _big_dummy(w, 0, at, 60.0)
	var r: float = g.target_radius()
	check(r > LightningSpell.TARGET_RADIUS + 1.0, "(his target circle %.1f m is wider than the bolt's search)" % r)
	var click: Vector3 = at + Vector3(r - 0.5, 0, 0)
	_spawn(w, BRAVE_SCENE, 0, click + Vector3(LightningSpell.TARGET_RADIUS - 0.5, 0, 0))
	var spell: LightningSpell = LightningSpell.new()
	var before: int = g.health
	check(spell.execute(w.t1, click, w.ctx), "the bolt finds a victim")
	check(g.health < before, "the golem under the click is struck (%.1f m from his middle), not the brave beside it" % (r - 0.5))
	_free_world(w)


## Golem gegen Golem (Nutzervorgabe 2026-11-23): ein Golem macht anderen Golems mehr Schaden, je groesser
## der ANGREIFENDE Golem ist — 1 bei Startgroesse, 4 bei 80 m, 6 bei 120 m, linear dazwischen.
## Nur gegen Golems; andere Einheiten nehmen den normalen Schaden.
func test_bigger_golems_hit_other_golems_harder() -> void:
	check_near(Golem.golem_damage_mult_for_height(Balance.GOLEM_HEIGHT), 1.0, "starting size: 1")
	check_near(Golem.golem_damage_mult_for_height(80.0), 4.0, "80 m: 4")
	check_near(Golem.golem_damage_mult_for_height(120.0), 6.0, "120 m: 6")
	check_near(Golem.golem_damage_mult_for_height(100.0), 5.0, "100 m: 5 (linear)")
	var mid: float = (Balance.GOLEM_HEIGHT + 80.0) * 0.5
	check_near(Golem.golem_damage_mult_for_height(mid), 2.5, "half way to 80 m: 2,5")
	check_near(Golem.golem_damage_mult_for_height(150.0), 6.0, "beyond 120 m: stays 6")
	var w: Dictionary = _make_world()
	var big: Golem = _big_dummy(w, 0, Vector3(64, 5, 64), 80.0)
	check_near(big.golem_damage_mult(), 4.0, "(the full-grown golem: %.1f m)" % big.height_m())
	var small: Golem = _golem(w, 1, Vector3(90, 5, 64))
	var brave: Unit = _spawn(w, BRAVE_SCENE, 1, Vector3(90, 5, 70))
	var before: int = small.health
	small.take_damage(10, big)
	check(before - small.health == 40, "a blow of 10 from the 80-m golem costs the small one 40 (%d)" % (before - small.health))
	before = big.health
	big.take_damage(10, small)
	check(before - big.health == 10, "the small one's 10 stays 10 against the big one")
	before = brave.health
	brave.take_damage(10, big)
	check(before - brave.health == 10, "against anyone but a golem the big one's 10 stays 10")
	check_near(big.golem_hit_mult(small), 4.0, "his attack choice counts the multiplied blow against a golem")
	check_near(big.golem_hit_mult(brave), 1.0, "and the plain one against a brave")
	_free_world(w)


## Trampeln unter Golems (Nutzervorgabe 2026-11-23): ein Golem, der mindestens ein Viertel so gross ist wie
## der Trampelnde, nimmt von dessen Fuessen keinen Schaden; ein kleinerer schon (mit dem Golem-Faktor).
func test_a_golem_a_quarter_her_height_is_not_trampled() -> void:
	var w: Dictionary = _make_world()
	var at: Vector3 = Vector3(64, 5, 64)
	var big: Golem = _big_dummy(w, 0, at, 80.0)
	var quarter: Golem = _golem(w, 1, at + Vector3(1.0, 0, 0))
	while quarter.height_m() < big.height_m() * Balance.GOLEM_TRAMPLE_IMMUNE_SHARE:
		quarter._credit_kill()
	quarter._stretch_queued = false
	var small: Golem = _golem(w, 1, at + Vector3(-1.0, 0, 0))
	_level_to(small, 7)
	small._stretch_queued = false
	check(small.height_m() < big.height_m() * 0.25 and quarter.height_m() >= big.height_m() * 0.25,
		"(%.1f m and %.1f m under the %.0f-m golem)" % [small.height_m(), quarter.height_m(), big.height_m()])
	for u in [quarter, small]:
		u.max_health = 100000
		u.health = 100000
	big._tick_pos = big.position
	big.position += Vector3(0.3, 0, 0)
	big._tick_trample(TICK)
	check(quarter.health == 100000, "a quarter of her height: not hurt by her feet")
	check(small.health == 100000 - big.trample_damage() * 4,
		"smaller: trampled, %d x the golem factor 4 at 80 m" % big.trample_damage())
	check(big.trample_damage() == 30, "30 trample damage at 80 m (user spec 2026-11-23)")
	_free_world(w)


# --- Golem-Sounds, die Golems erzeugen (2026-12-05/06) --------------------------------------
# Am Dateiende: jede erzeugte Einheit zieht eine Zufallszahl, und weiter oben verschoebe das den
# Zufallsstrom aller folgenden Tests (test_sitting_she_turns_for_a_much_better_attack haengt daran).

## Die Aufsetzer kommen aus den Clips der Modelle: im Gang die Fersen bei rund 49 % und 99 %, im Krebsgang
## die Fuesse bei rund 34 % und 84 % (gemessen 2026-12-05), die Haende dazu oder mit dem Gegenfuss zugleich.
func test_steps_are_read_off_the_clips() -> void:
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	for f in ["res://scenes/units/golem.tscn", "res://scenes/units/demon_golem.tscn", "res://scenes/units/genesis_golem.tscn"]:
		var g: Golem = (load(f) as PackedScene).instantiate() as Golem
		tree.root.add_child(g)
		if g._model == null:
			g._create_model()
		var fname: String = f.get_file()
		check(g._skeleton() != null, "%s: the model has a skeleton" % fname)
		var walk: Array = GolemSteps.contacts(g.model_file(), g._anim, g._skeleton(), Golem.CLIP_WALK, false)
		check(walk.size() == 2, "%s: two steps per walk loop (%s)" % [fname, walk])
		if walk.size() == 2:
			check_near(float(walk[0].phase), 0.49, "%s: one heel at about 49 %%" % fname, 0.04)
			check_near(float(walk[1].phase), 0.99, "%s: the other at about 99 %%" % fname, 0.04)
		var crab: Array = GolemSteps.contacts(g.model_file(), g._anim, g._skeleton(), Golem.CLIP_CRAB_WALK, true)
		var feet: Array = crab.filter(func(c: Dictionary) -> bool: return not c.hand)
		check(feet.size() == 2, "%s: both feet in the crab walk (%s)" % [fname, crab])
		if feet.size() == 2:
			check_near(float(feet[0].phase), 0.34, "%s: one foot at about 34 %%" % fname, 0.04)
			check_near(float(feet[1].phase), 0.84, "%s: the other at about 84 %%" % fname, 0.04)
		check(crab.size() == 2 or crab.size() == 4, "%s: the hands on their own or with the other foot (%d)" % [fname, crab.size()])
		g.free()


## Im Spiel: jeder Aufsetzer, ueber den der Gang-Clip laeuft, spielt golem_step — mit der Lautstaerke ihrer
## Groesse, unter 30 m gar nicht; im Krebsgang golem_crab_step / golem_crab_hand, solange es die gibt.
func test_walking_golem_plays_her_steps() -> void:
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	for h in [20.0, 55.0]:
		var g: Golem = _golem_of_height(h)
		tree.root.add_child(g)
		if g._model == null:
			g._create_model()
		var audio: FakeAudio = FakeAudio.new()
		audio.known = [&"golem_step"]
		g._audio_checked = true
		g._audio_node = audio
		g._play_clip(Golem.CLIP_WALK, 1.0, true)
		for phase in [0.0, 0.3, 0.6, 0.9, 0.1]:   # over 49 % and over the loop's end (99 %)
			g._anim.seek(phase * g._anim.current_animation_length, true)
			g._tick_steps()
		if h < 30.0:
			check(audio.played.is_empty(), "%.0f m: silent (%s)" % [g.height_m(), audio.played])
		else:
			check(audio.played.size() == 2, "%.0f m: two steps (%s)" % [g.height_m(), audio.played])
			for p in audio.played:
				check(p[0] == &"golem_step", "the step sound")
				check_near(float(p[1]), GolemSteps.volume(g.height_m()), "at the volume of her size", 0.001)
			audio.played.clear()
			g._play_clip(Golem.CLIP_CRAB_WALK, 1.0, true)
			for phase in [0.0, 0.25, 0.5, 0.75, 0.999]:
				g._anim.seek(phase * g._anim.current_animation_length, true)
				g._tick_steps()
			var contacts: int = GolemSteps.contacts(g.model_file(), g._anim, g._skeleton(),
				Golem.CLIP_CRAB_WALK, true).size()
			check(audio.played.size() == contacts, "crab walk: every touchdown (%d of %d)" % [audio.played.size(), contacts])
			check(audio.played.all(func(p: Array) -> bool: return p[0] == &"golem_step"),
				"without crab files the crab walk falls back on golem_step")
		audio.free()
		g.free()


## Wachsen (Nutzervorgabe 2026-12-06): zuerst golem_grow_deep, tiefer je groesser sie ist, 0,5 s spaeter
## golem_grow in normaler Tonhoehe — jeder mit eigenen Dateien, ohne Rueckfall.
func test_growing_plays_a_deep_then_a_normal_sound() -> void:
	check_near(Golem.grow_pitch(Balance.GOLEM_HEIGHT), 1.0, "at summoning size: as recorded")
	check_near(Golem.grow_pitch(2.0), 1.0, "a smaller (young demon) golem is not higher")
	check_near(Golem.grow_pitch(Balance.GOLEM_GROW_PITCH_LOW_HEIGHT), Balance.GOLEM_GROW_PITCH_AT_LOW, "lowest at 120 m")
	check_near(Golem.grow_pitch(200.0), Balance.GOLEM_GROW_PITCH_AT_LOW, "and no lower above")
	check(Golem.grow_pitch(30.0) < 1.0 and Golem.grow_pitch(80.0) < Golem.grow_pitch(30.0),
		"the bigger, the deeper (30 m %.2f, 80 m %.2f)" % [Golem.grow_pitch(30.0), Golem.grow_pitch(80.0)])
	var h0: float = Balance.GOLEM_HEIGHT
	var mid: float = sqrt(h0 * Balance.GOLEM_GROW_PITCH_LOW_HEIGHT)
	check_near(Golem.grow_pitch(mid), lerpf(1.0, Balance.GOLEM_GROW_PITCH_AT_LOW, 0.5),
		"every doubling of the height the same step down (halfway on the log scale)", 0.001)
	var g: Golem = _golem_of_height(55.0)
	var audio: FakeAudio = FakeAudio.new()
	audio.known = [&"golem_grow_deep", &"golem_grow"]
	g._audio_checked = true
	g._audio_node = audio
	g._start_grow_sfx()
	check(audio.played.size() == 1 and audio.played[0][0] == &"golem_grow_deep", "first the deep one (%s)" % [audio.played])
	if audio.played.size() == 1:
		check_near(float(audio.played[0][2]), Golem.grow_pitch(g.height_m()), "at the pitch of her size")
	g._tick_grow_sfx(0.4)
	check(audio.played.size() == 1, "the normal one not yet after 0,4 s")
	g._tick_grow_sfx(0.1)
	check(audio.played.size() == 2 and audio.played[1][0] == &"golem_grow", "after 0,5 s the normal one (%s)" % [audio.played])
	if audio.played.size() == 2:
		check_near(float(audio.played[1][2]), 1.0, "at normal pitch")
	g._tick_grow_sfx(1.0)
	check(audio.played.size() == 2, "and only once")
	audio.played.clear()
	audio.known = [&"golem_grow"]
	g._start_grow_sfx()
	g._tick_grow_sfx(0.5)
	check(audio.played.size() == 1 and audio.played[0][0] == &"golem_grow",
		"each sound has its own files: without golem_grow_deep only the normal one plays (%s)" % [audio.played])
	audio.free()
	g.free()


# --- Zielprioritaet (Nutzervorgabe 2026-12-06) ----------------------------------------------------
# Gegner, die die Golemin gerade aktiv angreifen, bekommen GOLEM_ATTACKER_WEIGHT-mal (2) so viel
# Aufmerksamkeit wie andere: ihr Schaden zaehlt doppelt in der Angriffswahl, ihre Entfernung halb bei
# der Zielwahl und im Zieldeckel. Die Schamanin ist immer das Topziel (GOLEM_SHAMAN_WEIGHT).

const SHAMAN_SCENE: PackedScene = preload("res://scenes/units/shaman.tscn")


## Laesst `u` die Golemin `g` aktiv angreifen (Ziel sie, im Kampf, nicht in der zweiten Reihe).
func _fights(u: Unit, g: Golem) -> void:
	u.attack_target = g
	u.state = Unit.State.ATTACK
	u._in_melee = true
	u._combat_waiting = false


## Setzt `u` nach `p` und zieht SoA-Spiegel und Raster nach (sonst sieht die Abfrage ihn am alten Platz).
func _place(w: Dictionary, u: Unit, p: Vector3) -> void:
	u.position = p
	u._sync_soa_pos()
	w.um._rebuild_grid()


func test_only_an_enemy_that_actively_fights_her_counts_as_attacker() -> void:
	var w: Dictionary = _make_world()
	var g: Golem = _golem(w, 0, Vector3(50, 5, 50))
	var u: Unit = _foe(w, 50.0, 51.5, 1000)
	check(not g.fights_me(u) and is_equal_approx(g.foe_weight(u), 1.0), "a bystander: plain attention")
	_fights(u, g)
	check(g.fights_me(u) and is_equal_approx(g.foe_weight(u), Balance.GOLEM_ATTACKER_WEIGHT),
		"striking her: twice the attention")
	u._in_melee = false
	check(not g.fights_me(u), "still walking up to her: not yet")
	u._in_melee = true
	u._combat_waiting = true
	check(not g.fights_me(u), "waiting in the second row: no")
	u._combat_waiting = false
	var other: Golem = _golem(w, 0, Vector3(60, 5, 60))
	u.attack_target = other
	check(not g.fights_me(u), "fighting another golem of her tribe: no")
	var sh: Unit = _spawn(w, SHAMAN_SCENE, 1, Vector3(40, 5, 40))
	check(is_equal_approx(g.foe_weight(sh), Balance.GOLEM_SHAMAN_WEIGHT), "the enemy shaman: always the top target")
	_free_world(w)


func test_damage_on_an_attacker_counts_twice_in_the_attack_choice() -> void:
	var w: Dictionary = _make_world()
	var g: Golem = _golem(w, 0, Vector3(50, 5, 50))
	g.facing = Vector3(0, 0, 1)
	var one: Unit = _foe(w, 50.0, 51.5, 1000)
	check_near(g.attack_worth(Golem.ATTACK_KICK), 45.0, "a bystander in the lane: the kick does 45")
	_fights(one, g)
	check_near(g.attack_worth(Golem.ATTACK_KICK), 90.0, "the same unit fighting her: worth twice as much")
	one.health = 20
	check_near(g.attack_worth(Golem.ATTACK_KICK), 40.0, "no overkill: twice the 20 HP it has left")
	# The drum, hit by hit: the attacker's share doubles, the bystander's stays.
	one.health = 1000
	var two: Unit = _foe(w, 51.6, 51.2, 1000)
	g.stance = Golem.STANCE_CROUCH
	check_near(g.attack_worth(Golem.ATTACK_DRUM), 42.0 * 2.0 + 42.0, "drum: attacker 2 x 42, bystander 42")
	# The attack value follows: the kick per second doubles with the unit it strikes fighting her.
	g.stance = Golem.STANCE_STAND
	two.attack_target = null
	var kick_fights: float = g.attack_value(Golem.ATTACK_KICK)
	one.attack_target = null
	check_near(g.attack_value(Golem.ATTACK_KICK), kick_fights / 2.0, "kick value: half without the attacker", 0.0001)
	_free_world(w)


func test_the_shaman_beats_any_crowd_in_the_attack_choice() -> void:
	var w: Dictionary = _make_world()
	var g: Golem = _golem(w, 0, Vector3(50, 5, 50))
	g.facing = Vector3(0, 0, 1)
	var impact: Vector3 = g.position + g.heading() * (Golem.SLAM_FORWARD * g.limb_factor())
	for i in range(5):
		var b: Unit = _foe(w, impact.x + cos(float(i)) * 0.6, impact.z + sin(float(i)) * 0.6, 1000)
		_fights(b, g)
	var sh: Unit = _spawn(w, SHAMAN_SCENE, 1, Vector3(50, 5, 54.0))
	sh.health = 1
	check(g._victims(Golem.ATTACK_KICK).has(sh) and not g._victims(Golem.ATTACK_SLAM).has(sh),
		"(the shaman in the kick lane, outside the circle)")
	check(g._choose_attack() == Golem.ATTACK_KICK, "five attackers in the circle, the shaman with 1 HP in the lane: the kick")
	_free_world(w)


func test_the_target_cap_takes_the_shaman_and_attackers_first() -> void:
	var w: Dictionary = _make_world()
	var g: Golem = _golem(w, 0, Vector3(50, 5, 50))
	g.facing = Vector3(0, 0, 1)
	var impact: Vector3 = g.position + g.heading() * (Golem.SLAM_FORWARD * g.limb_factor())
	for i in range(7):
		_foe(w, impact.x + cos(float(i)) * 0.5, impact.z + sin(float(i)) * 0.5, 1000)
	var att: Unit = _foe(w, impact.x + 0.9, impact.z, 1000)
	var sh: Unit = _spawn(w, SHAMAN_SCENE, 1, impact + Vector3(-1.1, 0, 0))
	check(g._victims(Golem.ATTACK_SLAM).has(att) and g._victims(Golem.ATTACK_SLAM).has(sh), "(both inside the circle)")
	var cap: int = g.max_targets_of(Golem.ATTACK_SLAM)
	var struck: Array = g._struck_targets(Golem.ATTACK_SLAM).units
	check(struck.size() == cap and struck[0] == sh, "the shaman goes first although she stands furthest off")
	check(not struck.has(att), "a bystander at 0,9 m stays behind those at 0,5 m")
	_fights(att, g)
	struck = g._struck_targets(Golem.ATTACK_SLAM).units
	check(struck[0] == sh and struck[1] == att, "fighting her it counts at 0,45 m: right after the shaman")
	_free_world(w)


func test_target_choice_halves_the_distance_of_attackers_and_takes_the_shaman_first() -> void:
	var w: Dictionary = _make_world()
	var g: Golem = _golem(w, 0, Vector3(50, 5, 50))
	var near: Unit = _foe(w, 51.5, 50.0, 1000)    # 1,5 m
	var att: Unit = _foe(w, 47.5, 50.0, 1000)     # 2,5 m
	check(g._nearest_enemy_in_reach() == near, "in reach, nobody fights her: the nearest")
	_fights(att, g)
	check(g._nearest_enemy_in_reach() == att, "2,5 m fighting her counts as 1,25 m: before 1,5 m")
	var sh: Unit = _spawn(w, SHAMAN_SCENE, 1, Vector3(50, 5, 52.9))
	check(g._nearest_enemy_in_reach() == sh, "the shaman in reach: always her")
	_place(w, sh, Vector3(50, 5, 65))
	# The scan (idle, retargeting): bystander at 5 m, attacker at 9 m - 4,5 m with half the distance.
	_place(w, near, Vector3(55, 5, 50))
	_place(w, att, Vector3(41, 5, 50))
	check(g._scan_for_enemy(12.0) == att, "scan: attacker at 9 m before a bystander at 5 m")
	_place(w, att, Vector3(39, 5, 50))
	check(g._scan_for_enemy(12.0) == near, "attacker at 11 m (5,5): the bystander at 5 m")
	check(g._scan_for_enemy(20.0) == sh, "the shaman at 15 m in the radius: her")
	_free_world(w)


func test_in_a_fight_she_picked_herself_she_turns_on_the_shaman_in_reach_but_keeps_an_order() -> void:
	var w: Dictionary = _make_world()
	var g: Golem = _golem(w, 0, Vector3(50, 5, 50))
	var b: Unit = _foe(w, 51.5, 50.0, 100000)
	g._begin_attack(b)
	_tick_world(w)
	check(g.attack_target == b, "fighting the brave she picked")
	# The shaman in her aggro radius but out of reach: she keeps her target (user spec 2026-12-06).
	var sh: Unit = _spawn(w, SHAMAN_SCENE, 1, Vector3(50, 5, 50.0 + g.aggro_radius() - 1.0))
	sh.max_health = 100000
	sh.health = 100000
	check(g.reach_dist_to(sh) > g.reach(), "(the shaman stands out of reach)")
	for i in range(30):   # (a blow wound up is finished first: no retargeting in mid-swing)
		_tick_world(w)
		_place(w, sh, Vector3(50, 5, 50.0 + g.aggro_radius() - 1.0))   # (she stays where she is)
	check(g.attack_target == b, "the shaman marches into her aggro radius out of reach: she stays with the brave")
	# Within reach: now she turns on her.
	_place(w, sh, Vector3(50, 5, 52.5))
	for i in range(30):
		_tick_world(w)
		_place(w, sh, Vector3(50, 5, 52.5))
	check(g.attack_target == sh, "the shaman within reach: she turns on her")
	# An ordered target is kept.
	g.order_attack(b)
	for i in range(30):
		_tick_world(w)
		_place(w, sh, Vector3(50, 5, 52.5))
	check(g.attack_target == b, "ordered at the brave: she stays with it")
	_free_world(w)


func test_seated_she_values_attackers_twice_and_strikes_the_shaman_first() -> void:
	var w: Dictionary = _make_world()
	var g: Golem = _golem(w, 0, Vector3(50, 5, 50))
	var c: GolemSitCombat = GolemSitCombat.new(g)
	var kind: StringName = GolemSitCombat.STOMP_L
	var u: Unit = _foe(w, 52.0, 52.0, 100000)
	var hit: Array[Unit] = [u]
	var plain: float = c._value(kind, hit)
	check(plain > 0.0, "(a sit attack is worth something against it)")
	_fights(u, g)
	check_near(c._value(kind, hit), plain * 2.0, "fighting her: twice the worth", 0.0001)
	var sh: Unit = _spawn(w, SHAMAN_SCENE, 1, Vector3(53, 5, 53))
	sh.health = 1
	var only_sh: Array[Unit] = [sh]
	check(c._value(kind, only_sh) > c._value(kind, hit), "the shaman with 1 HP beats an attacker with full health")
	_free_world(w)


## Farben je Punkt (Bugfix 2026-12-06): Godots Import liess sie an der Hautschicht "Schulter" des Golems aus (keine
## Textur, Hautfarbe je Punkt) — sie war im Spiel weiss. Golem.use_vertex_colors schaltet sie fuer jede Flaeche mit
## Punktfarben ein, eine Materialkopie fuer alle Golems.
func test_vertex_colours_are_switched_on_for_every_surface_that_has_them() -> void:
	var model: Node3D = AssetLibrary.instantiate_model("models/units/golem.glb")
	if model == null:
		check(true, "(no golem model present: nothing to check)")
		return
	Golem.use_vertex_colors(model)
	var coloured: int = 0
	var shoulder: bool = false
	for m in model.find_children("*", "MeshInstance3D", true, false):
		var mi: MeshInstance3D = m as MeshInstance3D
		for s in range(mi.mesh.get_surface_count()):
			if (mi.mesh.surface_get_format(s) & Mesh.ARRAY_FORMAT_COLOR) == 0:
				continue
			coloured += 1
			var mat: BaseMaterial3D = mi.get_active_material(s) as BaseMaterial3D
			check(mat != null and mat.vertex_color_use_as_albedo, "%s surface %d: its vertex colours are used" % [mi.name, s])
			if mi.mesh.surface_get_material(s) != null and mi.mesh.surface_get_material(s).resource_name == "Schulter":
				shoulder = true
	check(coloured > 0 and shoulder, "the golem has coloured surfaces, among them the skin over the shoulders")
	var again: Node3D = AssetLibrary.instantiate_model("models/units/golem.glb")
	Golem.use_vertex_colors(again)
	var a: MeshInstance3D = model.find_child("Koerper", true, false) as MeshInstance3D
	var b: MeshInstance3D = again.find_child("Koerper", true, false) as MeshInstance3D
	if a != null and b != null:
		check(a.get_surface_override_material(1) == b.get_surface_override_material(1), "one material copy for every golem")
	model.free()
	again.free()


# --- Grenzen der Golem-Einebnung (Nutzervorgabe 2026-12-06) ----------------------------------------
# Um jedes Gebaeude (eigen wie gegnerisch) bleibt eine Schutzzone mit doppelter Breite und Tiefe stehen;
# eingeebnet wird nur Gelaende bis GOLEM_LEVEL_MAX_SPAN (4 m) ueber dem Einebnungspunkt.

func test_the_guard_zone_doubles_width_and_depth_of_a_building() -> void:
	check(Golem.level_guard_rect(Rect2i(10, 10, 4, 4)) == Rect2i(8, 8, 8, 8), "hut 4x4: 8x8, centred")
	check(Golem.level_guard_rect(Rect2i(10, 10, 6, 6)) == Rect2i(7, 7, 12, 12), "temple 6x6: 12x12")
	check(Golem.level_guard_rect(Rect2i(10, 10, 7, 4)) == Rect2i(6, 8, 15, 8), "workshop 7x4: 4 cells margin across (odd: rounded up), 2 along")
	check(Golem.level_guard_rect(Rect2i(10, 10, 1, 1)) == Rect2i(9, 9, 3, 3), "a 1x1 depot: at least one cell of margin")


func test_the_guard_zones_cover_enemy_buildings_too() -> void:
	var w: Dictionary = _make_world()
	var g: Golem = _golem(w, 0, Vector3(50, 5, 50))
	var own: Building = w.bm.place(HUT_SCENE, w.t0, Vector2i(40, 40), 0, true)
	var enemy: Building = w.bm.place(HUT_SCENE, w.t1, Vector2i(60, 60), 0, true)
	var zones: Array[Rect2i] = g._sit_blocked_cells()
	check(zones.has(Golem.level_guard_rect(own.footprint_rect())), "own hut: its guard zone")
	check(zones.has(Golem.level_guard_rect(enemy.footprint_rect())), "enemy hut: the same guard zone")
	_free_world(w)


func test_standing_levelling_spares_the_guard_zone_and_high_cliffs() -> void:
	var w: Dictionary = _make_world(8.0)
	var at: Vector3 = Vector3(50, 5, 50)
	# Lowest spot 5,0 in the middle, around it ground at 8 m (3 m above: levelled) and a cliff at 9,5+.
	for vz in range(40, 61):
		for vx in range(40, 61):
			var d: float = Vector2(float(vx) - 50.0, float(vz) - 50.0).length()
			if d <= 1.0:
				w.td.set_vertex_height(vx, vz, 5.0)
			elif vx >= 53:
				w.td.set_vertex_height(vx, vz, 9.5)   # 4,5 m above the level: a cliff, stays
	var plan: Dictionary = Golem.flatten_plan(w.td, at, 6.0, 1.0, 0.25)
	var plan_capped: Dictionary = Golem.flatten_plan(w.td, at, 6.0, 1.0, 0.25, INF, {}, -INF, [], Balance.GOLEM_LEVEL_MAX_SPAN)
	var cliff_before: int = 0
	var cliff_after: int = 0
	var low_after: int = 0
	for idx in (plan.indices as PackedInt32Array):
		if idx % w.td.verts >= 53:
			cliff_before += 1
	for idx in (plan_capped.indices as PackedInt32Array):
		if idx % w.td.verts >= 53:
			cliff_after += 1
		elif w.td.heights[idx] <= 8.01:
			low_after += 1
	check(cliff_before > 0, "(without the limit the cliff was cut down: %d vertices)" % cliff_before)
	check(cliff_after == 0, "with the limit the cliff 4,5 m above the level stays")
	check(low_after > 0, "ground 3 m above the level is still levelled (%d vertices)" % low_after)
	# A guard zone: none of its vertices is touched, and they do not set the level either.
	var zone: Rect2i = Rect2i(44, 44, 4, 4)
	var guarded: Dictionary = Golem.flatten_plan(w.td, at, 6.0, 1.0, 0.25, INF, {}, -INF, [zone], Balance.GOLEM_LEVEL_MAX_SPAN)
	var inside: int = 0
	for idx in (guarded.indices as PackedInt32Array):
		var vx: int = idx % w.td.verts
		var vz: int = idx / w.td.verts
		if vx >= 44 and vx <= 48 and vz >= 44 and vz <= 48:
			inside += 1
	check((guarded.indices as PackedInt32Array).size() > 0 and inside == 0, "the guard zone (and its corner vertices) stays as it is")
	_free_world(w)


func test_seated_levelling_spares_cliffs_more_than_4_m_above_her_feet() -> void:
	var w: Dictionary = _make_world(5.0)
	for vz in range(40, 61):
		for vx in range(53, 61):
			w.td.set_vertex_height(vx, vz, 9.5)   # 4,5 m above her feet
		for vx in range(47, 50):
			w.td.set_vertex_height(vx, vz, 8.0)   # 3 m above her feet
	var feet: Vector3 = Vector3(50, 5, 50)
	var plan: Dictionary = Golem.sit_level_plan(w.td, feet, Vector3(0, 0, 1), 0.0, 0.0, 0.0, 5.0, 1.0,
		TerrainData.SEA_LEVEL + Balance.GOLEM_FLATTEN_ABOVE_WATER, [], INF, 8.0, Balance.GOLEM_LEVEL_MAX_SPAN)
	var cliff: int = 0
	var bump: int = 0
	for idx in (plan.indices as PackedInt32Array):
		var vx: int = idx % w.td.verts
		if vx >= 53:
			cliff += 1
		elif vx >= 47 and vx < 50:
			bump += 1
	check(cliff == 0, "the cliff 4,5 m above her feet stays")
	check(bump > 0, "the bump 3 m above her feet comes down (%d vertices)" % bump)
	_free_world(w)


## User spec 2026-12-10: the levelling changes only ground CONNECTED to the spot under her. A guard zone across the
## whole region shields what lies behind it; with a way around it, the ground behind comes down as before.
func test_levelling_stops_at_a_guard_zone_it_cannot_pass() -> void:
	var w: Dictionary = _make_world(7.0)   # 2 m above her feet everywhere
	var feet: Vector3 = Vector3(50, 5, 50)
	var floor_h: float = TerrainData.SEA_LEVEL + Balance.GOLEM_FLATTEN_ABOVE_WATER
	var wall: Array[Rect2i] = [Rect2i(30, 53, 40, 2)]   # vertices z 53..55 across the whole box
	var gate: Array[Rect2i] = [Rect2i(44, 53, 13, 2)]   # the same zone, ground left free at both ends
	var counts: Array = []
	for zones in [[] as Array[Rect2i], wall, gate]:
		var plan: Dictionary = Golem.sit_level_plan(w.td, feet, Vector3(0, 0, 1), 0.0, 0.0, 0.0, 5.0, 1.0,
			floor_h, zones, INF, 8.0, Balance.GOLEM_LEVEL_MAX_SPAN)
		counts.append(_rows_split(w.td, plan, 52, 56))
	check(counts[0][1] > 0, "seated, without a zone the ground beyond z 56 comes down (%d)" % counts[0][1])
	check(counts[1][0] > 0 and counts[1][1] == 0,
		"seated, a zone across the region shields what lies behind it (before %d, behind %d)" % counts[1])
	check(counts[2][1] > 0, "seated, with a way around the zone the ground behind comes down (%d)" % counts[2][1])
	_free_world(w)
	# Standing: the same with the giant's levelling (lowest spot 5 m under him, ground at 8 m around).
	w = _make_world(8.0)
	for vz in range(49, 52):
		for vx in range(49, 52):
			if Vector2(float(vx) - 50.0, float(vz) - 50.0).length() <= 1.0:
				w.td.set_vertex_height(vx, vz, 5.0)
	counts.clear()
	for zones in [[] as Array[Rect2i], wall, gate]:
		var plan: Dictionary = Golem.flatten_plan(w.td, feet, 6.0, 1.0, 0.25, INF, {}, -INF, zones,
			Balance.GOLEM_LEVEL_MAX_SPAN)
		counts.append(_rows_split(w.td, plan, 52, 56))
	check(counts[0][1] > 0, "standing, without a zone the ground beyond z 56 comes down (%d)" % counts[0][1])
	check(counts[1][0] > 0 and counts[1][1] == 0,
		"standing, a zone across the region shields what lies behind it (before %d, behind %d)" % counts[1])
	check(counts[2][1] > 0, "standing, with a way around the zone the ground behind comes down (%d)" % counts[2][1])
	_free_world(w)


## User spec 2026-12-10: standing, the level comes only from ground connected to the spot under him - a deep
## spot behind a guard zone across the region does not pull it down; with a way around the zone it does.
func test_standing_level_ignores_a_low_spot_it_cannot_reach() -> void:
	var w: Dictionary = _make_world(8.0)
	for vz in range(49, 52):
		for vx in range(49, 52):
			if Vector2(float(vx) - 50.0, float(vz) - 50.0).length() <= 1.0:
				w.td.set_vertex_height(vx, vz, 7.0)   # the low spot under him
	for vx in range(48, 53):
		w.td.set_vertex_height(vx, 56, 5.0)   # a deeper spot behind the zone, (50, 56) inside his radius
	var at: Vector3 = Vector3(50, 7, 50)
	var lowest: Array = []
	for zones in [[Rect2i(30, 53, 40, 2)] as Array[Rect2i], [Rect2i(44, 53, 13, 2)] as Array[Rect2i]]:
		var plan: Dictionary = Golem.flatten_plan(w.td, at, 6.0, 1.0, 0.25, INF, {}, -INF, zones,
			Balance.GOLEM_LEVEL_MAX_SPAN)
		var m: float = INF
		for t in (plan.targets as PackedFloat32Array):
			m = minf(m, t)
		lowest.append(m)
	check(lowest[0] >= 6.99 and lowest[0] < 7.5,
		"a zone across the region: the level stays at the low spot under him (lowest target %.2f)" % lowest[0])
	check(lowest[1] < 5.5, "with a way around the zone the deeper spot sets the level (lowest target %.2f)" % lowest[1])
	_free_world(w)


## How many vertices of a plan lie at z <= `before` and at z >= `behind`.
func _rows_split(td: TerrainData, plan: Dictionary, before: int, behind: int) -> Array:
	var a: int = 0
	var b: int = 0
	for idx in (plan.indices as PackedInt32Array):
		var vz: int = idx / td.verts
		if vz <= before:
			a += 1
		elif vz >= behind:
			b += 1
	return [a, b]


## (Am Dateiende, damit der Zufallsstrom der Tests davor gleich bleibt.)
## Im Nahkampf mit einem Bodenziel vor ihr und einem Luftschiff hinter ihr (2026-12-06): sie dreht sich zum Schiff,
## holt aus, sobald sie ihm zugewandt ist, und bleibt nicht zwischen beiden Richtungen haengen.
func test_in_melee_she_turns_to_an_airship_behind_her_before_the_swat() -> void:
	var w: Dictionary = _make_world()
	var ship: Airship = _crewed_airship(w, 1, Vector3(50, 5, 50))
	var g: Golem = _golem(w, 0, Vector3(ship.position.x, 5, ship.position.z + 3.0))
	_level_to(g, Balance.GOLEM_FINAL_BONUS_LEVEL)
	g._stretch_queued = false
	g.health = 100000
	g.max_health = 100000
	var foe: Unit = _spawn(w, WARRIOR_SCENE, 1, g.position + Vector3(0, 0, g.target_radius() + 0.5))
	foe.health = 100000
	g.facing = Vector3(0, 0, 1)
	g._heading = Vector3(0, 0, 1)   # facing the warrior, her back to the ship
	g._begin_attack(foe)
	var ticks: int = 0
	while g._pending_attack != Golem.ATTACK_SWAT and ticks < 80:
		_tick_world(w)
		ticks += 1
	check(g._pending_attack == Golem.ATTACK_SWAT, "she swats the airship behind her (%d ticks)" % ticks)
	var to: Vector3 = (ship.position - g.position) * Vector3(1, 0, 1)
	check(g.heading().dot(to.normalized()) >= cos(deg_to_rad(Balance.GOLEM_ATTACK_ALIGN_DEG)) - 0.001,
		"turned to it when she winds up")
	_free_world(w)


# --- Overdrive (Nutzervorgabe 2026-12-10; seit 2026-12-15 Gabe der Fuchsmagierin) -----------------

## Im Stamm der Fuchsmagierin waechst die normale Golemin ab 2000 Kills wieder: alle 250 weitere Kills ein
## Schritt, 8 % groesser (ab 80 m), je Schritt +1 Schaden (nicht Trampeln), +2 Ziele, +100 LP, +10 LP/s;
## nach 33 Schritten (10250 Kills; Nutzervorgabe 2026-12-15, vorher ab 3000 alle 150) ist sie 1 km gross. In anderen Staemmen bleibt alles bei 80 m.
func test_overdrive_grows_the_golem_from_2000_kills_to_one_kilometre() -> void:
	var w: Dictionary = _make_world()
	var g: Golem = _golem(w, 0, Vector3(50, 5, 50))
	g.kills = 911
	g._credit_kill()
	check(g.is_full_size() and is_equal_approx(g.height_m(), Balance.GOLEM_MAX_HEIGHT), "full-grown at 80 m")
	var cap: int = g.max_health_cap()
	var regen: float = g.regen_per_second()
	var targets: int = g.max_targets()
	var slam: int = g.attack_damage(Golem.ATTACK_SLAM)
	var kick: int = g.attack_damage(Golem.ATTACK_KICK)
	g.kills = 10250
	check(is_equal_approx(g.height_m(), Balance.GOLEM_MAX_HEIGHT) and g.max_health_cap() == cap,
		"without the fox mage she stays at 80 m")
	check(not g.overdrive_active(), "no overdrive for a tribe without the fox mage")
	check(not g.status_text().contains("Kills bis"), "without the overdrive the panel names no next step past 80 m")
	w.t0.shaman_kind = ShamanKind.FOX_MAGE
	check(g.overdrive_active(), "the fox mage's tribe has it")
	g.kills = 2249
	check(g.overdrive_steps() == 0 and is_equal_approx(g.height_m(), Balance.GOLEM_MAX_HEIGHT),
		"2249 kills: no overdrive step yet")
	g._credit_kill()
	check(g.overdrive_steps() == 1, "2250 kills: the first step")
	check_near(g.height_m(), Balance.GOLEM_MAX_HEIGHT * 1.08, "8 % taller", 0.001)
	check(g._stretch_queued, "the step plays the growth stretch")
	check(g.status_text().contains("Stufe 29/61   noch 250 Kills bis Stufe 30 (Overdrive)"),
		"the panel counts the growth spurts as stages on to 61 (user spec 2026-12-21)")
	check(g.max_health_cap() == cap + 100 and g.max_health == g.max_health_cap(), "+100 health limit")
	check_near(g.regen_per_second(), regen + 6.0, "+6 health per second (user spec 2026-12-15)")
	check(g.max_targets() == targets + 2, "+2 targets")
	check(g.attack_damage(Golem.ATTACK_SLAM) == slam + 1 and g.attack_damage(Golem.ATTACK_KICK) == kick + 1,
		"+1 damage on the attacks")
	check(g.overdrive_damage_bonus(Golem.CATEGORY_TRAMPLE) == 0, "trampling gets no flat bonus (it grows with the height)")
	check(is_equal_approx(g.tempo_height(), g.height_m()), "86 m: her timings still follow her height")
	check(not g.hits_friends(), "86 m: no friendly fire yet")
	g.kills = Golem.kills_for_overdrive_steps(8)
	check(g.height_m() < 150.0 and not g.hits_friends(), "step 8 (148 m): still none")
	g.kills = Golem.kills_for_overdrive_steps(9)
	check(g.height_m() >= 150.0 and g.hits_friends(), "step 9 (160 m): her own side is hit too")
	check(Golem.max_overdrive_steps() == 33 and Golem.kills_for_overdrive_steps(33) == 10250, "33 steps, 10250 kills")
	g.kills = 10249
	check(not g.overdrive_complete() and g.height_m() < Balance.GOLEM_OVERDRIVE_MAX_HEIGHT, "10249 kills: below 1 km")
	g._credit_kill()
	check(g.overdrive_complete(), "10250 kills: the overdrive is complete")
	check_near(g.height_m(), Balance.GOLEM_OVERDRIVE_MAX_HEIGHT, "1 km")
	g.kills = 20000
	check_near(g.height_m(), Balance.GOLEM_OVERDRIVE_MAX_HEIGHT, "and not beyond")
	check(g.max_health_cap() == cap + 3300, "33 steps: +3300 health limit")
	check(g.trample_damage() == 225, "1 km tramples for 225 (slower beyond 200 m, user spec 2026-12-15)")
	check(g.aggro_radius() >= 0.75 * g.reach() - 0.001 and g.aggro_radius() > Balance.GOLEM_AGGRO_MAX,
		"her aggro covers 3/4 of her reach (%.0f of %.0f m)" % [g.aggro_radius(), g.reach()])
	var other: Golem = _golem(w, 1, Vector3(20, 5, 20))
	other.kills = 911
	other._credit_kill()   # full-grown first
	other.kills = 10250
	check(not other.overdrive_active() and is_equal_approx(other.height_m(), Balance.GOLEM_MAX_HEIGHT),
		"the other tribe's golem (no fox mage) stays at 80 m")
	_free_world(w)


## Trampelschaden ueber 200 m: jeder weitere Meter zaehlt halb (Nutzervorgabe 2026-12-15); bis 200 m wie bisher.
func test_trample_damage_grows_slower_beyond_200_metres() -> void:
	check(Golem.trample_damage_for_height(80.0) == 30, "80 m: 30 as before")
	check(Golem.trample_damage_for_height(200.0) == 75, "200 m: 75 as before")
	check(Golem.trample_damage_for_height(400.0) == 113, "400 m: 75 + 200 m at half (113, before 150)")
	check(Golem.trample_damage_for_height(1000.0) == 225, "1 km: 225 (before 375)")


## Der Zusatzzoom der Kamera (Nutzervorgabe 2026-12-15) nur, solange eine Golemin im Overdrive lebt und
## groesser als 80 m ist — gleich welchen Stammes.
## Tempodeckel (Nutzervorgabe 2026-12-21): Takt, Ausholen, Haltungswechsel, Hinsetzen, Krebsgang und Drehen
## werden bis 120 m (GOLEM_TEMPO_MAX_HEIGHT) langsamer und bleiben darueber stehen; vorher endete das im
## Overdrive schon bei 80 m. Unter 80 m aendert sich nichts.
func test_timings_stop_slowing_at_120_metres() -> void:
	var w: Dictionary = _make_world()
	w.t0.shaman_kind = ShamanKind.FOX_MAGE
	var g: Golem = _golem(w, 0, Vector3(50, 5, 50))
	g.kills = 911
	g._credit_kill()
	check_near(g.strike_cooldown(), 3.0, "80 m: one attack every 3 s as before")
	g.kills = Golem.kills_for_overdrive_steps(6) - 1
	g._credit_kill()
	check(g.height_m() > 120.0, "6 overdrive steps: %.0f m" % g.height_m())
	check_near(g.tempo_height(), Balance.GOLEM_TEMPO_MAX_HEIGHT, "her timings are taken at 120 m")
	var at120: float = 1.8 + 1.2 * (120.0 - Balance.GOLEM_HEIGHT) / (Balance.GOLEM_MAX_HEIGHT - Balance.GOLEM_HEIGHT)
	check_near(g.strike_cooldown(), at120, "the rhythm runs on linearly to 3,64 s", 0.001)
	check_near(g.sit_switch_time(), Balance.GOLEM_SIT_TIME * 2.0, "sitting down: 6 s (root of 120 / 30)", 0.001)
	check_near(g.turn_rate(), Golem.standing_turn_rate(120.0), "turning as at 120 m", 0.0001)
	check_near(g.stance_switch_time(), Balance.GOLEM_STANCE_SWITCH_MAX, "the stance switch at its 2-s cap")
	g.kills = Golem.kills_for_overdrive_steps(12) - 1
	g._credit_kill()
	check(g.height_m() > 190.0, "12 steps: %.0f m" % g.height_m())
	check_near(g.strike_cooldown(), at120, "and no slower beyond", 0.001)
	check_near(g.sit_switch_time(), Balance.GOLEM_SIT_TIME * 2.0, "the sit neither", 0.001)
	_free_world(w)


func test_overdrive_zoom_only_with_a_golem_beyond_80_metres() -> void:
	var w: Dictionary = _make_world()
	w.t1.shaman_kind = ShamanKind.FOX_MAGE
	var g: Golem = _golem(w, 1, Vector3(50, 5, 50))
	g.kills = Golem.kills_for_overdrive_steps(1) - 1
	g._credit_kill()   # full-grown on the way
	g.kills -= 1
	check(is_equal_approx(g.height_m(), Balance.GOLEM_MAX_HEIGHT), "2249 kills: 80 m")
	check(not Golem.overdrive_giant_in(w.um.units), "at 80 m: no extra zoom")
	g.kills += 1
	check(g.height_m() > Balance.GOLEM_MAX_HEIGHT, "the first overdrive step: beyond 80 m")
	check(Golem.overdrive_giant_in(w.um.units), "beyond 80 m: the extra zoom")
	w.t1.shaman_kind = ShamanKind.WEREWOLF
	check(not Golem.overdrive_giant_in(w.um.units), "no fox mage: no overdrive, no extra zoom")
	w.t1.shaman_kind = ShamanKind.FOX_MAGE
	g.take_damage(999999)
	check(g.state == Unit.State.DEAD and not Golem.overdrive_giant_in(w.um.units), "dead: no extra zoom")
	_free_world(w)


## Nur die normale Golemin: Daemon und Genesis kennen keinen Overdrive.
func test_overdrive_is_the_normal_golems_alone() -> void:
	var w: Dictionary = _make_world()
	w.t0.shaman_kind = ShamanKind.FOX_MAGE
	var demon: DemonGolem = _spawn(w, load("res://scenes/units/demon_golem.tscn"), 0, Vector3(50, 5, 50)) as DemonGolem
	demon.kills = 10250
	check(not demon.overdrive_capable() and demon.overdrive_steps() == 0, "the demon golem has no overdrive")
	_free_world(w)


## Ab 150 m trifft ihr Handschlag auch eigene Einheiten — die zaehlen nicht als Kill; darunter nicht.
func test_overdrive_friendly_fire_from_150_metres() -> void:
	var w: Dictionary = _make_world()
	w.t0.shaman_kind = ShamanKind.FOX_MAGE
	var g: Golem = _golem(w, 0, Vector3(60, 5, 60))
	g.kills = 911
	g._credit_kill()   # full-grown first (level 7, every growth step)
	g.kills = Golem.kills_for_overdrive_steps(8)
	var forward: Vector3 = g._heading_frame()[0]
	var spot: Vector3 = g.position + forward * (Golem.SLAM_FORWARD * g.limb_factor())
	var own: Unit = _spawn(w, BRAVE_SCENE, 0, spot)
	var hp: int = own.health
	g._land_attack(Golem.ATTACK_SLAM)
	check(own.health == hp, "148 m: her own brave stays unharmed")
	g.kills = Golem.kills_for_overdrive_steps(9)
	var kills: int = g.kills
	check(g._victims(Golem.ATTACK_SLAM, true).has(own), "160 m: her own brave is in the area")
	check(not g._victims(Golem.ATTACK_SLAM).has(own), "but never among the enemies")
	g._land_attack(Golem.ATTACK_SLAM)
	check(not is_instance_valid(own) or own.state == Unit.State.DEAD or own.health < hp, "her own brave is hit")
	check(g.kills == kills, "her own victims are no kills")
	_free_world(w)


func test_overdrive_trample_keeps_targets_when_own_buildings_are_destroyed() -> void:
	var w := _make_world()
	w.t0.shaman_kind = ShamanKind.FOX_MAGE
	var first: Building = w.bm.place(HUT_SCENE, w.t0, Vector2i(52, 58), 0, true)
	var middle: Building = w.bm.place(HUT_SCENE, w.t0, Vector2i(58, 58), 0, true)
	var last: Building = w.bm.place(HUT_SCENE, w.t0, Vector2i(64, 58), 0, true)
	first.health = 1
	middle.health = 1
	var g := _golem(w, 0, Vector3(60, 5, 60))
	_level_to(g, 7)
	g.kills = Golem.kills_for_overdrive_steps(9)
	var damage := Golem.building_damage_for(g.trample_damage())
	g._tick_pos = g.position - Vector3(0.4, 0, 0)
	g._tick_trample(TICK)
	check(not w.bm.buildings.has(first) and not w.bm.buildings.has(middle),
		"both fragile huts are destroyed in the same step")
	check(last.health == last.max_health - damage, "the last hut still takes one hit")
	g._tick_trample(TICK)
	check(last.health == last.max_health - damage, "the surviving hut keeps its hit interval")
	_free_world(w)


## Der Weltbruch: ein Riss quer durch die Mitte der Scheibe sinkt auf den Meeresgrund; der Rand bleibt.
func test_world_break_rift_runs_through_the_middle() -> void:
	var td: TerrainData = _flat_terrain(8.0)
	var plan: Dictionary = WorldBreak.rift_plan(td)
	var indices: PackedInt32Array = plan.indices
	check(not indices.is_empty(), "the rift lowers ground")
	var mid: int = td.size / 2
	var centre_idx: int = mid * td.verts + mid
	var at: int = indices.find(centre_idx)
	check(at >= 0, "it runs through the middle")
	if at >= 0:
		check(absf(float(plan.targets[at]) - WorldBreak.RIFT_FLOOR) < 2.0, "down to the sea floor there")
	check(indices.find(0) < 0, "a corner far off is not touched")
	var rect: Rect2i = plan.rect
	check(rect.size.x > td.size / 2, "it crosses the whole disc")


## Bei 1 km explodiert sie vor dem Riss (Nutzervorgabe 2026-12-10): tot, niemandes Kill, niemand
## sonst nimmt Schaden.
func test_overdrive_explosion_harms_nobody() -> void:
	var w: Dictionary = _make_world()
	w.t0.shaman_kind = ShamanKind.FOX_MAGE
	var g: Golem = _golem(w, 0, Vector3(60, 5, 60))
	g.kills = Golem.kills_for_overdrive_steps(Golem.max_overdrive_steps())
	var enemy: Unit = _spawn(w, BRAVE_SCENE, 1, g.position + Vector3(2, 0, 0))
	var own: Unit = _spawn(w, BRAVE_SCENE, 0, g.position + Vector3(-2, 0, 0))
	var hp_enemy: int = enemy.health
	var hp_own: int = own.health
	var kills: int = g.kills
	g.explode_overdrive()
	check(g.state == Unit.State.DEAD, "she is dead")
	check(g.last_harm_tribe == -1, "nobody's kill")
	check(g.death_sfx_key() == &"siege_death_burst", "the burst is her death sound")
	check(enemy.health == hp_enemy and own.health == hp_own, "nobody else is harmed")
	check(g.kills == kills, "no kills from the blast")
	g.explode_overdrive()   # a second call is harmless
	check(g.state == Unit.State.DEAD, "still dead")
	_free_world(w)


# --- Luftschiff ohne Vorrang (Nutzervorgabe 2026-12-10) ------------------------------------

## Ein Luftschiff zaehlt in der Abwaegung als 7 Einheiten (sechs an Bord und das Schiff): stehen mehr Leute in
## ihren Bodenangriffen, schlaegt sie die, bei weniger das Schiff. Ein befohlenes Schiff geht immer vor.
func test_airship_counts_as_seven_units_against_the_crowd() -> void:
	var w: Dictionary = _make_world()
	var ship: Airship = _crewed_airship(w, 1, Vector3(50, 5, 50))
	var g: Golem = _golem(w, 0, Vector3(ship.position.x, 5, ship.position.z + 3.0))
	_level_to(g, Balance.GOLEM_FINAL_BONUS_LEVEL)
	g._stretch_queued = false
	g.health = 100000
	g.max_health = 100000
	g.facing = Vector3(0, 0, 1)
	g._heading = Vector3(0, 0, 1)   # her back to the ship
	var spot: Vector3 = g.position + Vector3(0, 0, 1) * (Golem.SLAM_FORWARD * g.limb_factor())
	var crowd: Array[Unit] = []
	for i in range(10):
		var b: Unit = _spawn(w, BRAVE_SCENE, 1, spot + Vector3(0.3 * float(i % 4) - 0.45, 0, 0.3 * float(i / 4) - 0.3))
		b.health = 100000
		b.max_health = 100000
		crowd.append(b)
	check(g._airship_in_reach() == ship, "the ship is in reach")
	check(g.best_ground_count() >= 7.0, "her ground attacks would strike %.1f (>= 7)" % g.best_ground_count())
	check(not g.airship_beats_ground(ship), "so the ship has no priority")
	g._begin_attack(crowd[0])
	var ticks: int = 0
	while g._pending_attack == &"" and ticks < 120:
		_tick_world(w)
		ticks += 1
	check(g._pending_attack != &"" and g._pending_attack != Golem.ATTACK_SWAT,
		"she strikes the crowd, not the ship (%s after %d ticks)" % [g._pending_attack, ticks])
	# Only three left: the ship is worth more.
	for i in range(3, crowd.size()):
		crowd[i].health = 0
		crowd[i]._die()
	check(g.best_ground_count() < 7.0 and g.airship_beats_ground(ship),
		"three at her feet (%.1f): the ship goes first" % g.best_ground_count())
	# Ordered against the ship, it wins whatever stands around.
	for i in range(8):
		var b: Unit = _spawn(w, BRAVE_SCENE, 1, spot + Vector3(0.25 * float(i % 4) - 0.4, 0, 0.3 * float(i / 4)))
		b.health = 100000
	check(not g.airship_beats_ground(ship), "eleven at her feet: the ship waits")
	g._ordered_ship = ship
	check(g.airship_beats_ground(ship), "unless she was ordered against it")
	g._ordered_ship = null
	_free_world(w)


## Sie laeuft keinem Luftschiff nach, wenn in ihrem Aggroradius 7 oder mehr Gegner stehen.
func test_no_airship_chase_with_seven_foes_around() -> void:
	var w: Dictionary = _make_world()
	var ship: Airship = _crewed_airship(w, 1, Vector3(50, 5, 50))
	var start: Vector3 = Vector3(ship.position.x + 18.0, 5, ship.position.z)
	var g: Golem = _golem(w, 0, start)
	_level_to(g, Balance.GOLEM_FINAL_BONUS_LEVEL)
	g._stretch_queued = false
	var foes: Array[Unit] = []
	for i in range(7):
		var b: Unit = _spawn(w, BRAVE_SCENE, 1, start + Vector3(-3.0 + float(i), 0, -10.0))
		foes.append(b)
	check(g.ground_foes_in_aggro() >= 7.0, "seven foes in her aggro radius (%.1f)" % g.ground_foes_in_aggro())
	g._chase_timer = 0.0
	g._tick_air_chase(TICK)
	check(g._chase_ship == null and g.state != Unit.State.MOVE, "she does not go after the ship")
	for b in foes:
		b.health = 0
		b._die()
	check(g.ground_foes_in_aggro() == 0.0, "the foes are dead")
	g._chase_timer = 0.0
	g._tick_air_chase(TICK)
	check(g._chase_ship == ship and g.state == Unit.State.MOVE, "now she walks after it")
	_free_world(w)


## Stufenheilung (Nutzervorgabe 2026-12-11): jeder Stufenaufstieg (Stufen 1-7 und die Wachstumsstufen
## danach) heilt GOLEM_STAGE_HEAL (100) sofort, auf die 15 des Kills obendrauf. Steht bewusst am
## Dateiende: weiter oben verschob er den Zufallsstrom und kippte den Dreh-Test der Sitzenden
## (test_sitting_she_turns_for_a_much_better_attack haengt am RNG-Stand).
func test_a_stage_up_heals_a_hundred_at_once() -> void:
	var w: Dictionary = _make_world()
	var g: Golem = _golem(w, 0, Vector3(50, 5, 50))
	var to_level1: int = Golem.kills_for_level(1)
	for i in range(to_level1 - 1):
		g._credit_kill()
	g.health = 300
	g._credit_kill()
	check(g.level == 1, "level 1 after %d kills" % to_level1)
	check(Balance.GOLEM_STAGE_HEAL == 100 and g.health == 300 + Balance.GOLEM_HP_PER_KILL + 100,
		"the level-up kill heals 15 + 100 (%d)" % g.health)
	g.health = 300
	g._credit_kill()
	check(g.health == 300 + Balance.GOLEM_HP_PER_KILL, "an ordinary kill only 15 (%d)" % g.health)
	# The first growth step beyond level 7.
	var to_step1: int = Golem.kills_for_level(Balance.GOLEM_MAX_LEVEL) + Golem.kills_for_growth_step(1)
	while g.kills < to_step1 - 1:
		g._credit_kill()
	check(g.growth_steps == 0, "no growth step yet")
	g.health = 300
	g._credit_kill()
	check(g.growth_steps == 1 and g.health == 300 + Balance.GOLEM_HP_PER_KILL + 100,
		"the growth step heals 15 + 100 as well (%d)" % g.health)
	_free_world(w)


## Nutzervorgabe 2026-12-12: Durchmarschieren und Trampeln gehoeren zusammen und gelten fuer alle
## Golemins ab der ersten Stufe (Balance.GOLEM_TRAMPLE_STAGE).
func test_walking_through_units_goes_with_trampling_from_level_one() -> void:
	var w: Dictionary = _make_world()
	var g: Golem = _golem(w, 0, Vector3(50, 5, 50))
	check(Balance.GOLEM_TRAMPLE_STAGE == 1, "the first level")
	check(not g.tramples() and not g.ignores_unit_collision(), "level 0: neither")
	for lvl in range(1, Balance.GOLEM_MAX_LEVEL + 1):
		_level_to(g, lvl)
		check(g.tramples() and g.ignores_unit_collision(), "level %d: both" % lvl)
	_free_world(w)


## Nutzervorgabe 2026-12-25: Fusseinheiten messen den Aggro-Radius zum Rand des Zielkreises der Golemin,
## nicht zur Mitte (ein Krieger bemerkte eine 80-m-Golemin erst 1,4 m vor dem Rand).
func test_foot_units_notice_a_golem_by_her_rim() -> void:
	var w: Dictionary = _make_world()
	var at: Vector3 = Vector3(40, 5, 64)
	var big: Golem = _big_dummy(w, 0, at, 79.0)
	var fire: PackedScene = load("res://scenes/units/firewarrior.tscn")
	for scene in [WARRIOR_SCENE, fire, PREACHER_SCENE, BRAVE_SCENE]:
		var u: Unit = _spawn(w, scene, 1, Vector3(110, 5, 64))
		var radius: float = u.idle_aggro if scene == BRAVE_SCENE else u.aggro_radius()
		for step in [[-0.5, true], [0.5, false]]:
			u.position = at + Vector3(big.target_radius() + radius + float(step[0]), 0.0, 0.0)
			u._sync_soa_pos()
			w.um.tick(0.0)
			check((u._scan_for_enemy(radius) == big) == bool(step[1]),
				"%s %.1f m from her rim (aggro %.0f): %s" % [u.unit_kind(), radius + float(step[0]), radius,
				"notices her" if step[1] else "does not"])
		u.position = Vector3(110, 5, 64)
		u._sync_soa_pos()
	# A foot soldier nearer than her rim still wins.
	var warrior: Unit = _spawn(w, WARRIOR_SCENE, 1, at + Vector3(big.target_radius() + 5.0, 0.0, 0.0))
	var near: Unit = _spawn(w, BRAVE_SCENE, 0, warrior.position + Vector3(2.0, 0.0, 0.0))
	w.um.tick(0.0)
	check(warrior._scan_for_enemy(warrior.aggro_radius()) == near, "the nearer foe goes first")
	_free_world(w)


## An idle warrior walks up to her of his own accord and strikes at her rim.
func test_an_idle_warrior_attacks_a_giant_in_aggro_of_her_rim() -> void:
	var w: Dictionary = _make_world()
	var at: Vector3 = Vector3(40, 5, 64)
	var big: Golem = _big_dummy(w, 0, at, 79.0)
	var u: Unit = _spawn(w, WARRIOR_SCENE, 1, at + Vector3(big.target_radius() + 7.0, 0.0, 0.0))
	u.max_health = 100000
	u.health = 100000
	var hp: int = big.health
	var struck: bool = false
	for i in range(100):
		_pin(big, at)
		_tick_world(w)
		if big.health < hp:
			struck = true
			break
	check(u.attack_target == big and struck, "he goes for her and strikes (target %s)" % u.attack_target)
	_free_world(w)


func test_level_guard_mask_matches_all_corners_and_invalidates_on_terrain_change() -> void:
	var box := Rect2i(10, 10, 15, 15)
	var guards: Array[Rect2i] = [Rect2i(7, 8, 3, 5), Rect2i(18, 19, 3, 2), Rect2i(20, 20, 9, 8)]
	var mask := Golem._guard_mask(box, guards)
	var identical := true
	for z in range(box.size.y):
		for x in range(box.size.x):
			var old := Golem._vertex_blocked(guards, box.position.x + x, box.position.y + z)
			identical = identical and old == (mask[z * box.size.x + x] != 0)
	check(identical, "mask matches inclusive corners, overlaps and clipped guards")
	var w := _make_world()
	var g := _golem(w, 0, Vector3(64, 5, 64))
	check(not g._level_snapshot(16.0), "first inspection")
	check(g._level_snapshot(16.0), "unchanged ground")
	w.td.set_vertex_height(64, 64, 4.0)
	check(not g._level_snapshot(16.0), "changed ground under a stationary golem")
	_free_world(w)


func test_large_kick_building_filter_keeps_the_original_lane_samples() -> void:
	var g := _golem_of_height(140.0)
	g.position = Vector3(64, 5, 64)
	var b := Building.new()
	b.footprint = Vector2i(3, 7)
	var ext := g._kick_extent()
	var same := true
	for angle in [0.0, 0.63, 1.8, 3.14]:
		var fwd := Vector3.FORWARD.rotated(Vector3.UP, angle)
		var leg := Vector3(-fwd.z, 0, fwd.x) * (g.kick_side * g.kick_leg_offset())
		for x in range(10, 115, 7):
			for z in range(10, 115, 7):
				b.cell = Vector2i(x, z)
				var along := -ext.y + 0.5
				var hit := false
				while along < ext.x:
					var sample := g.position + fwd * along + leg
					if b.footprint_distance_to(Vector2(sample.x, sample.z)) <= Golem.KICK_HALF_WIDTH * g.reach_factor():
						hit = true
						break
					along += 1.0
				same = same and hit == g._building_in_area(b, Golem.ATTACK_KICK, fwd)
	check(same, "long kicks match the unfiltered sample scan")
	b.free()
	g.free()
