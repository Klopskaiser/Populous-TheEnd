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
