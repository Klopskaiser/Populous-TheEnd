extends SceneTree

## Trailer, Einstellung 2 bis 4 (Drehbuch: gymnastikschuh/einheiten/TRAILER.md): Die Kamera faellt durch die Wolken
## der Furtwacht, gleitet ueber einen Bergruecken ins Tal, flach ueber den Fluss, durch den Wald und bis ans
## Dorf (Nr. 2), hinein, an Kriegern und Braves vorbei (Nr. 3) und bis vor die redende Werwoelfin (Nr. 4, leute.gd). Gelaende, Pflanzen und Kamerabahn kommen aus land_bauen.py. Die Bildnummern schliessen an
## einstellung_1.gd an. Ohne --headless, --fixed-fps 48 wie dort:
##   -s res://tools/trailer/einstellung_2.gd -- <ordner> [bild,bild,... oder von-bis]

const FPS: float = 24.0
## So viele Bilder liegen vor dieser Einstellung.
const VORHER: int = 240
const GROESSE: Vector2i = Vector2i(1920, 1080)
const KARTEN: String = "D:/game/gymnastikschuh/einheiten/out/trailer/karten"
const GrosseWelt: GDScript = preload("res://tools/trailer/grosse_welt.gd")
const Pflanzen: GDScript = preload("res://tools/trailer/pflanzen.gd")
const Leute: GDScript = preload("res://tools/trailer/leute.gd")
const BREIT: float = 2560.0
const MITTE_Z: float = 250.0
const N: int = 2048
const SONNE: Vector3 = Vector3(0.62, 0.47, -0.63)

## Dorf: Modell, Ort (x, z), Drehung in Grad (0 = Eingang nach +z). Die Gasse laeuft von der Kamera weg.
const HAUS_GROESSE: float = 1.65
const HAEUSER: Array = [
	["watchtower", Vector2(-9.5, 21), 0.0], ["watchtower", Vector2(10.5, 20), 0.0],
	["hut3", Vector2(-13, 5), 70.0], ["hut2", Vector2(13.5, 3), -65.0],
	["hut4", Vector2(-14.5, -10), 95.0], ["warrior_camp", Vector2(17, -14), -80.0],
	["hut1", Vector2(-25, 3), 60.0], ["hut3", Vector2(27, 1), -50.0],
	["training_hall", Vector2(-20, -27), 70.0], ["hut2", Vector2(13, -31), -40.0],
	["temple", Vector2(1, -52), 0.0], ["hut4", Vector2(-13, -45), 35.0], ["hut1", Vector2(24, -39), -60.0],
	["workshop", Vector2(-34, -14), 80.0], ["hut2", Vector2(33, -22), -80.0], ["sawmill", Vector2(-33, -40), 50.0],
]

var _bilder: Array[int] = []
var _bild: int = 0
var _ordner: String = ""
var _buehne: SubViewport = null
var _kamera: Camera3D = null
var _himmel: MeshInstance3D = null
var _wand: ShaderMaterial = null
var _fahrt: Array = []
var _hoehe: PackedFloat32Array
var _rauch: Array = []
var _fern: Array = []
var _warm: int = 0
var _leute: RefCounted = null
var _linse: CameraAttributesPractical = CameraAttributesPractical.new()
var _schreiber: Array[int] = []


func _initialize() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	_ordner = args[0]
	DirAccess.make_dir_recursive_absolute(_ordner)
	RenderingServer.global_shader_parameter_add("film_zeit", RenderingServer.GLOBAL_VAR_TYPE_FLOAT, 0.0)
	_fahrt = JSON.parse_string(FileAccess.get_file_as_string(KARTEN + "/fahrt.json"))
	if args.size() > 1 and args[1].contains("-"):
		_bilder.assign(range(int(args[1].get_slice("-", 0)), int(args[1].get_slice("-", 1)) + 1))
	elif args.size() > 1:
		for teil in args[1].split(","):
			_bilder.append(int(teil))
	else:
		_bilder.assign(range(VORHER, VORHER + _fahrt.size()))
	_buehne = SubViewport.new()
	_buehne.size = GROESSE
	_buehne.own_world_3d = true
	_buehne.msaa_3d = Viewport.MSAA_4X
	_buehne.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(_buehne)
	RenderingServer.directional_shadow_atlas_set_size(16384, false)
	RenderingServer.directional_soft_shadow_filter_set_quality(RenderingServer.SHADOW_QUALITY_SOFT_HIGH)
	_hoehe = FileAccess.get_file_as_bytes(KARTEN + "/land_hoehe.bin").to_float32_array()
	_licht_und_himmel()
	_gelaende()
	_pflanzen()
	_dorf()
	_wolken()
	# Aus der Luft waeren sie nicht zu erkennen und kosten nur Zeit.
	if _bilder[-1] >= VORHER + 320:
		_leute = Leute.new()
		_leute.aufstellen(_buehne, _boden, _stoff("stein", {"fels": _textur("D:/game/Populous-TheEnd/assets/textures/terrain/rock.png")}))
	_stellen(_bilder[0])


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


func _textur(pfad: String) -> ImageTexture:
	return GrosseWelt.bild(pfad)


func _licht_und_himmel() -> void:
	var env: Environment = Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.55, 0.68, 0.88)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.62, 0.70, 0.86)
	env.ambient_light_energy = 0.58
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_white = 1.7
	env.tonemap_exposure = 1.06
	env.fog_enabled = true
	env.fog_light_color = Color(0.56, 0.69, 0.90)
	env.fog_density = 0.00062
	env.fog_sky_affect = 0.0
	env.fog_height = 12.0
	env.fog_height_density = 0.0009
	env.ssao_enabled = true
	env.ssao_radius = 2.2
	env.ssao_intensity = 2.6
	env.glow_enabled = true
	env.glow_intensity = 0.35
	env.glow_bloom = 0.03
	var welt: WorldEnvironment = WorldEnvironment.new()
	welt.environment = env
	_buehne.add_child(welt)
	_kamera = Camera3D.new()
	_kamera.fov = 46.0
	_kamera.near = 0.25
	_kamera.far = 9000.0
	_buehne.add_child(_kamera)
	_kamera.current = true
	_linse.dof_blur_far_transition = 30.0
	_kamera.attributes = _linse
	var licht: DirectionalLight3D = DirectionalLight3D.new()
	licht.light_color = Color(1.0, 0.97, 0.92)
	licht.light_energy = 3.3
	licht.light_angular_distance = 0.7
	licht.shadow_enabled = true
	licht.shadow_blur = 1.2
	licht.shadow_normal_bias = 1.4
	licht.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
	licht.directional_shadow_max_distance = 1500.0
	licht.directional_shadow_split_1 = 0.016
	licht.directional_shadow_split_2 = 0.055
	licht.directional_shadow_split_3 = 0.19
	licht.directional_shadow_blend_splits = true
	licht.basis = Basis.looking_at(-SONNE.normalized(), Vector3.UP)
	_buehne.add_child(licht)
	var kuppel: SphereMesh = SphereMesh.new()
	kuppel.radius = 6000.0
	kuppel.height = 12000.0
	var himmel: ShaderMaterial = _stoff("himmel_land", {"sonne": Vector3(0.25, 0.36, -0.90).normalized()})
	himmel.render_priority = -20
	_himmel = _setzen(kuppel, himmel, Vector3.ZERO)
	_himmel.sorting_offset = -6000.0
	# Eine der anderen Welten steht blass vor der Sonne.
	_ferne_welt("hochhorst", Vector3(0.085, 0.335, -0.94), 640.0, 0.85)


func _ferne_welt(name: String, richtung: Vector3, breite: float, klar: float) -> void:
	var foto: SubViewport = SubViewport.new()
	foto.size = Vector2i(1280, 640)
	foto.own_world_3d = true
	foto.transparent_bg = true
	foto.msaa_3d = Viewport.MSAA_4X
	foto.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(foto)
	var welt: Node3D = GrosseWelt.new()
	foto.add_child(welt)
	welt.bauen(name, KARTEN, Vector3(0.62, 0.62, -0.2).normalized())
	welt.schein.visible = false
	var kamera: Camera3D = Camera3D.new()
	kamera.projection = Camera3D.PROJECTION_ORTHOGONAL
	kamera.size = 6.6
	foto.add_child(kamera)
	kamera.transform = Transform3D(Basis(), Vector3(0, 7.0, 26)).looking_at(Vector3(0, -1.0, 0), Vector3.UP)
	var quad: QuadMesh = QuadMesh.new()
	quad.size = Vector2(breite, breite * 0.5)
	var mat: ShaderMaterial = _stoff("schwebend", {"bild": foto.get_texture(), "klar": klar})
	mat.render_priority = -15
	var inst: MeshInstance3D = _setzen(quad, mat, Vector3.ZERO)
	inst.sorting_offset = -3000.0
	_fern.append([inst, richtung.normalized() * 5000.0, welt])


func _gelaende() -> void:
	var bild: Image = Image.create_from_data(N, N, false, Image.FORMAT_RF, _hoehe.to_byte_array())
	var hoehe: ImageTexture = ImageTexture.create_from_image(bild)
	const TEXTUR: String = "D:/game/Populous-TheEnd/assets/textures/terrain/"
	var boden: ShaderMaterial = _stoff("land_boden", {"hoehe": hoehe, "maske": _textur(KARTEN + "/land_maske.png"),
		"gras": _textur(TEXTUR + "grass.png"), "fels": _textur(TEXTUR + "rock.png"), "sand": _textur(TEXTUR + "sand.png")})
	# Kacheln, an der Fahrt feiner; sie ueberlappen ein wenig, damit zwischen den Stufen kein Spalt klafft.
	const KACHEL: float = 80.0
	var netze: Dictionary = {}
	for j in range(32):
		for i in range(32):
			var mitte: Vector2 = Vector2((i - 15.5) * KACHEL, (j - 15.5) * KACHEL + MITTE_Z)
			var nah: float = _zur_fahrt(mitte.x, mitte.y)
			var teile: int = 80 if nah < 90.0 else (40 if nah < 260.0 else 20)
			if not netze.has(teile):
				var platte: PlaneMesh = PlaneMesh.new()
				platte.size = Vector2.ONE * (KACHEL + 160.0 / teile * 0.5)
				platte.subdivide_width = teile
				platte.subdivide_depth = teile
				platte.custom_aabb = AABB(Vector3(-45, -20, -45), Vector3(90, 900, 90))
				netze[teile] = platte
			_setzen(netze[teile], boden, Vector3(mitte.x, 0, mitte.y), true)
	var wasser: PlaneMesh = PlaneMesh.new()
	wasser.size = Vector2(1700, 1400)
	_setzen(wasser, _stoff("fluss", {"hoehe": hoehe, "sonne": SONNE}), Vector3(0, 0, 60))


func _zur_fahrt(x: float, z: float) -> float:
	var best: float = 1e9
	for k in range(0, _fahrt.size(), 12):
		best = minf(best, Vector2(_fahrt[k][0] - x, _fahrt[k][2] - z).length())
	return best


func _pflanzen() -> void:
	var p: RefCounted = Pflanzen.new()
	var nadel: ShaderMaterial = _stoff("laubwerk", {"bild": _textur(KARTEN + "/nadel.png"), "ton_a": Vector3(0.62, 0.78, 0.72),
		"ton_b": Vector3(1.10, 1.06, 0.72), "durch": Vector3(0.06, 0.10, 0.03), "wind": 0.10})
	var laub: ShaderMaterial = _stoff("laubwerk", {"bild": _textur(KARTEN + "/laub.png"), "ton_a": Vector3(0.62, 0.80, 0.60),
		"ton_b": Vector3(1.08, 0.98, 0.62), "wind": 0.14})
	var halm: ShaderMaterial = _stoff("laubwerk", {"bild": _textur(KARTEN + "/gras.png"), "ton_a": Vector3(0.95, 1.0, 0.75),
		"ton_b": Vector3(1.30, 1.15, 0.80), "wind": 0.16, "schwelle": 0.35, "fern": 620.0})
	var rinde: StandardMaterial3D = StandardMaterial3D.new()
	rinde.albedo_texture = _textur(KARTEN + "/rinde.png")
	rinde.roughness = 0.95
	var arten: Dictionary = {}
	for fein in range(3):
		for v in range(4 if fein == 2 else 2):
			arten["0_%d_%d" % [fein, v]] = p.tanne(100 + v, fein, nadel, rinde)
			arten["1_%d_%d" % [fein, v]] = p.laubbaum(200 + v, fein, laub, rinde)
	for v in range(3):
		arten["2_0_%d" % v] = p.busch(300 + v, laub)
	var haufen: Dictionary = {}
	var roh: PackedFloat32Array = FileAccess.get_file_as_bytes(KARTEN + "/land_pflanzen.bin").to_float32_array()
	for i in range(0, roh.size(), 6):
		var ort: Vector3 = Vector3(roh[i], roh[i + 1], roh[i + 2])
		var art: int = int(roh[i + 5])
		var nah: float = _zur_fahrt(ort.x, ort.z)
		var fein: int = 0 if art == 2 else (2 if nah < 62.0 and ort.z < 460.0 else (1 if nah < 210.0 else 0))
		var v: int = i / 6 % (3 if art == 2 else (4 if fein == 2 else 2))
		var g: float = roh[i + 3]
		var breite: float = g * (0.90 + 0.25 * fmod(i * 0.137, 1.0))
		var feld: int = 130 if fein == 2 else 320
		_dazu(haufen, "%d_%d_%d" % [art, fein, v], ort, feld, Basis(Vector3.UP, roh[i + 4]).scaled(Vector3(breite, g, breite)))
	_ausstreuen(haufen, arten, true)
	haufen = {}
	arten = {}
	for v in range(3):
		arten["g%d" % v] = p.gras(400 + v, halm)
	roh = FileAccess.get_file_as_bytes(KARTEN + "/land_gras.bin").to_float32_array()
	for i in range(0, roh.size(), 6):
		var g: float = roh[i + 3]
		_dazu(haufen, "g%d" % (i / 6 % 3), Vector3(roh[i], roh[i + 1], roh[i + 2]), 40, Basis(Vector3.UP, roh[i + 4]).scaled(Vector3(g, g, g)))
	_ausstreuen(haufen, arten, false)
	haufen = {}
	arten = {}
	var fels: ShaderMaterial = _stoff("stein", {"fels": _textur("D:/game/Populous-TheEnd/assets/textures/terrain/rock.png")})
	for v in range(4):
		arten["s%d" % v] = p.stein(500 + v, fels)
	roh = FileAccess.get_file_as_bytes(KARTEN + "/land_steine.bin").to_float32_array()
	for i in range(0, roh.size(), 6):
		_dazu(haufen, "s%d" % int(roh[i + 5]), Vector3(roh[i], roh[i + 1], roh[i + 2]), 200, Basis(Vector3.UP, roh[i + 4]).scaled(Vector3.ONE * roh[i + 3]))
	_ausstreuen(haufen, arten, true)


func _dazu(haufen: Dictionary, art: String, ort: Vector3, feld: int, basis: Basis) -> void:
	var name: String = "%s|%d|%d" % [art, floori(ort.x / feld), floori(ort.z / feld)]
	if not haufen.has(name):
		haufen[name] = []
	haufen[name].append(Transform3D(basis, ort))


func _ausstreuen(haufen: Dictionary, arten: Dictionary, schatten: bool) -> void:
	for name in haufen:
		var viele: MultiMesh = MultiMesh.new()
		viele.transform_format = MultiMesh.TRANSFORM_3D
		viele.mesh = arten[name.get_slice("|", 0)]
		viele.instance_count = haufen[name].size()
		for i in range(haufen[name].size()):
			viele.set_instance_transform(i, haufen[name][i])
		var inst: MultiMeshInstance3D = MultiMeshInstance3D.new()
		inst.multimesh = viele
		inst.extra_cull_margin = 2.0
		if not schatten:
			inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_buehne.add_child(inst)


func _dorf() -> void:
	for h in HAEUSER:
		var haus: Node3D = load("res://assets/models/buildings/%s.glb" % h[0]).instantiate()
		_buehne.add_child(haus)
		Building.tint_emblem_surfaces(haus, Unit.TRIBE_COLORS[0])
		var ort: Vector3 = Vector3(h[1].x, _boden(h[1].x, h[1].y) - 0.08, h[1].y)
		haus.transform = Transform3D(Basis(Vector3.UP, deg_to_rad(h[2])).scaled(Vector3.ONE * HAUS_GROESSE), ort)
		var pfad: String = "res://assets/models/buildings/%s_effekte.json" % h[0]
		if not FileAccess.file_exists(pfad):
			continue
		for e in JSON.parse_string(FileAccess.get_file_as_string(pfad))["effekte"]:
			if e["art"] == "rauch":
				_rauchfahne(haus.transform * Vector3(e["ort"][0], e["ort"][1], e["ort"][2]), 1.0)
	_ding("decor/campfire", Vector3(6.2, 0, -26), 0.0, 1.6)
	_rauchfahne(Vector3(6.2, _boden(6.2, -26) + 1.0, -26), 1.0)
	for d in [["buildings/wood_depot", Vector3(-8.5, 0, 12), 20.0], ["decor/wood_stack", Vector3(8.6, 0, 11), 80.0], ["decor/log_seat", Vector3(8.6, 0, -24.5), 80.0],
			["decor/log_seat", Vector3(7.0, 0, -28.6), 20.0], ["decor/sword_rack", Vector3(9.5, 0, -8), -90.0], ["decor/tree_stump", Vector3(9.0, 0, 33), 0.0],
			["decor/tree_stump", Vector3(-11.0, 0, 37), 0.0], ["decor/fallen_log", Vector3(-12, 0, 44), 35.0]]:
		_ding(d[0], d[1], d[2], 1.6)
	_zaun()


func _ding(modell: String, ort: Vector3, grad: float, groesse: float) -> void:
	var node: Node3D = load("res://assets/models/%s.glb" % modell).instantiate()
	_buehne.add_child(node)
	ort.y = _boden(ort.x, ort.z) - 0.04
	node.transform = Transform3D(Basis(Vector3.UP, deg_to_rad(grad)).scaled(Vector3.ONE * groesse), ort)


## Palisade vorn um das Dorf, zwischen den beiden Tuermen steht das Tor offen.
func _zaun() -> void:
	var holz: SurfaceTool = SurfaceTool.new()
	holz.begin(Mesh.PRIMITIVE_TRIANGLES)
	var p: RefCounted = Pflanzen.new()
	p._stamm(holz, Vector3(0, -0.3, 0), Vector3(0, 0.88, 0), 0.070, 0.066, 8, 2, 0.0)
	p._stamm(holz, Vector3(0, 0.88, 0), Vector3(0, 1.02, 0), 0.066, 0.004, 8, 1, 0.0)
	var pfahl: ArrayMesh = holz.commit()
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.albedo_texture = _textur(KARTEN + "/rinde.png")
	mat.albedo_color = Color(1.25, 1.15, 1.02)
	mat.roughness = 0.95
	pfahl.surface_set_material(0, mat)
	var orte: Array[Transform3D] = []
	for seite in [-1.0, 1.0]:
		var punkte: Array[Vector2] = [Vector2(12.6, 20.5), Vector2(24, 18.5), Vector2(36, 13), Vector2(45, 3), Vector2(49, -12), Vector2(48, -30)]
		var rest: float = 0.0
		for k in range(punkte.size() - 1):
			var lang: float = punkte[k].distance_to(punkte[k + 1])
			while rest < lang:
				var q: Vector2 = punkte[k].lerp(punkte[k + 1], rest / lang)
				var w: float = fmod(orte.size() * 0.618, 1.0)
				var g: float = 3.6 + 0.7 * w
				orte.append(Transform3D(Basis(Vector3(w - 0.5, 0, 0.3).normalized(), 0.05 * (w - 0.5)).rotated(Vector3.UP, w * 6.0).scaled(Vector3(3.6, g, 3.6)),
					Vector3(q.x * seite, _boden(q.x * seite, q.y), q.y)))
				rest += 0.50
			rest -= lang
	var viele: MultiMesh = MultiMesh.new()
	viele.transform_format = MultiMesh.TRANSFORM_3D
	viele.mesh = pfahl
	viele.instance_count = orte.size()
	for i in range(orte.size()):
		viele.set_instance_transform(i, orte[i])
	var inst: MultiMeshInstance3D = MultiMeshInstance3D.new()
	inst.multimesh = viele
	_buehne.add_child(inst)


func _ballen(ort: Vector3, groesse: Vector2, werte: Dictionary) -> MeshInstance3D:
	var quad: QuadMesh = QuadMesh.new()
	var inst: MeshInstance3D = _setzen(quad, _stoff("ballen", werte), ort)
	inst.scale = Vector3(groesse.x, groesse.y, 1.0)
	return inst


func _rauchfahne(ort: Vector3, staerke: float) -> void:
	for i in range(9):
		var b: MeshInstance3D = _ballen(ort, Vector2.ONE, {"hell": Color(0.86, 0.88, 0.92), "dunkel": Color(0.52, 0.56, 0.64), "eigen": ort.x + i, "weich": 1.5})
		_rauch.append([b, ort, i / 9.0, staerke])


## Wolkenfetzen unter der Wolkendecke: an ihnen faellt die Kamera vorbei.
func _wolken() -> void:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 21
	for i in range(46):
		var z: float = rng.randf_range(-500.0, 760.0)
		var x: float = rng.randf_range(-800.0, 800.0)
		var y: float = rng.randf_range(300.0, 430.0)
		if i < 12:
			# Nah an der Bahn, aber nicht darauf.
			var k: Array = _fahrt[int(rng.randf_range(6, 72))]
			var seite: float = -1.0 if i % 2 == 0 else 1.0
			x = k[0] + seite * rng.randf_range(60.0, 130.0)
			z = k[2] - 40.0
			y = k[1] - rng.randf_range(0.0, 50.0)
		var g: float = rng.randf_range(110.0, 260.0)
		_ballen(Vector3(x, y, z), Vector2(g, g * 0.55), {"eigen": float(i), "kraft": rng.randf_range(0.55, 0.9), "weich": 30.0})
	_wand = _stoff("wolkenwand")
	_wand.render_priority = 100
	_setzen(QuadMesh.new(), _wand, Vector3.ZERO).extra_cull_margin = 16000.0


func _stellen(bild: int) -> void:
	var zeit: float = bild / FPS
	var hier: float = (bild - VORHER) / FPS
	var f: Array = _fahrt[clampi(bild - VORHER, 0, _fahrt.size() - 1)]
	_kamera.position = Vector3(f[0], f[1], f[2])
	_kamera.basis = Basis.looking_at(Vector3(f[3], f[4], f[5]), Vector3.UP)
	_kamera.rotate_object_local(Vector3.BACK, -f[6])
	_kamera.fov = f[7]
	# Vor der Woelfin wird der Hintergrund weich.
	var nah: float = smoothstep(35.0, 39.5, zeit)
	_linse.dof_blur_far_enabled = nah > 0.0
	_linse.dof_blur_far_distance = _kamera.position.distance_to(Vector3(0, 4, -21)) + 2.0
	_linse.dof_blur_amount = 0.055 * nah
	_himmel.position = _kamera.position
	if _leute != null:
		_leute.stellen(zeit)
	for e in _fern:
		e[0].transform = Transform3D(Basis.looking_at(e[1], Vector3.UP), _kamera.position + e[1])
		e[2].drehen(1.0 + zeit * 0.03, zeit)
	RenderingServer.global_shader_parameter_set("film_zeit", zeit)
	_wand.set_shader_parameter("dichte", 1.0 - smoothstep(-0.05, 1.3, hier))
	_wand.set_shader_parameter("weg", zeit * 1.3 + 0.36 * (1.0 - exp(-maxf(hier, 0.0) / 0.4)))
	for r in _rauch:
		var a: float = fmod(r[2] + zeit * 0.11, 1.0)
		var g: float = (0.7 + 4.6 * a) * r[3]
		r[0].position = r[1] + Vector3(a * a * 6.0 + sin(zeit * 0.6 + r[2] * 9.0) * a * 0.5, a * 9.0, -a * a * 2.5) * r[3]
		r[0].scale = Vector3(g, g, 1.0)
		r[0].material_override.set_shader_parameter("kraft", 0.55 * smoothstep(0.0, 0.12, a) * (1.0 - smoothstep(0.45, 1.0, a)))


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
	for auftrag in _schreiber:
		WorkerThreadPool.wait_for_task_completion(auftrag)
	return true
