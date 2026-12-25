extends RefCounted

## Trailer Nr. 7, Baustein strand: Gelaende, Meer, Himmel, Licht, Palmen und Hintergrund am Strand von Perlgrund.
## Karten und Muster: strand_bauen.py, Wolken und Nachbarwelten: strand_malen.gd. Fuer die anderen Bausteine:
##   wasserstand(x, z, zeit)   Wasserspiegel samt Wellen (dieselbe Formel wie strand_welle.gdshaderinc)
##   dunkel, wind              0..1, Gewitter ueber der Bucht und Sturm in den Palmen; wirken sofort beim Setzen

const GrosseWelt: GDScript = preload("res://tools/trailer/grosse_welt.gd")
const Palmen: GDScript = preload("res://tools/trailer/strand_palmen.gd")
const Pflanzen: GDScript = preload("res://tools/trailer/pflanzen.gd")
const Zeit: GDScript = preload("res://tools/trailer/strand_zeit.gd")
const KARTEN: String = "D:/game/gymnastikschuh/einheiten/out/trailer/karten"
const TEXTUR: String = "D:/game/Populous-TheEnd/assets/textures/terrain/"
const N: int = 2048
const TAKT: float = 4.2
## Die Scheibe am Himmel und das Hauptlicht stehen absichtlich nicht am selben Ort: so liegt Licht auf ihrem Gesicht.
const SCHEIBE: Vector3 = Vector3(-0.62, 0.26, -0.74)
const LICHT: Vector3 = Vector3(-0.66, 0.74, 0.34)
const LICHT_KRAFT: float = 1.75
const FUELL_KRAFT: float = 0.30
const UMGEBUNG: float = 0.42
const STAMM: Color = Color(0.16, 0.56, 0.20)
## Palmenformen: Hoehe, Versatz der Krone (nach +x, die Drehung richtet ihn aus)
const FORMEN: Array = [[7.6, 1.1], [8.8, 2.6], [8.2, 4.6], [6.4, 0.5], [8.0, 8.0]]
## Nahe Palmen: x, z, wohin sie sich lehnen (Grad, 180 = zum Meer, 90 = nach -z), Form, Groesse
const NAHE: Array = [
	[4.6, -17.0, 172.0, 2, 1.0], [6.4, -20.5, 200.0, 1, 1.05], [10.6, -13.0, 150.0, 0, 1.0], [9.6, -9.8, 195.0, 1, 0.95], [13.4, 2.8, 185.0, 1, 1.0],
	[12.4, -9.8, 60.0, 3, 1.1], [11.8, 1.6, 170.0, 0, 1.05], [14.5, -1.0, 210.0, 1, 1.0], [7.4, -26.0, 165.0, 2, 1.0], [15.0, -17.0, 120.0, 3, 1.15],
	[9.5, 5.4, 175.0, 2, 1.0], [13.5, 5.0, 20.0, 0, 1.1], [5.2, -33.0, 190.0, 1, 1.0], [10.6, -37.0, 160.0, 0, 1.1],
	# steht neben dem Bild und wirft den Schatten seiner Krone auf die Lichtung
	[8.2, 8.2, 134.0, 4, 1.0],
]
## Gebaeude im Hain: Modell, Ort, Drehung (0 = Eingang nach +z). Die Plaetze ebnet strand_bauen.py ein (TEMPEL).
const HAEUSER: Array = [["temple", Vector2(15.5, -31.0), -27.0], ["firewarrior_camp", Vector2(36.0, -15.5), -62.0]]
const HAUS_GROESSE: float = 1.65
## Freie Sicht von hier (Kamera bei 5 bis 10 s) auf die Gebaeude
const AUGE: Vector2 = Vector2(-2.3, 5.1)
const DUNST: Color = Color(0.34, 0.60, 0.88)
## Die Moewen fliehen vor dem Sturm und kommen danach zurueck (s)
const FLUCHT: float = 12.5
const HEIM: float = 18.5

var dunkel: float = 0.0:
	set(wert):
		dunkel = clampf(wert, 0.0, 1.0)
		_abdunkeln()
var wind: float = 0.0:
	set(wert):
		wind = clampf(wert, 0.0, 1.0)
		for mat in _wehend:
			mat.set_shader_parameter("sturm", wind)

var _szene: SceneTree = null
var _env: Environment = null
var _sonne: DirectionalLight3D = null
var _fuell: DirectionalLight3D = null
var _dunkelnde: Array[ShaderMaterial] = []
## Himmel, Umgebung, Meer und Strahlen: sie kennen den Ort der Wasserhose
var _wetter: Array[ShaderMaterial] = []
var _strahl: MeshInstance3D = null
var _wehend: Array[ShaderMaterial] = []
## Moewen: Knoten, Mitte, Halbmesser, Anfang, Tempo (rad/s)
var _voegel: Array = []
var _nah: PackedFloat32Array
var _fern: PackedFloat32Array


func aufstellen(szene: SceneTree) -> void:
	_szene = szene
	_nah = FileAccess.get_file_as_bytes(KARTEN + "/strand_buehne.bin").to_float32_array()
	_fern = FileAccess.get_file_as_bytes(KARTEN + "/strand_fern.bin").to_float32_array()
	_himmel_und_licht()
	_sand_und_meer()
	_palmen()
	_bewuchs()
	_strandgut()
	_gebaeude()
	_moewen()
	dunkel = dunkel
	wind = wind


func stellen(zeit: float) -> void:
	_sturm(zeit)
	for i in _voegel.size():
		var v: Array = _voegel[i]
		v[0].visible = zeit < FLUCHT + 1.9 or zeit > HEIM
		var w: float = v[3] + zeit * v[4]
		var ort: Vector3 = v[1] + Vector3(cos(w), 0.12 * sin(w * 2.3 + i), sin(w)) * v[2]
		var hin: Vector3 = Vector3(-sin(w), 0.0, cos(w)) * signf(v[4])
		var neigt: Vector3 = Vector3(cos(w), 0, sin(w)) * -0.45 + Vector3.UP
		var hastig: float = 0.0
		var s: float = maxf(zeit - FLUCHT - 0.09 * i, 0.0) if zeit < HEIM else maxf(HEIM + 1.6 + 0.12 * i - zeit, 0.0)
		if zeit > FLUCHT and s > 0.0:
			# weg von der Wasserhose, landeinwaerts nach rechts aus dem Bild; zurueck auf demselben Weg
			var fort: Vector3 = Vector3(0.90, 0.24 + 0.06 * (i % 3), 0.05 - 0.16 * (i % 4)).normalized()
			hastig = smoothstep(0.0, 0.5, s)
			ort += fort * (9.0 * s * s if s < 1.0 else 18.0 * s - 9.0)
			hin = hin.lerp(fort if zeit < HEIM else -fort, hastig * 0.9)
		v[0].transform = Transform3D(Basis.looking_at(hin, neigt), ort)
		# Abwechselnd ein paar Schlaege und Gleiten, auf der Flucht ohne Pause
		var schlag: float = sin(zeit * 11.0 + i * 1.7) * 0.55 * lerpf(smoothstep(-0.2, 0.5, sin(zeit * 1.1 + i * 2.1)), 1.0, hastig) + 0.12
		v[0].get_child(0).rotation.z = schlag
		v[0].get_child(1).rotation.z = -schlag


## Alles, was am Wetter ausser `dunkel` und `wind` noch von der Bildzeit abhaengt: wohin die Wolken stroemen, Aufreissen, Blitze, Strahlen.
func _sturm(zeit: float) -> void:
	var hose: Vector2 = Zeit.hose_ort(zeit)
	var kamera: Vector3 = _szene._kamera.position
	# Mitte der Wolkenscheibe ueber der Hose (Masse aus wasserhose.gd), darauf laeuft der Himmel zu
	var mass: Dictionary = _hose().get_script().get_script_constant_map() if _hose() != null else {}
	var neigt: Vector2 = mass.get("NEIGT", Vector2(4.5, -6.0))
	var kopf: Vector3 = (Vector3(hose.x + neigt.x, mass.get("HOCH", 24.0), hose.y + neigt.y) - kamera).normalized()
	var auf: float = clampf((1.0 - Zeit.dunkel(zeit) / 0.92) / 0.72, 0.0, 1.0) if zeit > Zeit.FAUST else 0.0
	var zuck: float = _blitz(zeit)
	for mat in _wetter:
		mat.set_shader_parameter("strom", Vector2(kopf.x, kopf.z) / (kopf.y + 0.26))
		mat.set_shader_parameter("auf", auf)
		mat.set_shader_parameter("zuck", zuck)
		mat.set_shader_parameter("hose", hose)
	var kraft: float = smoothstep(17.5, 18.4, zeit) * (1.0 - 0.45 * smoothstep(18.8, 19.8, zeit))
	_strahl.visible = kraft > 0.0
	if _strahl.visible:
		var blick: Basis = _szene._kamera.basis
		var hoch: float = 2.0 * 55.0 * tan(deg_to_rad(_szene._kamera.fov) * 0.5) * 1.05
		_strahl.transform = Transform3D(blick.scaled_local(Vector3(hoch * 16.0 / 9.0, hoch, 1.0)), kamera - blick.z * 55.0)
		_strahl.material_override.set_shader_parameter("kraft", kraft)


func _hose() -> RefCounted:
	var sturm: RefCounted = _szene._teile.get("strand_sturm")
	return sturm.get("_hose") if sturm != null else null


## Helligkeit des Blitzes; die Zeiten stehen in wasserhose.gd.
func _blitz(zeit: float) -> float:
	var hose: RefCounted = _hose()
	return hose.blitz(zeit).x if hose != null and hose.has_method("blitz") else 0.0


## Wasserspiegel samt Wellen. Dieselbe Formel wie in strand_welle.gdshaderinc, nur zusammen aendern!
static func wasserstand(x: float, z: float, zeit: float) -> float:
	var s: float = maxf(0.10 * sin(z / 5.1 + 0.8) + 0.12 * sin(z / 11.0) - 0.8 - x, 0.0)
	var u: float = zeit / TAKT + 0.217 + s / (6.3 * (1.0 + 0.012 * s)) + 0.10 * sin(z * 0.21 + 0.7) + 0.05 * sin(z * 0.53 + 2.1)
	var n: float = floorf(u)
	var p: float = u - n
	var a: float = p / 0.3 if p < 0.3 else (1.0 - p) / 0.7
	var f: float = a * a * (3.0 - 2.0 * a)
	f = lerpf(f, f * f, smoothstep(1.0, 4.0, s))
	var hoch: float = 0.088 * (1.0 + 0.55 * smoothstep(3.0, 7.0, s) * (1.0 - smoothstep(12.0, 30.0, s))) * (1.0 - 0.75 * smoothstep(25.0, 110.0, s))
	var klein: float = 0.010 * sin(x * 1.9 + z * 1.1 + zeit * 2.3) + 0.008 * sin(x * 1.2 - z * 2.3 + zeit * 2.7 + 1.0) \
		+ 0.022 * sin(x * 0.42 + z * 0.17 + zeit * 1.35 + 2.0) * smoothstep(4.0, 20.0, s)
	var see: float = seegang(zeit)
	if see > 0.0:
		klein += see * smoothstep(2.5, 11.0, s) * lerpf(0.42, 1.0, smoothstep(9.0, 28.0, s)) * (1.0 - smoothstep(60.0, 220.0, s)) * _sturmsee(x, z, zeit)
	return hoch * (f * (0.80 + 0.20 * sin(n * 2.4 + 1.2 + z * 0.05)) - 0.26) + klein * smoothstep(0.3, 5.0, s)


## Seegang im Sturm wie in strand_welle.gdshaderinc: ab 10,6 s, nur draussen
static func seegang(t: float) -> float:
	return smoothstep(10.6, 14.6, t) * (1.0 - 0.72 * smoothstep(17.4, 19.8, t))


static func _sturmsee(x: float, z: float, t: float) -> float:
	var a: float = 0.5 + 0.5 * sin(0.62 * x + 0.28 * z - 2.58 * t + 0.9 * sin(0.13 * z - 0.05 * x))
	var b: float = 0.5 + 0.5 * sin(0.93 * x - 0.47 * z - 3.20 * t + 1.1 * sin(0.17 * z + 0.11 * x + 1.0))
	var c: float = 0.5 + 0.5 * sin(1.45 * x + 0.98 * z - 4.14 * t + 2.0)
	var ga: float = 0.62 + 0.38 * sin(0.21 * z - 0.12 * x + 0.35 * t)
	var gb: float = 0.62 + 0.38 * sin(0.27 * z + 0.15 * x - 0.41 * t + 2.0)
	return 0.27 * ga * a * a * a + 0.17 * gb * b * b * b + 0.07 * c * c - 0.13


## Hoehe des Sands auch ausserhalb der Buehne.
func boden(x: float, z: float) -> float:
	return _hol(_nah, 160.0, x, z) if maxf(absf(x), absf(z)) < 72.0 else _hol(_fern, 2560.0, x, z)


static func _hol(karte: PackedFloat32Array, breit: float, x: float, z: float) -> float:
	var u: float = clampf((x / breit + 0.5) * N - 0.5, 0.0, N - 1.01)
	var v: float = clampf((z / breit + 0.5) * N - 0.5, 0.0, N - 1.01)
	var i: int = int(u)
	var j: int = int(v)
	return lerpf(lerpf(karte[j * N + i], karte[j * N + i + 1], u - i), lerpf(karte[(j + 1) * N + i], karte[(j + 1) * N + i + 1], u - i), v - j)


func _bild(name: String) -> ImageTexture:
	return GrosseWelt.bild("%s/strand_%s.png" % [KARTEN, name])


func _lampe(farbe: Color, kraft: float, von: Vector3, schatten: bool) -> DirectionalLight3D:
	var licht: DirectionalLight3D = DirectionalLight3D.new()
	licht.light_color = farbe
	licht.light_energy = kraft
	licht.sky_mode = DirectionalLight3D.SKY_MODE_LIGHT_ONLY
	licht.shadow_enabled = schatten
	licht.basis = Basis.looking_at(-von.normalized(), Vector3.UP)
	_szene._buehne.add_child(licht)
	return licht


func _himmel_und_licht() -> void:
	var werte: Dictionary = {"wolken": _bild("wolken"), "sonne": SCHEIBE.normalized()}
	_env = Environment.new()
	_env.background_mode = Environment.BG_COLOR
	_env.background_color = DUNST
	_env.sky = Sky.new()
	_env.sky.sky_material = _szene._stoff("himmel_strand_umgebung", werte)
	_env.sky.radiance_size = Sky.RADIANCE_SIZE_128
	_env.sky.process_mode = Sky.PROCESS_MODE_QUALITY
	_env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	_env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	_env.ambient_light_color = Color(0.70, 0.82, 0.98)
	_env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	_env.tonemap_white = 2.4
	_env.tonemap_exposure = 0.94
	_env.fog_enabled = true
	_env.fog_density = 0.00025
	_env.fog_sky_affect = 0.0
	_env.ssao_enabled = true
	_env.ssao_radius = 0.9
	_env.ssao_intensity = 1.8
	_env.adjustment_enabled = true
	_env.adjustment_contrast = 1.20
	_env.adjustment_saturation = 1.14
	_env.glow_enabled = true
	_env.glow_intensity = 0.38
	_env.glow_bloom = 0.03
	_env.glow_hdr_threshold = 1.05
	var welt: WorldEnvironment = WorldEnvironment.new()
	welt.environment = _env
	_szene._buehne.add_child(welt)
	_sonne = _lampe(Color(1.0, 0.985, 0.955), LICHT_KRAFT, LICHT, true)
	_sonne.light_angular_distance = 0.6
	_sonne.shadow_blur = 1.1
	_sonne.shadow_normal_bias = 1.0
	_sonne.shadow_bias = 0.03
	_sonne.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
	_sonne.directional_shadow_max_distance = 170.0
	_sonne.directional_shadow_split_1 = 0.035
	_sonne.directional_shadow_split_2 = 0.12
	_sonne.directional_shadow_split_3 = 0.36
	_sonne.directional_shadow_blend_splits = true
	# Widerschein von Sand und Himmel auf der Seite der Kamera
	_fuell = _lampe(Color(1.0, 0.93, 0.82), FUELL_KRAFT, Vector3(0.45, 0.12, 0.88), false)
	_fuell.light_specular = 0.2
	var kugel: SphereMesh = SphereMesh.new()
	kugel.radius = 6000.0
	kugel.height = 12000.0
	kugel.radial_segments = 128
	kugel.rings = 64
	var himmel: ShaderMaterial = _szene._stoff("himmel_strand", werte.merged({"welt_a": _bild("welt_a"), "welt_b": _bild("welt_b")}))
	himmel.render_priority = -20
	_szene._setzen(kugel, himmel, Vector3.ZERO).sorting_offset = -6000.0
	_dunkelnde.append_array([himmel, _env.sky.sky_material])
	_strahl = _szene._setzen(QuadMesh.new(), _szene._stoff("strand_strahl", {"sonne": SCHEIBE.normalized()}), Vector3.ZERO)
	_strahl.material_override.render_priority = 5
	_wetter.append_array([himmel, _env.sky.sky_material, _strahl.material_override])


func _abdunkeln() -> void:
	for mat in _dunkelnde:
		mat.set_shader_parameter("dunkel", dunkel)
	if _env == null:
		return
	_sonne.light_energy = LICHT_KRAFT * (1.0 - 0.72 * dunkel)
	_sonne.light_color = Color(1.0, 0.985, 0.955).lerp(Color(0.66, 0.85, 1.0), dunkel)
	_fuell.light_energy = FUELL_KRAFT * (1.0 + 0.35 * dunkel)
	_fuell.light_color = Color(1.0, 0.93, 0.82).lerp(Color(0.72, 0.90, 1.0), dunkel)
	_env.ambient_light_energy = UMGEBUNG * (1.0 - 0.50 * dunkel)
	_env.fog_light_color = DUNST.lerp(Color(0.20, 0.30, 0.38), dunkel)


func _karte(daten: PackedFloat32Array, breit: int, hoch: int, form: Image.Format) -> ImageTexture:
	return ImageTexture.create_from_image(Image.create_from_data(breit, hoch, false, form, daten.to_byte_array()))


func _sand_und_meer() -> void:
	var platte: PlaneMesh = PlaneMesh.new()
	platte.size = Vector2(2, 2)
	platte.subdivide_width = 900
	platte.subdivide_depth = 900
	platte.custom_aabb = AABB(Vector3(-4600, -40, -4600), Vector3(9200, 500, 9200))
	var karten: Dictionary = {"nah": _karte(_nah, N, N, Image.FORMAT_RF), "fern": _karte(_fern, N, N, Image.FORMAT_RF), "schaum": _bild("schaum")}
	var spur: PackedFloat32Array = FileAccess.get_file_as_bytes(KARTEN + "/strand_spur.bin").to_float32_array()
	var sand: ShaderMaterial = _szene._stoff("strand_boden", karten.merged({"korn": _bild("korn"), "kaustik": _bild("kaustik"),
		"spur": _karte(spur, 640, 960, Image.FORMAT_RGF), "gras": GrosseWelt.bild(TEXTUR + "grass.png"), "fels": GrosseWelt.bild(TEXTUR + "rock.png")}))
	_szene._setzen(platte, sand, Vector3.ZERO)
	var meer: ShaderMaterial = _szene._stoff("meer", karten.merged({"wellen": _bild("wellen"), "wolken": _bild("wolken"), "sonne": SCHEIBE.normalized()}))
	# Zuerst von allem Durchsichtigen, sonst verschwaende Schaum oder Rauch der anderen dahinter.
	meer.render_priority = -10
	_szene._setzen(platte, meer, Vector3.ZERO)
	_dunkelnde.append_array([sand, meer])
	_wetter.append(meer)


func _viele(mesh: Mesh, mat: Material, lagen: Array, schatten: bool) -> void:
	if lagen.is_empty():
		return
	var viele: MultiMesh = MultiMesh.new()
	viele.transform_format = MultiMesh.TRANSFORM_3D
	viele.mesh = mesh
	viele.instance_count = lagen.size()
	for i in lagen.size():
		viele.set_instance_transform(i, lagen[i])
	var inst: MultiMeshInstance3D = MultiMeshInstance3D.new()
	inst.multimesh = viele
	inst.material_override = mat
	inst.extra_cull_margin = 4.0
	if not schatten:
		inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_szene._buehne.add_child(inst)


## Haelt die Lichtung der Predigt, die Gebaeude und den Blick darauf frei.
func _frei(p: Vector2, rand: float) -> bool:
	if p.x < 9.0 + rand and p.y > -6.0 - rand and p.y < 3.0 + rand:
		return false
	var zu: Vector2 = p - AUGE
	# hinter ihrem Kopf bleibt der Himmel frei (7 bis 10 s)
	if absf(rad_to_deg(atan2(zu.x, -zu.y)) - 50.0) < 4.0 and zu.length() < 46.0:
		return false
	for h in HAEUSER:
		var hin: Vector2 = h[1] - AUGE
		if p.distance_to(h[1]) < 7.5 or (absf(hin.angle_to(zu)) < 0.085 and zu.length() < hin.length()):
			return false
	return true


func _palmen() -> void:
	var p: RefCounted = Palmen.new()
	var mat: ShaderMaterial = _szene._stoff("palme")
	_wehend.append(mat)
	_wetter.append(mat)
	var arten: Array = []
	for i in FORMEN.size():
		arten.append([p.palme(60 + i, FORMEN[i][0], Vector2(FORMEN[i][1], 0), 0), p.palme(60 + i, FORMEN[i][0], Vector2(FORMEN[i][1], 0), 1), p.palme(60 + i, FORMEN[i][0], Vector2(FORMEN[i][1], 0), 2)])
	var lagen: Array = []
	for i in arten.size() * 3:
		lagen.append([])
	for n in NAHE:
		lagen[n[3] * 3 + 2].append(Transform3D(Basis(Vector3.UP, deg_to_rad(n[2])).scaled(Vector3.ONE * n[4]), Vector3(n[0], boden(n[0], n[1]), n[1])))
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 5
	# Hain auf der Buehne, dahinter das weite Land und die Landzunge
	for wahl in [[230, Rect2(11, -78, 62, 100), 1.0], [1500, Rect2(-190, -420, 520, 470), 0.0]]:
		var da: Array[Vector2] = []
		for versuch in wahl[0] * 14:
			if da.size() >= wahl[0]:
				break
			var ort: Vector2 = Vector2(rng.randf_range(wahl[1].position.x, wahl[1].end.x), rng.randf_range(wahl[1].position.y, wahl[1].end.y))
			var wuerfel: float = rng.randf()
			if wahl[2] == 0.0 and Rect2(11, -78, 62, 100).has_point(ort):
				continue
			var y: float = boden(ort.x, ort.y)
			# dicht am Strand, nach oben hin duenner
			if y < 1.1 or y > 34.0 or wuerfel > lerpf(1.0, 0.30, smoothstep(5.0, 28.0, y)) or not _frei(ort, 2.0):
				continue
			if absf(boden(ort.x + 1.5, ort.y) - y) + absf(boden(ort.x, ort.y + 1.5) - y) > 1.7 or da.any(func(q: Vector2) -> bool: return q.distance_to(ort) < (2.6 if wahl[2] > 0.0 else 3.4)):
				continue
			da.append(ort)
			var form: int = rng.randi() % 4
			var nah: bool = ort.distance_to(AUGE) < 48.0
			lagen[form * 3 + (1 if nah else 0)].append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * rng.randf_range(0.8, 1.25)), Vector3(ort.x, y - 0.1, ort.y)))
	for i in lagen.size():
		_viele(arten[i / 3][i % 3], mat, lagen[i], true)


func _laubstoff(name: String, werte: Dictionary) -> ShaderMaterial:
	return _szene._stoff("laubwerk", werte.merged({"bild": GrosseWelt.bild("%s/%s.png" % [KARTEN, name])}))


func _bewuchs() -> void:
	var p: RefCounted = Pflanzen.new()
	var laub: ShaderMaterial = _laubstoff("laub", {"ton_a": Vector3(0.80, 1.15, 0.45), "ton_b": Vector3(1.35, 1.40, 0.60), "wind": 0.10})
	var halm: ShaderMaterial = _laubstoff("gras", {"ton_a": Vector3(1.25, 1.25, 0.70), "ton_b": Vector3(1.75, 1.55, 0.95), "wind": 0.10, "schwelle": 0.35})
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 9
	var busch: Array = [[], []]
	var gras: Array = [[], []]
	for i in 5200:
		var ort: Vector2 = Vector2(7.0 + 70.0 * pow(rng.randf(), 1.3), rng.randf_range(-85, 24))
		var y: float = boden(ort.x, ort.y)
		var g: float = rng.randf()
		var art: float = rng.randf()
		if y < 0.95 or not _frei(ort, 0.4 if art > 0.12 else 1.8) or rng.randf() > smoothstep(0.8, 1.9, y):
			continue
		var dreh: Basis = Basis(Vector3.UP, rng.randf() * TAU)
		if art < 0.12 and ort.x > 12.0:
			busch[i & 1].append(Transform3D(dreh.scaled(Vector3.ONE * lerpf(0.9, 2.3, g * g)), Vector3(ort.x, y - 0.15, ort.y)))
		else:
			gras[i & 1].append(Transform3D(dreh.scaled(Vector3.ONE * lerpf(0.22, 0.60, g)), Vector3(ort.x, y - 0.03, ort.y)))
	for i in 700:
		var ort: Vector2 = Vector2(rng.randf_range(-180, 240), rng.randf_range(-330, -78))
		var y: float = boden(ort.x, ort.y)
		if y > 1.3 and y < 40.0:
			busch[i & 1].append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(1.3, 1.0, 1.3) * rng.randf_range(2.0, 5.0)), Vector3(ort.x, y - 0.4, ort.y)))
	for v in 2:
		_viele(p.busch(330 + v, laub), laub, busch[v], true)
		_viele(p.gras(430 + v, halm), halm, gras[v], false)


## Muscheln, Treibholz, Steine und Kokosnuesse; nichts davon liegt auf ihrem Weg (x < 0.9).
func _strandgut() -> void:
	var netze: RefCounted = Palmen.new()
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 31
	var perlmutt: StandardMaterial3D = StandardMaterial3D.new()
	perlmutt.vertex_color_use_as_albedo = true
	perlmutt.albedo_color = Color(0.92, 0.80, 0.72)
	perlmutt.roughness = 0.35
	perlmutt.cull_mode = BaseMaterial3D.CULL_DISABLED
	var lagen: Array = []
	for i in 90:
		var x: float = rng.randf_range(0.95, 3.4) if i < 60 else rng.randf_range(3.0, 9.0)
		var z: float = rng.randf_range(-16.0, 4.5)
		var kipp: Basis = Basis(Vector3.UP, rng.randf() * TAU) * Basis(Vector3.RIGHT, rng.randf_range(-0.3, 0.3))
		lagen.append(Transform3D(kipp.scaled(Vector3.ONE * rng.randf_range(0.035, 0.085)), Vector3(x, boden(x, z), z)))
	_viele(netze.muschel(), perlmutt, lagen, true)
	var holz: ShaderMaterial = _szene._stoff("stein", {"fels": _bild_rinde(), "moos": 0.0, "dichte": 1.3, "ton": Vector3(1.9, 1.8, 1.65)})
	for h in [[2.7, -7.4, 1.9, 70.0], [5.9, 2.4, 1.4, 20.0], [3.1, -21.0, 2.6, 100.0], [9.6, -7.6, 1.7, 15.0]]:
		var inst: MeshInstance3D = _szene._setzen(netze.treibholz(int(h[2] * 10.0), h[2]), holz, Vector3(h[0], boden(h[0], h[1]) + 0.03, h[1]), true)
		inst.rotation.y = deg_to_rad(h[3])
	var fels: ShaderMaterial = _szene._stoff("stein", {"fels": GrosseWelt.bild(TEXTUR + "rock.png"), "moos": 0.0, "ton": Vector3(0.95, 0.86, 0.76)})
	var p: RefCounted = Pflanzen.new()
	var haufen: Array = [[], [], []]
	for i in 46:
		var gross: bool = i < 14
		var ort: Vector2 = Vector2(rng.randf_range(-46.0, -14.0), rng.randf_range(-128.0, -92.0)) if gross else Vector2(rng.randf_range(1.0, 11.0), rng.randf_range(-34.0, 5.0))
		if not gross and not _frei(ort, 0.0) and ort.x > 3.2:
			continue
		if boden(ort.x, ort.y) < -0.25:
			continue
		var g: float = rng.randf_range(0.8, 2.6) if gross else rng.randf_range(0.03, 0.13)
		haufen[i % 3].append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(1.2, 0.85, 1.0) * g), Vector3(ort.x, boden(ort.x, ort.y) + g * 0.12, ort.y)))
	for v in 3:
		_viele(p.stein(620 + v, fels), fels, haufen[v], true)
	var nuss: StandardMaterial3D = StandardMaterial3D.new()
	nuss.albedo_color = Color(0.21, 0.115, 0.045)
	nuss.roughness = 0.85
	var kugel: SphereMesh = SphereMesh.new()
	kugel.radius = 0.095
	kugel.height = 0.25
	for o in [[4.1, -6.6], [9.4, -5.6], [10.2, -11.0], [3.2, -12.6]]:
		var inst: MeshInstance3D = _szene._setzen(kugel, nuss, Vector3(o[0], boden(o[0], o[1]) + 0.08, o[1]), true)
		inst.rotation = Vector3(1.3, o[0] * 3.0, 0.4)


func _bild_rinde() -> ImageTexture:
	return GrosseWelt.bild(KARTEN + "/rinde.png")


func _gebaeude() -> void:
	for h in HAEUSER:
		var haus: Node3D = load("res://assets/models/buildings/%s.glb" % h[0]).instantiate()
		_szene._buehne.add_child(haus)
		Building.tint_emblem_surfaces(haus, STAMM)
		haus.transform = Transform3D(Basis(Vector3.UP, deg_to_rad(h[2])).scaled(Vector3.ONE * HAUS_GROESSE), Vector3(h[1].x, boden(h[1].x, h[1].y) - 0.08, h[1].y))


func _moewen() -> void:
	var netz: ArrayMesh = Palmen.new().fluegel()
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.backlight_enabled = true
	mat.backlight = Color(0.5, 0.5, 0.5)
	var leib: CapsuleMesh = CapsuleMesh.new()
	leib.radius = 0.075
	leib.height = 0.52
	for m in [[Vector3(-16, 8.5, -26), 6.0, 0.3, 0.42], [Vector3(-20, 10.5, -30), 8.0, 1.9, 0.36], [Vector3(-13, 7.2, -21), 5.0, 3.6, 0.46], [Vector3(-34, 15, -40), 10.0, 5.0, -0.30],
			[Vector3(-30, 12, -52), 12.0, 2.4, 0.28], [Vector3(9, 15, -40), 9.0, 0.9, -0.34], [Vector3(16, 17, -34), 8.0, 4.2, 0.36]]:
		var vogel: Node3D = Node3D.new()
		_szene._buehne.add_child(vogel)
		for seite in [1.0, -1.0]:
			var f: MeshInstance3D = MeshInstance3D.new()
			f.mesh = netz
			f.material_override = mat
			f.scale.x = seite
			vogel.add_child(f)
		var k: MeshInstance3D = MeshInstance3D.new()
		k.mesh = leib
		k.material_override = mat
		k.rotation.x = PI / 2.0
		vogel.add_child(k)
		_voegel.append([vogel, m[0], m[1], m[2], m[3]])
