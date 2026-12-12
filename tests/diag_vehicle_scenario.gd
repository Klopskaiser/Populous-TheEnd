extends SceneTree

## Fahrzeugszenario des Hauptmenues im Labor nachgestellt (Nutzerfrage 2026-12-12:
## "mit Bolzenwerfern gewinne ich das nicht").
##
## Aufbau wie Main._setup_vehicle_battle: eigene Armee (Stamm 0) aus 100 Mann im
## Wechsel Krieger/Feuerkrieger/Prediger auf jeder zweiten Zelle, dazu 5 Fahrzeuge
## mit voller Technikerbesatzung (an Bord), Rammen und Bolzenwerfer 12 Zellen vor
## der Armee in einer Reihe im Abstand 6, Katapulte 12 Zellen dahinter. Der Gegner
## (200 Mann, gleicher Mix) steht 44 Zellen entfernt und greift nach 8 s per
## Angriffsbewegung an. Gelaende flach.
##
## Aufruf:
##   godot --headless -s res://tests/diag_vehicle_scenario.gd -- kind=flak reps=6
##   kind = siege | fireram | flak | none (ohne Fahrzeuge, Eichmass) | all
##   player = idle (Standard: eigene Armee steht, wie im Spiel ohne Befehl)
##          | attack (eigene Armee greift beim Gegnerstart ebenfalls an)
##   seconds = Abbruchzeit (Standard 180)

const TICK: float = 1.0 / 30.0
const BASE_SEED: int = 20261212
const GROUND_HEIGHT: float = 5.0
const PLAYER_OFFSET: int = 16
const ENEMY_OFFSET: int = 28
const ROW_SPACING: int = 6
const FRONT: int = 12
const REAR: int = 12

const WARRIOR_SCENE: PackedScene = preload("res://scenes/units/warrior.tscn")
const FIREWARRIOR_SCENE: PackedScene = preload("res://scenes/units/firewarrior.tscn")
const PREACHER_SCENE: PackedScene = preload("res://scenes/units/preacher.tscn")
const TECHNICIAN_SCENE: PackedScene = preload("res://scenes/units/technician.tscn")
const SIEGE_SCENE: PackedScene = preload("res://scenes/units/siege_engine.tscn")
const FIRERAM_SCENE: PackedScene = preload("res://scenes/units/fire_ram.tscn")
const FLAK_SCENE: PackedScene = preload("res://scenes/units/crossbow_flak.tscn")


var _row: String = ""
## capture=0: der Gegner besetzt leere Fahrzeuge nicht automatisch (Messung, wie viel
## die Uebernahme ausmacht; im Spiel ist Tribe.auto_recrew_vehicles an).
var _capture: bool = true


func _initialize() -> void:
	var args: Dictionary = _parse_args()
	var reps: int = int(args.get("reps", "6"))
	var seconds: float = float(args.get("seconds", "180"))
	var player: String = String(args.get("player", "idle"))
	var kind: String = String(args.get("kind", "all"))
	_row = String(args.get("row", ""))
	_capture = String(args.get("capture", "1")) != "0"
	var kinds: Array = ["none", "siege", "fireram", "flak"] if kind == "all" else [kind]
	for k in kinds:
		_run(k, reps, seconds, player)
	quit(0)


func _run(kind: String, reps: int, seconds: float, player: String) -> void:
	print("--- Fahrzeugszenario %s, eigene Armee %s, Reihe %s, %d Wiederholungen" % [
		kind, player, _row if _row != "" else "wie im Spiel", reps])
	var wins: Array[int] = [0, 0, 0]
	var sum: Dictionary = {}
	for rep in range(reps):
		var r: Dictionary = _fight(kind, BASE_SEED + rep * 7919, seconds, player, rep % 2 == 1, _row)
		wins[int(r["winner"]) + 1] += 1
		for key in r:
			if r[key] is float or r[key] is int:
				sum[key] = float(sum.get(key, 0.0)) + float(r[key])
		print("    Lauf %d: %s nach %.0f s, eigene %d Mann + %d Fahrzeuge, Gegner %d, Fahrzeuge: %s" % [
			rep + 1, ["unentschieden", "SIEG", "NIEDERLAGE"][int(r["winner"]) + 1],
			r["seconds"], r["left_army"], r["left_vehicles"], r["left_enemy"], r["vehicle_note"]])
	var n: float = float(reps)
	print("    Siege %d, Niederlagen %d, offen %d" % [wins[1], wins[2], wins[0]])
	print("    Ø übrig: eigene %.1f Mann + %.1f Fahrzeuge, Gegner %.1f von 200" % [
		sum["left_army"] / n, sum["left_vehicles"] / n, sum["left_enemy"] / n])
	print("    Ø Schaden der Fahrzeuge am Gegner %.0f HP (%.1f Tote), an eigenen %.0f HP (%.1f Tote)" % [
		sum["veh_foe_hp"] / n, sum["veh_foe_kills"] / n, sum["veh_own_hp"] / n, sum["veh_own_kills"] / n])
	print("    Ø Schaden übergelaufener Fahrzeuge an eigenen %.0f HP (%.1f Tote)" % [
		sum["captured_hp"] / n, sum["captured_kills"] / n])
	print("    Ø Schaden der Fußtruppen (eigene) am Gegner %.0f HP (%.1f Tote)" % [
		sum["army_foe_hp"] / n, sum["army_foe_kills"] / n])
	if kind == "flak":
		print("    Bolzenwerfer je Stück: Ø %.0f Schuss, %.1f s Lebenszeit, %.1f s im Kampf (Ziel), %.1f s nachladen, %.1f s fahrend mit Ziel" % [
			sum["shots"] / n / 5.0, sum["alive_s"] / n / 5.0, sum["attack_s"] / n / 5.0,
			sum["reload_s"] / n / 5.0, sum["chase_s"] / n / 5.0])
		print("    Bolzenwerfer je Stück: %.1f Zielwechsel, %.1f s ohne Feuerbesatzung, %.1f s untätig" % [
			sum["switches"] / n / 5.0, sum["crewless_s"] / n / 5.0, sum["idle_s"] / n / 5.0])
		var parts: Array[String] = []
		for key in sum:
			if String(key).begins_with("why_"):
				parts.append("%s %.1f s" % [String(key).substr(4), sum[key] / n / 5.0])
		print("    Zeit mit Ziel je Stück: " + ", ".join(parts))
		var sw: Array[String] = []
		var bo: Array[String] = []
		for key in sum:
			if String(key).begins_with("sw_"):
				sw.append("%s %.1f" % [String(key).substr(3), sum[key] / n / 5.0])
			elif String(key).begins_with("bolts_"):
				bo.append("%s Bolzen: %.1f" % [String(key).substr(6), sum[key] / n / 5.0])
		var ck: Array[String] = []
		for key in sum:
			if String(key).begins_with("ck_"):
				ck.append("%s %.1f" % [String(key).substr(3), sum[key] / n])
		print("    Getötete Techniker je Gefecht nach Täter: " + ", ".join(ck))
		print("    Ziel verlassen je Stück, weil: " + ", ".join(sw))
		print("    Bolzen aufs verlassene Ziel (Anzahl Ziele je Stück): " + ", ".join(bo))
		var shots: float = maxf(sum["shots"], 1.0)
		print("    Je Bolzen: %.1f HP am Gegner, %.1f HP an eigenen, %.3f Tote" % [
			sum["veh_foe_hp"] / shots, sum["veh_own_hp"] / shots, sum["veh_foe_kills"] / shots])
	print("")


func _fight(kind: String, rep_seed: int, seconds: float, player: String,
		enemy_first: bool, row: String = "") -> Dictionary:
	seed(rep_seed)
	var td: TerrainData = TerrainData.new()
	for vz in range(td.size + 1):
		for vx in range(td.size + 1):
			td.set_vertex_height(vx, vz, GROUND_HEIGHT)
	var nav: NavGrid = NavGrid.new(td)
	var tribes: Array[Tribe] = [Tribe.new(0), Tribe.new(1)]
	tribes[1].auto_recrew_vehicles = _capture
	var um: UnitManager = UnitManager.new()
	um.setup(td, nav, tribes)
	var commands: TribeCommands = TribeCommands.new()
	commands.setup(nav, null, um)

	var center: Vector2i = Vector2i(td.size / 2, td.size / 2)
	var player_anchor: Vector2i = center + Vector2i(-PLAYER_OFFSET, 0)
	var enemy_anchor: Vector2i = center + Vector2i(ENEMY_OFFSET, 0)
	var vehicles: Array[CrewedVehicle] = []
	if enemy_first:
		_spawn_army(um, nav, 1, enemy_anchor, 200)
	if kind != "none":
		var scene: PackedScene = SIEGE_SCENE
		var row_x: int = -REAR
		if kind == "fireram":
			scene = FIRERAM_SCENE
			row_x = FRONT
		elif kind == "flak":
			scene = FLAK_SCENE
			row_x = FRONT
		if row == "front":
			row_x = FRONT
		elif row == "rear":
			row_x = -REAR
		elif row.is_valid_int():
			row_x = int(row)
		for i in range(5):
			var cell: Vector2i = player_anchor + Vector2i(row_x, (i - 2) * ROW_SPACING)
			var v: CrewedVehicle = um.spawn_unit(scene, 0, nav.cell_to_world(cell)) as CrewedVehicle
			for c in range(v.max_crew):
				var t: Unit = um.spawn_unit(TECHNICIAN_SCENE, 0, v.position)
				t.order_crew(v)
				v.on_crew_boarded(t)
			vehicles.append(v)
	_spawn_army(um, nav, 0, player_anchor, 100)
	if not enemy_first:
		_spawn_army(um, nav, 1, enemy_anchor, 200)

	var army_ids: Dictionary = {}
	for u in tribes[0].units:
		if not (u is CrewedVehicle) and u.unit_kind() != &"technician":
			army_ids[u.get_instance_id()] = true

	var hits: Dictionary = {"veh_foe_hp": 0, "veh_foe_kills": 0, "veh_own_hp": 0,
		"veh_own_kills": 0, "army_foe_hp": 0, "army_foe_kills": 0,
		"captured_hp": 0, "captured_kills": 0}
	var veh_kinds: Array[StringName] = [&"siege", &"fireram", &"flak"]
	var igniter: Dictionary = {}
	var crew_killers: Dictionary = {}
	Unit.damage_probe = func(victim: Unit, amount: int, source) -> void:
		var vid: int = victim.get_instance_id()
		if amount <= 0:
			if source != null and is_instance_valid(source) and source is Unit:
				igniter[vid] = [(source as Unit).unit_kind(), (source as Unit).tribe_id]
			return
		var sk: StringName = &""
		var st: int = -1
		if source != null and is_instance_valid(source) and source is Unit:
			sk = (source as Unit).unit_kind()
			st = (source as Unit).tribe_id
		elif victim.is_burning() and igniter.has(vid):
			sk = igniter[vid][0]
			st = int(igniter[vid][1])
		if st == 1 and victim.tribe_id == 0 and victim.unit_kind() == &"technician" \
				and amount >= victim.health:
			crew_killers[sk] = int(crew_killers.get(sk, 0)) + 1
		if st == 1 and sk in veh_kinds and victim.tribe_id == 0:
			hits["captured_hp"] += mini(amount, maxi(victim.health, 0))
			hits["captured_kills"] += 1 if amount >= victim.health else 0
			return
		if st != 0:
			return
		var dealt: int = mini(amount, maxi(victim.health, 0))
		var kill: int = 1 if amount >= victim.health else 0
		if sk in veh_kinds:
			if victim.tribe_id == 0:
				hits["veh_own_hp"] += dealt
				hits["veh_own_kills"] += kill
			else:
				hits["veh_foe_hp"] += dealt
				hits["veh_foe_kills"] += kill
		elif victim.tribe_id != 0:
			hits["army_foe_hp"] += dealt
			hits["army_foe_kills"] += kill

	var ticks: int = int(seconds / TICK)
	var delay_ticks: int = int(Balance.VEHICLE_SCENARIO_ENEMY_DELAY / TICK)
	var decided_at: int = ticks
	var target: Vector3 = nav.cell_to_world(player_anchor)
	var prev_ammo: Dictionary = {}
	var shots: int = 0
	var alive_t: int = 0
	var attack_t: int = 0
	var reload_t: int = 0
	var chase_t: int = 0
	var death_s: Array[String] = []
	var dead_at: Dictionary = {}
	var why: Dictionary = {}
	var prev_target: Dictionary = {}
	var switches: int = 0
	var tgt_rec: Dictionary = {}
	var sw_why: Dictionary = {}
	var sw_shots: Dictionary = {}
	var crewless_t: int = 0
	var idle_t: int = 0
	for t in range(ticks):
		if t == delay_ticks:
			commands.order_move(_orderable(tribes[1]), target, false, true)
			if player == "attack":
				commands.order_move(_orderable(tribes[0]), nav.cell_to_world(enemy_anchor), false, true)
		um.tick_units(TICK)
		um._rebuild_grid()
		um._drain_path_queue()
		um._apply_separation(TICK)
		um._apply_combat_groups(TICK)
		um._apply_idle_regroup(TICK)
		um._tick_projectiles(TICK)
		for vi in range(vehicles.size()):
			var v: CrewedVehicle = vehicles[vi]
			if not is_instance_valid(v) or v.state == Unit.State.DEAD:
				if not dead_at.has(vi):
					dead_at[vi] = true
					death_s.append("%.0f" % (t * TICK))
				continue
			if v is CrossbowFlak:
				var f: CrossbowFlak = v as CrossbowFlak
				var id: int = f.get_instance_id()
				var pa: int = int(prev_ammo.get(id, f.ammo))
				var fired: int = maxi(pa - f.ammo, 0)
				prev_ammo[id] = f.ammo
				if f.tribe_id != 0:
					continue   # uebergelaufen: zaehlt nicht mehr fuer die eigene Seite
				shots += fired
				# Zielwechsel: Grund beim Verlassen des alten Ziels, Bolzen je Ziel.
				var cur: Unit = f.attack_target if f.state == Unit.State.ATTACK \
					and is_instance_valid(f.attack_target) else null
				var rec: Array = tgt_rec.get(id, [null, 0, f])
				if rec[0] != null and rec[0] != cur:
					var old_t = rec[0]
					var why_sw: String = "lebt, in Reichweite"
					if not is_instance_valid(old_t) or old_t.state == Unit.State.DEAD:
						why_sw = "tot"
					elif old_t.tribe_id == 0:
						why_sw = "uebergelaufen"
					elif f.reach_dist_to(old_t) > Balance.FLAK_FIRE_RANGE:
						why_sw = "ausser Reichweite"
					elif f.too_close(old_t.position):
						why_sw = "zu nah"
					if cur == null:
						why_sw += " (kein Ziel danach)"
					sw_why[why_sw] = int(sw_why.get(why_sw, 0)) + 1
					var bucket: String = "0" if int(rec[1]) == 0 else ("1-3" if int(rec[1]) <= 3 else ("4-9" if int(rec[1]) <= 9 else "10+"))
					sw_shots[bucket] = int(sw_shots.get(bucket, 0)) + 1
					rec = [null, 0, f]
				if cur != null and rec[0] == null:
					rec = [cur, 0, f]
				rec[1] = int(rec[1]) + fired
				tgt_rec[id] = rec
				alive_t += 1
				if f.active_crew_count() < CrossbowFlak.MIN_FIRE_CREW:
					crewless_t += 1
				elif f.state == Unit.State.IDLE:
					idle_t += 1
				if f.state == Unit.State.ATTACK and is_instance_valid(f.attack_target):
					var tg: Unit = f.attack_target
					if prev_target.get(id, null) != tg:
						switches += 1
						prev_target[id] = tg
					var reason: String = "schiesst/Takt"
					var reach: float = Balance.FLAK_CLOSE_IN_RANGE if f._closing_in else Balance.FLAK_FIRE_RANGE
					if f.active_crew_count() < CrossbowFlak.MIN_FIRE_CREW:
						reason = "zu wenig Besatzung"
					elif f.reach_dist_to(tg) > reach:
						reason = "faehrt heran"
					elif not f._line_ok:
						reason = "Linie blockiert"
					elif f.mode != CrossbowFlak.Mode.DEPLOYED:
						reason = "abstellen/aufnehmen"
					elif f.is_reloading():
						reason = "nachladen"
					elif f._track_time < Balance.SIEGE_LEAD_MIN_TRACK:
						reason = "Vorhalt messen"
					elif not f._aimed_at(f._lead_aim(tg)):
						reason = "dreht"
					why[reason] = int(why.get(reason, 0)) + 1
				if f.state == Unit.State.ATTACK:
					attack_t += 1
					if f.mode != CrossbowFlak.Mode.DEPLOYED:
						chase_t += 1
				if f.is_reloading():
					reload_t += 1
		if t % 30 == 29:
			if _fighting(tribes[0]) <= 0 or _fighting(tribes[1]) <= 0:
				decided_at = t + 1
				break
	Unit.damage_probe = Callable()

	var left_army: int = 0
	var left_vehicles: int = 0
	for u in tribes[0].units:
		if not is_instance_valid(u) or u.state == Unit.State.DEAD:
			continue
		if army_ids.has(u.get_instance_id()):
			left_army += 1
	for v in vehicles:
		if is_instance_valid(v) and v.state != Unit.State.DEAD and v.tribe_id == 0:
			left_vehicles += 1
	var left_enemy: int = _fighting(tribes[1])
	var res: Dictionary = hits.duplicate()
	res["seconds"] = float(decided_at) * TICK
	res["left_army"] = left_army
	res["left_vehicles"] = left_vehicles
	res["left_enemy"] = left_enemy
	res["shots"] = shots
	res["alive_s"] = alive_t * TICK
	res["attack_s"] = attack_t * TICK
	res["reload_s"] = reload_t * TICK
	res["chase_s"] = chase_t * TICK
	res["switches"] = switches
	for k in crew_killers:
		res["ck_" + String(k)] = crew_killers[k]
	for k in sw_why:
		res["sw_" + k] = sw_why[k]
	for k in sw_shots:
		res["bolts_" + k] = sw_shots[k]
	res["crewless_s"] = crewless_t * TICK
	res["idle_s"] = idle_t * TICK
	for k in why:
		res["why_" + k] = why[k] * TICK
	var crew_note: Array[String] = []
	for v in vehicles:
		if is_instance_valid(v) and v.state != Unit.State.DEAD:
			crew_note.append("S%d/%d" % [v.tribe_id, v.active_crew_count()])
	res["vehicle_note"] = str(res.get("vehicle_note", "")) + " | Stamm/Besatzung " + " ".join(crew_note)
	var _vn: String = ("zerstört bei " + ", ".join(death_s) + " s") if not death_s.is_empty() else "keins zerstört"
	res["vehicle_note"] = _vn + str(res["vehicle_note"])
	var fa: int = _fighting(tribes[0])
	res["winner"] = 0 if fa > 0 and left_enemy <= 0 else (1 if left_enemy > 0 and fa <= 0 else -1)
	commands.free()
	um.free()
	return res


func _orderable(tribe: Tribe) -> Array[Unit]:
	var out: Array[Unit] = []
	for u in tribe.units:
		if is_instance_valid(u) and u.state != Unit.State.DEAD and u.state != Unit.State.CREW:
			out.append(u)
	return out


func _fighting(tribe: Tribe) -> int:
	var total: int = 0
	for u in tribe.units:
		if is_instance_valid(u) and u.state != Unit.State.DEAD and not (u is CrewedVehicle):
			total += 1
	return total


## Wie Main._spawn_chamber_army: Krieger/Feuerkrieger/Prediger im Wechsel, jede
## zweite Zelle (Schachbrett) in Ringen um den Anker.
func _spawn_army(um: UnitManager, nav: NavGrid, tribe_id: int, center: Vector2i, count: int) -> void:
	var kinds: Array = [WARRIOR_SCENE, FIREWARRIOR_SCENE, PREACHER_SCENE]
	var spawned: int = 0
	for radius in range(0, 60):
		for cell in AIController.ring_cells(center, radius):
			if spawned >= count:
				return
			if not nav.is_cell_walkable(cell) or (cell.x + cell.y) % 2 != 0:
				continue
			if um.spawn_unit(kinds[spawned % kinds.size()], tribe_id, nav.cell_to_world(cell)) != null:
				spawned += 1


func _parse_args() -> Dictionary:
	var out: Dictionary = {}
	for arg in OS.get_cmdline_user_args():
		var parts: PackedStringArray = String(arg).split("=", true, 1)
		if parts.size() == 2:
			out[parts[0]] = parts[1]
	return out
