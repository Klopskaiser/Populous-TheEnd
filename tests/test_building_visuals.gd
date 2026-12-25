extends TestBase

## Tribe emblems on building models (user spec 2026-12-06): surfaces whose material
## is named "stamm_*" are painted in the tribe colour by Building.tint_emblem_surfaces.
## The emblem is the building's colour marker, so these models carry no "Flag" and
## the game adds no fallback flag either.
## The models come from tools/gebaeude; a test whose model is missing is skipped
## (assets/models/buildings is filled per machine).

const MODELS: Array[String] = ["fireram_workshop", "watchtower", "ritual_chamber", "wood_depot"]
## Painted surfaces per model: the emblem shield, plus the ridge paint (stamm_dach) on
## the workshop, the paint blotches on the tower railing (stamm_bruestung) and the
## painted post caps of the wood depot (stamm_pfosten). The ritual chamber's spiral
## sits on the floor ring and on three stones, each its own node since 2026-12-07
## (stones fall one by one, BuildingSkeleton): four surfaces.
const PAINTED: Dictionary = {"fireram_workshop": 2, "watchtower": 2, "ritual_chamber": 4,
	"wood_depot": 2}
const SCENES: Dictionary = {
	"fireram_workshop": preload("res://scenes/buildings/fire_ram_workshop.tscn"),
	"watchtower": preload("res://scenes/buildings/watchtower.tscn"),
	"ritual_chamber": preload("res://scenes/buildings/ritual_chamber.tscn"),
	"wood_depot": preload("res://scenes/buildings/wood_depot.tscn"),
}


func test_emblem_surfaces_get_tribe_colour() -> void:
	var red: Color = Unit.TRIBE_COLORS[1]
	for kind in MODELS:
		var model: Node3D = AssetLibrary.instantiate_model("models/buildings/%s.glb" % kind)
		if model == null:
			continue
		var painted: int = Building.tint_emblem_surfaces(model, red)
		check(painted == PAINTED[kind], "%s: %d tribe-paint surfaces painted (got %d)"
			% [kind, PAINTED[kind], painted])
		var found: Array = _emblem_overrides(model)
		check(found.size() == painted, "%s: every painted surface carries an override" % kind)
		for mat in found:
			var sm: ShaderMaterial = mat as ShaderMaterial
			check(sm != null and sm.shader == Building.EMBLEM_SHADER,
				"%s: override uses the emblem shader" % kind)
			if sm != null:
				check(sm.get_shader_parameter("tribe_color") == red, "%s: tribe colour set" % kind)
				check(sm.get_shader_parameter("albedo_tex") is Texture2D,
					"%s: the emblem keeps its own texture" % kind)
		model.free()


## The railing (stamm_bruestung) and the ridge (stamm_dach) are single sheets seen from
## both sides; the override must not cull their back faces (railing vanished from
## inside, bug 2026-12-06).
func test_emblem_shader_is_double_sided() -> void:
	check(Building.EMBLEM_SHADER.code.contains("cull_disabled"),
		"tribe_emblem.gdshader renders back faces (render_mode cull_disabled)")


func test_other_surfaces_untouched() -> void:
	for kind in MODELS:
		var model: Node3D = AssetLibrary.instantiate_model("models/buildings/%s.glb" % kind)
		if model == null:
			continue
		Building.tint_emblem_surfaces(model, Unit.TRIBE_COLORS[0])
		var stray: int = 0
		for mi in _meshes(model):
			for i in range((mi as MeshInstance3D).mesh.get_surface_count()):
				var src: Material = (mi as MeshInstance3D).mesh.surface_get_material(i)
				var name: String = src.resource_name if src != null else ""
				if (mi as MeshInstance3D).get_surface_override_material(i) != null \
						and not name.begins_with(Building.EMBLEM_MATERIAL_PREFIX):
					stray += 1
		check(stray == 0, "%s: only emblem surfaces get an override" % kind)
		model.free()


func test_emblem_replaces_the_flag() -> void:
	for kind in MODELS:
		if AssetLibrary.instantiate_model("models/buildings/%s.glb" % kind) == null:
			continue
		var b: Building = (SCENES[kind] as PackedScene).instantiate()
		b.tribe_id = 2
		b._create_visuals()
		check(b._has_custom_model, "%s: the model was loaded" % kind)
		check(b._mesh_root.find_child("Flag", true, false) == null, "%s: the model has no Flag mesh" % kind)
		check(b._mesh_root.get_child_count() == 1,
			"%s: no fallback flag next to it (children: %d)" % [kind, b._mesh_root.get_child_count()])
		b.free()


func _emblem_overrides(model: Node) -> Array:
	var out: Array = []
	for mi in _meshes(model):
		for i in range((mi as MeshInstance3D).mesh.get_surface_count()):
			var o: Material = (mi as MeshInstance3D).get_surface_override_material(i)
			if o != null:
				out.append(o)
	return out


func _meshes(node: Node) -> Array:
	var out: Array = []
	if node is MeshInstance3D and (node as MeshInstance3D).mesh != null:
		out.append(node)
	for c in node.get_children():
		out.append_array(_meshes(c))
	return out

# ============================================================================
# Aus test_building_skeleton.gd (2026-12-13 zusammengelegt).
# Headless tests for the inner skeleton of building models (user spec 2026-12-07,
# BuildingSkeleton): which kinds have one, the top third falls in stage 3 from the
# top down, and the stage switches show/hide shell and beams as specified. The ritual
# chamber is a stone circle: no beams, its shell stays whole, its stones go by rank.
# The look itself is checked with tests/diag_building_decay.gd (needs a renderer).
# ============================================================================

const KIND: StringName = &"fireram_workshop"


func _skeleton(kind: StringName = KIND) -> Array:
	var model: Node3D = AssetLibrary.instantiate_model("models/buildings/%s.glb" % kind)
	var sk: BuildingSkeleton = BuildingSkeleton.create(kind, model) if model != null else null
	return [model, sk]


func test_which_kinds_have_a_skeleton() -> void:
	# Since 2026-12-10 every village building has one (all five hut stages too);
	# only the wood depot stays without (user spec).
	for kind in [KIND, &"watchtower", &"ritual_chamber", &"hut", &"hut1", &"hut2", &"hut3",
			&"hut4", &"warrior_camp", &"firewarrior_camp", &"temple", &"forester", &"workshop",
			&"airship_wharf", &"reincarnation_site", &"training_hall"]:
		check(BuildingSkeleton.has_skeleton(kind), "%s ships a skeleton" % kind)
	for kind in [&"wood_depot", &""]:
		check(not BuildingSkeleton.has_skeleton(kind), "%s has no skeleton" % kind)


func test_top_third_falls_from_the_top() -> void:
	for kind in [KIND, &"watchtower"]:
		_check_top_third(kind)


func _check_top_third(kind: StringName) -> void:
	var made: Array = _skeleton(kind)
	var sk: BuildingSkeleton = made[1]
	check(sk != null, "%s: skeleton built from the model" % kind)
	if sk == null:
		return
	var upper: int = 0
	var lowest_upper_top: float = INF
	var highest_fixed_top: float = -INF
	for b in sk.beams:
		var top: float = maxf((b.a as Vector3).y, (b.b as Vector3).y)
		if b.upper:
			upper += 1
			lowest_upper_top = minf(lowest_upper_top, top)
		else:
			highest_fixed_top = maxf(highest_fixed_top, top)
	var third: float = float(sk.beams.size()) / 3.0
	check(absf(float(upper) - third) <= 1.0, "%s: a third of the beams falls in stage 3 (%d of %d)"
		% [kind, upper, sk.beams.size()])
	check(highest_fixed_top <= lowest_upper_top + 0.001,
		"%s: no standing beam reaches above a fallen one (removed from the top)" % kind)
	check(sk.hull_decays and sk.stones.is_empty(), "%s: wooden skeleton, shell decays" % kind)
	(made[0] as Node).free()


func test_stage_views() -> void:
	var made: Array = _skeleton()
	var sk: BuildingSkeleton = made[1]
	if sk == null:
		check(false, "skeleton built from the model")
		return
	var hull: MeshInstance3D = sk._hull[0]
	sk.show_destruction_stage(0)
	check(hull.visible and not sk._fixed.visible and not sk._upper.visible,
		"finished and whole: shell only")
	check(not hull.get_surface_override_material(0) is ShaderMaterial,
		"a whole shell keeps the model's own material")
	sk.show_destruction_stage(1)
	check(hull.visible and sk._fixed.visible and sk._upper.visible, "stage 1: shell with holes, full skeleton")
	check(hull.get_surface_override_material(0) is ShaderMaterial, "stage 1 cuts the shell with the decay shader")
	sk.show_destruction_stage(2)
	check(hull.visible and sk._upper.visible, "stage 2: skeleton still whole")
	sk.show_destruction_stage(3)
	check(not hull.visible and sk._fixed.visible and not sk._upper.visible,
		"stage 3: no shell, top third of the beams gone")
	sk.show_build_stage(1)
	check(not hull.visible and sk._fixed.visible and not sk._upper.visible, "build 1 = reduced skeleton")
	sk.show_build_stage(2)
	check(not hull.visible and sk._upper.visible, "build 2 = full skeleton without shell")
	sk.show_build_stage(4)
	check(hull.visible and sk._upper.visible, "build 4 = like destruction stage 1")
	sk.show_destruction_stage(0)
	check(not hull.get_surface_override_material(0) is ShaderMaterial, "repaired: own material again")
	(made[0] as Node).free()


func test_tile_score_prefers_high_tiles() -> void:
	var low: float = 0.0
	var high: float = 0.0
	var n: int = 0
	for x in range(-12, 12):
		for z in range(-6, 6):
			var wall: Vector3 = Vector3(0.0, 0.0, 1.0)
			var s_low: float = BuildingSkeleton.tile_at(Vector3(x * 0.37, 0.3, z * 1.7), wall, 3.0).score
			var s_high: float = BuildingSkeleton.tile_at(Vector3(x * 0.37, 2.8, z * 1.7), wall, 3.0).score
			check(s_low >= 0.0 and s_low <= 1.0 and s_high >= 0.0 and s_high <= 1.0, "score in 0..1")
			low += s_low
			high += s_high
			n += 1
	check(high / float(n) < low / float(n), "high pieces score lower, so they fall first")
	var p: Vector3 = Vector3(-1.3, 2.2, 0.7)
	var roof: Vector3 = Vector3(0.3, 0.8, -0.2)
	check(BuildingSkeleton.tile_at(p, roof, 3.0).key == BuildingSkeleton.tile_at(p, roof, 3.0).key
		and BuildingSkeleton.tile_at(p, roof, 3.0).score == BuildingSkeleton.tile_at(p, roof, 3.0).score,
		"piece and score are deterministic")
	var stages: Array[float] = BuildingSkeleton.DECAY_BY_STAGE
	for i in range(1, stages.size()):
		check(stages[i] > stages[i - 1], "each destruction stage cuts more of the shell")


## Shell pieces are triangles (user spec 2026-12-21): every point lies in the piece it
## is given, a piece is the same from every point inside it, and the largest piece has
## at most four times the area of the smallest.
func test_shell_pieces_are_triangles_of_mixed_size() -> void:
	var normals: Array[Vector3] = [Vector3(1, 0, 0), Vector3(0, 1, 0), Vector3(0, 0, -1),
		Vector3(0.4, 0.8, 0.1).normalized(), Vector3(0.9, 0.2, -0.5).normalized()]
	var areas: Dictionary = {}
	var outside: int = 0
	var mismatched: int = 0
	var halves: int = 0
	for n in normals:
		var t1: Vector3 = n.cross(Vector3(0.31, 0.57, 0.76)).normalized()
		var t2: Vector3 = n.cross(t1)
		for a in range(-40, 40):
			for b in range(-40, 40):
				var p: Vector3 = Vector3(0.2, 1.1, -0.4) + t1 * (a * 0.113) + t2 * (b * 0.097)
				var piece: Dictionary = BuildingSkeleton.tile_at(p, n, 3.0)
				var c: PackedVector2Array = piece.corners
				if c.size() != 3:
					outside += 1
					continue
				var area: float = absf((c[1] - c[0]).cross(c[2] - c[0])) * 0.5
				var key: Vector3i = piece.key
				var id: String = "%s|%s" % [key, piece.axis]
				if areas.has(id) and absf(float(areas[id]) - area) > 1e-6:
					mismatched += 1
				areas[id] = area
				# The piece holds the point (back on the plane of the face).
				var corners: Array[Vector3] = BuildingSkeleton.tile_corners({"axis": piece.axis,
					"n": n, "p0": p, "corners": c})
				var e1: Vector3 = corners[1] - corners[0]
				var e2: Vector3 = corners[2] - corners[0]
				var v: Vector3 = p - corners[0]
				var d00: float = e1.dot(e1)
				var d01: float = e1.dot(e2)
				var d11: float = e2.dot(e2)
				var den: float = d00 * d11 - d01 * d01
				var u: float = (d11 * v.dot(e1) - d01 * v.dot(e2)) / den
				var w: float = (d00 * v.dot(e2) - d01 * v.dot(e1)) / den
				var off_plane: float = absf(v.dot(n))
				if u < -0.001 or w < -0.001 or u + w > 1.001 or off_plane > 0.001:
					outside += 1
	var smallest: float = INF
	var largest: float = 0.0
	var full: float = 0.0
	for area in areas.values():
		smallest = minf(smallest, float(area))
		largest = maxf(largest, float(area))
	for area in areas.values():
		if float(area) < (smallest + largest) * 0.5:
			halves += 1
	check(outside == 0, "every point lies in its piece (%d outside)" % outside)
	check(mismatched == 0, "a piece is the same from every point inside it (%d)" % mismatched)
	check(areas.size() > 500, "many pieces sampled (%d)" % areas.size())
	check(largest <= smallest * 4.0, "largest piece at most 4x the smallest (%.3f / %.3f = %.2f)"
		% [largest, smallest, largest / smallest])
	check(largest >= smallest * 2.5, "pieces differ in size (%.2f)" % (largest / smallest))
	check(halves > areas.size() / 5 and halves < areas.size() * 4 / 5,
		"some pieces are halved triangles (%d of %d)" % [halves, areas.size()])


func test_stone_circle_loses_stones() -> void:
	var made: Array = _skeleton(&"ritual_chamber")
	var sk: BuildingSkeleton = made[1]
	if sk == null:
		check(false, "ritual chamber: skeleton built from the model")
		return
	check(sk.beams.is_empty() and sk._fixed == null, "a stone circle has no beams")
	check(not sk.hull_decays and not sk.collapses_completely(), "its platform stays whole")
	check(sk.stones.size() == 7, "seven stones found in the model (%d)" % sk.stones.size())
	for st in sk.stones:
		check(not sk._hull.has(st.mesh), "stone %s is not part of the shell" % (st.node as Node).name)
		check((st.b as Vector3).y > (st.a as Vector3).y + 0.5, "stone %s stands upright" % (st.node as Node).name)
	var shown: Array[int] = []
	for stage in range(4):
		sk.show_destruction_stage(stage)
		shown.append(_visible_stones(sk))
	check(shown[0] == 7, "finished: all stones stand")
	for i in range(1, 4):
		check(shown[i] < shown[i - 1], "destruction stage %d loses more stones (%d)" % [i, shown[i]])
	check(shown[3] >= 1, "stage 3 still leaves a stone")
	var built: Array[int] = []
	for stage in range(1, 5):
		sk.show_build_stage(stage)
		built.append(_visible_stones(sk))
		check(sk._hull[0].visible, "build stage %d shows the platform" % stage)
	for i in range(1, 4):
		check(built[i] > built[i - 1], "building raises more stones")
	# The stone that stays longest is the one raised first.
	sk.show_destruction_stage(3)
	var last: Array = []
	for st in sk.stones:
		if (st.node as Node3D).visible:
			last.append(st.node)
	sk.show_build_stage(1)
	for n in last:
		check((n as Node3D).visible, "the last standing stone is the first raised")
	(made[0] as Node).free()


func _visible_stones(sk: BuildingSkeleton) -> int:
	var n: int = 0
	for st in sk.stones:
		if (st.node as Node3D).visible:
			n += 1
	return n

# ============================================================================
# Aus test_work_fx.gd (2026-12-13 zusammengelegt).
# Work effects of buildings (user spec 2026-12-11, BuildingWorkFx): which models
# ship effect points, that the node is built from them, and WHEN a building counts
# as working (Building.is_working()): a hut bringing forth braves, a camp with a
# trainee inside, a forester growing a tree, a workshop building a vehicle. The look
# itself is checked with tests/diag_village_models.gd -- <dir> arbeit (needs a
# renderer).
# ============================================================================

const TICK: float = 0.1
const MAX_TICKS: int = 3000

const HUT_SCENE: PackedScene = preload("res://scenes/buildings/hut.tscn")
const WARRIOR_CAMP_SCENE: PackedScene = preload("res://scenes/buildings/warrior_camp.tscn")
const FORESTER_SCENE: PackedScene = preload("res://scenes/buildings/forester.tscn")
const WORKSHOP_SCENE: PackedScene = preload("res://scenes/buildings/workshop.tscn")
const BRAVE_SCENE: PackedScene = preload("res://scenes/units/brave.tscn")


func _make_world() -> Dictionary:
	var td: TerrainData = TerrainData.new()
	for i in range(td.heights.size()):
		td.heights[i] = 5.0
	var nav: NavGrid = NavGrid.new(td)
	var tribe: Tribe = Tribe.new(0)
	var tm: TreeManager = TreeManager.new()
	tm.setup(td, nav)
	var wpm: WoodPileManager = WoodPileManager.new()
	wpm.setup(td)
	var um: UnitManager = UnitManager.new()
	um.setup(td, nav, [tribe] as Array[Tribe], tm, wpm)
	var bm: BuildingManager = BuildingManager.new()
	bm.setup(td, nav, um, wpm)
	um.building_manager = bm
	return {"tribe": tribe, "unit_manager": um, "building_manager": bm,
		"tree_manager": tm, "wood_pile_manager": wpm}


func _free_world(w: Dictionary) -> void:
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


# --- Effect files and the node built from them ----------------------------------------

func test_which_kinds_ship_effects() -> void:
	for kind in [&"hut", &"hut1", &"hut2", &"hut3", &"hut4", &"warrior_camp",
			&"firewarrior_camp", &"temple", &"forester", &"training_hall", &"workshop",
			&"airship_wharf", &"fireram_workshop", &"ritual_chamber", &"totem"]:
		check(BuildingWorkFx.has_effects(kind), "%s ships work effects" % kind)
	# User spec: watchtower, wood depot and reincarnation site need none.
	for kind in [&"watchtower", &"wood_depot", &"reincarnation_site", &""]:
		check(not BuildingWorkFx.has_effects(kind), "%s has no work effects" % kind)


func test_node_is_built_from_the_file() -> void:
	var emitters: Array = BuildingWorkFx._data(&"workshop")
	var kinds: Dictionary = {}
	var quads: int = 0
	for e in emitters:
		kinds[e["art"]] = true
		quads += int(BuildingWorkFx.KINDS[e["art"]]["count"])
	check(kinds.has("rauch") and kinds.has("funken") and kinds.has("staub"),
		"the workshop smokes, sparks and raises dust")
	var fx: BuildingWorkFx = BuildingWorkFx.create(&"workshop", 7)
	check(fx != null, "the effects node is built")
	if fx == null:
		return
	check(fx.get_child_count() == kinds.size(), "one MultiMesh per effect kind")
	var built: int = 0
	for child in fx.get_children():
		var inst: MultiMeshInstance3D = child as MultiMeshInstance3D
		check(inst != null and not inst.visible, "an effect group starts hidden")
		if inst != null:
			built += inst.multimesh.instance_count
	check(built == quads, "every emitter got its quads (%d of %d)" % [built, quads])
	check(not fx.is_running(), "nothing runs before the building works")
	check(BuildingWorkFx.create(&"watchtower", 7) == null, "no file, no node")
	fx.free()


# --- When a building works ---------------------------------------------------------------

func test_hut_works_while_bringing_forth_braves() -> void:
	var w: Dictionary = _make_world()
	var hut: Hut = w.building_manager.place(HUT_SCENE, w.tribe, Vector2i(40, 40), 0, true) as Hut
	check(not hut.is_working(), "an empty hut does not work")
	var brave: Unit = w.unit_manager.spawn_unit(BRAVE_SCENE, 0, hut.entrance_world())
	check(hut.admit_crew(brave), "the brave moves in")
	check(hut.is_working(), "a manned hut works")
	hut.paused = true
	check(not hut.is_working(), "not while paused")
	hut.paused = false
	hut.health = int(float(hut.max_health) * 0.5)
	check(not hut.is_usable(), "a damaged hut is out of use (the tick switches the effects off)")
	_free_world(w)


func test_camp_works_while_training() -> void:
	var w: Dictionary = _make_world()
	var camp: TrainingBuilding = w.building_manager.place(
		WARRIOR_CAMP_SCENE, w.tribe, Vector2i(40, 40), 0, true) as TrainingBuilding
	check(not camp.is_working(), "an empty camp does not work")
	var brave: Brave = w.unit_manager.spawn_unit(BRAVE_SCENE, 0, camp.entrance_world()) as Brave
	brave.order_train(camp)
	check(not camp.is_working(), "a brave on its way to the line is not work")
	var ticks: int = 0
	while camp.trainee == null and ticks < MAX_TICKS:
		_tick_world(w)
		ticks += 1
	check(camp.trainee != null, "the brave went in")
	check(camp.is_working(), "a camp with a trainee inside works")
	camp.paused = true
	check(not camp.is_working(), "not while paused")
	camp.paused = false
	while camp.trainee != null and ticks < MAX_TICKS:
		_tick_world(w)
		ticks += 1
	check(not camp.is_working(), "done training: the work stops")
	_free_world(w)


func test_forester_works_while_growing_a_tree() -> void:
	var w: Dictionary = _make_world()
	var f: Forester = w.building_manager.place(
		FORESTER_SCENE, w.tribe, Vector2i(40, 40), 0, true) as Forester
	check(not f.is_working(), "an unstaffed forester does not work")
	f._active_workers = 1
	f._plant_progress = 0.0
	check(f.is_working(), "staffed and growing: works")
	# Area full: the seedling is ready but nobody can plant it.
	f._plant_progress = Forester.PLANT_WORK_PER_TREE
	check(not f.is_working(), "a finished seedling that cannot be planted is not work")
	f.paused = true
	f._plant_progress = 0.0
	check(not f.is_working(), "not while paused")
	_free_world(w)


func test_workshop_works_while_building_a_vehicle() -> void:
	var w: Dictionary = _make_world()
	var ws: Workshop = w.building_manager.place(
		WORKSHOP_SCENE, w.tribe, Vector2i(40, 40), 0, true) as Workshop
	check(not ws.is_working(), "an empty workshop does not work")
	var brave: Brave = w.unit_manager.spawn_unit(
		BRAVE_SCENE, 0, ws.entrance_world() + Vector3(1.0, 0.0, 1.0)) as Brave
	brave.order_workshop(ws)
	w.wood_pile_manager.deposit(ws.delivery_point(), 10)
	var ticks: int = 0
	while not ws.production_active and ticks < MAX_TICKS:
		check(not ws.is_working(), "manned but not building yet: no work")
		_tick_world(w)
		ticks += 1
	check(ws.production_active, "the production started")
	check(ws.is_working(), "building a vehicle with a worker inside: works")
	# The worker leaves: the production is lost, the work stops.
	ws.eject_worker(0)
	_tick_world(w)
	check(not ws.is_working(), "nobody inside: no work")
	_free_world(w)
