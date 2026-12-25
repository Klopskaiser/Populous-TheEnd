extends SceneTree

## Trailer, Einstellung 6 (Drehbuch: gymnastikschuh/einheiten/TRAILER.md): der Glutpfad. Die Kamera sinkt durch
## schwarzen Rauch, fliegt zwischen den Schornsteinen der Dampfmaschinenhallen hindurch in die Strasse und bis hinter die
## Drachenmaid, die mit der Zeigekralle einen Papyrus unterschreibt; zwei Techniker halten ihn (werkplatz.gd). Gelaende aus glut_bauen.py.
## Danach entdeckt sie den Spaeher: Feueratem streift die Kamera (atem.gd), sie faellt zu Boden, ein Fingerzeig, und die Dampfpanzer
## rollen von hinten an ihr vorbei ueber die Kamera (kolonne.gd) bis ins Schwarz. Am linken Ufer wird der Wald abgeholzt (forst.gd).
## Eigene Bildnummern ab 0; Bild 0 liegt bei 15,0 s des Gesamtfilms (uebergang.py). Aufruf wie einstellung_5.gd.

const FPS: float = 24.0
const DAUER: float = 24.625
const GROESSE: Vector2i = Vector2i(1920, 1080)
const KARTEN: String = "D:/game/gymnastikschuh/einheiten/out/trailer/karten"
const TEXTUR: String = "D:/game/Populous-TheEnd/assets/textures/terrain/"
const GrosseWelt: GDScript = preload("res://tools/trailer/grosse_welt.gd")
const Pflanzen: GDScript = preload("res://tools/trailer/pflanzen.gd")
const Figuren: GDScript = preload("res://tools/trailer/figuren.gd")
const Werkplatz: GDScript = preload("res://tools/trailer/werkplatz.gd")
const Getriebe: GDScript = preload("res://tools/trailer/getriebe.gd")
const Forst: GDScript = preload("res://tools/trailer/forst.gd")
const N: int = 2048
const BREIT: float = 2560.0
const MITTE_Z: float = -350.0
const SONNE: Vector3 = Vector3(0.30, 0.36, -0.90)
## Die Scheibe am Himmel steht tiefer als das Licht, sonst laege sie ueber dem Bildrand.
const SCHEIBE: Vector3 = Vector3(0.30, 0.20, -0.90)
const HALLE: float = 1.9
## Dampfmaschinenhallen: x, z, Drehung in Grad (0 = Tor nach +z), Rauch (Ballen je Schornstein, 0 = nur einer dichter).
const HALLEN: Array = [
	[-17.5, 96.0, 90.0, 13], [-17.5, 74.0, 90.0, 13], [-17.5, 52.0, 90.0, 13],
	[17.5, 96.0, -90.0, 13], [17.5, 74.0, -90.0, 13], [17.5, 52.0, -90.0, 13], [17.5, 30.0, -90.0, 13],
	[-24.0, -36.0, 35.0, 13], [23.0, -50.0, -25.0, 13], [-6.0, -58.0, 5.0, 13], [-27.0, -66.0, 30.0, 10], [26.0, -70.0, -15.0, 10],
	[88.0, 20.0, -80.0, 9],
]
const VULKANE: Array = [[Vector3(-560, 372, -900), 1.0], [Vector3(640, 270, -1150), 0.7], [Vector3(-1050, 235, -350), 0.6]]

## Zeit, Kamera, Blickpunkt, Blickwinkel, Neigung (Grad). Hoehen ueber der Lava; der Platz liegt auf 2,0 m.
const FAHRT: Array = [
	[0.0, Vector3(40, 148, 362), Vector3(-46, 124, 130), 46.0, 3.0],
	[1.9, Vector3(28, 116, 296), Vector3(-55, 88, 36), 46.0, 2.0],
	[2.7, Vector3(13, 82, 240), Vector3(-36, 44, 70), 46.5, 1.0],
	[3.5, Vector3(-12, 40, 178), Vector3(-19, 15, 80), 47.0, 0.0],
	[4.6, Vector3(-18.9, 18.4, 122), Vector3(-15, 13.5, 60), 48.0, -2.0],
	[6.0, Vector3(-18.6, 16.2, 78), Vector3(-11, 9.5, 24), 48.0, -4.0],
	[7.0, Vector3(-17.4, 14.9, 47.5), Vector3(-5.0, 6.0, 4), 46.0, -4.0],
	[8.0, Vector3(-5.6, 8.6, 25), Vector3(-0.4, 3.8, -1), 41.0, -2.0],
	[8.9, Vector3(-0.15, 4.3, 9.35), Vector3(0.05, 3.35, -0.8), 35.0, 0.0],
	[9.8, Vector3(1.40, 3.35, 3.91), Vector3(0.05, 3.28, -0.6), 32.0, 0.0],
	[10.9, Vector3(1.85, 3.30, 1.85), Vector3(0.08, 3.37, -0.52), 28.5, 0.0],
	[13.1, Vector3(1.86, 3.25, 1.06), Vector3(0.05, 3.41, -0.44), 28.5, 0.5],
	[14.6, Vector3(1.83, 3.25, 1.09), Vector3(0.07, 3.43, -0.36), 28.0, 0.8],
	[15.4, Vector3(1.86, 3.26, 1.22), Vector3(0.08, 3.44, -0.26), 28.5, 1.0],
	[16.3, Vector3(2.02, 3.34, 2.10), Vector3(0.06, 3.38, -0.10), 34.0, -2.0],
	[16.85, Vector3(2.12, 3.42, 2.55), Vector3(0.10, 3.34, 0.0), 38.0, -9.0],
	[17.25, Vector3(2.30, 3.10, 2.75), Vector3(1.10, 4.40, 0.0), 41.0, -34.0],
	[17.60, Vector3(2.25, 2.25, 3.05), Vector3(1.30, 4.00, 0.0), 42.0, -20.0],
	[17.80, Vector3(2.05, 2.36, 3.02), Vector3(0.50, 3.25, 0.0), 42.0, 14.0],
	[18.05, Vector3(2.00, 2.20, 3.00), Vector3(0.58, 3.12, 0.0), 42.0, 9.0],
	[18.7, Vector3(2.00, 2.19, 3.00), Vector3(0.36, 3.05, 0.0), 37.5, 6.5],
	[20.6, Vector3(2.00, 2.19, 2.98), Vector3(0.40, 3.04, 0.0), 37.0, 6.0],
	[22.4, Vector3(2.00, 2.19, 2.97), Vector3(0.64, 3.02, 0.0), 38.0, 6.0],
	[24.625, Vector3(2.00, 2.19, 2.96), Vector3(0.72, 3.02, 0.0), 39.0, 6.0],
]

var _bilder: Array[int] = []
var _bild: int = 0
var _ordner: String = ""
var _buehne: SubViewport = null
var _kamera: Camera3D = null
var _kuppel: MeshInstance3D = null
var _linse: CameraAttributesPractical = CameraAttributesPractical.new()
var _hoehe: PackedFloat32Array
var _qualm: Array = []
var _getriebe: Array = []
var _funken: MultiMesh = null
var _funken_art: Array = []
var _lampen: Array = []
var _werkplatz: RefCounted = null
## Bausteine mit `aufstellen(szene)` und `stellen(zeit)`; drittes Argument waehlt fuer Proben aus (z. B. "forst,kolonne" oder "ohne").
const TEILE: Array[String] = ["forst", "atem", "kolonne"]
var _teile: Array[RefCounted] = []
var _warm: int = 0
var _schreiber: Array[int] = []


func _initialize() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	_ordner = args[0]
	DirAccess.make_dir_recursive_absolute(_ordner)
	RenderingServer.global_shader_parameter_add("film_zeit", RenderingServer.GLOBAL_VAR_TYPE_FLOAT, 0.0)
	if args.size() > 1 and args[1].contains("-"):
		_bilder.assign(range(int(args[1].get_slice("-", 0)), int(args[1].get_slice("-", 1)) + 1))
	elif args.size() > 1:
		for teil in args[1].split(","):
			_bilder.append(int(teil))
	else:
		_bilder.assign(range(int(DAUER * FPS)))
	_buehne = SubViewport.new()
	_buehne.size = GROESSE
	_buehne.own_world_3d = true
	_buehne.msaa_3d = Viewport.MSAA_4X
	_buehne.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(_buehne)
	RenderingServer.directional_shadow_atlas_set_size(8192, false)
	RenderingServer.directional_soft_shadow_filter_set_quality(RenderingServer.SHADOW_QUALITY_SOFT_HIGH)
	_hoehe = FileAccess.get_file_as_bytes(KARTEN + "/glut_hoehe.bin").to_float32_array()
	_licht_und_himmel()
	_gelaende()
	_steine()
	_hallen()
	_vulkane()
	_schwaden()
	_glutfunken()
	_werkplatz = Werkplatz.new()
	_werkplatz.aufstellen(_buehne, _stoff, _boden, _bilder[-1] >= 130)
	for name in TEILE:
		if args.size() < 3 or name in args[2].split(","):
			var skript: GDScript = load("res://tools/trailer/%s.gd" % name)
			if skript == null or not skript.can_instantiate():
				push_error("Baustein fehlt: " + name)
				continue
			_teile.append(skript.new())
			_teile[-1].aufstellen(self)
	_stellen(_bilder[0])
	_werkplatz._daneben = 0.0


func _stoff(name: String, werte: Dictionary = {}) -> ShaderMaterial:
	var mat: ShaderMaterial = ShaderMaterial.new()
	mat.shader = load("res://tools/trailer/%s.gdshader" % name)
	for k in werte:
		mat.set_shader_parameter(k, werte[k])
	return mat


func _setzen(mesh: Mesh, mat: Material, ort: Vector3, schatten: bool = false) -> MeshInstance3D:
	var inst: MeshInstance3D = MeshInstance3D.new()
	inst.mesh = mesh
	inst.material_override = mat
	inst.position = ort
	if not schatten:
		inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_buehne.add_child(inst)
	return inst


func _boden(x: float, z: float) -> float:
	var u: float = clampf((x / BREIT + 0.5) * N - 0.5, 0.0, N - 1.01)
	var v: float = clampf(((z - MITTE_Z) / BREIT + 0.5) * N - 0.5, 0.0, N - 1.01)
	var i: int = int(u)
	var j: int = int(v)
	return lerpf(lerpf(_hoehe[j * N + i], _hoehe[j * N + i + 1], u - i), lerpf(_hoehe[(j + 1) * N + i], _hoehe[(j + 1) * N + i + 1], u - i), v - j)


func _sonnenlicht(farbe: Color, kraft: float, von: Vector3, schatten: bool) -> void:
	var licht: DirectionalLight3D = DirectionalLight3D.new()
	licht.light_color = farbe
	licht.light_energy = kraft
	licht.shadow_enabled = schatten
	licht.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
	licht.directional_shadow_max_distance = 420.0
	licht.directional_shadow_split_1 = 0.02
	licht.directional_shadow_split_2 = 0.08
	licht.directional_shadow_split_3 = 0.28
	licht.directional_shadow_blend_splits = true
	licht.shadow_blur = 1.4
	licht.basis = Basis.looking_at(-von.normalized(), Vector3.UP)
	_buehne.add_child(licht)


func _lampe(farbe: Color, kraft: float, weite: float, ort: Vector3, eigen: float = 0.0) -> void:
	var licht: OmniLight3D = OmniLight3D.new()
	licht.light_color = farbe
	licht.light_energy = kraft
	licht.omni_range = weite
	licht.omni_attenuation = 1.2
	licht.light_specular = 0.4
	_buehne.add_child(licht)
	licht.position = ort
	_lampen.append([licht, kraft, eigen])


func _licht_und_himmel() -> void:
	var env: Environment = Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.25, 0.08, 0.04)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.66, 0.50, 0.52)
	env.ambient_light_energy = 0.50
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_white = 2.2
	env.tonemap_exposure = 1.15
	env.fog_enabled = true
	env.fog_light_color = Color(0.33, 0.135, 0.085)
	env.fog_density = 0.00058
	env.fog_sky_affect = 0.0
	env.ssao_enabled = true
	env.ssao_radius = 1.4
	env.ssao_intensity = 2.4
	env.glow_enabled = true
	env.glow_intensity = 0.55
	env.glow_bloom = 0.04
	env.glow_hdr_threshold = 1.0
	var welt: WorldEnvironment = WorldEnvironment.new()
	welt.environment = env
	_buehne.add_child(welt)
	_kamera = Camera3D.new()
	_kamera.near = 0.05
	_kamera.far = 9000.0
	_buehne.add_child(_kamera)
	_kamera.current = true
	_linse.dof_blur_far_transition = 20.0
	_kamera.attributes = _linse
	_sonnenlicht(Color(0.45, 0.66, 1.0), 1.35, SONNE, true)
	_sonnenlicht(Color(1.0, 0.50, 0.24), 0.55, Vector3(-0.85, 0.22, 0.48), false)
	# Widerschein der Lavastroeme auf Hallen und Strasse
	for z in range(-80, 150, 26):
		_lampe(Color(1.0, 0.34, 0.08), 5.5, 46.0, Vector3(-44, 5, z), z)
		_lampe(Color(1.0, 0.34, 0.08), 5.5, 46.0, Vector3(46, 5, z + 9), z + 3.0)
	var kugel: SphereMesh = SphereMesh.new()
	kugel.radius = 6000.0
	kugel.height = 12000.0
	kugel.radial_segments = 128
	kugel.rings = 64
	var himmel: ShaderMaterial = _stoff("himmel_glut", {"sonne": SCHEIBE.normalized(), "berg": Vector3(-0.50, 0.36, -0.80)})
	himmel.render_priority = -20
	_kuppel = _setzen(kugel, himmel, Vector3.ZERO)
	_kuppel.sorting_offset = -6000.0


func _gelaende() -> void:
	var hoehe: ImageTexture = ImageTexture.create_from_image(Image.create_from_data(N, N, false, Image.FORMAT_RF, _hoehe.to_byte_array()))
	var boden: ShaderMaterial = _stoff("glut_boden", {"hoehe": hoehe, "maske": GrosseWelt.bild(KARTEN + "/glut_maske.png"),
		"fels": GrosseWelt.bild(TEXTUR + "rock.png"), "sand": GrosseWelt.bild(TEXTUR + "sand.png")})
	const KACHEL: float = 80.0
	var netze: Dictionary = {}
	for j in 32:
		for i in 32:
			var mitte: Vector2 = Vector2((i - 15.5) * KACHEL, (j - 15.5) * KACHEL + MITTE_Z)
			var nah: float = Vector2(mitte.x, maxf(absf(mitte.y - 60.0) - 100.0, 0.0)).length()
			var teile: int = 80 if nah < 130.0 else (40 if nah < 420.0 else 20)
			if not netze.has(teile):
				var platte: PlaneMesh = PlaneMesh.new()
				platte.size = Vector2.ONE * (KACHEL + 80.0 / teile)
				platte.subdivide_width = teile
				platte.subdivide_depth = teile
				platte.custom_aabb = AABB(Vector3(-45, -20, -45), Vector3(90, 900, 90))
				netze[teile] = platte
			_setzen(netze[teile], boden, Vector3(mitte.x, 0, mitte.y), true)
	var lava: PlaneMesh = PlaneMesh.new()
	lava.size = Vector2(2500, 2500)
	_setzen(lava, _stoff("glutfluss", {"hoehe": hoehe}), Vector3(0, 0, MITTE_Z))


## Buendel sechseckiger Basaltsaeulen, verschieden hoch.
func _saeulen(saat: int) -> ArrayMesh:
	var r: RandomNumberGenerator = RandomNumberGenerator.new()
	r.seed = saat
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in range(-2, 3):
		for j in range(-2, 3):
			var ort: Vector2 = Vector2(i + 0.5 * (j & 1), j * 0.87) * 0.62
			if ort.length() > 1.25 or r.randf() < 0.12:
				continue
			var hoch: float = maxf(2.7 - 1.35 * ort.length() + r.randf_range(-0.7, 0.7), 0.35)
			var neig: Vector2 = ort * 0.05 * hoch
			var ecken: Array[Vector3] = []
			for k in 6:
				var w: float = TAU * k / 6.0 + PI / 6.0
				ecken.append(Vector3(ort.x + cos(w) * 0.345, 0, ort.y + sin(w) * 0.345))
			var auf: Vector3 = Vector3(neig.x, hoch, neig.y)
			for k in 6:
				var a: Vector3 = ecken[k]
				var b: Vector3 = ecken[(k + 1) % 6]
				st.set_normal((a + b - 2.0 * Vector3(ort.x, 0, ort.y)).normalized())
				for p in [a + Vector3.DOWN, b + auf, a + auf, a + Vector3.DOWN, b + Vector3.DOWN, b + auf]:
					st.add_vertex(p)
				st.set_normal(Vector3.UP)
				for p in [Vector3(ort.x, 0.03, ort.y) + auf, a + auf, b + auf]:
					st.add_vertex(p)
	return st.commit()


func _steine() -> void:
	var fels: ShaderMaterial = _stoff("stein", {"fels": GrosseWelt.bild("D:/game/Populous-TheEnd/assets/textures/terrain/rock.png"), "moos": 0.0, "ton": Vector3(0.30, 0.27, 0.27)})
	var p: RefCounted = Pflanzen.new()
	var arten: Array[Mesh] = []
	for v in 4:
		arten.append(p.stein(700 + v, fels))
	for v in 3:
		arten.append(_saeulen(40 + v))
	var haufen: Array = [[], [], [], [], [], [], []]
	var roh: PackedFloat32Array = FileAccess.get_file_as_bytes(KARTEN + "/glut_steine.bin").to_float32_array()
	for i in range(0, roh.size(), 6):
		# Wo ein Saegewerk steht, ist der Fels weggeraeumt.
		if Forst.MUEHLEN.any(func(m: Array) -> bool: return Forst.zum_werk(Vector2(roh[i], roh[i + 2]), m) < 2.5):
			continue
		haufen[int(roh[i + 5])].append(Transform3D(Basis(Vector3.UP, roh[i + 4]).scaled(Vector3.ONE * roh[i + 3]), Vector3(roh[i], roh[i + 1] - 0.1, roh[i + 2])))
	for a in haufen.size():
		var viele: MultiMesh = MultiMesh.new()
		viele.transform_format = MultiMesh.TRANSFORM_3D
		viele.mesh = arten[a]
		viele.instance_count = haufen[a].size()
		for i in haufen[a].size():
			viele.set_instance_transform(i, haufen[a][i])
		var inst: MultiMeshInstance3D = MultiMeshInstance3D.new()
		inst.multimesh = viele
		inst.material_override = fels
		_buehne.add_child(inst)


func _hallen() -> void:
	var vorlage: Node3D = Figuren.laden("trailer/modelle/factory_near.glb")
	Building.tint_emblem_surfaces(vorlage, Werkplatz.STAMM)
	for mi: MeshInstance3D in vorlage.find_children("*", "MeshInstance3D", true, false):
		for i in mi.mesh.get_surface_count():
			var mat: BaseMaterial3D = mi.get_active_material(i) as BaseMaterial3D
			if mat != null and mat.resource_name == "glut":
				mat.emission_enabled = true
				mat.emission = Color(1.0, 0.36, 0.06)
				mat.emission_energy_multiplier = 3.0
	var effekte: Array = JSON.parse_string(FileAccess.get_file_as_string(Figuren.WERKSTATT + "trailer/modelle/factory_near_effekte.json"))["effekte"]
	for h in HALLEN:
		var halle: Node3D = vorlage.duplicate()
		_buehne.add_child(halle)
		halle.transform = Transform3D(Basis(Vector3.UP, deg_to_rad(h[2])).scaled(Vector3.ONE * HALLE), Vector3(h[0], _boden(h[0], h[1]) - 0.05, h[1]))
		var g: RefCounted = Getriebe.new()
		for n in ["dampf_schwungrad", "dampf_balancier", "dampf_pleuel", "dampf_kolben", "dampf_baer"]:
			g._parts[n] = halle.find_child(n, true, false)
			g._rest[n] = g._parts[n].transform
		_getriebe.append([g, h[0] * 0.7 + h[1] * 0.31])
		var nr: int = 0
		for e in effekte:
			var ort: Vector3 = halle.transform * Vector3(e["ort"][0], e["ort"][1], e["ort"][2])
			if e["art"] == "rauch" and not e.has("farbe"):
				nr += 1
				_fahne(ort, e["staerke"], h[3], h[1] * 0.37 + nr * 2.3)
		if absf(h[0]) < 40.0:
			_lampe(Color(1.0, 0.45, 0.13), 7.0, 15.0, halle.transform * Vector3(1.6, 1.7, 5.2), h[1])


## Schwarze Fahne aus einem Schornstein; der Wind zieht sie nach rechts und etwas zur Kamera.
func _fahne(ort: Vector3, staerke: float, zahl: int, eigen: float) -> void:
	for i in zahl:
		var b: MeshInstance3D = _setzen(QuadMesh.new(), _stoff("qualm", {"eigen": eigen + i * 1.31, "weich": 1.2, "nahtod": 3.0}), ort)
		b.extra_cull_margin = 30.0
		_qualm.append({"inst": b, "ort": ort, "teil": float(i) / zahl, "kraft": staerke, "eigen": eigen + i, "tempo": 0.105, "hoch": 15.0, "weit": 26.0, "gross": 2.2, "waechst": 12.0, "zehrt": 0.55})


func _vulkane() -> void:
	for v in VULKANE:
		for i in 26:
			var b: MeshInstance3D = _setzen(QuadMesh.new(), _stoff("qualm", {"eigen": i * 1.7 + v[1] * 9.0, "weich": 40.0, "nahtod": 60.0,
				"ton": Vector3(0.020, 0.010, 0.010), "glut": Vector3(0.40, 0.085, 0.016), "saum": Vector3(0.016, 0.022, 0.050)}), v[0])
			b.extra_cull_margin = 900.0
			b.sorting_offset = -700.0
			_qualm.append({"inst": b, "ort": v[0], "teil": i / 26.0, "kraft": 1.0, "eigen": i * 2.7, "tempo": 0.022, "hoch": 620.0 * v[1], "weit": 520.0 * v[1], "gross": 90.0 * v[1], "waechst": 430.0 * v[1]})


## Einzelne grosse Schwaden, durch die die Kamera sinkt.
func _schwaden() -> void:
	var r: RandomNumberGenerator = RandomNumberGenerator.new()
	r.seed = 8
	for i in 13:
		var t: float = r.randf_range(1.9, 3.1)
		var ort: Vector3 = _bahn(t, 1).lerp(_bahn(t, 2), 0.10) + Vector3(r.randf_range(-20, 40), r.randf_range(-20, 10), r.randf_range(-12, 12))
		if t > 2.4:      # der Blick auf den Kahlschlag links bleibt frei
			ort.x = maxf(ort.x, (_bahn(t, 1) as Vector3).x + 8.0)
		var b: MeshInstance3D = _setzen(QuadMesh.new(), _stoff("qualm", {"eigen": i * 3.1, "weich": 8.0, "nahtod": 9.0, "kraft": r.randf_range(0.70, 0.95), "dreh": r.randf() * 6.0}), ort)
		var g: float = r.randf_range(15.0, 28.0)
		b.scale = Vector3(g * 1.3, g, 1.0)
		b.extra_cull_margin = 40.0


func _glutfunken() -> void:
	var quad: QuadMesh = QuadMesh.new()
	quad.size = Vector2(1, 1)
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	mat.billboard_keep_scale = true
	mat.vertex_color_use_as_albedo = true
	mat.disable_fog = true
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	var punkt: GradientTexture2D = GradientTexture2D.new()
	punkt.gradient = Gradient.new()
	punkt.gradient.set_color(0, Color.WHITE)
	punkt.gradient.set_color(1, Color(1, 1, 1, 0))
	punkt.fill = GradientTexture2D.FILL_RADIAL
	punkt.fill_from = Vector2(0.5, 0.5)
	punkt.fill_to = Vector2(0.5, 0.0)
	mat.albedo_texture = punkt
	_funken = MultiMesh.new()
	_funken.transform_format = MultiMesh.TRANSFORM_3D
	_funken.use_colors = true
	_funken.mesh = quad
	var r: RandomNumberGenerator = RandomNumberGenerator.new()
	r.seed = 77
	for i in 1500:
		var nah: bool = i < 500
		var ort: Vector3 = Vector3(r.randf_range(-7, 7), 0.0, r.randf_range(-9, 5)) if nah else Vector3(r.randf_range(-60, 60), 0.0, r.randf_range(-70, 150))
		_funken_art.append([ort, r.randf(), r.randf_range(0.10, 0.22) if nah else r.randf_range(0.06, 0.12), r.randf_range(0.009, 0.018) if nah else r.randf_range(0.07, 0.15), r.randf() * TAU, 5.0 if nah else 32.0])
	_funken.instance_count = _funken_art.size()
	var inst: MultiMeshInstance3D = MultiMeshInstance3D.new()
	inst.multimesh = _funken
	inst.material_override = mat
	inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	inst.custom_aabb = AABB(Vector3(-80, -5, -90), Vector3(160, 60, 260))
	_buehne.add_child(inst)


## Glatte Kurve durch die Stuetzpunkte (Hermite, Steigung aus den Nachbarn) wie in einstellung_5.gd.
static func _bahn(zeit: float, spalte: int) -> Variant:
	var i: int = 0
	while i < FAHRT.size() - 2 and zeit > FAHRT[i + 1][0]:
		i += 1
	var a: Array = FAHRT[i]
	var b: Array = FAHRT[i + 1]
	var l: float = b[0] - a[0]
	var u: float = clampf((zeit - a[0]) / l, 0.0, 1.0)
	var ma: Variant = _steigung(i, spalte) if i > 0 else (b[spalte] - a[spalte]) / l
	var mb: Variant = _steigung(i + 1, spalte) if i + 2 < FAHRT.size() else (b[spalte] - a[spalte]) / l
	var u2: float = u * u
	var u3: float = u2 * u
	return a[spalte] * (2.0 * u3 - 3.0 * u2 + 1.0) + ma * (l * (u3 - 2.0 * u2 + u)) + b[spalte] * (3.0 * u2 - 2.0 * u3) + mb * (l * (u3 - u2))


static func _steigung(i: int, spalte: int) -> Variant:
	var v: Array = FAHRT[i - 1]
	var h: Array = FAHRT[i]
	var n: Array = FAHRT[i + 1]
	var l0: float = h[0] - v[0]
	var l1: float = n[0] - h[0]
	return ((h[spalte] - v[spalte]) / l0 * l1 + (n[spalte] - h[spalte]) / l1 * l0) / (l0 + l1)


func _stellen(bild: int) -> void:
	var zeit: float = bild / FPS
	RenderingServer.global_shader_parameter_set("film_zeit", zeit + 20.0)
	var wiegt: Vector3 = Vector3(sin(zeit * 0.9), sin(zeit * 1.3 + 1.0), 0.0) * 0.010
	_kamera.position = _bahn(zeit, 1) + wiegt
	_kamera.basis = Basis.looking_at(_bahn(zeit, 2) + wiegt * 0.4 - _kamera.position, Vector3.UP)
	_kamera.rotate_object_local(Vector3.BACK, deg_to_rad(_bahn(zeit, 4)))
	_kamera.fov = _bahn(zeit, 3)
	_kuppel.position = _kamera.position
	var nah: float = smoothstep(9.1, 10.7, zeit)
	_linse.dof_blur_far_enabled = nah > 0.0
	_linse.dof_blur_far_distance = 5.0
	_linse.dof_blur_amount = 0.05 * nah
	for g in _getriebe:
		g[0].pose(fposmod(zeit * 4.6 + g[1], TAU))
	for l in _lampen:
		l[0].light_energy = l[1] * (0.86 + 0.14 * sin(zeit * 7.0 + l[2]) * sin(zeit * 4.3 + l[2] * 2.0))
	for q in _qualm:
		var a: float = fposmod(q["teil"] + zeit * q["tempo"] + q["eigen"] * 0.013, 1.0)
		var e: float = q["eigen"]
		var s: float = q["kraft"]
		q["inst"].position = q["ort"] + Vector3(q["weit"] * pow(a, 1.35) + sin(e * 5.0) * a * 0.12 * q["weit"], q["hoch"] * pow(a, 0.75) + sin(e * 3.0) * a * 0.1 * q["hoch"], q["weit"] * 0.16 * a) * (0.7 + 0.3 * s)
		var g: float = (q["gross"] + q["waechst"] * pow(a, 0.8)) * s
		q["inst"].scale = Vector3(g * 1.1, g, 1.0)
		var m: ShaderMaterial = q["inst"].material_override
		m.set_shader_parameter("kraft", 0.97 * smoothstep(0.0, 0.03, a) * pow(1.0 - a, q.get("zehrt", 0.9)))
		m.set_shader_parameter("dreh", e + a * 2.4 * signf(sin(e * 9.0)))
	for i in _funken_art.size():
		var f: Array = _funken_art[i]
		var a: float = fposmod(f[1] + zeit * f[2], 1.0)
		var ort: Vector3 = f[0] + Vector3(sin(a * 9.0 + f[4]) * 0.5 + a * 1.6, 0, cos(a * 7.0 + f[4] * 2.0) * 0.5) * (f[5] / 8.0)
		ort.y = 1.5 + a * f[5]
		var g: float = f[3] * (1.0 - a * 0.6) * (0.7 + 0.3 * sin(zeit * 11.0 + f[4] * 5.0))
		_funken.set_instance_transform(i, Transform3D(Basis().scaled(Vector3.ONE * maxf(g, 0.0005)), ort))
		_funken.set_instance_color(i, Color(3.2, 1.1 * (1.0 - a) + 0.25, 0.10))
	_werkplatz.stellen(zeit)
	for teil in _teile:
		teil.stellen(zeit)


static func _packen(foto: Image, ziel: String) -> void:
	foto.save_png(ziel)


func _process(_delta: float) -> bool:
	if _warm < 6:
		_warm += 1
		return false
	var bild: int = _bilder[_bild]
	if _warm == 6:
		_warm = 7
		_stellen(bild)
		return false
	_warm = 6
	RenderingServer.force_draw(false)
	_schreiber.append(WorkerThreadPool.add_task(_packen.bind(_buehne.get_texture().get_image(), "%s/roh_%04d.png" % [_ordner, bild])))
	if _schreiber.size() > 6:
		WorkerThreadPool.wait_for_task_completion(_schreiber.pop_front())
	_bild += 1
	if _bild % 24 == 0:
		print(bild, "  ", Time.get_ticks_msec() / 1000, " s")
	if _bild < _bilder.size():
		return false
	print("Halter greifen auf %.1f mm genau" % (1000.0 * _werkplatz._daneben))
	for auftrag in _schreiber:
		WorkerThreadPool.wait_for_task_completion(auftrag)
	return true
