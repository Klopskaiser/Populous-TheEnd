extends SceneTree

## Diagnose einer vollen KI-gegen-KI-Partie (2026-11-22, KI-Persoenlichkeiten):
## vier KIs mit ZAUBERN auf einer echten Karte, Zwischenstand alle `report`
## Sekunden — Bevoelkerung, Huetten (mit Ausbaustufen), Lager, Tuerme, Werkstaetten,
## Fahrzeuge, Armee, Zustand und die Zauber JE STAMM. KEIN test_-Praefix, laeuft also
## nicht in der Suite; urteilt nicht, liefert Zahlen.
##
##   godot --headless -s res://tests/diag_ai_match.gd -- map=island sim=1200 report=300
##   ... -- tribes=2   (Duell bis zur Entscheidung oder zum Zeitlimit)
##   ... -- personalities=aggressive,economic,defensive,economic seed=7
##   ... -- shamans=werewolf,harpy,fox_mage,lamia   (Phase 10n, sonst klassisch)
##   ... -- animals=0   (ohne Tiere; seit 2026-12-21 wie im Skirmish mit Tieren und KI-Jagd)
##   ... -- flora=0   (ohne Farne und Dornbüsche der Karte; seit 2026-12-22 wie im Skirmish mit)
##   ... -- weather=storm   (Wetter: sunny, fog, rain, storm, changeable; ohne Angabe keins)
##   ... -- stack=1   (Baumzauber einzeln statt gestapelt)
##   ... -- peace=1   (keine Angriffe: vergleicht nur das Wachstum)
##   ... -- fog=0   (ohne Nebel des Krieges; seit 2026-12-20 wie im Skirmish mit Nebel)
##
## Startbedingungen wie main.gd._setup_skirmish_base (Platz, Schamanin, 1 Huette,
## 20 Braves, Baeume um den Anker), Zauber wie im Skirmish: voller Satz, leer.

# Die Huette zuerst laden: preloadet dieses Skript brave.tscn vor hut.tscn, laeuft
# brave.tscn -> ... -> hut.gd im Kreis und Hut.BRAVE_SCENE bleibt eine leere Szene
# (keine Brut, Bevoelkerung haengt bei 21; gefunden 2026-12-21). main.gd laedt
# ueber main.tscn in der richtigen Reihenfolge.
const HUT_SCENE: PackedScene = preload("res://scenes/buildings/hut.tscn")
const GameStateScript: GDScript = preload("res://scripts/core/game_state.gd")
const BRAVE_SCENE: PackedScene = preload("res://scenes/units/brave.tscn")
const SHAMAN_SCENE: PackedScene = preload("res://scenes/units/shaman.tscn")
const SITE_SCENE: PackedScene = preload("res://scenes/buildings/reincarnation_site.tscn")
const TICK: float = 1.0 / 30.0
const START_BRAVES: int = 20


func _initialize() -> void:
	var map_id: String = "island"
	var sim: float = 1200.0
	var report: float = 300.0
	var seed_value: int = 4242
	var kinds: Array[String] = []
	var shamans: Array[String] = []
	var tribe_count: int = 4
	var with_fog: bool = true
	var with_animals: bool = true
	var with_flora: bool = true
	var peace: bool = false
	var stack: int = 0
	var weather_id: StringName = Weather.OFF
	for a in OS.get_cmdline_user_args():
		if a.begins_with("fog="): with_fog = a.trim_prefix("fog=") != "0"
		if a.begins_with("animals="): with_animals = a.trim_prefix("animals=") != "0"
		if a.begins_with("stack="): stack = int(a.trim_prefix("stack="))
		if a.begins_with("peace="): peace = a.trim_prefix("peace=") != "0"
		if a.begins_with("flora="): with_flora = a.trim_prefix("flora=") != "0"
		if a.begins_with("weather="): weather_id = StringName(a.trim_prefix("weather="))
		if a.begins_with("map="): map_id = a.trim_prefix("map=")
		elif a.begins_with("sim="): sim = float(a.trim_prefix("sim="))
		elif a.begins_with("report="): report = float(a.trim_prefix("report="))
		elif a.begins_with("seed="): seed_value = int(a.trim_prefix("seed="))
		elif a.begins_with("tribes="): tribe_count = clampi(int(a.trim_prefix("tribes=")), 2, 4)
		elif a.begins_with("shamans="):
			for k in a.trim_prefix("shamans=").split(","):
				shamans.append(String(k))
		elif a.begins_with("personalities="):
			for k in a.trim_prefix("personalities=").split(","):
				kinds.append(String(k))
	if map_id == "insel": map_id = "island"   # old command-line example
	seed(seed_value)
	var td: TerrainData = MapGenerator.create_terrain(map_id, seed_value)
	var nav: NavGrid = NavGrid.new(td)
	var tribes: Array[Tribe] = []
	for i in range(tribe_count): tribes.append(Tribe.new(i))
	var tm: TreeManager = TreeManager.new(); tm.setup(td, nav)
	tm.set_max_trees(MapGenerator.max_trees(map_id))
	var wpm: WoodPileManager = WoodPileManager.new(); wpm.setup(td)
	var um: UnitManager = UnitManager.new(); um.setup(td, nav, tribes, tm, wpm)
	var bm: BuildingManager = BuildingManager.new(); bm.setup(td, nav, um, wpm)
	um.building_manager = bm
	var tc: TribeCommands = TribeCommands.new(); tc.setup(nav, bm, um, tm)
	var ctx: SpellContext = SpellContext.new()
	ctx.terrain_data = td
	ctx.nav_grid = nav
	ctx.unit_manager = um
	ctx.building_manager = bm
	ctx.tree_manager = tm
	ctx.wood_pile_manager = wpm
	tc.spell_context = ctx
	root.add_child(tm); root.add_child(wpm); root.add_child(um); root.add_child(bm)
	tm.spawn_trees(240 * (td.size * td.size) / (128 * 128), seed_value)
	var anchors: Array[Vector2i] = MapGenerator.spawn_anchors(td, map_id, tribe_count)
	# Fog of war (2026-12-20): every AI decides on its tribe's sight, as in the skirmish.
	var fog: FogOfWar = FogOfWar.new()
	fog.setup(td.size, tribes, um, bm, with_fog)
	var ais: Array[AIController] = []
	for i in range(tribe_count):
		tribes[i].set_spells(Spell.create_player_set())
		if i < shamans.size():
			tribes[i].shaman_kind = StringName(shamans[i])
		_setup_base(tribes[i], anchors[i], tc, bm, um, tm, nav)
		var ai: AIController = AIController.new()
		ai.setup(tribes[i], tc, um, bm, tm, nav, anchors[i])
		ai.fog = fog
		if i < kinds.size() and "personality" in ai:
			ai.apply_personality(AIPersonality.from_id(StringName(kinds[i])))
		if stack > 0:
			ai.personality.tree_growth_stack = stack
			ai.personality.spell_reserve[&"tree_growth"] = maxi(stack, 2)
		if peace:
			ai.personality.attack_min_pop = 100000
			ai.attack_wave_size = 100000
			ai.personality.first_wave = 100000
			ai.personality.first_wave_cramped = 100000
			ai.personality.spell_raids = false
		ais.append(ai)
	if with_flora:
		print("Unterwuchs (Farne, Dornbüsche): %s" % MapFlora.plant(map_id, tm, anchors, seed_value))
	# Before the first sight: fog and storm shorten it.
	var weather: Weather = Weather.new()
	weather.setup(weather_id, seed_value)
	weather.strike_ctx = ctx
	Weather.active = weather
	var strikes: Array[int] = [0]
	weather.struck.connect(func(_at: Vector3) -> void: strikes[0] += 1)
	fog.reveal_start_sites()
	fog.refresh_all()
	FogOfWar.active = fog
	# Loaded at runtime: AnimalManager uses the autoloads, which this script precedes.
	var am: Node = null
	var animal_us: int = 0
	var density: float = WorldLook.for_map(map_id).animal_density
	if with_animals and density > 0.0:
		var script: GDScript = load("res://scripts/core/animal_manager.gd")
		am = script.new()
		root.add_child(am)
		am.set_physics_process(false)
		am.setup(td, nav, um, bm, tm, seed_value)
		am.spawn_herds(script.herd_count(td, density))
		print("Tiere: %d in %d Rudeln" % [am.alive_count(), am.herds.size()])
	print("Karte %s, %.0f s, %d KIs, Seed %d, Nebel %s" % [map_id, sim, tribe_count, seed_value,
		"an" if with_fog else "aus"])
	for ai in ais:
		print("  KI %d: %s, Schamanin %s" % [ai.tribe.id, _personality_name(ai),
			ShamanKind.display_name(ai.tribe.shaman_kind)])
	var frames: int = int(sim / TICK)
	var report_frames: int = maxi(1, int(report / TICK))
	var survivors: Array[Tribe] = tribes.duplicate()
	var ai_accum: float = 0.0
	var t0: int = Time.get_ticks_msec()
	var fog_us: int = 0
	var fog_worst_us: int = 0
	for f in range(frames):
		weather.tick(TICK)
		um.tick_units(TICK)
		um.tick(TICK); bm.tick(TICK); tm.tick(TICK)
		for t in survivors: t.tick(TICK)
		var fog_t: int = Time.get_ticks_usec()
		if am != null:
			am.tick(TICK)
			animal_us += Time.get_ticks_usec() - fog_t
			fog_t = Time.get_ticks_usec()
		fog.tick(TICK)
		var fog_dt: int = Time.get_ticks_usec() - fog_t
		fog_us += fog_dt
		fog_worst_us = maxi(fog_worst_us, fog_dt)
		ai_accum += TICK
		if ai_accum >= 1.0:
			ai_accum -= 1.0
			# No human player here. Keep going after tribe 0 falls.
			for i in range(survivors.size() - 1, -1, -1):
				var t: Tribe = survivors[i]
				if GameStateScript.is_tribe_defeated(t):
					t.eliminate()
					survivors.remove_at(i)
					print("Stamm %d ausgeschieden nach %.0f s" % [t.id, (f + 1) * TICK])
			if survivors.size() <= 1:
				_report((f + 1) * TICK, ais, tribes)
				break
			for ai in ais: ai.tick_ai()
		if (f + 1) % report_frames == 0:
			_report(float(f + 1) * TICK, ais, tribes)
			print("  Bäume %d (höchstens %d), Farne %d (höchstens %d)" % [tm.tree_count(), tm.max_trees, tm.fern_count(), tm.fern_cap()])
			if am != null:
				var hunts: Array[String] = []
				for ai in ais:
					hunts.append("KI %d %d/%d" % [ai.tribe.id, ai.tribe.hunt_meat_delivered,
						ai.hunts_ordered])
				print("  Tiere: %d leben, %.3f ms/Bild; Fleisch/Jagden %s" % [am.alive_count(),
					float(animal_us) / 1000.0 / float(f + 1), ", ".join(hunts)])
				for ai in ais:
					if not ai.dbg_hunt_ends.is_empty():
						print("  Jagden KI %d: %s" % [ai.tribe.id, ai.dbg_hunt_ends])
			if with_fog:
				var mems: Array[String] = []
				for t in tribes:
					mems.append("%d" % fog.memory_of(t.id).size())
				print("  Nebel: gemerkte Feindgebaeude je Stamm %s; Sicht im Schnitt %.2f ms/Bild,"
					% [",".join(mems), float(fog_us) / 1000.0 / float(f + 1)]
					+ " schlimmstes Bild %.2f ms" % [float(fog_worst_us) / 1000.0])
	if survivors.size() == 1:
		print("Sieger: Stamm %d" % survivors[0].id)
	elif survivors.is_empty():
		print("Unentschieden: alle Stämme ausgeschieden")
	else:
		print("Zeitlimit erreicht: %d Stämme noch im Spiel" % survivors.size())
	if weather_id != Weather.OFF:
		print("Wetter %s: %d Blitzeinschläge" % [Weather.choice_name(weather_id), strikes[0]])
	print("Laufzeit %.1f s real" % (float(Time.get_ticks_msec() - t0) / 1000.0))
	for ai in ais: ai.free()
	tc.free()
	FogOfWar.active = null
	Weather.active = null
	weather.free()
	fog.free()
	quit(0)


func _personality_name(ai: AIController) -> String:
	if "personality" in ai and ai.personality != null:
		return ai.personality.display_name()
	return "(ohne)"


## Building kind -> free plots within the search radius of the base (every cell looked at, with the
## AI's relaxed spacing): is there really no room, or does the search miss it?
func _free_plots(ai: AIController) -> Dictionary:
	var out: Dictionary = {}
	for kind in ai.dbg_plot_fails:
		if kind == &"hut_rack" or kind == &"shop_rack":
			continue
		var fp: Vector2i = AIController.BUILD_FOOTPRINTS[kind]
		var n: int = 0
		for radius in range(Balance.AI_PLOT_MIN_RADIUS, AIState.plot_search_radius(ai._arena_span())):
			for cell in AIController.ring_cells(ai.base_anchor, radius):
				var o: int = ai._orientation_toward(cell, fp, ai.base_anchor)
				var turned: Vector2i = Vector2i(fp.y, fp.x) if o % 2 == 1 else fp
				if ai.commands.can_place_at(cell, turned, o) \
						and ai._plot_has_clearance(cell, turned, Balance.AI_PLOT_SPACING_RELAXED):
					n += 1
		out[kind] = n
	return out


func _report(t: float, ais: Array[AIController], tribes: Array[Tribe]) -> void:
	print("--- t=%4.0f s ---" % t)
	for ai in ais:
		var tribe: Tribe = ai.tribe
		var c: AIController.TickCache = ai.build_tick_cache()
		var stages: Array[int] = [0, 0, 0, 0, 0]
		var kinds: Dictionary = {}
		for b in tribe.buildings:
			if not is_instance_valid(b) or b.health <= 0 or b.under_construction: continue
			var k: String = b.get_script().resource_path.get_file().get_basename()
			kinds[k] = int(kinds.get(k, 0)) + 1
			if b is Hut:
				stages[clampi((b as Hut).upgrade_stage, 0, 4)] += 1
		var veh: int = 0
		var ships: int = 0
		var flaks: int = 0
		var techs: int = 0
		for u in tribe.units:
			if is_instance_valid(u) and u.state != Unit.State.DEAD \
					and u.unit_kind() == &"technician":
				techs += 1
			if is_instance_valid(u) and u.state != Unit.State.DEAD \
					and u.unit_kind() in [&"siege", &"fireram", &"airship", &"flak"]:
				veh += 1
				if u.unit_kind() == &"airship":
					ships += 1
				if u.unit_kind() == &"flak":
					flaks += 1
		var casts: Array[String] = []
		if "casts" in ai:
			var ids: Array = ai.casts.keys()
			ids.sort()
			for id in ids:
				casts.append("%s=%d" % [id, int(ai.casts[id])])
		var charges: Array[String] = []
		for s in tribe.spells:
			if s.charges > 0:
				charges.append("%s%d" % [String(s.id).substr(0, 4), s.charges])
		print("  KI %d %-11s %-6s%s pop %4d br %4d armee %3d | Huetten %2d %s | Lager K%d F%d T%d | Turm %d Werk %d/%d/%d Halle %d Tech %d Fz %d (Zep %d Flak %d) | Baust %d | Mana %.1f/s" % [
			tribe.id, _personality_name(ai), AIState.State.keys()[ai.state],
			" AUS" if tribe.eliminated else "", c.population, c.brave_count, c.army_count,
			c.usable_huts, str(stages), int(kinds.get("warrior_camp", 0)),
			int(kinds.get("firewarrior_camp", 0)), int(kinds.get("temple", 0)),
			int(kinds.get("watchtower", 0)),
			int(kinds.get("workshop", 0)), int(kinds.get("fire_ram_workshop", 0)),
			int(kinds.get("airship_wharf", 0)), int(kinds.get("training_hall", 0)), techs,
			veh, ships, flaks, c.sites.size(), tribe.charging_income()])
		var skips: Array[String] = []
		if "dbg_spell_skips" in ai:
			var sids: Array = ai.dbg_spell_skips.keys()
			sids.sort()
			for id in sids:
				skips.append("%s=%d" % [id, int(ai.dbg_spell_skips[id])])
		# Spell ward (phase 10m): casts passed up because a manned enemy tower bans the spot.
		var warded: Array[String] = []
		if "dbg_ward_skips" in ai:
			var wids: Array = ai.dbg_ward_skips.keys()
			wids.sort()
			for id in wids:
				warded.append("%s=%d" % [id, int(ai.dbg_ward_skips[id])])
		if "dbg_ward_storms" in ai and int(ai.dbg_ward_storms) > 0:
			warded.append("Sturm=%d" % int(ai.dbg_ward_storms))
		# Shaman (phase 10n): ritual chambers and sacrifices (fox mage), golems alive.
		print("        Schamanin %s | Kammern %d, Opfer %d (geschickt %d) | Golems %d | Foerster %d" % [
			ShamanKind.display_name(tribe.shaman_kind), int(kinds.get("ritual_chamber", 0)),
			tribe.ritual_sacrifices, int(ai.sacrifices_ordered), c.golems.size(),
			int(kinds.get("forester", 0))])
		# Bretter (Paket 2): sawmills with their store, board towers, boards lying around.
		var stored: int = 0
		for b in tribe.buildings:
			if is_instance_valid(b) and b is Sawmill:
				stored += (b as Sawmill).stored_boards()
		print("        Saegewerk %d (Lager %d Bretter) | verst. Turm %d" % [
			int(kinds.get("sawmill", 0)), stored, int(kinds.get("reinforced_watchtower", 0))])
		# Ausbaulinien (2026-12-21): order, steam factories, tanks, farms, angel golems.
		var tanks: int = 0
		var angels: int = 0
		for u in tribe.units:
			if not is_instance_valid(u) or u.state == Unit.State.DEAD:
				continue
			if u.unit_kind() == &"steam_tank_crossbow" or u.unit_kind() == &"steam_tank_cannon":
				tanks += 1
			if u is AngelGolem:
				angels += 1
		print("        Holz geschlagen %d | Baumzauber liegen gelassen: %s" % [
			int(Brave.dbg_wood_chopped.get(tribe.id, 0)), str(ai.dbg_tree_skips)])
		print("        Ohne Bauplatz: %s | %d Suchen aller KIs, im Schnitt %.2f ms" % [str(ai.dbg_plot_fails),
			AIController.dbg_plot_scans, float(AIController.dbg_plot_us) / 1000.0 / maxi(1, AIController.dbg_plot_scans)])
		if not ai.dbg_plot_fails.is_empty():
			print("        Freie Plaetze um die Basis: %s" % str(_free_plots(ai)))
		print("        Linien %s | Dampfhalle %d, Panzer %d | Tierzucht %d | Engelsgolemin %d" % [
			str(ai.personality.tech_order), int(kinds.get("steam_factory", 0)), tanks,
			int(kinds.get("animal_farm", 0)), angels])
		# Naturhain (2026-12-29): groves, braves waiting there, Hirschkrieger alive beside the warriors.
		var grove_load: int = 0
		for b in tribe.buildings:
			if is_instance_valid(b) and b is NatureGrove:
				grove_load += (b as NatureGrove).queue_load()
		print("        Naturhain %d (Braves dort %d) | Hirschkrieger %d, Krieger %d, Feuerkrieger %d, Prediger %d" % [
			int(kinds.get("nature_grove", 0)), grove_load, int(c.kind_counts[&"stag_warrior"]),
			int(c.kind_counts[&"warrior"]), int(c.kind_counts[&"firewarrior"]),
			int(c.kind_counts[&"preacher"])])
		print("        Zauber: %s | geladen: %s | Vorstoesse: %d | Ziel: Stamm %d | nicht gelohnt: %s | Bann: %s" % [
			", ".join(casts) if not casts.is_empty() else "-",
			" ".join(charges) if not charges.is_empty() else "-", int(ai.get("raids") if "raids" in ai else 0),
			tribe.ai_target_tribe, ", ".join(skips) if not skips.is_empty() else "-",
			", ".join(warded) if not warded.is_empty() else "-"])
		# Golems (2026-11-23): retreats, the Genesis golem's wood, and what each golem is doing now.
		if ai.golem_ai != null and not c.golems.is_empty():
			var now: Array[String] = []
			for g in c.golems:
				if not is_instance_valid(g):
					continue
				var tag: String = "Gen" if g is GenesisGolem else ("Dae" if g is DemonGolem else "Gol")
				var what: String = Unit.State.keys()[g.state]
				if ai.golem_ai.is_retreating(g):
					what = "RUECKZUG"
				elif g is GenesisGolem and (g as GenesisGolem).deliver_target != null:
					what = "LIEFERT"
				elif g is GenesisGolem and (g as GenesisGolem).is_harvesting():
					what = "FAELLT"
				var wood: String = " Holz %d" % (g as GenesisGolem).total_wood() if g is GenesisGolem else ""
				if g is GenesisGolem:
					wood += " (%s)" % str(ai.golem_ai.dbg_genesis_why.get(g.get_instance_id(), "-"))
				now.append("%s %.0fm %d/%d LP %s%s" % [tag, g.height_m(), g.health, g.max_health, what, wood])
			print("        Golems: %s | Rueckzuege %d, Holzauftraege %d, Lieferungen %d" % [
				"; ".join(now), ai.golem_ai.dbg_retreats, ai.golem_ai.dbg_genesis_harvests,
				ai.golem_ai.dbg_genesis_deliveries])


## Mirrors main.gd::_setup_skirmish_base (site + shaman + prebuilt hut +
## start braves + guaranteed trees in reach) — copy of benchmark_earlygame.
func _setup_base(tribe: Tribe, anchor: Vector2i, tc: TribeCommands,
		bm: BuildingManager, um: UnitManager, tm: TreeManager, nav: NavGrid) -> void:
	var site: Building = null
	for radius in range(0, 40):
		if site != null:
			break
		for cell in AIController.ring_cells(anchor, radius):
			if tc.can_place_at(cell, ReincarnationSite.FOOTPRINT):
				site = bm.place(SITE_SCENE, tribe, cell, 0, true)
				break
	if site != null:
		um.spawn_unit(SHAMAN_SCENE, tribe.id, site.edge_spawn_position())
	for radius in range(0, 40):
		var placed: bool = false
		for cell in AIController.ring_cells(anchor + Vector2i(-8, -3), radius):
			if tc.can_place_at(cell, Hut.FOOTPRINT):
				bm.place(HUT_SCENE, tribe, cell, 0, true)
				placed = true
				break
		if placed:
			break
	var spawned: int = 0
	for radius in range(0, 40):
		if spawned >= START_BRAVES:
			break
		for cell in AIController.ring_cells(anchor + Vector2i(0, 6), radius):
			if spawned >= START_BRAVES:
				break
			if not nav.is_cell_walkable(cell):
				continue
			if (cell.x + cell.y) % 2 != 0:
				continue
			um.spawn_unit(BRAVE_SCENE, tribe.id, nav.cell_to_world(cell))
			spawned += 1
	var anchor_world: Vector3 = nav.cell_to_world(anchor)
	var have: int = 0
	for tree in tm.trees:
		if tree.position.distance_to(anchor_world) <= 20.0:
			have += 1
	var missing: int = 12 - have
	var step: int = 0
	for radius in range(10, 20):
		if missing <= 0:
			break
		for cell in AIController.ring_cells(anchor, radius):
			if missing <= 0:
				break
			step += 1
			if step % 3 != 0:
				continue
			if not nav.is_cell_walkable(cell):
				continue
			var blocked: bool = false
			for dz in range(-TreeManager.MIN_SPACING, TreeManager.MIN_SPACING + 1):
				for dx in range(-TreeManager.MIN_SPACING, TreeManager.MIN_SPACING + 1):
					if tm.has_tree_at(cell + Vector2i(dx, dz)):
						blocked = true
			if blocked:
				continue
			tm.spawn_tree(cell, TreeResource.MAX_STAGE)
			missing -= 1
