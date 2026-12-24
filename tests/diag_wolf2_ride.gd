extends SceneTree

## Diagnose: Kaefigfahrt in der Eroeffnung von Mission I.2 (Nutzermeldung 2026-12-23).
## Misst je Tick, solange der Wagen rollt: Abstand jedes Bewachers zu seinem Platz am
## Wagen, Rueckwaertsschritte, Haltungswechsel (Laufen/Stehen/Rollen) und wer sonst im Wagen
## oder in den Bewachern steht. Kein test_-Praefix, laeuft nicht in der Suite.
##
##   godot --headless -s res://tests/diag_wolf2_ride.gd [-- vorlauf=<Sekunden>]

const TICK: float = 1.0 / 30.0
const WAGON_HALF: Vector2 = Vector2(1.15, 1.6)   # x = quer, y = laengs


func _initialize() -> void:
	seed(TestBase.TEST_SEED)
	var t: Object = load("res://tests/test_mission_wolf2.gd").new()
	var w: Dictionary = t._make_world()
	var d: MissionDirector = w.d
	var m: MissionWolf2 = w.m
	# vorlauf=<s>: the workers stand elsewhere when the ride begins.
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("vorlauf="):
			t._sim(w, float(arg.get_slice("=", 1)))
	d.start()
	var legs: Array = []
	var leg: Dictionary = {}
	var last: Array[Vector3] = []
	var last_state: Array[int] = []
	var time: float = 0.0
	var was_at: float = -1.0
	var carrier_moves: Dictionary = {}
	while d.in_cutscene() and time < 200.0:
		w.um.tick_units(TICK)
		w.um.tick(TICK)
		w.bm.tick(TICK)
		d.tick(TICK)
		d.advance(TICK)
		time += TICK
		var wagon: CageWagon = m.wagon
		if not wagon.rolling:
			was_at = -1.0
			continue
		if OS.get_cmdline_user_args().has("verbose") and int(time * 30.0) % 10 == 0:
			var near: Array = []
			for u in m.carriers:
				var r: Vector3 = u.position - wagon.position
				if r.length() < 20.0:
					near.append("%s(%.1f|%.1f)" % [Unit.State.keys()[u.state][0],
						r.dot(Vector3(wagon.front().z, 0.0, -wagon.front().x)), r.dot(wagon.front())])
			var offs: Array = []
			for i in range(6):
				offs.append("%.1f" % MissionDirector.flat_distance(m.escort[i].position, m._escort_spot(i)))
			print("%.1f m  Traeger quer|laengs %s  Bewacher %s" % [wagon.travelled, " ".join(near), " ".join(offs)])
		if was_at < 0.0 or wagon.travelled < was_at or wagon.travelled > was_at + 1.0:
			leg = {"from": wagon.travelled, "t": time, "max": 0.0, "sum": 0.0, "n": 0,
				"back": 0, "still": 0, "flips": 0, "roll": 0, "hit": {}, "inside": {}, "carrier_flips": {}, "jostle": {}}
			legs.append(leg)
			last.clear()
		was_at = wagon.travelled
		leg["to"] = wagon.travelled
		leg["secs"] = time - float(leg.t)
		var front: Vector3 = wagon.front()
		var worst: float = 0.0
		for i in range(m.escort.size()):
			var u: Unit = m.escort[i]
			var off: float = MissionDirector.flat_distance(u.position, m._escort_spot(i))
			worst = maxf(worst, off)
			leg.sum += off
			leg.n += 1
			if last.size() == m.escort.size():
				var along: float = (u.position - last[i]).dot(front)
				if along < -0.005: leg.back += 1
				elif along < 0.02: leg.still += 1
				if u.state != last_state[i]: leg.flips += 1
			if u.state == Unit.State.ROLL: leg.roll += 1
		leg.max = maxf(leg.max, worst)
		leg["end"] = worst
		last.clear()
		last_state.clear()
		for u in m.escort:
			last.append(u.position)
			last_state.append(u.state)
		for i in range(m.escort.size()):
			var r: Vector3 = m.escort[i].position - wagon.position
			if absf(r.dot(Vector3(front.z, 0.0, -front.x))) < 0.95 and absf(r.dot(front)) < 1.3:
				leg.inside[i] = int(leg.inside.get(i, 0)) + 1
		for u in m.carriers:
			var id: int = u.get_instance_id()
			var moves: bool = u.state == Unit.State.MOVE
			if carrier_moves.get(id, moves) != moves:
				leg.carrier_flips[id] = int(leg.carrier_flips.get(id, 0)) + 1
				if OS.get_cmdline_user_args().has("traeger"):
					var r: Vector3 = u.position - wagon.position
					print("t=%.1f Traeger %d %s quer %.1f laengs %.1f schaut=%s bei %s" % [time, m.carriers.find(u),
						"los" if moves else "halt", r.dot(Vector3(front.z, 0.0, -front.x)), r.dot(front),
						m._watching.has(id), u.position.snapped(Vector3.ONE * 0.1)])
			carrier_moves[id] = moves
		for u in w.um.units:
			if u in m.escort or u.state == Unit.State.DEAD:
				continue
			var rel: Vector3 = u.position - wagon.position
			var x: float = absf(rel.dot(Vector3(front.z, 0.0, -front.x)))
			var z: float = absf(rel.dot(front))
			if x < WAGON_HALF.x and z < WAGON_HALF.y:
				leg.hit[u.get_instance_id()] = int(leg.hit.get(u.get_instance_id(), 0)) + 1
			for e in m.escort:
				if MissionDirector.flat_distance(e.position, u.position) < 0.5:
					leg.jostle[u.get_instance_id()] = int(leg.jostle.get(u.get_instance_id(), 0)) + 1
	print("Eroeffnung %.0f s" % time)
	for l in legs:
		print("Fahrt %.0f..%.0f m in %.1f s: Abstand zum Platz im Mittel %.2f, hoechstens %.2f, am Ende %.2f m" % [
			l.from, l.to, l.secs, l.sum / maxf(l.n, 1), l.max, l.end])
		print("  von %d Schritten rueckwaerts %d, stehend %d; Haltungswechsel %d, Ticks im Rollen %d" % [
			l.n, l.back, l.still, l.flips, l.roll])
		print("  Bewacher im Wagen (Ticks): %s; Anhalten/Loslaufen je Traeger: %s" % [
			str(l.inside), str(l.carrier_flips.values())])
		print("  im Wagen: %d Einheiten, %s Ticks; in Bewachern: %d Einheiten" % [
			l.hit.size(), str(l.hit.values()), l.jostle.size()])
	t._free_world(w)
	quit()
