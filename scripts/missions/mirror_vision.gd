class_name MirrorVision extends Node3D

## What the old totem shows the werewolf (campaign I.3, 2026-12-23): herself in days to come,
## larger than life, lightning at her call and a whole army in ranks behind her. Figures
## only (CagedFigure), nothing of it is in the simulation; it goes on while a frozen
## cutscene pauses the world. The mission removes it with queue_free().

const RANKS: int = 7
const PER_RANK: int = 13
const FILE_GAP: float = 1.5
const RANK_GAP: float = 1.7
## Every third rank throws fire, the others carry swords.
const FIRE_RANK: int = 3
const SELF_SIZE: float = 1.7
const BOLT_INTERVAL: float = 0.8
const BOLT_TIME: float = 0.35
const GLOW: Color = Color(0.55, 0.62, 1.0)

var _td: TerrainData = null
var _at: Vector3 = Vector3.ZERO
var _back: Vector3 = Vector3.FORWARD
var _clock: float = 0.0
var _bolts: int = 0
var _beam: Node3D = null
var _beam_left: float = 0.0


## `at`: where the mirrored self stands. `back`: from there away from the onlooker; the army
## stands in that direction.
static func create(td: TerrainData, at: Vector3, back: Vector3, tint: Color) -> MirrorVision:
	var v: MirrorVision = MirrorVision.new()
	v.name = "MirrorVision"
	v.process_mode = Node.PROCESS_MODE_ALWAYS
	v._td = td
	v._at = at
	v._back = (back * Vector3(1.0, 0.0, 1.0)).normalized()
	v._place_figure(&"shaman_werewolf", &"cast", tint, at, Balance.SHAMAN_SPRITE_SCALE * SELF_SIZE, 0.0)
	for spot in v.army_spots():
		var fire: bool = int(spot["rank"]) % FIRE_RANK == FIRE_RANK - 1
		v._place_figure(&"firewarrior" if fire else &"warrior", &"idle", tint, spot["pos"], 1.0,
			float(spot["index"]) * 0.37)
	var light: OmniLight3D = OmniLight3D.new()
	light.light_color = GLOW
	light.light_energy = 3.0
	light.omni_range = 22.0
	light.position = at + Vector3.UP * 5.0
	v.add_child(light)
	return v


## Where the soldiers stand: {"pos", "rank", "index"}, in slightly curved ranks.
func army_spots() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var side: Vector3 = _back.cross(Vector3.UP)
	for rank in range(RANKS):
		for file in range(PER_RANK):
			var across: float = (float(file) - float(PER_RANK - 1) * 0.5 + 0.5 * float(rank % 2)) * FILE_GAP
			var pos: Vector3 = _at + _back * (3.5 + float(rank) * RANK_GAP - across * across * 0.012) \
				+ side * across
			if not _td.has_ground(pos.x, pos.z):
				continue
			pos.y = _td.get_height(pos.x, pos.z)
			out.append({"pos": pos, "rank": rank, "index": out.size()})
	return out


func _place_figure(kind: StringName, anim: StringName, tint: Color, pos: Vector3, size: float,
		phase: float) -> void:
	var f: CagedFigure = CagedFigure.create(kind, anim, tint, size, phase)
	f.position = pos
	add_child(f)


func _process(delta: float) -> void:
	if _beam != null:
		_beam_left -= delta
		if _beam_left <= 0.0:
			_beam.queue_free()
			_beam = null
	_clock += delta
	if _clock < BOLT_INTERVAL:
		return
	_clock -= BOLT_INTERVAL
	_strike()


## One bolt to her left or right, in turns.
func _strike() -> void:
	_bolts += 1
	var side: Vector3 = _back.cross(Vector3.UP) * (1.0 if _bolts % 2 == 0 else -1.0)
	var pos: Vector3 = _at + side * (3.0 + 3.5 * GroundDecor.hash01(_bolts, 1, 77)) \
		+ _back * (4.0 * GroundDecor.hash01(_bolts, 2, 77) - 1.0)
	pos.y = _td.get_height(pos.x, pos.z)
	if _beam != null:
		_beam.queue_free()
	_beam = LightningSpell.LightningBeam.new()
	_beam.position = pos
	_beam_left = BOLT_TIME
	add_child(_beam)
	ImpactBurst.create(self, pos, ImpactBurst.Style.STONE, 1.0, _td)
