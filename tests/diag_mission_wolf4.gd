extends SceneTree

## Diagnose: Mission I.4 "Die Hintertür" von einem einfachen Bot gespielt (2026-12-23). Kein
## test_-Praefix, laeuft nicht in der Suite; liefert Zahlen: Dauer der Abschnitte, Staerke bei
## Ankunft der Armee, Verluste.
##
##   godot --headless -s res://tests/diag_mission_wolf4.gd -- seed=1
##   ... -- raid=8        (so viele Braves gehen mit der Woelfin ueber den Berg)
##   ... -- grow=30       (erst ab so vielen Anhaengern geht es los)
##   ... -- share=60      (Anteil der Braves in Prozent, die Krieger werden)
##   ... -- rush=100      (statt der Hintertuer: mit so vielen Leuten ueber die rechte Furt)
##   ... -- idle=1        (nach dem Alarm baut niemand eine Kaserne)

const GameStateScript: GDScript = preload("res://scripts/core/game_state.gd")
const TICK: float = 1.0 / 20.0
const MAX_TIME: float = 1500.0
const MAX_WALL_MS: int = 75000

var d: MissionDirector
var m: MissionWolf4
var tc: TribeCommands
var tribes: Array[Tribe]
var marks: Array[String] = []
var opt: Dictionary = {"seed": 1, "raid": 8, "grow": 24, "share": 60, "rush": 0, "idle": 0, "huts": 5}
var raiders: Array[Unit] = []
var raid_leg: int = 0


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if opt.has(a.get_slice("=", 0)):
			opt[a.get_slice("=", 0)] = int(a.get_slice("=", 1))
	seed(opt["seed"])
	var td: TerrainData = MapGenerator.create_terrain(WorldFurtwacht.MAP_ID, 1337)
	var nav: NavGrid = NavGrid.new(td)
	tribes = [Tribe.new(0), Tribe.new(1)]
	var tm: TreeManager = TreeManager.new(); tm.setup(td, nav)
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
	m = MissionWolf4.new()
	m.brought = {"followers": 8, "warriors": 0}
	d = MissionDirector.new()
	d.setup(m, td, nav, tribes, um, bm, tc, gs, tm)
	d.build()
	d.start()
	d.skip_cutscene()
	var t: float = 0.0
	var cooldown: float = 0.0
	var last: int = -1
	var alarmed: bool = false
	var marched: bool = false
	var next_log: float = 0.0
	var clock: int = Time.get_ticks_msec()
	while t < MAX_TIME and not gs.match_over and Time.get_ticks_msec() - clock < MAX_WALL_MS:
		um.tick_units(TICK)
		um.tick(TICK); bm.tick(TICK); tm.tick(TICK)
		for tribe in tribes: tribe.tick(TICK)
		d.tick(TICK)
		if d.in_cutscene():
			d.skip_cutscene()
		d.advance(TICK)
		gs.check_defeats()
		t += TICK
		if m.phase != last:
			last = m.phase
			_mark(t, MissionWolf4.Phase.keys()[last])
		if not alarmed and m.is_alarmed():
			alarmed = true
			_mark(t, "Alarm (Huette %s, Nebenziel %s)" % ["gefallen" if m.learned else "steht", _side_goal()])
		if not marched and m.marching:
			marched = true
			_mark(t, "Die Armee marschiert")
		if t >= next_log:
			next_log += 60.0
			_mark(t, "-")
		cooldown -= TICK
		if cooldown > 0.0:
			continue
		cooldown = 1.0
		_play()
	_mark(t, "Ende: %s" % ("SIEG" if d.result == 1 else ("Niederlage" if gs.match_over else "Zeit um")))
	print("Mission I.4, %s" % opt)
	for line in marks:
		print("  " + line)
	print("  Verluste %d, Armee noch %d von %d, Nebenziel %s, Mitnahme %s; %s (%.0f s Rechenzeit)" % [
		tribes[0].units_lost, m.army().size(), m.army_size(), _side_goal(), m.carry_over(),
		m.victory_text(), float(Time.get_ticks_msec() - clock) / 1000.0])
	quit(0)


func _side_goal() -> String:
	var o: MissionObjective = d.objective(MissionWolf4.GOAL_UNSEEN)
	return "-" if o == null else String(MissionObjective.State.keys()[o.state])


func _mark(t: float, text: String) -> void:
	var warriors: int = 0
	for u in m.followers():
		if u.unit_kind() == &"warrior":
			warriors += 1
	marks.append("%6.1f s  %s  (Huetten %d, Anhaenger %d, davon Krieger %d; Armee %d)" % [t, text,
		_buildings(&"hut", true), m.followers().size(), warriors, m.army().size()])


func _buildings(kind: StringName, ready_only: bool) -> int:
	var n: int = 0
	for b in tribes[0].buildings:
		if MissionDirector.stands(b) and String(b.asset_kind()).begins_with(String(kind)) \
				and not (ready_only and b.under_construction):
			n += 1
	return n


func _free(kind: StringName, states: Array) -> Array[Unit]:
	var out: Array[Unit] = []
	for u in m.followers():
		if u.unit_kind() == kind and u.in_world and u.state in states and u not in raiders:
			out.append(u)
	return out


func _play() -> void:
	var wolf: Unit = d.shaman()
	match m.phase:
		MissionWolf4.Phase.SEARCH:
			_build()
			if m.followers().size() >= opt["grow"] and wolf != null and wolf.state == Unit.State.IDLE:
				tc.order_move([wolf] as Array[Unit], d.cell_pos(m.sites["glade"]))
		MissionWolf4.Phase.SNEAK:
			_build()
			if opt["rush"] > 0:
				_rush(wolf)
			else:
				_raid(wolf)
		MissionWolf4.Phase.STAND:
			_build()
			_defend(wolf)
		MissionWolf4.Phase.LEAVE:
			var all: Array[Unit] = _free(&"brave", [Unit.State.IDLE])
			all.append_array(_free(&"warrior", [Unit.State.IDLE]))
			var go: Array[Unit] = []
			for u in all:
				if MissionDirector.flat_distance(u.position, m.stone_pos) > 10.0:
					go.append(u)
			if wolf != null and wolf.state == Unit.State.IDLE and d.shaman_distance(m.stone_pos) > 5.0 \
					and (m.gathered().size() > 3 or d.shaman_distance(m.stone_pos) > 30.0):
				go.append(wolf)
			if d.objective(MissionWolf4.GOAL_LEAVE) != null and not go.is_empty():
				tc.order_move(go, m.stone_pos + Vector3(0, 0, 4))
			raiders.clear()


func _build() -> void:
	var sites: Array[Building] = []
	for b in tribes[0].buildings:
		if is_instance_valid(b) and b.under_construction:
			sites.append(b)
	var camp: Vector2i = m.sites["camp"]
	if m.learned and opt["idle"] == 0 and _buildings(&"warrior_camp", false) == 0:
		for i in range(20):
			@warning_ignore("integer_division")
			var b: Building = tc.place_building(tribes[0], MissionWolf4.BARRACKS_SCENE, camp + Vector2i(-8 + (i % 5) * 6, -20 + (i / 5) * 7))
			if b != null:
				sites.push_front(b)
				break
	elif _buildings(&"hut", false) < opt["huts"] and sites.size() < 2:
		for i in range(16):
			@warning_ignore("integer_division")
			var b: Building = tc.place_building(tribes[0], MissionWolf4.HUT_SCENE, camp + Vector2i(-15 + (i % 4) * 8, -13 + (i / 4) * 9))
			if b != null:
				sites.append(b)
				break
	var idle: Array[Unit] = _free(&"brave", [Unit.State.IDLE])
	if not idle.is_empty() and not sites.is_empty():
		tc.order_build(idle.slice(0, 14), sites[0])


## Over the mountain with a few, on the guard, then the hall.
func _raid(wolf: Unit) -> void:
	if wolf == null:
		return
	raiders = MissionDirector.living(raiders)
	if raiders.is_empty() and raid_leg == 0:
		raiders = _free(&"brave", [Unit.State.IDLE, Unit.State.MOVE]).slice(0, opt["raid"])
	var party: Array[Unit] = raiders.duplicate()
	party.append(wolf)
	var points: PackedVector2Array = WorldFurtwacht.trail_points(d.td)
	if raid_leg < points.size():
		var p: Vector3 = Vector3(points[raid_leg].x, 0.0, points[raid_leg].y)
		if d.shaman_distance(p) < 5.0:
			raid_leg += 1
			return
		for u in party:
			if u.state == Unit.State.IDLE:
				tc.order_move(party, p)
				return
		return
	if MissionDirector.is_alive(m.guard):
		if d.player.get_spell(&"fireball").charges > 0 \
				and d.shaman_distance(m.guard.position) < 14.0 and wolf.state != Unit.State.CAST:
			tc.cast_spell(d.player, &"fireball", m.guard.position, m.guard)
		elif wolf.state != Unit.State.CAST:
			tc.order_attack(party, m.guard)
		return
	for u in party:
		if u.state == Unit.State.IDLE or u.state == Unit.State.MOVE:
			tc.order_attack_building([u] as Array[Unit], m.hall)


func _rush(wolf: Unit) -> void:
	if m.followers().size() < opt["rush"] and not m.is_alarmed():
		return
	for b in tribes[0].buildings:
		if b is Hut and m.followers().size() >= opt["rush"]:
			while b.crew_count() > 0:
				b.eject_crew(0)
	_strike(_free(&"brave", [Unit.State.IDLE, Unit.State.MOVE]), wolf, d.cell_pos(m.sites["post_2"]))


func _strike(group: Array[Unit], wolf: Unit, at: Vector3) -> void:
	var men: Array[Unit] = m.army()
	if men.is_empty():
		return
	var foe: Unit = men[0]
	for u in men:
		if MissionDirector.flat_distance(u.position, at) < MissionDirector.flat_distance(foe.position, at):
			foe = u
	if wolf != null and wolf.state != Unit.State.CAST and d.player.get_spell(&"fireball").charges > 0 \
			and d.shaman_distance(foe.position) < 14.0:
		tc.cast_spell(d.player, &"fireball", foe.position, foe)
	elif wolf != null and wolf.state == Unit.State.IDLE:
		group.append(wolf)
	tc.order_move(group, foe.position, false, true)


## Home, train, stand in the camp, strike once they are close.
func _defend(wolf: Unit) -> void:
	var camp: Vector3 = d.cell_pos(m.sites["camp"])
	raiders.clear()
	var home: Array[Unit] = []
	for u in _free(&"brave", [Unit.State.IDLE]) + ([wolf] if wolf != null and wolf.state == Unit.State.IDLE else []):
		if MissionDirector.flat_distance(u.position, camp) > 40.0:
			home.append(u)
	if not m.marching and not home.is_empty():
		tc.order_move(home, camp)
	for b in tribes[0].buildings:
		if b is WarriorCamp and MissionDirector.stands(b) and not b.under_construction and opt["idle"] == 0:
			var warriors: int = _free(&"warrior", Unit.State.values()).size()
			if warriors * 100 < m.followers().size() * opt["share"]:
				tc.order_train(b, _free(&"brave", [Unit.State.IDLE]).slice(0, 10))
	if m.marching:
		var men: Array[Unit] = m.army()
		var close: bool = false
		for u in men:
			if MissionDirector.flat_distance(u.position, camp) < 34.0:
				close = true
				break
		if close or men.size() < 8:
			var group: Array[Unit] = _free(&"warrior", [Unit.State.IDLE, Unit.State.MOVE])
			group.append_array(_free(&"brave", [Unit.State.IDLE, Unit.State.MOVE]))
			_strike(group, wolf, camp)
	else:
		var out: Array[Unit] = []
		for u in _free(&"warrior", [Unit.State.IDLE]):
			if MissionDirector.flat_distance(u.position, camp) > 18.0:
				out.append(u)
		if not out.is_empty():
			tc.order_move(out, camp)
