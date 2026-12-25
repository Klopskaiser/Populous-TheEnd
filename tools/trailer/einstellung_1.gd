extends SceneTree

## Trailer, Einstellung 1 (Drehbuch: gymnastikschuh/einheiten/TRAILER.md): Flug durchs All, dann auf
## eine Scheibenwelt zu und in ihre Wolken hinein (weiter in einstellung_2.gd), im Look des Intros von "Populous: The Beginning".
## Schreibt Rohbilder und je Bild die Lage der Sonne; den Look macht look.py. Ohne --headless:
## (48, weil jedes Bild zwei Durchlaeufe braucht: so laufen Wasser und Sonne im richtigen Tempo.)
##   --fixed-fps 48 -s res://tools/trailer/einstellung_1.gd -- <ordner> [bild,bild,...]

const FPS: float = 24.0
## Flug bis vor die Welt; danach taucht die Kamera ein.
const DAUER: float = 8.0
const GANZ: float = 10.0
const EINTAUCHEN: float = 6.6
const KARTEN: String = "D:/game/gymnastikschuh/einheiten/out/trailer/karten"
const GrosseWelt: GDScript = preload("res://tools/trailer/grosse_welt.gd")
const LICHT: Vector3 = Vector3(0.80, 0.62, 0.05)
const GROESSE: Vector2i = Vector2i(1920, 1080)
const WELT: String = "furtwacht"
## Blau wie im Kampagnenmenue; am Himmel misst sie gut 30 Grad.
const SONNE: Vector3 = Vector3(780, -30, -900)
const SONNE_RADIUS: float = 330.0
## Wie weit die Scheiben zur Kamera kippen.
const NEIGUNG: float = 0.20

## Alle Welten ziehen auf Kreisbahnen um die Sonne, innen schneller als aussen: Tempo der Zielwelt
## (Einheiten je Sekunde) und auf welcher Strecke zur Sonne hin es sich um den Faktor e aendert.
const TEMPO: float = 16.0
const TEMPO_STRECKE: float = 130.0
## Eigendrehung (rad/s); die der Nachbarn weicht davon ab.
const DREH0: float = 2.6
const DREHUNG: float = 0.03

## Die anderen Scheibenwelten: Aussehen, Ort beim ersten Bild, Groesse, Kippung. Die Zielwelt beginnt
## im Ursprung. Die Bahnen liegen viel enger als im Kampagnenmenue, damit die Welten so gross im Bild
## stehen wie die Planeten im alten Intro; die Plaetze sind so gesucht, dass sie einander im Flug
## moeglichst nicht verdecken. Die drei hinter der Zielwelt sind in Hoehe und Tiefe gestaffelt.
const NACHBARN: Array = [
	["perlgrund", Vector3(-74, 26, 93), 1.9, 0.30],
	["glutpfad", Vector3(-34, 30, 58), 1.9, 0.42],
	["stillwinkel", Vector3(-68, -16, -11), 1.9, 0.24],
	["kahle_hoehe", Vector3(-22, 19, -48), 1.8, 0.22],
	["spiegelmoor", Vector3(-52, -11, -122), 1.35, 0.16],
	["hochhorst", Vector3(-155, 15, -571), 2.3, 0.16],
	["nebeltal", Vector3(0, 4, -66), 1.35, 0.16],
]

## Kamerafahrt um die Welt: Abstand, Richtung (Grad, 0 = von vorn, + = links herum) und Hoehe (Grad).
## Am Anfang liegt die Welt klein vor der Sonne, am Ende steht die Sonne rechts hinter ihr.
const ABSTAND: Vector2 = Vector2(170.0, 13.2)
const RICHTUNG: Vector2 = Vector2(41.0, 12.0)
const HOEHE: Vector2 = Vector2(6.0, 23.0)
## Wie weit der Blick neben die Welt zielt (Grad nach links, nach oben).
const NEBEN: Array[Vector2] = [Vector2(17.5, 4.0), Vector2(-5.0, 4.6)]

var _bild: int = 0
var _bilder: Array[int] = []
var _ordner: String = ""
var _buehne: SubViewport = null
var _kamera: Camera3D = null
var _himmel: MeshInstance3D = null
var _welt: Node3D = null
var _wand: ShaderMaterial = null
var _sonne: ShaderMaterial = null
var _nachbarn: Array[Node3D] = []
var _lage: Array = []
var _warm: int = 0
var _schreiber: Array[int] = []


func _initialize() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	_ordner = args[0]
	DirAccess.make_dir_recursive_absolute(_ordner)
	if args.size() > 1:
		for teil in args[1].split(","):
			_bilder.append(int(teil))
	else:
		_bilder.assign(range(int(GANZ * FPS)))
	RenderingServer.global_shader_parameter_add("film_zeit", RenderingServer.GLOBAL_VAR_TYPE_FLOAT, 0.0)
	_buehne = SubViewport.new()
	_buehne.size = GROESSE
	_buehne.own_world_3d = true
	_buehne.msaa_3d = Viewport.MSAA_4X
	_buehne.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(_buehne)
	_bauen()
	_stellen(_bilder[0])


func _bauen() -> void:
	var env: Environment = Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color.BLACK
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.40, 0.46, 0.68)
	env.ambient_light_energy = 0.55
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_white = 1.6
	var welt_env: WorldEnvironment = WorldEnvironment.new()
	welt_env.environment = env
	_buehne.add_child(welt_env)
	_kamera = Camera3D.new()
	_kamera.fov = 38.0
	_kamera.near = 0.05
	_kamera.far = 9000.0
	_buehne.add_child(_kamera)
	_kamera.current = true
	# Das Licht kommt von der Sonnenseite, aber hoeher und weiter vorn: sonst streift es die Scheibe nur.
	var licht: DirectionalLight3D = DirectionalLight3D.new()
	licht.light_color = Color(0.84, 0.92, 1.0)
	licht.light_energy = 2.9
	licht.shadow_enabled = true
	licht.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
	licht.directional_shadow_max_distance = 180.0
	licht.basis = Basis.looking_at(-Vector3(0.80, 0.62, 0.05).normalized(), Vector3.UP)
	_buehne.add_child(licht)
	RenderingServer.directional_shadow_atlas_set_size(8192, false)
	var gegen: DirectionalLight3D = DirectionalLight3D.new()
	gegen.light_color = Color(0.40, 0.52, 1.0)
	gegen.light_energy = 0.30
	gegen.basis = Basis.looking_at(Vector3(0.5, -0.2, -0.8).normalized(), Vector3.UP)
	_buehne.add_child(gegen)

	var kuppel: SphereMesh = SphereMesh.new()
	kuppel.radius = 6000.0
	kuppel.height = 12000.0
	_himmel = _setzen(kuppel, _stoff("himmel", {"sonne": SONNE.normalized()}), Vector3.ZERO)
	var quad: QuadMesh = QuadMesh.new()
	quad.size = Vector2.ONE * SONNE_RADIUS * 3.2
	_sonne = _stoff("sonne", {})
	var inst: MeshInstance3D = _setzen(quad, _sonne, SONNE)
	inst.extra_cull_margin = 2000.0
	# Vor den Flammen die Oberflaeche der Sonne aus dem Kampagnenmenue.
	var ball: SphereMesh = SphereMesh.new()
	ball.radius = SONNE_RADIUS
	ball.height = SONNE_RADIUS * 2.0
	ball.radial_segments = 128
	ball.rings = 64
	var flaeche: ShaderMaterial = ShaderMaterial.new()
	flaeche.shader = load("res://shaders/campaign_sun.gdshader")
	flaeche.set_shader_parameter("cool", Vector3(0.01, 0.09, 0.78))
	flaeche.set_shader_parameter("hot", Vector3(0.05, 0.27, 0.95))
	flaeche.set_shader_parameter("rim_glow", Vector3(0.05, 0.22, 0.85))
	flaeche.set_shader_parameter("grains", 1.0)
	_setzen(ball, flaeche, SONNE)
	_setzen(DiscPlanet.glow_quad(SONNE_RADIUS * 5.0), DiscPlanet.glow_material(Color(0.10, 0.32, 1.0), 0.55, 3.0, 0.45), SONNE)
	# Nach dem Staub gezeichnet: vor der Sonne sieht man ihn nicht aufblitzen.
	_sonne.render_priority = 1

	_welt = _scheibe(WELT, Vector3.ZERO, 1.0, Basis(Vector3.RIGHT, NEIGUNG))
	for n in NACHBARN:
		# Jede kippt zu der Stelle der Fahrt, von der man sie am besten sieht.
		var wann: float = 0.0 if n[1].z > 0.0 else 1.0
		var zu: Vector3 = _ort(wann) - _bahn(n[1], wann * DAUER)
		zu.y = 0.0
		_nachbarn.append(_scheibe(n[0], n[1], n[2], Basis(Vector3.UP.cross(zu).normalized(), n[3])))
	_staub()
	var wand: QuadMesh = QuadMesh.new()
	_wand = _stoff("wolkenwand", {})
	_wand.render_priority = 100
	_setzen(wand, _wand, Vector3.ZERO).extra_cull_margin = 16000.0


func _stoff(name: String, werte: Dictionary) -> ShaderMaterial:
	var mat: ShaderMaterial = ShaderMaterial.new()
	mat.shader = load("res://tools/trailer/%s.gdshader" % name)
	for k in werte:
		mat.set_shader_parameter(k, werte[k])
	return mat


func _setzen(mesh: Mesh, mat: Material, ort: Vector3) -> MeshInstance3D:
	var inst: MeshInstance3D = MeshInstance3D.new()
	inst.mesh = mesh
	inst.material_override = mat
	inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	inst.position = ort
	_buehne.add_child(inst)
	return inst


func _scheibe(aussehen: String, ort: Vector3, groesse: float, lage: Basis) -> Node3D:
	var welt: Node3D = GrosseWelt.new()
	_buehne.add_child(welt)
	welt.bauen(aussehen, KARTEN, LICHT.normalized())
	welt.transform = Transform3D(lage.scaled(Vector3.ONE * groesse), ort)
	return welt


## Matte Punkte entlang der Fahrt: an ihnen sieht man, dass die Kamera fliegt.
func _staub() -> void:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 7
	var punkt: SphereMesh = SphereMesh.new()
	punkt.radius = 0.5
	punkt.height = 1.0
	punkt.radial_segments = 6
	punkt.rings = 3
	var viele: MultiMesh = MultiMesh.new()
	viele.transform_format = MultiMesh.TRANSFORM_3D
	viele.mesh = punkt
	viele.instance_count = 420
	for i in range(viele.instance_count):
		var w: float = rng.randf_range(0.0, TAU)
		var hoch: float = rng.randf_range(-1.0, 1.0)
		var ort: Vector3 = _ort(rng.randf_range(0.0, 0.85))
		ort += Vector3(cos(w), hoch * 0.7, sin(w)) * rng.randf_range(5.0, 60.0)
		viele.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ONE * rng.randf_range(0.02, 0.055)), ort))
	var mm: MultiMeshInstance3D = MultiMeshInstance3D.new()
	mm.multimesh = viele
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = Color(0.40, 0.46, 0.56)
	mm.material_override = mat
	_buehne.add_child(mm)


## Wie schnell der Abstand schrumpft (Anteil je Sekunde): ruhig los, zuegig in der Mitte, sanft aus.
static func _zug(t: float) -> float:
	return 0.07 + 0.67 * smoothstep(0.05, 0.62, t) - 0.40 * smoothstep(0.62, 1.05, t)


static func _abstand(t: float) -> float:
	var ganz: float = 0.0
	var bis: float = 0.0
	for i in range(400):
		var u: float = (i + 0.5) / 400.0
		ganz += _zug(u)
		bis += _zug(u) * clampf(t * 400.0 - i, 0.0, 1.0)
	# Statt vor der Welt stehen zu bleiben, faellt die Kamera immer schneller hinein.
	var tiefer: float = maxf(t * DAUER - EINTAUCHEN, 0.0)
	return ABSTAND.x * pow(ABSTAND.y / ABSTAND.x, bis / ganz) * exp(-0.30 * tiefer * tiefer)


## Wo eine Welt nach `zeit` Sekunden steht, die beim ersten Bild in `start` war.
static func _bahn(start: Vector3, zeit: float) -> Vector3:
	var arm: Vector3 = start - SONNE
	var radius: float = Vector2(arm.x, arm.z).length()
	var ziel_radius: float = Vector2(SONNE.x, SONNE.z).length()
	var tempo: float = TEMPO * exp((ziel_radius - radius) / TEMPO_STRECKE)
	return SONNE + arm.rotated(Vector3.UP, tempo * zeit / radius)


## Die Zielwelt, wie die Kamera ihr folgt: Zuerst zieht sie vor der Sonne vorbei, dann schwenkt die
## Kamera auf ihre Bahn ein und fliegt am Ende mit.
static func _gefolgt(t: float) -> Vector3:
	var rest: float = 0.0
	for i in range(400):
		var u: float = (i + 0.5) / 400.0
		rest += smoothstep(0.12, 0.55, u) / 400.0 * (1.0 - clampf(t * 400.0 - i, 0.0, 1.0))
	return _bahn(Vector3.ZERO, DAUER * (maxf(t, 1.0) - rest))


static func _ort(t: float) -> Vector3:
	var um: float = deg_to_rad(lerpf(RICHTUNG.x, RICHTUNG.y, smoothstep(0.25, 1.0, t)))
	var hoch: float = deg_to_rad(lerpf(HOEHE.x, HOEHE.y, smoothstep(0.15, 1.05, t)) + 24.0 * smoothstep(EINTAUCHEN / DAUER, GANZ / DAUER, t))
	return _gefolgt(t) + Vector3(-sin(um) * cos(hoch), sin(hoch), cos(um) * cos(hoch)) * _abstand(t)


func _stellen(bild: int) -> void:
	var zeit: float = bild / FPS
	var t: float = zeit / DAUER
	_kamera.position = _ort(t)
	var neben: Vector2 = NEBEN[0].lerp(NEBEN[1], smoothstep(0.22, 1.0, t)) * (1.0 - smoothstep(EINTAUCHEN / DAUER, 1.16, t))
	_kamera.basis = Basis.looking_at(_gefolgt(t) - _kamera.position, Vector3.UP)
	_kamera.rotate_object_local(Vector3.UP, deg_to_rad(neben.x))
	_kamera.rotate_object_local(Vector3.RIGHT, deg_to_rad(neben.y))
	_kamera.rotate_object_local(Vector3.BACK, lerpf(-0.09, 0.02, smoothstep(0.0, 1.0, t)))
	_himmel.position = _kamera.position
	_welt.position = _bahn(Vector3.ZERO, zeit)
	_welt.drehen(DREH0 + (zeit - DAUER) * DREHUNG, zeit)
	_sonne.set_shader_parameter("zeit", zeit)
	RenderingServer.global_shader_parameter_set("film_zeit", zeit)
	# Zu geht das Bild erst, wenn die Kamera wirklich in die Wolken faellt (sie liegen 0.17 bis 0.38 ueber dem Land).
	# Vorher ziehen nur einzelne Schwaden vorbei.
	var hoch: float = (_welt.transform.affine_inverse() * _kamera.position).y
	var zu: float = maxf(1.0 - smoothstep(0.26, 0.92, hoch), smoothstep(9.80, 9.95, zeit))
	_wand.set_shader_parameter("dichte", maxf(0.25 * (1.0 - smoothstep(0.75, 1.7, hoch)), zu))
	# Die Schwaden werden schneller, je tiefer sie faellt; bei Bild 240 uebernimmt einstellung_2.gd.
	_wand.set_shader_parameter("weg", zeit * 1.3 + 0.45 * (pow(maxf(zeit - 9.0, 0.0), 2.0) - 1.0))
	for k in range(_nachbarn.size()):
		_nachbarn[k].position = _bahn(NACHBARN[k][1], zeit)
		_nachbarn[k].drehen(1.0 + k * 1.7 + zeit * DREHUNG * (0.8 + 0.5 * fmod(k * 0.62, 1.0)), zeit)
		if _nachbarn[k].position.distance_to(_kamera.position) < 9.0 * NACHBARN[k][2]:
			push_warning("Kamera nah an %s bei %.2f s" % [NACHBARN[k][0], zeit])


static func _packen(foto: Image, ziel: String) -> void:
	foto.save_png(ziel)


func _process(_delta: float) -> bool:
	# Ein paar Bilder Vorlauf, bis Shader und Schatten stehen.
	if _warm < 4:
		_warm += 1
		return false
	var bild: int = _bilder[_bild]
	if _warm == 4:
		_warm = 5
		_stellen(bild)
		return false
	_warm = 4
	RenderingServer.force_draw(false)
	# Das Packen der PNGs dauert laenger als das Rendern: nebenher.
	_schreiber.append(WorkerThreadPool.add_task(_packen.bind(_buehne.get_texture().get_image(), "%s/roh_%04d.png" % [_ordner, bild])))
	if _schreiber.size() > 6:
		WorkerThreadPool.wait_for_task_completion(_schreiber.pop_front())
	var vor: Vector3 = _kamera.global_transform.affine_inverse() * SONNE
	var s: Vector2 = _kamera.unproject_position(SONNE) if vor.z < 0.0 else Vector2(9999, 9999)
	var rad: float = SONNE_RADIUS / -vor.z / tan(deg_to_rad(_kamera.fov * 0.5)) * GROESSE.y * 0.5
	_lage.append([bild, s.x / GROESSE.x, s.y / GROESSE.y, rad / GROESSE.y])
	_bild += 1
	if _bild < _bilder.size():
		return false
	for auftrag in _schreiber:
		WorkerThreadPool.wait_for_task_completion(auftrag)
	var datei: FileAccess = FileAccess.open(_ordner + "/lage.json", FileAccess.WRITE)
	datei.store_string(JSON.stringify(_lage))
	datei.close()
	return true
