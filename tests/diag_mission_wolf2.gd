extends SceneTree

## Diagnose: Mission I.2 "Funkenflug" von einem einfachen Bot gespielt (2026-12-22). Kein
## test_-Praefix, laeuft nicht in der Suite; urteilt nicht, liefert Zahlen: Dauer der
## Abschnitte, Verluste, tiefstes Leben der Woelfin, Zahl der Geretteten.
##
##   godot --headless -s res://tests/diag_mission_wolf2.gd -- seed=1
##   ... -- barracks=0     (laesst die Kaserne links liegen)
##
## Der Bot zieht mit allen Anhaengern los, wirft Feuerbaelle auf Kaefige, Katapulte und
## Wachen, reisst den Turm auf dem Huegel ein und wartet bei wenig Leben auf Heilung.

const GameStateScript: GDScript = preload("res://scripts/core/game_state.gd")
const TICK: float = 1.0 / 20.0
const MAX_TIME: float = 1500.0
const FOE_RADIUS: float = 13.0

var d: MissionDirector
var m: MissionWolf2
var tc: TribeCommands
var tribes: Array[Tribe]
var plan: Array = []
var marks: Array[String] = []
var low: int = 9999
var casts: int = 0
var most: int = 0
var _was: int = 0
var _resting: bool = false
var damage_by: Dictionary = {}
var _doing: String = ""
var _left: Array[String] = []


func _initialize() -> void:
	var seed_value: int = 1
	var with_barracks: bool = true
	for a in OS.get_cmdline_user_args():
		if a.begins_with("seed="): seed_value = int(a.trim_prefix("seed="))
		elif a.begins_with("barracks="): with_barracks = a.trim_prefix("barracks=") != "0"
	seed(seed_value)
	var td: TerrainData = MapGenerator.create_terrain(WorldSpanwelt.MAP_ID, 1337)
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
	var ctx: SpellContext = SpellContext.new()
	ctx.terrain_data = td; ctx.nav_grid = nav; ctx.unit_manager = um
	ctx.building_manager = bm; ctx.tree_manager = tm; ctx.wood_pile_manager = wpm
	tc.spell_context = ctx
	var gs: Node = GameStateScript.new()
	gs.tribes = tribes
	gs.start_win_tracking()
	m = MissionWolf2.new()
	d = MissionDirector.new()
	d.setup(m, td, nav, tribes, um, bm, tc, gs, tm)
	d.build()
	d.start()
	d.skip_cutscene()
	Unit.damage_probe = func(hit: Unit, amount: int, attacker: Variant) -> void:
		if hit != tribes[0].shaman:
			return
		var who: String = "?"
		if attacker is Unit and is_instance_valid(attacker):
			who = String((attacker as Unit).unit_kind())
			for i in range(m.patrols.size()):
				if attacker in m.patrols[i]:
					who += " (Streife %d)" % i
			if attacker in m.pursuers:
				who += " (Verfolger)"
		damage_by[who] = int(damage_by.get(who, 0)) + amount
	plan.append({"cage": 0})
	if with_barracks:
		plan.append({"barracks": true})
	plan.append_array([{"siege": 0}, {"cage": 1}, {"tower": true}, {"cage": 2}, {"siege": 1},
		{"cage": 3}, {"stone": true}])
	var t: float = 0.0
	var step: int = 0
	var cooldown: float = 0.0
	var clock: int = Time.get_ticks_msec()
	while t < MAX_TIME and not gs.match_over and Time.get_ticks_msec() - clock < 75000:
		um.tick_units(TICK)
		um.tick(TICK); bm.tick(TICK); tm.tick(TICK)
		for tribe in tribes: tribe.tick(TICK)
		d.tick(TICK)
		d.advance(TICK)
		gs.check_defeats()
		t += TICK
		var wolf: Unit = d.shaman()
		if m.phase == MissionWolf2.Phase.DONE and m.saved > 0 and _left.is_empty():
			for u in m.followers():
				_left.append("%s %.0f m" % [Unit.State.keys()[u.state],
					MissionDirector.flat_distance(u.position, m.stone_pos)])
				if u.state == Unit.State.IDLE:
					var c: Vector2i = nav.world_to_cell(u.position)
					_left.append("[%s Zelle %s begehbar %s, Weg %d, Kaefig %s, nimmt Befehle %s]" % [u.unit_kind(), c,
						nav.is_cell_walkable(c), nav.find_path(u.position, m.stone_pos).size(),
						m.sites["cage_4"], u.can_take_orders()])
		if wolf == null or m.phase == MissionWolf2.Phase.DONE:
			continue
		low = mini(low, wolf.health)
		most = maxi(most, m.followers().size())
		cooldown -= TICK
		if cooldown <= 0.0 and step < plan.size():
			cooldown = 0.5
			if _bot(plan[step], wolf):
				_mark(t, "fertig: %s" % str(plan[step]))
				step += 1
	_mark(t, "Ende: %s" % ("SIEG" if d.result == 1 else ("Niederlage" if gs.match_over else "Zeit um")))
	print("Mission I.2, Seed %d, Kaserne %s" % [seed_value, with_barracks])
	for line in marks:
		print("  " + line)
	print("  tiefstes Leben %d, Feuerbaelle %d, meiste Anhaenger %d, eigene Verluste %d, Gegner gefallen %d" % [
		low, casts, most, tribes[0].units_lost, tribes[1].units_lost])
	print("  Schaden an ihr: %s; zuletzt: %s" % [damage_by, _doing])
	print("  am Stein: %s" % [_left])
	print("  %s, Mitnahme %s" % [m.victory_text(), m.carry_over()])
	quit(0)


func _mark(t: float, text: String) -> void:
	var wolf: Unit = d.shaman()
	marks.append("%6.1f s  %s  (Leben %d, Anhaenger %d)" % [t, text,
		wolf.health if wolf != null else 0, m.followers().size()])


func _foe(from: Vector3, radius: float) -> Unit:
	var best: Unit = null
	for u in tribes[1].units:
		if MissionDirector.is_alive(u) and u.is_targetable() and not (u is CrewedVehicle) \
				and not u.siege_boarded:
			var dist: float = MissionDirector.flat_distance(u.position, from)
			if dist <= radius:
				radius = dist
				best = u
	return best


func _everybody(wolf: Unit) -> Array[Unit]:
	var out: Array[Unit] = m.followers()
	out.append(wolf)
	return out


## One decision; true = this item is done.
func _bot(item: Dictionary, wolf: Unit) -> bool:
	if wolf.state == Unit.State.CAST:
		return false
	var charges: int = d.player.get_spell(&"fireball").charges
	casts += maxi(_was - charges, 0)
	_was = charges
	var crowd: Array[Unit] = _everybody(wolf)
	# A fight first: everybody on the nearest enemy, a fireball if one is to spare.
	var foe: Unit = _foe(wolf.position, FOE_RADIUS)
	_doing = "%s, Gegner %s, Ladungen %d" % [item, "-" if foe == null else "%s %s bei %s, Woelfin %s %s" % [
		foe.unit_kind(), Unit.State.keys()[foe.state], foe.position.round(), Unit.State.keys()[wolf.state],
		wolf.position.round()], charges]
	if foe != null:
		var frac: float = float(wolf.health) / float(wolf.max_health)
		var near: float = MissionDirector.flat_distance(foe.position, wolf.position)
		if frac < 0.45 and near < 9.0 and m.followers().size() > 1:
			var away: Vector3 = (wolf.position - foe.position).normalized() * 9.0
			tc.order_move([wolf] as Array[Unit], wolf.position + away)
		elif charges > 0 and tc.cast_spell(d.player, &"fireball", foe.position, foe):
			pass
		elif frac > 0.6 and wolf.state != Unit.State.ATTACK:
			tc.order_attack([wolf] as Array[Unit], foe)
		var idle: Array[Unit] = []
		for u in m.followers():
			if u.state == Unit.State.IDLE or u.state == Unit.State.MOVE:
				idle.append(u)
		tc.order_attack(idle, foe)
		return false
	# Then wait until she is well again and has fireballs in store.
	if _resting or float(wolf.health) < 0.6 * float(wolf.max_health):
		_resting = float(wolf.health) < 0.9 * float(wolf.max_health)
		_leave_the_range(crowd, wolf)
		return false
	if m._open_cages > 0 and charges < 3 and not item.has("stone") and not item.has("tower"):
		_leave_the_range(crowd, wolf)
		return false
	if item.has("cage"):
		var cage: PrisonCage = m.cages[item["cage"]] if is_instance_valid(m.cages[item["cage"]]) else null
		if cage == null or cage.is_open:
			return true
		return _burn(cage.center_world(), null, wolf, crowd, charges)
	if item.has("siege"):
		var siege: Variant = m.catapults[item["siege"]]
		if not MissionDirector.is_alive(siege) or siege._vehicle_burn > 0.0:
			return true
		return _burn(siege.position, siege, wolf, crowd, charges)
	if item.has("tower"):
		if not MissionDirector.stands(m.tower):
			return true
		if wolf.state != Unit.State.ATTACK and wolf.state != Unit.State.RAID:
			tc.order_attack_building(crowd, m.tower)
		return false
	if item.has("barracks"):
		if not MissionDirector.stands(m.barracks):
			return true
		if m.barracks.tribe_id != 0:
			_go(crowd, m.barracks.center_world() + Vector3(0.0, 0.0, 9.0))
			return false
		var braves: Array[Unit] = []
		for u in m.followers():
			if u.unit_kind() == &"brave" and u.state != Unit.State.TRAIN and u.in_world:
				braves.append(u)
		if not braves.is_empty() and m.barracks.has_queue_room():
			tc.order_train(m.barracks, braves)
		return m.barracks.queue_load() == 0 and braves.is_empty()
	if item.has("stone"):
		if m.phase != MissionWolf2.Phase.STONE:
			return false
		_go(crowd, m.stone_pos + Vector3(2.5, 0.0, 2.5))
	return false


## Nobody rests where a catapult can hit them.
func _leave_the_range(crowd: Array[Unit], wolf: Unit) -> void:
	for siege in m.catapults:
		if MissionDirector.is_alive(siege) \
				and MissionDirector.flat_distance(siege.position, wolf.position) < 22.0:
			_go(crowd, siege.position + (wolf.position - siege.position).normalized() * 26.0)


func _go(crowd: Array[Unit], to: Vector3) -> void:
	var idle: Array[Unit] = []
	for u in crowd:
		if u.state == Unit.State.IDLE and MissionDirector.flat_distance(u.position, to) > 5.0:
			idle.append(u)
	if not idle.is_empty():
		tc.order_move(idle, to)


func _burn(at: Vector3, target: Unit, wolf: Unit, crowd: Array[Unit], charges: int) -> bool:
	var dist: float = MissionDirector.flat_distance(wolf.position, at)
	if dist > 14.0:
		_go(crowd, at + (wolf.position - at).normalized() * 9.0)
	elif charges > 0:
		tc.cast_spell(d.player, &"fireball", at, target)
	return false
