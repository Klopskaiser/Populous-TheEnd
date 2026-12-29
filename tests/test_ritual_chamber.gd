extends TestBase

## Ritualkammer (Nutzervorgabe 2026-11-16, seit 2026-11-22 immer baubar): ein Ausbildungsgebaeude,
## aus dem niemand herauskommt. Je zwei geopferte Braves bekommt ein zufaelliger
## eigener Golem einen Kill; ohne Golem gehen 10 Mana in einen der Golemzauber.
## Nur mit dem Optionsschalter im Baumenue. Dazu der Bauabstand: um jedes Gebaeude
## bleibt Balance.BUILDING_MIN_GAP (1 m) frei.

const TICK: float = 0.05
const MAX_TICKS: int = 4000

const BRAVE_SCENE: PackedScene = preload("res://scenes/units/brave.tscn")
const GOLEM_SCENE: PackedScene = preload("res://scenes/units/golem.tscn")
const ANGEL_SCENE: PackedScene = preload("res://scenes/units/angel_golem.tscn")
const CHAMBER_SCENE: PackedScene = preload("res://scenes/buildings/ritual_chamber.tscn")
const HUT_SCENE: PackedScene = preload("res://scenes/buildings/hut.tscn")


func _flat_terrain(h: float = 5.0) -> TerrainData:
	var td: TerrainData = TerrainData.new()
	for i in range(td.heights.size()):
		td.heights[i] = h
	return td


func _make_world() -> Dictionary:
	var td: TerrainData = _flat_terrain()
	var nav: NavGrid = NavGrid.new(td)
	var tribe: Tribe = Tribe.new(0)
	var enemy: Tribe = Tribe.new(1)
	var tm: TreeManager = TreeManager.new()
	tm.setup(td, nav)
	var wpm: WoodPileManager = WoodPileManager.new()
	wpm.setup(td)
	var um: UnitManager = UnitManager.new()
	um.setup(td, nav, [tribe, enemy] as Array[Tribe], tm, wpm)
	var bm: BuildingManager = BuildingManager.new()
	bm.setup(td, nav, um, wpm)
	um.building_manager = bm
	var tc: TribeCommands = TribeCommands.new()
	tc.setup(nav, bm, um, tm)
	tribe.set_spells(Spell.create_player_set())
	return {"td": td, "nav": nav, "tribe": tribe, "enemy": enemy,
		"unit_manager": um, "building_manager": bm, "tree_manager": tm,
		"wood_pile_manager": wpm, "commands": tc}


func _free_world(w: Dictionary) -> void:
	w.commands.free()
	w.tree_manager.free()
	w.wood_pile_manager.free()
	w.building_manager.free()
	w.unit_manager.free()


func _tick_world(w: Dictionary) -> void:
	w.building_manager.tick(TICK)
	for u in w.unit_manager.units.duplicate():
		if is_instance_valid(u):
			u.tick(TICK)
	w.unit_manager.tick(TICK)


func _chamber(w: Dictionary) -> RitualChamber:
	var c: RitualChamber = w.building_manager.place(
		CHAMBER_SCENE, w.tribe, Vector2i(30, 30), 0, true) as RitualChamber
	c.rng.seed = 7
	return c


## Schickt `count` Braves hinein und tickt, bis alle geopfert sind.
func _sacrifice(w: Dictionary, chamber: RitualChamber, count: int) -> Array[Brave]:
	var braves: Array[Brave] = []
	for i in range(count):
		braves.append(w.unit_manager.spawn_unit(BRAVE_SCENE, 0,
			w.nav.cell_to_world(Vector2i(26 + i, 36))) as Brave)
	var sel: Array[Unit] = []
	sel.assign(braves)
	w.commands.order_train(chamber, sel)
	var start: int = w.tribe.ritual_sacrifices
	for i in range(MAX_TICKS):
		_tick_world(w)
		if w.tribe.ritual_sacrifices - start >= count:
			break
	return braves


func _living_units_of(w: Dictionary) -> int:
	var n: int = 0
	for u in w.tribe.units:
		if is_instance_valid(u) and u.state != Unit.State.DEAD:
			n += 1
	return n


func test_numbers() -> void:
	check(RitualChamber.WOOD_COST == 25, "25 wood (20 until 2026-12-21)")
	check(RitualChamber.FOOTPRINT == Vector2i(3, 3), "3x3")
	check_near(RitualChamber.TRAINING_TIME, 1.5, "1,5 s inside (1 until 2026-12-29)")
	var c: RitualChamber = CHAMBER_SCENE.instantiate() as RitualChamber
	check(c.produces == null, "nobody comes out")
	check_near(c.training_mana_rate(),
		Balance.TRAINING_MANA_PER_BUILDING * Balance.RITUAL_CHAMBER_MANA_MULT,
		"mana by time, a multiple of the training rate (2026-12-11)", 0.0001)
	check_near(c.training_mana_rate() * c.training_time, 1.8,
		"one sacrifice costs 1,8 mana", 0.0001)
	c.training_time = 0.75
	check_near(c.training_mana_rate() * c.training_time, 0.9,
		"a faster chamber makes the sacrifice cheaper", 0.0001)
	check(c.display_name() == "Ritualkammer", "named in German")
	c.free()


func test_build_menu_always_has_it() -> void:
	var found: Dictionary = {}
	for e in Sidebar.default_build_entries():
		if e["id"] == &"ritual_chamber":
			found = e
	check(not found.is_empty() and found["enabled"], "always buildable (no option since 2026-11-22)")
	check(found.get("scene") == Sidebar.RITUAL_CHAMBER_SCENE, "pointing at its scene")
	check(int(found.get("wood_cost", 0)) == 25, "for 25 wood")


func test_two_sacrifices_credit_one_kill_to_an_own_golem() -> void:
	var w: Dictionary = _make_world()
	var chamber: RitualChamber = _chamber(w)
	var golem: Golem = w.unit_manager.spawn_unit(GOLEM_SCENE, 0,
		w.nav.cell_to_world(Vector2i(60, 60))) as Golem
	var foreign: Golem = w.unit_manager.spawn_unit(GOLEM_SCENE, 1,
		w.nav.cell_to_world(Vector2i(80, 80))) as Golem
	var before: int = _living_units_of(w)
	_sacrifice(w, chamber, 1)
	check(w.tribe.ritual_sacrifices == 1 and golem.kills == 0, "one brave: no reward yet")
	_sacrifice(w, chamber, 1)
	check(w.tribe.ritual_sacrifices == 2, "two braves sacrificed")
	check(golem.kills == 1, "the own golem got one kill (got %d)" % golem.kills)
	check(foreign.kills == 0, "never a golem of another tribe")
	check(_living_units_of(w) == before, "both braves are gone, nobody came out")
	_free_world(w)


## Mana fuer alle Zauber mit hoechstens 2 Ladungen (Nutzervorgabe 2026-12-06).
func _mana_spells(w: Dictionary) -> Array[Spell]:
	var out: Array[Spell] = []
	for spell in w.tribe.spells:
		if spell.max_charges <= Balance.RITUAL_CHAMBER_MANA_MAX_CHARGES:
			out.append(spell)
	return out


func _mana_sum(spells: Array[Spell]) -> float:
	var sum: float = 0.0
	for spell in spells:
		sum += spell.charge_mana + float(spell.charges) * spell.charge_cost
	return sum


func test_without_a_golem_twenty_mana_go_into_a_small_spell() -> void:
	var w: Dictionary = _make_world()
	var chamber: RitualChamber = _chamber(w)
	var small: Array[Spell] = _mana_spells(w)
	var ids: Array[StringName] = []
	for spell in small:
		ids.append(spell.id)
	for id in [&"earthquake", &"volcano", &"firestorm", &"supertornado", &"golem",
			&"demon_golem", &"genesis_golem"]:
		check(ids.has(id), "%s takes ritual mana (at most 2 charges)" % id)
	check(not ids.has(&"tornado") and not ids.has(&"tree_growth"), "3-charge spells do not")
	var before: float = _mana_sum(small)
	_sacrifice(w, chamber, 2)
	check_near(_mana_sum(small) - before, Balance.RITUAL_CHAMBER_MANA_REWARD,
		"20 mana into one of them", 0.0001)
	check_near(Balance.RITUAL_CHAMBER_MANA_REWARD, 20.0, "20 (user spec 2026-11-18, before 10)")
	check(chamber.grant_reward() == &"mana", "the reward is mana")
	for spell in small:
		spell.charges = spell.max_charges
		spell.charge_mana = 0.0
	check(chamber.grant_reward() == &"none", "all of them full: nothing to give")
	_free_world(w)


## Nutzervorgabe 2026-11-18, seit 2026-12-06 fuer alle Zauber mit hoechstens 2 Ladungen:
## das Mana geht nur in einen eingeschalteten, nicht vollen; ist keiner eingeschaltet
## und offen, in einen zufaelligen nicht vollen.
func test_ritual_mana_prefers_an_active_spell() -> void:
	var w: Dictionary = _make_world()
	var chamber: RitualChamber = _chamber(w)
	var small: Array[Spell] = _mana_spells(w)
	for spell in w.tribe.spells:
		spell.active = false
	var quake: Spell = w.tribe.get_spell(&"earthquake")
	var tornado: Spell = w.tribe.get_spell(&"tornado")
	quake.active = true
	tornado.active = true   # 3 charges: switched on, but never fed by the chamber
	for i in range(3):
		var qm: float = quake.charge_mana + float(quake.charges) * quake.charge_cost
		var tm: float = tornado.charge_mana
		check(chamber.grant_reward() == &"mana", "mana")
		check(quake.charge_mana + float(quake.charges) * quake.charge_cost > qm
			and is_equal_approx(tornado.charge_mana, tm),
			"only the active earthquake takes it (reward %d)" % i)
	# The active one full, the others switched off: into one that is not full.
	quake.charges = quake.max_charges
	quake.charge_mana = 0.0
	var sum: float = _mana_sum(small)
	check(chamber.grant_reward() == &"mana", "still mana")
	check_near(_mana_sum(small) - sum, Balance.RITUAL_CHAMBER_MANA_REWARD,
		"into a switched-off small spell that is not full", 0.0001)
	_free_world(w)


## Nutzervorgabe 2026-12-06: der Stammesschalter waehlt Golemin-Kills oder Mana; ohne
## lebende Golemin gibt es automatisch Mana, mit einer neu beschworenen wieder Kills.
func test_switch_between_golemin_kills_and_mana() -> void:
	var w: Dictionary = _make_world()
	var chamber: RitualChamber = _chamber(w)
	check(w.tribe.ritual_feeds_golems, "starts on golemin sacrifices (as before)")
	check(not RitualChamber.feeds_golems_now(w.tribe), "but without a golemin: mana")
	check(chamber.grant_reward() == &"mana", "no golemin: automatically mana")
	var golem: Golem = w.unit_manager.spawn_unit(GOLEM_SCENE, 0,
		w.nav.cell_to_world(Vector2i(60, 60))) as Golem
	check(RitualChamber.feeds_golems_now(w.tribe), "a golemin is summoned: kills again")
	check(chamber.grant_reward() == &"kill" and golem.kills == 1, "the kill goes to her")
	check(w.commands.set_ritual_feeds_golems(w.tribe, false), "switch to mana")
	check(not RitualChamber.feeds_golems_now(w.tribe), "mana chosen")
	check(chamber.grant_reward() == &"mana" and golem.kills == 1,
		"mana despite the living golemin")
	w.commands.set_ritual_feeds_golems(w.tribe, true)
	golem.doomed = true
	check(chamber.grant_reward() == &"mana", "doomed golemin: back to mana")
	_free_world(w)


# --- Bauabstand ------------------------------------------------------------------------

func test_buildings_keep_a_free_gap_around_them() -> void:
	var w: Dictionary = _make_world()
	check(Balance.BUILDING_MIN_GAP == 1, "1 m by default")
	var hut: Building = w.building_manager.place(HUT_SCENE, w.tribe, Vector2i(40, 40), 0, true)
	var fp: Vector2i = hut.footprint
	var east: int = 40 + fp.x
	check(not w.commands.can_place_at(Vector2i(east, 40), Vector2i(2, 2)),
		"right next to the hut: refused")
	check(w.commands.can_place_at(Vector2i(east + 1, 40), Vector2i(2, 2)),
		"one free metre between them: allowed")
	check(not w.commands.can_place_at(Vector2i(40, 40 - 2), Vector2i(2, 2)),
		"touching from the north: refused")
	# Door facing away (north): a south door would now need 2 m (2026-11-23).
	check(w.commands.can_place_at(Vector2i(40, 40 - 3), Vector2i(2, 2), 2),
		"one free metre to the north: allowed")
	_free_world(w)


## Nutzervorgabe 2026-11-23: vor dem Eingang reicht der Abstand 1 m weiter, sonst
## liess sich die Tuer durch enges Bauen versperren - in beide Richtungen.
func test_entrance_keeps_one_more_metre_free() -> void:
	var w: Dictionary = _make_world()
	check(Balance.BUILDING_ENTRANCE_EXTRA_GAP == 1, "1 m more in front of the door")
	var hut: Building = w.building_manager.place(HUT_SCENE, w.tribe, Vector2i(40, 40), 0, true)
	var fp: Vector2i = hut.footprint
	var door: Vector2i = hut.entrance_cell()   # south side, just outside the footprint
	var south: int = 40 + fp.y
	check(door.y == south, "door faces south")
	# Straight in front of the door: one free metre is no longer enough.
	check(not w.commands.can_place_at(Vector2i(door.x - 1, south + 1), Vector2i(2, 2)),
		"1 m in front of the door: refused")
	check(w.commands.can_place_at(Vector2i(door.x - 1, south + 2), Vector2i(2, 2)),
		"2 m in front of the door: allowed")
	# Beside the door strip the normal 1 m still holds.
	var side_x: int = door.x + Balance.BUILDING_ENTRANCE_APRON_HALF_WIDTH + 1
	check(w.commands.can_place_at(Vector2i(side_x, south + 1), Vector2i(2, 2)),
		"south of the hut but beside the door strip: 1 m is enough")
	# The other way round: a new plot must not put ITS door 1 m before a wall.
	# A 2x2 plot north of the hut with its door facing south (towards the hut).
	check(not w.commands.can_place_at(Vector2i(40, 40 - 3), Vector2i(2, 2), 0),
		"own door 1 m before the hut wall: refused")
	check(w.commands.can_place_at(Vector2i(40, 40 - 4), Vector2i(2, 2), 0),
		"own door 2 m before the hut wall: allowed")
	check(w.commands.can_place_at(Vector2i(40, 40 - 3), Vector2i(2, 2), 2),
		"same plot with the door facing away: 1 m is enough")
	_free_world(w)


## Das violette Leuchten brennt nur, solange die Kammer benutzbar ist (Nutzervorgabe
## 2026-12-07): ab Zerstoerungsstufe 1 und als Baustelle ist es aus.
func test_glow_only_while_usable() -> void:
	if AssetLibrary.instantiate_model("models/buildings/ritual_chamber.glb") == null:
		return   # model not on this machine
	var w: Dictionary = _make_world()
	var c: RitualChamber = _chamber(w)
	_with_visuals(c)
	check(c.is_usable() and c.glow_lit(), "fertige Kammer leuchtet")
	var glow: Array = _glow_overrides(c)
	check(glow.size() == 1, "eine violette Flaeche im Modell (%d)" % glow.size())
	check(glow.size() > 0 and glow[0] == null, "fertig: Originalmaterial mit Leuchten")
	c.take_damage(int(ceil(Building.STAGE_DAMAGE * float(c.max_health))) + 1)
	check(c.destruction_stage() == 1 and not c.glow_lit(), "Stufe 1: nicht benutzbar")
	glow = _glow_overrides(c)
	var dark: BaseMaterial3D = glow[0] as BaseMaterial3D if glow.size() > 0 else null
	check(dark != null and not dark.emission_enabled, "Stufe 1: das Violett ist erloschen")
	c.health = c.max_health
	c._update_damage_visual()
	glow = _glow_overrides(c)
	check(glow.size() > 0 and glow[0] == null, "repariert: leuchtet wieder")
	var site: RitualChamber = w.building_manager.place(
		CHAMBER_SCENE, w.tribe, Vector2i(50, 30), 0, false) as RitualChamber
	_with_visuals(site)
	glow = _glow_overrides(site)
	check(glow.size() > 0 and glow[0] != null, "Baustelle: erloschen")
	_free_world(w)


## Buildings outside the tree have no model yet: build it like _ready would.
func _with_visuals(c: RitualChamber) -> void:
	if c._mesh_root == null:
		c._create_visuals()
	c._update_construction_visual()
	c._update_damage_visual()


## Override of each "violett" surface (null = original material, lit).
func _glow_overrides(c: RitualChamber) -> Array:
	var out: Array = []
	for node in c._mesh_root.find_children("*", "MeshInstance3D", true, false):
		var mi: MeshInstance3D = node as MeshInstance3D
		if mi.mesh == null:
			continue
		for i in range(mi.mesh.get_surface_count()):
			var src: Material = mi.mesh.surface_get_material(i)
			if src != null and src.resource_name == RitualChamber.GLOW_MATERIAL:
				out.append(mi.get_surface_override_material(i))
	return out


## Engelsgolemin (Nutzervorgabe 2026-12-21): jedes Opfer zaehlt fuer EINE von ihnen, reihum, immer — auch wenn
## die Kammer auf Mana steht —, zusaetzlich zur Belohnung (Kill fuer eine andere Golemin oder Mana). Den
## Belohnungs-Kill bekommt sie nie.
func test_every_sacrifice_counts_for_one_angel_golemin_in_turn() -> void:
	var w: Dictionary = _make_world()
	var chamber: RitualChamber = _chamber(w)
	var a1: AngelGolem = w.unit_manager.spawn_unit(ANGEL_SCENE, 0,
		w.nav.cell_to_world(Vector2i(60, 60))) as AngelGolem
	var a2: AngelGolem = w.unit_manager.spawn_unit(ANGEL_SCENE, 0,
		w.nav.cell_to_world(Vector2i(70, 60))) as AngelGolem
	var foreign: AngelGolem = w.unit_manager.spawn_unit(ANGEL_SCENE, 1,
		w.nav.cell_to_world(Vector2i(80, 80))) as AngelGolem
	w.tribe.ritual_feeds_golems = true
	check(RitualChamber.kill_targets(w.tribe).is_empty(), "angels are no targets of the reward kill")
	_sacrifice(w, chamber, 4)
	check(a1.sacrifices == 2 and a2.sacrifices == 2, "four sacrifices: two for each (%d / %d)" % [
		a1.sacrifices, a2.sacrifices])
	check(a1.kills == 0 and a2.kills == 0, "no reward kills for them")
	check(foreign.sacrifices == 0, "never an angel of another tribe")
	var golem: Golem = w.unit_manager.spawn_unit(GOLEM_SCENE, 0,
		w.nav.cell_to_world(Vector2i(60, 70))) as Golem
	w.tribe.ritual_feeds_golems = false
	_sacrifice(w, chamber, 2)
	check(a1.sacrifices + a2.sacrifices == 6, "on mana they count as well")
	check(golem.kills == 0, "the reward went to mana")
	w.tribe.ritual_feeds_golems = true
	_sacrifice(w, chamber, 2)
	check(a1.sacrifices + a2.sacrifices == 8 and golem.kills == 1,
		"on golemins: the golem gets the reward kill, the angels the sacrifices on top")
	_free_world(w)
