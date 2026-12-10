extends TestBase

## Headless tests for the inner skeleton of building models (user spec 2026-12-07,
## BuildingSkeleton): which kinds have one, the top third falls in stage 3 from the
## top down, and the stage switches show/hide shell and beams as specified. The ritual
## chamber is a stone circle: no beams, its shell stays whole, its stones go by rank.
## The look itself is checked with tests/diag_building_decay.gd (needs a renderer).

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
	for x in range(-6, 6):
		for z in range(-6, 6):
			var s_low: float = BuildingSkeleton.tile_score(Vector3i(x, 0, z), 3.0)
			var s_high: float = BuildingSkeleton.tile_score(Vector3i(x, 4, z), 3.0)
			check(s_low >= 0.0 and s_low <= 1.0 and s_high >= 0.0 and s_high <= 1.0, "score in 0..1")
			low += s_low
			high += s_high
			n += 1
	check(high / float(n) < low / float(n), "high tiles score lower, so they fall first")
	check(BuildingSkeleton.tile_score(Vector3i(-3, 2, 5), 3.0) == BuildingSkeleton.tile_score(Vector3i(-3, 2, 5), 3.0),
		"score is deterministic")
	var stages: Array[float] = BuildingSkeleton.DECAY_BY_STAGE
	for i in range(1, stages.size()):
		check(stages[i] > stages[i - 1], "each destruction stage cuts more of the shell")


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
