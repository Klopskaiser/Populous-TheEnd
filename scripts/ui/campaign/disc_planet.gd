class_name DiscPlanet extends Node3D

## One mission's world on the campaign's solar system map (user spec 2026-12-22): a disc
## floating in space, seen at a slant. It is a likeness, not the mission's real map: the
## big shapes of the world (a ridge, a river with fords, a stone circle), some trees and a
## few of the game's buildings. LOOKS holds one entry per world; a look nobody drew yet
## falls back to PLAIN.
##
## Everything is built once in build(); the disc then only turns (SolarSystemView).

const RADIUS: float = 6.0
const RINGS: int = 58
const SEGMENTS: int = 176
## How far down the rock below the disc reaches.
const DEPTH: float = 4.6
const TREE_TRIES: int = 2600
## The falling water: how deep it falls, and how far the rock stays behind it (disc radii).
const FALL_DEPTH: float = 2.3
const FALL_CLEARANCE: float = 0.02

const PLAIN: Dictionary = {
	"sea": true, "sand": Color(0.72, 0.62, 0.42), "low": Color(0.30, 0.42, 0.20), "high": Color(0.42, 0.52, 0.28),
	"rock": Color(0.40, 0.37, 0.34), "under": Color(0.34, 0.28, 0.24), "trees": "models/trees/tree.glb",
	"tree_count": 200, "tree_size": 0.42, "air": Color(0.35, 0.60, 1.0), "clouds": 0.42, "cloud_tint": Color(1, 1, 1),
	"pearl": Color(0.40, 0.55, 0.45),
}

## Per world only what differs from PLAIN.
const LOOKS: Dictionary = {
	&"dornwildnis": {
		"low": Color(0.13, 0.25, 0.12), "high": Color(0.24, 0.36, 0.16), "rock": Color(0.33, 0.31, 0.31),
		"tree_count": 620, "tree_size": 0.46, "air": Color(0.20, 0.72, 0.60), "clouds": 0.40,
		"cloud_tint": Color(0.80, 0.93, 0.88), "pearl": Color(0.20, 0.52, 0.30),
		"water_shallow": Color(0.14, 0.46, 0.42), "water_deep": Color(0.03, 0.20, 0.23),
	},
	&"spanwelt": {
		"sea": false, "low": Color(0.52, 0.42, 0.27), "high": Color(0.63, 0.53, 0.36), "sand": Color(0.60, 0.48, 0.30),
		"rock": Color(0.45, 0.36, 0.28), "under": Color(0.40, 0.30, 0.22), "tree_count": 46, "tree_size": 0.44,
		"air": Color(0.95, 0.68, 0.34), "clouds": 0.36, "cloud_tint": Color(0.95, 0.84, 0.66),
		"pearl": Color(0.78, 0.56, 0.30),
	},
	&"nebeltal": {
		"low": Color(0.20, 0.36, 0.20), "high": Color(0.36, 0.45, 0.34), "rock": Color(0.42, 0.43, 0.46),
		"tree_count": 520, "tree_size": 0.42, "air": Color(0.62, 0.78, 0.95), "clouds": 0.58,
		"cloud_tint": Color(0.92, 0.96, 1.0), "pearl": Color(0.62, 0.76, 0.84),
		"water_shallow": Color(0.22, 0.50, 0.58), "water_deep": Color(0.06, 0.22, 0.36),
	},
	&"furtwacht": {
		"low": Color(0.34, 0.47, 0.20), "high": Color(0.50, 0.55, 0.28), "tree_count": 170, "tree_size": 0.44,
		"trees": "models/trees/tree_leaf.glb", "air": Color(0.36, 0.62, 1.0), "clouds": 0.38,
		"pearl": Color(0.28, 0.52, 0.86),
		"water_shallow": Color(0.20, 0.56, 0.70), "water_deep": Color(0.05, 0.24, 0.48),
	},
	&"dornenwelt": {
		"sea": false, "low": Color(0.36, 0.36, 0.20), "high": Color(0.50, 0.45, 0.28), "sand": Color(0.66, 0.55, 0.36),
		"rock": Color(0.46, 0.44, 0.44), "tree_count": 640, "tree_size": 0.27, "trees": "models/decor/thorn_bush.glb",
		"air": Color(0.62, 0.45, 1.0), "clouds": 0.30, "cloud_tint": Color(0.93, 0.88, 1.0),
		"pearl": Color(0.60, 0.46, 0.86),
	},
	&"kahle_hoehe": {
		"sea": false, "low": Color(0.40, 0.40, 0.41), "high": Color(0.58, 0.57, 0.56), "sand": Color(0.42, 0.38, 0.33),
		"rock": Color(0.31, 0.31, 0.35), "under": Color(0.25, 0.25, 0.30), "tree_count": 0,
		"air": Color(0.70, 0.80, 1.0), "clouds": 0.40, "cloud_tint": Color(0.86, 0.90, 1.0),
		"pearl": Color(0.78, 0.80, 0.88),
	},
	# The first worlds of the other five campaigns (placeholders since 2026-12-23, a draft
	# after docs/kampagne/03_welten.md).
	&"perlgrund": {
		"sand": Color(0.86, 0.78, 0.56), "low": Color(0.42, 0.56, 0.28), "high": Color(0.60, 0.66, 0.36),
		"rock": Color(0.66, 0.58, 0.48), "under": Color(0.50, 0.44, 0.36), "tree_count": 90, "tree_size": 0.46,
		"trees": "models/trees/tree_palm.glb", "air": Color(0.40, 0.90, 1.0), "clouds": 0.30,
		"pearl": Color(0.90, 0.42, 0.48),
		"water_shallow": Color(0.35, 0.85, 0.85), "water_deep": Color(0.10, 0.52, 0.66),
	},
	&"glutpfad": {
		"sand": Color(0.50, 0.15, 0.04), "low": Color(0.12, 0.11, 0.12), "high": Color(0.23, 0.20, 0.20),
		"rock": Color(0.17, 0.15, 0.16), "under": Color(0.20, 0.12, 0.11), "tree_count": 0,
		"air": Color(1.0, 0.35, 0.12), "clouds": 0.30, "cloud_tint": Color(0.52, 0.42, 0.40),
		"pearl": Color(0.92, 0.34, 0.12),
		"water_shallow": Color(1.0, 0.46, 0.06), "water_deep": Color(0.85, 0.16, 0.02),
		"water_foam": Color(1.0, 0.80, 0.36),
	},
	&"stillwinkel": {
		"low": Color(0.32, 0.50, 0.25), "high": Color(0.56, 0.62, 0.36), "tree_count": 170, "tree_size": 0.46,
		"trees": "models/trees/tree_leaf.glb", "air": Color(1.0, 0.60, 0.90), "clouds": 0.36,
		"cloud_tint": Color(1.0, 0.93, 0.97), "pearl": Color(0.94, 0.56, 0.80),
		"water_shallow": Color(0.30, 0.66, 0.78), "water_deep": Color(0.10, 0.32, 0.56),
	},
	&"hochhorst": {
		"low": Color(0.44, 0.48, 0.30), "high": Color(0.62, 0.60, 0.44), "rock": Color(0.56, 0.52, 0.47),
		"tree_count": 60, "tree_size": 0.40, "air": Color(0.98, 0.88, 0.52), "clouds": 0.46,
		"pearl": Color(0.94, 0.80, 0.34),
		"water_shallow": Color(0.24, 0.58, 0.72), "water_deep": Color(0.06, 0.26, 0.50),
	},
	&"spiegelmoor": {
		"sand": Color(0.30, 0.26, 0.24), "low": Color(0.24, 0.27, 0.20), "high": Color(0.38, 0.36, 0.34),
		"rock": Color(0.32, 0.30, 0.34), "under": Color(0.24, 0.20, 0.26), "tree_count": 150, "tree_size": 0.44,
		"air": Color(0.70, 0.35, 1.0), "clouds": 0.52, "cloud_tint": Color(0.84, 0.72, 0.98),
		"pearl": Color(0.62, 0.38, 0.90),
		"water_shallow": Color(0.46, 0.40, 0.62), "water_deep": Color(0.20, 0.14, 0.34),
	},
	## The small rock a shaman stands on (ShamanStage).
	&"pedestal": {
		"sea": false, "low": Color(0.20, 0.26, 0.17), "high": Color(0.30, 0.34, 0.24), "sand": Color(0.30, 0.27, 0.24),
		"rock": Color(0.34, 0.33, 0.36), "under": Color(0.30, 0.28, 0.32), "air": Color(0.40, 0.55, 1.0),
	},
}

## Hochhorst: the middle platform, then the four that carry the moon totems.
const EYRIES: Array[Vector2] = [Vector2(0, 0), Vector2(-0.48, -0.26), Vector2(0.30, -0.50), Vector2(0.50, 0.24), Vector2(-0.20, 0.50)]
## Dornenwelt: the middle and radius of the ring of magic thorns, the three pits in it, the lookout.
const THORN_RING: Vector2 = Vector2(0.0, -0.40)
const THORN_RING_R: float = 0.37
const PITS: Array[Vector2] = [Vector2(0.06, -0.56), Vector2(0.22, -0.52), Vector2(0.17, -0.36)]
const LOOKOUT: Vector2 = Vector2(-0.04, 0.24)
## Kahle Höhe is drawn from the places of its real map (WorldKahleHoehe): metres per disc radius,
## heights of the hollow's ground, the high ground and the fortress.
const BARE_SCALE: float = 216.0
const BARE_LOW: float = 0.20
const BARE_HIGH: float = 1.10
const BARE_FORT: float = 1.72

var look_id: StringName = &""
var _look: Dictionary = {}
var _noise: FastNoiseLite = FastNoiseLite.new()
var _spin_root: Node3D = null


static func look_of(id: StringName) -> Dictionary:
	var out: Dictionary = PLAIN.duplicate()
	out.merge(LOOKS.get(id, {}), true)
	return out


static func pearl_color(id: StringName) -> Color:
	return look_of(id)["pearl"]


## Builds the whole world. `layer`: the render layer (SolarSystemView lights the locked
## worlds with a dimmer light on a layer of their own).
func build(id: StringName, layer: int) -> void:
	_begin(id)
	_build_ground()
	if bool(_look["sea"]):
		_build_water()
	_build_trees()
	_build_places()
	_build_sky()
	set_render_layer(layer)


## The floating rock a shaman stands on: flat on top at y = 0, `radius` metres wide.
func build_pedestal(radius: float) -> void:
	_begin(&"pedestal")
	_build_ground()
	scale = Vector3.ONE * radius / RADIUS


func _begin(id: StringName) -> void:
	look_id = id
	_look = look_of(id)
	_noise.seed = hash(String(id)) & 0xffff
	_noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	_noise.fractal_octaves = 4
	_spin_root = Node3D.new()
	add_child(_spin_root)


func set_render_layer(layer: int) -> void:
	for node in find_children("*", "VisualInstance3D", true, false):
		(node as VisualInstance3D).layers = layer


func set_spin(angle: float) -> void:
	if _spin_root != null:
		_spin_root.rotation.y = angle


# --- The shape of each world -------------------------------------------------------------

## 1 up to `inner`, 0 from `outer` on.
static func _bump(d: float, inner: float, outer: float) -> float:
	return 1.0 - smoothstep(inner, outer, d)


## Height over the water line in world units; `p` runs over the unit disc, x east, y south.
func height_at(p: Vector2) -> float:
	var n: float = _noise.get_noise_2dv(p * 130.0)
	var rough: float = _noise.get_noise_2dv(p * 420.0 + Vector2(900, 0))
	var r: float = p.length()
	var h: float = 0.30 + n * 0.14
	match look_id:
		&"pedestal":
			return rough * 0.35 * smoothstep(0.55, 0.95, r) - 0.5 * smoothstep(0.85, 1.0, r)
		&"dornwildnis":
			# The thorn ridge from the north-west to the south-east with its two passes.
			var along: float = p.dot(Vector2(0.707, 0.707))
			var across: float = p.dot(Vector2(0.707, -0.707))
			var ridge: float = _bump(absf(across + n * 0.05), 0.02, 0.15) * (1.05 + rough * 0.5)
			ridge *= smoothstep(0.03, 0.11, absf(along - 0.40)) * smoothstep(0.02, 0.09, absf(along + 0.38))
			h += maxf(ridge, 0.0)
			# The village on its terrace, the totem hill behind it.
			h = lerpf(h, 0.62, _bump(p.distance_to(Vector2(0.38, -0.38)), 0.18, 0.21))
			h += 0.42 * _bump(p.distance_to(Vector2(0.60, -0.54)), 0.02, 0.13)
			# The den: a horseshoe of rock in the south-west.
			var den: Vector2 = p - Vector2(-0.46, 0.46)
			if den.normalized().dot(Vector2(0.707, -0.707)) < 0.5:
				h += 0.55 * _bump(absf(den.length() - 0.13), 0.01, 0.05) * (1.0 + rough)
			h -= 0.45 * _bump(p.distance_to(Vector2(-0.12, -0.66)), 0.05, 0.14)
		&"spanwelt":
			# Terraced clearings around a pit.
			h = 0.34 + n * 0.10
			var pit: float = p.distance_to(Vector2(0.30, 0.22))
			h -= 0.55 * _bump(floorf(pit * 14.0) / 14.0, 0.05, 0.30)
			h += 0.75 * _bump(p.distance_to(Vector2(-0.52, -0.42)), 0.04, 0.26) * (1.0 + rough * 0.8)
			h += 0.35 * _bump(p.distance_to(Vector2(0.55, -0.55)), 0.05, 0.22)
		&"nebeltal":
			# A valley between two arms of hills, open to the south-east.
			var ring: float = _bump(absf(r - 0.56 + n * 0.10), 0.03, 0.22)
			var gap: float = smoothstep(0.25, 0.75, (p.normalized() - Vector2(0.80, 0.60)).length())
			h += ring * gap * (0.95 + rough * 0.7)
			h -= 0.12 * _bump(r, 0.10, 0.34)
		&"furtwacht":
			# The river from the mountain in the east to the western rim, two fords.
			var bed: float = absf(p.y - 0.06 * sin(p.x * 5.0) - n * 0.04)
			var ford: float = minf(absf(p.x + 0.42), absf(p.x - 0.10))
			var cut: float = _bump(bed, 0.06, 0.15) * lerpf(0.42, 1.0, smoothstep(0.03, 0.09, ford))
			cut *= 1.0 - smoothstep(0.46, 0.54, p.x)
			h -= cut * 0.75
			var chain: float = Vector2(maxf(0.62 - p.x, 0.0), p.y + 0.06).length() + n * 0.06
			h += 1.25 * _bump(chain, 0.03, 0.24) * (1.0 + rough * 0.7)
		&"dornenwelt":
			# Crags in the wilderness, the bald lookout, and the levelled field with its pits.
			h = 0.32 + n * 0.12 + 0.95 * smoothstep(0.20, 0.34, _noise.get_noise_2dv(p * 210.0 + Vector2(77, 13)))
			h = lerpf(h, 0.32, maxf(_bump(p.distance_to(THORN_RING), THORN_RING_R, THORN_RING_R + 0.06),
				_bump(p.distance_to(Vector2(-0.38, 0.55)), 0.10, 0.16)))
			h += 0.85 * _bump(p.distance_to(LOOKOUT) + rough * 0.04, 0.04, 0.15)
			for pit in PITS:
				h -= 0.42 * _bump(p.distance_to(pit), 0.02, 0.07)
		&"kahle_hoehe":
			return _bare_height(p, n, rough)
		&"perlgrund":
			# Sandbanks in a shallow sea, one larger island with the shrine.
			h = -0.24 + _noise.get_noise_2dv(p * 165.0 + Vector2(77, 13)) * 1.25
			h = maxf(h, lerpf(-0.45, 0.42 + n * 0.3, _bump(p.distance_to(Vector2(-0.10, 0.06)) + n * 0.10, 0.12, 0.30)))
		&"glutpfad":
			# Basalt plates, lava in the cracks between them, the shrine's hill in the north.
			var crack: float = absf(_noise.get_noise_2dv(p * 105.0 + Vector2(77, 13)))
			h = 0.40 + rough * 0.35 - 0.75 * _bump(crack, 0.02, 0.09)
			h += 1.05 * _bump(p.distance_to(Vector2(0.16, -0.48)) + rough * 0.04, 0.07, 0.30)
			h += 0.80 * _bump(p.distance_to(Vector2(-0.55, 0.12)), 0.02, 0.20) * (1.0 + rough)
		&"stillwinkel":
			# One small island with a sheltered hollow, rocks in the sea around it.
			h = lerpf(-0.45, 0.42 + n * 0.25, _bump(r + n * 0.16, 0.40, 0.58))
			h += 0.75 * _bump(p.distance_to(Vector2(-0.22, -0.26)), 0.03, 0.22) * (1.0 + rough)
			h += 0.95 * _bump(p.distance_to(Vector2(0.64, -0.36)), 0.02, 0.08)
			h += 0.85 * _bump(p.distance_to(Vector2(-0.60, 0.44)), 0.02, 0.07)
		&"hochhorst":
			# High platforms over the sea, a long ramp from the middle one to each other.
			h = -0.42 + n * 0.10
			for i in range(EYRIES.size()):
				var top: float = 1.15 if i == 0 else 0.85 + 0.12 * i
				h = maxf(h, lerpf(-0.42, top, _bump(p.distance_to(EYRIES[i]) + rough * 0.03, 0.17, 0.23)))
				var t: float = clampf(p.dot(EYRIES[i]) / maxf(EYRIES[i].length_squared(), 0.001), 0.0, 1.0)
				h = maxf(h, lerpf(-0.42, lerpf(1.15, top, t), _bump(p.distance_to(EYRIES[i] * t), 0.045, 0.075)))
		&"spiegelmoor":
			# Flat moor full of ponds.
			h = 0.20 + n * 0.10 - 0.55 * smoothstep(0.10, 0.24, _noise.get_noise_2dv(p * 210.0 + Vector2(77, 13)))
			h = lerpf(h, 0.34, _bump(p.distance_to(Vector2(0.06, -0.12)), 0.14, 0.22))
	if bool(_look["sea"]):
		# The land ends in a beach, the sea reaches to the rim.
		var coast: float = 0.86 + _noise.get_noise_2dv(p.normalized() * 60.0) * 0.10
		h = lerpf(h, -0.45, smoothstep(coast - 0.09, coast + 0.05, r))
	else:
		h += rough * 0.18 * smoothstep(0.86, 0.98, r) - 0.12 * smoothstep(0.92, 1.0, r)
	return h


## Kahle Höhe: the harpy's high ground with her fortress, the scarp, and the corner below it.
func _bare_height(p: Vector2, n: float, rough: float) -> float:
	var at: Vector2 = p * BARE_SCALE
	var above: float = WorldKahleHoehe.scarp_distance(at)
	var rise: float = smoothstep(-5.0, 5.0, above + rough * 6.0)
	# The serpentines come down a gentler slope.
	var bends: float = 1.0 - smoothstep(34.0, 46.0, absf(at.x - 95.0))
	if absf(at.y - 24.0) < 60.0:
		rise = lerpf(rise, 1.0 - smoothstep(-16.0, 62.0, at.y), bends)
	var h: float = lerpf(BARE_LOW, BARE_HIGH, rise) + n * 0.08 + rough * 0.06
	h += rough * 0.10 * smoothstep(0.86, 0.98, p.length()) - 0.12 * smoothstep(0.92, 1.0, p.length())
	# Crags on the bare rock, clear of everything else.
	var crag: float = smoothstep(0.33, 0.45, _noise.get_noise_2dv(p * 330.0 + Vector2(77, 13)))
	if crag > 0.0 and not WorldKahleHoehe._is_used(at, 6.0):
		h += 0.42 * crag * (1.0 + rough)
	if above < 12.0:   # the walls stand below the scarp only
		for wall in WorldKahleHoehe.WALLS:
			h += 0.40 * _bump(WorldKahleHoehe._line_distance(at, wall), 1.5, 7.0) * (1.0 + rough * 0.6)
		return h
	var fort: Vector2 = at - WorldKahleHoehe.FORT
	var top: float = _bump(fort.length() + rough * 3.0, WorldKahleHoehe.FORT_R, WorldKahleHoehe.FORT_R + 6.0)
	if fort.x < 0.0:
		# The ramp in the west, from the plateau's edge down to the road.
		var up: float = 1.0 - smoothstep(WorldKahleHoehe.FORT_R - 4.0, WorldKahleHoehe.FORT_R + WorldKahleHoehe.RAMP_LENGTH, -fort.x)
		top = lerpf(top, up, _bump(absf(fort.y), 6.0, 10.0))
	return lerpf(h, BARE_FORT + rough * 0.03, top)


func _ground_point(p: Vector2) -> Vector3:
	return Vector3(p.x * RADIUS, height_at(p), p.y * RADIUS)


func _ground_color(p: Vector2, h: float, up: float) -> Color:
	var tone: float = clampf(0.5 + _noise.get_noise_2dv(p * 260.0 + Vector2(0, 500)) * 0.9, 0.0, 1.0)
	var col: Color = (_look["low"] as Color).lerp(_look["high"], tone)
	if bool(_look["sea"]):
		col = (_look["sand"] as Color).lerp(col, smoothstep(0.04, 0.16, h))
		col = (_look["under"] as Color).lerp(col, smoothstep(-0.40, -0.12, h))
	elif look_id != &"pedestal":
		col = col.lerp(_look["sand"], 1.0 - smoothstep(-0.05, 0.12, h))
	if look_id == &"kahle_hoehe":   # withered grass below the scarp
		col = col.lerp(Color(0.40, 0.41, 0.25), (1.0 - smoothstep(0.30, 0.62, h)) * (0.45 + 0.55 * tone))
	return col.lerp(_look["rock"], 1.0 - smoothstep(0.66, 0.86, up))


func _build_ground() -> void:
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var step: float = 0.006
	# The upper side: rings from the middle to the rim, denser outside.
	for ring in range(RINGS + 1):
		var r: float = pow(float(ring) / RINGS, 0.86)
		for s in range(SEGMENTS + 1):
			var a: float = TAU * (s % SEGMENTS) / SEGMENTS
			var p: Vector2 = Vector2(cos(a), sin(a)) * r
			var h: float = height_at(p)
			var normal: Vector3 = Vector3(h - height_at(p + Vector2(step, 0)), step * RADIUS,
				h - height_at(p + Vector2(0, step))).normalized()
			st.set_color(_ground_color(p, h, normal.y).srgb_to_linear())
			st.set_normal(normal)
			st.add_vertex(Vector3(p.x * RADIUS, h, p.y * RADIUS))
	_quads(st, 0, RINGS)
	_build_underside(st, (RINGS + 1) * (SEGMENTS + 1))
	var mat: ShaderMaterial = ShaderMaterial.new()
	mat.shader = load("res://shaders/campaign_planet.gdshader")
	mat.set_shader_parameter("rim_tint", _look["air"])
	_add_mesh(st.commit(), mat)


## Below the disc: rock that narrows to ragged spikes.
func _build_underside(st: SurfaceTool, first: int) -> void:
	var under: Color = _look["under"]
	var levels: int = 16
	var row: int = SEGMENTS + 1
	var profile: PackedVector3Array = PackedVector3Array()
	for level in range(levels + 1):
		var t: float = float(level) / levels
		for s in range(row):
			var a: float = TAU * (s % SEGMENTS) / SEGMENTS
			var dir: Vector2 = Vector2(cos(a), sin(a))
			var wob: float = _noise.get_noise_3d(dir.x * 90.0, t * 120.0, dir.y * 90.0)
			var top: float = height_at(dir)
			if level == 0:
				profile.append(Vector3(dir.x * RADIUS, top, dir.y * RADIUS))
				continue
			var r: float = (1.0 - pow(t, 1.45)) * (1.0 + wob * 0.42 * sin(PI * minf(t * 1.3, 1.0)))
			# The ragged ends calm down towards the tip, where all segments meet.
			var y: float = lerpf(top, -DEPTH * (0.62 + 0.84 * absf(wob) * (1.0 - pow(t, 4.0)) + 0.22 * pow(t, 4.0)), pow(t, 0.80))
			if bool(_look["sea"]):
				r = _behind_fall(r, y)
			profile.append(Vector3(dir.x * r * RADIUS, y, dir.y * r * RADIUS))
	for level in range(levels + 1):
		for s in range(row):
			var here: Vector3 = profile[level * row + s]
			var left: Vector3 = profile[level * row + (s - 1 + SEGMENTS) % SEGMENTS]
			var right: Vector3 = profile[level * row + (s + 1) % SEGMENTS]
			var above: Vector3 = profile[maxi(level - 1, 0) * row + s]
			var below: Vector3 = profile[mini(level + 1, levels) * row + s]
			var normal: Vector3 = (right - left).cross(above - below).normalized()
			if normal.dot(Vector3(here.x, -1.0, here.z)) < 0.0:
				normal = -normal
			st.set_color(under.darkened(0.35 * float(level) / levels).srgb_to_linear())
			st.set_normal(normal if normal.length() > 0.1 else Vector3.DOWN)
			st.add_vertex(here)
	_quads(st, first, levels)


## Radius of the falling water at height `y`, in disc radii.
static func fall_radius(y: float) -> float:
	return 1.006 + 0.035 * sqrt(clampf(-y / FALL_DEPTH, 0.0, 1.0))


## Keeps a rock radius behind the falling water. A soft minimum: the bulges flatten before
## they reach the water instead of being cut off along a cylinder.
static func _behind_fall(r: float, y: float) -> float:
	const SOFT: float = 0.05
	var limit: float = fall_radius(y) - FALL_CLEARANCE
	return limit - SOFT * log(1.0 + exp((limit - r) / SOFT))


## Indices for `rows` bands of quads whose points start at `first`.
func _quads(st: SurfaceTool, first: int, rows: int) -> void:
	var row: int = SEGMENTS + 1
	for y in range(rows):
		for s in range(SEGMENTS):
			var a: int = first + y * row + s
			for i in [a, a + row, a + 1, a + 1, a + row, a + row + 1]:
				st.add_index(i)


func _add_mesh(mesh: Mesh, mat: Material, at: Vector3 = Vector3.ZERO, shadow: bool = true) -> MeshInstance3D:
	var inst: MeshInstance3D = MeshInstance3D.new()
	inst.mesh = mesh
	inst.material_override = mat
	inst.position = at
	if not shadow:
		inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_spin_root.add_child(inst)
	return inst


func _build_water() -> void:
	var shader: Shader = load("res://shaders/campaign_water.gdshader")
	var sea: ShaderMaterial = ShaderMaterial.new()
	sea.shader = shader
	var disc: CylinderMesh = CylinderMesh.new()
	disc.top_radius = RADIUS * 1.004
	disc.bottom_radius = RADIUS * 1.004
	disc.height = 0.02
	disc.radial_segments = 128
	disc.rings = 0
	disc.cap_bottom = false
	_add_mesh(disc, sea, Vector3(0, -0.01, 0), false)
	var curtain: ShaderMaterial = ShaderMaterial.new()
	curtain.shader = shader
	curtain.set_shader_parameter("fall", 1.0)
	for mat in [sea, curtain]:
		for key in ["shallow", "deep", "foam"]:
			if _look.has("water_" + key):
				mat.set_shader_parameter(key, _look["water_" + key])
	# The water runs over the rim: an open band, wider at the bottom.
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for level in range(9):
		var t: float = level / 8.0
		for s in range(SEGMENTS + 1):
			var a: float = TAU * s / SEGMENTS
			var r: float = RADIUS * fall_radius(-FALL_DEPTH * t)
			st.set_uv(Vector2(float(s) / SEGMENTS, t))
			st.set_normal(Vector3(cos(a), 0.2, sin(a)).normalized())
			st.add_vertex(Vector3(cos(a) * r, -FALL_DEPTH * t, sin(a) * r))
	_quads(st, 0, 8)
	_add_mesh(st.commit(), curtain, Vector3.ZERO, false)


# --- Trees, buildings, stones --------------------------------------------------------------

## Same numbers every time without touching the game's random stream.
func _pick(i: int, salt: int) -> float:
	return float(hash(Vector3i(i, salt, _noise.seed)) & 0xffffff) / float(0xffffff)


## The i-th random spot on the disc.
func _pick_spot(i: int, salt: int, reach: float) -> Vector2:
	return Vector2.from_angle(TAU * _pick(i, salt)) * sqrt(_pick(i, salt + 1)) * reach


func _tree_density(p: Vector2) -> float:
	var grove: float = smoothstep(-0.15, 0.25, _noise.get_noise_2dv(p * 180.0 + Vector2(300, 300)))
	match look_id:
		&"dornwildnis":
			return 0.35 + 0.65 * grove if p.distance_to(Vector2(0.38, -0.38)) > 0.24 else 0.0
		&"nebeltal":
			return 0.25 + 0.75 * grove if p.length() > 0.24 else 0.05
		&"furtwacht":
			for c in [Vector2(-0.43, -0.48), Vector2(0.30, -0.50), Vector2(-0.10, 0.54)]:
				if p.distance_to(c) < 0.16:
					return 0.0
			if p.x > 0.45 and absf(p.y + 0.06) < 0.24:
				return 0.0   # the mountain
			return grove if absf(p.y) > 0.22 else 0.10
		&"dornenwelt":
			# Hedges that wind through the wilderness; the ring itself is built by hand.
			if p.distance_to(THORN_RING) < THORN_RING_R + 0.06 or p.distance_to(LOOKOUT) < 0.15 \
					or p.distance_to(Vector2(-0.38, 0.55)) < 0.09:
				return 0.0
			return _bump(absf(_noise.get_noise_2dv(p * 230.0 + Vector2(300, 300))), 0.05, 0.13)
		&"stillwinkel":
			return 0.30 + 0.70 * grove if p.distance_to(Vector2(0.12, 0.12)) > 0.17 else 0.0
		&"spiegelmoor":
			return grove if p.distance_to(Vector2(0.06, -0.12)) > 0.20 else 0.0
	return grove


func _build_trees() -> void:
	var places: Array[Transform3D] = []
	var wanted: int = int(_look["tree_count"])
	for i in range(TREE_TRIES):
		if places.size() >= wanted:
			break
		var p: Vector2 = _pick_spot(i, 1, 0.93)
		if _pick(i, 3) > _tree_density(p):
			continue
		var h: float = height_at(p)
		if (bool(_look["sea"]) and h < 0.12) or absf(h - height_at(p + Vector2(0.02, 0.02))) > 0.14:
			continue
		var size: float = float(_look["tree_size"]) * lerpf(0.72, 1.25, _pick(i, 4))
		places.append(Transform3D(Basis(Vector3.UP, TAU * _pick(i, 5)).scaled(Vector3.ONE * size),
			Vector3(p.x * RADIUS, h - 0.01, p.y * RADIUS)))
	_scatter_trees(places)
	if look_id == &"spanwelt":
		_build_stumps()


## Many copies of one model, scaled so that its height is 1 before the placement.
## The trees of this world. A tree type with several looks (Balance.TREE_TYPE_PARAMS.variants)
## shows them all, one after the other.
func _scatter_trees(places: Array[Transform3D]) -> void:
	var model: String = String(_look["trees"])
	var models: Array = [model]
	for params in Balance.TREE_TYPE_PARAMS:
		if String(params.model) == model:
			models = params.get("variants", models)
	for k in range(models.size()):
		var share: Array[Transform3D] = []
		for i in range(k, places.size(), models.size()):
			share.append(places[i])
		_scatter(String(models[k]), share)


func _scatter(model: String, places: Array[Transform3D]) -> void:
	var scene: Node3D = AssetLibrary.instantiate_model(model)
	if scene == null:
		return
	var box: AABB = model_bounds(scene)
	var unit: float = 1.0 / maxf(box.size.y, 0.001)
	var to_unit: Transform3D = Transform3D(Basis.from_scale(Vector3.ONE * unit), Vector3(0, -box.position.y * unit, 0))
	for node in _meshes(scene):
		_add_copies(node.mesh, null, places, to_unit * _to_root(node, scene))
	scene.free()


func _add_copies(mesh: Mesh, mat: Material, places: Array[Transform3D],
		local: Transform3D = Transform3D.IDENTITY) -> void:
	var multi: MultiMesh = MultiMesh.new()
	multi.transform_format = MultiMesh.TRANSFORM_3D
	multi.mesh = mesh
	multi.instance_count = places.size()
	for i in range(places.size()):
		multi.set_instance_transform(i, places[i] * local)
	var inst: MultiMeshInstance3D = MultiMeshInstance3D.new()
	inst.multimesh = multi
	inst.material_override = mat
	_spin_root.add_child(inst)


func _build_stumps() -> void:
	var stump: CylinderMesh = CylinderMesh.new()
	stump.top_radius = 0.035
	stump.bottom_radius = 0.048
	stump.height = 0.07
	stump.radial_segments = 7
	stump.rings = 0
	var places: Array[Transform3D] = []
	for i in range(420):
		var p: Vector2 = _pick_spot(i, 21, 0.9)
		if p.distance_to(Vector2(0.30, 0.22)) > 0.27:
			places.append(Transform3D(Basis.IDENTITY, _ground_point(p) + Vector3(0, 0.02, 0)))
	_add_copies(stump, _plain_material(Color(0.72, 0.52, 0.32)), places)


static func _plain_material(tint: Color) -> StandardMaterial3D:
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.albedo_color = tint
	mat.roughness = 1.0
	return mat


## Places one of the game's models; `size` = its height in disc units.
func _place(model: String, p: Vector2, size: float, turn: float = 0.0) -> void:
	var node: Node3D = AssetLibrary.instantiate_model("models/buildings/%s.glb" % model)
	if node == null:
		return
	var box: AABB = model_bounds(node)
	TowerBallistaLook.mount(node)   # the Bolzenwerfer on the verstärkter Wachturm
	var unit: float = size / maxf(box.size.y, 0.001)
	var holder: Node3D = Node3D.new()
	holder.position = _ground_point(p) + Vector3(0, -box.position.y * unit - 0.02, 0)
	holder.rotation.y = turn
	holder.scale = Vector3.ONE * unit
	holder.add_child(node)
	_spin_root.add_child(holder)


func _build_places() -> void:
	match look_id:
		&"dornwildnis":
			_place("training_hall", Vector2(0.40, -0.42), 0.62, 0.6)
			_place("hut1", Vector2(0.28, -0.40), 0.38, 1.4)
			_place("hut1", Vector2(0.44, -0.28), 0.38, -0.5)
			_place("watchtower", Vector2(0.27, -0.27), 0.62, 0.7)
			_place("wood_depot", Vector2(0.18, 0.24), 0.34, 0.2)
			_totem(Vector2(0.60, -0.54), 0.72, Color(0.35, 0.95, 0.80))
		&"spanwelt":
			_place("sawmill", Vector2(-0.10, 0.06), 0.72, 0.5)
			_place("workshop", Vector2(-0.22, 0.44), 0.62, 2.0)
			_place("wood_depot", Vector2(0.06, -0.36), 0.42, 0.9)
			_place("wood_depot", Vector2(-0.52, 0.10), 0.42, 2.4)
			_place("wood_depot", Vector2(0.58, -0.10), 0.42, 0.1)
			_place("watchtower", Vector2(0.14, -0.62), 0.70)
			_place("watchtower", Vector2(0.10, 0.64), 0.70)
		&"nebeltal":
			_place("hut1", Vector2(-0.10, 0.04), 0.42, 0.4)
			_place("hut1", Vector2(0.06, -0.10), 0.42, 2.1)
			_place("hut2", Vector2(0.09, 0.10), 0.52, 4.0)
			_place("watchtower", Vector2(0.52, 0.34), 0.70)
			_place("warrior_camp", Vector2(0.62, 0.44), 0.55, 0.9)
		&"furtwacht":
			# Left base, right base with the hall of the plans, her camp, the woodcutter.
			_place("warrior_camp", Vector2(-0.43, -0.44), 0.72)
			_place("hut3", Vector2(-0.56, -0.54), 0.58, 0.8)
			_place("hut2", Vector2(-0.31, -0.58), 0.50, 2.2)
			_place("training_hall", Vector2(0.30, -0.50), 0.66)
			_place("hut1", Vector2(0.44, -0.54), 0.40, 2.6)
			_place("hut1", Vector2(-0.18, 0.52), 0.40, 3.0)
			_place("hut1", Vector2(0.02, 0.56), 0.40, 1.0)
			_place("wood_depot", Vector2(0.45, 0.40), 0.32, 0.6)
		&"dornenwelt":
			_thorn_ring()
			_place("warrior_camp", THORN_RING + Vector2(-0.14, -0.02), 0.52)
			_place("firewarrior_camp", THORN_RING + Vector2(-0.05, -0.17), 0.52, 0.5)
			for at in [Vector2(-0.24, -0.12), Vector2(-0.26, 0.09), Vector2(-0.13, 0.19)]:
				_place("hut3", THORN_RING + at, 0.44, at.x * 9.0)
			_place("watchtower", THORN_RING + Vector2(0.02, 0.29), 0.62)
			_place("watchtower", THORN_RING + Vector2(-0.31, 0.01), 0.62)
			for pit in PITS:
				_light_spot(_ground_point(pit) + Vector3(0, 0.18, 0), 0.9, Color(0.55, 0.80, 1.0), 0.9)
			# The overgrown village.
			_place("hut2", Vector2(-0.42, 0.52), 0.34, 0.6)
			_place("workshop", Vector2(-0.35, 0.57), 0.40, 2.2)
		&"kahle_hoehe":
			_bare_heights()
		&"perlgrund":
			_totem(Vector2(-0.10, 0.06), 0.95, Color(0.45, 0.95, 1.0))
			_place("hut1", Vector2(-0.22, 0.10), 0.38, 0.7)
			_place("hut1", Vector2(0.02, 0.14), 0.38, 2.6)
		&"glutpfad":
			_totem(Vector2(0.16, -0.48), 1.05, Color(1.0, 0.72, 0.25))
		&"stillwinkel":
			_place("hut2", Vector2(0.12, 0.08), 0.52, 0.8)
			_place("hut1", Vector2(0.20, 0.18), 0.40, 2.2)
			_place("hut1", Vector2(0.03, 0.18), 0.40, -0.6)
		&"hochhorst":
			_place("training_hall", EYRIES[0], 0.66, 0.4)
			for i in range(1, EYRIES.size()):
				_totem(EYRIES[i], 0.85, Color(0.80, 0.88, 1.0))
				_place("watchtower", EYRIES[i] + Vector2(0.10, 0.05).rotated(i * 1.7), 0.60)
		&"spiegelmoor":
			_totem(Vector2(0.06, -0.14), 0.95, Color(0.75, 0.40, 1.0))
			_place("hut1", Vector2(0.17, -0.06), 0.40, 1.2)
			_place("hut2", Vector2(-0.05, -0.04), 0.50, -0.7)


## A carved pillar with a light in it (the campaign's totems have no model of their own yet).
func _totem(p: Vector2, size: float, glow: Color) -> void:
	var stone: StandardMaterial3D = _plain_material(Color(0.36, 0.33, 0.34))
	var at: Vector3 = _ground_point(p)
	var y: float = 0.0
	for block_size in [Vector2(0.17, 0.34), Vector2(0.15, 0.27), Vector2(0.13, 0.23), Vector2(0.11, 0.16)]:
		var block: CylinderMesh = CylinderMesh.new()
		block.bottom_radius = size * block_size.x
		block.top_radius = block.bottom_radius * 0.82
		block.height = size * block_size.y
		block.radial_segments = 6
		block.rings = 0
		var inst: MeshInstance3D = _add_mesh(block, stone, at + Vector3(0, y + block.height * 0.5 - 0.03, 0))
		inst.rotation.y = y * 2.0
		y += block.height
	_light_spot(at + Vector3(0, size * 0.72, 0), size * 1.6, glow, 1.3)


## Two rows of magic thorns around the harpy's field, closed all round, with a violet shimmer.
func _thorn_ring() -> void:
	var places: Array[Transform3D] = []
	for row in range(2):
		for i in range(84):
			var a: float = TAU * (float(i) + 0.5 * row) / 84.0
			var p: Vector2 = THORN_RING + Vector2.from_angle(a) * (THORN_RING_R - 0.028 * row)
			var size: float = 0.30 * lerpf(0.85, 1.2, _pick(i, 41 + row))
			places.append(Transform3D(Basis(Vector3.UP, TAU * _pick(i, 43 + row)).scaled(Vector3.ONE * size),
				_ground_point(p) - Vector3(0, 0.01, 0)))
	_scatter("models/decor/magic_thorn_bush.glb", places)
	for i in range(16):
		var at: Vector2 = THORN_RING + Vector2.from_angle(TAU * i / 16.0) * (THORN_RING_R - 0.014)
		_light_spot(_ground_point(at) + Vector3(0, 0.22, 0), 1.1, Color(0.66, 0.32, 1.0), 0.55)


## Kahle Höhe: the harpy's fortress and its wood, the wagon with the stones on the road to it, the
## serpentines, and in the far corner the settlement, the clump of trees and the totem.
func _bare_heights() -> void:
	var fort: Vector2 = WorldKahleHoehe.FORT
	var spots: Dictionary = WorldKahleHoehe.FORT_SITES
	var models: Dictionary = {"hall": "training_hall", "barracks": "warrior_camp", "temple": "firewarrior_camp",
		"workshop": "workshop", "wharf": "airship_wharf", "hut_1": "hut3", "hut_3": "hut3", "hut_4": "hut3",
		"tower_1": "reinforced_watchtower", "tower_2": "reinforced_watchtower",
		"tower_3": "reinforced_watchtower", "tower_4": "reinforced_watchtower"}
	for key: String in models:
		var size: float = 0.62 if key.begins_with("tower") else 0.38 if key.begins_with("hut") else 0.44
		_place(models[key], (fort + (spots[key] as Vector2)) / BARE_SCALE, size, float(key.length()) * 1.3)
	_wood(fort + WorldKahleHoehe.WOOD, WorldKahleHoehe.WOOD_R, 34, 0.36, 51)
	_wood(WorldKahleHoehe.CLUMP, WorldKahleHoehe.CLUMP_R + 2.0, 11, 0.34, 55)
	var road: PackedVector2Array = PackedVector2Array(WorldKahleHoehe.ROAD)
	road.append(fort - Vector2(WorldKahleHoehe.FORT_R - 8.0, 0.0))
	_way(road, 4.6)
	var trail: PackedVector2Array = PackedVector2Array()
	for p in WorldKahleHoehe.TRAIL:
		trail.append(Vector2(p.x, p.z))
	_way(trail, 3.6)
	_stone_wagon(WorldKahleHoehe.ROAD[2].lerp(WorldKahleHoehe.ROAD[3], 0.5), WorldKahleHoehe.ROAD[3] - WorldKahleHoehe.ROAD[2])
	var hollow: Vector2 = WorldKahleHoehe.HOLLOW
	_place("reincarnation_site", (hollow + Vector2(3, -6)) / BARE_SCALE, 0.30)
	_place("hut2", (hollow + Vector2(-19, -10)) / BARE_SCALE, 0.38, 0.6)
	_place("hut1", (hollow + Vector2(22, -14)) / BARE_SCALE, 0.32, 2.4)
	_place("warrior_camp", (hollow + Vector2(0, 17)) / BARE_SCALE, 0.38, 3.0)
	for side in [Vector2(-20, 15), Vector2(20, 19)]:
		_place("forester", (hollow + side) / BARE_SCALE, 0.34, side.x)
		_wood(hollow + side * 1.45, 7.0, 6, 0.24, 59 + int(side.y))
	_totem(WorldKahleHoehe.TOTEM / BARE_SCALE, 0.85, Color(0.55, 0.75, 1.0))


## A small wood of `count` trees around `middle` (metres).
func _wood(middle: Vector2, reach: float, count: int, size: float, salt: int) -> void:
	var places: Array[Transform3D] = []
	for i in range(count):
		var p: Vector2 = (middle + _pick_spot(i, salt, reach)) / BARE_SCALE
		places.append(Transform3D(Basis(Vector3.UP, TAU * _pick(i, salt + 2)).scaled(
			Vector3.ONE * size * lerpf(0.75, 1.2, _pick(i, salt + 3))), _ground_point(p) - Vector3(0, 0.01, 0)))
	_scatter_trees(places)


## A beaten track that lies on the ground, `half` metres to either side of `points`.
func _way(points: PackedVector2Array, half: float) -> void:
	for cut in range(2):   # rounds the corners
		var round_points: PackedVector2Array = PackedVector2Array([points[0]])
		for i in range(1, points.size()):
			round_points.append(points[i - 1].lerp(points[i], 0.25))
			round_points.append(points[i - 1].lerp(points[i], 0.75))
		round_points.append(points[-1])
		points = round_points
	var line: PackedVector2Array = PackedVector2Array()
	for i in range(1, points.size()):
		var steps: int = maxi(int(points[i - 1].distance_to(points[i]) / 3.0), 1)
		for k in range(steps):
			line.append(points[i - 1].lerp(points[i], float(k) / steps))
	line.append(points[-1])
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in range(line.size()):
		var dir: Vector2 = (line[mini(i + 1, line.size() - 1)] - line[maxi(i - 1, 0)]).normalized()
		for side in range(-1, 2):
			var at: Vector3 = _ground_point((line[i] + dir.orthogonal() * half * side) / BARE_SCALE)
			st.set_color(Color(0.47, 0.40, 0.31).srgb_to_linear())
			st.set_normal(Vector3.UP)
			st.add_vertex(at + Vector3(0, 0.035 if side == 0 else 0.015, 0))
	for i in range(line.size() - 1):
		for side in range(2):
			var a: int = i * 3 + side
			for index in [a, a + 1, a + 3, a + 1, a + 4, a + 3]:
				st.add_index(index)
	var mat: ShaderMaterial = ShaderMaterial.new()
	mat.shader = load("res://shaders/campaign_planet.gdshader")
	mat.set_shader_parameter("rim_tint", _look["air"])
	_add_mesh(st.commit(), mat, Vector3.ZERO, false)


## The wagon on its way to the fortress, the moon stones shining on it.
func _stone_wagon(at: Vector2, front: Vector2) -> void:
	var holder: Node3D = Node3D.new()
	holder.position = _ground_point(at / BARE_SCALE) + Vector3(0, 0.09, 0)
	holder.rotation.y = -front.angle()
	_spin_root.add_child(holder)
	var bed: BoxMesh = BoxMesh.new()
	bed.size = Vector3(0.30, 0.06, 0.18)
	var wood: StandardMaterial3D = _plain_material(Color(0.42, 0.28, 0.17))
	var parts: Array = [[bed, Vector3.ZERO, wood]]
	for x in [-0.09, 0.09]:
		for z in [-0.10, 0.10]:
			var wheel: CylinderMesh = CylinderMesh.new()
			wheel.top_radius = 0.055
			wheel.bottom_radius = 0.055
			wheel.height = 0.025
			wheel.radial_segments = 10
			parts.append([wheel, Vector3(x, -0.03, z), wood])
	var stone: BoxMesh = BoxMesh.new()
	stone.size = Vector3(0.05, 0.13, 0.05)
	for x in [-0.08, 0.0, 0.08]:
		parts.append([stone, Vector3(x, 0.09, 0.0), _plain_material(Color(0.72, 0.82, 1.0))])
	for part in parts:
		var inst: MeshInstance3D = MeshInstance3D.new()
		inst.mesh = part[0]
		inst.position = part[1]
		inst.material_override = part[2]
		if part[0] is CylinderMesh:
			inst.rotation.x = PI * 0.5
		holder.add_child(inst)
	_light_spot(holder.position + Vector3(0, 0.12, 0), 0.9, Color(0.55, 0.78, 1.0), 1.0)


func _light_spot(at: Vector3, size: float, tint: Color, strength: float) -> void:
	_add_mesh(glow_quad(size), glow_material(tint, strength, 2.6), at, false)


## Clouds over the disc and the shimmer of air around it.
func _build_sky() -> void:
	var clouds: ShaderMaterial = ShaderMaterial.new()
	clouds.shader = load("res://shaders/campaign_clouds.gdshader")
	clouds.set_shader_parameter("tint", _look["cloud_tint"])
	clouds.set_shader_parameter("cover", _look["clouds"])
	var sheet: PlaneMesh = PlaneMesh.new()
	sheet.size = Vector2.ONE * RADIUS * 2.0
	var inst: MeshInstance3D = _add_mesh(sheet, clouds, Vector3(0, 0.85 if look_id == &"nebeltal" else 1.55, 0), false)
	inst.sorting_offset = 1.0
	var air: MeshInstance3D = MeshInstance3D.new()
	air.mesh = glow_quad(RADIUS * 3.5)
	var haze: ShaderMaterial = glow_material(_look["air"], 0.30, 1.7)
	haze.set_shader_parameter("push", RADIUS * 1.6)
	air.material_override = haze
	air.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	air.sorting_offset = -5.0
	add_child(air)


static func glow_quad(size: float) -> QuadMesh:
	var quad: QuadMesh = QuadMesh.new()
	quad.size = Vector2.ONE * size
	return quad


static func glow_material(tint: Color, strength: float, falloff: float, rays: float = 0.0) -> ShaderMaterial:
	var mat: ShaderMaterial = ShaderMaterial.new()
	mat.shader = load("res://shaders/campaign_glow.gdshader")
	mat.set_shader_parameter("tint", tint)
	mat.set_shader_parameter("strength", strength)
	mat.set_shader_parameter("falloff", falloff)
	mat.set_shader_parameter("rays", rays)
	return mat


# --- Model helpers -------------------------------------------------------------------------

static func _meshes(root: Node) -> Array[MeshInstance3D]:
	var out: Array[MeshInstance3D] = []
	if root is MeshInstance3D and (root as MeshInstance3D).mesh != null:
		out.append(root)
	for child in root.get_children():
		out.append_array(_meshes(child))
	return out


static func _to_root(node: Node3D, root: Node3D) -> Transform3D:
	var t: Transform3D = node.transform
	var n: Node = node
	while n != root and n.get_parent() is Node3D:
		n = n.get_parent()
		t = (n as Node3D).transform * t
	return t


static func model_bounds(root: Node3D) -> AABB:
	var out: AABB = AABB()
	var first: bool = true
	for node in _meshes(root):
		var box: AABB = _to_root(node, root) * node.mesh.get_aabb()
		out = box if first else out.merge(box)
		first = false
	return out
