extends SceneTree

## Trailer, Einstellung 8 (Drehbuch: gymnastikschuh/einheiten/TRAILER_ROADMAP.md): die Fuchsmagierin im Spiegelmoor. Dieses Skript hat nur Kamera,
## Bildschleife und Hilfen; was zu sehen ist, steht in den Bausteinen (TEILE). Wasserspiegel y = 0, die Ritualkammer steht im Ursprung, der Steg
## kommt aus +z. Zeit 0 = weisser Dunst am Ende von Nr. 7.
##   --path D:/game/Populous-TheEnd --fixed-fps 48 --resolution 320x180 -s res://tools/trailer/einstellung_8.gd -- <ordner> [0,24,48 | 0-359] [bausteine]
## Bausteine haben `aufstellen(szene)` und `stellen(zeit)`; alles haengt nur an der Bildzeit (Shader: film_zeit), nichts am Vorbild.

const Zeit: GDScript = preload("res://tools/trailer/moor_zeit.gd")
const FPS: float = 24.0
const DAUER: float = Zeit.DAUER
const GROESSE: Vector2i = Vector2i(1920, 1080)
## So viel groesser wird gerechnet und dann verkleinert: Schilf, Gras und Fichten sind schmaler als ein Bildpunkt und flimmern sonst im Schwenk.
## Proben (Ordner p8_..., probe8.sh) rechnen einfach, sonst dauern sie zu lange; die Umgebungsvariable UEBER=1.5 stellt es auch dort ein
const UEBER: float = 1.5
const TEILE: Array[String] = ["moor", "moor_kreis", "moor_leute", "moor_fuechsin", "moor_pult", "moor_licht", "moor_uebergang"]

## Eine einzige Fahrt auf ihr linkes Auge zu, ohne Halt: ihre Groesse im Bild waechst nach einem Gesetz, exp(ZUG * (exp(ZUNAHME * t) - 1)), das Tempo
## nimmt also gleichmaessig zu. ANFANG = halbe Bildhoehe (m) am Auge bei Zeit 0; am Ende sind es 8 mm, dazu kommt NAEHER.
const ANFANG: float = 6.75
const ZUG: float = 0.498
const ZUNAHME: float = 0.178
## Zeit, Richtung der Kamera vom Auge aus (Grad, 0 = +z, nach +x), Hoehe der Kamera, Blickwinkel, Ort des Auges im Bild (-1 .. 1, rechts und oben +),
## Vorsprung (so viel weiter ist die Annaeherung als nach dem Gesetz oben: beim Stoss sind die Leute groesser im Bild, ihr Tempo nimmt trotzdem stetig zu).
## Ab ZUM_AUGE geht die Richtung weich auf die Achse ihres Auges ueber
const FAHRT: Array = [
	[0.0, 9.0, 0.95, 40.0, 0.36, 0.13, 0.0],
	[1.5, 11.0, 0.96, 40.0, 0.36, 0.13, 0.02],
	[3.0, 13.5, 1.06, 39.6, 0.35, 0.14, 0.075],
	[4.0, 15.6, 1.22, 38.6, 0.34, 0.16, 0.125],
	[5.0, 16.8, 1.45, 37.8, 0.33, 0.2, 0.15],
	[6.0, 17.0, 1.7, 37.0, 0.32, 0.25, 0.145],
	[7.0, 14.2, 1.92, 36.2, 0.31, 0.3, 0.12],
	[8.0, 10.2, 2.07, 35.2, 0.29, 0.33, 0.085],
	[9.0, 6.4, 2.16, 34.0, 0.26, 0.33, 0.05],
	[10.0, 3.4, 2.2, 32.8, 0.22, 0.29, 0.02],
	[11.0, 1.2, 2.21, 31.4, 0.18, 0.2, 0.0],
	[12.0, 0.0, 2.21, 29.8, 0.13, 0.1, 0.0],
	[13.0, 0.0, 2.21, 27.8, 0.07, 0.03, 0.0],
	[14.0, 0.0, 2.21, 24.4, -0.08, -0.04, 0.0],
	[15.0, 0.0, 2.21, 19.4, -0.24, -0.12, 0.0],
]
## Ab NAEHER.x (s, nach Bild 250) wird der Blickwinkel zusaetzlich enger: das Tempo geht bis NAEHER.y weich auf NAEHER.z (Logarithmus der Groesse je
## Sekunde, 1.38 = 5.9 % je Bild) und bleibt dann bis zum letzten Bild gleich. So laufen Lider und Fell aus dem Bild, bevor das Blau der Iris alles
## fuellt. Der Ort der Kamera und damit die Perspektive bleiben
const NAEHER: Vector3 = Vector3(10.42, 13.3, 1.38)
## Der Schwenk: um so viel Grad schaut sie anfangs weiter nach rechts ueber das Moor; von .. bis (s), weiter gefasst als Zeit.SCHWENK, damit er weich
## ausschwingt
const SCHWENK: float = 64.0
const SCHWENK_ZEIT: Vector2 = Vector2(0.4, 5.6)
## Spalten fuer _bahn()
const ORT: int = 1
const BLICK: int = 2
const WEITE: int = 3
const ABSTAND: int = 4
const ZUM_AUGE: Vector2 = Vector2(12.0, 14.7)
## Ihre linke Pupille in der Nahaufnahme (ungefaehr, fuer die Planung); genau misst sie _endlage()
const GESICHT: Vector3 = Vector3(2.39, 2.18, 6.84)
## Halbmesser des Augapfels samt Iris (m)
const AUGAPFEL: float = 0.0178

var _ueber: float = UEBER
var _bilder: Array[int] = []
var _bild: int = 0
var _ordner: String = ""
var _buehne: SubViewport = null
var _kamera: Camera3D = null
var _linse: CameraAttributesPractical = CameraAttributesPractical.new()
var _teile: Dictionary = {}
var _warm: int = 0
var _schreiber: Array[int] = []
var _auge_fest: Vector3 = Vector3.INF      # Pupille und Blickrichtung in der Nahaufnahme, siehe _endlage()
var _achse_fest: Vector3 = Vector3.BACK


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
	_ueber = float(OS.get_environment("UEBER")) if OS.has_environment("UEBER") else (1.0 if _ordner.contains("/p8_") else UEBER)
	_buehne.size = Vector2i(GROESSE * _ueber)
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


## Hoehe des Bodens; auf der Plattform der Ritualkammer deren Oberkante.
func _boden(x: float, z: float) -> float:
	const Kreis: GDScript = preload("res://tools/trailer/moor_kreis.gd")
	return lerpf(_teile["moor"].boden(x, z), Kreis.HOCH, smoothstep(Kreis.RUND + 0.62, Kreis.RUND + 0.05, Vector2(x, z).length()))


## Die geplante Fahrt (Ort, Blickpunkt, Blickwinkel, Abstand vom Auge) fuer ein Auge bei GESICHT; haengt nur an der Zeit.
static func _bahn(zeit: float, spalte: int) -> Variant:
	if spalte == WEITE:
		return rad_to_deg(2.0 * atan(tan(deg_to_rad(_spalte(zeit, 3)) * 0.5) * exp(-_naeher(zeit))))
	if spalte == ABSTAND:
		return ANFANG * exp(-ZUG * (exp(ZUNAHME * zeit) - 1.0) - _spalte(zeit, 6)) / tan(deg_to_rad(_spalte(zeit, 3)) * 0.5)
	var ort: Vector3 = GESICHT + _richtung(zeit) * _bahn(zeit, ABSTAND)
	return ort if spalte == ORT else ort + _blick(zeit, ort, GESICHT) * maxf(ort.distance_to(GESICHT), 8.0 - 2.0 * zeit)


## So viel groesser (Logarithmus) ist ihr Auge im Bild als nach dem Gesetz der Fahrt, siehe NAEHER: Summe des fehlenden Tempos.
static func _naeher(zeit: float) -> float:
	const TEILE_S: int = 96
	var schritt: float = maxf(zeit - NAEHER.x, 0.0) / TEILE_S
	var summe: float = 0.0
	for i in TEILE_S:
		var t: float = NAEHER.x + (i + 0.5) * schritt
		summe += (NAEHER.z - ZUG * ZUNAHME * exp(ZUNAHME * t)) * smoothstep(NAEHER.x, NAEHER.y, t)
	return summe * schritt


## Vom Auge zur Kamera, Laenge 1
static func _richtung(zeit: float) -> Vector3:
	var w: float = deg_to_rad(_spalte(zeit, 1))
	var hoch: float = (_spalte(zeit, 2) - GESICHT.y) / _bahn(zeit, ABSTAND)
	return Vector3(sin(w) * sqrt(1.0 - hoch * hoch), hoch, cos(w) * sqrt(1.0 - hoch * hoch))


## Blickrichtung, bei der `ziel` an der Stelle im Bild steht, die FAHRT vorgibt, dazu der Schwenk.
static func _blick(zeit: float, ort: Vector3, ziel: Vector3) -> Vector3:
	var hin: Vector3 = ziel - ort
	var halb: float = tan(deg_to_rad(_bahn(zeit, WEITE)) * 0.5)
	var seite: float = atan2(hin.x, -hin.z) - atan(_spalte(zeit, 4) * halb * GROESSE.x / GROESSE.y)
	seite += deg_to_rad(SCHWENK) * (1.0 - smoothstep(SCHWENK_ZEIT.x, SCHWENK_ZEIT.y, zeit))
	var hoch: float = atan2(hin.y, Vector2(hin.x, hin.z).length()) - atan(_spalte(zeit, 5) * halb)
	return Vector3(sin(seite) * cos(hoch), sin(hoch), -cos(seite) * cos(hoch))


## Eine Spalte aus FAHRT ohne Knicke: Hermite durch die Stuetzpunkte, darueber ein Mittel ueber eine gute Sekunde (Glocke).
static func _spalte(zeit: float, spalte: int) -> float:
	var summe: float = 0.0
	var alle: float = 0.0
	for k in range(-6, 7):
		var g: float = exp(-0.5 * pow(k / 2.6, 2.0))
		summe += _reihe(zeit + k * 0.09, spalte) * g
		alle += g
	return summe / alle


static func _reihe(zeit: float, spalte: int) -> float:
	var n: int = FAHRT.size()
	if zeit < 0.0 or zeit > DAUER:            # ueber die Enden hinaus geradeaus weiter
		var i0: int = 0 if zeit < 0.0 else n - 2
		var rand: int = 0 if zeit < 0.0 else n - 1
		return FAHRT[rand][spalte] + (FAHRT[i0 + 1][spalte] - FAHRT[i0][spalte]) * (zeit - FAHRT[rand][0]) / (FAHRT[i0 + 1][0] - FAHRT[i0][0])
	var i: int = 0
	while i < n - 2 and zeit > FAHRT[i + 1][0]:
		i += 1
	return cubic_interpolate_in_time(FAHRT[i][spalte], FAHRT[i + 1][spalte], FAHRT[maxi(i - 1, 0)][spalte], FAHRT[mini(i + 2, n - 1)][spalte],
		(zeit - FAHRT[i][0]) / (FAHRT[i + 1][0] - FAHRT[i][0]), FAHRT[i + 1][0] - FAHRT[i][0],
		FAHRT[maxi(i - 1, 0)][0] - FAHRT[i][0], FAHRT[mini(i + 2, n - 1)][0] - FAHRT[i][0])


## Ihre linke Pupille in der Welt; gilt fuer die zuletzt gestellte Zeit.
func _pupille() -> Vector3:
	if not _teile.has("moor_fuechsin"):
		return GESICHT
	return _teile["moor_fuechsin"].auge() + _teile["moor_fuechsin"].auge_blick() * AUGAPFEL


## Wo ihre linke Pupille in der Nahaufnahme steht und wohin sie blickt; einmal gemessen, damit die Fahrt nicht an jeder Regung des Kopfs haengt.
func _endlage() -> void:
	if _auge_fest.is_finite() or not _teile.has("moor_fuechsin"):
		return
	_kamera.position = _bahn(13.5, ORT)
	_teile["moor_fuechsin"].stellen(13.5)
	_achse_fest = _teile["moor_fuechsin"].auge_blick()
	if _warm < 6:                  # noch nicht im Baum bereit
		return
	_auge_fest = _pupille()
	print("Pupille ", _auge_fest, "  Achse ", _achse_fest)


## Beim Lidschlag steht die Kamera vor ihrem Gesicht; danach biegt die Fahrt weich auf die Achse ihres linken Auges ein, die zwanzig Grad neben der
## des Gesichts liegt: die Schnauze bleibt seitlich.
func _kamera_stellen(zeit: float) -> void:
	_endlage()
	var auge: Vector3 = _auge_fest if _auge_fest.is_finite() else GESICHT
	var fern: float = _bahn(zeit, ABSTAND)
	var her: Vector3 = _richtung(zeit)
	if _teile.has("moor_fuechsin"):
		_kamera.position = _bahn(zeit, ORT)
		_teile["moor_fuechsin"].stellen(zeit)
		her = her.slerp(_achse_fest, smoothstep(ZUM_AUGE.x, ZUM_AUGE.y, zeit))
		auge = auge.lerp(_pupille(), smoothstep(11.6, 13.2, zeit))
	var wiegt: Vector3 = Vector3(sin(zeit * 0.9), sin(zeit * 1.3 + 1.0), 0.0) * 0.008 * smoothstep(0.6, 6.0, fern)
	_kamera.position = auge + her * fern + wiegt
	_kamera.basis = Basis.looking_at(_blick(zeit, _kamera.position, auge), Vector3.UP)
	_kamera.fov = _bahn(zeit, WEITE)


func _stellen(bild: int) -> void:
	var zeit: float = bild / FPS
	RenderingServer.global_shader_parameter_set("film_zeit", zeit + 20.0)
	_teile["moor"].dunkel = Zeit.dunkel(zeit)
	# erst die Kamera samt der Fuechsin, dann der Rest (das Spiegelbild richtet sich nach der Kamera)
	_kamera_stellen(zeit)
	# der Hintergrund wird allmaehlich weich, ab Bild 300 auch das Fell hinter der Augenebene (Schlaefe, Wange, Ohren); dicht vor dem Auge ist nur
	# noch die Iris scharf
	var fern: float = _kamera.position.distance_to(_pupille())
	var tief: float = smoothstep(12.6, 14.4, zeit)
	var pelz: float = smoothstep(12.35, 13.35, zeit)
	var nah: float = smoothstep(6.0, 8.0, zeit) * 0.30 + smoothstep(10.4, 12.2, zeit) * 0.70
	_linse.dof_blur_far_enabled = nah > 0.0
	_linse.dof_blur_far_distance = fern + lerpf(lerpf(2.6, 0.55, smoothstep(10.4, 12.2, zeit)) * pow(0.03, pelz), 0.004, tief)
	_linse.dof_blur_far_transition = lerpf(lerpf(5.0, 2.5, smoothstep(10.4, 12.2, zeit)) * pow(0.03, pelz), 0.025, tief)
	var vorn: float = maxf(tief, 0.7 * pelz)          # der Nasenruecken davor
	_linse.dof_blur_near_enabled = vorn > 0.0
	_linse.dof_blur_near_distance = maxf(fern * lerpf(0.55, 0.93, vorn), 0.01)
	_linse.dof_blur_near_transition = fern * lerpf(0.30, 0.10, vorn)
	_linse.dof_blur_amount = 0.06 * nah + 0.14 * vorn
	for name in _teile:
		if name != "moor_fuechsin":
			_teile[name].stellen(zeit)


static func _packen(foto: Image, ziel: String) -> void:
	if foto.get_width() != GROESSE.x:
		foto.resize(GROESSE.x, GROESSE.y, Image.INTERPOLATE_LANCZOS)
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
