extends SceneTree

## Diagnose: Mission I.5 "Der Dornenring" von einem einfachen Bot gespielt (2026-12-24). Kein
## test_-Praefix, laeuft nicht in der Suite; liefert Zahlen: Dauer der Abschnitte, Staerke des
## Heeres bei der Bresche, Verluste.
##
##   godot --headless -s res://tests/diag_mission_wolf5_play.gd -- seed=1
##   ... -- strength=60   (ab so vielen Kriegern beginnt der Angriff)
##   ... -- huts=6        (so viele Huetten baut er)
##   ... -- spare=1       (laesst den Hauptmann laufen)
##   ... -- grow=1        (spielt nicht, misst nur das Wachstum des Heeres ab dem Huegel)
##   ... -- wall=170      (hoechstens so viele Sekunden Rechenzeit)

const GameStateScript: GDScript = preload("res://scripts/core/game_state.gd")
const WORKSHOP_SCENE: PackedScene = preload("res://scenes/buildings/workshop.tscn")
const TICK: float = 1.0 / 15.0
const MAX_TIME: float = 2700.0

var d: MissionDirector
var m: MissionWolf5
var tc: TribeCommands
var tm: TreeManager
var nav: NavGrid
var tribes: Array[Tribe]
var marks: Array[String] = []
var opt: Dictionary = {"seed": 1, "strength": 60, "huts": 6, "spare": 0, "grow": 0, "wall": 170}
var strips: Dictionary = {}
var ring_time: float = -1.0
var now: float = 0.0


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if opt.has(a.get_slice("=", 0)):
			opt[a.get_slice("=", 0)] = int(a.get_slice("=", 1))
	seed(opt["seed"])
	var td: TerrainData = MapGenerator.create_terrain(WorldDornenwelt.MAP_ID, 1337)
	nav = NavGrid.new(td)
	tribes = [Tribe.new(0), Tribe.new(1)]
	tm = TreeManager.new(); tm.setup(td, nav)
	var wpm: WoodPileManager = WoodPileManager.new(); wpm.setup(td)
	var um: UnitManager = UnitManager.new(); um.setup(td, nav, tribes, tm, wpm)
	var bm: BuildingManager = BuildingManager.new(); bm.setup(td, nav, um, wpm)
	um.building_manager = bm
	tc = TribeCommands.new(); tc.setup(nav, bm, um, tm)
	root.add_child(tm); root.add_child(wpm); root.add_child(um); root.add_child(bm)
	tm.spawn_trees(288, 1337)
	tm.spawn_groves(16)
	var ctx: SpellContext = SpellContext.new()
	ctx.terrain_data = td; ctx.nav_grid = nav; ctx.unit_manager = um
	ctx.building_manager = bm; ctx.tree_manager = tm; ctx.wood_pile_manager = wpm
	tc.spell_context = ctx
	bm.spell_context = ctx
	var gs: Node = GameStateScript.new()
	gs.tribes = tribes
	gs.start_win_tracking()
	m = MissionWolf5.new()
	m.brought = {"followers": 20, "warriors": 0}
	d = MissionDirector.new()
	d.setup(m, td, nav, tribes, um, bm, tc, gs, tm)
	d.build()
	d.start()
	d.skip_cutscene()
	if opt["grow"] == 1:
		m.phase = MissionWolf5.Phase.SIEGE
		m.start_growth()
	var cooldown: float = 0.0
	var last: int = -1
	var next_log: float = 0.0
	var clock: int = Time.get_ticks_msec()
	while now < MAX_TIME and not gs.match_over and Time.get_ticks_msec() - clock < opt["wall"] * 1000:
		if fmod(now, 1.0) < TICK:
			nav.refresh_islands()   # the labels age in real time, this runs faster
		um.tick_units(TICK)
		um.tick(TICK); bm.tick(TICK); tm.tick(TICK)
		for tribe in tribes: tribe.tick(TICK)
		d.tick(TICK)
		if d.in_choice():
			d.choose(opt["spare"])
		elif d.in_cutscene():
			d.skip_cutscene()
		d.advance(TICK)
		gs.check_defeats()
		now += TICK
		if m.phase != last:
			last = m.phase
			_mark(MissionWolf5.Phase.keys()[last])
		if now >= next_log:
			next_log += 60.0
			_mark("-")
		if opt["grow"] == 1 and m.army_size() >= MissionWolf5.ARMY_FULL:
			_mark("300 erreicht")
			break
		cooldown -= TICK
		if cooldown > 0.0 or opt["grow"] == 1:
			continue
		cooldown = 1.0
		_play()
	_mark("Ende: %s" % ("SIEG" if d.result == 1 else ("Niederlage" if gs.match_over else "Zeit um")))
	print("Mission I.5, %s" % opt)
	for line in marks:
		print("  " + line)
	print("  Verluste %d, Antwort %s, Mitnahme %s; %s (%.0f s Rechenzeit)" % [tribes[0].units_lost,
		d.answer(MissionWolf5.QUESTION), m.carry_over(), m.victory_text(),
		float(Time.get_ticks_msec() - clock) / 1000.0])
	quit(0)


func _mark(text: String) -> void:
	marks.append("%6.1f s  %-10s Huetten %d, Anhaenger %d, davon Krieger %d; Heer %d (kaempfend %d); Plaene %s, Ramme %s, Holz %d" % [
		now, text, _count(&"hut", true), m.followers().size(), _of(&"warrior", []).size(), m.army_size(),
		m.fighters().size(), m.has_plans, _ram() != null, _wood()])
	if m.phase == MissionWolf5.Phase.BATTLE and m.followers().is_empty():
		marks.append("           " + _hunt())


## How the hunt for the lone wolf goes: where she is, who it is after and what the soldiers do.
func _hunt() -> String:
	var wolf: Unit = d.shaman()
	var prey: Unit = m.intruder_near(m.breach, INF)
	var states: Dictionary = {}
	var nearest: float = INF
	for u in m.fighters():
		var key: String = Unit.State.keys()[u.state]
		states[key] = int(states.get(key, 0)) + 1
		if wolf != null:
			nearest = minf(nearest, MissionDirector.flat_distance(u.position, wolf.position))
	return "Woelfin %s, Beute %s, naechster Krieger %.0f m, gleiche Insel %s, Zustaende %s" % [
		"tot" if wolf == null else "%s %s" % [Unit.State.keys()[wolf.state], wolf.position],
		"-" if prey == null else "%s %s" % [prey.unit_kind(), prey.position], nearest,
		wolf != null and nav.same_island(wolf.position, m.breach), states]


func _wood() -> int:
	var sum: int = 0
	for pile in tm.get_parent().get_children().filter(func(n: Node) -> bool: return n is WoodPileManager)[0].piles:
		if is_instance_valid(pile):
			sum += pile.amount
	return sum


func _count(kind: StringName, ready_only: bool) -> int:
	var n: int = 0
	for b in tribes[0].buildings:
		if MissionDirector.stands(b) and String(b.asset_kind()).begins_with(String(kind)) \
				and not (ready_only and b.under_construction):
			n += 1
	return n


func _of(kind: StringName, states: Array) -> Array[Unit]:
	var out: Array[Unit] = []
	for u in m.followers():
		if u.unit_kind() == kind and u.in_world and (states.is_empty() or u.state in states):
			out.append(u)
	return out


func _ram() -> FireRam:
	for u in tribes[0].units:
		if MissionDirector.is_alive(u) and u is FireRam:
			return u as FireRam
	return null


## True once the way from `from` to `to` is open; else everybody idle cuts a strip along it.
func _cut(name: String, from: Vector3, to: Vector3, idle: Array[Unit]) -> bool:
	if nav.same_island(from, to):
		return true
	var side: Vector3 = (to - from).normalized().rotated(Vector3.UP, PI * 0.5) * 2.5
	var quad: PackedVector2Array = PackedVector2Array()
	for p: Vector3 in [from - side, to - side, to + side, from + side]:
		quad.append(Vector2(p.x, p.z))
	var area: Rect2 = Rect2(quad[0], Vector2.ZERO)
	for q in quad:
		area = area.expand(q)
	strips[name] = [area, quad]
	if not idle.is_empty():
		tc.order_chop_area(idle, area, quad)
	return false


func _play() -> void:
	var wolf: Unit = d.shaman()
	var idle: Array[Unit] = _of(&"brave", [Unit.State.IDLE])
	var landing: Vector3 = d.cell_pos(m.sites["landing"])
	var hill: Vector3 = d.cell_pos(m.sites["hill"])
	match m.phase:
		MissionWolf5.Phase.WILDS:
			if _cut("hill", landing, hill, idle) and wolf != null and wolf.state == Unit.State.IDLE:
				tc.order_move([wolf] as Array[Unit], hill)
		MissionWolf5.Phase.SIEGE:
			if not m.has_plans and _cut("ruins", landing, d.cell_pos(m.sites["old_workshop"] + Vector2i(0, 7)), idle.slice(0, 12)):
				if not idle.is_empty():
					tc.order_move([idle.pop_back()] as Array[Unit], d.cell_pos(m.sites["old_workshop"] + Vector2i(0, 5)))
			_build(idle)
			_ready_to_strike(wolf)
		MissionWolf5.Phase.BATTLE:
			_build(idle)
			_strike(wolf)
		MissionWolf5.Phase.TALK:
			if m._hinted and MissionDirector.stands(m.lodge):
				tc.order_attack_building(_of(&"warrior", [Unit.State.IDLE]), m.lodge)
				return
			var goal: Vector3 = m.captain.position if MissionDirector.is_alive(m.captain) and not m._talked \
				else m.lodge.center_world()
			if wolf != null and wolf.state != Unit.State.CAST:
				tc.order_move([wolf] as Array[Unit], goal + Vector3(0, 0, 5))
			_all_to(m.pits)
		MissionWolf5.Phase.LEAVE:
			_all_to(m.pits)
			if wolf != null and wolf.state == Unit.State.IDLE and d.shaman_distance(m.pits) > 8.0:
				tc.order_move([wolf] as Array[Unit], m.pits)


func _all_to(at: Vector3) -> void:
	var go: Array[Unit] = []
	for u in _of(&"warrior", [Unit.State.IDLE]):
		if MissionDirector.flat_distance(u.position, at) > 14.0:
			go.append(u)
	if not go.is_empty():
		tc.order_move(go, at)


func _place(scene: PackedScene, step: int) -> Building:
	var yard: Vector2i = m.sites["yard"]
	for i in range(30):
		@warning_ignore("integer_division")
		var b: Building = tc.place_building(tribes[0], scene, yard + Vector2i(-14 + (i % 5) * step, -13 + (i / 5) * step))
		if b != null:
			return b
	return null


func _build(idle: Array[Unit]) -> void:
	var sites: Array[Building] = []
	var shop: Workshop = null
	var camp: Building = null
	for b in tribes[0].buildings:
		if not MissionDirector.stands(b):
			continue
		if b.under_construction:
			sites.append(b)
		elif b is Workshop:
			shop = b as Workshop
		elif b is WarriorCamp:
			camp = b
	if not nav.same_island(d.cell_pos(m.sites["landing"]), d.cell_pos(m.sites["yard"])):
		_cut("yard", d.cell_pos(m.sites["landing"]), d.cell_pos(m.sites["yard"]), idle)
		return
	if m.has_plans and _count(&"workshop", false) == 0:
		var b: Building = _place(WORKSHOP_SCENE, 6)
		if b != null:
			sites.push_front(b)
	elif sites.size() < 2:
		if _count(&"hut", false) >= 3 and _count(&"warrior_camp", false) == 0:
			sites.append(_place(MissionWolf5.BARRACKS_SCENE, 6))
		elif _count(&"hut", false) < opt["huts"]:
			sites.append(_place(MissionWolf5.HUT_SCENE, 6))
	sites = sites.filter(func(b: Building) -> bool: return b != null)
	if shop != null and shop.occupants.size() < 2 and _ram() == null and idle.size() >= 2:
		tc.order_workshop(idle.slice(0, 2), shop)
		idle = idle.slice(2)
	if not sites.is_empty() and not idle.is_empty():
		tc.order_build(idle.slice(0, 14), sites[0])
		idle = idle.slice(14)
	if camp != null and _of(&"warrior", []).size() * 100 < m.followers().size() * 60:
		tc.order_train(camp, idle.slice(0, 10))


func _ready_to_strike(wolf: Unit) -> void:
	var ram: FireRam = _ram()
	var lane: Vector3 = d.cell_pos(m.sites["ring_south"])
	if ram == null:
		return
	if ram.active_crew_count() < 3:
		if ram.crew_count() < 3:
			tc.order_crew(_of(&"brave", [Unit.State.IDLE]).slice(0, 3), ram)
		return
	if not nav.same_island(d.cell_pos(m.sites["yard"]), lane):
		_cut("ring", d.cell_pos(m.sites["hill"] + Vector2i(14, -8)), lane, _of(&"brave", [Unit.State.IDLE]))
		return
	if _of(&"warrior", []).size() < opt["strength"]:
		return
	var men: Array[Unit] = _of(&"warrior", [Unit.State.IDLE])
	if wolf != null and wolf.state == Unit.State.IDLE:
		men.append(wolf)
	var far: Array[Unit] = []
	for u in men:
		if MissionDirector.flat_distance(u.position, lane + Vector3(-9, 0, 3)) > 14.0:
			far.append(u)
	if not far.is_empty():
		tc.order_move(far, lane + Vector3(-9, 0, 3))
	if not ram.burns_thorns():
		if ring_time < 0.0:
			ring_time = now
			_mark("Ramme los")
		var near: Array[TreeResource] = tm.thorns_near(d.cell_pos(m.sites["ring_south"] + Vector2i(0, -7)), 6.0, ram.position)
		if not near.is_empty():
			ram.order_burn_thorns(near[0])


func _strike(wolf: Unit) -> void:
	var men: Array[Unit] = m.fighters()
	if men.is_empty():
		return
	var group: Array[Unit] = _of(&"warrior", [Unit.State.IDLE])
	var at: Vector3 = group[0].position if not group.is_empty() else (wolf.position if wolf != null else Vector3.ZERO)
	var foe: Unit = null
	for u in men:
		if u.in_world and (foe == null or MissionDirector.flat_distance(u.position, at) < MissionDirector.flat_distance(foe.position, at)):
			foe = u
	if wolf != null and wolf.state != Unit.State.CAST and foe != null:
		if d.player.get_spell(&"fireball").charges > 0 and d.shaman_distance(foe.position) < 14.0:
			tc.cast_spell(d.player, &"fireball", foe.position, foe)
		elif wolf.state == Unit.State.IDLE and group.size() > 5:
			tc.order_move([wolf] as Array[Unit], at)
	if group.is_empty():
		return
	for tower in m.towers:
		if MissionDirector.stands(tower) and (foe == null or men.size() <= 6
				or MissionDirector.flat_distance(tower.center_world(), at) < 16.0):
			tc.order_attack_building(group, tower)
			return
	if foe != null:
		tc.order_move(group, foe.position, false, true)
