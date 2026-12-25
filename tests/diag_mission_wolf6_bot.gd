extends RefCounted

## The bot of diag_mission_wolf6_play.gd, see there.

const GameStateScript: GDScript = preload("res://scripts/core/game_state.gd")
const TICK: float = 1.0 / 15.0
const MAX_TIME: float = 1500.0

var d: MissionDirector
var m: MissionWolf6
var tc: TribeCommands
var tribes: Array[Tribe]
var piles: WoodPileManager
var marks: Array[String] = []
var opt: Dictionary = {"seed": 1, "warriors": 30, "early": 0, "wall": 100, "trace": 0, "huts": 6}
var now: float = 0.0
var battle_from: float = -1.0
var battle_to: float = -1.0


func play(tree: SceneTree) -> void:
	for a in OS.get_cmdline_user_args():
		if opt.has(a.get_slice("=", 0)):
			opt[a.get_slice("=", 0)] = int(a.get_slice("=", 1))
	seed(opt["seed"])
	var td: TerrainData = MapGenerator.create_terrain(WorldKahleHoehe.MAP_ID, 1337)
	var nav: NavGrid = NavGrid.new(td)
	tribes = [Tribe.new(0), Tribe.new(1)]
	var tm: TreeManager = TreeManager.new(); tm.setup(td, nav)
	piles = WoodPileManager.new(); piles.setup(td)
	var um: UnitManager = UnitManager.new(); um.setup(td, nav, tribes, tm, piles)
	var bm: BuildingManager = BuildingManager.new(); bm.setup(td, nav, um, piles)
	um.building_manager = bm
	tc = TribeCommands.new(); tc.setup(nav, bm, um, tm)
	tree.root.add_child(tm); tree.root.add_child(piles); tree.root.add_child(um); tree.root.add_child(bm)
	var ctx: SpellContext = SpellContext.new()
	ctx.terrain_data = td; ctx.nav_grid = nav; ctx.unit_manager = um
	ctx.building_manager = bm; ctx.tree_manager = tm; ctx.wood_pile_manager = piles
	tc.spell_context = ctx
	bm.spell_context = ctx
	var am: AnimalManager = AnimalManager.new(); am.setup(td, nav, um, bm, tm, opt["seed"])
	tree.root.add_child(am)
	var gs: Node = GameStateScript.new()
	gs.tribes = tribes
	gs.start_win_tracking()
	m = MissionWolf6.new()
	m.brought = {"followers": 30, "warriors": opt["warriors"]}
	d = MissionDirector.new()
	d.setup(m, td, nav, tribes, um, bm, tc, gs, tm)
	d.build()
	d.start()
	d.skip_cutscene()
	var last: int = -1
	var next_log: float = 0.0
	var next_play: float = 0.0
	var clock: int = Time.get_ticks_msec()
	while now < MAX_TIME and not gs.match_over and d.result == 0 and Time.get_ticks_msec() - clock < opt["wall"] * 1000:
		if fmod(now, 1.0) < TICK:
			nav.refresh_islands()   # the labels age in real time, this runs faster
		um.tick_units(TICK)
		um.tick(TICK); bm.tick(TICK); tm.tick(TICK); am.tick(TICK)
		for tribe in tribes: tribe.tick(TICK)
		d.tick(TICK)
		if d.in_cutscene():
			d.skip_cutscene()
		d.advance(TICK)
		now += TICK
		if m.phase != last:
			last = m.phase
			if m.phase == MissionWolf6.Phase.BATTLE:
				battle_from = now
			if m.phase == MissionWolf6.Phase.DEER:
				battle_to = now
			_mark(MissionWolf6.Phase.keys()[last])
		if now >= next_log:
			next_log += 60.0 if m.phase < MissionWolf6.Phase.BATTLE else 10.0
			_mark("-")
		if now >= next_play:
			next_play = now + 1.0
			if opt["trace"] == 1 and m.phase == MissionWolf6.Phase.BATTLE:
				_trace()
			_play()
	_mark("Ende: %s" % ("SIEG" if d.result == 1 else ("Niederlage" if d.result == -1 else "Zeit um")))
	print("Mission I.6, %s" % opt)
	for line in marks:
		print("  " + line)
	print("  Verluste %d, Schlacht %.0f s, Zauber der Harpie %s (%.0f s Rechenzeit)" % [tribes[0].units_lost,
		(battle_to if battle_to >= 0.0 else now) - battle_from if battle_from >= 0.0 else 0.0, m.harpy.casts, float(Time.get_ticks_msec() - clock) / 1000.0])


func _trace() -> void:
	var s: Shaman = m.harpy.shaman()
	if s == null:
		return
	var near: float = INF
	for u in tribes[0].units:
		if MissionWolf6.is_prey(u):
			near = minf(near, MissionDirector.flat_distance(u.position, s.position))
	marks.append("           %5.1f  %s/%s bei %s, Platz %s, naechster Gegner %.0f m, Leben %d, wartet %s, Zauber %s" % [now - battle_from,
		MissionShaman.Mode.keys()[m.harpy.mode], Unit.State.keys()[s.state], s.position.round(), m.harpy.post.round(), near, s.health,
		m.harpy._left, m.harpy.casts])


func _mark(text: String) -> void:
	var wood: int = 0
	for pile in piles.piles:
		if is_instance_valid(pile):
			wood += pile.amount
	marks.append("%6.1f s  Uhr %3.0f  %-8s Huetten %d, Anhaenger %d, davon Krieger %d; Heer %d, Wellen %d (%d Mann, vorderster %.0f m vor der Siedlung), Kraft %.0f; Holz %d; Woelfin %s, Harpie %s" % [
		now, m.clock, text, _count(&"hut"), m.followers().size(), _of(&"warrior", []).size(), MissionDirector.living(m.army).size(),
		m.raids, MissionDirector.living(m.raiders).size(), _nearest_raider(), m.power, wood, "da" if d.shaman() != null and d.shaman().in_world else "weg",
		"weg" if m.harpy.shaman() == null else str(m.harpy.shaman().health)])


## How far the foremost raider still is from the settlement, -1 without any.
func _nearest_raider() -> float:
	var near: float = -1.0
	for u in MissionDirector.living(m.raiders):
		var gap: float = MissionDirector.flat_distance(u.position, d.cell_pos(m.sites["hollow"]))
		near = gap if near < 0.0 else minf(near, gap)
	return near


func _count(kind: StringName) -> int:
	var n: int = 0
	for b in tribes[0].buildings:
		if MissionDirector.stands(b) and String(b.asset_kind()).begins_with(String(kind)) and not b.under_construction:
			n += 1
	return n


func _of(kind: StringName, states: Array) -> Array[Unit]:
	var out: Array[Unit] = []
	for u in m.followers():
		if u.unit_kind() == kind and u.in_world and (states.is_empty() or u.state in states):
			out.append(u)
	return out


func _play() -> void:
	var wolf: Unit = d.shaman()
	var idle: Array[Unit] = _of(&"warrior", [Unit.State.IDLE])
	var foot: Vector3 = d.cell_pos(m.sites["trail_foot"])
	match m.phase:
		MissionWolf6.Phase.AMBUSH:
			_strike(idle, m.guards, wolf)
		MissionWolf6.Phase.RETREAT:
			var all: Array[Unit] = _of(&"brave", [Unit.State.IDLE])
			all.append_array(idle)
			if wolf.state == Unit.State.IDLE:
				all.append(wolf)
			if not all.is_empty():
				tc.order_move(all, d.cell_pos(m.sites["hollow"]))
		MissionWolf6.Phase.BUILD:
			if opt["early"] == 1:
				if not idle.is_empty():
					tc.order_move(idle, foot)
				return
			_build(_of(&"brave", [Unit.State.IDLE]))
			var post: Vector3 = d.cell_pos(m.sites["hollow"] + Vector2i(-8, -8))
			var far: Array[Unit] = idle.filter(func(u: Unit) -> bool: return MissionDirector.flat_distance(u.position, post) > 12.0)
			if not far.is_empty():
				tc.order_move(far, post)
		MissionWolf6.Phase.BATTLE:
			_strike(idle, m.army, wolf)
		MissionWolf6.Phase.DEER, MissionWolf6.Phase.TOTEM:
			if wolf != null and m.phase == MissionWolf6.Phase.DEER:
				tc.order_move([wolf] as Array[Unit], m.guide.animal.position)
			elif wolf != null and wolf.state == Unit.State.IDLE and d.shaman_distance(m._stand()) > 4.0:
				tc.order_move([wolf] as Array[Unit], m._stand())
			var near: Array[Unit] = []
			for u in MissionDirector.living(m.raiders):
				if MissionDirector.flat_distance(u.position, d.cell_pos(m.sites["hollow"])) < 60.0:
					near.append(u)
			_strike(idle, near, null)


func _strike(idle: Array[Unit], foes: Array[Unit], wolf: Unit) -> void:
	var from: Vector3 = idle[0].position if not idle.is_empty() else (wolf.position if wolf != null else Vector3.ZERO)
	var foe: Unit = null
	for u in MissionDirector.living(foes):
		if u.in_world and (foe == null or MissionDirector.flat_distance(u.position, from) < MissionDirector.flat_distance(foe.position, from)):
			foe = u
	if foe == null:
		return
	if wolf != null and wolf.in_world and wolf.state != Unit.State.CAST and tribes[0].get_spell(&"fireball").charges > 0 \
			and d.shaman_distance(foe.position) < 14.0:
		tc.cast_spell(tribes[0], &"fireball", foe.position, foe)
	if not idle.is_empty():
		tc.order_move(idle, foe.position, false, true)


## Two braves into each lodge, then a hut, the barracks and more huts as far as the wood goes.
func _build(idle: Array[Unit]) -> void:
	for lodge in m.foresters:
		if MissionDirector.stands(lodge) and lodge.crew_display_filled() < 2 and idle.size() >= 2:
			tc.order_forester(idle.slice(0, 2), lodge)
			idle = idle.slice(2)
	var sites: Array[Building] = []
	var camp: Building = null
	var planned_camp: bool = false
	var huts: int = 0
	for b in tribes[0].buildings:
		if not MissionDirector.stands(b):
			continue
		if b.under_construction:
			sites.append(b)
		if b is WarriorCamp:
			planned_camp = true
			camp = null if b.under_construction else b
		elif b is Hut:
			huts += 1
	if sites.is_empty():
		var scene: PackedScene = MissionWolf6.HUT_SCENE if huts == 0 or planned_camp else MissionWolf6.BARRACKS_SCENE
		if huts < opt["huts"] or not planned_camp:
			var b: Building = _place(scene)
			if b != null:
				sites.append(b)
	if not sites.is_empty() and not idle.is_empty():
		tc.order_build(idle, sites[0])
	elif camp != null and idle.size() > 2:
		tc.order_train(camp as TrainingBuilding, idle.slice(2))


func _place(scene: PackedScene) -> Building:
	for i in range(49):
		@warning_ignore("integer_division")
		var b: Building = tc.place_building(tribes[0], scene, m.sites["hollow"] + Vector2i(-16 + (i % 7) * 5, -12 + (i / 7) * 5))
		if b != null:
			return b
	return null
