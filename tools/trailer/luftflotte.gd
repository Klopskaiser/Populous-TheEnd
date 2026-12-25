extends RefCounted

## Trailer, Einstellung 5: die Luftschiffe der Harpie mit voller Besatzung (sechs Leute wie im Spiel). Alles haengt nur an der
## Bildzeit. Die Flotte steht im Ursprung und sieht nach +z, vorbei ziehen Wolken und Kamera (einstellung_5.gd).

const Figuren: GDScript = preload("res://tools/trailer/figuren.gd")
const GROSS: float = 1.25
const DECK: float = 0.60
## Mitte des Korbbodens ueber dem Schiffsursprung liegt bei DECK * GROSS. Orte: Paare neben und hinter der Harpie.
const SCHIFFE: Array[Vector3] = [
	Vector3(4.3, -1.45, -3.8), Vector3(-4.2, -1.15, -2.6),
	Vector3(6.2, -0.95, -15.2), Vector3(-6.0, -2.1, -14.0),
	Vector3(4.6, -2.0, -25.5), Vector3(-7.2, 0.5, -24.6),
	Vector3(6.4, -1.1, -36.2), Vector3(-5.6, -1.5, -35.8),
	Vector3(5.0, -0.2, -46.5), Vector3(-7.0, -0.6, -47.5),
]
## Plaetze (x, z) in Schiffsmassen: Techniker hinten an der Maschine, Feuerkrieger am Bug.
const PLAETZE: Array = [
	["feuerkrieger", Vector2(0.36, 1.12), 0.10], ["krieger", Vector2(-0.38, 0.70), -0.12],
	["krieger", Vector2(0.40, 0.27), 0.32], ["feuerkrieger", Vector2(-0.36, -0.18), -0.35],
	["brave", Vector2(0.36, -0.62), 0.45], ["techniker", Vector2(-0.34, -1.06), -0.75],
]
const HAUT: Array[Color] = [Color(1, 1, 1), Color(0.86, 0.80, 0.76), Color(1.10, 1.08, 1.06), Color(0.70, 0.62, 0.58), Color(0.94, 0.90, 0.84), Color(0.60, 0.52, 0.48)]
const HAAR: Array[Color] = [Color(1, 1, 1), Color(0.45, 0.42, 0.42), Color(1.9, 1.6, 1.2), Color(1.5, 0.95, 0.7), Color(0.7, 0.66, 0.62)]

## In der Nahaufnahme sind sie noch unter dem Bild; auf den Schrei hin steigen sie auf (s), zuerst hinten tiefer als vorn (Anteil
## je Meter), dann schliessen sie auf.
const STEIGT: Vector2 = Vector2(6.3, 9.0)
const TREPPE: float = 0.26
const GLEICHAUF: Vector2 = Vector2(9.8, 13.2)
## Stammesfarbe der Schurze: Rot wie die Ballons.
const STAMM: Color = Color(0.52, 0.045, 0.030)

## Das letzte Schiff (ausserhalb der Liste) deckt am Schluss das Bild ab, dahinter wechselt die Szene (uebergang.py). Es faehrt aussen
## neben der Kolonne und bleibt langsam zurueck: Ballonmitte bei NAH_ORT, wenn die Zeit NAH_ZEIT ist, NAH_FALL in m/s.
const NAH_ORT: Vector3 = Vector3(14.62, 0.645, -20.45)
const NAH_ZEIT: float = 15.72
const NAH_FALL: float = 4.9
const NAH_BALLON: Vector3 = Vector3(0.0, 3.17, 0.0)

## Beginn des Jubels (s): die Mannschaft antwortet auf den Schrei.
var jubel: float = 7.0
var _schiffe: Array = []
var _leute: Array = []
var _rauch: Array = []


func aufstellen(buehne: Node, stoff: Callable) -> void:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 41
	var schiff: Node3D = Figuren.laden("trailer/modelle/airship_near.glb")
	for mi: MeshInstance3D in schiff.find_children("*", "MeshInstance3D", true, false):
		for i in mi.mesh.get_surface_count():
			var mat: BaseMaterial3D = mi.mesh.surface_get_material(i)
			if mat.resource_name == "laterne":
				mat.emission_energy_multiplier = 3.2
			elif mat.resource_name == "ballon":
				mat.metallic_specular = 0.12
				mat.roughness = 0.9
				mat.backlight_enabled = true
				mat.backlight = Color(0.16, 0.05, 0.05)
	var vorlagen: Dictionary = {}
	for art in ["brave", "krieger", "feuerkrieger", "techniker"]:
		vorlagen[art] = Figuren.laden("nah/%s.glb" % art)
		Figuren.stufen(vorlagen[art])
	for i in SCHIFFE.size() + 1:
		var nah: bool = i == SCHIFFE.size()
		if nah:
			rng = RandomNumberGenerator.new()
			rng.seed = 77
		var s: Node3D = schiff.duplicate()
		buehne.add_child(s)
		_schiffe.append({"knoten": s, "ort": NAH_ORT if nah else SCHIFFE[i], "eigen": rng.randf() * TAU, "teile": {}, "nah": nah})
		for n in ["Flywheel", "Pulley", "Propeller", "Piston", "ConRod"]:
			_schiffe[i]["teile"][n] = s.find_child(n, true, false)
		_wimpel(s, stoff, i)
		# Laternenlicht auf Deck, nur bei den Schiffen, die man nah sieht.
		if i < 6:
			for x in [0.6, -0.6]:
				var licht: OmniLight3D = OmniLight3D.new()
				licht.light_color = Color(1.0, 0.60, 0.26)
				licht.light_energy = 0.75
				licht.omni_range = 2.6
				licht.light_specular = 0.2
				s.add_child(licht)
				licht.position = Vector3(x, 1.62, 1.30)
		for p in PLAETZE:
			_mann(s, vorlagen[p[0]], p, rng)
		for k in 24:
			var mat: ShaderMaterial = stoff.call("ballen", {"eigen": k * 1.7 + i * 5.1, "weich": 0.5, "hell": Color(0.62, 0.50, 0.66), "dunkel": Color(0.20, 0.13, 0.30)})
			var quad: MeshInstance3D = MeshInstance3D.new()
			quad.mesh = QuadMesh.new()
			quad.material_override = mat
			quad.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			quad.extra_cull_margin = 4.0
			buehne.add_child(quad)
			_rauch.append([quad, i, k / 24.0])
		if nah:                                         # sein Schatten soll nicht auf die Kolonne fallen
			for mi: GeometryInstance3D in s.find_children("*", "GeometryInstance3D", true, false):
				mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	schiff.free()
	for art in vorlagen:
		vorlagen[art].free()


## Nur das nahe Schiff zeigen; die anderen werfen weiter ihre Schatten.
func nur_nah() -> void:
	for i in SCHIFFE.size():
		for mi: GeometryInstance3D in _schiffe[i]["knoten"].find_children("*", "GeometryInstance3D", true, false):
			if mi.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF:
				mi.visible = false
			else:
				mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
	for r in _rauch:
		if r[1] < SCHIFFE.size():
			r[0].visible = false


## Mitte des nahen Ballons zu dieser Zeit.
func nah_mitte(zeit: float) -> Vector3:
	return _wiegt(_schiffe[SCHIFFE.size()], zeit) * NAH_BALLON


func _wimpel(s: Node3D, stoff: Callable, i: int) -> void:
	for lage in [[Vector3(0.80, 1.26, -1.40), 0.95, 0.24], [Vector3(-0.80, 1.26, -1.40), 0.95, 0.24], [Vector3(0.0, 3.62, -1.62), 1.35, 0.30]]:
		var st: SurfaceTool = SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		const T: int = 18
		for q in T + 1:
			var a: float = float(q) / T
			for r in 2:
				st.set_uv(Vector2(a, r))
				st.set_normal(Vector3.RIGHT)
				st.add_vertex(Vector3(0, (r - 0.5) * lage[2] * (1.0 - 0.72 * a), -a * lage[1]))
		for q in T:
			for w in [0, 1, 2, 1, 3, 2]:
				st.add_index(q * 2 + w)
		var inst: MeshInstance3D = MeshInstance3D.new()
		inst.mesh = st.commit()
		inst.material_override = stoff.call("wimpel", {"eigen": i * 1.9 + lage[0].x * 3.0})
		inst.extra_cull_margin = 1.0
		s.add_child(inst)
		inst.position = lage[0] + Vector3(0, 0.55 if lage[0].x != 0.0 else 0.0, 0)
		if i == SCHIFFE.size() and lage[0].x == 0.0:        # nur das nahe Schiff: dort sieht man, dass der Heckwimpel einen Mast braucht
			var mast: CylinderMesh = CylinderMesh.new()
			mast.top_radius = 0.018
			mast.bottom_radius = 0.018
			mast.height = 0.42
			var holz: StandardMaterial3D = StandardMaterial3D.new()
			holz.albedo_color = Color(0.13, 0.075, 0.045)
			holz.roughness = 0.9
			var stange: MeshInstance3D = MeshInstance3D.new()
			stange.mesh = mast
			stange.material_override = holz
			s.add_child(stange)
			stange.position = Vector3(0, 3.60, -1.62)


func _mann(schiff: Node3D, vorlage: Node3D, platz: Array, rng: RandomNumberGenerator) -> void:
	var figur: Node3D = vorlage.duplicate()
	schiff.add_child(figur)
	var gross: float = rng.randf_range(0.95, 1.04) / GROSS
	var breit: float = gross * rng.randf_range(0.97, 1.06)
	var dreh: float = platz[2] + rng.randf_range(-0.15, 0.15)
	figur.transform = Transform3D(Basis(Vector3.UP, dreh).scaled(Vector3(breit, gross, breit)), Vector3(platz[1].x + rng.randf_range(-0.03, 0.03), DECK, platz[1].y + rng.randf_range(-0.04, 0.04)))
	var haut: Color = HAUT[rng.randi_range(0, HAUT.size() - 1)]
	var haar: Color = HAAR[rng.randi_range(0, HAAR.size() - 1)]
	for mi: MeshInstance3D in figur.find_children("*", "MeshInstance3D", true, false):
		mi.extra_cull_margin = 1.0
		for i in mi.mesh.get_surface_count():
			var mat: BaseMaterial3D = mi.mesh.surface_get_material(i) as BaseMaterial3D
			if mat == null or not (mat.resource_name in ["nah_haut", "nah_haar", "nah_stamm"]):
				continue
			var eigen: BaseMaterial3D = mat.duplicate()
			var ton: Color = haut if mat.resource_name == "nah_haut" else haar
			if mat.resource_name == "nah_stamm":
				eigen.albedo_color = STAMM
				mi.set_surface_override_material(i, eigen)
				continue
			eigen.albedo_color = Color(mat.albedo_color.r * ton.r, mat.albedo_color.g * ton.g, mat.albedo_color.b * ton.b)
			mi.set_surface_override_material(i, eigen)
	var knochen: Skeleton3D = Figuren.skelett(figur)
	var grund: Array[Quaternion] = []
	for i in knochen.get_bone_count():
		grund.append(knochen.get_bone_pose_rotation(i))
	var spieler: AnimationPlayer = Figuren.spieler(figur)
	spieler.play("stand")
	spieler.pause()
	_leute.append({"spieler": spieler, "knochen": knochen, "grund": grund, "art": platz[0], "dreh": dreh, "eigen": rng.randf() * 40.0, "spaet": rng.randf_range(0.0, 0.45) + 0.012 * absf(schiff.get_index()),
		"takt": rng.randf_range(1.25, 1.6), "links": rng.randf() < 0.25 and platz[0] != "krieger" and platz[0] != "techniker"})


## Heben und Wiegen eines Schiffs.
func _wiegt(s: Dictionary, zeit: float) -> Transform3D:
	var e: float = s["eigen"]
	if s["nah"]:
		var neigt: Basis = Basis.from_euler(Vector3(0.012 * sin(zeit * 0.9 + e), 0.0, 0.015 * sin(zeit * 1.1 + e))).scaled(Vector3.ONE * GROSS)
		return Transform3D(neigt, s["ort"] + Vector3(0.0, 0.04 * sin(zeit * 1.2 + e), -NAH_FALL * (zeit - NAH_ZEIT)) - neigt * NAH_BALLON)
	var weit: float = -s["ort"].z
	var unten: float = 1.0 - smoothstep(STEIGT.x + weit * 0.012, STEIGT.y + weit * 0.012, zeit)
	var treppe: float = maxf(weit - 6.0, 0.0) * TREPPE * (1.0 - smoothstep(GLEICHAUF.x, GLEICHAUF.y, zeit))
	var ort: Vector3 = s["ort"] + Vector3(signf(s["ort"].x) * unten * 2.5, -unten * (7.0 + 0.42 * weit) - treppe, -3.0 * unten - 5.0 * smoothstep(9.4, 12.2, zeit)) + Vector3(0.10 * sin(zeit * 0.7 + e * 2.0), 0.16 * sin(zeit * 1.2 + e), 0.22 * sin(zeit * 0.45 + e * 3.0))
	var lage: Basis = Basis.from_euler(Vector3(0.018 * sin(zeit * 0.9 + e), 0.02 * sin(zeit * 0.5 + e), 0.022 * sin(zeit * 1.1 + e * 1.4)))
	return Transform3D(lage.scaled(Vector3.ONE * GROSS), ort)


func stellen(zeit: float, wind: float) -> void:
	for s in _schiffe:
		s["knoten"].transform = _wiegt(s, zeit)
		# Kurbeltrieb wie im Spiel (tools/fahrzeuge/LIESMICH.md)
		var t: float = fposmod(zeit * 10.0 + s["eigen"], TAU)
		var teile: Dictionary = s["teile"]
		teile["Flywheel"].rotation.x = t
		teile["Pulley"].rotation.x = t
		teile["Propeller"].rotation.z = 2.0 * t
		teile["Piston"].position.z = -1.57 - (0.05 * (1.0 - cos(t)) + 0.17 - sqrt(0.17 * 0.17 - pow(0.05 * sin(t), 2.0)))
		teile["ConRod"].position = Vector3(-0.20, 0.95 - 0.05 * sin(t), -1.79 + 0.05 * cos(t))
		teile["ConRod"].rotation.x = -asin(0.05 * sin(t) / 0.17)
	for r in _rauch:
		var a: float = fposmod(r[2] + zeit * 0.42, 1.0)
		var wann: float = zeit - a / 0.42
		var schlot: Vector3 = _wiegt(_schiffe[r[1]], wann) * Vector3(0.18, 1.98, -1.64)
		var e: float = r[2] * 40.0 + r[1]
		r[0].position = schlot + Vector3(0.35 * a * sin(e * 3.0), 0.9 * a + 0.25 * a * sin(e), -a / 0.42 * wind * 0.36)
		var g: float = 0.34 + 2.4 * pow(a, 0.7)
		r[0].scale = Vector3(g * 1.35, g, 1.0)
		r[0].material_override.set_shader_parameter("kraft", 0.80 * smoothstep(0.0, 0.06, a) * pow(1.0 - a, 1.4))
	for l in _leute:
		_mann_stellen(l, zeit)


func _mann_stellen(l: Dictionary, zeit: float) -> void:
	var k: Skeleton3D = l["knochen"]
	for i in l["grund"].size():
		k.set_bone_pose_rotation(i, l["grund"][i])
	var sp: AnimationPlayer = l["spieler"]
	sp.play("stand")
	sp.seek(0.0, true)
	sp.pause()
	var e: float = l["eigen"]
	var t: float = zeit - jubel - l["spaet"]
	# Vor dem Schrei halten sie sich fest und sehen nach vorn, danach recken sie die Faust oder die Waffe.
	var an: float = smoothstep(0.0, 0.28, t)
	var stoss: float = an * (0.72 + 0.28 * sin(t * TAU * l["takt"] * 0.62 + e))
	var schwankt: float = 0.03 * sin(zeit * 1.1 + e)
	_drehen(k, "spine", schwankt, 0.03 * sin(zeit * 0.9 + e) - 0.06 * an, 0.03 * sin(zeit * 0.7 + e * 2.0))
	_drehen(k, "neck", -l["dreh"] * 0.35 + 0.10 * sin(zeit * 0.5 + e), -0.05 * an, 0.0)
	_drehen(k, "head", -l["dreh"] * 0.45 + 0.14 * sin(zeit * 0.62 + e * 1.3), -0.14 * stoss, 0.05 * sin(zeit * 0.43 + e))
	var seite: String = ".L" if l["links"] else ".R"
	var aussen: float = 1.0 if l["links"] else -1.0
	var arm: float = (0.40 + 0.60 * stoss) * an
	_richten(k, "upper_arm" + seite, Vector3(aussen * 0.42, 0.90, 0.22), arm)
	_richten(k, "forearm" + seite, Vector3(aussen * (0.10 + 0.16 * sin(e)), 1.0, 0.18), arm * 0.95)
	_richten(k, "hand" + seite, Vector3(aussen * 0.05, 1.0, 0.10), arm * 0.8)
	# der andere Arm am Gelaender
	var fest: String = ".R" if l["links"] else ".L"
	_richten(k, "upper_arm" + fest, Vector3(-aussen * 0.42, -0.85, 0.35), 0.75)
	_richten(k, "forearm" + fest, Vector3(-aussen * 0.25, -0.35, 0.90), 0.55)


## Zusatzdrehung auf die Haltung aus dem Clip; der Knochen laeuft entlang seiner y-Achse.
func _drehen(k: Skeleton3D, name: String, gier: float, nick: float, neig: float) -> void:
	var i: int = k.find_bone(name)
	k.set_bone_pose_rotation(i, k.get_bone_pose_rotation(i) * Quaternion(Vector3.UP, gier) * Quaternion(Vector3.RIGHT, nick) * Quaternion(Vector3.BACK, neig))


## Dreht einen Knochen auf dem kuerzesten Weg in Richtung `ziel` (Raum des Skeletts), anteil 0..1.
func _richten(k: Skeleton3D, name: String, ziel: Vector3, anteil: float) -> void:
	if anteil <= 0.001:
		return
	var i: int = k.find_bone(name)
	var jetzt: Quaternion = k.get_bone_global_pose(i).basis.get_rotation_quaternion()
	var weg: Quaternion = Quaternion(jetzt * Vector3.UP, ziel.normalized())
	var eltern: Quaternion = k.get_bone_global_pose(k.get_bone_parent(i)).basis.get_rotation_quaternion()
	k.set_bone_pose_rotation(i, eltern.inverse() * Quaternion.IDENTITY.slerp(weg, anteil) * jetzt)
