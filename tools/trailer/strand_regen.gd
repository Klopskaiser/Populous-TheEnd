extends RefCounted

## Trailer Nr. 7, zweiter Teil: Wasser rund um die Wasserhose. Eine Schicht auf der Bucht (strand_regen_wasser: Kielwasser der Wirbel,
## Spiegelbild der Hose, Ringwelle, Ringe der Tropfen), Gischtballen (strand_regen_gischt) und der Regen nach dem Zusammenbruch
## (strand_regen). strand_sturm.gd stellt; Zeiten aus strand_zeit.gd, Ringwelle aus wasserhose.gd.

const Zeit: GDScript = preload("res://tools/trailer/strand_zeit.gd")
const Hose: GDScript = preload("res://tools/trailer/wasserhose.gd")
## Kielwasser: Punkte je Bahn, Abstand (s)
const PUNKTE: int = 16
const SCHRITT: float = 0.14
## Gischt je Wirbel: alle x s ein Ballen, lebt y s
const FAHNE: int = 28
const FAHNE_T: float = 0.022
const FAHNE_LEBT: float = 0.60
## Dunst ueber der Stelle des Zusammenbruchs
const DUNST: int = 34
const REGEN: int = 1500

var _szene: SceneTree = null
var _sturm: RefCounted = null
var _wasser: MeshInstance3D = null
var _gischt: MultiMeshInstance3D = null
var _regen: MultiMeshInstance3D = null


func aufstellen(szene: SceneTree, sturm: RefCounted) -> void:
	_szene = szene
	_sturm = sturm
	var netz: PlaneMesh = PlaneMesh.new()
	netz.size = Vector2(54, 56)
	netz.subdivide_width = 200
	netz.subdivide_depth = 200
	var strand: RefCounted = szene._teile.get("strand")
	var karten: Dictionary = {"rausch": Hose.raumrauschen(), "oben": Hose.HOCH}
	if strand != null:
		karten["schaum"] = strand._bild("schaum")
		karten["nah"] = strand._karte(strand._nah, strand.N, strand.N, Image.FORMAT_RF)
		karten["fern"] = strand._karte(strand._fern, strand.N, strand.N, Image.FORMAT_RF)
	_wasser = szene._setzen(netz, szene._stoff("strand_regen_wasser", karten), Vector3(-25, 0, -20))
	_wasser.material_override.render_priority = 4
	_wasser.custom_aabb = AABB(Vector3(-30, -3, -30), Vector3(60, 8, 60))
	_gischt = _schwarm(3 * FAHNE + DUNST, "strand_regen_gischt", 8)
	_regen = _schwarm(REGEN, "strand_regen", 10)
	for i in REGEN:
		_regen.multimesh.set_instance_transform(i, Transform3D())
		_regen.multimesh.set_instance_custom_data(i, Color(_zufall(i, 1.0), _zufall(i, 2.0), _zufall(i, 3.0), _zufall(i, 4.0)))


func _schwarm(anzahl: int, stoff: String, rang: int) -> MultiMeshInstance3D:
	var quad: QuadMesh = QuadMesh.new()
	quad.size = Vector2(2, 2)
	var mm: MultiMesh = MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = quad
	mm.instance_count = anzahl
	var inst: MultiMeshInstance3D = MultiMeshInstance3D.new()
	inst.multimesh = mm
	inst.material_override = _szene._stoff(stoff)
	inst.material_override.render_priority = rang
	inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	inst.custom_aabb = AABB(Vector3(-60, -5, -60), Vector3(120, 40, 120))
	_szene._buehne.add_child(inst)
	return inst


static func _zufall(i: int, k: float) -> float:
	return fposmod(sin(i * 12.9898 + k * 78.233) * 43758.5453, 1.0)


func stellen(zeit: float) -> void:
	var tag: float = 1.0 - 0.85 * Zeit.dunkel(zeit)
	_wasser.visible = zeit > Zeit.HINAUS
	_gischt.visible = zeit > Zeit.HINAUS
	_regen.visible = zeit > Zeit.FAUST
	if not _wasser.visible:
		return
	_wasser_stellen(zeit, tag)
	_gischt_stellen(zeit, tag)
	_regen.material_override.set_shader_parameter("tag", tag)


func _wasser_stellen(zeit: float, tag: float) -> void:
	var stoff: ShaderMaterial = _wasser.material_override
	var spur: float = 1.0 - smoothstep(_sturm.ANKUNFT + 0.8, _sturm.ANKUNFT + 1.8, zeit)
	stoff.set_shader_parameter("spur", spur)
	if spur > 0.0:
		var weg: Array[Vector4] = []
		for i in 3:
			for k in PUNKTE:
				var wann: float = maxf(minf(zeit, _sturm.ANKUNFT + 0.1) - k * SCHRITT, Zeit.HINAUS)
				var p: Vector2 = _sturm.wirbel_ort(i, wann)
				weg.append(Vector4(p.x, p.y, zeit - wann, (_sturm.wirbel_halb(i, wann) * 0.55 + (0.12 + 0.28 * _sturm.hinaus(wann)) * (zeit - wann)) * smoothstep(Zeit.HINAUS, Zeit.HINAUS + 0.35, wann)))
		stoff.set_shader_parameter("weg", weg)
	var wo: Vector2 = Zeit.hose_ort(zeit)
	var kraft: float = Zeit.kraft(zeit)
	var bruch: float = zeit - Zeit.FAUST
	var krone: Vector3 = Hose.ring(zeit)
	stoff.set_shader_parameter("fuss", Vector3(wo.x, 0.0, wo.y))
	stoff.set_shader_parameter("neigt", Hose.NEIGT)
	var steht: Vector2 = Vector2(40.0, 0.0)
	if bruch >= 0.0 or kraft <= Hose.SICHTBAR.y:
		steht = Vector2(Hose.MITTE * smoothstep(Hose.SICHTBAR.x, Hose.SICHTBAR.y, kraft), Hose.HOCH)
	stoff.set_shader_parameter("spitzen", steht)
	stoff.set_shader_parameter("dick", lerpf(0.4, 2.6, kraft) * smoothstep(Hose.SICHTBAR.x, Hose.SICHTBAR.x + 0.05, kraft) * (1.0 - smoothstep(0.1, 0.8, bruch)))
	stoff.set_shader_parameter("krone", krone)
	stoff.set_shader_parameter("teppich", smoothstep(0.5, 0.8, bruch) * (1.0 - 0.75 * smoothstep(1.0, 2.6, bruch)))
	stoff.set_shader_parameter("regen", smoothstep(17.7, 18.2, zeit) * (1.0 - smoothstep(18.6, 19.5, zeit)))
	stoff.set_shader_parameter("tag", tag)


func _gischt_stellen(zeit: float, tag: float) -> void:
	for i in 3:
		for k in FAHNE:
			var nr: int = int(floor(zeit / FAHNE_T)) - k
			var geboren: float = nr * FAHNE_T
			var s: float = zeit - geboren
			var ort: Vector3 = Vector3(0, -50, 0)
			var g: float = 0.001
			var art: Color = Color(0, 0, 0, 0)
			if geboren > Zeit.HINAUS + 0.05 and geboren < _sturm.ANKUNFT + 0.1 and s < FAHNE_LEBT:
				var z: int = nr * 3 + i
				var p: Vector2 = _sturm.wirbel_ort(i, geboren)
				var v: Vector2 = (_sturm.wirbel_ort(i, geboren + 0.02) - _sturm.wirbel_ort(i, geboren - 0.02)) / 0.04
				var schnell: float = smoothstep(2.0, 18.0, v.length())
				var u: float = s / FAHNE_LEBT
				p += v * 0.10 * s + Vector2(_zufall(z, 1.0) - 0.5, _zufall(z, 2.0) - 0.5) * 0.8 * schnell
				ort = Vector3(p.x, 0.05 + schnell * (4.4 * s - 6.5 * s * s) * lerpf(0.3, 1.3, _zufall(z, 3.0)), p.y)
				g = lerpf(0.05, 0.42, schnell) * lerpf(0.6, 1.3, _zufall(z, 6.0)) * (0.5 + 1.1 * u) * lerpf(0.6, 1.4, _sturm.hinaus(geboren))
				art = Color(schnell * smoothstep(Zeit.HINAUS + 0.7, Zeit.HINAUS + 1.1, geboren) * smoothstep(0.0, 0.05, s) * (1.0 - u * u), 4.0 + _zufall(z, 4.0), TAU * _zufall(z, 5.0) + 2.0 * s, lerpf(0.6, 1.0, tag))
			_gischt.multimesh.set_instance_transform(i * FAHNE + k, Transform3D(Basis().scaled(Vector3.ONE * g), ort))
			_gischt.multimesh.set_instance_custom_data(i * FAHNE + k, art)
	# Nach dem Aufschlag: Dunst, der nach aussen treibt und niedersinkt
	var wo: Vector2 = Zeit.hose_ort(zeit)
	for i in DUNST:
		var s: float = zeit - Zeit.FAUST - 0.45 - 0.35 * _zufall(i, 1.0)
		var u: float = s / lerpf(1.3, 2.3, _zufall(i, 2.0))
		var ort: Vector3 = Vector3(0, -50, 0)
		var art: Color = Color(0, 0, 0, 0)
		var g: float = 0.001
		if u > 0.0 and u < 1.0:
			var w: float = TAU * (i + 0.6 * _zufall(i, 3.0)) / DUNST - 0.35 * s
			var d: float = lerpf(0.5, 4.0, _zufall(i, 4.0)) + 6.5 * _zufall(i, 5.0) * (1.0 - exp(-1.1 * s))
			ort = Vector3(wo.x + cos(w) * d, 0.8 + lerpf(0.5, 4.5, _zufall(i, 6.0)) * (1.0 - exp(-4.0 * s)) * (1.0 - 0.75 * u), wo.y + sin(w) * d)
			g = lerpf(1.3, 2.6, _zufall(i, 7.0)) * (0.6 + 0.9 * u)
			art = Color(0.42 * smoothstep(0.0, 0.18, s) * (1.0 - u) * (1.0 - 0.5 * u), _zufall(i, 8.0), TAU * _zufall(i, 9.0) + 0.3 * s, lerpf(0.65, 1.0, tag))
		_gischt.multimesh.set_instance_transform(3 * FAHNE + i, Transform3D(Basis().scaled(Vector3.ONE * g), ort))
		_gischt.multimesh.set_instance_custom_data(3 * FAHNE + i, art)
