extends SceneTree

## Diagnose: Mission I.1 "Gejagt" von einem einfachen Bot durchgespielt (2026-12-20).
## Kein test_-Praefix, laeuft nicht in der Suite; urteilt nicht, liefert Zahlen: wie
## lange die Abschnitte dauern, wie tief das Leben der Woelfin faellt, ob sie durchkommt.
##
##   godot --headless -s res://tests/diag_mission_wolf1.gd -- seed=1 route=trail
##   ... -- route=road        (durch den Holzweg am Hornposten vorbei statt Wildwechsel)
##   ... -- stand=1           (stellt sich dem Jagdtrupp am Bau, statt zu fliehen)
##   ... -- lumber=0          (laesst die Holzfaellerhuette stehen)
##   ... -- gate=1            (greift durchs Tor an statt ueber den hinteren Steig)
##
## Der Bot spielt wie ein vorsichtiger Spieler: Bewaffnete in der Naehe zuerst, sonst
## das Gebaeude stuermen; faellt ihr Leben unter RETREAT, laeuft sie zum letzten
## sicheren Punkt und wartet, bis sie wieder bei RESUME ist.

const GameStateScript: GDScript = preload("res://scripts/core/game_state.gd")
const TICK: float = 1.0 / 30.0
const MAX_TIME: float = 1500.0
const RETREAT: float = 0.45
const RESUME: float = 0.9
const FIGHT_RADIUS: float = 12.0
const ARRIVE: float = 4.0

var d: MissionDirector
var m: MissionWolf1
var tc: TribeCommands
var tribes: Array[Tribe]
var wolf: Unit
var safe: Vector3
var retreating: bool = false
var min_health: int = 9999
var retreats: int = 0
var plan: Array = []          # [{"go": Vector3} | {"raid": Building} | {"clear": true} | {"safe": Vector3}]
var marks: Array[String] = []
var _order_cooldown: float = 0.0
var damage_by: Dictionary = {}
var am: Node   # AnimalManager, loaded late: it needs the autoloads


func _initialize() -> void:
	var seed_value: int = 1
	var route: String = "trail"
	var stand: bool = false
	var with_lumber: bool = true
	var gate: bool = false
	for a in OS.get_cmdline_user_args():
		if a.begins_with("seed="): seed_value = int(a.trim_prefix("seed="))
		elif a.begins_with("route="): route = a.trim_prefix("route=")
		elif a.begins_with("stand="): stand = a.trim_prefix("stand=") != "0"
		elif a.begins_with("lumber="): with_lumber = a.trim_prefix("lumber=") != "0"
		elif a.begins_with("gate="): gate = a.trim_prefix("gate=") != "0"
	seed(seed_value)
	var td: TerrainData = MapGenerator.create_terrain(WorldDornwildnis.MAP_ID, 1337)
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
	var animal_script: GDScript = load("res://scripts/core/animal_manager.gd")
	am = animal_script.new(); am.setup(td, nav, um, bm, tm, seed_value); root.add_child(am)
	am.set_physics_process(false)
	var gs: Node = GameStateScript.new()
	gs.tribes = tribes
	gs.start_win_tracking()
	for t in tribes:
		t.set_spells(Spell.create_player_set())
	m = MissionWolf1.new()
	d = MissionDirector.new()
	d.setup(m, td, nav, tribes, um, bm, tc, gs, tm)
	d.build()
	am.spawn_herds(animal_script.herd_count(td, WorldLook.for_map(WorldDornwildnis.MAP_ID).animal_density))
	d.start()
	wolf = tribes[0].shaman
	Unit.damage_probe = func(hit: Unit, amount: int, attacker: Variant) -> void:
		if hit != wolf:
			return
		var who: String = "?"
		if attacker != null and is_instance_valid(attacker) and attacker is Unit:
			who = String((attacker as Unit).unit_kind())
			if attacker in m.hunters:
				who += " (Jagdtrupp)"
			elif attacker in m.village_guard:
				who += " (Dorfwache)"
		damage_by[who] = int(damage_by.get(who, 0)) + amount
	var s: Dictionary = m.sites
	safe = d.cell_pos(s["den"])

	# The bot's plan.
	if stand:
		plan.append({"clear": true})
	if route == "road":
		plan.append({"go": d.cell_pos(s["road_south"])})
		plan.append({"go": d.cell_pos(s["road_north"])})
	else:
		plan.append({"go": d.cell_pos(s["trail_south"])})
		plan.append({"go": d.cell_pos(s["trail_north"])})
		plan.append({"safe": d.cell_pos(s["trail_north"])})
	if with_lumber:
		plan.append({"raid": m.lumber})
	if gate:
		plan.append({"safe": d.cell_pos(s["camp"])})
		plan.append({"go": d.cell_pos(s["gate_foot"])})
		for tower in m.gate_towers:
			plan.append({"raid": tower})
		plan.append({"raid": m.hall})
	else:
		plan.append({"go": d.cell_pos(s["back_foot"])})
		plan.append({"safe": d.cell_pos(s["back_foot"])})
		plan.append({"go": d.cell_pos(s["back_top"])})
		plan.append({"raid": m.hall})
		for tower in m.gate_towers:
			plan.append({"raid": tower})
	plan.append({"guards": true})
	plan.append({"totem": true})

	print("Mission I.1, Seed %d, Weg %s, Stand %s, Huette %s, Tor %s" % [
		seed_value, route, stand, with_lumber, gate])
	var t: float = 0.0
	var last_phase: int = -1
	var step: int = 0
	while t < MAX_TIME and not gs.match_over:
		um.tick_units(TICK)
		um.tick(TICK); bm.tick(TICK); tm.tick(TICK); am.tick(TICK)
		for tribe in tribes: tribe.tick(TICK)
		d.tick(TICK)
		d.advance(TICK)
		gs.check_defeats()
		t += TICK
		if int(m.phase) != last_phase:
			last_phase = int(m.phase)
			_mark(t, "Phase %s" % MissionWolf1.Phase.keys()[last_phase])
		if MissionDirector.is_alive(wolf):
			min_health = mini(min_health, wolf.health)
			if m.phase != MissionWolf1.Phase.INTRO and not d.in_cutscene():
				_order_cooldown -= TICK
				if _order_cooldown <= 0.0:
					_order_cooldown = 0.5
					step = _bot(step, t)
	_mark(t, "Ende: %s" % ("SIEG" if d.result == 1 else ("Woelfin tot" if not MissionDirector.is_alive(wolf) else "Zeit um")))
	for line in marks:
		print("  " + line)
	print("  tiefstes Leben %d / %d, Rueckzuege %d, Nachschub %d, Gegner gefallen %d" % [
		min_health, wolf.max_health if is_instance_valid(wolf) else 0, retreats,
		m.reinforcements, tribes[1].units_lost])
	print("  Schaden an ihr: %s" % [damage_by])
	var goals: Array[String] = []
	for o in d.objectives:
		goals.append(MissionHud.goal_text(o))
	print("  Ziele: " + " | ".join(goals))
	am.free()
	quit(0)


func _mark(t: float, text: String) -> void:
	marks.append("%6.1f s  %s  (Leben %d)" % [t, text,
		wolf.health if MissionDirector.is_alive(wolf) else 0])


func _nearest_armed(radius: float) -> Unit:
	var best: Unit = null
	var best_d: float = radius
	for u in tribes[1].units:
		if not MissionDirector.is_alive(u) or not u.is_targetable() or u.unit_kind() == &"brave":
			continue
		var dist: float = MissionDirector.flat_distance(u.position, wolf.position)
		if dist <= best_d:
			best = u
			best_d = dist
	return best


func _bot(step: int, t: float) -> int:
	var frac: float = float(wolf.health) / float(wolf.max_health)
	var me: Array[Unit] = [wolf]
	if m.phase == MissionWolf1.Phase.HUNGER or m.phase == MissionWolf1.Phase.SECOND:
		if wolf.hunt_animal != m.quarry:
			tc.order_attack_animal(me, m.quarry)
		return step
	if retreating:
		if frac >= RESUME:
			retreating = false
			_mark(t, "erholt, weiter")
		else:
			if wolf.state == Unit.State.RAID:
				return step   # inside a building she is safe and heals
			if MissionDirector.flat_distance(wolf.position, safe) > ARRIVE:
				tc.order_move(me, safe)
			return step
	elif frac < RETREAT and wolf.state != Unit.State.RAID:
		retreating = true
		retreats += 1
		_mark(t, "Rueckzug")
		tc.order_move(me, safe)
		return step
	if wolf.state == Unit.State.RAID:
		return step
	if step >= plan.size():
		return step
	var item: Dictionary = plan[step]
	if item.has("safe"):
		safe = item["safe"]
		return step + 1
	if item.has("go"):
		if MissionDirector.flat_distance(wolf.position, item["go"]) <= ARRIVE:
			_mark(t, "Wegpunkt %d erreicht" % step)
			return step + 1
		if wolf.state != Unit.State.MOVE:
			tc.order_move(me, item["go"])
		return step
	# Everything else fights: armed enemies nearby first.
	var foe: Unit = _nearest_armed(FIGHT_RADIUS)
	if item.has("clear"):
		foe = _nearest_armed(60.0)
		if foe == null:
			_mark(t, "Jagdtrupp geschlagen")
			return step + 1
	if foe != null:
		if wolf.state != Unit.State.ATTACK:
			tc.order_attack(me, foe)
		return step
	if item.has("raid"):
		var b: Building = item["raid"]
		if not MissionDirector.stands(b):
			_mark(t, "%s gefallen" % b.display_name())
			return step + 1
		if wolf.state != Unit.State.ATTACK:
			tc.order_attack_building(me, b)
		return step
	if item.has("guards"):
		var left: Array[Unit] = MissionDirector.living(m.village_guard)
		if left.is_empty():
			_mark(t, "Dorf bewaffnetenfrei")
			return step + 1
		var target: Unit = left[0]
		if target.is_targetable():
			if wolf.state != Unit.State.ATTACK:
				tc.order_attack(me, target)
		elif wolf.state != Unit.State.MOVE:
			tc.order_move(me, target.position)
		return step
	if item.has("totem"):
		if m.phase == MissionWolf1.Phase.DONE:
			return step + 1
		if wolf.state != Unit.State.MOVE and MissionDirector.stands(m.totem):
			tc.order_move(me, m.totem.center_world() + Vector3(3, 0, 3))
		return step
	return step + 1
