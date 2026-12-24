class_name WorldNebeltal extends RefCounted

## Nebeltal (campaign I, mission 3, user spec 2026-12-23): a quiet wooded valley between two
## arms of hills. The village ground lies in the middle beside a pond. The hills leave two
## ways through: a pass in the north-west and the broad valley mouth in the south-east. The
## patrol's trail comes over the pass, bends around the village past the old totem on its
## knoll and leaves through the mouth to the signal fire. Laid out like the planet of the
## campaign menu (DiscPlanet, look "nebeltal").
##
## A mission world, not a skirmish map. The places the mission works with: sites().

const MAP_ID: String = "nebeltal"

const LAND: float = 6.4
const HILLS: float = 1.2
const DETAIL: float = 0.35

## The arms of hills: too steep to climb everywhere, their crest rises and falls.
const RING_R: float = 86.0
const RING_HEIGHT: float = 15.0
const RING_SLOPE: float = 1.75
const RING_HALF: float = RING_HEIGHT / RING_SLOPE + 1.5
## Half width of the two ways through (metres to each side of the axis).
const PASS_HALF: float = 8.0
const MOUTH_HALF: float = 24.0

const VILLAGE: Vector2 = Vector2(-16.0, 22.0)      # from the centre
const VILLAGE_R: float = 30.0
const POND: Vector2 = Vector2(-48.0, 52.0)
const POND_R: float = 11.0
const TOTEM: Vector2 = Vector2(8.0, -50.0)
const TOTEM_R: float = 6.0
const TOTEM_HEIGHT: float = LAND + 2.2
const TOTEM_FOOT: float = 9.0                      # the knoll runs out over this many metres
const SIGNAL: Vector2 = Vector2(90.0, 66.0)

## The trail of the patrol as places of sites(), from the pass to the signal fire.
const TRAIL: Array[StringName] = [&"pass", &"rest_1", &"bend", &"rest_2", &"rest_3", &"mouth", &"signal"]


static func _centre(td: TerrainData) -> Vector2:
	return Vector2(float(td.size), float(td.size)) * 0.5


## The named places as cells: village (where she arrives), circle (her reincarnation site),
## entry (where the patrol comes from), the places of TRAIL with the three rests, totem,
## mirror (level ground behind the totem, seen from the trail), pond.
static func sites(td: TerrainData) -> Dictionary:
	var c: Vector2 = _centre(td)
	var out: Dictionary = {
		"village": c + VILLAGE,
		"circle": c + VILLAGE + Vector2(2.0, 13.0),
		"entry": c + pass_dir() * (RING_R + 28.0),
		"pass": c + pass_dir() * RING_R,
		"rest_1": c + Vector2(-34.0, -50.0),
		"bend": c + Vector2(8.0, -36.0),
		"rest_2": c + Vector2(36.0, -38.0),
		"rest_3": c + Vector2(62.0, 10.0),
		"mouth": c + mouth_dir() * RING_R,
		"signal": c + SIGNAL,
		"totem": c + TOTEM,
		"mirror": c + TOTEM + Vector2(0.0, -14.0),
		"pond": c + POND,
	}
	var cells: Dictionary = {}
	for key in out:
		var p: Vector2 = out[key]
		cells[key] = Vector2i(int(round(p.x)), int(round(p.y)))
	return cells


## From the centre to the pass (north-west) and to the valley mouth (south-east).
static func pass_dir() -> Vector2:
	return Vector2(-0.70, -0.714).normalized()


static func mouth_dir() -> Vector2:
	return Vector2(0.80, 0.60)


static func _noise(p_seed: int, freq: float) -> FastNoiseLite:
	var n: FastNoiseLite = FastNoiseLite.new()
	n.seed = p_seed
	n.noise_type = FastNoiseLite.TYPE_SIMPLEX
	n.frequency = freq
	return n


static func generate(td: TerrainData, p_seed: int) -> void:
	var hills: FastNoiseLite = _noise(p_seed + 7, 0.016)
	var detail: FastNoiseLite = _noise(p_seed + 29, 0.06)
	var c: Vector2 = _centre(td)
	var village: Vector2 = c + VILLAGE
	var totem: Vector2 = c + TOTEM
	var pond: Vector2 = c + POND
	var s: Dictionary = sites(td)
	# Level ground: [centre, radius].
	var level: Array = [
		[village, VILLAGE_R], [Vector2(s["rest_1"]), 6.0], [Vector2(s["rest_2"]), 6.0],
		[Vector2(s["rest_3"]), 6.0], [Vector2(s["signal"]), 8.0], [Vector2(s["mirror"]), 9.0],
	]
	var pass_angle: float = pass_dir().angle()
	var mouth_angle: float = mouth_dir().angle()
	for vz in range(td.verts):
		for vx in range(td.verts):
			var p: Vector2 = Vector2(float(vx), float(vz))
			var rough: float = detail.get_noise_2d(p.x, p.y)
			var h: float = LAND + hills.get_noise_2d(p.x, p.y) * HILLS + rough * DETAIL
			for entry in level:
				var ld: float = p.distance_to(entry[0])
				var lr: float = float(entry[1])
				if ld < lr + 7.0:
					h = lerpf(h, LAND, 1.0 - smoothstep(lr, lr + 7.0, ld))
			# The totem's knoll, climbed from every side.
			var td_dist: float = p.distance_to(totem)
			if td_dist < TOTEM_R + TOTEM_FOOT:
				h = lerpf(TOTEM_HEIGHT, h, smoothstep(TOTEM_R, TOTEM_R + TOTEM_FOOT, td_dist))
			# The pond, with a flat shore.
			var pd: float = p.distance_to(pond) + rough * 3.0
			if pd < POND_R + 7.0:
				h = lerpf(TerrainData.SEA_LEVEL - 1.2, h, smoothstep(POND_R - 5.0, POND_R + 7.0, pd))
			# The two arms of hills, swaying around the valley.
			var ang: float = (p - c).angle()
			var sway: float = 3.0 * sin(ang * 3.0 + 0.8) + 1.5 * sin(ang * 7.0 + 2.1)
			var off_pass: float = absf(angle_difference(ang, pass_angle)) * RING_R - PASS_HALF
			var off_mouth: float = absf(angle_difference(ang, mouth_angle)) * RING_R - MOUTH_HALF
			var off: float = minf(off_pass, off_mouth)
			var ring: float = absf(p.distance_to(c) - RING_R - sway)
			if ring < RING_HALF + 3.0 and off > 0.0:
				var crest: float = 0.78 + 0.22 * sin(ang * 5.0 + 0.3) + rough * 0.10
				h += WorldDornwildnis.flank(ring, RING_HEIGHT * crest * smoothstep(0.0, 9.0, off),
					RING_SLOPE, 1.0, 0.8)
			td.heights[vz * td.verts + vx] = h
