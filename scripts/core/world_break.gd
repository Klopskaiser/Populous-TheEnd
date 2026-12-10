class_name WorldBreak extends Node

## Golem overdrive, the end (user spec 2026-12-10): a golem has grown to 1 km
## (Events.golem_overdrive_complete) — the world breaks apart in the middle and the
## match ends in a draw. Main creates one when the event fires; it runs once:
##  1. it waits until the figure shows her full size (she grows into each step over
##     time, Golem.GROW_SPEED), at most Balance.WORLD_BREAK_MAX_WAIT seconds,
##  2. she explodes like the fire ram, harming nobody (Golem.explode_overdrive, user
##     spec 2026-12-10: else her 1-km body hides the rift); Balance.WORLD_BREAK_EXPLODE_DELAY
##     later, while her pieces still fall,
##  3. a jagged rift through the middle of the disc sinks to the sea floor over
##     Balance.WORLD_BREAK_DURATION (a TerrainMorph like the sink spell: buildings on
##     it burst, units on it drown — the usual terrain rules),
##  4. Balance.WORLD_BREAK_END_DELAY later GameState.declare_draw().

## Height the rift sinks to (the sink spell's sea floor).
const RIFT_FLOOR: float = 0.5
## The view (Main hands over its CameraRig): first out to the whole golem (EXPLODE_BOOM
## shows a 1-km figure at the rig's pitch with room around) over CAMERA_OUT_TIME — she
## bursts only once it is there —, with the rift back in to the disc (RIFT_BOOM_SHARE of
## its diameter) over CAMERA_IN_TIME. A view, not balance.
const EXPLODE_BOOM: float = 2000.0
const CAMERA_OUT_TIME: float = 1.5
const RIFT_BOOM_SHARE: float = 0.6
const CAMERA_IN_TIME: float = 2.0

enum Phase { WAIT_SIZE, EXPLODING, BREAKING, DONE }

var phase: Phase = Phase.WAIT_SIZE
var golem: Golem = null
var ctx: SpellContext = null
var camera: CameraRig = null
var _timer: float = 0.0
var _camera_wait: float = 0.0


func start(p_golem: Golem, p_ctx: SpellContext) -> void:
	golem = p_golem
	ctx = p_ctx
	phase = Phase.WAIT_SIZE
	_timer = Balance.WORLD_BREAK_MAX_WAIT
	_camera_wait = 0.0
	if camera != null and is_instance_valid(golem):
		camera.glide_to(golem.global_position, EXPLODE_BOOM, CAMERA_OUT_TIME)
		_camera_wait = CAMERA_OUT_TIME
	print("Golem-Overdrive: 1 km erreicht — die Welt zerbricht")


func _process(delta: float) -> void:
	match phase:
		Phase.WAIT_SIZE:
			_timer -= delta
			_camera_wait -= delta
			if _timer <= 0.0 or not is_instance_valid(golem) or golem.state == Unit.State.DEAD \
					or (golem._shown_size >= golem.size_factor() - 0.01 and _camera_wait <= 0.0):
				_explode()
		Phase.EXPLODING:
			_timer -= delta
			if _timer <= 0.0:
				_break()
		Phase.BREAKING:
			_timer -= delta
			if _timer <= 0.0:
				phase = Phase.DONE
				var gs: Node = get_node_or_null("/root/GameState")
				if gs != null:
					gs.declare_draw()


## She bursts; without a living golem to burst the rift follows at once.
func _explode() -> void:
	phase = Phase.EXPLODING
	_timer = 0.0
	if is_instance_valid(golem) and golem.state != Unit.State.DEAD:
		golem.explode_overdrive()
		_timer = Balance.WORLD_BREAK_EXPLODE_DELAY


func _break() -> void:
	phase = Phase.BREAKING
	_timer = Balance.WORLD_BREAK_DURATION + Balance.WORLD_BREAK_END_DELAY
	if ctx == null or ctx.terrain_data == null or ctx.unit_manager == null:
		return
	if camera != null:
		var half: float = float(ctx.terrain_data.size) * 0.5 * TerrainData.CELL_SIZE
		camera.glide_to(Vector3(half, 0.0, half), half * 2.0 * RIFT_BOOM_SHARE, CAMERA_IN_TIME)
	var plan: Dictionary = rift_plan(ctx.terrain_data)
	if (plan.indices as PackedInt32Array).is_empty():
		return
	var morph: TerrainMorph = TerrainMorph.new()
	morph.setup(ctx, plan, Balance.WORLD_BREAK_DURATION)
	morph.sfx_id = &"earthquake"
	ctx.unit_manager.register_projectile(morph)


## Target heights of the rift (TerrainMorph plan): a jagged line through the middle of the disc,
## across all of it; within WORLD_BREAK_HALF_WIDTH of it the ground goes down to RIFT_FLOOR, over
## the next WORLD_BREAK_FALLOFF metres it eases back to the ground as it was. Deterministic (fixed
## waves, no dice). Only vertices that lose height are listed.
static func rift_plan(td: TerrainData) -> Dictionary:
	var half: float = float(td.size) * 0.5 * TerrainData.CELL_SIZE
	var centre: Vector2 = Vector2(half, half)
	var dir: Vector2 = Vector2(1.0, 0.35).normalized()
	var normal: Vector2 = Vector2(-dir.y, dir.x)
	var inner: float = Balance.WORLD_BREAK_HALF_WIDTH
	var outer: float = inner + Balance.WORLD_BREAK_FALLOFF
	var indices: PackedInt32Array = PackedInt32Array()
	var targets: PackedFloat32Array = PackedFloat32Array()
	var lo: Vector2i = Vector2i(td.verts, td.verts)
	var hi: Vector2i = Vector2i(-1, -1)
	for vz in range(td.verts):
		for vx in range(td.verts):
			var p: Vector2 = Vector2(float(vx), float(vz)) * TerrainData.CELL_SIZE
			var rel: Vector2 = p - centre
			var along: float = rel.dot(dir)
			var off: float = absf(rel.dot(normal) - rift_wobble(along))
			if off > outer:
				continue
			if not td.has_ground(p.x, p.y):
				continue
			var idx: int = vz * td.verts + vx
			var current: float = td.heights[idx]
			var t: float = clampf((outer - off) / (outer - inner), 0.0, 1.0)
			var w: float = t * t * (3.0 - 2.0 * t)
			var target: float = lerpf(current, RIFT_FLOOR, w)
			if current - target <= 0.01:
				continue
			indices.append(idx)
			targets.append(target)
			lo = Vector2i(mini(lo.x, vx), mini(lo.y, vz))
			hi = Vector2i(maxi(hi.x, vx), maxi(hi.y, vz))
	var rect: Rect2i = Rect2i()
	if hi.x >= 0:
		var cmin: Vector2i = (lo - Vector2i.ONE).clamp(Vector2i.ZERO, Vector2i(td.size - 1, td.size - 1))
		var cmax: Vector2i = hi.clamp(Vector2i.ZERO, Vector2i(td.size - 1, td.size - 1))
		rect = Rect2i(cmin, cmax - cmin + Vector2i.ONE)
	return {"indices": indices, "targets": targets, "rect": rect}


## Sideways offset of the rift `along` metres from the middle: two fixed waves, so it runs jagged.
static func rift_wobble(along: float) -> float:
	return 4.0 * sin(along * 0.11) + 2.5 * sin(along * 0.27 + 1.3)
