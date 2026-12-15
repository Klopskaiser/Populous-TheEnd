extends TestBase

## Phase 10i, part 2: a FIGHTING enemy shaman breaks the sermon. Original
## Populous rule, and the answer to the preacher dominance the balance lab
## measured — 20 preachers convert 20 equally-trained warriors without a single
## loss. She has to be IN a fight; merely standing next to the preacher changes
## nothing, so the dominance stands wherever she is not.
##
## The world setup is shared with the conversion-targeting tests further down.

const BRAVE_SCENE: PackedScene = preload("res://scenes/units/brave.tscn")
const WARRIOR_SCENE: PackedScene = preload("res://scenes/units/warrior.tscn")
const PREACHER_SCENE: PackedScene = preload("res://scenes/units/preacher.tscn")
const SHAMAN_SCENE: PackedScene = preload("res://scenes/units/shaman.tscn")


func _flat_terrain(h: float = 5.0) -> TerrainData:
	var td: TerrainData = TerrainData.new()
	for i in range(td.heights.size()):
		td.heights[i] = h
	return td


func _make_world() -> Dictionary:
	var td: TerrainData = _flat_terrain()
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
	return {"td": td, "nav": nav, "um": um, "bm": bm, "tm": tm, "wpm": wpm,
		"t0": t0, "t1": t1}


func _free_world(w: Dictionary) -> void:
	w.tm.free()
	w.wpm.free()
	w.bm.free()
	w.um.free()


## Tribe 1's shaman at `at`, registered on the tribe (that pointer is what the
## disturbance check walks).
func _enemy_shaman(w: Dictionary, at: Vector3) -> Unit:
	var sh: Unit = w.um.spawn_unit(SHAMAN_SCENE, 1, at)
	w.t1.shaman = sh
	return sh


## Puts the shaman into a real fight: she is striking a victim of her own.
func _make_her_fight(w: Dictionary, sh: Unit) -> void:
	var prey: Unit = w.um.spawn_unit(BRAVE_SCENE, 0, sh.position + Vector3(0.6, 0, 0))
	prey.max_health = 100000
	prey.health = 100000
	sh.order_attack(prey)
	sh._begin_attack(prey)


func test_fighting_enemy_shaman_breaks_a_running_conversion() -> void:
	var w: Dictionary = _make_world()
	var preacher: Unit = w.um.spawn_unit(PREACHER_SCENE, 0, Vector3(50, 5, 50))
	var victim: Unit = w.um.spawn_unit(BRAVE_SCENE, 1, Vector3(51, 5, 50))
	check(victim.begin_conversion(preacher, 9.0), "the conversion started")
	preacher._set_state(Unit.State.CAST)
	victim.tick(0.1)
	check(victim.state == Unit.State.SIT, "and runs while nobody disturbs it")
	check(victim.conversion_progress > 0.0, "progress is accumulating")

	var sh: Unit = _enemy_shaman(w, Vector3(52, 5, 50))
	_make_her_fight(w, sh)
	victim.tick(0.1)
	check(victim.state != Unit.State.SIT, "the fighting shaman breaks the trance")
	check(victim.conversion_progress == 0.0, "and the progress is lost")
	_free_world(w)


## THE case from the spec: she attacks preacher A, and preacher B cannot carry on
## either — the disturbance hits every preacher in her radius.
func test_disturbance_hits_every_preacher_in_range() -> void:
	var w: Dictionary = _make_world()
	var sh: Unit = _enemy_shaman(w, Vector3(50, 5, 50))
	var preacher_a: Unit = w.um.spawn_unit(PREACHER_SCENE, 0, Vector3(51, 5, 50))
	var preacher_b: Unit = w.um.spawn_unit(PREACHER_SCENE, 0, Vector3(53, 5, 50))
	var victim_a: Unit = w.um.spawn_unit(BRAVE_SCENE, 1, Vector3(51.5, 5, 50))
	var victim_b: Unit = w.um.spawn_unit(BRAVE_SCENE, 1, Vector3(53.5, 5, 50))
	check(victim_a.begin_conversion(preacher_a, 9.0), "A is converting")
	check(victim_b.begin_conversion(preacher_b, 9.0), "B is converting")
	preacher_a._set_state(Unit.State.CAST)
	preacher_b._set_state(Unit.State.CAST)

	# She attacks preacher A only.
	sh.order_attack(preacher_a)
	sh._begin_attack(preacher_a)
	victim_a.tick(0.1)
	victim_b.tick(0.1)
	check(victim_a.state != Unit.State.SIT, "the attacked preacher's sermon breaks")
	check(victim_b.state != Unit.State.SIT,
		"and the OTHER preacher in her radius cannot carry on either")
	_free_world(w)


func test_conversion_cannot_start_inside_the_disturb_range() -> void:
	var w: Dictionary = _make_world()
	var sh: Unit = _enemy_shaman(w, Vector3(50, 5, 50))
	_make_her_fight(w, sh)
	var preacher: Unit = w.um.spawn_unit(PREACHER_SCENE, 0, Vector3(52, 5, 50))
	var victim: Unit = w.um.spawn_unit(BRAVE_SCENE, 1, Vector3(52.5, 5, 50))
	check(not victim.begin_conversion(preacher, 9.0),
		"no new conversion starts while she fights nearby")
	check(victim.state != Unit.State.SIT, "the victim stays on its feet")
	_free_world(w)


func test_idle_enemy_shaman_does_not_disturb() -> void:
	var w: Dictionary = _make_world()
	var sh: Unit = _enemy_shaman(w, Vector3(50, 5, 50))
	check(sh.state != Unit.State.ATTACK, "she is not fighting")
	var preacher: Unit = w.um.spawn_unit(PREACHER_SCENE, 0, Vector3(51, 5, 50))
	var victim: Unit = w.um.spawn_unit(BRAVE_SCENE, 1, Vector3(51.5, 5, 50))
	check(victim.begin_conversion(preacher, 9.0),
		"a shaman merely STANDING there changes nothing")
	preacher._set_state(Unit.State.CAST)
	victim.tick(0.1)
	check(victim.state == Unit.State.SIT, "and the sermon runs on")
	check(victim.conversion_progress > 0.0, "progress accumulates")
	_free_world(w)


## She counts as fighting when somebody is meleeing HER, too — not just when she
## is the one striking.
func test_shaman_under_attack_also_disturbs() -> void:
	var w: Dictionary = _make_world()
	var sh: Unit = _enemy_shaman(w, Vector3(50, 5, 50))
	var attacker: Unit = w.um.spawn_unit(WARRIOR_SCENE, 0, Vector3(50.6, 5, 50))
	attacker._begin_attack(sh)
	check(not sh.melee_attackers.is_empty(), "somebody is meleeing her")
	var preacher: Unit = w.um.spawn_unit(PREACHER_SCENE, 0, Vector3(52, 5, 50))
	var victim: Unit = w.um.spawn_unit(BRAVE_SCENE, 1, Vector3(52.5, 5, 50))
	check(not victim.begin_conversion(preacher, 9.0),
		"a shaman being attacked disturbs just as much")
	_free_world(w)


func test_own_shaman_never_disturbs() -> void:
	var w: Dictionary = _make_world()
	# Tribe 0's own shaman, in a fight, right next to her own preacher.
	var sh: Unit = w.um.spawn_unit(SHAMAN_SCENE, 0, Vector3(50, 5, 50))
	w.t0.shaman = sh
	var prey: Unit = w.um.spawn_unit(BRAVE_SCENE, 1, Vector3(50.6, 5, 50))
	prey.max_health = 100000
	prey.health = 100000
	sh._begin_attack(prey)
	var preacher: Unit = w.um.spawn_unit(PREACHER_SCENE, 0, Vector3(51, 5, 50))
	var victim: Unit = w.um.spawn_unit(BRAVE_SCENE, 1, Vector3(51.5, 5, 50))
	check(victim.begin_conversion(preacher, 9.0),
		"your OWN fighting shaman does not break your sermon")
	_free_world(w)


func test_shaman_outside_the_range_does_not_disturb() -> void:
	var w: Dictionary = _make_world()
	var preacher: Unit = w.um.spawn_unit(PREACHER_SCENE, 0, Vector3(50, 5, 50))
	var victim: Unit = w.um.spawn_unit(BRAVE_SCENE, 1, Vector3(50.5, 5, 50))
	# Just beyond the radius, measured from the PREACHER.
	var sh: Unit = _enemy_shaman(w,
		Vector3(50.0 + Balance.PREACHER_SHAMAN_DISTURB_RANGE + 0.5, 5, 50))
	_make_her_fight(w, sh)
	check(victim.begin_conversion(preacher, 9.0),
		"a fight just outside the radius does not reach the sermon")
	preacher._set_state(Unit.State.CAST)
	victim.tick(0.1)
	check(victim.state == Unit.State.SIT, "the conversion keeps running")
	# One metre closer and it does reach.
	sh.position = Vector3(50.0 + Balance.PREACHER_SHAMAN_DISTURB_RANGE - 0.5, 5, 50)
	sh._sync_soa_pos()
	victim.tick(0.1)
	check(victim.state != Unit.State.SIT, "inside the radius it breaks")
	_free_world(w)


## Tower and deck preachers channel through the same two hooks on the VICTIM, so
## they are covered by construction — this pins it.
func test_tower_and_deck_preachers_are_disturbed_too() -> void:
	var w: Dictionary = _make_world()
	var preacher: Unit = w.um.spawn_unit(PREACHER_SCENE, 0, Vector3(50, 5, 50))
	var victim: Unit = w.um.spawn_unit(BRAVE_SCENE, 1, Vector3(51, 5, 50))
	check(victim.begin_conversion(preacher, 9.0), "the conversion started")
	# Stationed channeling (tower platform / airship deck).
	preacher._set_state(Unit.State.GARRISON)
	preacher.station_channeling = true
	victim.tick(0.1)
	check(victim.state == Unit.State.SIT, "a stationed preacher channels normally")
	var sh: Unit = _enemy_shaman(w, Vector3(52, 5, 50))
	_make_her_fight(w, sh)
	victim.tick(0.1)
	check(victim.state != Unit.State.SIT,
		"and is disturbed by the fighting shaman just the same")
	_free_world(w)


## The preacher must not keep standing in CAST over victims that stood up.
func test_disturbed_preacher_leaves_the_cast_state() -> void:
	var w: Dictionary = _make_world()
	var preacher: Preacher = w.um.spawn_unit(PREACHER_SCENE, 0, Vector3(50, 5, 50)) as Preacher
	var victim: Unit = w.um.spawn_unit(BRAVE_SCENE, 1, Vector3(51, 5, 50))
	check(victim.begin_conversion(preacher, 9.0), "the conversion started")
	preacher._set_state(Unit.State.CAST)
	var sh: Unit = _enemy_shaman(w, Vector3(52, 5, 50))
	_make_her_fight(w, sh)
	preacher._refresh_conversion()
	check(preacher.state != Unit.State.CAST,
		"a disturbed preacher stops channelling instead of standing there")
	_free_world(w)

# ============================================================================
# Aus test_conversion_targeting.gd (2026-12-13 zusammengelegt).
# Phase 7i: units being converted (State.SIT) are no legitimate target for foot
# units (they seek someone else) — EXCEPT the catapult, which may still bombard
# them. Multiple preachers spread out: each prefers a target no peer preacher
# has claimed.
# ============================================================================

const SIEGE_SCENE: PackedScene = preload("res://scenes/units/siege_engine.tscn")


func test_foot_unit_ignores_converting_target() -> void:
	var w: Dictionary = _make_world()
	var warrior: Unit = w.um.spawn_unit(WARRIOR_SCENE, 0, Vector3(50, 5, 50))
	var victim: Unit = w.um.spawn_unit(BRAVE_SCENE, 1, Vector3(52, 5, 50))
	var preacher: Unit = w.um.spawn_unit(PREACHER_SCENE, 0, Vector3(53, 5, 50))
	check(victim.begin_conversion(preacher, 9.0), "victim is now being converted (SIT)")
	check(warrior._scan_for_enemy(20.0) == null,
		"a warrior ignores an enemy that is being converted")
	_free_world(w)


func test_catapult_may_target_converting_unit() -> void:
	var w: Dictionary = _make_world()
	var siege: Unit = w.um.spawn_unit(SIEGE_SCENE, 0, Vector3(50, 5, 50))
	var victim: Unit = w.um.spawn_unit(BRAVE_SCENE, 1, Vector3(55, 5, 50))
	var preacher: Unit = w.um.spawn_unit(PREACHER_SCENE, 0, Vector3(56, 5, 50))
	check(victim.begin_conversion(preacher, 9.0), "victim is being converted (SIT)")
	check(siege._nearest_enemy_unit(30.0) == victim,
		"the catapult still targets the converting unit")
	_free_world(w)


func test_preachers_spread_to_different_targets() -> void:
	var w: Dictionary = _make_world()
	var pa: Preacher = w.um.spawn_unit(PREACHER_SCENE, 0, Vector3(50, 5, 50)) as Preacher
	var pb: Preacher = w.um.spawn_unit(PREACHER_SCENE, 0, Vector3(51, 5, 50)) as Preacher
	var e1: Unit = w.um.spawn_unit(BRAVE_SCENE, 1, Vector3(53, 5, 50))
	var e2: Unit = w.um.spawn_unit(BRAVE_SCENE, 1, Vector3(53, 5, 52))
	# Preacher A has already claimed e1 as its focus (the setter stamps the
	# reverse claim on the target — the O(1) path _claimed_by_peer reads).
	pa._set_convert_target(e1)
	check(pb._claimed_by_peer(e1), "e1 is seen as claimed by peer preacher A")
	check(not pb._claimed_by_peer(e2), "e2 is unclaimed")
	# So B picks the OTHER enemy instead of piling onto e1.
	check(pb._pick_convert_focus() == e2, "preacher B fans out to the unclaimed target")
	_free_world(w)


func test_second_preacher_does_not_pin_on_peers_victim() -> void:
	# User report: several preachers channel on the SAME victim, which is
	# pointless — one converting preacher is enough. Fix: a preacher whose only
	# in-range convertible already sits under a PEER must walk to a free target
	# instead of standing pinned next to it (the old any_in_range bug).
	var w: Dictionary = _make_world()
	var pa: Preacher = w.um.spawn_unit(PREACHER_SCENE, 0, Vector3(50, 5, 50)) as Preacher
	var pb: Preacher = w.um.spawn_unit(PREACHER_SCENE, 0, Vector3(51, 5, 50)) as Preacher
	# Shared victim within CONVERT_RANGE (5 m) of BOTH preachers.
	var shared: Unit = w.um.spawn_unit(BRAVE_SCENE, 1, Vector3(52, 5, 50))
	# A free convertible 7 m from B: inside AGGRO_RADIUS (8 m), outside convert range.
	var free_target: Unit = w.um.spawn_unit(BRAVE_SCENE, 1, Vector3(51, 5, 57))
	# A channels first and pacifies the shared victim (it sits under A).
	pa._refresh_conversion()
	check(shared.state == Unit.State.SIT, "shared victim sits down under a preacher")
	check(shared.converting_preacher == pa, "shared victim is converted by preacher A")
	# B refreshes: its only in-range convertible sits under A, so B fans out to
	# the free target instead of double-teaming A's victim.
	pb._refresh_conversion()
	check(pb._convert_target == free_target,
		"preacher B walks to the free target instead of pinning on A's victim")
	check(shared.converting_preacher == pa,
		"the shared victim stays bound to A only (no second converter)")
	_free_world(w)


func test_second_preacher_goes_idle_without_free_target() -> void:
	# Same clash but with NO free target elsewhere: the second preacher must not
	# stand channeling over A's victim either — it goes idle (an idle preacher
	# never re-grabs a SIT unit, so this does not oscillate).
	var w: Dictionary = _make_world()
	var pa: Preacher = w.um.spawn_unit(PREACHER_SCENE, 0, Vector3(50, 5, 50)) as Preacher
	var pb: Preacher = w.um.spawn_unit(PREACHER_SCENE, 0, Vector3(51, 5, 50)) as Preacher
	var shared: Unit = w.um.spawn_unit(BRAVE_SCENE, 1, Vector3(52, 5, 50))
	pa._set_state(Unit.State.CAST)
	pb._set_state(Unit.State.CAST)
	pa._refresh_conversion()
	check(shared.converting_preacher == pa, "victim converts under preacher A")
	pb._refresh_conversion()
	check(pb.state == Unit.State.IDLE,
		"the second preacher goes idle instead of channeling over A's victim")
	check(shared.converting_preacher == pa, "victim stays bound to A only")
	_free_world(w)


func test_ordered_preacher_walks_to_convert_far_enemy() -> void:
	# Right-click on a convertible enemy beyond scan range: the preacher must
	# march over and preach, not stand still (user report). The sticky order flag
	# keeps the auto-rescan from dropping the far target.
	var w: Dictionary = _make_world()
	var pa: Preacher = w.um.spawn_unit(PREACHER_SCENE, 0, Vector3(50, 5, 50)) as Preacher
	var enemy: Unit = w.um.spawn_unit(BRAVE_SCENE, 1, Vector3(64, 5, 50))  # 14 m: beyond AGGRO (8)
	pa.order_attack(enemy)
	check(pa.state == Unit.State.CAST, "preacher enters CAST on the order")
	check(pa._convert_target == enemy, "the ordered enemy is the convert target")
	pa.tick(1.0 / 30.0)
	check(pa.state == Unit.State.CAST and pa._convert_target == enemy,
		"the far ordered target is NOT dropped after the first tick")
	var sat: bool = false
	for _i in range(900):
		pa.tick(1.0 / 30.0)
		if enemy.state == Unit.State.SIT:
			sat = true
			break
	check(sat, "the preacher reaches the far enemy and pacifies it")
	check(enemy.converting_preacher == pa, "the ordered enemy is converted by this preacher")
	_free_world(w)


## Attack-move (2026-09-06): a preacher on the march converts what it meets and
## then CARRIES ON to its destination like every other unit. Until then every
## CAST exit was a bare IDLE and the preacher stood at the first sermon for good.
func test_attack_move_preacher_resumes_after_conversion() -> void:
	var w: Dictionary = _make_world()
	var pa: Preacher = w.um.spawn_unit(PREACHER_SCENE, 0, Vector3(50, 5, 50)) as Preacher
	var victim: Unit = w.um.spawn_unit(BRAVE_SCENE, 1, Vector3(54, 5, 50))
	var dest: Vector3 = Vector3(70, 5, 50)
	pa.order_move(dest, false, true)
	check(pa.state == Unit.State.MOVE and pa.move_aggressive, "attack-move issued")
	var ticks: int = 0
	while pa.state != Unit.State.CAST and ticks < 600:
		for u in w.um.units.duplicate():
			if is_instance_valid(u):
				u.tick(0.1)
		w.um.tick(0.1)
		ticks += 1
	check(pa.state == Unit.State.CAST, "the marching preacher stops to preach (%d ticks)" % ticks)
	check(pa.waypoint_queue.size() == 1 and pa.waypoint_queue[0] == dest,
		"the destination survives the sermon")
	# The victim joins the preacher's tribe (conversion done): nothing left to convert.
	victim.convert_to_tribe(w.t0)
	pa._refresh_conversion()
	check(pa.state == Unit.State.MOVE, "with nobody left to convert the preacher marches on")
	check(pa.move_aggressive and pa.waypoint_queue.size() == 1
		and pa.waypoint_queue[0] == dest, "toward the original attack-move destination")
	_free_world(w)


## Without a pending route the very same exit still ends in IDLE (no ghost march).
func test_preacher_without_route_goes_idle_after_conversion() -> void:
	var w: Dictionary = _make_world()
	var pa: Preacher = w.um.spawn_unit(PREACHER_SCENE, 0, Vector3(50, 5, 50)) as Preacher
	pa._set_state(Unit.State.CAST)
	pa._refresh_conversion()
	check(pa.state == Unit.State.IDLE, "no route, nobody to convert -> idle")
	_free_world(w)


func test_ordered_preacher_melees_priest() -> void:
	# Ordering a preacher onto a conversion-immune target (enemy priest/shaman)
	# is a melee duel, not a conversion.
	var w: Dictionary = _make_world()
	var pa: Preacher = w.um.spawn_unit(PREACHER_SCENE, 0, Vector3(50, 5, 50)) as Preacher
	var foe: Preacher = w.um.spawn_unit(PREACHER_SCENE, 1, Vector3(56, 5, 50)) as Preacher
	check(foe.is_conversion_immune(), "an enemy preacher is conversion-immune")
	pa.order_attack(foe)
	check(pa.attack_target == foe, "the preacher melees the enemy priest")
	check(pa.state == Unit.State.ATTACK, "priest duel uses the ATTACK state, not CAST")
	_free_world(w)
