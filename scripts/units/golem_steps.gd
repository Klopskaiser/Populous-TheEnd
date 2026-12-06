class_name GolemSteps

## SCHRITTE eines Golems (Nutzervorgabe 2026-12-05): jeder Aufsetzer eines Fusses im
## Gang (walk) und eines Fusses oder einer Hand im Krebsgang (crab_walk) spielt einen
## Schritt. Die Drehclips bleiben stumm.
##
## Wann ein Glied aufsetzt, wird AUS DEM CLIP SELBST gelesen statt als Zahl
## eingetragen: die Modelle werden immer wieder neu exportiert (golem_export.mjs),
## und die drei Golems setzen die Haende im Krebsgang verschieden (der Golem viermal
## je Durchlauf, Daemonen- und Genesisgolem trabend: Hand und Gegenfuss zugleich).
## Gemessen 2026-12-05: im Gang die Ferse bei 49 % und 99 % jedes Durchlaufs (alle
## drei), im Krebsgang die Fuesse bei 34 % und 84 %.
##
## Reine Rechnung ueber Animation + Skelett (Ruhepose und Hierarchie) — das Skelett
## wird dabei nicht angefasst. Das Ergebnis haengt nur am Modell und wird je
## Modelldatei und Clip einmal berechnet.

const FEET: Array[StringName] = [&"leftFoot", &"rightFoot"]
const HANDS: Array[StringName] = [&"leftHand", &"rightHand"]
## Abtastungen je Durchlauf.
const SAMPLES: int = 120
## Ein Glied setzt auf, wenn es unter diesen Anteil seines Hubs ueber dem tiefsten Punkt
## sinkt — nachdem es seit dem letzten Aufsetzer ueber ARM gestiegen war (sonst zaehlten
## kleine Wackler am Boden doppelt).
const TOUCH: float = 0.15
const ARM: float = 0.5
## Glieder mit weniger Hub (Skeletteinheiten) gehen in diesem Clip nicht.
const MIN_LIFT: float = 0.01
## Aufsetzer, die naeher beieinander liegen (Anteil des Durchlaufs), klingen als einer —
## im Trab setzen Hand und Gegenfuss zugleich auf.
const MERGE: float = 0.06

static var _cache: Dictionary = {}   # "<model>:<clip>" -> Array[Dictionary]


## Die Aufsetzer von `clip`: [{"phase": 0..1, "hand": bool}, ...], nach Phase sortiert.
## `hands` = auch die Haende zaehlen (Krebsgang). Leer ohne Clip oder Skelett.
static func contacts(cache_key: String, anim: AnimationPlayer, skeleton: Skeleton3D,
		clip: StringName, hands: bool) -> Array:
	var key: String = "%s:%s" % [cache_key, clip]
	if _cache.has(key):
		return _cache[key]
	var found: Array = []
	if anim != null and skeleton != null and anim.has_animation(clip):
		found = measure(anim.get_animation(clip), skeleton, hands)
	_cache[key] = found
	return found


static func measure(a: Animation, sk: Skeleton3D, hands: bool) -> Array:
	var limbs: Array[StringName] = FEET.duplicate()
	if hands:
		limbs.append_array(HANDS)
	var tracks: Dictionary = _bone_tracks(a, sk)
	var all: Array = []
	for limb in limbs:
		var bone: int = sk.find_bone(limb)
		if bone < 0:
			continue
		var ys: PackedFloat32Array = PackedFloat32Array()
		for s in range(SAMPLES):
			ys.append(_bone_height(a, sk, tracks, bone, a.length * float(s) / float(SAMPLES)))
		for phase in touchdowns(ys):
			all.append({"phase": phase, "hand": HANDS.has(limb)})
	all.sort_custom(func(x: Dictionary, y: Dictionary) -> bool: return x.phase < y.phase)
	return merge(all)


## Phasen (0..1), an denen die Hoehenkurve `ys` eines Durchlaufs (Schleife) aufsetzt.
static func touchdowns(ys: PackedFloat32Array) -> Array:
	var n: int = ys.size()
	if n < 2:
		return []
	var lo: float = ys[0]
	var hi: float = ys[0]
	for y in ys:
		lo = minf(lo, y)
		hi = maxf(hi, y)
	if hi - lo < MIN_LIFT:
		return []
	var touch: float = lo + TOUCH * (hi - lo)
	var arm: float = lo + ARM * (hi - lo)
	var out: Array = []
	# Two rounds: the first only settles whether the limb is up at the loop's start.
	var armed: bool = false
	for lap in range(2):
		for i in range(n):
			if ys[i] > arm:
				armed = true
			elif armed and ys[i] <= touch:
				armed = false
				if lap == 1:
					out.append(float(i) / float(n))
	out.sort()
	return out


## Fasst Aufsetzer zusammen, die naeher als MERGE beieinander liegen (auch ueber das
## Schleifenende hinweg); ein Fuss gewinnt gegen eine Hand.
static func merge(sorted: Array) -> Array:
	var out: Array = []
	for c in sorted:
		if not out.is_empty() and float(c.phase) - float(out[-1].phase) < MERGE:
			if not c.hand:
				out[-1] = c
			continue
		out.append(c)
	if out.size() > 1 and float(out[0].phase) + 1.0 - float(out[-1].phase) < MERGE:
		if out[0].hand and not out[-1].hand:
			out[0] = out[-1]
		out.remove_at(out.size() - 1)
	return out


## Ob die Wiedergabe von `from` nach `to` (Phasen 0..1, Schleife) ueber `phase` lief.
## `forward` = false: der Clip laeuft rueckwaerts (Krebsgang rueckwaerts).
static func crossed(from: float, to: float, phase: float, forward: bool) -> bool:
	if not forward:
		return crossed(1.0 - from, 1.0 - to, 1.0 - phase, true)
	if is_equal_approx(from, to):
		return false
	if to > from:
		return phase > from and phase <= to
	return phase > from or phase <= to   # ueber das Schleifenende


## Lautstaerke eines Schritts (linear 0..1) bei der Hoehe `height` in Metern.
static func volume(height: float) -> float:
	return clampf((height - Balance.GOLEM_STEP_SILENT_HEIGHT)
		/ (Balance.GOLEM_STEP_FULL_HEIGHT - Balance.GOLEM_STEP_SILENT_HEIGHT), 0.0, 1.0)


## Spurnummern je Knochen: {bone: [rotation, position, scale]} (-1 = keine Spur).
static func _bone_tracks(a: Animation, sk: Skeleton3D) -> Dictionary:
	var out: Dictionary = {}
	for t in range(a.get_track_count()):
		var path: NodePath = a.track_get_path(t)
		if path.get_subname_count() == 0:
			continue
		var bone: int = sk.find_bone(path.get_subname(0))
		if bone < 0:
			continue
		var slots: Array = out.get(bone, [-1, -1, -1])
		match a.track_get_type(t):
			Animation.TYPE_ROTATION_3D:
				slots[0] = t
			Animation.TYPE_POSITION_3D:
				slots[1] = t
			Animation.TYPE_SCALE_3D:
				slots[2] = t
		out[bone] = slots
	return out


## Hoehe des Knochens im Skelettraum zur Zeit `t`: die Kette zur Wurzel, jedes Glied aus
## seinen Spuren (oder seiner Ruhepose).
static func _bone_height(a: Animation, sk: Skeleton3D, tracks: Dictionary, bone: int, t: float) -> float:
	var xf: Transform3D = Transform3D.IDENTITY
	var b: int = bone
	while b >= 0:
		xf = _local_pose(a, sk, tracks, b, t) * xf
		b = sk.get_bone_parent(b)
	return xf.origin.y


static func _local_pose(a: Animation, sk: Skeleton3D, tracks: Dictionary, bone: int, t: float) -> Transform3D:
	var rest: Transform3D = sk.get_bone_rest(bone)
	var slots: Array = tracks.get(bone, [-1, -1, -1])
	var rot: Quaternion = a.rotation_track_interpolate(slots[0], t) if slots[0] >= 0 \
		else rest.basis.get_rotation_quaternion()
	var pos: Vector3 = a.position_track_interpolate(slots[1], t) if slots[1] >= 0 else rest.origin
	var scl: Vector3 = a.scale_track_interpolate(slots[2], t) if slots[2] >= 0 else rest.basis.get_scale()
	return Transform3D(Basis(rot) * Basis.from_scale(scl), pos)
