extends RefCounted

## Trailer Nr. 7, zweiter Teil: die Wasserhose in der Bucht und ihr Zusammenbruch. Schlauch, Gischtfuss und Gischtkranz (wasserhose.gdshader),
## Wolkenscheibe (wasserhose_wolke), Schaumstrudel auf dem Wasser (schaumwirbel) und fliegende Tropfen (strandtropfen). Zeiten, Kraft und Ort
## stehen in strand_zeit.gd. Ablauf nach FAUST: die Mitte schnuert sich ab, der untere Teil faellt, der obere faehrt in die Wolke, am Fuss
## laeuft eine Ringwelle aus (ring() liest auch strand_regen.gd), die Wolke zerfasert.

const Zeit: GDScript = preload("res://tools/trailer/strand_zeit.gd")
const AB: float = Zeit.HOSE_AB
const HOCH: float = 24.0
const WEIT: float = 15.0
const WOLKE: float = 95.0
const STRUDEL: float = 8.0
const TROPFEN: int = 800
## Drehung (rad/s) von Schlauch und Wolke. Schneller als etwa 3,5 laufen die Straenge (22 Grad Abstand) bei 24 Bildern/s scheinbar rueckwaerts
const DREHT: float = 3.1
const WOLKE_DREHT: float = 0.45
## Hoehe, in der sich beide Trichter treffen, und in der er spaeter abreisst (m); Fall der unteren, Zug der oberen Haelfte (m/s^2)
const MITTE: float = 9.5
const RISS_HOCH: float = 12.5
const FALL: float = 20.0
const ZUG: float = 28.0
## Sichtbar waechst sie, wenn die Wirbel ankommen und die Kamera hinsieht: von dieser Kraft an, bei dieser stehen die Trichter beisammen
const SICHTBAR: Vector2 = Vector2(0.085, 0.38)
const STEHT_AB: float = 12.45
## So weit haengt das obere Ende zur Seite (x, z in m)
const NEIGT: Vector2 = Vector2(3.0, -4.0)
## Blitze: Zeit (s), Staerke
const BLITZE: Array[Vector2] = [Vector2(13.9, 0.6), Vector2(15.5, 1.0), Vector2(15.62, 0.7)]

var _szene: SceneTree = null
var _schlauch: MeshInstance3D = null
var _wolken: Array[MeshInstance3D] = []
var _strudel: MeshInstance3D = null
var _tropfen: MultiMeshInstance3D = null
var _licht: OmniLight3D = null


## `sturm`: strand_sturm.gd, von dort kommen die Netze fuer Wasserflaeche und Tropfen.
func aufstellen(szene: SceneTree, sturm: RefCounted) -> void:
	_szene = szene
	var kasten: BoxMesh = BoxMesh.new()
	kasten.size = Vector3(2.0 * WEIT + 8.0, HOCH + 1.0, 2.0 * WEIT + 8.0)
	_schlauch = szene._setzen(kasten, szene._stoff("wasserhose", {"hoch": HOCH, "weit": WEIT, "rausch": raumrauschen()}), Vector3.ZERO)
	_schlauch.material_override.render_priority = 7
	var scheibe: ArrayMesh = _scheibe(70, 128)
	for i in 3:
		var inst: MeshInstance3D = szene._setzen(scheibe, szene._stoff("wasserhose_wolke", {"weit": WOLKE, "hoch": HOCH, "lage": 1.0 - i * 0.5}), Vector3.ZERO)
		inst.material_override.render_priority = -3 + i
		inst.custom_aabb = AABB(Vector3(-WOLKE, 0, -WOLKE), Vector3(2.0 * WOLKE, 70, 2.0 * WOLKE))
		_wolken.append(inst)
	_strudel = sturm._flaeche("schaumwirbel", 150, 5)
	_tropfen = sturm._schwarm(TROPFEN)
	_tropfen.custom_aabb = AABB(Vector3(-60, -5, -60), Vector3(120, 40, 120))
	_licht = OmniLight3D.new()
	_licht.light_color = Color(0.55, 0.95, 0.88)
	_licht.omni_range = 34.0
	szene._buehne.add_child(_licht)


## Kachelndes Rauschen im Raum, acht Buckel je Kante
static func raumrauschen() -> ImageTexture3D:
	var rausch: FastNoiseLite = FastNoiseLite.new()
	rausch.seed = 71
	rausch.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	rausch.fractal_type = FastNoiseLite.FRACTAL_NONE
	rausch.frequency = 8.0 / 64.0
	var bilder: Array[Image] = rausch.get_seamless_image_3d(64, 64, 64, false, 0.15, true)
	var karte: ImageTexture3D = ImageTexture3D.new()
	karte.create(bilder[0].get_format(), 64, 64, 64, false, bilder)
	return karte


static func _scheibe(ringe: int, rund: int) -> ArrayMesh:
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for j in ringe + 1:
		for i in rund + 1:
			var r: float = pow(float(j) / ringe, 1.7)
			st.set_uv(Vector2(cos(TAU * i / rund), sin(TAU * i / rund)) * r)
			st.add_vertex(Vector3(cos(TAU * i / rund) * r, 0, sin(TAU * i / rund) * r))
	for j in ringe:
		for i in rund:
			var a: int = j * (rund + 1) + i
			for k in [a, a + 1, a + rund + 1, a + 1, a + rund + 2, a + rund + 1]:
				st.add_index(k)
	return st.commit()


static func ort(zeit: float) -> Vector2:
	return Zeit.hose_ort(zeit)


static func blitz(zeit: float) -> Vector2:
	for i in BLITZE.size():
		var alt: float = zeit - BLITZE[i].x
		if alt >= 0.0 and alt < 0.16:
			return Vector2(BLITZE[i].y * (1.0 - alt / 0.16), i * 13.7)
	return Vector2.ZERO


## Ringwelle des Zusammenbruchs: Halbmesser (m), Hoehe des Kranzes (m), Deckung 0..1
static func ring(zeit: float) -> Vector3:
	var s: float = zeit - Zeit.FAUST - 0.42
	if s <= 0.0:
		return Vector3.ZERO
	return Vector3(1.6 + 9.6 * (1.0 - exp(-1.35 * s)), 4.6 * (1.0 - exp(-7.0 * s)) * exp(-1.5 * s), smoothstep(0.0, 0.12, s) * (1.0 - smoothstep(0.75, 1.5, s)))


func stellen(zeit: float) -> void:
	var kraft: float = Zeit.kraft(zeit)
	var bruch: float = maxf(zeit - Zeit.FAUST, 0.0)
	var loest: float = smoothstep(0.25, 1.95, bruch)
	var tag: float = 1.0 - 0.85 * Zeit.dunkel(zeit)
	_schlauch.visible = zeit > STEHT_AB and bruch < 1.8
	_tropfen.visible = _schlauch.visible
	_strudel.visible = zeit > STEHT_AB and bruch < 1.4
	_licht.visible = _schlauch.visible
	for inst in _wolken:
		inst.visible = zeit > AB and loest < 1.0
	if zeit < AB or loest >= 1.0:
		return
	var wo: Vector2 = ort(zeit)
	var zug: Vector2 = (ort(zeit + 0.1) - ort(zeit - 0.1)) / 0.2
	var spiegel: float = _szene._wasser(wo.x, wo.y, zeit)
	var zuck: Vector2 = blitz(zeit)
	var stoff: ShaderMaterial = _schlauch.material_override
	# Das obere Ende haengt der Wolke nach, im Lauf staerker
	var neigt: Vector2 = NEIGT - zug * 0.35
	if _schlauch.visible:
		# Beide Trichter wachsen aufeinander zu und verbinden sich; nach FAUST schnuert er sich in MITTE ab
		var da: float = clampf((kraft - SICHTBAR.x) / (SICHTBAR.y - SICHTBAR.x), 0.0, 1.0)
		var spitzen: Vector2 = Vector2((MITTE + 1.0) * sqrt(da), lerpf(HOCH, MITTE - 1.0, smoothstep(0.0, 1.0, da)))
		var naht: float = smoothstep(SICHTBAR.y - 0.06, SICHTBAR.y + 0.20, kraft)
		var frei: float = maxf(bruch - 0.10, 0.0)
		var sturz: float = 0.5 * FALL * frei * frei
		if bruch > 0.0:
			spitzen = Vector2(RISS_HOCH - sturz, RISS_HOCH + 0.5 * ZUG * frei * frei)
			naht = 1.0 - smoothstep(0.0, 0.24, bruch)
		var gischt: float = smoothstep(STEHT_AB, STEHT_AB + 0.55, zeit) * lerpf(0.32, 1.0, smoothstep(0.0, 0.7, kraft)) * (1.0 - smoothstep(0.05, 0.55, bruch))
		# Am Floss wird die Gischt duenner, sonst verschwindet es kurz vor dem Riss darin
		gischt *= 1.0 - 0.5 * smoothstep(Zeit.RISS - 0.95, Zeit.RISS - 0.45, zeit) * (1.0 - smoothstep(Zeit.RISS + 0.5, Zeit.RISS + 1.1, zeit))
		var lauf: float = minf(bruch, 1.6)
		_schlauch.position = Vector3(wo.x + neigt.x * 0.4, spiegel + HOCH * 0.5, wo.y + neigt.y * 0.4)
		var werte: Dictionary = {"fuss": Vector3(wo.x, spiegel, wo.y), "neigt": neigt, "kraft": kraft, "spitzen": spitzen, "naht": naht, "sturz": sturz,
			"phase": fposmod(DREHT * (zeit - bruch + lauf - lauf * lauf / 3.2), TAU * 20.0), "gischt": gischt, "krone": ring(zeit), "tag": tag,
			"fenster": smoothstep(Zeit.RISS - 0.95, Zeit.RISS - 0.45, zeit) * (1.0 - smoothstep(0.0, 0.25, bruch)), "blitz": zuck.x, "blitz_art": zuck.y}
		for k in werte:
			stoff.set_shader_parameter(k, werte[k])
	for inst in _wolken:
		inst.position = Vector3(wo.x + neigt.x, 0.0, wo.y + neigt.y)
		for paar in [["kraft", kraft], ["loest", loest], ["blitz", zuck.x], ["phase", WOLKE_DREHT * zeit]]:
			inst.material_override.set_shader_parameter(paar[0], paar[1])
	if _strudel.visible:
		var da: float = smoothstep(STEHT_AB, STEHT_AB + 0.35, zeit) * (1.0 - smoothstep(0.5, 1.4, bruch))
		var leer: Vector4 = Vector4(0, 0, 0.001, 0)
		_szene._teile["strand_sturm"]._spiegel(_strudel, wo, STRUDEL * 4.4, zeit)
		stoff = _strudel.material_override
		stoff.set_shader_parameter("wirbel", [Vector4(wo.x, wo.y, STRUDEL * lerpf(0.36, 1.0, smoothstep(0.0, 0.8, kraft)), DREHT * zeit), leer, leer])
		stoff.set_shader_parameter("stand", [Vector4(0.06 * kraft * da, da, 0.30 * kraft * da, -1.0), Vector4(0, 0, 0, -1), Vector4(0, 0, 0, -1)])
		stoff.set_shader_parameter("fein", 2.2)
		stoff.set_shader_parameter("hell", lerpf(0.5, 1.0, tag))
	_licht.position = Vector3(wo.x, 3.0, wo.y)
	_licht.light_energy = 1.2 * kraft * (1.0 - smoothstep(0.0, 0.5, bruch)) + 9.0 * zuck.x
	if _tropfen.visible:
		_tropfen_stellen(zeit, wo, spiegel, kraft, bruch)


static func _zufall(i: int, k: float) -> float:
	return fposmod(sin(i * 12.9898 + k * 78.233) * 43758.5453, 1.0)


## Tropfen werden am Fuss hochgerissen, kreisen und fliegen nach aussen weg; beim Zusammenbruch fallen sie in Bogen aus dem Schlauch.
func _tropfen_stellen(zeit: float, wo: Vector2, spiegel: float, kraft: float, bruch: float) -> void:
	var jetzt: float = zeit - bruch
	for i in TROPFEN:
		var lebt: float = lerpf(0.7, 1.5, _zufall(i, 0.5))
		var takt: float = jetzt / lebt + _zufall(i, 0.7)
		var u: float = fposmod(takt, 1.0)
		var nr: int = i + TROPFEN * int(floor(takt))
		var d: float = lerpf(1.6, 3.4, _zufall(nr, 1.0)) * lerpf(0.4, 1.0, kraft) + (1.5 + 3.5 * _zufall(nr, 2.0)) * u
		var w: float = TAU * _zufall(nr, 3.0) - 1.1 * DREHT * jetzt + 1.2 * u
		var steigt: float = lerpf(2.5, 11.0, pow(_zufall(nr, 4.0), 2.0)) * kraft
		var h: float = steigt * 4.0 * u * (1.0 - u) * 0.8
		var raus: Vector3 = Vector3(cos(w), 0.0, sin(w))
		var hier: Vector3 = Vector3(wo.x, spiegel + h, wo.y) + raus * d
		var lauf: Vector3 = Vector3(sin(w), 0.0, -cos(w)) * 2.6 * d + raus * 3.0 + Vector3.UP * steigt * 3.2 * (1.0 - 2.0 * u) / lebt
		var g: float = lerpf(0.016, 0.055, pow(_zufall(nr, 5.0), 2.5)) * kraft + 0.0001
		var deckt: float = 0.7 * (1.0 - u * u)
		if bruch > 0.0:
			# jeder zweite kommt aus der Hoehe des Schlauchs und loest sich erst, wenn der Riss dort ist
			var los: Vector3 = lauf * 0.45 + Vector3.UP * 1.5
			var s: float = bruch
			if i % 2 == 0:
				hier = Vector3(wo.x, spiegel + lerpf(1.0, 17.0, _zufall(nr, 6.0)), wo.y) + raus * lerpf(1.5, 3.2, _zufall(nr, 1.0))
				los = raus * lerpf(1.0, 6.0, _zufall(nr, 7.0)) + Vector3(sin(w), 0.0, -cos(w)) * 3.0 + Vector3.UP * 2.0
				s = maxf(bruch - 0.12 - 0.25 * _zufall(nr, 8.0), 0.0)
				deckt = 0.8 * smoothstep(0.0, 0.1, s)
				g = lerpf(0.018, 0.060, pow(_zufall(nr, 5.0), 2.0))
			hier += los * s + Vector3.DOWN * 4.9 * s * s
			lauf = los + Vector3.DOWN * 9.8 * s
			deckt *= smoothstep(spiegel - 0.3, spiegel + 0.1, hier.y)
		var vorn: Vector3 = lauf.normalized()
		var quer: Vector3 = vorn.cross(Vector3.UP if absf(vorn.y) < 0.98 else Vector3.RIGHT).normalized()
		_tropfen.multimesh.set_instance_transform(i, Transform3D(Basis(vorn, quer.cross(vorn), quer).scaled_local(Vector3.ONE * g), hier))
		_tropfen.multimesh.set_instance_custom_data(i, Color(1.6 if bruch <= 0.0 else 3.0, deckt, 0.06, 0.7))
