extends RefCounted

## Trailer Nr. 8: das Spiegelmoor. Gelaende, Teiche mit echter Spiegelung (zweite Kamera unter dem Wasserspiegel), Steg, Schilf, tote Baeume,
## Himmel, Licht und Dunst. Wasserspiegel y = 0; der Steg laeuft in z (x um 0) auf den Ritualhuegel im Ursprung zu.

const Hose: GDScript = preload("res://tools/trailer/wasserhose.gd")
const Pflanzen: GDScript = preload("res://tools/trailer/pflanzen.gd")
const Welt: GDScript = preload("res://tools/trailer/grosse_welt.gd")
const Kreis: GDScript = preload("res://tools/trailer/moor_kreis.gd")
const BREIT: float = 160.0
const N: int = 1024
const SONNE: Vector3 = Vector3(0.20, 0.20, -0.95)
## Steg: waagerecht von (z) bis (z), Hoehe der Bohlen, halbe Breite; danach steigt er als Rampe ueber den Huegel bis an die Plattform.
## Wer darauf geht: z > STEG.y auf STEG_HOCH, danach szene._boden(), das auf der Rampe die Oberkante der Bohlen gibt (boden() hier).
const STEG: Vector2 = Vector2(48.0, 11.0)
const RAMPE: Vector2 = Vector2(4.46, 0.80)          # bis (z), Hoehe dort
const STEG_HOCH: float = 0.42
const STEG_HALB: float = 0.72
## Flache Inseln mit Baeumen, nach hinten gestaffelt: Mitte x, z, Halbmesser (in x 1,7-mal so breit)
const INSELN: Array[Vector3] = [Vector3(-13, -17, 3.4), Vector3(17, -21, 3.8), Vector3(-29, -28, 5.0), Vector3(33, -35, 5.5), Vector3(-9, -41, 4.6),
	Vector3(15, -52, 5.5), Vector3(-41, -52, 7.0), Vector3(50, -56, 7.0), Vector3(-34, -4, 4.5), Vector3(36, -8, 4.5), Vector3(-40, 22, 5.0), Vector3(41, 18, 5.0)]
## Bulten im offenen Wasser rechts vom Steg, dort schwenkt die Kamera zuerst hin: Mitte x, z, Halbmesser, Hoehe
const BULTEN: Array[Vector4] = [Vector4(7.6, 15.9, 0.42, 0.17), Vector4(10.4, 16.3, 0.62, 0.26), Vector4(11.3, 15.7, 0.40, 0.18), Vector4(12.9, 13.0, 0.70, 0.28),
	Vector4(9.3, 12.3, 0.55, 0.22), Vector4(14.4, 11.6, 0.50, 0.20), Vector4(17.2, 12.4, 0.65, 0.24), Vector4(20.0, 9.2, 0.80, 0.28), Vector4(11.6, 18.6, 0.38, 0.16),
	Vector4(6.9, 13.9, 0.36, 0.15), Vector4(16.0, 7.6, 0.60, 0.24)]
## Umgestuerzter Stamm vorn im Wasser: vom Wurzelteller bis zur versunkenen Spitze
const STAMM: Array[Vector3] = [Vector3(10.9, 0.34, 20.9), Vector3(10.1, 0.24, 20.05), Vector3(9.2, 0.15, 19.25), Vector3(8.3, 0.04, 18.35), Vector3(7.5, -0.12, 17.7), Vector3(6.9, -0.34, 17.1)]
## Versunkene Steine mit Zeichen: x, z, Hoehe des Steins, wie tief er steckt; Drehung und Neigung (Grad: um die Hochachse, vor, zur Seite)
const STELEN: Array = [[8.75, 14.1, 2.75, 0.75, Vector3(-14, 5, -13)], [11.1, 13.0, 2.3, 1.0, Vector3(6, -9, 10)], [17.0, 9.6, 3.0, 0.8, Vector3(-34, 4, 9)]]
## Blickrichtung des Reihers (Grad); er steht auf der ersten Stele
const REIHER: float = 188.0
const KARTEN: String = "D:/game/gymnastikschuh/einheiten/out/trailer/karten/"
const WASSER_EBENE: int = 2        # nur die Hauptkamera sieht das Wasser

var dunkel: float = 0.0
var _szene: SceneTree = null
var _hoehe: PackedFloat32Array
var _env: Environment = null
var _gespiegelt: SubViewport = null
var _auge: Camera3D = null
var _dunkelnde: Array[ShaderMaterial] = []
var _sonne: DirectionalLight3D = null
var _himmel: MeshInstance3D = null
var _warte: Vector3 = Vector3.ZERO          # Oberkante der ersten Stele
var _hals: MeshInstance3D = null           # Hals und Kopf des Reihers


## Mitte des Stegs (x) an der Stelle z: er schwingt leicht.
static func steg_x(z: float) -> float:
	return 0.55 * sin(z * 0.115 - 0.65) * smoothstep(6.0, 16.0, z)


## Oberkante der Bohlen an der Stelle z
static func steg_hoch(z: float) -> float:
	return lerpf(STEG_HOCH, RAMPE.y, clampf((STEG.y - 0.10 - z) / (STEG.y - RAMPE.x - 0.14), 0.0, 1.0))


## Worauf man steht: Gelaende, auf der Rampe deren Bohlen.
func boden(x: float, z: float) -> float:
	if z <= STEG.y - 0.10 and z > RAMPE.x and absf(x - steg_x(z)) < STEG_HALB + 0.1:
		return steg_hoch(z)
	return _land(x, z)


func _land(x: float, z: float) -> float:
	var u: float = clampf((x / BREIT + 0.5) * N - 0.5, 0.0, N - 1.01)
	var v: float = clampf((z / BREIT + 0.5) * N - 0.5, 0.0, N - 1.01)
	var i: int = int(u)
	var j: int = int(v)
	return lerpf(lerpf(_hoehe[j * N + i], _hoehe[j * N + i + 1], u - i), lerpf(_hoehe[(j + 1) * N + i], _hoehe[(j + 1) * N + i + 1], u - i), v - j)


func aufstellen(szene: SceneTree) -> void:
	_szene = szene
	_gelaende()
	_licht()
	_spiegel()
	_steg()
	_bewuchs()
	_seerosen()
	_baeume()
	_stamm()
	_stelen()
	_reiher()
	_ferne()
	_irrlichter()
	var tafel: QuadMesh = QuadMesh.new()
	tafel.size = Vector2(2, 2)
	var dunst: MeshInstance3D = szene._setzen(tafel, szene._stoff("moor_dunst", {"rausch": Hose.raumrauschen(), "sonne": SONNE}), Vector3.ZERO)
	dunst.material_override.render_priority = 100
	dunst.custom_aabb = AABB(Vector3(-500, -100, -500), Vector3(1000, 300, 1000))
	dunst.layers = WASSER_EBENE
	_dunkelnde.append(dunst.material_override)


func _gelaende() -> void:
	var grob: FastNoiseLite = FastNoiseLite.new()
	grob.seed = 8
	grob.frequency = 0.055
	grob.fractal_octaves = 3
	var fein: FastNoiseLite = FastNoiseLite.new()
	fein.seed = 21
	fein.frequency = 0.45
	fein.fractal_octaves = 3
	_hoehe.resize(N * N)
	for j in N:
		var z: float = ((j + 0.5) / N - 0.5) * BREIT
		for i in N:
			var x: float = ((i + 0.5) / N - 0.5) * BREIT
			var h: float = 0.10 + 0.95 * grob.get_noise_2d(x, z) + 0.16 * fein.get_noise_2d(x, z)
			# offener Teich beiderseits des Stegs, nach aussen Bulten und Inseln
			var teich: float = smoothstep(17.0, 9.0, absf(x + 0.8)) * smoothstep(8.6, 12.5, z) * smoothstep(52.0, 40.0, z)
			h -= 0.42 * teich
			# Ritualhuegel
			var r: float = Vector2(x, z * 0.96).length() + 0.8 * grob.get_noise_2d(x * 3.0, z * 3.0)
			h = lerpf(h, 0.62 + 0.05 * fein.get_noise_2d(x, z), smoothstep(10.2, 6.0, r))
			h -= 0.13 * smoothstep(5.9, 5.0, Vector2(x, z).length())          # die untere Stufe der Plattform liegt frei
			# unter dem Steg bleibt Luft
			if absf(x) < 3.0 and z > 4.0:
				h = minf(h, lerpf(h, steg_hoch(z) - 0.15, smoothstep(1.5, 0.85, absf(x - steg_x(z)))))
			# hinter dem Kreis offenes Wasser mit flachen Inseln, zur Ferne steigt das Land
			var weit: float = smoothstep(17.0, 24.0, Vector2(x, z - 6.0).length())
			h -= 0.30 * weit
			for insel in INSELN:
				var d: float = Vector2((x - insel.x) / 1.7, z - insel.y).length() / insel.z + 0.35 * grob.get_noise_2d(x * 1.7 + 40.0, z * 1.7)
				h = maxf(h, lerpf(-0.4, 0.42 + 0.10 * fein.get_noise_2d(x, z), smoothstep(1.15, 0.55, d)))
			if x > 5.0 and x < 22.0 and z > 6.0 and z < 20.0:
				for b in BULTEN:
					var d: float = Vector2(x - b.x, z - b.y).length() / b.z + 0.5 * fein.get_noise_2d(x * 1.3, z * 1.3)
					h = maxf(h, lerpf(-0.45, b.w, smoothstep(1.5, 0.35, d)))
			h += 2.2 * smoothstep(38.0, 78.0, Vector2(x, z).length()) * (0.5 + grob.get_noise_2d(x * 0.6 + 90.0, z * 0.6))
			_hoehe[j * N + i] = clampf(h, -0.9, 4.0)
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	const K: int = 520
	for j in K + 1:
		for i in K + 1:
			# innen feiner als aussen
			var a: float = i * 2.0 / K - 1.0
			var b: float = j * 2.0 / K - 1.0
			var p: Vector2 = Vector2(a * (0.32 + 0.68 * a * a), b * (0.32 + 0.68 * b * b)) * (BREIT * 0.5 - 0.3)
			st.set_normal(Vector3.UP)
			st.add_vertex(Vector3(p.x, _land(p.x, p.y), p.y))
	for j in K:
		for i in K:
			var q: int = j * (K + 1) + i
			for k in [q, q + 1, q + K + 1, q + 1, q + K + 2, q + K + 1]:
				st.add_index(k)
	_szene._setzen(st.commit(), _szene._stoff("moor_boden", {"hoehe": _karte(), "gras": _textur("grass"), "fels": _textur("rock"), "breit": BREIT}), Vector3.ZERO, true)


func _karte() -> ImageTexture:
	return ImageTexture.create_from_image(Image.create_from_data(N, N, false, Image.FORMAT_RF, _hoehe.to_byte_array()))


static func _textur(name: String) -> ImageTexture:
	return Welt.bild("D:/game/Populous-TheEnd/assets/textures/terrain/%s.png" % name)


func _licht() -> void:
	_env = Environment.new()
	_env.background_mode = Environment.BG_COLOR
	_env.background_color = Color(0.45, 0.36, 0.62)
	_env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	_env.ambient_light_color = Color(0.70, 0.60, 0.92)
	_env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	_env.tonemap_white = 2.6
	_env.ssao_enabled = true
	_env.ssao_radius = 0.8
	_env.ssao_intensity = 2.0
	_env.adjustment_enabled = true
	_env.adjustment_contrast = 1.14
	_env.adjustment_saturation = 1.08
	_env.glow_enabled = true
	RenderingServer.environment_glow_set_use_bicubic_upscale(true)          # sonst Stufen im Schein der Sonne
	_env.glow_intensity = 0.55
	_env.glow_bloom = 0.02
	_env.glow_hdr_threshold = 1.0
	# der Schein bleibt so breit wie bei einfacher Aufloesung (die Stufen zaehlen in Bildpunkten)
	var breiter: float = log(_szene._ueber) / log(2.0)
	for stufe in range(6, 0, -1):
		_env.set_glow_level(stufe, lerpf(_env.get_glow_level(stufe), _env.get_glow_level(stufe - 1), breiter))
	var welt: WorldEnvironment = WorldEnvironment.new()
	welt.environment = _env
	_szene._buehne.add_child(welt)
	_sonne = DirectionalLight3D.new()
	_sonne.light_color = Color(0.72, 0.82, 1.0)
	_sonne.shadow_enabled = true
	_sonne.directional_shadow_max_distance = 60.0
	_sonne.light_angular_distance = 1.5
	_sonne.basis = Basis.looking_at(-Vector3(0.42, 0.46, -0.80).normalized(), Vector3.UP)
	_szene._buehne.add_child(_sonne)
	var kuppel: SphereMesh = SphereMesh.new()
	kuppel.radius = 3000.0
	kuppel.height = 6000.0
	_himmel = _szene._setzen(kuppel, _szene._stoff("moor_himmel", {"sonne": SONNE}), Vector3.ZERO)
	_dunkelnde.append(_himmel.material_override)


## Die gespiegelte Kamera: dieselbe Welt, linear und ohne Tonwerte. Ihr Hochvektor ist umgedreht, das Bild steht also auf dem Kopf.
func _spiegel() -> void:
	_gespiegelt = SubViewport.new()
	_gespiegelt.size = _szene._buehne.size
	_gespiegelt.use_hdr_2d = true
	_gespiegelt.msaa_3d = Viewport.MSAA_2X
	_gespiegelt.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	_gespiegelt.world_3d = _szene._buehne.find_world_3d()
	_szene.root.add_child(_gespiegelt)
	_auge = Camera3D.new()
	_auge.cull_mask = 0xFFFFF & ~WASSER_EBENE
	_auge.near = 0.05
	_auge.far = 9000.0
	var env: Environment = _env.duplicate()
	env.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	env.glow_enabled = false
	env.adjustment_enabled = false
	env.ssao_enabled = false
	# derselbe Dunst wie moor_dunst.gdshader, den die Hauptkamera als Tafel hat
	env.fog_enabled = true
	env.fog_density = 0.017
	env.fog_sky_affect = 0.0
	env.fog_light_color = Color(0.42, 0.305, 0.62).linear_to_srgb()
	_auge.environment = env
	_gespiegelt.add_child(_auge)
	_auge.current = true
	var flaeche: PlaneMesh = PlaneMesh.new()
	flaeche.size = Vector2(BREIT, BREIT)
	var tropfen: PackedVector4Array = PackedVector4Array()
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 5
	for i in 12:
		tropfen.append(Vector4(rng.randf_range(-6.0, 5.5), rng.randf_range(13.0, 31.0), -1.5 + i * 0.36, rng.randf_range(0.6, 1.2)))
	var wasser: MeshInstance3D = _szene._setzen(flaeche, _szene._stoff("moor_wasser",
		{"spiegel": _gespiegelt.get_texture(), "hoehe": _karte(), "breit": BREIT, "tropfen": tropfen}), Vector3.ZERO)
	wasser.layers = WASSER_EBENE
	_dunkelnde.append(wasser.material_override)


## Balken mit gefasten Kanten. UV = Meter laengs (laengste Achse) und quer, TANGENT laengs; COLOR siehe moor_holz.gdshader.
static func _balken(st: SurfaceTool, lage: Transform3D, halb: Vector3, rng: RandomNumberGenerator, naegel: bool = false) -> void:
	var lang: int = halb.max_axis_index()
	var fase: float = minf(halb[halb.min_axis_index()] * 0.35, 0.012)
	var nr: float = rng.randf()
	var ecken: Dictionary = {}          # Ecke (Vorzeichen) -> um sie herum drei Punkte, je Achse einer
	for i in 8:
		var v: Vector3 = Vector3(1 if i & 1 else -1, 1 if i & 2 else -1, 1 if i & 4 else -1)
		var p: Vector3 = v * halb + Vector3(rng.randf_range(-0.3, 0.3), rng.randf_range(-0.12, 0.12), rng.randf_range(-0.3, 0.3)) * minf(halb[halb.min_axis_index()], 0.03)
		p[lang] += v[lang] * rng.randf_range(-0.02, 0.0)
		for a in 3:
			var q: Vector3 = p
			for k in 3:
				if k != a:
					q[k] -= v[k] * fase
			ecken[Vector4(v.x, v.y, v.z, a)] = q
	var laengs: Vector3 = Vector3.ZERO
	laengs[lang] = 1.0
	var flaeche: Callable = func(p: Array, aussen: Vector3) -> void:
		var n: Vector3 = (p[2] - p[0]).cross(p[1] - p[0]).normalized()
		var dreh: bool = n.dot(aussen) < 0.0
		if dreh:
			n = -n
		var stirn: bool = absf(n[lang]) > 0.8
		var folge: Array = [0, 1, 2, 0, 2, 3] if p.size() == 4 else [0, 1, 2]
		if dreh:
			folge.reverse()
		var breit: Vector3 = n.cross(laengs)
		var u1: int = (lang + 1) % 3
		var u2: int = (lang + 2) % 3
		for k in folge:
			st.set_normal((lage.basis * n).normalized())
			st.set_tangent(Plane((lage.basis * (laengs if not stirn else Vector3(laengs.y, laengs.z, laengs.x))).normalized(), 1.0))
			st.set_uv(Vector2(p[k][u1], p[k][u2]) if stirn else Vector2(p[k][lang], p[k].dot(breit)))
			st.set_color(Color(nr, 1.0 if stirn else 0.0, halb[lang] * 0.5 if naegel else 0.0))
			st.add_vertex(lage * p[k])
	for a in 3:
		var b: int = (a + 1) % 3
		var c: int = (a + 2) % 3
		for s in [-1, 1]:
			var p: Array = []
			for t in [[-1, -1], [1, -1], [1, 1], [-1, 1]]:
				var v: Vector3 = Vector3.ZERO
				v[a] = s
				v[b] = t[0]
				v[c] = t[1]
				p.append(ecken[Vector4(v.x, v.y, v.z, a)])
			var n: Vector3 = Vector3.ZERO
			n[a] = s
			flaeche.call(p, n)
			# Fasen laengs der Achse c zwischen den Flaechen a und b
			for t in [-1, 1]:
				var v0: Vector3 = Vector3.ZERO
				v0[a] = s
				v0[b] = t
				v0[c] = -1
				var v1: Vector3 = v0
				v1[c] = 1
				flaeche.call([ecken[Vector4(v0.x, v0.y, v0.z, a)], ecken[Vector4(v1.x, v1.y, v1.z, a)], ecken[Vector4(v1.x, v1.y, v1.z, b)], ecken[Vector4(v0.x, v0.y, v0.z, b)]], v0)


## Runder Pfahl, oben schraeg abgesaegt und etwas aufgesplittert
static func _pfahl(st: SurfaceTool, lage: Transform3D, dick: float, von: float, bis: float, rng: RandomNumberGenerator) -> void:
	const E: int = 18
	const R: int = 12
	var nr: float = rng.randf()
	var form: Array[float] = []
	for i in E:
		form.append(rng.randf_range(0.93, 1.05))
	var kipp: Vector2 = Vector2(rng.randf_range(-0.35, 0.35), rng.randf_range(-0.35, 0.35))
	var ringe: Array = []
	for k in R + 1:
		var u: float = float(k) / R
		var ring: Array = []
		for i in E + 1:
			var w: float = TAU * (i % E) / E
			var r: float = dick * lerpf(1.08, 0.94, u) * lerpf(form[i % E], (form[i % E] + form[(i + 1) % E]) * 0.5, 0.4) * (1.0 + 0.03 * sin(u * 7.0 + w * 2.0)) * (0.93 if k == R else 1.0)
			var p: Vector3 = Vector3(cos(w) * r, lerpf(von, bis, u) if k < R else bis + 0.006, sin(w) * r)
			p.y += (kipp.x * p.x + kipp.y * p.z) * smoothstep(0.7, 1.0, u)
			ring.append([lage * p, (lage.basis * Vector3(cos(w), 0.0 if k < R else 0.7, sin(w))).normalized(), Vector2(p.y, float(i) / E * TAU * dick)])
		ringe.append(ring)
	for k in R:
		for i in E:
			for q in [[k, i], [k, i + 1], [k + 1, i], [k, i + 1], [k + 1, i + 1], [k + 1, i]]:
				var p: Array = ringe[q[0]][q[1]]
				st.set_normal(p[1])
				st.set_tangent(Plane(lage.basis.y.normalized(), 1.0))
				st.set_uv(p[2])
				st.set_color(Color(nr, 0, 0))
				st.add_vertex(p[0])
	var oben: Vector3 = lage * Vector3(0, bis + 0.006, 0)
	for i in E:
		for p in [oben, ringe[R][i][0], ringe[R][i + 1][0]]:
			var q: Vector3 = lage.affine_inverse() * p
			st.set_normal((lage.basis * Vector3(-kipp.x, 1, -kipp.y)).normalized())
			st.set_tangent(Plane(lage.basis.x.normalized(), 1.0))
			st.set_uv(Vector2(q.x, q.z))
			st.set_color(Color(nr, 1, 0))
			st.add_vertex(p)


func _steg() -> void:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 12
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var z: float = STEG.x
	while z > RAMPE.x + 0.06:
		var tief: float = rng.randf_range(0.095, 0.135)
		if z - 2.0 * tief < RAMPE.x + 0.12:
			tief = (z - RAMPE.x) * 0.5          # die letzte Bohle schliesst an die Plattform an
		var m: float = z - tief
		var steil: float = (steg_hoch(m - 0.1) - steg_hoch(m + 0.1)) / 0.2
		_balken(st, Transform3D(Basis.from_euler(Vector3(steil + rng.randf_range(-0.02, 0.02), rng.randf_range(-0.05, 0.05), rng.randf_range(-0.007, 0.007))),
			Vector3(steg_x(m) + rng.randf_range(-0.05, 0.05), steg_hoch(m) - 0.027 + rng.randf_range(-0.005, 0.002), m)),
			Vector3(STEG_HALB + rng.randf_range(-0.03, 0.07), 0.026, tief), rng, true)
		z -= tief * 2.0 + rng.randf_range(0.012, 0.030)
	z = STEG.x
	while z > 5.4:
		var weit: float = minf(2.0, z - 4.75)
		for s in [-1.0, 1.0]:
			var a: Vector3 = Vector3(steg_x(z) + s * (STEG_HALB - 0.24), steg_hoch(z) - 0.115, z)
			var b: Vector3 = Vector3(steg_x(z - weit) + s * (STEG_HALB - 0.24), steg_hoch(z - weit) - 0.115, z - weit)
			_balken(st, Transform3D(Basis.looking_at((b - a).normalized()), (a + b) * 0.5), Vector3(0.05, 0.06, a.distance_to(b) * 0.5 + 0.04), rng)
			# Pfahl, mancher ragt ueber den Steg hinaus; auf dem Huegel keine mehr
			var ueber: float = rng.randf_range(0.30, 0.62) if rng.randf() < 0.45 else -0.03
			var neig: Basis = Basis.from_euler(Vector3(rng.randf_range(-0.045, 0.045), rng.randf() * TAU, rng.randf_range(-0.05, 0.05)))
			if z > 9.0:
				_pfahl(st, Transform3D(neig, Vector3(steg_x(z) + s * (STEG_HALB + 0.10), 0, z)), 0.066, -0.75, steg_hoch(z) + ueber, rng)
		if z > 9.0:          # Querholz von Pfahl zu Pfahl, darauf liegen die Traeger
			_balken(st, Transform3D(Basis.IDENTITY, Vector3(steg_x(z), steg_hoch(z) - 0.222, z)), Vector3(STEG_HALB + 0.20, 0.048, 0.045), rng)
		z -= 2.0
	_szene._setzen(st.commit(), _szene._stoff("moor_holz"), Vector3.ZERO, true)


## Rohr um eine Linie: Punkte, Halbmesser; Farbe wie im Shader
static func _rohr(st: SurfaceTool, punkte: Array[Vector3], dick: Array[float], ecken: int, farbe: Array[Color]) -> void:
	for k in punkte.size() - 1:
		for i in ecken:
			for q in [[k, i], [k, i + 1], [k + 1, i], [k, i + 1], [k + 1, i + 1], [k + 1, i]]:
				var w: float = TAU * q[1] / ecken
				var n: Vector3 = Vector3(cos(w), 0, sin(w))
				var j: int = q[0]
				var v: int = maxi(j - 1, 0)
				var h: int = mini(j + 1, punkte.size() - 1)
				st.set_normal((n + Vector3.UP * clampf((dick[v] - dick[h]) / maxf(punkte[h].distance_to(punkte[v]), 0.001), -2.0, 2.0)).normalized())
				st.set_uv(Vector2(float(q[1]) / ecken, punkte[j].y))
				st.set_color(farbe[j])
				st.add_vertex(punkte[j] + n * dick[j])


## Horst aus Halmen: hoch, wie viele, wie breit gestreut, Neigung, Dicke, Anteil Rohrkolben. `fein`: gefaltete Blaetter mit acht Gliedern
## und runde Kolben mit Spitze, sonst schmale Streifen fuer die Ferne.
static func _horst(saat: int, zahl: int, hoch: float, weit: float, neig: float, dick: float, kolben: float, fein: bool) -> ArrayMesh:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = saat
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var glieder: int = (8 if hoch > 1.0 else (5 if hoch > 0.35 else 4)) if fein else 3
	for i in zahl:
		var w: float = rng.randf() * TAU
		var fuss: Vector3 = Vector3(cos(w), 0, sin(w)) * weit * sqrt(rng.randf())
		var weg: Vector3 = Vector3(cos(w + rng.randf_range(-0.8, 0.8)), 0, sin(w + rng.randf_range(-0.8, 0.8)))
		var h: float = hoch * rng.randf_range(0.6, 1.1)
		var b: float = neig * rng.randf_range(0.3, 1.2) * h
		var quer: Vector3 = Vector3(-weg.z, 0, weg.x).rotated(Vector3.UP, rng.randf_range(-0.7, 0.7)) * dick * rng.randf_range(0.7, 1.3)
		var nr: float = rng.randf()
		var hat: bool = rng.randf() < kolben
		var knick: float = rng.randf_range(0.0, 0.5) if rng.randf() < 0.35 and not hat else 0.0
		if hat:
			# Stengel und Kolben: Walze mit runden Enden, darueber die duenne Spitze
			h = hoch * rng.randf_range(0.95, 1.15)
			b *= 0.45
			var punkte: Array[Vector3] = []
			var radien: Array[float] = []
			var farben: Array[Color] = []
			var teile: int = 6 if fein else 3
			for k in teile + 1:
				var u: float = float(k) / teile
				punkte.append(fuss + weg * b * u * u + Vector3.UP * (h * u - 0.25))
				radien.append(lerpf(0.0065, 0.0038, u))
				farben.append(Color(u * 0.9, nr, 0))
			var oben: Vector3 = punkte[-1]
			var auf: Vector3 = (punkte[-1] - punkte[-2]).normalized()
			var lang: float = rng.randf_range(0.13, 0.20)
			var kr: float = rng.randf_range(0.0125, 0.0165)
			for q in ([[0.0, 0.0045], [0.004, 0.55], [0.014, 0.86], [0.035, 1.0], [0.5, 1.03], [0.93, 0.98], [0.975, 0.80], [0.995, 0.45], [1.0, 0.16]]
					if fein else [[0.0, 0.3], [0.08, 1.0], [0.92, 1.0], [1.0, 0.2]]):
				punkte.append(oben + auf * lang * q[0])
				radien.append(kr * q[1])
				farben.append(Color(0.95, nr, 1.0))
			for q in [[0.004, 0.0024], [0.05, 0.0022], [0.115, 0.0004]]:
				punkte.append(oben + auf * (lang + q[0]))
				radien.append(q[1])
				farben.append(Color(0.98, nr, 0.0))
			_rohr(st, punkte, radien, 10 if fein else 5, farben)
			continue
		var alt: Array = []
		for k in glieder + 1:
			var u: float = float(k) / glieder
			var m: Vector3 = fuss + weg * b * u * u + Vector3.UP * (h * u - b * 0.35 * u * u * u) - Vector3(0, minf(0.25, hoch * 0.35), 0)
			if knick > 0.0 and u > 0.62:          # manches Blatt ist umgeknickt
				m += (weg * 0.55 - Vector3.UP) * (u - 0.62) * h * knick * 1.3
			var r: Vector3 = quer * (minf(1.0, 0.65 + u * 1.5) * (1.0 - pow(u, 3.0) * 0.97)) * (1.0 if fein else 1.5)
			var falz: Vector3 = -weg * r.length() * 0.55 if fein else Vector3.ZERO
			var neu: Array = [m - r, m + falz, m + r]
			if k > 0:
				for s in ([[0, 1], [1, 2]] if fein else [[0, 2]]):
					var seite: Vector3 = quer.normalized() * (0.45 if s[0] == 1 else -0.45) * (1.0 if fein else 0.0)
					for p in [[alt, s[0], k - 1], [alt, s[1], k - 1], [neu, s[1], k], [alt, s[0], k - 1], [neu, s[1], k], [neu, s[0], k]]:
						st.set_color(Color(float(p[2]) / glieder, nr, 0.0))
						st.set_uv(Vector2(p[1] * 0.5, h * p[2] / glieder))
						st.set_normal((Vector3.UP * 0.7 + weg * 0.5 + seite).normalized())
						st.add_vertex(p[0][p[1]])
			alt = neu
	return st.commit()


## Wollgras: duenne Stengel mit weissen Schoepfen, die leicht nach einer Seite haengen
static func _wollgras(saat: int) -> ArrayMesh:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = saat
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 6:
		var w: float = rng.randf() * TAU
		var weg: Vector3 = Vector3(cos(w), 0, sin(w))
		var h: float = rng.randf_range(0.42, 0.72)
		var punkte: Array[Vector3] = []
		var radien: Array[float] = []
		var farben: Array[Color] = []
		for k in 5:
			var u: float = k / 4.0
			punkte.append(weg * (0.05 + 0.10 * u * u) + Vector3.UP * (h * u - 0.1))
			radien.append(lerpf(0.0022, 0.0012, u))
			farben.append(Color(u * 0.8, 0.3, 0))
		_rohr(st, punkte, radien, 4, farben)
		var oben: Vector3 = punkte[-1]
		var haengt: Vector3 = weg.rotated(Vector3.UP, 0.6) * 0.010 - Vector3(0, 0.014, 0)
		for k in 260:
			var r: Vector3 = Vector3(rng.randfn(0.0, 1.0), rng.randfn(-0.15, 1.0), rng.randfn(0.0, 1.0)).normalized()
			var lang: float = rng.randf_range(0.55, 1.1)
			var spitze: Vector3 = oben + (r * Vector3(0.013, 0.021, 0.013) + haengt * lang) * lang
			var seite: Vector3 = r.cross(Vector3(0.3, 0.5, 0.8)).normalized() * 0.0011
			for p in [[oben - seite * 0.5, 0.0], [oben + seite * 0.5, 0.0], [spitze + seite, 0.9], [oben - seite * 0.5, 0.0], [spitze + seite, 0.9], [spitze - seite, 0.9]]:
				st.set_color(Color(0.8, 0.3, 0.5))
				st.set_uv(Vector2(p[1], 0.0))
				st.set_normal((r + Vector3.UP * 0.4).normalized())
				st.add_vertex(p[0])
	return st.commit()


## Wie weit ein Ort von der Kamerabahn und von der Blicklinie auf den Kreis weg ist (m)
var _bahn: Array[Vector2] = []
var _blick: Array[Vector2] = []


func _bahn_lesen() -> void:
	for i in int(_szene.DAUER * 4.0) + 1:
		var k: Vector3 = _szene._bahn(i * 0.25, _szene.ORT)
		_bahn.append(Vector2(k.x, k.z))
		if i % 4 == 0 and i >= 8:          # ab hier schaut sie auf den Kreis: frei bis zu Fuechsin und Steg davor
			for u in 12:
				_blick.append(Vector2(k.x, k.z).lerp(Vector2(1.2, 7.0), (u + 1) / 12.0))
	for u in 12:          # beim Schwenk: auf den Baum vor der Sonne und auf die versunkenen Steine
		_blick.append(Vector2(5.5, 21.5).lerp(Vector2(10.0, 5.0), u / 11.0))
		_blick.append(Vector2(5.4, 23.0).lerp(Vector2(12.5, 12.0), u / 11.0))


static func _naechster(p: Vector2, linie: Array[Vector2]) -> float:
	var d: float = 1.0e9
	for q in linie:
		d = minf(d, p.distance_squared_to(q))
	return sqrt(d)


func _bewuchs() -> void:
	_bahn_lesen()
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 33
	var rohr: Array[Transform3D] = []
	var gras: Array[Transform3D] = []
	var wolle: Array[Transform3D] = []
	var rasen: Array[Transform3D] = []
	for i in 60000:
		var p: Vector2 = Vector2(rng.randf_range(-1, 1), rng.randf_range(-1, 1))
		var dreh: float = rng.randf() * TAU
		var gross: float = rng.randf_range(0.7, 1.25)
		var wuerfel: float = rng.randf()
		p = Vector2(p.x * absf(p.x), p.y * absf(p.y)) * 62.0 + Vector2(0, 12)
		var h: float = _land(p.x, p.y)
		var r: float = p.length()
		var quer: float = absf(p.x - steg_x(p.y)) - STEG_HALB if p.y > 4.0 and p.y < STEG.x + 1.0 else 9.0
		if quer < 0.24 or r < 5.15:
			continue
		if h > -0.22 and h < 0.10 and r > 10.5 and wuerfel < 0.55 and rohr.size() < 2600:
			# nicht vor die Linse, nicht auf den Steg, der Blick auf den Kreis bleibt offen
			if quer < 0.75 or (Rect2(4.8, 10.5, 5.2, 6.0).has_point(p) and fposmod(i * 0.618034, 1.0) > 0.35) or (p.x > 1.2 and p.x < 4.6 and p.y > 8.0 and p.y < 33.0) or _naechster(p, _bahn) < 1.35 or _naechster(p, _blick) < 0.95 + 0.6 * wuerfel:
				continue
			rohr.append(Transform3D(Basis(Vector3.UP, dreh).scaled(Vector3.ONE * gross), Vector3(p.x, h, p.y)))
		elif h > 0.02 and gras.size() < 14000:
			# am Steg, an der Plattform und dicht an der Bahn nur kurzes Gras
			var kurz: float = clampf(minf(minf((quer - 0.10) / 0.7, (r - 4.8) / 1.0), _naechster(p, _bahn) / 0.9), 0.35, 1.0)
			var lage: Transform3D = Transform3D(Basis(Vector3.UP, dreh).scaled(Vector3.ONE * gross * kurz), Vector3(p.x, h, p.y))
			if wuerfel > 0.984 and kurz > 0.9 and quer > 2.5:          # am Steg wirken die hellen Schoepfe wie Bildfehler
				wolle.append(lage)
			else:
				gras.append(lage)
	# der Huegel vor dem Kreis: dichtes, kurzes Gras, er ist am laengsten nah zu sehen
	for i in 9000:
		var p: Vector2 = Vector2(rng.randf_range(-7.0, 8.0), rng.randf_range(4.0, 13.5))
		var lage: Transform3D = Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * rng.randf_range(0.7, 1.3)), Vector3(p.x, _land(p.x, p.y) + 0.02, p.y))
		if absf(p.x - steg_x(p.y)) > STEG_HALB + 0.13 and p.length() > 5.02 and lage.origin.y > 0.12:
			rasen.append(lage)
	# Bulten: rundum bewachsen, die Halme haengen ueber den Rand
	for b in BULTEN:
		for i in int(150.0 * b.z * b.z) + 14:
			var w: float = rng.randf() * TAU
			var p: Vector2 = Vector2(b.x, b.y) + Vector2(cos(w), sin(w)) * b.z * 0.95 * sqrt(rng.randf())
			var h: float = _land(p.x, p.y)
			if h > -0.03:
				gras.append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * rng.randf_range(0.55, 1.0)), Vector3(p.x, h, p.y)))
	var trocken: Dictionary = {"jung": Vector3(0.100, 0.115, 0.050), "alt": Vector3(0.260, 0.185, 0.150)}
	for fein: bool in [true, false]:
		var n: float = 1.0 if fein else 0.5
		_streuen(rohr, [_horst(1, int(22 * n), 1.75, 0.22, 0.22, 0.011, 0.22, fein), _horst(2, int(16 * n), 1.45, 0.26, 0.30, 0.012, 0.10, fein),
			_horst(3, int(26 * n), 2.0, 0.24, 0.16, 0.010, 0.28, fein)], {}, fein, 17.0)
		_streuen(gras, [_horst(4, int(34 * n), 0.62, 0.16, 0.75, 0.006, 0.0, fein), _horst(5, int(26 * n), 0.50, 0.20, 0.95, 0.007, 0.0, fein),
			_horst(6, int(30 * n), 0.42, 0.22, 0.60, 0.005, 0.0, fein)], trocken, fein, 11.0)
	_streuen(rasen, [_horst(9, 16, 0.23, 0.13, 0.8, 0.0036, 0.0, true), _horst(10, 13, 0.19, 0.14, 0.95, 0.0040, 0.0, true)], trocken, true, 60.0, false)
	_streuen(wolle, [_wollgras(7), _wollgras(8)], {}, true, 26.0)


## In Feldern von 12 m gestreut, damit die Kamera nur zeichnet, was sie sieht. `fein`: die naeher als `grenze` an der Kamerabahn, sonst die uebrigen.
func _streuen(lagen: Array[Transform3D], netze: Array, werte: Dictionary, fein: bool, grenze: float, schatten: bool = true) -> void:
	var felder: Dictionary = {}
	for i in lagen.size():
		var o: Vector3 = lagen[i].origin
		if (_naechster(Vector2(o.x, o.z), _bahn) < grenze) == fein:
			var feld: Vector3i = Vector3i(floori(o.x / 12.0), floori(o.z / 12.0), i % netze.size())
			if not felder.has(feld):
				felder[feld] = []
			felder[feld].append(lagen[i])
	var stoff: ShaderMaterial = _szene._stoff("moor_schilf", werte)
	for feld: Vector3i in felder:
		var mm: MultiMesh = MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = netze[feld.z]
		mm.instance_count = felder[feld].size()
		for i in mm.instance_count:
			mm.set_instance_transform(i, felder[feld][i])
		var inst: MultiMeshInstance3D = MultiMeshInstance3D.new()
		inst.multimesh = mm
		inst.material_override = stoff
		if not fein or not schatten:
			inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_szene._buehne.add_child(inst)


## Seerosen: Blaetter in lockeren Gruppen, wenige geschlossene Blueten. Nur die Hauptkamera sieht sie, sonst laegen sie doppelt im Bild.
func _seerosen() -> void:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 71
	var blatt: SurfaceTool = SurfaceTool.new()
	blatt.begin(Mesh.PRIMITIVE_TRIANGLES)
	const E: int = 40
	for i in E:
		var ecken: Array[Vector2] = []
		for k in [i, i + 1]:
			var w: float = lerpf(0.10, TAU - 0.10, float(k) / E)
			var r: float = 1.0 - 0.75 * exp(-minf(w, TAU - w) * 9.0) + 0.02 * sin(w * 9.0)
			ecken.append(Vector2(cos(w), sin(w)) * r)
		for ring in [[0.0, 0.0, 0.8, 0.0], [0.8, 0.0, 1.0, 0.022]]:
			var p: Array = [[ecken[0] * ring[0], ring[1]], [ecken[1] * ring[0], ring[1]], [ecken[1] * ring[2], ring[3]], [ecken[0] * ring[2], ring[3]]]
			for k in [0, 2, 1, 0, 3, 2]:
				blatt.set_color(Color(0, 0, 0))
				blatt.set_uv(p[k][0])
				blatt.set_normal(Vector3(-p[k][0].x * p[k][1] * 6.0, 1, -p[k][0].y * p[k][1] * 6.0).normalized())
				blatt.add_vertex(Vector3(p[k][0].x, p[k][1], p[k][0].y))
	var bluete: SurfaceTool = SurfaceTool.new()
	bluete.begin(Mesh.PRIMITIVE_TRIANGLES)
	for kranz in 3:
		for i in 8:
			var w: float = TAU * (i + 0.5 * (kranz % 2)) / 8.0
			var d: Vector3 = Vector3(cos(w), 0, sin(w))
			var q: Vector3 = Vector3(-d.z, 0, d.x)
			var alt: Array = []
			for k in 6:
				var u: float = k / 5.0
				var m: Vector3 = d * (0.05 + (0.62 - 0.17 * kranz) * u) + Vector3.UP * (0.08 + u * (0.25 + 0.32 * kranz) + 0.25 * u * u)
				var b: float = 0.19 * sin(PI * pow(u * 0.92 + 0.06, 0.8))
				var neu: Array = [m - q * b + Vector3.UP * 0.05, m, m + q * b + Vector3.UP * 0.05]
				if k > 0:
					for s in 2:
						for v in [[alt, s, k - 1], [neu, s, k], [alt, s + 1, k - 1], [alt, s + 1, k - 1], [neu, s, k], [neu, s + 1, k]]:
							bluete.set_color(Color(0, 0, 1))
							bluete.set_uv(Vector2(1.0 - v[2] / 5.0 * 0.8, 0))
							bluete.set_normal((Vector3.UP * 0.8 - d * 0.3 + q * (v[1] - 1) * 0.4).normalized())
							bluete.add_vertex(v[0][v[1]])
				alt = neu
	var blaetter: Array[Transform3D] = []
	var blueten: Array[Transform3D] = []
	var belegt: Array[Vector3] = []
	for i in 660:
		var gruppe: int = i % 30
		if gruppe == 0:
			var rechts: bool = i % 60 == 0          # jede zweite Gruppe dort, wo die Kamera beim Schwenk hinsieht
			_gruppe = Vector2(rng.randf_range(5.8, 12.5), rng.randf_range(12.8, 21.5)) if rechts else Vector2(rng.randf_range(-9.0, 6.0), rng.randf_range(12.5, 30.0))
		var p: Vector2 = _gruppe + Vector2(rng.randfn(0.0, 0.75), rng.randfn(0.0, 0.75))
		var r: float = rng.randf_range(0.055, 0.125)
		var dreh: float = rng.randf() * TAU
		var frei: bool = _land(p.x, p.y) < -0.06 and absf(p.x - steg_x(p.y)) > STEG_HALB + 0.30 + r
		for b in belegt:
			frei = frei and Vector2(b.x, b.y).distance_to(p) > (b.z + r) * 0.98
		if not frei:
			continue
		belegt.append(Vector3(p.x, p.y, r))
		blaetter.append(Transform3D(Basis(Vector3.UP, dreh).scaled(Vector3.ONE * r), Vector3(p.x, 0.0035, p.y)))
		if gruppe in [7, 16, 25]:
			blueten.append(Transform3D(Basis(Vector3.UP, dreh).scaled(Vector3.ONE * rng.randf_range(0.055, 0.075)), Vector3(p.x + r * 1.25, 0.002, p.y)))
	for art in [[blatt, blaetter], [bluete, blueten]]:
		var mm: MultiMesh = MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = art[0].commit()
		mm.instance_count = art[1].size()
		for i in mm.instance_count:
			mm.set_instance_transform(i, art[1][i])
		var inst: MultiMeshInstance3D = MultiMeshInstance3D.new()
		inst.multimesh = mm
		inst.material_override = _szene._stoff("moor_blatt")
		inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if art[0] == blatt:
			inst.layers = WASSER_EBENE
		_szene._buehne.add_child(inst)


var _gruppe: Vector2 = Vector2.ZERO


## Fichten und kahle Laubbaeume auf den Inseln und am Rand: Umrisse, die der Dunst nach hinten staffelt
func _ferne() -> void:
	var p: RefCounted = Pflanzen.new()
	var rinde: StandardMaterial3D = StandardMaterial3D.new()
	rinde.albedo_texture = Welt.bild(KARTEN + "rinde.png")
	rinde.albedo_color = Color(0.45, 0.38, 0.42)
	rinde.roughness = 0.95
	var nadel: ShaderMaterial = _szene._stoff("laubwerk", {"bild": Welt.bild(KARTEN + "nadel.png"), "ton_a": Vector3(0.34, 0.36, 0.42), "ton_b": Vector3(0.44, 0.40, 0.44),
		"durch": Vector3(0.03, 0.02, 0.04), "wind": 0.03, "schwelle": 0.16})
	var laub: ShaderMaterial = _szene._stoff("laubwerk", {"bild": Welt.bild(KARTEN + "laub.png"), "ton_a": Vector3(0.40, 0.33, 0.42), "ton_b": Vector3(0.50, 0.36, 0.38),
		"durch": Vector3(0.05, 0.02, 0.05), "wind": 0.04, "schwelle": 0.5})
	var arten: Array = []
	for i in 3:
		arten.append(p.tanne(700 + i, 1, nadel, rinde))
	for i in 2:
		arten.append(p.laubbaum(720 + i, 1, laub, rinde))
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 55
	var lagen: Array = [[], [], [], [], []]
	var dazu: Callable = func(x: float, z: float, hoch: float) -> void:
		var art: int = rng.randi_range(0, 2) if rng.randf() < 0.72 else rng.randi_range(3, 4)
		var h: float = hoch * (rng.randf_range(0.55, 1.0) if art < 3 else rng.randf_range(0.45, 0.65))
		var dreh: Basis = Basis(Vector3.UP, rng.randf() * TAU)
		var land: float = _land(x, z)
		if land > 0.02:
			lagen[art].append(Transform3D(dreh.scaled(Vector3(h * 1.15, h, h * 1.15)), Vector3(x, land - 0.1, z)))
			# zwei ineinander sind so dicht wie eine feine Fichte und kosten einen Bruchteil
			if art < 3:
				lagen[(art + 1) % 3].append(Transform3D((dreh * Basis(Vector3.UP, 1.9)).scaled(Vector3(h * 1.05, h * 0.965, h * 1.05)), Vector3(x, land - 0.1, z)))
	for insel in INSELN:
		for i in int(insel.z * 3.2):
			var w: float = rng.randf() * TAU
			var r: float = sqrt(rng.randf()) * insel.z * 0.75
			dazu.call(insel.x + cos(w) * r * 1.7, insel.y + sin(w) * r, 5.0 + insel.z * 0.55)
	for i in 200:
		var w: float = rng.randf() * TAU
		var r: float = rng.randf_range(62.0, 78.0)
		dazu.call(cos(w) * r, sin(w) * r, 11.0)
	for i in arten.size():
		if lagen[i].is_empty():
			continue
		var mm: MultiMesh = MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = arten[i]
		mm.instance_count = lagen[i].size()
		for k in mm.instance_count:
			mm.set_instance_transform(k, lagen[i][k])
		var inst: MultiMeshInstance3D = MultiMeshInstance3D.new()
		inst.multimesh = mm
		inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_szene._buehne.add_child(inst)


## Irrlichter: wenige blasse Lichtpunkte ueber dem Wasser, sie spiegeln sich mit
func _irrlichter() -> void:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 90
	var orte: Array = []
	# Felder (x, z, breit, tief) und wie viele: am Teich links und rechts, neben und hinter dem Kreis
	for feld in [[Rect2(-9.0, 6.0, 7.2, 10.0), 9], [Rect2(4.6, 5.0, 6.0, 9.0), 8], [Rect2(-12.0, -8.0, 6.0, 12.0), 6], [Rect2(6.0, -8.0, 7.0, 11.0), 7], [Rect2(7.0, 11.0, 9.0, 8.0), 9]]:
		for i in feld[1]:
			var p: Vector2 = feld[0].position + feld[0].size * Vector2(rng.randf(), rng.randf())
			var hoch: float = maxf(_land(p.x, p.y), 0.0) + rng.randf_range(0.45, 1.5)
			orte.append([Vector3(p.x, hoch, p.y), Color(rng.randf(), rng.randf(), rng.randf_range(0.13, 0.22), rng.randf_range(0.7, 1.2))])
	var mm: MultiMesh = MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	var tafel: QuadMesh = QuadMesh.new()
	tafel.size = Vector2(2, 2)
	mm.mesh = tafel
	mm.instance_count = orte.size()
	for i in orte.size():
		mm.set_instance_transform(i, Transform3D(Basis.IDENTITY, orte[i][0]))
		mm.set_instance_custom_data(i, orte[i][1])
	var inst: MultiMeshInstance3D = MultiMeshInstance3D.new()
	inst.multimesh = mm
	inst.material_override = _szene._stoff("moor_irrlicht")
	inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	inst.extra_cull_margin = 2.0
	_szene._buehne.add_child(inst)
	_dunkelnde.append(inst.material_override)


## Rohr mit beliebigem Verlauf: Punkte, Halbmesser (quer, hoch); `rau` verbeult es. Normalen macht der Aufrufer.
static func _wulst(st: SurfaceTool, punkte: Array, dick: Array, ecken: int, rau: float = 0.0, rng: RandomNumberGenerator = null) -> void:
	var alt: Array = []
	var quer: Vector3 = Vector3.ZERO
	for k in punkte.size():
		var weg: Vector3 = (punkte[mini(k + 1, punkte.size() - 1)] - punkte[maxi(k - 1, 0)]).normalized()
		if k == 0:
			quer = weg.cross(Vector3.UP if absf(weg.y) < 0.95 else Vector3.RIGHT)
		quer = (quer - weg * quer.dot(weg)).normalized()          # mitgefuehrt, sonst verdreht sich das Rohr
		var hoch: Vector3 = weg.cross(quer)
		var ring: Array = []
		for i in ecken:
			var w: float = TAU * i / ecken
			ring.append(punkte[k] + (quer * cos(w) * dick[k].x + hoch * sin(w) * dick[k].y) * (rng.randf_range(1.0 - rau, 1.0 + rau) if rng else 1.0))
		if k > 0:
			for i in ecken:
				var j: int = (i + 1) % ecken
				for v in [alt[i], ring[i], alt[j], alt[j], ring[i], ring[j]]:
					st.add_vertex(v)
		alt = ring


## Umgestuerzter, bemooster Stamm: Wurzelteller rechts in der Luft, die Spitze unter Wasser; darauf ein paar Grasbueschel
func _stamm() -> void:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 41
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(0)
	var kurve: Curve3D = Curve3D.new()
	for i in STAMM.size():
		var zug: Vector3 = (STAMM[mini(i + 1, STAMM.size() - 1)] - STAMM[maxi(i - 1, 0)]) / 6.0
		kurve.add_point(STAMM[i], -zug, zug)
	var lang: float = kurve.get_baked_length()
	var punkte: Array = []
	var dick: Array = []
	for k in 41:
		var u: float = k / 40.0
		var r: float = lerpf(0.27, 0.13, u) * (1.0 + 0.55 * exp(-u * 16.0)) * (1.0 + 0.05 * sin(u * 23.0))
		punkte.append(kurve.sample_baked(u * lang))
		dick.append(Vector2(r, r * 0.94))
	_wulst(st, punkte, dick, 16, 0.045, rng)
	# Wurzelteller: krumme Wurzeln nach allen Seiten, die unteren stecken im Wasser
	var raus: Vector3 = (punkte[0] - punkte[2]).normalized()
	var q: Vector3 = raus.cross(Vector3.UP).normalized()
	var o: Vector3 = q.cross(raus)
	for i in 17:
		var w: float = TAU * i / 17.0 + rng.randf_range(-0.16, 0.16)
		var weg: Vector3 = (q * cos(w) + o * sin(w) + raus * rng.randf_range(0.0, 0.55)).normalized()
		var p: Vector3 = punkte[1] + weg * 0.10
		var weit: float = rng.randf_range(0.55, 1.05)
		var fuss: float = rng.randf_range(0.055, 0.095)
		var linie: Array = []
		var radien: Array = []
		for k in 9:
			linie.append(p)
			radien.append(Vector2.ONE * fuss * lerpf(1.25, 0.10, pow(k / 8.0, 0.8)))
			p += weg * weit / 8.0
			weg = (weg + Vector3(rng.randf_range(-1, 1), rng.randf_range(-1.0, 0.6), rng.randf_range(-1, 1)) * 0.30).normalized()
		_wulst(st, linie, radien, 7, 0.10, rng)
	# kahle Aeste nach oben und ins Wasser, dazwischen abgebrochene Stuempfe
	for a in [[0.34, Vector3(0.35, 1.0, 0.55), 0.80, 0.050], [0.56, Vector3(-0.75, 0.70, 0.75), 1.10, 0.045], [0.70, Vector3(-0.2, 1.0, -0.55), 0.95, 0.040], [0.60, Vector3(0.5, -0.1, 1.0), 0.70, 0.040]]:
		_ast(st, kurve.sample_baked(a[0] * lang), a[1].normalized(), a[2], a[3], 2, rng)
	for a in [[0.20, Vector3(-0.3, 0.6, 0.9), 0.36, 0.075], [0.45, Vector3(0.2, 1.0, 0.1), 0.33, 0.060], [0.81, Vector3(-0.3, 1.0, 0.4), 0.42, 0.045]]:
		var p: Vector3 = kurve.sample_baked(a[0] * lang)
		var linie: Array = []
		var radien: Array = []
		for q2 in [[0.0, 1.35], [0.5, 1.0], [0.9, 0.92], [0.96, 0.60], [1.0, 0.05]]:
			linie.append(p + a[1].normalized() * a[2] * q2[0] + Vector3(0.03, 0.0, 0.02) * q2[0])
			radien.append(Vector2.ONE * a[3] * q2[1])
		_wulst(st, linie, radien, 9, 0.14, rng)
	st.index()
	st.generate_normals()
	_szene._setzen(st.commit(), _szene._stoff("moor_stein", {"fels": _textur("rock"), "ton": Vector3(0.80, 0.66, 0.62), "moos": 1.0, "dichte": 0.9}), Vector3.ZERO, true)
	var lagen: Array[Transform3D] = []
	for i in 26:
		var u: float = rng.randf_range(0.02, 0.62)
		var ort: Vector3 = kurve.sample_baked(u * lang) + Vector3(rng.randf_range(-0.09, 0.09), lerpf(0.25, 0.15, u), rng.randf_range(-0.09, 0.09))
		lagen.append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * rng.randf_range(0.6, 1.2)), ort))
	_streuen(lagen, [_horst(11, 18, 0.26, 0.10, 1.1, 0.0045, 0.0, true)], {"jung": Vector3(0.060, 0.080, 0.030), "alt": Vector3(0.130, 0.105, 0.070)}, true, 60.0)


## Alte Steine wie die der Ritualkammer, halb versunken und schief; ihre Zeichen glimmen nur noch schwach
func _stelen() -> void:
	for i in STELEN.size():
		var s: Array = STELEN[i]
		var stein: MeshInstance3D = _szene._setzen(Kreis._menhir(31 + i, s[2]), _szene._stoff("moor_stein", {"fels": _textur("rock"), "moos": 1.0, "kerben": 1.0, "flechten": 1.0,
			"zeichen": Vector4(0.0, s[3] + 0.22, s[2] - 0.55, 0.36), "glut": 0.55}), Vector3(s[0], -s[3], s[1]), true)
		stein.basis = Basis.from_euler(s[4] * PI / 180.0)
		if i == 0:
			for p in stein.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]:
				var q: Vector3 = stein.transform * p
				if q.y > _warte.y:
					_warte = q


## Ein Reiher steht still auf der ersten Stele; nur Hals und Kopf regen sich (stellen). Farbe je Ecke
func _reiher() -> void:
	var stoff: StandardMaterial3D = StandardMaterial3D.new()
	stoff.vertex_color_use_as_albedo = true
	stoff.roughness = 0.9
	stoff.cull_mode = BaseMaterial3D.CULL_DISABLED
	var lage: Transform3D = Transform3D(Basis(Vector3.UP, deg_to_rad(REIHER)), _warte - Vector3(0, 0.03, 0))
	# vorn ist +x; je Teil Farbe, Punkte (x, y, z) und Halbmesser quer, hoch
	var rumpf: Array = [
		[Color(0.20, 0.21, 0.27), [[-0.40, 0.42, 0, 0.012, 0.010], [-0.30, 0.47, 0, 0.045, 0.030], [-0.17, 0.545, 0, 0.082, 0.072], [-0.03, 0.605, 0, 0.098, 0.102], [0.09, 0.655, 0, 0.082, 0.100], [0.165, 0.70, 0, 0.050, 0.070], [0.20, 0.725, 0, 0.022, 0.035]]],
		[Color(0.07, 0.07, 0.10), [[-0.36, 0.425, 0.045, 0.012, 0.012], [-0.20, 0.525, 0.088, 0.016, 0.045], [-0.02, 0.62, 0.092, 0.016, 0.050], [0.09, 0.67, 0.070, 0.010, 0.020]]],
		[Color(0.07, 0.07, 0.10), [[-0.36, 0.425, -0.045, 0.012, 0.012], [-0.20, 0.525, -0.088, 0.016, 0.045], [-0.02, 0.62, -0.092, 0.016, 0.050], [0.09, 0.67, -0.070, 0.010, 0.020]]],
		[Color(0.16, 0.13, 0.09), [[-0.06, 0.54, 0.035, 0.026, 0.026], [-0.03, 0.40, 0.036, 0.012, 0.012], [-0.055, 0.25, 0.036, 0.011, 0.011], [-0.03, 0.02, 0.038, 0.007, 0.007], [0.05, 0.0, 0.040, 0.006, 0.006]]],
		[Color(0.16, 0.13, 0.09), [[-0.02, 0.54, -0.035, 0.026, 0.026], [0.03, 0.41, -0.036, 0.012, 0.012], [0.005, 0.26, -0.036, 0.011, 0.011], [0.03, 0.02, -0.038, 0.007, 0.007], [0.11, 0.0, -0.040, 0.006, 0.006]]]]
	# Hals und Kopf um den Halsansatz
	var hals: Array = [
		[Color(0.40, 0.39, 0.44), [[-0.05, -0.05, 0, 0.055, 0.060], [0.02, 0.02, 0, 0.040, 0.046], [0.062, 0.09, 0, 0.029, 0.033], [0.055, 0.17, 0, 0.024, 0.026], [0.012, 0.245, 0, 0.021, 0.023], [-0.012, 0.32, 0, 0.020, 0.021], [0.012, 0.385, 0, 0.020, 0.021], [0.055, 0.415, 0, 0.024, 0.026], [0.100, 0.418, 0, 0.022, 0.024], [0.132, 0.412, 0, 0.012, 0.014]]],
		[Color(0.42, 0.30, 0.12), [[0.120, 0.412, 0, 0.011, 0.013], [0.20, 0.402, 0, 0.007, 0.009], [0.285, 0.388, 0, 0.001, 0.001]]],
		[Color(0.04, 0.04, 0.06), [[0.10, 0.434, 0, 0.016, 0.007], [0.045, 0.438, 0, 0.019, 0.008], [-0.03, 0.410, 0, 0.007, 0.005], [-0.12, 0.360, 0, 0.001, 0.001]]]]
	for teil in [rumpf, hals]:
		var st: SurfaceTool = SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		st.set_smooth_group(0)
		for stueck in teil:
			var kurve: Curve3D = Curve3D.new()
			for i in stueck[1].size():
				var a: Array = stueck[1][maxi(i - 1, 0)]
				var b: Array = stueck[1][mini(i + 1, stueck[1].size() - 1)]
				var zug: Vector3 = Vector3(b[0] - a[0], b[1] - a[1], b[2] - a[2]) / 6.0
				kurve.add_point(Vector3(stueck[1][i][0], stueck[1][i][1], stueck[1][i][2]), -zug, zug)
			var punkte: Array = []
			var dick: Array = []
			for k in (stueck[1].size() - 1) * 5 + 1:
				var i: int = mini(k / 5, stueck[1].size() - 2)
				var u: float = k / 5.0 - i
				punkte.append(kurve.samplef(k / 5.0))
				dick.append(Vector2(stueck[1][i][3], stueck[1][i][4]).lerp(Vector2(stueck[1][i + 1][3], stueck[1][i + 1][4]), u * u * (3.0 - 2.0 * u)))
			st.set_color(stueck[0])
			_wulst(st, punkte, dick, 14)
		st.index()
		st.generate_normals()
		var inst: MeshInstance3D = _szene._setzen(st.commit(), stoff, lage.origin, true)
		inst.basis = lage.basis
		if teil == hals:
			inst.position = lage * Vector3(0.155, 0.705, 0.0)
			_hals = inst


## Abgestorbene Baeume als dunkle Umrisse im Dunst
func _baeume() -> void:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 4
	var stoff: ShaderMaterial = _szene._stoff("moor_stein", {"fels": _textur("rock"), "ton": Vector3(0.30, 0.25, 0.28), "moos": 0.35, "dichte": 0.9})
	for b in [[-9.5, 6.0, 6.5], [10.5, 3.5, 7.5], [-14.0, 19.0, 5.5], [15.5, 16.0, 6.0], [-7.5, -9.0, 8.0],
			[12.0, -12.0, 9.0], [-22.0, 2.0, 8.0], [24.0, -4.0, 9.0], [-19.0, -20.0, 10.0], [6.0, -24.0, 9.0], [-31.0, 14.0, 8.0]]:
		var st: SurfaceTool = SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		_ast(st, Vector3(0, -0.4, 0), Vector3(rng.randf_range(-0.2, 0.2), 1, rng.randf_range(-0.2, 0.2)).normalized(), b[2] * 0.42, b[2] * 0.030, 0, rng)
		st.generate_normals()
		_szene._setzen(st.commit(), stoff, Vector3(b[0], _land(b[0], b[1]), b[1]), true)


func _ast(st: SurfaceTool, von: Vector3, weg: Vector3, lang: float, dick: float, stufe: int, rng: RandomNumberGenerator) -> void:
	const E: int = 7
	var teile: int = 6 if stufe < 2 else 4
	var alt: Array = []
	var p: Vector3 = von
	for k in teile + 1:
		var u: float = float(k) / teile
		var q: Vector3 = weg.cross(Vector3(0.31, 0.2, 0.93)).normalized()
		var s: Vector3 = weg.cross(q)
		var r: float = dick * lerpf(1.0, 0.45 if stufe < 3 else 0.12, u) * (1.5 if stufe == 0 and k == 0 else 1.0)
		var ring: Array = []
		for i in E:
			ring.append(p + (q * cos(TAU * i / E) + s * sin(TAU * i / E)) * r * rng.randf_range(0.88, 1.12))
		if k > 0:
			for i in E:
				var j: int = (i + 1) % E
				for v in [alt[i], ring[i], alt[j], alt[j], ring[i], ring[j]]:
					st.add_vertex(v)
		alt = ring
		if stufe < 3 and k > 1 and rng.randf() < (0.75 if stufe else 0.6):
			var ab: Vector3 = (weg + Vector3(rng.randf_range(-1, 1), rng.randf_range(-0.1, 0.7), rng.randf_range(-1, 1)) * 1.1).normalized()
			_ast(st, p, ab, lang * rng.randf_range(0.45, 0.75), r * 0.62, stufe + 1, rng)
		if k < teile:
			p += weg * lang / teile
			weg = (weg + Vector3(rng.randf_range(-1, 1), rng.randf_range(-0.35, 0.55), rng.randf_range(-1, 1)) * 0.27).normalized()
	if stufe < 3:
		for i in 2:
			_ast(st, p, (weg + Vector3(rng.randf_range(-1, 1), rng.randf_range(-0.2, 0.6), rng.randf_range(-1, 1)) * 0.8).normalized(), lang * 0.62, dick * 0.42, stufe + 1, rng)


func stellen(zeit: float) -> void:
	# der Reiher hebt den Kopf und dreht ihn zum Steg
	var auf: float = smoothstep(1.5, 2.2, zeit)
	_hals.basis = Basis(Vector3.UP, deg_to_rad(REIHER) + 0.30 * auf) * Basis(Vector3.BACK, -0.10 + 0.16 * auf + 0.015 * sin(zeit * 1.7))
	var k: Camera3D = _szene._kamera
	_himmel.position = Vector3(k.position.x, 0, k.position.z)
	_auge.fov = k.fov
	var b: Basis = k.basis
	var m: Vector3 = Vector3(1, -1, 1)
	_auge.transform = Transform3D(Basis(b.x * m, -(b.y * m), b.z * m), k.position * m)
	_env.ambient_light_energy = lerpf(0.62, 0.20, dunkel)
	_auge.environment.fog_light_energy = lerpf(1.0, 0.34, dunkel)
	_auge.environment.ambient_light_energy = _env.ambient_light_energy
	_sonne.light_energy = lerpf(1.7, 0.45, dunkel)
	for mat in _dunkelnde:
		mat.set_shader_parameter("dunkel", dunkel)
