class_name Totem extends TrainingBuilding

## Totem of the volcano world (user spec 2026-12-10): every tribe has exactly one,
## standing at its base from the start. Followers are sent in like into the ritual
## chamber (they queue, one walks in) and are gone. A sacrifice calms the
## world for Balance.TOTEM_CALM_TIME; what happens without one is TotemWorld's
## business. The totem only counts (Tribe.totem_sacrifices).
##
## Since 2026-12-12 (user spec) the "training" takes TOTEM_SACRIFICE_TIME (3:50):
## the follower stays inside that long and is gone afterwards, but the sacrifice
## COUNTS the moment he walks in. Meanwhile the next ones queue up outside, so a
## line keeps the world calm without a gap (230 s inside < 240 s of calm).
##
## It cannot be destroyed, damaged, stormed or torn down: like the reincarnation
## circle it takes no damage from anything and survives a broken or flooded
## foundation (SpellContext.check_terrain_integrity skips it). It goes down with
## its tribe (Tribe.eliminate). Not in the build menu, never built by anybody.
##
## The sacrifice costs no mana and only the follower's own life.

const FOOTPRINT: Vector2i = Balance.TOTEM_FOOTPRINT
const SACRIFICE_TIME: float = Balance.TOTEM_SACRIFICE_TIME

## What the eyes show (set by TotemWorld): calm, the time is running out, unrest.
enum Mood { CALM, WARNING, ANGRY }

const C_STONE: Color = Color(0.30, 0.27, 0.27)
const C_WOOD: Color = Color(0.33, 0.20, 0.12)
const C_WOOD_DARK: Color = Color(0.20, 0.12, 0.08)
const C_BONE: Color = Color(0.86, 0.80, 0.66)
const MOOD_COLORS: Array[Color] = [
	Color(1.0, 0.72, 0.25), Color(1.0, 0.40, 0.10), Color(1.0, 0.08, 0.04)]
const MOOD_ENERGY: Array[float] = [1.2, 2.2, 4.0]
const EYE_MATERIAL: String = "totem_auge"
const CORE_MATERIAL: String = "totem_kern"

var mood: Mood = Mood.CALM
var _eye_material: StandardMaterial3D = null
## The model's glow between the heads, lit by TotemLook while a sacrifice is inside.
var _core_material: StandardMaterial3D = null
## Share of the mood's energy the eyes burn with (TotemLook, 1 = at rest).
var _eye_glow: float = 1.0


func _init() -> void:
	wood_cost = 0
	footprint = FOOTPRINT
	max_health = Balance.TOTEM_HP
	health = max_health
	produces = null   # nobody comes out
	training_time = SACRIFICE_TIME


## The moving heads and wings while a sacrifice is inside (purely visual, see TotemLook).
func _ready() -> void:
	super._ready()
	var look: TotemLook = TotemLook.new()
	look.name = "Look"
	look.totem = self
	add_child(look)


func display_name() -> String:
	return "Totem"


func asset_kind() -> StringName:
	return &"totem"


# --- Invulnerability (like ReincarnationSite) ----------------------------------------

func is_attackable() -> bool:
	return false


func take_damage(_amount: int, _source: int = DMG_GENERIC) -> void:
	pass


func apply_destruction_stages(_count: int) -> void:
	pass


func add_lava_contact(_seconds: float) -> void:
	pass


## Nothing throws a follower out of the totem: no damage reaches it.
func eject_occupants(_killed: bool) -> void:
	pass


# --- Sacrifice ---------------------------------------------------------------------------

func training_mana_rate() -> float:
	return 0.0


## The 3:50 are the totem's own: the shaman's building speed does not shorten them.
func work_speed() -> float:
	return 1.0


## The follower walks in: the sacrifice counts NOW (user spec 2026-12-12), the
## tribe's count goes up and TotemWorld reads it.
func _admit_front() -> void:
	var before: Brave = trainee
	super._admit_front()
	if trainee != null and trainee != before and tribe != null:
		tribe.totem_sacrifices += 1
		if is_inside_tree():
			_play_sfx(&"spell_cast")


## Seconds the follower inside still has (0 = nobody inside).
func sacrifice_time_left() -> float:
	return maxf(_train_timer, 0.0) if is_instance_valid(trainee) else 0.0


# _finish_one stays the base's: the follower is gone (freed, and with `produces`
# null nothing comes out).


## Going down with the tribe: whoever stands in line just walks away.
func destroy() -> void:
	super.eject_occupants(false)
	super.destroy()


# --- Visuals -----------------------------------------------------------------------------

func set_mood(value: Mood) -> void:
	if value == mood:
		return
	mood = value
	_apply_mood()


func _apply_mood() -> void:
	if _eye_material == null:
		return
	_eye_material.albedo_color = MOOD_COLORS[mood]
	_eye_material.emission = MOOD_COLORS[mood]
	_eye_material.emission_energy_multiplier = MOOD_ENERGY[mood] * _eye_glow
	if _core_material != null:
		_core_material.emission = MOOD_COLORS[mood]


## The glow of a sacrifice (TotemLook): `core` = energy of the light between the heads
## (0 = dark), `eyes` = factor on the energy of the eyes.
func set_glow(core: float, eyes: float) -> void:
	_eye_glow = eyes
	if _core_material != null:
		_core_material.emission_energy_multiplier = core
	if _eye_material != null:
		_eye_material.emission_energy_multiplier = MOOD_ENERGY[mood] * eyes


## Hands the model's eyes and core (materials of tools/gebaeude/modelle/totem.py) over to
## this totem's own two materials.
func _take_model_materials(node: Node) -> void:
	if node is MeshInstance3D and (node as MeshInstance3D).mesh != null:
		var mi: MeshInstance3D = node
		for i in range(mi.mesh.get_surface_count()):
			var src: Material = mi.mesh.surface_get_material(i)
			if src == null:
				continue
			if src.resource_name == EYE_MATERIAL:
				mi.set_surface_override_material(i, _eye_material)
			elif src.resource_name == CORE_MATERIAL:
				mi.set_surface_override_material(i, _core_material)
	for child in node.get_children():
		_take_model_materials(child)


## The pole is far taller than the default click box.
func _click_body_height() -> float:
	return 5.5


## A carved pole of three stacked heads on a stone plinth, wings in the tribe's
## colour, horns of bone on top; the eyes glow in the totem's mood. Since 2026-12-25 the
## model totem.glb (tools/gebaeude/modelle/totem.py); the boxes below stand in without it.
## Authored with the faces looking south (+z); the base rotates the mesh root.
func _create_visuals() -> void:
	super._create_visuals()
	_eye_material = _make_material(MOOD_COLORS[mood])
	_eye_material.emission_enabled = true
	if _has_custom_model:
		_core_material = _make_material(Color(0.09, 0.06, 0.05))
		_core_material.emission_enabled = true
		_core_material.emission_energy_multiplier = 0.0
		_apply_mood()
		_take_model_materials(_mesh_root)
		return
	_apply_mood()
	var tribe_color: Color = Unit.TRIBE_COLORS[tribe_id % Unit.TRIBE_COLORS.size()]

	# Plinth: two stone steps.
	_add_cylinder(1.42, 1.50, 0.25, 0.125, C_STONE, 12)
	_add_cylinder(1.15, 1.25, 0.25, 0.375, C_STONE, 12)

	# Three heads, each a little narrower than the one below.
	var y: float = 0.5
	var widths: Array[float] = [1.45, 1.30, 1.15]
	var heights: Array[float] = [1.75, 1.60, 1.45]
	for i in range(3):
		var w: float = widths[i]
		var h: float = heights[i]
		_add_box(Vector3(w, h, w), Vector3(0.0, y + h * 0.5, 0.0), C_WOOD if i != 1 else C_WOOD_DARK)
		# Brow ridge, eyes, snout / beak and a mouth slit on the face (south side).
		var face_z: float = w * 0.5
		_add_box(Vector3(w * 1.04, h * 0.12, 0.10), Vector3(0.0, y + h * 0.78, face_z), C_WOOD_DARK)
		for side in [-1.0, 1.0]:
			var eye: MeshInstance3D = _add_box(Vector3(w * 0.22, h * 0.15, 0.06),
				Vector3(side * w * 0.24, y + h * 0.62, face_z + 0.02), Color.WHITE)
			eye.material_override = _eye_material
			eye.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_add_box(Vector3(w * 0.20, h * 0.34, 0.24 + 0.08 * float(2 - i)),
			Vector3(0.0, y + h * 0.42, face_z + 0.10), C_WOOD_DARK if i != 1 else C_WOOD)
		_add_box(Vector3(w * 0.62, h * 0.07, 0.05), Vector3(0.0, y + h * 0.15, face_z + 0.01), C_BONE)
		y += h

	# Wings on the middle head, in the tribe's colour, with a dark rib on top.
	var wing_y: float = 0.5 + heights[0] + heights[1] * 0.62
	for side in [-1.0, 1.0]:
		var wing: MeshInstance3D = _add_box(Vector3(1.70, 0.85, 0.14),
			Vector3(side * 1.45, wing_y, 0.0), tribe_color)
		wing.rotation.z = -side * 0.22
		var rib: MeshInstance3D = _add_box(Vector3(1.78, 0.14, 0.20),
			Vector3(side * 1.45, wing_y + 0.45, 0.0), C_WOOD_DARK)
		rib.rotation.z = -side * 0.22

	# Crown: a tribe-coloured cap and two bone horns.
	_add_box(Vector3(1.35, 0.26, 1.35), Vector3(0.0, y + 0.13, 0.0), tribe_color)
	for side in [-1.0, 1.0]:
		var horn: MeshInstance3D = MeshInstance3D.new()
		var cone: CylinderMesh = CylinderMesh.new()
		cone.top_radius = 0.0
		cone.bottom_radius = 0.19
		cone.height = 1.25
		cone.radial_segments = 6
		horn.mesh = cone
		horn.material_override = _make_material(C_BONE)
		horn.position = Vector3(side * 0.50, y + 0.80, 0.0)
		horn.rotation.z = -side * 0.42
		_mesh_root.add_child(horn)


func _add_box(size: Vector3, at: Vector3, color: Color) -> MeshInstance3D:
	var mi: MeshInstance3D = MeshInstance3D.new()
	var box: BoxMesh = BoxMesh.new()
	box.size = size
	mi.mesh = box
	mi.material_override = _make_material(color)
	mi.position = at
	_mesh_root.add_child(mi)
	return mi


func _add_cylinder(top: float, bottom: float, height: float, y: float, color: Color,
		segments: int) -> MeshInstance3D:
	var mi: MeshInstance3D = MeshInstance3D.new()
	var cyl: CylinderMesh = CylinderMesh.new()
	cyl.top_radius = top
	cyl.bottom_radius = bottom
	cyl.height = height
	cyl.radial_segments = segments
	mi.mesh = cyl
	mi.material_override = _make_material(color)
	mi.position.y = y
	_mesh_root.add_child(mi)
	return mi
