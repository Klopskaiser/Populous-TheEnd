extends SceneTree

## Diagnose: Mission I.3 "Unter eigenem Dach" von einem einfachen Bot gespielt (2026-12-23).
## Kein test_-Praefix, laeuft nicht in der Suite; liefert Zahlen: Dauer der Abschnitte, Weg
## der Patrouille, Verluste.
##
##   godot --headless -s res://tests/diag_mission_wolf3.gd -- seed=1 followers=12 warriors=0
##   ... -- hunt=0      (niemand jagt die Patrouille: Zeit bis zum Signalfeuer)
##   ... -- wait=30     (der Bot reagiert erst nach so vielen Sekunden)
##   ... -- fire=1      (die Woelfin wirft erst ihre Feuerbaelle, dann kommen die anderen)
##   ... -- send=10     (so viele Anhaenger ziehen mit der Woelfin los)

const GameStateScript: GDScript = preload("res://scripts/core/game_state.gd")
const HUT_SCENE: PackedScene = preload("res://scenes/buildings/hut.tscn")
const TICK: float = 1.0 / 20.0
const MAX_TIME: float = 1800.0

var d: MissionDirector
var m: MissionWolf3
var tc: TribeCommands
var tribes: Array[Tribe]
var marks: Array[String] = []


func _initialize() -> void:
	var opt: Dictionary = {"seed": 1, "followers": 12, "warriors": 0, "hunt": 1, "wait": 5, "send": 25, "fire": 0}
	for a in OS.get_cmdline_user_args():
		if opt.has(a.get_slice("=", 0)):
			opt[a.get_slice("=", 0)] = int(a.get_slice("=", 1))
	seed(opt["seed"])
	var td: TerrainData = MapGenerator.create_terrain(WorldNebeltal.MAP_ID, 1337)
	var nav: NavGrid = NavGrid.new(td)
	tribes = [Tribe.new(0), Tribe.new(1)]
	var tm: TreeManager = TreeManager.new(); tm.setup(td, nav)
	var wpm: WoodPileManager = WoodPileManager.new(); wpm.setup(td)
	var um: UnitManager = UnitManager.new(); um.setup(td, nav, tribes, tm, wpm)
	var bm: BuildingManager = BuildingManager.new(); bm.setup(td, nav, um, wpm)
	um.building_manager = bm
	tc = TribeCommands.new(); tc.setup(nav, bm, um, tm)
	root.add_child(tm); root.add_child(wpm); root.add_child(um); root.add_child(bm)
	tm.spawn_trees(240, 1337)
	tm.spawn_groves(12)
	var ctx: SpellContext = SpellContext.new()
	ctx.terrain_data = td; ctx.nav_grid = nav; ctx.unit_manager = um
	ctx.building_manager = bm; ctx.tree_manager = tm; ctx.wood_pile_manager = wpm
	tc.spell_context = ctx
	bm.spell_context = ctx
	var gs: Node = GameStateScript.new()
	gs.tribes = tribes
	gs.start_win_tracking()
	m = MissionWolf3.new()
	m.brought = {"followers": opt["followers"], "warriors": opt["warriors"]}
	d = MissionDirector.new()
	d.setup(m, td, nav, tribes, um, bm, tc, gs, tm)
	d.build()
	d.start()
	d.skip_cutscene()
	var t: float = 0.0
	var cooldown: float = 0.0
	var hunting: float = -1.0
	var last: int = -1
	var legs: String = ""
	var was_leg: int = -1
	var share: float = 0.0
	var clock: int = Time.get_ticks_msec()
	while t < MAX_TIME and not gs.match_over and Time.get_ticks_msec() - clock < 80000:
		um.tick_units(TICK)
		um.tick(TICK); bm.tick(TICK); tm.tick(TICK)
		for tribe in tribes: tribe.tick(TICK)
		if not (d.in_cutscene() and d._cut_freeze):
			d.tick(TICK)
		d.advance(TICK)
		gs.check_defeats()
		t += TICK
		if m.phase != last:
			last = m.phase
			_mark(t, MissionWolf3.Phase.keys()[last])
			if last == MissionWolf3.Phase.HUNT:
				hunting = t
		if last == MissionWolf3.Phase.HUNT:
			share = maxf(share, d.bar_share)
			if m.leg != was_leg:
				was_leg = m.leg
				legs += " %s ab %.0f s" % [WorldNebeltal.TRAIL[m.leg], t - hunting]
		cooldown -= TICK
		if cooldown > 0.0:
			continue
		cooldown = 1.0
		match last:
			MissionWolf3.Phase.VILLAGE: _build()
			MissionWolf3.Phase.HUNT:
				if opt["hunt"] != 0 and t - hunting >= float(opt["wait"]):
					_hunt(opt["send"], opt["fire"] != 0)
			MissionWolf3.Phase.FAREWELL:
				var wolf: Unit = d.shaman()
				if wolf != null and wolf.state == Unit.State.IDLE and d.objective(MissionWolf3.GOAL_LEAVE) != null:
					tc.order_move([wolf] as Array[Unit], m.totem.center_world() + Vector3(0, 0, 4))
	_mark(t, "Ende: %s" % ("SIEG" if d.result == 1 else ("Niederlage" if gs.match_over else "Zeit um")))
	print("Mission I.3, %s" % opt)
	for line in marks:
		print("  " + line)
	print("  Patrouille:%s; weitester Weg %.0f %%, noch %d von %d" % [legs, share * 100.0,
		MissionDirector.living(m.patrol).size(), m.patrol.size()])
	print("  eigene Verluste %d, Woelfin gefallen %d, Spiegel %s, Mitnahme %s; %s" % [tribes[0].units_lost,
		m._wolf_deaths, m.mirror_seen, m.carry_over(), m.victory_text()])
	print("  Nebenziel %s" % ("-" if d.objective(MissionWolf3.GOAL_UNHARMED) == null
		else MissionObjective.State.keys()[d.objective(MissionWolf3.GOAL_UNHARMED).state]))
	quit(0)


func _mark(t: float, text: String) -> void:
	marks.append("%6.1f s  %s  (Huetten %d, Anhaenger %d)" % [t, text, m.huts().size(), m.followers().size()])


func _build() -> void:
	var sites: Array[Building] = []
	for b in tribes[0].buildings:
		if is_instance_valid(b) and b is Hut and b.under_construction:
			sites.append(b)
	var idle: Array[Unit] = []
	for u in m.followers():
		if u.unit_kind() == &"brave" and u.in_world and u.state == Unit.State.IDLE:
			idle.append(u)
	if m.huts().size() + sites.size() < 5 and sites.size() < 2:
		var village: Vector2i = m.sites["village"]
		for i in range(12):
			@warning_ignore("integer_division")
			var cell: Vector2i = village + Vector2i(-14 + (i % 4) * 8, -14 + (i / 4) * 9)
			var b: Building = tc.place_building(tribes[0], HUT_SCENE, cell)
			if b != null:
				sites.append(b)
				break
	if not idle.is_empty() and not sites.is_empty():
		tc.order_build(idle, sites[0])


func _hunt(send: int, fire_first: bool) -> void:
	var men: Array[Unit] = MissionDirector.living(m.patrol)
	if men.is_empty():
		return
	var wolf: Unit = d.shaman()
	var group: Array[Unit] = []
	for u in m.followers():
		if u.unit_kind() == &"warrior" and u.state in [Unit.State.IDLE, Unit.State.MOVE]:
			group.append(u)
	var braves: int = 0
	for u in m.followers():
		if u.unit_kind() == &"brave" and u.in_world and braves < send:
			braves += 1
			if u.state in [Unit.State.IDLE, Unit.State.MOVE]:
				group.append(u)
	var from: Vector3 = wolf.position if wolf != null else d.cell_pos(m.sites["village"])
	var foe: Unit = men[0]
	for u in men:
		if MissionDirector.flat_distance(u.position, from) < MissionDirector.flat_distance(foe.position, from):
			foe = u
	if wolf != null and wolf.state != Unit.State.CAST:
		if d.player.get_spell(&"fireball").charges > 0 \
				and MissionDirector.flat_distance(foe.position, wolf.position) < 14.0 \
				and tc.cast_spell(d.player, &"fireball", foe.position, foe):
			pass
		elif wolf.state != Unit.State.ATTACK:
			group.append(wolf)
	if fire_first and wolf != null and d.player.get_spell(&"fireball").charges > 0 \
			and wolf.health * 2 > wolf.max_health:
		var near: Vector3 = foe.position + (wolf.position - foe.position).normalized() * 24.0
		if MissionDirector.flat_distance(foe.position, wolf.position) > 13.0:
			tc.order_move([wolf] as Array[Unit], foe.position + (wolf.position - foe.position).normalized() * 11.0)
		group.erase(wolf)
		var far: Array[Unit] = []
		for u in group:
			if MissionDirector.flat_distance(u.position, foe.position) > 26.0:
				far.append(u)
		tc.order_move(far, near)
		return
	tc.order_attack(group, foe)
