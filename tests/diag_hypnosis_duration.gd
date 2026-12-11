extends SceneTree

## Diagnose (2026-12-11): wie lange haelt die Hypnose WIRKLICH? Nutzerverdacht: "laenger als
## 30 s". Treibt die Einheiten wie im Spiel ueber UnitManager.tick_units + tick (also MIT den
## SoA-Holds, die die Suite mit unit.tick() direkt umgeht) und misst je Szenario die
## Spielzeit, bis die hypnotisierte Einheit zu ihrem Stamm zurueckfaellt. KEIN test_-Praefix,
## laeuft also nicht in der Suite.
##
##   godot --headless -s res://tests/diag_hypnosis_duration.gd
##
## Szenarien: stehend (idle), laufend (Pendel zwischen zwei Punkten), kaempfend (gegen einen
## unsterblichen Krieger eines dritten Stammes). "gehalten" = Ticks, in denen die Einheit im
## SoA-Kernel steckte und ihr Objekt-Tick (und damit _tick_hypnosis) ausfiel.

const WARRIOR_SCENE: PackedScene = preload("res://scenes/units/warrior.tscn")
const DT: float = 1.0 / 30.0
const CAP: float = 180.0


func _initialize() -> void:
	print("Hypnosedauer laut Balance: %.1f s" % Balance.HYPNOSIS_DURATION)
	for scenario in ["stehend", "laufend", "kaempfend"]:
		_measure(scenario)
	quit()


func _measure(scenario: String) -> void:
	var td: TerrainData = TerrainData.new()
	for i in range(td.heights.size()):
		td.heights[i] = 5.0
	var nav: NavGrid = NavGrid.new(td)
	var tribes: Array[Tribe] = [Tribe.new(0), Tribe.new(1), Tribe.new(2)]
	var tm: TreeManager = TreeManager.new(); tm.setup(td, nav)
	var wpm: WoodPileManager = WoodPileManager.new(); wpm.setup(td)
	var um: UnitManager = UnitManager.new(); um.setup(td, nav, tribes, tm, wpm)
	var bm: BuildingManager = BuildingManager.new(); bm.setup(td, nav, um, wpm)
	um.building_manager = bm
	var a: Vector3 = Vector3(40, 5, 64)
	var b: Vector3 = Vector3(90, 5, 64)
	var victim: Unit = um.spawn_unit(WARRIOR_SCENE, 1, a)
	var foe: Unit = null
	if scenario == "kaempfend":
		foe = um.spawn_unit(WARRIOR_SCENE, 2, a + Vector3(1.5, 0, 0))
		for u in [victim, foe]:
			u.max_health = 1000000
			u.health = 1000000
	victim.hypnotize(tribes[0], Balance.HYPNOSIS_DURATION)
	if foe != null:
		victim.order_attack(foe)
	var t: float = 0.0
	var held: int = 0
	var ticks: int = 0
	var next_log: float = 5.0
	var go_b: bool = true
	var line: String = ""
	while t < CAP and victim.tribe_id != 1:
		if scenario == "laufend" and victim.state == Unit.State.IDLE:
			victim.order_move(b if go_b else a)
			go_b = not go_b
		um.tick_units(DT)
		um.tick(DT)
		t += DT
		ticks += 1
		if not (victim in um._obj_tick):
			held += 1
		if t >= next_log:
			line += "  %3.0f s: Rest %.1f" % [next_log, victim.hypnosis_remaining()]
			next_log += 5.0
	var back: String = "zurueck nach %.1f s" % t if victim.tribe_id == 1 \
		else "nach %.0f s NOCH hypnotisiert (Rest %.1f s)" % [CAP, victim.hypnosis_remaining()]
	print("%-10s %s, gehalten %d von %d Ticks (%.0f %%)" % [scenario, back, held, ticks,
		100.0 * held / maxf(ticks, 1)])
	print("          " + line)
	um.free(); bm.free(); tm.free(); wpm.free()
