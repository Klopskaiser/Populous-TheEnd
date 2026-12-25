extends TestBase

## The parts of campaign mission I.6 (2026-12-24), each on a small flat world of its own: the
## shaman kept off the map (no order, no spell, the clock at her picture), the hostile shaman
## led by a script (MissionShaman) and the deer that shows the way (MissionGuide).

const SHAMAN_SCENE: PackedScene = preload("res://scenes/units/shaman.tscn")
const BRAVE_SCENE: PackedScene = preload("res://scenes/units/brave.tscn")
const WARRIOR_SCENE: PackedScene = preload("res://scenes/units/warrior.tscn")
const HUT_SCENE: PackedScene = preload("res://scenes/buildings/hut.tscn")

const TICK: float = 0.05


func _world() -> Dictionary:
	var td: TerrainData = TerrainData.new()
	for i in range(td.heights.size()):
		td.heights[i] = 5.0
	var nav: NavGrid = NavGrid.new(td)
	var tribes: Array[Tribe] = [Tribe.new(0), Tribe.new(1)]
	tribes[0].shaman_kind = ShamanKind.WEREWOLF
	tribes[1].shaman_kind = ShamanKind.HARPY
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
	var ctx: SpellContext = SpellContext.new()
	ctx.terrain_data = td
	ctx.nav_grid = nav
	ctx.unit_manager = um
	ctx.building_manager = bm
	ctx.tree_manager = tm
	tc.spell_context = ctx
	var am: AnimalManager = AnimalManager.new()
	am.setup(td, nav, um, bm, tm, 4242)
	var d: MissionDirector = MissionDirector.new()
	d.setup(MissionScript.new(), td, nav, tribes, um, bm, tc, null, tm)
	return {"td": td, "nav": nav, "tribes": tribes, "tm": tm, "wpm": wpm, "um": um, "bm": bm,
		"tc": tc, "am": am, "d": d}


func _free_world(w: Dictionary) -> void:
	w.d.free()
	w.am.free()
	w.tc.free()
	w.bm.free()
	w.um.free()
	w.wpm.free()
	w.tm.free()


func _spawn(w: Dictionary, scene: PackedScene, tribe: int, x: int, z: int) -> Unit:
	return w.um.spawn_unit(scene, tribe, w.nav.cell_to_world(Vector2i(x, z)))


## Runs the world with `part` (MissionShaman, MissionGuide) until `done`; seconds it took.
func _run(w: Dictionary, part: RefCounted, seconds: float, done: Callable = Callable()) -> float:
	var t: float = 0.0
	while t < seconds and not (done.is_valid() and done.call()):
		w.um.tick_units(TICK)
		w.um.tick(TICK)
		w.am.tick(TICK)
		if part != null:
			part.tick(TICK)
		t += TICK
	return t


# --- The shaman away ----------------------------------------------------------------------

func test_a_shaman_sent_away_cannot_be_used() -> void:
	var w: Dictionary = _world()
	var player: Tribe = w.tribes[0]
	player.set_spells([FireballSpell.new()] as Array[Spell])
	player.spells[0].charges = 2
	var s: Shaman = _spawn(w, SHAMAN_SCENE, 0, 60, 60) as Shaman
	var target: Vector3 = w.nav.cell_to_world(Vector2i(66, 60))
	var selection: SelectionManager = SelectionManager.new()
	selection.setup(w.um, w.tc)
	var aim: SpellTargeting = SpellTargeting.new()
	aim.setup(w.tc, player, null)
	selection.select_units([s] as Array[Unit])
	aim.start_targeting(&"fireball")
	check(selection.selected.size() == 1 and aim.is_active() and player.shaman_at_hand(), "setup: she is picked and aims")

	w.d.send_shaman_away("Studiert die Steine", 200.0)
	check(not s.in_world and player.shaman_alive() and not player.shaman_at_hand(), "she lives, but off the map")
	check(selection.selected.is_empty(), "she drops out of the selection")
	selection.select_units([s] as Array[Unit])
	check(selection.selected.is_empty(), "and nothing picks her again")
	aim._process(0.1)
	check(not aim.is_active(), "the aiming ends")
	aim.start_targeting(&"fireball")
	check(not aim.is_active(), "and does not start again")
	check(not w.tc.cast_spell(player, &"fireball", target) and s.pending_spell == null, "no spell from off the map")
	_run(w, null, 2.0)
	check(player.spells[0].charges == 2 and is_instance_valid(s), "no charge is lost, she is no orphan")

	check(Sidebar.shaman_away_note(player) == "Studiert die Steine\n3:20", "the clock at her picture")
	w.d.set_shaman_left(59.2)
	check(Sidebar.shaman_away_note(player) == "Studiert die Steine\n1:00", "it counts down")
	w.d.set_shaman_left(-3.0)
	check(Sidebar.shaman_away_note(player) == "Studiert die Steine\n0:00", "and never below nought")

	w.d.call_shaman_back(target)
	check(s.in_world and player.shaman_at_hand() and player.shaman_away_text == "", "back on the map")
	check(MissionDirector.flat_distance(s.position, target) < 0.1, "where the mission wants her")
	selection.select_units([s] as Array[Unit])
	check(selection.selected.size() == 1, "she can be picked")
	check(w.tc.cast_spell(player, &"fireball", w.nav.cell_to_world(Vector2i(70, 60))), "and casts")
	selection.free()
	aim.free()
	_free_world(w)


# --- The shaman led by a script -------------------------------------------------------------

func _harpy(w: Dictionary, x: int, z: int) -> MissionShaman:
	var s: Shaman = _spawn(w, SHAMAN_SCENE, 1, x, z) as Shaman
	return MissionShaman.new(w.d, s, w.nav.cell_to_world(Vector2i(20, 60)))


func test_the_harpy_casts_to_her_rhythm() -> void:
	var w: Dictionary = _world()
	var h: MissionShaman = _harpy(w, 50, 60)
	var spots: Dictionary = {}
	for i in range(12):
		@warning_ignore("integer_division")
		var u: Unit = _spawn(w, BRAVE_SCENE, 0, 62 + i % 4, 58 + (i / 4) * 2)
		u.max_health = 100000
		u.health = 100000
		spots[u] = u.position
	_run(w, h, 5.0)
	check(h.casts.is_empty() and h.shaman().state == Unit.State.IDLE, "she waits for the mission's word")
	h.fight()
	var closest: float = INF
	for i in range(100):
		_run(w, h, 1.0)
		for u: Unit in spots:   # they hold out, and are put back where they stood
			closest = minf(closest, MissionDirector.flat_distance(spots[u], h.shaman().position))
			w.d.bring_back(u, spots[u])
	check(int(h.casts.get(&"fireball", 0)) in [7, 8, 9], "a fireball every 12 s (%d in 100 s)" % h.casts.get(&"fireball", 0))
	check(int(h.casts.get(&"swarm", 0)) in [3, 4], "a swarm every 30 s (%d)" % h.casts.get(&"swarm", 0))
	check(int(h.casts.get(&"lightning", 0)) == 2, "a bolt every 45 s (%d)" % h.casts.get(&"lightning", 0))
	check(w.tribes[1].spells.is_empty() and w.tribes[1].mana <= 0.0, "without spells or mana of her tribe")
	check(closest > 4.0, "she keeps her distance (%.1f m)" % closest)
	h.hold()
	var before: Dictionary = h.casts.duplicate()
	_run(w, h, 20.0)
	check(h.casts == before, "held back she casts no more")
	_free_world(w)


func test_the_harpy_backs_off_and_follows_her_people() -> void:
	var w: Dictionary = _world()
	var h: MissionShaman = _harpy(w, 60, 60)
	h.rhythm = {}
	h.fight()
	var foe: Unit = _spawn(w, BRAVE_SCENE, 0, 64, 60)
	_run(w, h, 4.0)
	var gap: float = MissionDirector.flat_distance(foe.position, h.shaman().position)
	check(gap >= Balance.MISSION_SHAMAN_KEEP_MIN and h.shaman().position.x < foe.position.x, "she backs off (%.1f m)" % gap)
	w.d.bring_back(foe, w.nav.cell_to_world(Vector2i(75, 60)))
	_run(w, h, 4.0)
	check(h.shaman().position.x < h.post.x + 1.0, "alone she does not go after him")
	var friend: Unit = _spawn(w, BRAVE_SCENE, 1, 72, 60)
	_run(w, h, 6.0)
	gap = MissionDirector.flat_distance(foe.position, h.shaman().position)
	check(gap < Balance.MISSION_SHAMAN_KEEP_MAX + 0.5 and gap > Balance.MISSION_SHAMAN_KEEP_MIN,
		"she follows her people, not all the way (%.1f m)" % gap)
	w.d.take_out(foe)
	w.d.take_out(friend)
	h.post = w.nav.cell_to_world(Vector2i(50, 70))
	_run(w, h, 15.0)
	check(MissionDirector.flat_distance(h.post, h.shaman().position) <= 3.0, "with nobody in sight she goes to her post")
	_free_world(w)


## One man after her does not drive her off the field: he gets hold of her, she hits back.
func test_the_harpy_is_not_driven_away() -> void:
	var w: Dictionary = _world()
	var h: MissionShaman = _harpy(w, 70, 60)
	h.rhythm = {}
	h.fight()
	var foe: Unit = _spawn(w, WARRIOR_SCENE, 0, 76, 60)
	foe.max_health = 100000
	foe.health = 100000
	h.shaman().max_health = 100000
	h.shaman().health = 100000
	var out: float = 0.0
	for i in range(30):
		_run(w, h, 1.0)
		out = maxf(out, MissionDirector.flat_distance(h.shaman().position, h.post))
	check(out > 8.0 and out < Balance.MISSION_SHAMAN_LEASH + 2.0, "she gives way, but not for ever (%.1f m)" % out)
	check(foe.health < foe.max_health, "and she fights back")
	_free_world(w)


## The bolt takes turns, the swarm needs a crowd, an empty village is shot at.
func test_whom_the_harpy_aims_at() -> void:
	var w: Dictionary = _world()
	var h: MissionShaman = _harpy(w, 50, 60)
	var s: Shaman = h.shaman()
	var strong: Unit = _spawn(w, WARRIOR_SCENE, 0, 58, 60)
	var weak: Unit = _spawn(w, BRAVE_SCENE, 0, 58, 68)
	w.um.tick(TICK)
	var foes: Array[Unit] = h._foes(s)
	check(foes.size() == 2, "she sees both")
	check(h._target(s, h._spells[&"lightning"], foes) == strong.position, "the bolt for the stronger one")
	check(h._target(s, h._spells[&"lightning"], foes) == weak.position, "the next one for somebody else")
	check(h._target(s, h._spells[&"swarm"], foes) == Vector3.INF, "no swarm for one man")
	for i in range(4):
		_spawn(w, BRAVE_SCENE, 0, 57 + i, 69)
	w.um.tick(TICK)
	foes = h._foes(s)
	check(h._target(s, h._spells[&"swarm"], foes).z > 66.0, "the swarm into the crowd")
	check(h._target(s, h._spells[&"fireball"], foes).z > 66.0, "the fireball too")
	for u in foes:
		w.d.take_out(u)
	w.um.tick(TICK)
	var hut: Building = w.d.place(HUT_SCENE, 0, Vector2i(56, 58))
	check(h._foes(s).is_empty() and h._target(s, h._spells[&"fireball"], []) == hut.center_world(), "an empty village: the hut")
	_free_world(w)


func test_the_beaten_harpy_flies_home() -> void:
	var w: Dictionary = _world()
	var h: MissionShaman = _harpy(w, 90, 60)
	var s: Shaman = h.shaman()
	w.d.place(HUT_SCENE, 0, Vector2i(54, 58))   # right on her way
	var foe: Unit = _spawn(w, WARRIOR_SCENE, 0, 94, 60)
	var calls: Array[String] = []
	h.beaten.connect(func() -> void: calls.append("beaten"))
	h.got_home.connect(func() -> void: calls.append("home"))
	h.fight()
	_run(w, h, 0.5)
	s.take_damage(999999, foe)
	check(s.state == Unit.State.SIT and s.at_mercy, "she goes down on her knees")
	_run(w, h, 1.0)
	check(calls == ["beaten"] and s.state == Unit.State.SIT, "and stays there a moment")
	_run(w, h, 3.0)
	check(s.in_flight() and h.mode == MissionShaman.Mode.FLEEING, "then she takes off")
	s.take_damage(999999, foe)
	check(s.health > 0 and not s.is_targetable(), "nobody brings her down on the way")
	var top: float = 0.0
	var t: float = 0.0
	while h.mode != MissionShaman.Mode.HOME and t < 60.0:
		_run(w, h, TICK)
		t += TICK
		top = maxf(top, s.position.y - 5.0)
	check(calls == ["beaten", "home"], "home after %.0f s" % t)
	check(top > 6.0 and top < 8.0, "well above the roofs (%.1f m)" % top)
	check(MissionDirector.flat_distance(s.position, h.home) < 2.6 and absf(s.position.y - 5.0) < 0.1, "she has landed at home")
	check(s.health == s.max_health and not s.at_mercy and s.is_targetable(), "whole again, and no longer untouchable")
	var there: Vector3 = s.position
	_run(w, h, 5.0)
	check(MissionDirector.flat_distance(there, s.position) < 0.1, "she stays until the mission sends her again")
	h.fight()
	s.take_damage(999999, foe)
	_run(w, h, 0.2)
	check(calls.size() == 3 and s.state != Unit.State.DEAD, "beaten a second time she still does not die")
	_free_world(w)


# --- The deer that shows the way ---------------------------------------------------------------

func test_the_deer_leads_and_waits() -> void:
	var w: Dictionary = _world()
	var s: Unit = _spawn(w, SHAMAN_SCENE, 0, 30, 60)
	w.d.place(HUT_SCENE, 1, Vector2i(60, 58))   # the way goes around it
	w.am.tick(TICK)
	var goal: Vector3 = w.nav.cell_to_world(Vector2i(95, 60))
	var g: MissionGuide = MissionGuide.create(w.d, Animal.Kind.DEER, goal, 12.0)
	var a: Animal = g.animal
	var there: Array[bool] = []
	g.arrived.connect(func() -> void: there.append(true))
	var start: Vector3 = a.position
	check(absf(MissionDirector.flat_distance(start, s.position) - 12.0) < 1.0, "it stands on the way, 12 m ahead")
	_run(w, g, 6.0)
	check(a.position == start and not a.is_moving(), "a wolf 12 m off does not scare it, it waits")
	check(a.facing.x < -0.9, "looking at her")
	s.order_move(w.nav.cell_to_world(Vector2i(37, 60)))
	_run(w, g, 6.0)
	var lead: float = MissionDirector.flat_distance(a.position, s.position)
	check(a.position.x > start.x + 5.0 and lead > Balance.MISSION_GUIDE_NEAR, "she comes near, it runs on (%.1f m)" % lead)
	check(lead < Balance.MISSION_GUIDE_LEAD + 1.0 and not a.is_moving(), "and waits again")
	check(g.ahead > g.behind and g.behind > 5.0, "the trail lies between them (%.0f to %.0f m)" % [g.behind, g.ahead])
	s.order_move(goal)
	var farthest: float = 0.0
	var t: float = 0.0
	while there.is_empty() and t < 60.0:
		_run(w, g, TICK)
		t += TICK
		farthest = maxf(farthest, MissionDirector.flat_distance(a.position, s.position))
	check(there.size() == 1 and MissionDirector.flat_distance(a.position, goal) < 1.0, "it brings her there (%.0f s)" % t)
	check(farthest < Balance.MISSION_GUIDE_LEAD + 1.5, "never out of sight (%.1f m)" % farthest)
	_run(w, g, 3.0)
	check(there.size() == 1, "said once")
	g.remove()
	check(w.am.animals.is_empty(), "and it is gone")
	_free_world(w)


func test_nothing_happens_to_the_guide() -> void:
	var w: Dictionary = _world()
	_spawn(w, SHAMAN_SCENE, 0, 30, 60)
	var g: MissionGuide = MissionGuide.create(w.d, Animal.Kind.DEER, w.nav.cell_to_world(Vector2i(80, 60)), 10.0)
	var a: Animal = g.animal
	var at: Vector3 = a.position
	var hunter: Unit = _spawn(w, WARRIOR_SCENE, 0, 36, 60)
	var brave: Unit = _spawn(w, BRAVE_SCENE, 0, 36, 62)
	check(not hunter.order_attack_animal(a) and not brave.order_attack_animal(a), "nobody hunts it")
	check(a.body == null and w.am.in_area(Rect2(0, 0, 200, 200), PackedVector2Array(), 0).is_empty(), "no click and no hunting area finds it")
	w.am.damage_in_radius(at, 5.0, 999)
	w.am.hurt(a, 999)
	w.am.ignite(a, at)
	w.am.scare_in_radius(at, 5.0)
	w.am.throw_animal(a, Vector3.UP * 8.0)
	w.am.start_roll(a, Vector3.RIGHT)
	check(not w.am.carry(a, self, 10), "no tornado takes it")
	_run(w, null, 2.0)
	check(a.health == a.max_health and a.state == Animal.State.GRAZE and a.position == at, "unhurt, unmoved")
	check(a.anim_name() == Animal.ANIM_WALK, "it stands with its head up")
	var wild: Animal = w.am.add_animal(Animal.Kind.DEER, w.nav.cell_to_world(Vector2i(45, 60)))
	_run(w, null, 1.0)
	check(wild.herd != a.herd and w.am.birth_mother(0) == null, "in no herd, no young")
	_free_world(w)
