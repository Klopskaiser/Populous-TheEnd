extends SceneTree

## KATAPULT-SCHADEN — gemessen, nicht gerechnet (Recherche 2026-12-06, kein Test).
##
## diag_ttk.gd rechnet nur den Schockschaden am Hauptziel. Ein Treffer wirkt aber
## dreifach: Schockwelle (SIEGE_SHOT_SHOCK_DAMAGE im Radius), Umwerfen mit Rollschaden
## (nur Gegner, Chance nach Hangneigung) und die kleine Lavapfuetze am Einschlag
## (Kontaktschaden + Brand + Panik). Ob ein Getroffener noch in der Lava liegt, wenn
## sie zuendet, oder schon weggerollt ist, laesst sich nicht sauber von Hand rechnen —
## dieses Skript schiesst deshalb echte Steine in einer ebenen Testwelt und misst.
##
## Teil A: Einzelschuss mit perfektem Zielpunkt (ohne Katapult, kein Gegenangriff):
##         Volltreffer auf einen stehenden / quer laufenden Gegner, Streifschuss.
## Teil B: Gruppen (dichte Bloecke aus Braves), Schaden und Tote je Schuss.
## Teil C: echtes Katapult (6 Braves bzw. 6 Techniker) gegen EIN Ziel in 14 m:
##         Zeit bis zum Tod inkl. Drehen, Vorhalt-Schaetzung, Nachladen, Panikflucht.
##
## Aufruf:
##   godot --headless -s res://tests/diag_siege_damage.gd
##   godot --headless -s res://tests/diag_siege_damage.gd -- 30     (Laeufe je Fall)

const BRAVE_SCENE: PackedScene = preload("res://scenes/units/brave.tscn")
const TECHNICIAN_SCENE: PackedScene = preload("res://scenes/units/technician.tscn")
const WARRIOR_SCENE: PackedScene = preload("res://scenes/units/warrior.tscn")
const FIREWARRIOR_SCENE: PackedScene = preload("res://scenes/units/firewarrior.tscn")
const PREACHER_SCENE: PackedScene = preload("res://scenes/units/preacher.tscn")
const SIEGE_SCENE: PackedScene = preload("res://scenes/units/siege_engine.tscn")

const TICK: float = 0.05
## Beobachtungszeit nach einem Einzelschuss (Brand 4 s + Rollen + Reserve).
const WATCH_TIME: float = 8.0
## Abstand Katapult -> Ziel in Teil C (ausserhalb der Feuerkrieger-Aggro von 13 m).
const DUEL_DIST: float = 14.0
const DUEL_CAP: float = 60.0

const TARGETS: Array = [
	[&"Brave", BRAVE_SCENE],
	[&"Techniker", TECHNICIAN_SCENE],
	[&"Krieger", WARRIOR_SCENE],
	[&"Feuerkrieger", FIREWARRIOR_SCENE],
	[&"Prediger", PREACHER_SCENE],
]

var runs: int = 20


func _initialize() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	if args.size() > 0 and args[0].is_valid_int():
		runs = maxi(1, args[0].to_int())
	print("")
	print("Katapult: Schock %d im %.1f-m-Radius, Lava %.1f m (Kontakt %d + Brand %d ueber %.0f s), "
		% [Balance.SIEGE_SHOT_SHOCK_DAMAGE, Balance.SIEGE_SHOT_SHOCK_RADIUS, SiegeShot.LAVA_RADIUS,
			Balance.LAVA_CONTACT_DAMAGE, Balance.BURN_TOTAL_DAMAGE, Balance.BURN_DURATION]
		+ "Nachladen %.2f s (6 Mann) / %.2f s (6 Techniker); %d Laeufe je Fall"
		% [SiegeEngine.fire_cooldown_for_crew(6), _tech_cooldown(), runs])
	_part_a()
	_part_b()
	_part_c()
	print("")
	quit()


# --- Welt ---------------------------------------------------------------------------

func _world() -> Dictionary:
	var td: TerrainData = TerrainData.new()
	for i in range(td.heights.size()):
		td.heights[i] = 5.0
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
	return {"td": td, "nav": nav, "um": um, "bm": bm, "tm": tm, "wpm": wpm}


func _free(w: Dictionary) -> void:
	w.tm.free()
	w.wpm.free()
	w.bm.free()
	w.um.free()


func _tick(w: Dictionary) -> void:
	w.bm.tick(TICK)
	for u in w.um.units.duplicate():
		if is_instance_valid(u):
			u.tick(TICK)
	w.um.tick(TICK)


func _centre(w: Dictionary) -> Vector3:
	return w.nav.cell_to_world(Vector2i(100, 100))


static func _dead(u) -> bool:
	return not is_instance_valid(u) or u.state == Unit.State.DEAD or u.health <= 0


static func _hp(u) -> int:
	return 0 if _dead(u) else u.health


func _tech_cooldown() -> float:
	return SiegeEngine.fire_cooldown_for_crew(6) / (1.0 + Balance.TECHNICIAN_SIEGE_FIRERATE_BASE
		+ Balance.TECHNICIAN_SIEGE_FIRERATE_PER_EXTRA * 5.0)


## Fires one stone (no shooter: nobody retaliates) from `from` at `aim` and watches
## WATCH_TIME seconds.
func _fire_and_watch(w: Dictionary, from: Vector3, aim: Vector3) -> void:
	var shot: SiegeShot = SiegeShot.new()
	shot.setup(0, from, aim, null, w.um, w.td, w.bm)
	w.um.register_projectile(shot)
	var t: float = 0.0
	while t < WATCH_TIME:
		_tick(w)
		t += TICK


# --- Teil A: Einzelschuss ------------------------------------------------------------

func _part_a() -> void:
	print("")
	print("=== A: EIN SCHUSS, perfekt gezielt (Schaden am Ziel nach %.0f s, Mittel; Tote in %%) ===" % WATCH_TIME)
	print("Ziel (HP)            Volltreffer stehend   Volltreffer laufend   Streifschuss 2 m")
	for entry in TARGETS:
		var cols: Array[String] = []
		for mode in [&"stand", &"walk", &"graze"]:
			var dmg: float = 0.0
			var kills: int = 0
			var hp: int = 0
			for r in range(runs):
				seed(1000 + r)
				var res: Array = _single_shot(entry[1], mode)
				dmg += float(res[0])
				kills += 1 if res[1] else 0
				hp = res[2]
			cols.append("%5.1f  (%3d %% tot)" % [dmg / float(runs), roundi(100.0 * kills / float(runs))])
		var probe: Unit = (entry[1] as PackedScene).instantiate() as Unit
		print("%-13s %4d   %s    %s    %s" % [entry[0], probe.max_health, cols[0], cols[1], cols[2]])
		probe.free()


## Returns [damage, killed, max_health].
func _single_shot(scene: PackedScene, mode: StringName) -> Array:
	var w: Dictionary = _world()
	var c: Vector3 = _centre(w)
	var u: Unit = w.um.spawn_unit(scene, 1, c)
	var from: Vector3 = c + Vector3(-12.0, 0.0, 0.0)
	var aim: Vector3 = u.position
	if mode == &"walk":
		u.order_move(c + Vector3(0.0, 0.0, 40.0))
		for i in range(10):   # 0,5 s anlaufen lassen, dann Tempo messen
			_tick(w)
		var p0: Vector3 = u.position
		_tick(w)
		var vel: Vector3 = (u.position - p0) / TICK
		vel.y = 0.0
		aim = SiegeEngine.lead_point(from, u.position, vel)
		aim.y = w.td.get_height(aim.x, aim.z)
	elif mode == &"graze":
		aim = u.position + Vector3(0.0, 0.0, 2.0)
	var hp0: int = u.health
	_fire_and_watch(w, from, aim)
	var res: Array = [hp0 - _hp(u), _dead(u), u.max_health]
	_free(w)
	return res


# --- Teil B: Gruppen -----------------------------------------------------------------

func _part_b() -> void:
	print("")
	print("=== B: EIN SCHUSS in einen Block Braves (Mitte getroffen) ===")
	print("Block                Abstand   Schaden gesamt   Tote    getroffen")
	for spec in [[2, 3, 1.0], [3, 4, 1.0], [3, 4, 1.5], [4, 5, 1.0], [6, 6, 1.0], [5, 5, 1.5]]:
		var dmg: float = 0.0
		var kills: float = 0.0
		var hit: float = 0.0
		for r in range(runs):
			seed(2000 + r)
			var res: Array = _block_shot(spec[0], spec[1], spec[2])
			dmg += res[0]
			kills += res[1]
			hit += res[2]
		print("%d x %d (%2d Braves)     %.1f m     %7.1f          %4.1f    %4.1f"
			% [spec[0], spec[1], spec[0] * spec[1], spec[2], dmg / runs, kills / runs, hit / runs])


func _block_shot(rows: int, cols: int, gap: float) -> Array:
	var w: Dictionary = _world()
	var c: Vector3 = _centre(w)
	var group: Array[Unit] = []
	for i in range(rows):
		for j in range(cols):
			var off: Vector3 = Vector3((float(i) - float(rows - 1) * 0.5) * gap, 0.0,
				(float(j) - float(cols - 1) * 0.5) * gap)
			group.append(w.um.spawn_unit(BRAVE_SCENE, 1, c + off))
	var hp0: Array[int] = []
	for u in group:
		hp0.append(u.health)
	_fire_and_watch(w, c + Vector3(-12.0, 0.0, 0.0), c)
	var dmg: int = 0
	var kills: int = 0
	var hit: int = 0
	for i in range(group.size()):
		var lost: int = hp0[i] - _hp(group[i])
		dmg += lost
		kills += 1 if _dead(group[i]) else 0
		hit += 1 if lost > 0 else 0
	_free(w)
	return [float(dmg), float(kills), float(hit)]


# --- Teil C: echtes Katapult gegen ein Ziel ------------------------------------------

func _part_c() -> void:
	print("")
	print("=== C: ECHTES KATAPULT gegen EIN Ziel in %.0f m (Zeit bis zum Tod, Mittel; Schuesse) ===" % DUEL_DIST)
	print("Ziel (HP)             6 Mann stehend    6 Mann laufend    6 Techn. stehend  6 Techn. laufend")
	var miss_sum: Array[float] = [0.0, 0.0, 0.0, 0.0]
	var miss_n: Array[int] = [0, 0, 0, 0]
	for entry in TARGETS:
		var cols: Array[String] = []
		for crew in [BRAVE_SCENE, TECHNICIAN_SCENE]:
			for walking in [false, true]:
				var t_sum: float = 0.0
				var s_sum: float = 0.0
				var done: int = 0
				for r in range(runs):
					seed(3000 + r)
					var res: Array = _duel(entry[1], crew, walking)
					if res[2] >= 0.0:
						miss_sum[cols.size()] += res[2]
						miss_n[cols.size()] += 1
					if res[0] >= 0.0:
						t_sum += res[0]
						s_sum += res[1]
						done += 1
				if done == 0:
					cols.append("   –  (0 tot)   ")
				else:
					cols.append("%5.1f s %4.1f Sch." % [t_sum / done, s_sum / done]
						+ ("" if done == runs else " (%d/%d)" % [done, runs]))
		var probe: Unit = (entry[1] as PackedScene).instantiate() as Unit
		print("%-13s %4d   %s %s %s %s" % [entry[0], probe.max_health, cols[0], cols[1], cols[2], cols[3]])
		probe.free()
	var misses: Array[String] = []
	for i in range(4):
		misses.append("%5.2f m          " % (miss_sum[i] / maxf(float(miss_n[i]), 1.0)))
	print("Erster Stein: Abstand Einschlag-Ziel (alle Ziele)  %s" % " ".join(misses))


## Returns [seconds until the target died (-1: survived DUEL_CAP), shots fired].
func _duel(target_scene: PackedScene, crew_scene: PackedScene, walking: bool) -> Array:
	var w: Dictionary = _world()
	var c: Vector3 = _centre(w)
	var cat: SiegeEngine = w.um.spawn_unit(SIEGE_SCENE, 0, c + Vector3(-DUEL_DIST, 0.0, 0.0)) as SiegeEngine
	for i in range(6):
		var m: Unit = w.um.spawn_unit(crew_scene, 0, cat.position + Vector3(0.0, 0.0, 1.0))
		m.order_crew(cat)
	var ticks: int = 0
	while cat.boarded_count() < 6 and ticks < 2000:
		_tick(w)
		ticks += 1
	cat.facing = Vector3(1, 0, 0)
	cat._heading = Vector3(1, 0, 0)
	var foe: Unit = w.um.spawn_unit(target_scene, 1, c)
	if walking:
		# Already on the move when the catapult picks it up (as in a real fight):
		# the path is planned asynchronously, a fresh order would start from rest.
		# The catapult may not shoot during the run-up (it would auto-acquire the
		# walker in its band), and the order below starts a FRESH speed estimate.
		foe.order_move(c + Vector3(0.0, 0.0, 60.0))
		cat._fire_cooldown = 1.0e9
		for i in range(roundi(1.0 / TICK)):
			_tick(w)
		cat._end_attack()
		cat._set_state(Unit.State.IDLE)
		cat._track_unit = null
		cat._heading = (foe.position - cat.position).normalized()
		cat._heading.y = 0.0
	cat.order_attack(foe)
	cat._fire_cooldown = 0.0
	var shots: int = 0
	var seen: Dictionary = {}
	var t: float = 0.0
	var result: float = -1.0
	var first: SiegeShot = null
	var first_miss: float = -1.0
	while t < DUEL_CAP:
		_tick(w)
		t += TICK
		for p in w.um.projectiles:
			if p is SiegeShot and not seen.has(p.get_instance_id()):
				seen[p.get_instance_id()] = true
				shots += 1
				if first == null:
					first = p
		# Miss distance of the FIRST stone: impact point vs. where the target stands then.
		if first != null and first_miss < 0.0 and first.done and is_instance_valid(foe):
			first_miss = Vector2(first.target_pos.x - foe.position.x,
				first.target_pos.z - foe.position.z).length()
		if _dead(foe):
			result = t
			break
		if cat.state == Unit.State.DEAD:
			break
	_free(w)
	return [result, float(shots), first_miss]
