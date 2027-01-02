extends SceneTree

## Trailer, Einstellung 5 (Drehbuch: gymnastikschuh/einheiten/TRAILER.md): die Harpie im Abendlicht der blauen Sonne. Nah von vorn,
## Kampfschrei, die Kamera weicht zurueck, neben ihr tauchen voll besetzte Luftschiffe auf, dann zur Seite und die Kolonne zieht vorbei.
## Die Flotte steht im Ursprung und sieht nach +z; Kamera, Wolken und Rauch bewegen sich um sie. Eigene Bildnummern ab 0.
## Am Schluss zieht ein nahes Schiff durchs Bild, hinter seinem Ballon wechselt die Szene (uebergang.py). Ohne --headless,
## --fixed-fps 48 wie bei den anderen:
##   -s res://tools/trailer/einstellung_5.gd -- <ordner> [bild,bild,... oder von-bis] [nur_schiff]
## nur_schiff: allein das nahe Schiff auf durchsichtigem Grund (schiff_%04d.png) und schiff_lage_*.json mit der Ballonmitte im Bild.

const FPS: float = 24.0
const DAUER: float = 16.5
const GROESSE: Vector2i = Vector2i(1920, 1080)
const KARTEN: String = "D:/game/gymnastikschuh/einheiten/out/trailer/karten"
const GrosseWelt: GDScript = preload("res://tools/trailer/grosse_welt.gd")
const Figuren: GDScript = preload("res://tools/trailer/figuren.gd")
const Flotte: GDScript = preload("res://tools/trailer/luftflotte.gd")
const SONNE: Vector3 = Vector3(-0.63, 0.075, -0.775)
## Reisetempo gegen die Wolken (m/s) und Hoehe ueber den Kuppen.
const TEMPO: float = 26.0
const HOCH: float = 34.0

## Der letzte Punkt liegt hinter dem Ende: das Tempo bleibt bis zum Schluss gleich, und das nahe Schiff laesst sich bis dahin rechnen.
## Zeit, Kamera, Blickpunkt, Blickwinkel (senkrecht), Neigung in Grad. Dazwischen glatte Kurve.
const FAHRT: Array = [
	[0.0, Vector3(-0.55, 1.30, 2.95), Vector3(-0.05, 1.50, 0.4), 30.0, 1.0],
	[3.0, Vector3(0.10, 1.28, 2.62), Vector3(0.0, 1.55, 0.4), 29.0, 0.5],
	[5.9, Vector3(0.88, 1.36, 2.12), Vector3(0.02, 1.63, 0.4), 28.0, -1.0],
	[7.0, Vector3(0.80, 1.28, 2.75), Vector3(0.0, 1.58, 0.3), 29.5, 0.0],
	[8.8, Vector3(0.5, 0.95, 7.3), Vector3(0.0, 1.05, -1.0), 34.0, 0.0],
	[10.0, Vector3(2.6, 0.80, 8.4), Vector3(0.1, 1.00, -1.5), 34.5, -1.0],
	[12.0, Vector3(11.4, 0.6, 5.0), Vector3(0.0, 1.1, 0.0), 34.0, -1.5],
	[14.2, Vector3(16.8, 0.5, -6.5), Vector3(0.0, 1.0, -10.5), 34.0, 0.0],
	[17.5, Vector3(17.4, 0.9, -35.0), Vector3(0.0, 0.9, -41.0), 34.0, 0.5],
]

var _bilder: Array[int] = []
var _bild: int = 0
var _ordner: String = ""
var _buehne: SubViewport = null
var _kamera: Camera3D = null
var _himmel: ShaderMaterial = null
var _kuppel: MeshInstance3D = null
var _harpie: Node3D = null
var _spieler: AnimationPlayer = null
var _haar: Array[ShaderMaterial] = []
var _flotte: RefCounted = null
var _fetzen: Array = []
var _fern: Array = []
var _warm: int = 0
var _schreiber: Array[int] = []
var _nur_schiff: bool = false
var _lage: Dictionary = {}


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
	_nur_schiff = args.size() > 2 and args[2] == "nur_schiff"
	_buehne = SubViewport.new()
	_buehne.transparent_bg = _nur_schiff
	_buehne.size = GROESSE
	_buehne.own_world_3d = true
	_buehne.msaa_3d = Viewport.MSAA_4X
	_buehne.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(_buehne)
	RenderingServer.directional_shadow_atlas_set_size(8192, false)
	RenderingServer.directional_soft_shadow_filter_set_quality(RenderingServer.SHADOW_QUALITY_SOFT_HIGH)
	_licht_und_himmel()
	_figur()
	_flotte = Flotte.new()
	_flotte.aufstellen(_buehne, _stoff)
	_wolken()
	if _nur_schiff:
		_flotte.nur_nah()
		_harpie.visible = false
		for e in [[_kuppel]] + _fern + _fetzen:
			e[0].visible = false
	_stellen(_bilder[0])


func _stoff(name: String, werte: Dictionary = {}) -> ShaderMaterial:
	var mat: ShaderMaterial = ShaderMaterial.new()
	mat.shader = load("res://tools/trailer/%s.gdshader" % name)
	for k in werte:
		mat.set_shader_parameter(k, werte[k])
	return mat


func _setzen(mesh: Mesh, mat: Material, ort: Vector3) -> MeshInstance3D:
	var inst: MeshInstance3D = MeshInstance3D.new()
	inst.mesh = mesh
	inst.material_override = mat
	inst.position = ort
	inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_buehne.add_child(inst)
	return inst


func _sonnenlicht(farbe: Color, kraft: float, von: Vector3, schatten: bool) -> void:
	var licht: DirectionalLight3D = DirectionalLight3D.new()
	licht.light_color = farbe
	licht.light_energy = kraft
	licht.shadow_enabled = schatten
	licht.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
	licht.directional_shadow_max_distance = 70.0
	licht.light_angular_distance = 3.0 if schatten else 0.0
	licht.basis = Basis.looking_at(-von.normalized(), Vector3.UP)
	_buehne.add_child(licht)


func _licht_und_himmel() -> void:
	var env: Environment = Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.15, 0.12, 0.35)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.50, 0.44, 0.78)
	env.ambient_light_energy = 0.50
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_white = 1.8
	env.tonemap_exposure = 1.08
	env.ssao_enabled = true
	env.ssao_radius = 0.8
	env.ssao_intensity = 2.0
	env.glow_enabled = not _nur_schiff
	if _nur_schiff:
		env.background_mode = Environment.BG_CLEAR_COLOR
	env.glow_intensity = 0.55
	env.glow_bloom = 0.05
	env.glow_hdr_threshold = 0.95
	var welt: WorldEnvironment = WorldEnvironment.new()
	welt.environment = env
	_buehne.add_child(welt)
	_kamera = Camera3D.new()
	_kamera.near = 0.08
	_kamera.far = 9000.0
	_buehne.add_child(_kamera)
	_kamera.current = true
	# Die Sonne steht tief hinter ihr; von vorn kommt das Abendrot der Gegenseite.
	_sonnenlicht(Color(0.42, 0.68, 1.0), 3.4, SONNE + Vector3(0, 0.16, 0), true)
	_sonnenlicht(Color(1.0, 0.56, 0.48), 1.15, Vector3(0.55, 0.30, 0.80), true)
	_sonnenlicht(Color(0.60, 0.42, 0.95), 0.30, Vector3(0.1, -1.0, 0.3), false)
	var daten: PackedByteArray = FileAccess.get_file_as_bytes(KARTEN + "/wolken3d.bin")
	var schichten: Array[Image] = []
	for i in 128:
		schichten.append(Image.create_from_data(128, 128, false, Image.FORMAT_RG8, daten.slice(i * 32768, (i + 1) * 32768)))
	# Kleinere Stufen fuer die Ferne: je acht Punkte mitteln
	var kante: int = 128
	var vorher: Array[Image] = schichten.duplicate()
	while kante > 1:
		kante /= 2
		var neu: Array[Image] = []
		for i in kante:
			var a: Image = vorher[i * 2].duplicate()
			var b: Image = vorher[i * 2 + 1].duplicate()
			a.resize(kante, kante, Image.INTERPOLATE_BILINEAR)
			b.resize(kante, kante, Image.INTERPOLATE_BILINEAR)
			var da: PackedByteArray = a.get_data()
			var db: PackedByteArray = b.get_data()
			for q in da.size():
				da[q] = (da[q] + db[q]) / 2
			neu.append(Image.create_from_data(kante, kante, false, Image.FORMAT_RG8, da))
		schichten.append_array(neu)
		vorher = neu
	var raum: ImageTexture3D = ImageTexture3D.new()
	raum.create(Image.FORMAT_RG8, 128, 128, 128, true, schichten)
	_himmel = _stoff("himmel_abend", {"sonne": SONNE.normalized(), "wolken": raum})
	_himmel.render_priority = -20
	var kugel: SphereMesh = SphereMesh.new()
	kugel.radius = 6000.0
	kugel.height = 12000.0
	kugel.radial_segments = 128
	kugel.rings = 64
	_kuppel = _setzen(kugel, _himmel, Vector3.ZERO)
	_kuppel.sorting_offset = -6000.0
	_ferne_welt("hochhorst", Vector3(0.36, 0.30, -0.90), 1150.0, 0.55, 0.7)
	_ferne_welt("spiegelmoor", Vector3(-0.96, 0.36, 0.30), 900.0, 0.55, 2.4)


## Eine der anderen Scheibenwelten, blass am Abendhimmel (wie in einstellung_2.gd).
func _ferne_welt(name: String, richtung: Vector3, breite: float, klar: float, dreh: float) -> void:
	var foto: SubViewport = SubViewport.new()
	foto.size = Vector2i(1280, 640)
	foto.own_world_3d = true
	foto.transparent_bg = true
	foto.msaa_3d = Viewport.MSAA_4X
	foto.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(foto)
	var welt: Node3D = GrosseWelt.new()
	foto.add_child(welt)
	welt.bauen(name, KARTEN, Vector3(-0.7, 0.45, 0.2).normalized())
	welt.schein.visible = false
	var kamera: Camera3D = Camera3D.new()
	kamera.projection = Camera3D.PROJECTION_ORTHOGONAL
	kamera.size = 6.6
	foto.add_child(kamera)
	kamera.transform = Transform3D(Basis(), Vector3(0, 7.0, 26)).looking_at(Vector3(0, -1.0, 0), Vector3.UP)
	var quad: QuadMesh = QuadMesh.new()
	quad.size = Vector2(breite, breite * 0.5)
	var mat: ShaderMaterial = _stoff("schwebend", {"bild": foto.get_texture(), "klar": klar, "dunst": Vector3(0.20, 0.17, 0.55)})
	mat.render_priority = -15
	var inst: MeshInstance3D = _setzen(quad, mat, Vector3.ZERO)
	inst.sorting_offset = -3000.0
	_fern.append([inst, richtung.normalized() * 5000.0, welt, dreh])


func _figur() -> void:
	_harpie = Figuren.laden("trailer/modelle/harpy_flight.glb")
	_buehne.add_child(_harpie)
	for mi: MeshInstance3D in _harpie.find_children("*", "MeshInstance3D", true, false):
		mi.extra_cull_margin = 3.0
		for i in mi.mesh.get_surface_count():
			var mat: BaseMaterial3D = mi.mesh.surface_get_material(i)
			if mat.resource_name == "tuch":
				mat.albedo_color = Flotte.STAMM
			var schopf := mi.name.begins_with("Adlerhaube") or mi.name.begins_with("Federschopf")
			if mat.resource_name == "koerper_haar" or schopf:
				var neu: ShaderMaterial = _stoff("haar_wind", {"farbe": Color.WHITE if mat.vertex_color_use_as_albedo else mat.albedo_color,
					"punktfarbe": 1.0 if mat.vertex_color_use_as_albedo else 0.0, "kraft": 0.35 if schopf else 1.0})
				mi.set_surface_override_material(i, neu)
				_haar.append(neu)
			elif mat.resource_name.begins_with("hp_feder") or mi.name.begins_with("Fluegel") or mi.name.begins_with("Deckfedern"):
				# gegen die Sonne leuchten die Schwingen
				mat.backlight_enabled = true
				mat.backlight = Color(0.30, 0.30, 0.34)
	_spieler = Figuren.spieler(_harpie)
	_spieler.play("flug")
	_spieler.pause()


## Fetzen, die an der Kamera vorbeiziehen: erst an ihnen sieht man das Tempo.
func _wolken() -> void:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 12
	for i in 46:
		var nah: bool = i < 16
		var x: float = rng.randf_range(-1.0, 1.0) * (30.0 if nah else 90.0)
		var y: float = rng.randf_range(-13.0, -4.0) if nah else rng.randf_range(-34.0, -13.0)
		if nah and i % 4 == 0:
			y = rng.randf_range(7.0, 12.0)
		var g: float = rng.randf_range(5.0, 11.0) if nah else rng.randf_range(18.0, 42.0)
		var mat: ShaderMaterial = _stoff("ballen", {"eigen": float(i), "weich": 5.0 if nah else 14.0,
			"hell": Color(0.66, 0.70, 1.0) if i % 3 else Color(0.90, 0.58, 0.72), "dunkel": Color(0.26, 0.18, 0.46)})
		var inst: MeshInstance3D = _setzen(QuadMesh.new(), mat, Vector3.ZERO)
		inst.extra_cull_margin = 60.0
		inst.scale = Vector3(g * 1.9, g * 0.8, 1.0)
		_fetzen.append([inst, Vector3(x, y, rng.randf_range(0.0, 260.0)), rng.randf_range(0.10, 0.26) if nah else rng.randf_range(0.20, 0.42)])


## Glatte Kurve durch die Stuetzpunkte (Hermite, Steigung aus den Nachbarn).
static func _bahn(zeit: float, spalte: int) -> Variant:
	var i: int = 0
	while i < FAHRT.size() - 2 and zeit > FAHRT[i + 1][0]:
		i += 1
	var a: Array = FAHRT[i]
	var b: Array = FAHRT[i + 1]
	var l: float = b[0] - a[0]
	var u: float = clampf((zeit - a[0]) / l, 0.0, 1.0)
	var ma: Variant = (b[spalte] - a[spalte]) / l * (0.0 if i == 0 else 1.0)
	if i > 0:
		ma = _steigung(i, spalte)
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
	RenderingServer.global_shader_parameter_set("film_zeit", zeit)
	var schrei: float = smoothstep(5.95, 6.08, zeit) * (1.0 - smoothstep(6.5, 7.4, zeit))
	var ruck: Vector3 = Vector3(sin(zeit * 61.0) + sin(zeit * 37.0 + 1.0), sin(zeit * 53.0 + 2.0) + sin(zeit * 41.0), 0.0) * 0.0045 * schrei
	var wiegt: Vector3 = Vector3(sin(zeit * 0.9), sin(zeit * 1.3 + 1.0), 0.0) * 0.012
	_kamera.position = _bahn(zeit, 1) + wiegt
	_kamera.basis = Basis.looking_at(_bahn(zeit, 2) + ruck + wiegt * 0.4 - _kamera.position, Vector3.UP)
	_kamera.rotate_object_local(Vector3.BACK, deg_to_rad(_bahn(zeit, 4)))
	_kamera.fov = _bahn(zeit, 3)
	_kuppel.position = _kamera.position
	_himmel.set_shader_parameter("ort", Vector3(_kamera.position.x + 900.0, _kamera.position.y + HOCH, _kamera.position.z + zeit * TEMPO + 300.0))
	_spieler.play("flug")
	_spieler.seek(zeit, true)
	_spieler.pause()
	_harpie.position = Vector3(0.05 * sin(zeit * 0.8), 0.06 * sin(zeit * 0.55 + 1.0), 0.10 * sin(zeit * 0.4))
	var k: Skeleton3D = Figuren.skelett(_harpie)
	var kopf: Vector3 = k.get_bone_global_pose(k.find_bone("head")) * Vector3(0, 0.07, 0)
	for m in _haar:
		m.set_shader_parameter("kopf", kopf)
	_flotte.stellen(zeit, 9.0)
	for f in _fetzen:
		var z: float = fposmod(f[1].z - zeit * TEMPO, 260.0) - 170.0
		f[0].position = Vector3(f[1].x, f[1].y, z)
		f[0].material_override.set_shader_parameter("kraft", f[2] * smoothstep(-170.0, -120.0, z) * (1.0 - smoothstep(60.0, 90.0, z)))
	for e in _fern:
		e[0].transform = Transform3D(Basis.looking_at(e[1], Vector3.UP), _kamera.position + e[1])
		e[2].drehen(e[3] + zeit * 0.03, zeit)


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
	if _nur_schiff:
		var p: Vector2 = _kamera.unproject_position(_flotte.nah_mitte(bild / FPS))
		_lage[str(bild)] = [p.x / GROESSE.x, p.y / GROESSE.y]
	_schreiber.append(WorkerThreadPool.add_task(_packen.bind(_buehne.get_texture().get_image(), "%s/%s_%04d.png" % [_ordner, "schiff" if _nur_schiff else "roh", bild])))
	if _schreiber.size() > 6:
		WorkerThreadPool.wait_for_task_completion(_schreiber.pop_front())
	_bild += 1
	if _bild % 24 == 0:
		print(bild, "  ", Time.get_ticks_msec() / 1000, " s")
	if _bild < _bilder.size():
		return false
	for auftrag in _schreiber:
		WorkerThreadPool.wait_for_task_completion(auftrag)
	if _nur_schiff:
		FileAccess.open("%s/schiff_lage_%04d.json" % [_ordner, _bilder[0]], FileAccess.WRITE).store_string(JSON.stringify(_lage))
	return true
