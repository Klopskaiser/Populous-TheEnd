extends RefCounted

## Trailer, Einstellung 3 und 4: die Werwoelfin auf ihrem Fels, davor Reihen von Braves und Kriegern, die ihr zuhoeren.
## Alles haengt nur an der Bildzeit, jedes Bild ist fuer sich berechenbar.

const Figuren: GDScript = preload("res://tools/trailer/figuren.gd")
## Beginn der Rede im Clip (s), wie START in ton_bauen.py.
const REDE: float = 28.0
const WOELFIN: Vector2 = Vector2(0.0, -21.0)
const PODEST: float = 0.45
## Wann die Leute reagieren (s im Clip): in den Himmel sehen, zusammenzucken.
const HIMMEL: Vector2 = Vector2(37.7, 40.1)
const SCHRECK: Array[float] = [33.95, 43.1]
const HAUT: Array[Color] = [Color(1, 1, 1), Color(0.86, 0.80, 0.76), Color(1.10, 1.08, 1.06), Color(0.70, 0.62, 0.58), Color(0.94, 0.90, 0.84), Color(0.60, 0.52, 0.48)]
const HAAR: Array[Color] = [Color(1, 1, 1), Color(0.45, 0.42, 0.42), Color(1.9, 1.6, 1.2), Color(1.5, 0.95, 0.7), Color(0.7, 0.66, 0.62), Color(2.1, 2.0, 1.95)]

var _leute: Array = []
var _woelfin: Node3D = null
var _spieler: AnimationPlayer = null


func aufstellen(buehne: Node, boden: Callable, fels: Material) -> void:
	_podest(buehne, boden, fels)
	_woelfin = Figuren.laden("trailer/modelle/werewolf_speech.glb")
	buehne.add_child(_woelfin)
	Figuren.fell(_woelfin, 20)
	_woelfin.position = Vector3(WOELFIN.x, boden.call(WOELFIN.x, WOELFIN.y) + PODEST, WOELFIN.y)
	for mi: MeshInstance3D in _woelfin.find_children("*", "MeshInstance3D", true, false):
		mi.layers = 3
		mi.extra_cull_margin = 3.0
	_spieler = Figuren.spieler(_woelfin)
	_spieler.play("rede")
	_spieler.pause()
	# Aufhellung nur fuer sie: die Sonne steht hinter ihr.
	for l in [[Vector3(-2.6, 2.6, 4.2), Color(1.0, 0.93, 0.82), 2.6], [Vector3(3.0, 1.4, 3.0), Color(0.72, 0.84, 1.0), 0.8]]:
		var licht: OmniLight3D = OmniLight3D.new()
		licht.light_color = l[1]
		licht.light_energy = l[2]
		licht.omni_range = 10.0
		licht.light_cull_mask = 2
		licht.light_specular = 0.3
		buehne.add_child(licht)
		licht.position = _woelfin.position + l[0]
	var vorlagen: Dictionary = {}
	for art in ["brave", "krieger"]:
		vorlagen[art] = Figuren.laden("nah/%s.glb" % art)
		Figuren.stufen(vorlagen[art])
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 77
	for platz in _plaetze(rng):
		_stellen_hin(buehne, vorlagen[platz[0]], platz, boden, rng)
	for art in vorlagen:
		vorlagen[art].free()


## Art, Ort (x, z), Blickrichtung (Punkt, zu dem der Koerper steht).
func _plaetze(rng: RandomNumberGenerator) -> Array:
	var aus: Array = []
	for seite in [-1.0, 1.0]:
		# Spalier der Krieger an der Gasse, halb zur Woelfin gedreht
		for i in range(7):
			var z: float = 13.0 - i * 2.6
			var x: float = seite * (2.35 + 0.05 * rng.randf())
			aus.append(["krieger", Vector2(x, z), Vector2(-seite * 1.5, z - 3.2)])
		# Braves dahinter und im Halbkreis vor dem Fels
		for reihe in range(3):
			for i in range(5):
				var z: float = -4.6 - i * 2.35 - reihe * 0.35 + rng.randf_range(-0.25, 0.25)
				var x: float = seite * (1.75 + 0.10 * i + reihe * 1.15 + rng.randf_range(-0.16, 0.16))
				if i == 4:
					x += seite * 0.75
				aus.append(["brave", Vector2(x, z), WOELFIN])
		# Wachen neben ihr, sie sehen die Menge an
		aus.append(["krieger", Vector2(seite * 2.7, -22.6), Vector2(seite * 1.9, 0.0)])
		aus.append(["krieger", Vector2(seite * 4.1, -23.1), Vector2(seite * 3.0, 0.0)])
	# Zwei ganz vorn, ueber ihre Schultern sieht die Kamera am Ende.
	aus.append(["brave", Vector2(-1.02, -16.3), WOELFIN])
	aus.append(["krieger", Vector2(1.20, -16.5), WOELFIN])
	return aus


func _stellen_hin(buehne: Node, vorlage: Node3D, platz: Array, boden: Callable, rng: RandomNumberGenerator) -> void:
	var figur: Node3D = vorlage.duplicate()
	buehne.add_child(figur)
	var ort: Vector2 = platz[1]
	var hin: Vector2 = platz[2] - ort
	var gross: float = rng.randf_range(0.94, 1.05)
	var breit: float = gross * rng.randf_range(0.96, 1.07)
	var dreh: float = atan2(hin.x, hin.y) + rng.randf_range(-0.10, 0.10)
	figur.transform = Transform3D(Basis(Vector3.UP, dreh).scaled(Vector3(breit, gross, breit)), Vector3(ort.x, boden.call(ort.x, ort.y) - 0.01, ort.y))
	var haut: Color = HAUT[rng.randi_range(0, HAUT.size() - 1)]
	var haar: Color = HAAR[rng.randi_range(0, HAAR.size() - 1)]
	var kurz: bool = platz[0] == "brave" and rng.randf() < 0.30
	for mi: MeshInstance3D in figur.find_children("*", "MeshInstance3D", true, false):
		mi.extra_cull_margin = 1.0
		if mi.name == "Haar" and kurz:
			mi.visible = false
		for i in mi.mesh.get_surface_count():
			var mat: BaseMaterial3D = mi.mesh.surface_get_material(i) as BaseMaterial3D
			if mat == null or not (mat.resource_name in ["nah_haut", "nah_haar"]):
				continue
			var eigen: BaseMaterial3D = mat.duplicate()
			var ton: Color = haut if mat.resource_name == "nah_haut" else haar
			eigen.albedo_color = Color(mat.albedo_color.r * ton.r, mat.albedo_color.g * ton.g, mat.albedo_color.b * ton.b)
			mi.set_surface_override_material(i, eigen)
	var knochen: Skeleton3D = Figuren.skelett(figur)
	var idx: Array[int] = [knochen.find_bone("neck"), knochen.find_bone("head"), knochen.find_bone("spine")]
	# Grundhaltung vor dem ersten Clip merken: Knochen ohne eigene Spur setzt seek() nicht zurueck.
	var grund: Array = idx.map(func(i: int) -> Quaternion: return knochen.get_bone_pose_rotation(i))
	var kopf: float = rng.randf_range(0.95, 1.05)
	var spieler: AnimationPlayer = Figuren.spieler(figur)
	# Die meisten stehen nur da; im Idle fasst sich ein Brave an die Stirn.
	var clip: String = "idle" if rng.randf() < 0.18 and ort.y > -16.0 else "stand"
	spieler.play(clip)
	spieler.pause()
	# Wie weit der Kopf zur Woelfin muss, wenn der Koerper woanders hinsieht.
	var zu_ihr: Vector2 = WOELFIN - ort
	var gier: float = wrapf(atan2(zu_ihr.x, zu_ihr.y) - dreh, -PI, PI)
	_leute.append({"spieler": spieler, "clip": clip, "knochen": knochen, "tempo": rng.randf_range(0.42, 0.58), "ab": rng.randf() * 9.0, "eigen": rng.randf() * 50.0,
		"gier": clampf(gier, -1.05, 1.05) if ort.y > WOELFIN.y else 0.0, "spaet": rng.randf_range(0.0, 0.7), "kopf": kopf, "wache": ort.y < WOELFIN.y,
		"idx": idx, "grund": grund})


func _podest(buehne: Node, boden: Callable, fels: Material) -> void:
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(-1)
	var ringe: Array = []
	for k in range(4):
		var ring: Array[Vector3] = []
		for i in range(22):
			var w: float = TAU * i / 22.0
			var r: float = 1.42 + 0.20 * sin(w * 3.0 + 0.7) + 0.09 * sin(w * 7.0 + k)
			ring.append(Vector3(cos(w) * r * [1.16, 1.10, 1.0, 0.93][k], [-0.3, PODEST * 0.55, PODEST - 0.05, PODEST][k], sin(w) * r * [1.16, 1.10, 1.0, 0.93][k]))
		ringe.append(ring)
	for k in range(3):
		for i in range(22):
			var j: int = (i + 1) % 22
			for p in [ringe[k][i], ringe[k][j], ringe[k + 1][i], ringe[k][j], ringe[k + 1][j], ringe[k + 1][i]]:
				st.add_vertex(p)
	for i in range(22):
		for p in [Vector3(0, PODEST, 0), ringe[3][i], ringe[3][(i + 1) % 22]]:
			st.add_vertex(p)
	st.generate_normals()
	var inst: MeshInstance3D = MeshInstance3D.new()
	inst.mesh = st.commit()
	var mat: ShaderMaterial = fels.duplicate()
	mat.set_shader_parameter("moos", 0.38)
	mat.set_shader_parameter("dichte", 0.7)
	inst.material_override = mat
	buehne.add_child(inst)
	inst.position = Vector3(WOELFIN.x, boden.call(WOELFIN.x, WOELFIN.y), WOELFIN.y)


func stellen(zeit: float) -> void:
	_spieler.play("rede")
	_spieler.seek(clampf(zeit - REDE, 0.0, 25.5), true)
	_spieler.pause()
	for l in _leute:
		for k in range(3):
			l["knochen"].set_bone_pose_rotation(l["idx"][k], l["grund"][k])
		var s: AnimationPlayer = l["spieler"]
		s.play(l["clip"])
		s.seek(fposmod(zeit * l["tempo"] + l["ab"], s.get_animation(l["clip"]).length), true)
		s.pause()
		var e: float = l["eigen"]
		var t: float = zeit - l["spaet"]
		var hoch: float = smoothstep(HIMMEL.x, HIMMEL.x + 0.6, t) * (1.0 - smoothstep(HIMMEL.y, HIMMEL.y + 0.5, t)) * (0.0 if l["wache"] else 1.0)
		var ruck: float = 0.0
		for wann: float in SCHRECK:
			var seit: float = zeit - wann - l["spaet"] * 0.2
			ruck += smoothstep(0.0, 0.12, seit) * (1.0 - smoothstep(0.25, 1.2, seit)) * (0.3 if l["wache"] else 1.0)
		var blick: float = 0.10 * sin(zeit * 0.55 + e) + 0.06 * sin(zeit * 1.31 + e * 2.0) + l["gier"] * 0.85
		var nick: float = 0.05 * sin(zeit * 0.8 + e * 3.0) - 0.34 * hoch + 0.10 * ruck - (0.10 if not l["wache"] else 0.0)
		_drehen(l["knochen"], l["idx"][0], blick * 0.35, nick * 0.4, 0.0)
		_drehen(l["knochen"], l["idx"][1], blick * 0.65, nick * 0.6, 0.05 * sin(zeit * 0.43 + e))
		_drehen(l["knochen"], l["idx"][2], 0.05 * sin(zeit * 0.37 + e), 0.02 * sin(zeit * 1.5 + e) + 0.05 * ruck, 0.035 * sin(zeit * 0.31 + e * 1.7))
		l["knochen"].set_bone_pose_scale(l["idx"][1], Vector3.ONE * l["kopf"])


## Zusatzdrehung auf die Haltung aus dem Clip; der Knochen laeuft entlang seiner y-Achse.
func _drehen(knochen: Skeleton3D, i: int, gier: float, nick: float, neig: float) -> void:
	knochen.set_bone_pose_rotation(i, knochen.get_bone_pose_rotation(i) * Quaternion(Vector3.UP, gier) * Quaternion(Vector3.RIGHT, nick) * Quaternion(Vector3.BACK, neig))
