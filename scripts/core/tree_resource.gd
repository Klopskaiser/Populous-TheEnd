class_name TreeResource extends Node3D

## Wild/planted tree with five growth stages: stage 0 is a SAPLING (0 wood, a
## bare vertical stick planted by the forester) that cannot reproduce; stages
## 1..4 are the four grown stages (klein -> groß) yielding 1/2/3/4 wood. Wood is
## harvested ONE unit at a time: each harvest drops the tree a growth stage (a
## big tree takes four trips); the last unit removes it. Several workers may
## harvest the same tree at once (as many as it has wood, so max 4 on a big
## tree). Growth and reproduction are driven by the TreeManager. Growth is
## CONTINUOUS and deterministic: `growth` (in stages) advances by ground
## factor / GROWTH_TIME per second; the WOOD stage is floor(growth) (still the
## four yield stages), while the model scale interpolates smoothly between the
## stage scales — applied in quantised steps (~every 0.5 s on the fastest
## grower) to keep transform updates cheap. Trees do not block the NavGrid
## (thin obstacles). Fire (spells, lava) IGNITES a tree: it burns down and is
## destroyed completely, yielding no wood.
##
## Tree TYPES (Balance.TREE_TYPE_PARAMS; every type has a HOME ground, the grass
## band via TerrainData.is_grass or the beach via TerrainData.is_sand):
## STANDARD grows everywhere (the only type the forester plants); LEAF grows/
## reproduces faster on grass and slower off it; BAMBOO only lives on grass
## (pause/no sprouts elsewhere), reproduces 3x, stands denser and stops at
## stage 2 (max. 2 wood); PALM only lives on sand, grows 1.5x there and stops at
## stage 3 (max. 3 wood). Each type has its own model slot with a procedural
## fallback; the `on_home` flag is cached and maintained by the TreeManager.
## New types are appended: the save game stores the enum value.
##
## THORN (2026-12-21, user spec "Dornbüsche können angreifbare Hindernisse sein"):
## the thorn bush of the campaign worlds. It never grows or spreads and is placed
## full-grown by a world or mission. Unlike every other type it BLOCKS: the
## TreeManager makes the cells within Balance "blocks" cells around it solid in the
## NavGrid while it stands. Braves clear it like a tree (2 wood, it shrinks with the
## first cut), fire burns it down, and then the way is open. reach_extra() lets
## the braves cut it from outside the blocked cells. Since 2026-12-22 also on some
## skirmish maps (MapFlora).
##
## FERN (user spec 2026-12-22): undergrowth on any ground but sand. Grows twice as fast
## as the standard tree through the same four stages, but only the last one holds wood
## (one). Below that it is no wood at all: no fell order takes it, no ring marks it, a
## click goes through to the ground. Bolts, fire and storms destroy it at any stage, and
## the workers of a building site clear it at any stage (TreeManager.clear_tree).
##
## MAGIC_THORN (user spec 2026-12-24, mission I.5): blocks like the thorn bush, holds no wood
## and nothing harms it but the flame of a FIRE RAM ("ram_only"). Every burst takes a stage
## (sear), the burst on stage 0 sets it alight for good. Any other fire only licks at it for a
## moment (SINGE_TIME) and goes out.

enum TreeType {STANDARD, LEAF, BAMBOO, PALM, THORN, FERN, MAGIC_THORN}

const MAX_STAGE: int = 4
## Remaining wood per stage: 0 = sapling (0), then 1/2/3/4.
const YIELDS: Array[int] = Balance.TREE_YIELDS
## Seconds per growth stage at ground factor 1.0 (deterministic).
const GROWTH_TIME: float = Balance.TREE_GROWTH_TIME
## Growth distance between applied visual scale updates. Derivation: the
## fastest grower (leaf on grass, factor 1.5) takes 50 s per stage, so 0.01
## stages ~= 0.5 s — one transform update per half second at the fastest, and
## correspondingly fewer on slower trees (instead of one per 30-Hz tick).
const GROWTH_SCALE_QUANT: float = 0.01
## How long a burning tree stays alight before it is destroyed.
const BURN_TIME: float = 1.8
## How long the flame shows on a magic thorn bush that fire touched without burning it down.
const SINGE_TIME: float = 0.7

## Growth hot-path caches (grow_tick runs per tree per 30-Hz tick — the
## Balance dictionary lookups live here instead, refreshed only when type or
## ground change via the setters below).
var _max_stage: int = 4
## Width factor of the model (Balance.TREE_TYPE_PARAMS.girth, 1 = as built).
var _girth: float = 1.0
## Wood per stage of this type (YIELDS, unless the type brings its own "yields").
var _yields: Array = YIELDS
var _undergrowth: bool = false
var _ram_only: bool = false
var _rate: float = 1.0 / Balance.TREE_GROWTH_TIME

var type: TreeType = TreeType.STANDARD:
	set(value):
		type = value
		_refresh_growth_cache()
## Cached ground flag: the tree stands on its type's home ground (grass band,
## sand for the palm). Set by the TreeManager on spawn/register and refreshed
## when the terrain deforms under the tree.
var on_home: bool = true:
	set(value):
		on_home = value
		_refresh_growth_cache()
		if keeper != null:
			keeper.note_growth(self)

## Continuous growth progress in STAGES [0, max_stage]; the wood stage is its
## floor. Advances deterministically in grow_tick — no growth randomness.
var growth: float = 0.0
## Wood stage = floor(growth), kept as an int for all yield/claim consumers.
var stage: int = 0
## Growth value the visual scale was last applied at (quantisation anchor).
var _scaled_growth: float = -1.0
## Workers currently harvesting this tree; untyped entries (may be freed).
var claimers: Array = []
## Set once when the last wood is taken (or when it burns) — guards late
## references while the node awaits queue_free.
var felled_flag: bool = false
## Burning countdown (> 0 while alight); the TreeManager destroys it at the end.
var _burn_time: float = 0.0
## Countdown of the harmless flame on a magic thorn bush (visual only).
var _singe_time: float = 0.0

## The TreeManager this tree is registered with (untyped: it preloads the tree's scene). It
## hears when the tree starts to grow or to burn, so that it need not look at the others.
var keeper = null
## On the keeper's list of growing trees, and its clock when the tree last grew.
var growing: bool = false
var grown_at: float = 0.0

var _crown: MeshInstance3D = null
var _trunk_mat: StandardMaterial3D = null
var _crown_mat: StandardMaterial3D = null

## Shared procedural fallback resources (meshes/materials), built once PER TYPE
## and reused by every tree instead of 2 mesh + 2 material instances per tree.
## ignite() localises the crown material before tinting it, so a burning tree
## does not recolour the whole forest.
static var _shared_visuals: Dictionary = {}


func _params() -> Dictionary:
	return Balance.TREE_TYPE_PARAMS[type]


func _refresh_growth_cache() -> void:
	var p: Dictionary = Balance.TREE_TYPE_PARAMS[type]
	_max_stage = int(p.max_stage)
	_girth = float(p.get("girth", 1.0))
	_yields = p.get("yields", YIELDS)
	_undergrowth = bool(p.get("undergrowth", false))
	_ram_only = bool(p.get("ram_only", false))
	_rate = float(p.growth_home if on_home else p.growth_off) / GROWTH_TIME


## Highest growth stage this type reaches (bamboo stops at 2 = max. 2 wood,
## the palm at 3).
func max_stage() -> int:
	return _max_stage


## Wood still in the tree (a sapling holds none, a fern only when full-grown).
func wood_yield() -> int:
	return _yields[stage]


## Undergrowth (the fern): stands among the trees without counting as one - not for the
## spacing and spreading of the others, not as wood nearby, not on the minimap.
func is_undergrowth() -> bool:
	return _undergrowth


## The magic thorn bush: only a fire ram's flame harms it.
func is_ram_only() -> bool:
	return _ram_only


## Stands for wood: a real tree, neither undergrowth nor a magic thorn bush (counts of trees
## nearby, the groves of the AI, the nearest tree).
func is_wood_tree() -> bool:
	return not _undergrowth and not _ram_only


## A thorn bush of either kind: what a fire ram burns on a right-click.
func is_thorn() -> bool:
	return type == TreeType.THORN or _ram_only


## May a fell order take this tree? Everything but undergrowth without wood and magic thorns.
func is_fellable() -> bool:
	return not felled_flag and not _ram_only and not (_undergrowth and wood_yield() <= 0)


## Cells around the tree's own cell it closes for walking (Balance "blocks", 0 for
## every real tree).
func blocked_cells() -> int:
	return int(_params().get("blocks", 0))


## How much farther than Brave.CHOP_RANGE a worker may stand to cut it: from the
## edge of the cells it blocks.
func reach_extra() -> float:
	return float(blocked_cells()) * TerrainData.CELL_SIZE


## Seconds per single harvest; bigger trees take a bit longer.
func chop_time() -> float:
	if _undergrowth and wood_yield() <= 0:
		return Balance.FERN_CLEAR_TIME
	return 1.5 + 0.5 * float(wood_yield())


## Takes one unit of wood: the tree drops a growth stage; the last unit marks it
## felled (the TreeManager removes it). A sapling / burning tree yields nothing.
func harvest_one() -> int:
	if felled_flag or wood_yield() <= 0:
		return 0
	if wood_yield() > 1:
		set_stage(stage - 1)
	else:
		felled_flag = true
	return 1


# --- Claims (parallel harvesting) ---------------------------------------------

## A tree supports as many parallel harvesters as it has wood (max 4); a sapling
## (0 wood) and a burning tree cannot be claimed.
func can_claim() -> bool:
	_prune_claimers()
	return not felled_flag and not is_burning() and claimers.size() < wood_yield()


func add_claimer(worker: Object) -> void:
	if not (worker in claimers):
		claimers.append(worker)


func remove_claimer(worker: Object) -> void:
	claimers.erase(worker)


func _prune_claimers() -> void:
	claimers = claimers.filter(func(w: Variant) -> bool:
		return w != null and is_instance_valid(w))


## Sets the wood stage directly (spawn, harvest): growth snaps to the stage
## boundary and the visual scale is applied immediately.
func set_stage(p_stage: int) -> void:
	set_growth(float(clampi(p_stage, 0, max_stage())))


## Sets the continuous growth progress (in stages) and syncs the wood stage,
## crown visibility and visual scale.
func set_growth(g: float) -> void:
	growth = clampf(g, 0.0, float(max_stage()))
	stage = mini(int(growth), max_stage())
	# The sapling (stage 0) is a bare stick — no crown yet.
	if _crown != null:
		_crown.visible = stage >= 1
	_sync_click_body()
	_apply_growth_scale(true)
	if keeper != null:
		keeper.note_growth(self)


## Called by the TreeManager tick. Growth is CONTINUOUS: `growth` advances by
## growth_rate() stages per second (no randomness); the wood stage is its
## floor. Rate 0 (bamboo off grass, palm off sand) is a clean pause; a terrain deformation
## takes effect on the next tick. Saplings grow like any other tree — they
## just have one extra stage. The visual scale is applied in quantised steps
## (GROWTH_SCALE_QUANT) so a 30-Hz tick does not touch the transform.
func grow_tick(delta: float) -> void:
	var cap: float = float(max_stage())
	if growth >= cap:
		return
	var rate: float = growth_rate()
	if rate <= 0.0:
		return
	growth = minf(growth + delta * rate, cap)
	var new_stage: int = mini(int(growth), max_stage())
	if new_stage != stage:
		stage = new_stage
		if _crown != null:
			_crown.visible = stage >= 1
		_sync_click_body()
	_apply_growth_scale(false)


## Is there growing left to do on this ground?
func wants_growth() -> bool:
	return _rate > 0.0 and growth < float(_max_stage)


## Continuous growth speed in stages per second: ground factor / GROWTH_TIME
## (cached; refreshed when type or ground change).
func growth_rate() -> float:
	return _rate


## Applies the interpolated model scale, quantised: outside of forced syncs
## the transform is only touched after GROWTH_SCALE_QUANT stages of progress
## (~0.5 s on the fastest grower) — per tick this is a single float compare.
func _apply_growth_scale(force: bool) -> void:
	if not force and growth - _scaled_growth < GROWTH_SCALE_QUANT:
		return
	_scaled_growth = growth
	scale = _scale_for(_growth_scale())


## Node scale for the growth scale `s`: height `s`, width `s` times the type's girth.
func _scale_for(s: float) -> Vector3:
	return Vector3(s * _girth, s, s * _girth)


## Model scale at the current growth: linear blend between the neighbouring
## stage scales (continuous visual growth instead of four jumps).
func _growth_scale() -> float:
	var scales: Array = _params().stage_scales
	var last: int = scales.size() - 1
	if growth >= float(last):
		return float(scales[last])
	var i: int = int(growth)
	return lerpf(float(scales[i]), float(scales[i + 1]), growth - float(i))


# --- Burning (fire spells / lava) ---------------------------------------------

func is_burning() -> bool:
	return _burn_time > 0.0


## Is there a flame to draw: burning down, or fire licking at a magic thorn bush.
func shows_flame() -> bool:
	return _burn_time > 0.0 or _singe_time > 0.0


## Flame size for the shared StatusFxRenderer billboard; scale.y already
## carries growth stage x burn shrink, so the flame shrinks with the tree.
func burn_fx_scale() -> float:
	if _burn_time <= 0.0:
		return 1.2 * clampf(_singe_time / SINGE_TIME, 0.0, 1.0) + 0.3   # dies down
	return maxf(2.2 * scale.y, 0.5)


## Flame anchor at the (shrinking) crown centre.
func burn_fx_height() -> float:
	return maxf(1.9 * scale.y, 0.3)


## Sets the tree alight (fireball, firestorm, lightning, lava). It stops being
## harvestable at once (claimers drop), plays a short burn and is then destroyed
## by the TreeManager (no wood). Re-igniting an already burning tree does nothing.
## On a magic thorn bush the fire goes out again (singe).
func ignite() -> void:
	if felled_flag or is_burning():
		return
	if _ram_only:
		singe()
		return
	_catch_fire()


## Fire that does no harm: a flame for SINGE_TIME.
func singe() -> void:
	_singe_time = SINGE_TIME
	if keeper != null:
		keeper.note_burning(self)


## One flame burst of a fire ram on a magic thorn bush: it loses a stage, the burst on the
## last one sets it alight. Returns true when it caught fire for good.
func sear() -> bool:
	if felled_flag or is_burning():
		return false
	if stage > 0:
		set_stage(stage - 1)
		singe()
		return false
	_catch_fire()
	return true


func _catch_fire() -> void:
	_burn_time = BURN_TIME
	claimers.clear()
	if keeper != null:
		keeper.note_burning(self)
	if is_inside_tree():
		var audio: Node = get_node_or_null("/root/AudioManager")
		if audio != null:
			audio.play_sfx(&"tree_burning", position, 200)
	if _crown_mat != null:
		# The crown material is SHARED between all trees of this type — localise
		# it before tinting, otherwise the whole forest turns ember-coloured.
		_crown_mat = _crown_mat.duplicate() as StandardMaterial3D
		if _crown != null:
			_crown.material_override = _crown_mat
		_crown_mat.albedo_color = Color(0.55, 0.2, 0.08)
		_crown_mat.emission_enabled = true
		_crown_mat.emission = Color(1.0, 0.45, 0.08)
		_crown_mat.shading_mode = BaseMaterial3D.SHADING_MODE_PER_PIXEL


## Advances the burn; returns true once the tree is spent (ready to remove).
## Driven by the TreeManager tick.
func burn_tick(delta: float) -> bool:
	if _burn_time <= 0.0:
		_singe_time = maxf(_singe_time - delta, 0.0)
		return false
	_burn_time -= delta
	# Shrink and flicker while burning down.
	var t: float = clampf(_burn_time / BURN_TIME, 0.0, 1.0)
	scale = _scale_for(_growth_scale() * maxf(t, 0.05))
	if _crown_mat != null:
		_crown_mat.emission_energy_multiplier = 1.5 + randf() * 1.5
	if _burn_time <= 0.0:
		felled_flag = true
		return true
	return false


func _ready() -> void:
	_create_visuals()
	_create_click_body()
	set_growth(growth)   # apply crown visibility now that the mesh exists


## User-provided model per type (assets/models/trees, model_path()) when present, otherwise a procedural fallback:
## STANDARD = trunk + cone crown, LEAF = trunk + sphere crown (lighter green),
## BAMBOO = thin tall stalk + small leaf tuft, PALM = slim tall trunk + flat crown. Growth stages scale the whole node either
## way; the burn flicker/crown-hiding only applies to the procedural crown (the
## glb still shrinks while burning — _crown/_crown_mat stay null-guarded).
## Fallback meshes/materials are shared statics per type (see _shared_visuals).
func _create_visuals() -> void:
	if type == TreeType.FERN and _create_fern():
		return
	var model: Node3D = AssetLibrary.instantiate_model(model_path())
	if model != null:
		if _params().has("variants"):
			# Same reason as the thorn bush below: neighbours of one look face different ways.
			model.rotation.y = GroundDecor.hash01(int(floor(position.x)), int(floor(position.z)), 77) * TAU
		if is_thorn():
			# Each bush turned and nudged by its place, so a thicket is no row of copies.
			var cx: int = int(floor(position.x))
			var cz: int = int(floor(position.z))
			model.rotation.y = GroundDecor.hash01(cx, cz, 73) * TAU
			model.position = Vector3(GroundDecor.hash01(cx, cz, 74) - 0.5, 0.0,
				GroundDecor.hash01(cx, cz, 75) - 0.5) * 0.7
		add_child(model)
		return
	var vis: Dictionary = _fallback_visuals(type)
	var trunk: MeshInstance3D = MeshInstance3D.new()
	trunk.mesh = vis.trunk_mesh
	_trunk_mat = vis.trunk_mat
	trunk.material_override = _trunk_mat
	trunk.position.y = vis.trunk_y
	add_child(trunk)

	_crown = MeshInstance3D.new()
	_crown.mesh = vis.crown_mesh
	_crown_mat = vis.crown_mat   # shared — ignite() localises before tinting
	_crown.material_override = _crown_mat
	_crown.position.y = vis.crown_y
	add_child(_crown)


## Model file of this tree. A type with "variants" (fir: spruce or pine, leaf tree: lime or
## birch, bamboo, palm, fern) picks one by its cell (hash, no randf()), so a loaded game shows the same wood. Looks
## only: growth, wood and spacing belong to the type.
func model_path() -> String:
	var p: Dictionary = _params()
	var variants: Array = p.get("variants", [p.model])
	var pick: float = GroundDecor.hash01(int(floor(position.x)), int(floor(position.z)), 76)
	return String(variants[mini(int(pick * variants.size()), variants.size() - 1)])


## The fern meshes used as trees, per model file, loaded once: the two larger ones of
## ferns.glb (the small fern_1 is ground decor only) and both of ferns_bracken.glb.
static var _fern_meshes: Dictionary[String, Array] = {}
const FERN_MESHES: Array[String] = ["fern_2", "fern_3", "bracken_1", "bracken_2"]


static func _load_fern_meshes(path: String) -> Array:
	if not _fern_meshes.has(path):
		var found: Array = []
		var scene: Node3D = AssetLibrary.instantiate_model(path)
		if scene != null:
			for mesh_name in FERN_MESHES:
				var mi: MeshInstance3D = scene.find_child(mesh_name, true, false) as MeshInstance3D
				if mi != null and mi.mesh != null:
					found.append(mi.mesh)
			scene.free()
		_fern_meshes[path] = found
	return _fern_meshes[path]


## A fern shows one of the two meshes of its variant, turned by its place (hash, no randf()).
## False when the model is missing (the tree falls back to the procedural one).
func _create_fern() -> bool:
	var meshes: Array = _load_fern_meshes(model_path())
	if meshes.is_empty():
		return false
	var cx: int = int(floor(position.x))
	var cz: int = int(floor(position.z))
	var fern: MeshInstance3D = MeshInstance3D.new()
	fern.mesh = meshes[int(GroundDecor.hash01(cx, cz, 71) * 0.999 * float(meshes.size()))]
	fern.rotation.y = GroundDecor.hash01(cx, cz, 72) * TAU
	add_child(fern)
	return true


## Builds (once) and returns the shared fallback resources for a type.
static func _fallback_visuals(t: TreeType) -> Dictionary:
	if _shared_visuals.has(t):
		return _shared_visuals[t]
	var vis: Dictionary = {}
	match t:
		TreeType.BAMBOO:
			# Thin tall yellow-green stalk with a small leaf-tuft cone on top.
			var stalk: CylinderMesh = CylinderMesh.new()
			stalk.top_radius = 0.05
			stalk.bottom_radius = 0.08
			stalk.height = 2.6
			var stalk_mat: StandardMaterial3D = StandardMaterial3D.new()
			stalk_mat.albedo_color = Color(0.55, 0.62, 0.24)
			var tuft: CylinderMesh = CylinderMesh.new()
			tuft.top_radius = 0.0
			tuft.bottom_radius = 0.35
			tuft.height = 0.6
			var tuft_mat: StandardMaterial3D = StandardMaterial3D.new()
			tuft_mat.albedo_color = Color(0.35, 0.55, 0.2)
			vis = { "trunk_mesh": stalk, "trunk_mat": stalk_mat, "trunk_y": 1.3,
				"crown_mesh": tuft, "crown_mat": tuft_mat, "crown_y": 2.8 }
		TreeType.PALM:
			# Slim tall grey-brown trunk with a flat, wide frond crown on top.
			var palm_trunk: CylinderMesh = CylinderMesh.new()
			palm_trunk.top_radius = 0.07
			palm_trunk.bottom_radius = 0.12
			palm_trunk.height = 2.2
			var palm_trunk_mat: StandardMaterial3D = StandardMaterial3D.new()
			palm_trunk_mat.albedo_color = Color(0.5, 0.42, 0.3)
			var fronds: CylinderMesh = CylinderMesh.new()
			fronds.top_radius = 0.1
			fronds.bottom_radius = 0.95
			fronds.height = 0.4
			var fronds_mat: StandardMaterial3D = StandardMaterial3D.new()
			fronds_mat.albedo_color = Color(0.25, 0.5, 0.18)
			vis = { "trunk_mesh": palm_trunk, "trunk_mat": palm_trunk_mat, "trunk_y": 1.1,
				"crown_mesh": fronds, "crown_mat": fronds_mat, "crown_y": 2.3 }
		TreeType.LEAF:
			# Standard trunk with a round, lighter-green sphere crown.
			var trunk: CylinderMesh = CylinderMesh.new()
			trunk.top_radius = 0.12
			trunk.bottom_radius = 0.16
			trunk.height = 1.0
			var trunk_mat: StandardMaterial3D = StandardMaterial3D.new()
			trunk_mat.albedo_color = Color(0.4, 0.27, 0.15)
			var ball: SphereMesh = SphereMesh.new()
			ball.radius = 0.9
			ball.height = 1.8
			var ball_mat: StandardMaterial3D = StandardMaterial3D.new()
			ball_mat.albedo_color = Color(0.3, 0.55, 0.2)
			vis = { "trunk_mesh": trunk, "trunk_mat": trunk_mat, "trunk_y": 0.5,
				"crown_mesh": ball, "crown_mat": ball_mat, "crown_y": 2.0 }
		_:
			# STANDARD: trunk + cone crown (unchanged look).
			var trunk_s: CylinderMesh = CylinderMesh.new()
			trunk_s.top_radius = 0.12
			trunk_s.bottom_radius = 0.16
			trunk_s.height = 1.0
			var trunk_mat_s: StandardMaterial3D = StandardMaterial3D.new()
			trunk_mat_s.albedo_color = Color(0.4, 0.27, 0.15)
			var cone: CylinderMesh = CylinderMesh.new()
			cone.top_radius = 0.0
			cone.bottom_radius = 0.8
			cone.height = 1.8
			var cone_mat: StandardMaterial3D = StandardMaterial3D.new()
			cone_mat.albedo_color = Color(0.15, 0.4, 0.16)
			vis = { "trunk_mesh": trunk_s, "trunk_mat": trunk_mat_s, "trunk_y": 0.5,
				"crown_mesh": cone, "crown_mat": cone_mat, "crown_y": 1.9 }
	_shared_visuals[t] = vis
	return vis


## StaticBody3D on layer 3 (value 4) so right-clicks can target the tree.
func _create_click_body() -> void:
	var body: StaticBody3D = StaticBody3D.new()
	body.name = "ClickBody"
	body.collision_layer = 4
	body.collision_mask = 0
	body.set_meta("tree_resource", self)
	var shape: CollisionShape3D = CollisionShape3D.new()
	var box: BoxShape3D = BoxShape3D.new()
	box.size = Vector3(1.2, 2.8, 1.2)
	if type == TreeType.THORN:
		box.size = Vector3(2.4, 1.4, 2.4)   # wide and low like the bush
	elif type == TreeType.MAGIC_THORN:
		box.size = Vector3(2.4, 2.0, 2.4)
	elif type == TreeType.FERN:
		# Low, and the node's scale comes on top.
		box.size = Vector3(1.0, 0.6, 1.0)
	shape.shape = box
	shape.position.y = box.size.y * 0.5
	body.add_child(shape)
	add_child(body)
	_click_body = body
	_sync_click_body()


var _click_body: StaticBody3D = null


## A click meets a tree only where an order could take it: undergrowth without wood lets
## it through to the ground (a move order among young ferns stays a move order).
func _sync_click_body() -> void:
	if _click_body == null or not _undergrowth:
		return
	var layer: int = 4 if wood_yield() > 0 else 0
	if _click_body.collision_layer != layer:
		_click_body.collision_layer = layer
