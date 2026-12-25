extends SceneTree

## Trailer, Einstellung 8 (Drehbuch: gymnastikschuh/einheiten/TRAILER_ROADMAP.md): die Fuchsmagierin im Spiegelmoor. Dieses Skript hat nur Kamera,
## Bildschleife und Hilfen; was zu sehen ist, steht in den Bausteinen (TEILE). Wasserspiegel y = 0, die Ritualkammer steht im Ursprung, der Steg
## kommt aus +z. Zeit 0 = weisser Dunst am Ende von Nr. 7.
##   --path D:/game/Populous-TheEnd --fixed-fps 48 --resolution 320x180 -s res://tools/trailer/einstellung_8.gd -- <ordner> [0,24,48 | 0-251] [bausteine]
## Bausteine haben `aufstellen(szene)` und `stellen(zeit)`; alles haengt nur an der Bildzeit (Shader: film_zeit), nichts am Vorbild.

const Zeit: GDScript = preload("res://tools/trailer/moor_zeit.gd")
const FPS: float = 24.0
const DAUER: float = 12.0
const GROESSE: Vector2i = Vector2i(1920, 1080)
const TEILE: Array[String] = ["moor", "moor_kreis", "moor_leute", "moor_fuechsin", "moor_licht", "moor_uebergang"]

## Zeit, Kamera, Blickpunkt, Blickwinkel, Neigung (Grad). Immer rechts vom Steg (x > 1.6) durch die Schneise im Schilf; ab 8.4 s gelten die Orte fuer
## ein Gesicht bei GESICHT und wandern mit, wenn es woanders steht (_versatz)
const FAHRT: Array = [
	[0.0, Vector3(3.40, 0.40, 23.6), Vector3(-0.35, 1.25, 4.0), 40.0, 0.0],
	[1.0, Vector3(3.40, 0.43, 19.0), Vector3(0.35, 1.32, 4.0), 39.5, 0.0],
	[2.0, Vector3(3.36, 0.62, 15.2), Vector3(1.12, 1.48, 4.5), 38.5, 0.0],
	[3.0, Vector3(3.18, 1.14, 12.4), Vector3(1.52, 1.72, 5.4), 37.0, 0.0],
	[4.0, Vector3(2.86, 1.62, 10.7), Vector3(1.72, 1.88, 6.0), 36.0, 0.0],
	[5.2, Vector3(2.44, 1.83, 9.80), Vector3(1.78, 1.95, 6.0), 35.0, 0.0],
	[6.6, Vector3(2.02, 1.92, 9.25), Vector3(1.82, 1.99, 6.2), 34.0, 0.0],
	[7.8, Vector3(1.98, 1.97, 8.92), Vector3(1.98, 2.02, 6.4), 33.0, 0.0],
	[8.7, Vector3(2.22, 2.03, 8.45), Vector3(2.22, 2.08, 6.6), 31.0, 0.0],
	[9.5, Vector3(2.44, 2.10, 7.92), Vector3(2.42, 2.135, 6.85), 28.0, 0.0],
	[10.3, Vector3(2.49, 2.125, 7.68), Vector3(2.44, 2.150, 6.85), 26.5, 0.0],
	[11.2, Vector3(2.50, 2.130, 7.60), Vector3(2.44, 2.150, 6.85), 26.0, 0.0],
	[12.0, Vector3(2.50, 2.135, 7.54), Vector3(2.44, 2.150, 6.85), 25.5, 0.0],
]
## Mitte zwischen ihren Augen, fuer die FAHRT oben gilt
const GESICHT: Vector3 = Vector3(2.44, 2.185, 6.85)
## Mitte zwischen den Pupillen im Kopfknochen
const AUGEN: Vector3 = Vector3(0.0, 0.038, 0.127)
## Halbmesser des Augapfels samt Iris (m)
const AUGAPFEL: float = 0.0178
## Fahrt in das Auge: von .. bis (s), am Ende so weit vor der Pupille (m), genau auf ihrer Achse
const INS_AUGE: Vector2 = Vector2(10.90, 11.80)
const VOR_AUGE: float = 0.105
## Schilf weicht der Kamera und dem Blick auf die Fuchsmagierin: Strecken (x, z) von .. bis, halbe Breite
const SCHNEISE: Array = [[Vector2(3.40, 23.6), Vector2(3.18, 12.4), 0.75], [Vector2(3.18, 12.4), Vector2(2.35, 7.6), 0.75], [Vector2(3.40, 16.5), Vector2(2.35, 6.7), 0.62]]
## Hier steht das Schilf zwischen Kamera und Steg nur licht, sonst verdeckt es die Leute: Feld (x, z), ein Anteil bleibt
const LICHT: Rect2 = Rect2(0.8, 10.0, 2.6, 5.0)
const BLEIBT: float = 0.14

var _bilder: Array[int] = []
var _bild: int = 0
var _ordner: String = ""
var _buehne: SubViewport = null
var _kamera: Camera3D = null
var _linse: CameraAttributesPractical = CameraAttributesPractical.new()
var _teile: Dictionary = {}
var _warm: int = 0
var _schreiber: Array[int] = []
var _versetzt: Vector3 = Vector3.INF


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
	_schneise()
	_stellen(_bilder[0])


## Pflanzen, die in der SCHNEISE stehen, verschwinden (Groesse 0). Hohes Schilf in der ganzen Breite, Gras nur dicht an der Kamera.
func _schneise() -> void:
	for inst: MultiMeshInstance3D in _buehne.find_children("*", "MultiMeshInstance3D", false, false):
		var hoch: float = inst.multimesh.mesh.get_aabb().size.y
		for i in inst.multimesh.instance_count:
			var lage: Transform3D = inst.multimesh.get_instance_transform(i)
			var ort: Vector2 = Vector2(lage.origin.x, lage.origin.z)
			var weg: bool = hoch > 1.2 and LICHT.has_point(ort) and fposmod(i * 0.618034, 1.0) > BLEIBT
			for s in SCHNEISE:
				weg = weg or ort.distance_to(Geometry2D.get_closest_point_to_segment(ort, s[0], s[1])) < s[2] * (1.0 if hoch > 1.2 else 0.45)
			if weg:
				inst.multimesh.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ONE * 0.0001), lage.origin - Vector3(0, 3, 0)))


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


## Hoehe des Bodens; auf der Plattform der Ritualkammer deren Oberkante.
func _boden(x: float, z: float) -> float:
	const Kreis: GDScript = preload("res://tools/trailer/moor_kreis.gd")
	return lerpf(_teile["moor"].boden(x, z), Kreis.HOCH, smoothstep(Kreis.RUND + 0.62, Kreis.RUND + 0.05, Vector2(x, z).length()))


## Glatte Kurve durch die Stuetzpunkte (Hermite, Steigung aus den Nachbarn) wie in einstellung_7.gd.
static func _bahn(zeit: float, spalte: int) -> Variant:
	if zeit < 0.0 or zeit > DAUER:            # ueber die Enden hinaus geradeaus weiter, fuer _weich
		var e: Array = FAHRT.slice(0, 2) if zeit < 0.0 else FAHRT.slice(-2)
		var rand: Array = e[0] if zeit < 0.0 else e[1]
		return rand[spalte] + (e[1][spalte] - e[0][spalte]) * ((zeit - rand[0]) / (e[1][0] - e[0][0]))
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


## Die Fahrt ohne Knicke im Tempo: Mittel ueber eine gute halbe Sekunde (Glocke), haengt nur an der Zeit.
static func _weich(zeit: float, spalte: int) -> Variant:
	var summe: Variant = _bahn(zeit, spalte) * 0.0
	var alle: float = 0.0
	for k in range(-6, 7):
		var g: float = exp(-0.5 * pow(absf(k) / 2.6, 2.0))
		summe += _bahn(zeit + k * 0.055, spalte) * g
		alle += g
	return summe / alle


## Ihre linke Pupille in der Welt; gilt fuer die zuletzt gestellte Zeit.
func _pupille() -> Vector3:
	if not _teile.has("moor_fuechsin"):
		return GESICHT + Vector3(0.034, 0, 0)
	return _teile["moor_fuechsin"].auge() + _teile["moor_fuechsin"].auge_blick() * AUGAPFEL


## So weit steht ihr Gesicht in der Nahaufnahme neben GESICHT (einmal gemessen bei 10.8 s, deshalb fuer jedes Teilstueck gleich).
func _versatz() -> Vector3:
	if not _versetzt.is_finite():
		var fuchs: RefCounted = _teile["moor_fuechsin"]
		_kamera_stellen(10.8, Vector3.ZERO)
		fuchs.stellen(10.8)
		var neu: Vector3 = fuchs.ort("head", AUGEN) - GESICHT
		if _warm < 6:              # noch nicht im Baum bereit
			return neu
		_versetzt = neu
		print("Gesicht versetzt um ", neu)
	return _versetzt


func _kamera_stellen(zeit: float, versatz: Vector3) -> void:
	var wiegt: Vector3 = Vector3(sin(zeit * 0.9), sin(zeit * 1.3 + 1.0), 0.0) * 0.008 * lerpf(1.0, 0.35, smoothstep(8.5, 10.0, zeit))
	_kamera.position = _weich(zeit, 1) + wiegt + versatz
	_kamera.basis = Basis.looking_at(_weich(zeit, 2) + wiegt * 0.4 + versatz - _kamera.position, Vector3.UP)
	_kamera.rotate_object_local(Vector3.BACK, deg_to_rad(_weich(zeit, 4)))
	_kamera.fov = _weich(zeit, 3)


func _stellen(bild: int) -> void:
	var zeit: float = bild / FPS
	RenderingServer.global_shader_parameter_set("film_zeit", zeit + 20.0)
	_teile["moor"].dunkel = Zeit.dunkel(zeit)
	var fuchs: RefCounted = _teile.get("moor_fuechsin")
	var versatz: Vector3 = _versatz() * smoothstep(7.6, 9.5, zeit) if fuchs != null else Vector3.ZERO
	_kamera_stellen(zeit, versatz)
	# erst sie, dann die Kamera in ihr Auge, dann der Rest (das Spiegelbild richtet sich nach der Kamera)
	if fuchs != null:
		fuchs.stellen(zeit)
		var hinein: float = smoothstep(INS_AUGE.x, INS_AUGE.y, zeit)
		if hinein > 0.0:
			# im Bogen vor die Pupille; der Abstand schrumpft im gleichen Verhaeltnis, so waechst das Auge gleichmaessig
			var pupille: Vector3 = _pupille()
			var her: Vector3 = _kamera.position - pupille
			var weg: Vector3 = her.normalized().slerp(fuchs.auge_blick(), hinein)
			_kamera.position = pupille + weg * her.length() * pow(VOR_AUGE / her.length(), hinein)
			var blick: Vector3 = (-_kamera.basis.z).slerp(-weg, smoothstep(INS_AUGE.x, INS_AUGE.y - 0.1, zeit))
			_kamera.basis = Basis.looking_at(blick, Vector3.UP)
	# zum Schluss wird der Hintergrund weich, damit die Augen wirken
	var fern: float = _kamera.position.distance_to(_pupille())
	var tief: float = smoothstep(INS_AUGE.x + 0.25, INS_AUGE.y, zeit)      # dicht vor dem Auge ist nur noch die Iris scharf
	var nah: float = smoothstep(2.4, 4.0, zeit) * 0.35 + smoothstep(8.6, 9.8, zeit) * 0.65
	_linse.dof_blur_far_enabled = nah > 0.0
	_linse.dof_blur_far_distance = fern + lerpf(lerpf(2.6, 0.55, smoothstep(8.6, 9.8, zeit)), 0.004, tief)
	_linse.dof_blur_far_transition = lerpf(lerpf(5.0, 2.5, smoothstep(8.6, 9.8, zeit)), 0.025, tief)
	_linse.dof_blur_near_enabled = tief > 0.0
	_linse.dof_blur_near_distance = maxf(fern * lerpf(0.55, 0.93, tief), 0.01)
	_linse.dof_blur_near_transition = fern * lerpf(0.30, 0.10, tief)
	_linse.dof_blur_amount = 0.06 * nah + 0.14 * tief
	for name in _teile:
		if name != "moor_fuechsin":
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
