extends SceneTree

## Diagnose der Holzwirtschaft mit vielen Braves (2026-12-21, Nutzerreport "Holz-Braves
## begrenzt"): N Braves bekommen einen Flaechenauftrag (Taste B) auf ein Waeldchen mit
## liegendem Holz. Zwischenstand alle `report` Sekunden: wie viele arbeiten noch (GATHER),
## wie viele stehen (IDLE), Holz in Baeumen und Stapeln im Gebiet, Holz an der Huette.
## KEIN test_-Praefix, laeuft nicht in der Suite; urteilt nicht, liefert Zahlen.
##
##   godot --headless -s res://tests/diag_wood_crew.gd -- braves=30 trees=6 piles=6 sim=240

const HUT_SCENE: PackedScene = preload("res://scenes/buildings/hut.tscn")
const BRAVE_SCENE: PackedScene = preload("res://scenes/units/brave.tscn")
const TICK: float = 1.0 / 30.0


func _initialize() -> void:
	var braves_n: int = 30
	var trees_n: int = 6
	var piles_n: int = 6
	var sim: float = 240.0
	var report: float = 10.0
	for a in OS.get_cmdline_user_args():
		if a.begins_with("braves="): braves_n = int(a.trim_prefix("braves="))
		elif a.begins_with("trees="): trees_n = int(a.trim_prefix("trees="))
		elif a.begins_with("piles="): piles_n = int(a.trim_prefix("piles="))
		elif a.begins_with("sim="): sim = float(a.trim_prefix("sim="))
		elif a.begins_with("report="): report = float(a.trim_prefix("report="))
	seed(1)
	var td: TerrainData = TerrainData.new()
	for vz in range(td.size + 1):
		for vx in range(td.size + 1):
			td.set_vertex_height(vx, vz, 5.0)
	var nav: NavGrid = NavGrid.new(td)
	var tribe: Tribe = Tribe.new(0)
	var tm: TreeManager = TreeManager.new(); tm.setup(td, nav)
	var wpm: WoodPileManager = WoodPileManager.new(); wpm.setup(td)
	var um: UnitManager = UnitManager.new(); um.setup(td, nav, [tribe] as Array[Tribe], tm, wpm)
	var bm: BuildingManager = BuildingManager.new(); bm.setup(td, nav, um, wpm)
	um.building_manager = bm
	var commands: TribeCommands = TribeCommands.new(); commands.setup(nav, bm, um, tm)
	root.add_child(tm); root.add_child(wpm); root.add_child(um); root.add_child(bm)

	var hut: Building = bm.place(HUT_SCENE, tribe, Vector2i(60, 40), 0, true)
	var lo: Vector2i = Vector2i(30, 30)
	var hi: Vector2i = Vector2i(42, 42)
	var placed: int = 0
	var c: Vector2i = lo
	while placed < trees_n and c.y <= hi.y:
		if tm.spawn_tree(c, 3) != null:
			placed += 1
		c.x += 3
		if c.x > hi.x:
			c.x = lo.x
			c.y += 3
	for i in range(piles_n):
		wpm.deposit(nav.cell_to_world(Vector2i(lo.x + 1 + (i * 2) % 11, lo.y + 1 + (i * 5) % 11)), 5)
	var a: Vector3 = nav.cell_to_world(lo)
	var b: Vector3 = nav.cell_to_world(hi)
	var area: Rect2 = Rect2(Vector2(a.x, a.z) - Vector2(0.5, 0.5),
		Vector2(b.x - a.x, b.z - a.z) + Vector2(1.0, 1.0))
	var units: Array[Unit] = []
	for i in range(braves_n):
		units.append(um.spawn_unit(BRAVE_SCENE, 0,
			nav.cell_to_world(Vector2i(50 + i % 6, 30 + i / 6))))
	print("Baeume %d, Stapel %d (Holz %d), Braves %d" % [placed, piles_n, wpm.total_wood(), braves_n])
	print("angenommen: %d" % commands.order_chop_area(units, area))

	var t: float = 0.0
	var next_report: float = 0.0
	while t <= sim:
		um.tick_units(TICK)
		um.tick(TICK); bm.tick(TICK); tm.tick(TICK)
		tribe.tick(TICK)
		if t >= next_report:
			next_report += report
			var gather: int = 0
			var idle: int = 0
			var carrying: int = 0
			for u in units:
				if u.state == Unit.State.GATHER: gather += 1
				elif u.state == Unit.State.IDLE: idle += 1
				if (u as Brave).carried_wood > 0: carrying += 1
			var tree_wood: int = 0
			for tr in tm.area_trees(area, PackedVector2Array(), false):
				tree_wood += tr.wood_yield()
			var pile_wood: int = 0
			for p in wpm.area_piles(area, PackedVector2Array(), false):
				pile_wood += p.amount
			var at_hut: int = wpm.wood_in_radius(hut.delivery_point(), 8.0)
			print("t=%4.0f  GATHER %2d  IDLE %2d  tragen %2d | Baumholz %3d  Stapelholz %3d  an Huette %3d  gesamt liegend %3d"
				% [t, gather, idle, carrying, tree_wood, pile_wood, at_hut, wpm.total_wood()])
		t += TICK
	quit(0)
