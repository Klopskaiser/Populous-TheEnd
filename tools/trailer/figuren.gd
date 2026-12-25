extends RefCounted

## Trailer: Figuren aus der Figurenwerkstatt (gymnastikschuh/einheiten/out) zur Laufzeit laden, mit Mipmaps, Fell und
## vereinfachten Netzen fuer die Ferne.

const WERKSTATT: String = "D:/game/gymnastikschuh/einheiten/out/"

static var _fertig: Dictionary = {}


static func _mit_mipmaps(tex: Texture2D, normal: bool) -> Texture2D:
	if not _fertig.has(tex):
		var bild: Image = tex.get_image()
		if bild.is_compressed():
			bild.decompress()
		bild.generate_mipmaps(normal)
		_fertig[tex] = ImageTexture.create_from_image(bild)
		_fertig[_fertig[tex]] = _fertig[tex]
	return _fertig[tex]


static func laden(pfad: String) -> Node3D:
	var doc: GLTFDocument = GLTFDocument.new()
	var st: GLTFState = GLTFState.new()
	if doc.append_from_file(WERKSTATT + pfad, st) != OK:
		push_error("GLB nicht lesbar: " + pfad)
		return null
	var figur: Node3D = doc.generate_scene(st)
	for mi: MeshInstance3D in figur.find_children("*", "MeshInstance3D", true, false):
		for i in mi.mesh.get_surface_count():
			var mat: BaseMaterial3D = mi.mesh.surface_get_material(i) as BaseMaterial3D
			if mat == null:
				continue
			if mi.mesh.surface_get_format(i) & Mesh.ARRAY_FORMAT_COLOR:
				mat.vertex_color_use_as_albedo = true
			for art in [BaseMaterial3D.TEXTURE_ALBEDO, BaseMaterial3D.TEXTURE_NORMAL, BaseMaterial3D.TEXTURE_ROUGHNESS, BaseMaterial3D.TEXTURE_METALLIC]:
				var tex: Texture2D = mat.get_texture(art)
				if tex != null:
					mat.set_texture(art, _mit_mipmaps(tex, art == BaseMaterial3D.TEXTURE_NORMAL))
			mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	return figur


## Fell aus Schalen wie im Kampagnenmenue (campaign_fur.gdshader), fuer die Naehe dichter und ohne den blauen Rand der Nacht.
static func fell(figur: Node3D, schalen: int) -> void:
	for mi: MeshInstance3D in figur.find_children("*", "MeshInstance3D", true, false):
		for i in mi.mesh.get_surface_count():
			var mat: Material = mi.mesh.surface_get_material(i)
			if mat != null and mat.resource_name.begins_with("campaign_fur"):
				var kette: ShaderMaterial = null
				for k in range(schalen, -1, -1):
					var m: ShaderMaterial = ShaderMaterial.new()
					m.shader = load("res://shaders/campaign_fur.gdshader")
					m.set_shader_parameter("shell", float(k) / schalen)
					m.set_shader_parameter("rim_tint", Color(0.85, 0.92, 1.0))
					m.set_shader_parameter("rim", 0.10)
					m.next_pass = kette
					kette = m
				mi.set_surface_override_material(i, kette)


static func spieler(figur: Node3D) -> AnimationPlayer:
	return figur.find_children("*", "AnimationPlayer", true, false)[0]


static func skelett(figur: Node3D) -> Skeleton3D:
	return figur.find_children("*", "Skeleton3D", true, false)[0]


## Dieselbe Figur mit groeberen Stufen fuer die Ferne (die Nahfassungen haben bis zu 1,5 Mio. Dreiecke).
static func stufen(figur: Node3D) -> void:
	for mi: MeshInstance3D in figur.find_children("*", "MeshInstance3D", true, false):
		var alt: ArrayMesh = mi.mesh as ArrayMesh
		if alt == null or alt.surface_get_array_index_len(0) < 6000:
			continue
		var neu: ImporterMesh = ImporterMesh.new()
		for i in alt.get_surface_count():
			neu.add_surface(Mesh.PRIMITIVE_TRIANGLES, alt.surface_get_arrays(i), [], {}, alt.surface_get_material(i), alt.surface_get_name(i),
				alt.surface_get_format(i) & Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS)
		neu.generate_lods(40.0, 60.0, [])
		mi.mesh = neu.get_mesh()
