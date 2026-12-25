extends SceneTree

## Trailer, Einstellung 7 (Drehbuch: gymnastikschuh/einheiten/TRAILER.md): die Lamia am Strand von Perlgrund. Dieses Skript hat nur Kamera,
## Bildschleife und Hilfen; was zu sehen ist, steht in den Bausteinen (TEILE). Gemeinsame Masse (Sandhoehe, ihr Weg) kommen aus strand.py.
## Achsen: Meer bei -x, Land bei +x, Wasserlinie laeuft in z, ruhiger Wasserspiegel y = 0. Zeit 0 = Schwarz am Ende von Nr. 6.
##   --path D:/game/Populous-TheEnd --fixed-fps 48 --resolution 320x180 -s res://tools/trailer/einstellung_7.gd -- <ordner> [0,24,48 | 0-251] [bausteine | ohne]
## Bausteine haben `aufstellen(szene)` und `stellen(zeit)`; alles haengt nur an der Bildzeit (Shader: film_zeit), nichts am Vorbild.

const FPS: float = 24.0
const DAUER: float = 20.0
const GROESSE: Vector2i = Vector2i(1920, 1080)
const KARTEN: String = "D:/game/gymnastikschuh/einheiten/out/trailer/karten"
const TEILE: Array[String] = ["strand", "strand_lamia", "strand_feuer", "strand_predigt", "strand_sturm"]
const Zeit: GDScript = preload("res://tools/trailer/strand_zeit.gd")
## Feine Hoehenkarte rund um die Buehne: BUEHNE_N x BUEHNE_N Werte (float32, zeilenweise nach z), Mitte (0, 0)
const BUEHNE_N: int = 2048
const BUEHNE_BREIT: float = 160.0

## Zeit, Kamera, Blickpunkt, Blickwinkel, Neigung (Grad)
const FAHRT: Array = [
	[0.0, Vector3(0.75, 0.17, 1.20), Vector3(-4.0, 0.55, -4.0), 42.0, 2.0],
	[1.4, Vector3(0.75, 0.20, 1.22), Vector3(-3.0, 0.60, -3.1), 42.0, 1.0],
	[2.6, Vector3(0.62, 0.90, 1.60), Vector3(-1.45, 1.05, -2.0), 41.0, 0.0],
	[3.6, Vector3(0.55, 1.25, 2.60), Vector3(-0.75, 1.20, -0.9), 40.0, 0.0],
	[5.0, Vector3(-0.65, 1.345, 4.37), Vector3(-0.05, 1.13, 1.05), 39.0, 0.0],
	[6.2, Vector3(-2.05, 1.28, 4.95), Vector3(0.15, 1.02, 2.15), 38.0, 0.0],
	[7.2, Vector3(-2.72, 1.12, 5.22), Vector3(0.0, 0.93, 3.2), 37.0, 0.0],
	[8.3, Vector3(-2.70, 1.02, 5.20), Vector3(-0.74, 0.88, 3.66), 36.0, 0.0],
	[9.1, Vector3(-2.74, 1.06, 5.32), Vector3(-0.90, 0.66, 3.76), 40.0, 0.0],
	[10.0, Vector3(-2.84, 1.10, 5.50), Vector3(-0.92, 0.66, 3.80), 40.5, 0.0],
	[10.5, Vector3(-2.80, 1.11, 5.62), Vector3(-0.92, 0.74, 3.78), 40.0, 0.0],
	# im Bogen hinter sie: sie steht rechts gross im Bild, links die Bucht
	[11.3, Vector3(-2.00, 1.25, 6.02), Vector3(-0.75, 1.10, 3.50), 40.0, 0.0],
	[12.1, Vector3(-0.95, 1.38, 5.98), Vector3(-1.20, 1.40, 3.50), 41.0, 0.0],
	[12.9, Vector3(-0.22, 1.45, 5.68), Vector3(-1.55, 1.72, 3.60), 42.0, 0.0],
	[13.9, Vector3(0.02, 1.45, 5.50), Vector3(-1.65, 1.76, 3.65), 42.0, 0.0],
	[15.6, Vector3(0.06, 1.44, 5.44), Vector3(-1.50, 1.68, 3.45), 38.5, 0.0],
	[17.4, Vector3(0.08, 1.44, 5.42), Vector3(-1.46, 1.64, 3.42), 37.5, 0.0],
	[18.5, Vector3(0.06, 1.45, 5.42), Vector3(-1.35, 1.60, 3.45), 38.0, 0.0],
	[20.0, Vector3(-0.02, 1.46, 5.22), Vector3(-0.62, 1.48, 3.55), 36.0, 0.0],
]

var _bilder: Array[int] = []
var _bild: int = 0
var _ordner: String = ""
var _buehne: SubViewport = null
var _kamera: Camera3D = null
var _linse: CameraAttributesPractical = CameraAttributesPractical.new()
var _hoehe: PackedFloat32Array
var _teile: Dictionary = {}
var _warm: int = 0
var _schreiber: Array[int] = []
## Ihre Lage je 1/24 s aus strand.py: [x, y, z, Drehung um y, Weg]
var _weg: Array = []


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
	_hoehe = FileAccess.get_file_as_bytes(KARTEN + "/strand_buehne.bin").to_float32_array()
	_weg = JSON.parse_string(FileAccess.get_file_as_string(KARTEN + "/lamia_weg.json"))["weg"]
	_kamera = Camera3D.new()
	_kamera.near = 0.04
	_kamera.far = 9000.0
	_buehne.add_child(_kamera)
	_kamera.current = true
	_kamera.attributes = _linse
	for name in TEILE:
		if args.size() < 3 or name in args[2].split(","):
			var pfad: String = "res://tools/trailer/%s.gd" % name
			var skript: GDScript = load(pfad) if ResourceLoader.exists(pfad) else null
			if skript == null or not skript.can_instantiate():
				push_error("Baustein fehlt: " + name)
				continue
			_teile[name] = skript.new()
			_teile[name].aufstellen(self)
	if not _teile.has("strand"):
		_ersatz()
	_stellen(_bilder[0])


## Schlichter Strand fuer Proben ohne den Baustein strand.
func _ersatz() -> void:
	var env: Environment = Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.45, 0.65, 0.85)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.75, 0.82, 0.95)
	env.ambient_light_energy = 0.6
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	var welt: WorldEnvironment = WorldEnvironment.new()
	welt.environment = env
	_buehne.add_child(welt)
	var licht: DirectionalLight3D = DirectionalLight3D.new()
	licht.light_energy = 1.4
	licht.shadow_enabled = true
	licht.basis = Basis.looking_at(-Vector3(-0.75, 0.60, 0.22).normalized(), Vector3.UP)
	_buehne.add_child(licht)
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for j in 121:
		for i in 121:
			st.add_vertex(Vector3(i * 0.5 - 30.0, _boden(i * 0.5 - 30.0, j * 0.5 - 30.0), j * 0.5 - 30.0))
	for j in 120:
		for i in 120:
			var a: int = j * 121 + i
			for k in [a, a + 1, a + 121, a + 1, a + 122, a + 121]:
				st.add_index(k)
	st.generate_normals()
	var sand: StandardMaterial3D = StandardMaterial3D.new()
	sand.albedo_color = Color(0.78, 0.70, 0.55)
	_setzen(st.commit(), sand, Vector3.ZERO, true)
	var meer: PlaneMesh = PlaneMesh.new()
	meer.size = Vector2(60, 60)
	var wasser: StandardMaterial3D = StandardMaterial3D.new()
	wasser.albedo_color = Color(0.1, 0.55, 0.65, 0.6)
	wasser.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_setzen(meer, wasser, Vector3(-30, 0, 0))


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


## Hoehe des Sands (nur auf der Buehne, |x| und |z| < 79 m).
func _boden(x: float, z: float) -> float:
	var u: float = clampf((x / BUEHNE_BREIT + 0.5) * BUEHNE_N - 0.5, 0.0, BUEHNE_N - 1.01)
	var v: float = clampf((z / BUEHNE_BREIT + 0.5) * BUEHNE_N - 0.5, 0.0, BUEHNE_N - 1.01)
	var i: int = int(u)
	var j: int = int(v)
	return lerpf(lerpf(_hoehe[j * BUEHNE_N + i], _hoehe[j * BUEHNE_N + i + 1], u - i), lerpf(_hoehe[(j + 1) * BUEHNE_N + i], _hoehe[(j + 1) * BUEHNE_N + i + 1], u - i), v - j)


## Hoehe des Wasserspiegels samt Wellen zur Zeit `zeit` (strand.gd rechnet dieselbe Formel wie der Shader).
func _wasser(x: float, z: float, zeit: float) -> float:
	return _teile["strand"].wasserstand(x, z, zeit) if _teile.has("strand") else 0.0


## Lage der Lamia: Ort am Boden und Drehung um y.
func _lamia(zeit: float) -> Transform3D:
	var f: float = clampf(zeit * FPS, 0.0, _weg.size() - 1.001)
	var a: Array = _weg[int(f)]
	var b: Array = _weg[int(f) + 1]
	var u: float = f - int(f)
	return Transform3D(Basis(Vector3.UP, lerp_angle(a[3], b[3], u)), Vector3(lerpf(a[0], b[0], u), lerpf(a[1], b[1], u), lerpf(a[2], b[2], u)))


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
	var wiegt: Vector3 = Vector3(sin(zeit * 0.9), sin(zeit * 1.3 + 1.0), 0.0) * 0.008
	_kamera.position = _bahn(zeit, 1) + wiegt
	_kamera.basis = Basis.looking_at(_bahn(zeit, 2) + wiegt * 0.4 - _kamera.position, Vector3.UP)
	_kamera.rotate_object_local(Vector3.BACK, deg_to_rad(_bahn(zeit, 4)))
	_kamera.fov = _bahn(zeit, 3)
	# Beim Saeen wird der Hain weich, damit sie davor steht
	var nah: float = smoothstep(7.4, 8.4, zeit) * (1.0 - smoothstep(10.5, 11.6, zeit))
	_linse.dof_blur_far_enabled = nah > 0.0
	_linse.dof_blur_far_distance = 5.0
	_linse.dof_blur_far_transition = 3.5
	_linse.dof_blur_amount = 0.075 * nah
	if _teile.has("strand"):
		_teile["strand"].dunkel = Zeit.dunkel(zeit)
		_teile["strand"].wind = Zeit.wind(zeit)
	for name in _teile:
		_teile[name].stellen(zeit)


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
