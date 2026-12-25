extends SceneTree

## Diagnose: Mission I.5 "Der Dornenring" (2026-12-24). Misst, wie lange die
## zwanzig Leute von der Landung bis zum Huegel oder zum Dorf roden. Kein test_-Praefix, laeuft
## nicht in der Suite.
##
##   godot --headless -s res://tests/diag_mission_wolf5.gd -- goal=yard     (Huegel; oder goal=ruins)
##   ... -- goal=yard fire=1      (die Woelfin hilft mit Feuerbaellen, sobald Mana da ist)

const GameStateScript: GDScript = preload("res://scripts/core/game_state.gd")
const TICK: float = 1.0 / 20.0
const MAX_TIME: float = 300.0
const MAX_WALL_MS: int = 60000

var opt: Dictionary = {"goal": "yard", "fire": "0"}


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if opt.has(a.get_slice("=", 0)):
			opt[a.get_slice("=", 0)] = a.get_slice("=", 1)
	seed(1)
	var td: TerrainData = MapGenerator.create_terrain(WorldDornenwelt.MAP_ID, 1337)
	var nav: NavGrid = NavGrid.new(td)
	var tribes: Array[Tribe] = [Tribe.new(0), Tribe.new(1)]
	var tm: TreeManager = TreeManager.new(); tm.setup(td, nav)
	var wpm: WoodPileManager = WoodPileManager.new(); wpm.setup(td)
	var um: UnitManager = UnitManager.new(); um.setup(td, nav, tribes, tm, wpm)
	var bm: BuildingManager = BuildingManager.new(); bm.setup(td, nav, um, wpm)
	um.building_manager = bm
	var tc: TribeCommands = TribeCommands.new(); tc.setup(nav, bm, um, tm)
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
	var m: MissionWolf5 = MissionWolf5.new()
	m.brought = {"followers": 20, "warriors": 0}
	var d: MissionDirector = MissionDirector.new()
	d.setup(m, td, nav, tribes, um, bm, tc, gs, tm)
	d.build()
	d.start()
	var from: Vector3 = d.cell_pos(m.sites["landing"])
	var to: Vector3 = d.cell_pos(m.sites[opt["goal"]])
	if opt["goal"] == "yard":
		to = d.cell_pos(m.sites["hill"] + Vector2i(0, 16))   # the near foot of the hill
	var dir: Vector3 = (to - from).normalized()
	var side: Vector3 = Vector3(-dir.z, 0.0, dir.x) * 2.5
	var quad: PackedVector2Array = PackedVector2Array()
	for p: Vector3 in [from - side, to - side, to + side, from + side]:
		quad.append(Vector2(p.x, p.z))
	var area: Rect2 = Rect2(quad[0], Vector2.ZERO)
	for q in quad:
		area = area.expand(q)
	var braves: Array[Unit] = []
	for u in um.units:
		if u is Brave:
			braves.append(u)
	print("%s, Feuer %s: %d Braves roden einen 5 m breiten Streifen, Auftrag angenommen von %d" % [opt["goal"], opt["fire"], braves.size(), tc.order_chop_area(braves, area, quad)])
	var t: float = 0.0
	var next: float = 0.0
	var balls: int = 0
	var before: int = _thorns(tm)
	var clock: int = Time.get_ticks_msec()
	while t < MAX_TIME and Time.get_ticks_msec() - clock < MAX_WALL_MS:
		if fmod(t, 1.0) < TICK:
			nav.refresh_islands()   # the labels age in real time, this runs faster
		um.tick_units(TICK)
		um.tick(TICK); bm.tick(TICK); tm.tick(TICK)
		for tribe in tribes: tribe.tick(TICK)
		t += TICK
		if t < next:
			continue
		next = t + 1.0
		if int(t) % 20 == 0:
			var tasks: Dictionary = {}
			for b in braves:
				var key: String = "%s/%s" % [Unit.State.keys()[b.state], Brave.Task.keys()[(b as Brave).task]]
				tasks[key] = int(tasks.get(key, 0)) + 1
			var hit: TreeResource = tm.claim_area_tree(area, quad, self, braves[0].position)
			print("  %3.0f s: %d Buesche weniger, %s, naechster Busch %s" % [t, before - _thorns(tm), tasks, hit.position if hit != null else "keiner"])
			if hit != null:
				tm.release_claim(hit, self)
		if nav.find_path(from, to).size() > 0 and _length(nav.find_path(from, to)) < from.distance_to(to) * 1.8:
			print("  offen nach %.0f s, %d Buesche weniger, %d Feuerbaelle, %d Braves leben" % [t, before - _thorns(tm), balls, tribes[0].units.size() - 1])
			quit()
			return
		if opt["fire"] == "1":
			var spell: Spell = tribes[0].spells[0]
			var target: TreeResource = _first_bush(tm, from, to)
			if target != null and spell.charges > 0 and d.shaman() != null:
				if tc.cast_spell(tribes[0], &"fireball", target.position):
					balls += 1
		for b in braves:
			if is_instance_valid(b) and b.state == Unit.State.IDLE:
				(b as Brave).order_chop_area(area, quad)
	print("  nach %.0f s noch nicht offen, %d Buesche weniger, %d Feuerbaelle" % [t, before - _thorns(tm), balls])
	quit()


func _thorns(tm: TreeManager) -> int:
	return tm.trees.filter(func(tree: TreeResource) -> bool: return tree.is_thorn()).size()


func _length(path: PackedVector3Array) -> float:
	var out: float = 0.0
	for i in range(1, path.size()):
		out += path[i - 1].distance_to(path[i])
	return out if path.size() > 0 else INF


## The bush of the hedge that stands first on the line.
func _first_bush(tm: TreeManager, from: Vector3, to: Vector3) -> TreeResource:
	var best: TreeResource = null
	for tree in tm.trees_along(from, to, 1.5):
		if tree.is_thorn() and not tree.is_burning() \
				and (best == null or tree.position.distance_to(from) < best.position.distance_to(from)):
			best = tree
	return best
