extends TestBase

## Movement gifts of the shamans (user spec 2026-12-12): the harpy takes no fall
## damage; the lamia swims instead of drowning, floats at the water surface (drawn
## lower), takes the straight line across the water and can be sent onto it.

const TICK: float = 0.1

const SHAMAN_SCENE: PackedScene = preload("res://scenes/units/shaman.tscn")
const BRAVE_SCENE: PackedScene = preload("res://scenes/units/brave.tscn")

## The lake strip: water between these x (cells), land on both sides.
const LAKE_FROM: int = 44
const LAKE_TO: int = 84


func _make_world(kind: StringName, lake: bool = false) -> Dictionary:
	var td: TerrainData = TerrainData.new()
	for z in range(td.verts):
		for x in range(td.verts):
			td.set_vertex_height(x, z, _lake_height(x) if lake else 5.0)
	var nav: NavGrid = NavGrid.new(td)
	var tribe: Tribe = Tribe.new(0)
	tribe.shaman_kind = kind
	var enemy: Tribe = Tribe.new(1)
	var um: UnitManager = UnitManager.new()
	um.setup(td, nav, [tribe, enemy] as Array[Tribe])
	var tc: TribeCommands = TribeCommands.new()
	tc.setup(nav, null, um, null)
	return {"td": td, "nav": nav, "tribe": tribe, "unit_manager": um, "commands": tc}


## Lake floor 0.5 m between LAKE_FROM and LAKE_TO, a beach rising 1.2 m per metre
## (a walkable slope) up to the 5 m land on both sides.
func _lake_height(x: int) -> float:
	var d: int = maxi(LAKE_FROM - x, x - LAKE_TO)
	return 0.5 if d <= 0 else minf(5.0, 0.5 + 1.2 * float(d))


func _free_world(w: Dictionary) -> void:
	w.commands.free()
	w.unit_manager.free()


func _shaman(w: Dictionary, at: Vector2) -> Shaman:
	return w.unit_manager.spawn_unit(SHAMAN_SCENE, 0, Vector3(at.x, 0.0, at.y)) as Shaman


func _land_throw(u: Unit, damage: int) -> void:
	u.throw_airborne(Vector3(0.0, 8.0, 0.0), damage, true)
	for i in range(80):
		if u.state != Unit.State.THROWN:
			break
		u.tick(TICK)


# --- Harpy ------------------------------------------------------------------------

func test_harpy_takes_no_fall_damage() -> void:
	for kind in [ShamanKind.HARPY, ShamanKind.WEREWOLF, ShamanKind.LAMIA]:
		var w: Dictionary = _make_world(kind)
		var s: Shaman = _shaman(w, Vector2(64, 64))
		var hp: int = s.health
		_land_throw(s, 50)
		check(s.state != Unit.State.THROWN, "%s: landed" % kind)
		if kind == ShamanKind.HARPY:
			check(s.health == hp, "the harpy lands unhurt (%d of %d)" % [s.health, hp])
		else:
			check(s.health == hp - 50, "%s takes the fall damage (%d of %d)" % [kind, s.health, hp])
		_free_world(w)


func test_other_units_of_the_harpy_tribe_still_take_fall_damage() -> void:
	var w: Dictionary = _make_world(ShamanKind.HARPY)
	var b: Unit = w.unit_manager.spawn_unit(BRAVE_SCENE, 0, Vector3(64, 0, 64))
	var hp: int = b.health
	_land_throw(b, 10)
	check(b.health == hp - 10 or b.state == Unit.State.DEAD,
		"a brave of her tribe is hurt by the fall (%d of %d)" % [b.health, hp])
	_free_world(w)


# --- Lamia ------------------------------------------------------------------------

func test_only_the_lamia_swims() -> void:
	for kind in [ShamanKind.LAMIA, ShamanKind.HARPY, ShamanKind.CLASSIC]:
		var w: Dictionary = _make_world(kind)
		var s: Shaman = _shaman(w, Vector2(64, 64))
		check(s.swims() == (kind == ShamanKind.LAMIA), "%s swims: %s" % [kind, s.swims()])
		_free_world(w)
	var w2: Dictionary = _make_world(ShamanKind.LAMIA)
	var b: Unit = w2.unit_manager.spawn_unit(BRAVE_SCENE, 0, Vector3(64, 0, 64))
	check(not b.swims(), "her braves do not swim")
	_free_world(w2)


func test_lamia_swims_instead_of_drowning() -> void:
	var w: Dictionary = _make_world(ShamanKind.LAMIA, true)
	var s: Shaman = _shaman(w, Vector2(42, 64))
	s.position = Vector3(64.0, s.position.y, 64.0)
	s.drown()
	check(s.state != Unit.State.DEAD, "the lamia does not die in the water")
	check(not s._drowning, "no drowning flag")
	check_near(s.position.y, TerrainData.SEA_LEVEL, "she floats at the surface", 0.001)
	check(s._swim_drop > 0.4 and s._swim_drop < 0.6,
		"her sprite is drawn about half a metre lower (%.2f m)" % s._swim_drop)
	check(s.water_splash_active(), "the water rings around her")
	# Thrown into the lake: she lands, comes up and swims.
	_land_throw(s, 30)
	check(s.state == Unit.State.IDLE, "after a throw into the lake she is idle again (%d)" % s.state)
	check_near(s.position.y, TerrainData.SEA_LEVEL, "back on the surface", 0.001)
	# A dead lamia still sinks like anyone.
	s.health = 0
	s._die()
	check(s.state == Unit.State.DEAD, "she can still die")
	_free_world(w)


func test_lamia_swims_straight_across_the_lake() -> void:
	var w: Dictionary = _make_world(ShamanKind.LAMIA, true)
	var s: Shaman = _shaman(w, Vector2(34, 64))
	var target: Vector3 = Vector3(94.0, 0.0, 64.0)
	check(not w.nav.same_island(s.position, target), "the far shore is another island")
	s.order_move(target)
	check(s.state == Unit.State.MOVE, "she sets off")
	check(s._path.size() == 1, "the route is the straight line (%d waypoints)" % s._path.size())
	var swam: bool = false
	var max_dz: float = 0.0
	for i in range(400):
		if s.state != Unit.State.MOVE:
			break
		w.unit_manager.tick_units(TICK)
		max_dz = maxf(max_dz, absf(s.position.z - 64.0))
		if s.position.x > 50.0 and s.position.x < 78.0:
			swam = swam or (is_equal_approx(s.position.y, TerrainData.SEA_LEVEL)
				and s._swim_drop > 0.0)
	check(swam, "in the middle of the lake she swims at the surface")
	check(max_dz < 0.01, "she kept to the straight line (%.3f m off)" % max_dz)
	check(Vector2(s.position.x - target.x, s.position.z - target.z).length() < 0.5,
		"she reached the far shore (%s)" % [s.position])
	check(s._swim_drop == 0.0 and is_equal_approx(s.position.y, 5.0), "on land she stands normally")
	_free_world(w)


func test_a_brave_still_cannot_go_there() -> void:
	var w: Dictionary = _make_world(ShamanKind.LAMIA, true)
	var b: Unit = w.unit_manager.spawn_unit(BRAVE_SCENE, 0, Vector3(34, 0, 64))
	var sent: int = w.commands.order_move([b] as Array[Unit], Vector3(64, 0, 64))
	check(sent == 0, "a click on open water sends no brave")
	_free_world(w)


func test_lamia_can_be_sent_onto_the_water() -> void:
	var w: Dictionary = _make_world(ShamanKind.LAMIA, true)
	var s: Shaman = _shaman(w, Vector2(34, 64))
	var b: Unit = w.unit_manager.spawn_unit(BRAVE_SCENE, 0, Vector3(34, 0, 66))
	var target: Vector3 = Vector3(64.0, 0.5, 70.0)
	var sent: int = w.commands.order_move([s, b] as Array[Unit], target)
	check(sent == 1, "only the lamia goes (%d sent)" % sent)
	for i in range(300):
		if s.state != Unit.State.MOVE:
			break
		w.unit_manager.tick_units(TICK)
	check(Vector2(s.position.x - target.x, s.position.z - target.z).length() < 0.5,
		"she swims to the clicked point (%s)" % [s.position])
	check_near(s.position.y, TerrainData.SEA_LEVEL, "and floats there", 0.001)
	_free_world(w)


func test_lamia_swims_around_a_cliff() -> void:
	var w: Dictionary = _make_world(ShamanKind.LAMIA, true)
	# A steep pillar in the lake right on the straight line.
	for z in range(60, 70):
		for x in range(60, 66):
			w.td.set_vertex_height(x, z, 12.0 if (x > 60 and x < 65 and z > 60 and z < 69) else 0.5)
	w.nav.update_region(Rect2i(0, 0, w.td.size, w.td.size))
	var s: Shaman = _shaman(w, Vector2(34, 64))
	var target: Vector3 = Vector3(94.0, 0.0, 64.0)
	s.order_move(target)
	check(s._path.size() > 1, "the blocked line falls back to the swim grid (%d)" % s._path.size())
	for i in range(500):
		if s.state != Unit.State.MOVE:
			break
		w.unit_manager.tick_units(TICK)
	check(Vector2(s.position.x - target.x, s.position.z - target.z).length() < 0.5,
		"she reached the far shore around the pillar (%s)" % [s.position])
	_free_world(w)


func test_swimming_lamia_is_restored_on_the_surface() -> void:
	var w: Dictionary = _make_world(ShamanKind.LAMIA, true)
	var s: Shaman = _shaman(w, Vector2(34, 64))
	s.position = Vector3(64.0, 0.0, 64.0)
	s._snap_to_ground()
	var d: Dictionary = GameSnapshot._capture_unit(s, {}, {})
	s.take_damage(99999)
	var ctx: SnapshotContext = SnapshotContext.new()
	ctx.terrain_data = w.td
	ctx.nav_grid = w.nav
	ctx.unit_manager = w.unit_manager
	ctx.tribes = [w.tribe] as Array[Tribe]
	var back: Unit = GameSnapshot._restore_unit(d, ctx)
	check(back != null and back.swims(), "she comes back as a swimmer")
	if back != null:
		check_near(back.position.y, TerrainData.SEA_LEVEL, "on the water surface", 0.001)
		check(back._swim_drop > 0.0, "drawn lower")
	_free_world(w)


# --- Harpy cliff flight -------------------------------------------------------------

const WARRIOR_SCENE: PackedScene = preload("res://scenes/units/warrior.tscn")
## The plateau: 12 m high between these x (vertices), 5 m land around it, sheer cliffs.
const PLATEAU_FROM: int = 70
const PLATEAU_TO: int = 100


func _plateau_world(kind: StringName, lake: bool = false) -> Dictionary:
	var w: Dictionary = _make_world(kind)
	for z in range(w.td.verts):
		for x in range(w.td.verts):
			var h: float = 12.0 if x >= PLATEAU_FROM and x <= PLATEAU_TO else 5.0
			if lake and x >= 60 and x < 66:
				h = 0.5
			w.td.set_vertex_height(x, z, h)
	w.nav.update_region(Rect2i(0, 0, w.td.size, w.td.size))
	return w


func _fly_until_landed(w: Dictionary, s: Unit, max_ticks: int = 400) -> Dictionary:
	var seen: Dictionary = {"max_y": -INF, "under_ground": false, "fly_anim": false}
	for i in range(max_ticks):
		if not s.in_flight() and s.state != Unit.State.MOVE and s.state != Unit.State.THROWN \
				and s.state != Unit.State.ROLL:
			break
		w.unit_manager.tick_units(TICK)
		seen.max_y = maxf(seen.max_y, s.position.y)
		if s.position.y < w.td.get_height(s.position.x, s.position.z) - 0.001:
			seen.under_ground = true
		if s.in_flight() and s.anim_base_name == &"fly":
			seen.fly_anim = true
	return seen


## Ticks until she takes off (true) or the order ends without a flight (false).
func _tick_until_flight(w: Dictionary, s: Unit, max_ticks: int = 400) -> bool:
	for i in range(max_ticks):
		if s.in_flight():
			return true
		if s.state != Unit.State.MOVE:
			return false
		w.unit_manager.tick_units(TICK)
	return s.in_flight()


## Ticks through one flight; returns where she took off and landed and how long it took.
func _one_flight(w: Dictionary, s: Unit) -> Dictionary:
	var r: Dictionary = {"took_off": _tick_until_flight(w, s), "from": s.position,
		"to": Vector3.INF, "secs": 0.0, "fly_anim": false, "under_ground": false}
	var ticks: int = 0
	while s.in_flight() and ticks < 400:
		w.unit_manager.tick_units(TICK)
		ticks += 1
		if s.anim_base_name == &"fly":
			r.fly_anim = true
		if s.position.y < w.td.get_height(s.position.x, s.position.z) - 0.001:
			r.under_ground = true
	r.to = s.position
	r.secs = float(ticks) * TICK
	return r


func _walk_to_end(w: Dictionary, s: Unit, max_ticks: int = 400) -> void:
	for i in range(max_ticks):
		if s.state != Unit.State.MOVE:
			return
		w.unit_manager.tick_units(TICK)


func test_harpy_flies_onto_a_plateau() -> void:
	var w: Dictionary = _plateau_world(ShamanKind.HARPY)
	var s: Shaman = _shaman(w, Vector2(50, 64))
	var target: Vector3 = Vector3(85.0, 0.0, 64.0)
	check(not w.nav.same_island(s.position, target), "no way up on foot")
	s.order_move(target)
	check(not s.in_flight() and s.state == Unit.State.MOVE, "she walks to the cliff first")
	var up: Dictionary = _one_flight(w, s)
	check(up.took_off, "she takes off")
	check(up.from.x > PLATEAU_FROM - 2.0 and up.from.x < PLATEAU_FROM,
		"only at the foot of the cliff (%s)" % [up.from])
	check(is_equal_approx(up.from.y, 5.0), "from the ground below (%.2f)" % up.from.y)
	check(up.fly_anim, "she plays the fly animation")
	check(not up.under_ground, "the flight never cuts the ground")
	check(up.to.x >= PLATEAU_FROM and up.to.x < PLATEAU_FROM + 1.5,
		"and lands right on the edge (%s)" % [up.to])
	check(is_equal_approx(up.to.y, 12.0), "on top of the plateau (%.2f)" % up.to.y)
	check(not s.is_airborne() and s.state == Unit.State.MOVE, "and walks on, on the ground")
	check(s.anim_base_name != &"fly", "no longer flying (%s)" % s.anim_base_name)
	_walk_to_end(w, s)
	check(Vector2(s.position.x - target.x, s.position.z - target.z).length() < 0.5,
		"she reached the goal (%s)" % [s.position])
	# And back down the way she came.
	s.order_move(Vector3(50.0, 0.0, 64.0))
	check(not s.in_flight(), "on the way down she walks to the edge first")
	var down: Dictionary = _one_flight(w, s)
	check(down.took_off and down.from.x <= PLATEAU_FROM + 1.0 and down.from.x > PLATEAU_FROM - 1.0,
		"takes off at the edge (%s)" % [down.from])
	check(down.to.x < PLATEAU_FROM and down.to.x > PLATEAU_FROM - 2.0
		and is_equal_approx(down.to.y, 5.0), "lands at the foot (%s)" % [down.to])
	_walk_to_end(w, s)
	check(is_equal_approx(s.position.y, 5.0) and absf(s.position.x - 50.0) < 0.5,
		"back down below (%s)" % [s.position])
	_free_world(w)


func test_harpy_crosses_the_plateau_in_two_short_flights() -> void:
	var w: Dictionary = _plateau_world(ShamanKind.HARPY)
	var s: Shaman = _shaman(w, Vector2(60, 64))
	s.order_move(Vector3(110.0, 0.0, 64.0))   # up, across 30 m of plateau, down
	var up: Dictionary = _one_flight(w, s)
	check(up.took_off and up.to.x < PLATEAU_FROM + 1.5, "first flight: up the near cliff")
	var down: Dictionary = _one_flight(w, s)
	check(down.took_off and down.from.x > PLATEAU_TO - 1.0,
		"the plateau on foot, the second flight starts at the far edge (%s)" % [down.from])
	check(down.to.x < PLATEAU_TO + 2.0 and is_equal_approx(down.to.y, 5.0),
		"and lands at its foot (%s)" % [down.to])
	_walk_to_end(w, s)
	check(absf(s.position.x - 110.0) < 0.5, "at the goal (%s)" % [s.position])
	_free_world(w)


func test_harpy_attack_on_the_plateau_flies_only_the_cliff() -> void:
	var w: Dictionary = _plateau_world(ShamanKind.HARPY)
	var s: Shaman = _shaman(w, Vector2(60, 64))
	var foe: Unit = w.unit_manager.spawn_unit(WARRIOR_SCENE, 1, Vector3(80, 0, 64))
	s._begin_attack(foe)
	var took_off_x: float = INF
	var closest: float = INF
	for i in range(300):
		w.unit_manager.tick_units(TICK)
		if s.in_flight() and took_off_x == INF:
			took_off_x = s.position.x
		if is_instance_valid(foe) and foe.health > 0:
			closest = minf(closest, Vector2(s.position.x - foe.position.x,
				s.position.z - foe.position.z).length())
		else:
			closest = 0.0
			break
	check(took_off_x > PLATEAU_FROM - 2.0 and took_off_x < PLATEAU_FROM,
		"the attack approach takes off only at the cliff (%.2f)" % took_off_x)
	check(closest < 2.0, "and she reaches the foe up there (%.2f)" % closest)
	_free_world(w)


func test_harpy_flight_takes_her_walking_time() -> void:
	var w: Dictionary = _plateau_world(ShamanKind.HARPY)
	var s: Shaman = _shaman(w, Vector2(50, 64))
	s.order_move(Vector3(85.0, 0.0, 64.0))
	var up: Dictionary = _one_flight(w, s)
	# Walking speed along the flight path: the 7 m cliff takes as long as 7 m of road.
	var path_len: float = up.from.distance_to(up.to)
	var expect: float = path_len / Balance.SHAMAN_SPEED
	check(path_len > 7.0 and absf(up.secs - expect) < 0.5,
		"%.1f m flown in %.1f s at her walking speed (expected %.1f s)" % [path_len, up.secs, expect])
	_free_world(w)


func test_only_the_harpy_flies() -> void:
	var w: Dictionary = _plateau_world(ShamanKind.WEREWOLF)
	var s: Shaman = _shaman(w, Vector2(50, 64))
	s.order_move(Vector3(85.0, 0.0, 64.0))
	check(not s.in_flight() and not s.flies_over_cliffs(), "the werewolf does not fly")
	_free_world(w)


func test_harpy_walks_where_there_is_no_cliff() -> void:
	var w: Dictionary = _make_world(ShamanKind.HARPY)
	var s: Shaman = _shaman(w, Vector2(40, 64))
	s.order_move(Vector3(80.0, 0.0, 64.0))
	check(not s.in_flight(), "flat ground: she walks")
	_free_world(w)


func test_harpy_does_not_fly_over_water() -> void:
	var w: Dictionary = _plateau_world(ShamanKind.HARPY, true)
	var s: Shaman = _shaman(w, Vector2(50, 64))
	s.order_move(Vector3(85.0, 0.0, 64.0))
	check(not s.in_flight(), "a lake on the line: no flight")
	_free_world(w)


func test_melee_cannot_reach_her_in_flight() -> void:
	var w: Dictionary = _plateau_world(ShamanKind.HARPY)
	var s: Shaman = _shaman(w, Vector2(66, 64))
	s.order_move(Vector3(85.0, 0.0, 64.0))
	check(_tick_until_flight(w, s), "she takes off at the cliff")
	var warrior: Unit = w.unit_manager.spawn_unit(WARRIOR_SCENE, 1, Vector3(68, 0, 64))
	warrior._begin_attack(s)
	check(warrior.attack_target != s, "a warrior cannot start a melee on the flying harpy")
	# One already fighting her lets go when she takes off.
	var s2: Shaman = _shaman(w, Vector2(68.6, 70))
	var w2: Unit = w.unit_manager.spawn_unit(WARRIOR_SCENE, 1, Vector3(68.0, 0, 70))
	w2._begin_attack(s2)
	check(w2.attack_target == s2, "the warrior attacks her on the ground")
	s2.order_move(Vector3(85.0, 0.0, 70.0))
	check(_tick_until_flight(w, s2, 20), "she takes off right at the cliff")
	var hp: int = s2.health
	for i in range(10):
		w.unit_manager.tick_units(TICK)
	check(w2.attack_target != s2, "and lets go once she flies")
	check(s2.health == hp, "no melee hit lands in flight (%d of %d)" % [s2.health, hp])
	_free_world(w)


func test_stopped_in_flight_she_falls_unhurt() -> void:
	var w: Dictionary = _plateau_world(ShamanKind.HARPY)
	var s: Shaman = _shaman(w, Vector2(50, 64))
	s.order_move(Vector3(85.0, 0.0, 64.0))
	_tick_until_flight(w, s)
	for i in range(8):   # half way up the cliff
		w.unit_manager.tick_units(TICK)
	check(s.in_flight() and s.position.y > 6.0, "mid-flight above the cliff (%s)" % [s.position])
	var hp: int = s.health
	s.set_path(PackedVector3Array())
	check(not s.in_flight(), "the stop ends the flight")
	w.unit_manager.tick_units(TICK)
	check(s.state == Unit.State.THROWN, "and she falls from where she was (%d)" % s.state)
	_fly_until_landed(w, s)
	# No fall damage; the short tumble after it costs its usual roll damage (Unit.ROLL_DPS).
	check(s.state != Unit.State.DEAD and s.health >= hp - 5,
		"she fell without fall damage (%d of %d)" % [s.health, hp])
	check(is_equal_approx(s.position.y, w.td.get_height(s.position.x, s.position.z)),
		"on the ground again")
	_free_world(w)


func test_killed_in_flight_she_falls_and_dies() -> void:
	var w: Dictionary = _plateau_world(ShamanKind.HARPY)
	var s: Shaman = _shaman(w, Vector2(50, 64))
	s.order_move(Vector3(85.0, 0.0, 64.0))
	_tick_until_flight(w, s)
	for i in range(8):
		w.unit_manager.tick_units(TICK)
	s.take_damage(99999)
	check(s.state == Unit.State.THROWN and not s.in_flight(), "struck dead in flight she falls")
	for i in range(200):
		if s.state == Unit.State.DEAD:
			break
		w.unit_manager.tick_units(TICK)
	check(s.state == Unit.State.DEAD, "and dies where she lands")
	_free_world(w)


func test_saved_in_flight_she_comes_back_on_the_ground() -> void:
	var w: Dictionary = _plateau_world(ShamanKind.HARPY)
	var s: Shaman = _shaman(w, Vector2(50, 64))
	s.order_move(Vector3(85.0, 0.0, 64.0))
	_tick_until_flight(w, s)
	for i in range(8):
		w.unit_manager.tick_units(TICK)
	check(s.in_flight(), "saved in mid-air")
	var d: Dictionary = GameSnapshot._capture_unit(s, {}, {})
	s.take_damage(99999)
	var ctx: SnapshotContext = SnapshotContext.new()
	ctx.terrain_data = w.td
	ctx.nav_grid = w.nav
	ctx.unit_manager = w.unit_manager
	ctx.tribes = [w.tribe] as Array[Tribe]
	var back: Unit = GameSnapshot._restore_unit(d, ctx)
	check(back != null and back.flies_over_cliffs(), "she comes back as a flyer")
	if back != null:
		check(w.nav.is_cell_walkable(w.nav.world_to_cell(back.position)),
			"on walkable ground, not on the cliff face (%s)" % [back.position])
		check(is_equal_approx(back.position.y, w.td.get_height(back.position.x, back.position.z)),
			"standing on it")
	_free_world(w)


# --- Fairy queen (user spec 2026-12-21): harpy + lamia, no sinking, no fly animation -----------

func test_fairy_queen_flies_and_swims() -> void:
	var w: Dictionary = _make_world(ShamanKind.FAIRY_QUEEN)
	var s: Shaman = _shaman(w, Vector2(64, 64))
	check(s.swims() and s.flies_over_cliffs(), "she swims and flies over cliffs")
	var hp: int = s.health
	_land_throw(s, 50)
	check(s.health == hp, "she lands unhurt (%d of %d)" % [s.health, hp])
	_free_world(w)


func test_fairy_queen_hovers_on_the_water_without_sinking() -> void:
	var w: Dictionary = _make_world(ShamanKind.FAIRY_QUEEN, true)
	var s: Shaman = _shaman(w, Vector2(42, 64))
	s.position = Vector3(64.0, s.position.y, 64.0)
	s.drown()
	check(s.state != Unit.State.DEAD, "she does not drown")
	check_near(s.position.y, TerrainData.SEA_LEVEL, "she stays at the surface", 0.001)
	check(is_zero_approx(s._swim_drop), "drawn without sinking (%.2f m)" % s._swim_drop)
	check(not s.water_splash_active(), "no water rings around her")
	_free_world(w)


func test_fairy_queen_flies_onto_a_plateau_without_the_fly_animation() -> void:
	var w: Dictionary = _plateau_world(ShamanKind.FAIRY_QUEEN)
	var s: Shaman = _shaman(w, Vector2(50, 64))
	var target: Vector3 = Vector3(85.0, 0.0, 64.0)
	s.order_move(target)
	var up: Dictionary = _one_flight(w, s)
	check(up.took_off, "she takes off at the cliff")
	check(not up.fly_anim, "without a fly animation")
	check(is_equal_approx(up.to.y, 12.0), "and lands on top (%.2f)" % up.to.y)
	_walk_to_end(w, s)
	check(Vector2(s.position.x - target.x, s.position.z - target.z).length() < 0.5,
		"she reached the goal (%s)" % [s.position])
	_free_world(w)


## A lake and a cliff on one line: the harpy would not fly (water aborts her flight), the fairy
## crosses the water and flies up the cliff.
func test_fairy_queen_crosses_water_and_cliff_on_one_line() -> void:
	var w: Dictionary = _plateau_world(ShamanKind.FAIRY_QUEEN, true)
	var s: Shaman = _shaman(w, Vector2(50, 64))
	var target: Vector3 = Vector3(85.0, 0.0, 64.0)
	s.order_move(target)
	check(s.state == Unit.State.MOVE, "she sets off")
	var flew: bool = false
	var swam: bool = false
	for i in range(600):
		if s.state != Unit.State.MOVE and not s.in_flight():
			break
		w.unit_manager.tick_units(TICK)
		flew = flew or s.in_flight()
		swam = swam or (s.position.x > 60.5 and s.position.x < 65.5 and not s.in_flight())
	check(swam, "she crossed the lake on the surface")
	check(flew, "and flew up the cliff")
	check(Vector2(s.position.x - target.x, s.position.z - target.z).length() < 0.5
		and is_equal_approx(s.position.y, 12.0), "she reached the goal on top (%s)" % [s.position])
	_free_world(w)
