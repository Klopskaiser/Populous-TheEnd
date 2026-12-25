class_name StatusFxRenderer extends Node3D

## Persistent status-effect overlays on units — PANIC (red exclamation mark)
## and BURNING (flames on the body) — one MultiMesh per effect (one draw call
## each), following the StarsRenderer pattern. The icon shows exactly as long
## as the state lasts. Display priority: BURNING suppresses all other status
## icons (burning units are implicitly panicking anyway). Crit damage
## (INJURED, below 25 % health) is drawn as the classic circling stars by the
## StarsRenderer — here it only drives its loop sound.
##
## The BURNING flame is the game-wide fire visual: burning trees join the same
## MultiMesh (via TreeManager), and units/vehicles size it per object through
## burn_fx_scale()/burn_fx_height(). It is drawn by shaders/flame.gdshader
## (procedural, sharp at any size, every instance flickers on its own seed), and
## a big fire is not one blown-up flame but a cluster of tongues spread over the
## body (FLAME_TONGUES, 2026-12-12 — the scaled-up pixel flame looked coarse on
## golems and vehicles).
##
## Icons are procedural placeholders, replaceable per effect via
## assets/textures/effects/<panic|burning|injured>.png — a single image or a
## horizontal strip of square frames (frame count = width / height).
##
## Audio: while a unit is in a state, a positional loop
## (assets/audio/sfx/unit_<effect>_loop.ogg) plays via AudioManager.start_loop
## — concurrency-capped and owner-tracked there. Loop ownership is diffed via
## a per-unit bitmask; units that leave the world (e.g. enter a training
## building) are caught by a frame stamp so no loop lingers.

const MAX_PER_EFFECT: int = 256
## Flames additionally cover trees and vehicles (forest fires!) — bigger cap.
## Big fires draw up to FLAME_TONGUES.size() instances each.
const MAX_BURNING: int = 4096
## Size of the flame quad at burn_fx_scale() 1 (a man-sized fire).
const FLAME_SIZE: Vector2 = Vector2(1.1, 1.3)
## Tongues of a big fire: [dx, dy, scale, forward], offsets in flame widths /
## heights of the whole fire, laid out in the screen plane; `forward` pulls a
## tongue toward the camera (in flame widths), so the smaller ones lick IN FRONT
## of a golem's body while the big ones blaze behind it. All forwards differ, so
## overlapping tongues never z-fight. The first entry is the core.
const FLAME_TONGUES: Array = [
	[0.0, 0.02, 0.82, 0.12],
	[-0.24, -0.12, 0.64, 0.04],
	[0.24, -0.08, 0.66, 0.08],
	[-0.13, 0.2, 0.52, 0.3],
	[0.15, 0.24, 0.48, 0.22],
	[0.02, -0.26, 0.6, 0.38],
]
## From this burn_fx_scale() on a fire splits into 3 tongues, from the second
## into all of FLAME_TONGUES.
const FLAME_SPLIT_3: float = 1.6
const FLAME_SPLIT_ALL: float = 3.2
const FRAME_TIME: float = 0.15
## Index of the FX_BURNING entry in _effects.
const BURNING_INDEX: int = 1
## Flame size (write_fire scale) and height above the ground of a burning animal.
const ANIMAL_FLAME_DEER: float = 0.8
const ANIMAL_FLAME_MONKEY: float = 0.55
const ANIMAL_FLAME_HEIGHT_DEER: float = 0.6
const ANIMAL_FLAME_HEIGHT_MONKEY: float = 0.35

const FX_PANIC: int = 1
const FX_BURNING: int = 2
const FX_INJURED: int = 4
## Fremdkontrolle durch Hypnose (Zauber 12, Phase 10k) — zeigt an, dass die
## Einheit nur VORUEBERGEHEND fuer den Kontrolleur kaempft.
const FX_HYPNOTIZED: int = 8
## Sammelsymbol fuer JEDEN aktiven Buff (Feuer-/Panik-/Bekehrungsresistenz,
## Regeneration, Staerke). Bewusst EIN Zeichen statt eines je Effekt: in der
## Massenschlacht waeren fuenf Glyphen ueber jedem Kopf unlesbar. NEUE Bits
## immer HINTEN anhaengen — BURNING_INDEX zeigt in dieselbe Liste.
const FX_BUFF: int = 16

var _unit_manager: UnitManager = null
var _tree_manager: TreeManager = null
## Burning animals (plans/10p stage 1b) share the flame MultiMesh like the trees. The
## AnimalManager, typed only as Node: unit scripts load this class (write_fire) before the
## autoloads exist, and a typed field would compile AnimalManager (Events) along.
var animal_manager: Node = null
var _audio: Node = null
## Per effect: {bit, loop_name, height, mm (MultiMesh), material, textures}.
var _effects: Array[Dictionary] = []
## Units currently owning a status loop: unit -> reduced loop mask (single
## highest-priority bit; for diffing + cleanup).
var _tracked: Dictionary = {}
var _frame_timer: float = 0.0
var _frame: int = 0
var _tick: int = 0
## Physics frame and camera orientation of the last icon pass (see _process).
var _placed_physics_frame: int = -1
var _placed_basis: Basis = Basis()


func setup(p_unit_manager: UnitManager, p_tree_manager: TreeManager = null) -> void:
	_unit_manager = p_unit_manager
	_tree_manager = p_tree_manager


func _ready() -> void:
	_audio = get_node_or_null("/root/AudioManager")
	# The flame sits on the upper body and is nudged toward the camera so the
	# unit's own billboard (same world position) cannot hide it while standing.
	_effects = [
		_make_effect(FX_PANIC, &"panic", 1.95, Vector2(0.45, 0.6)),
		_make_effect(FX_BURNING, &"burning", 1.25, FLAME_SIZE, 0.35,
			MAX_BURNING),
		_make_effect(FX_INJURED, &"injured", 1.55, Vector2(0.8, 0.4)),
		_make_effect(FX_HYPNOTIZED, &"hypnotized", 2.25, Vector2(0.6, 0.6)),
		_make_effect(FX_BUFF, &"buff", 1.55, Vector2(0.5, 0.5)),
	]


func _make_effect(bit: int, fx_name: StringName, height: float, size: Vector2,
		toward_cam: float = 0.0, cap: int = MAX_PER_EFFECT) -> Dictionary:
	var is_fire: bool = fx_name == &"burning"
	# The fire animates in its own shader (no frame swapping here).
	var textures: Array[Texture2D] = []
	if not is_fire:
		textures = _load_textures(fx_name)
	var quad: QuadMesh = QuadMesh.new()
	quad.size = size
	var material: Material = null
	if is_fire:
		material = flame_material()
	else:
		var sm: StandardMaterial3D = StandardMaterial3D.new()
		sm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		sm.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
		# Honour the per-instance basis scale.
		sm.billboard_keep_scale = true
		# Alpha scissor keeps the quads in the opaque pass (no sorting issues).
		sm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
		sm.alpha_scissor_threshold = 0.5
		sm.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
		sm.albedo_texture = textures[0]
		material = sm
	quad.material = material
	var multimesh: MultiMesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	# Fire: per-instance seed in custom data (flame.gdshader).
	multimesh.use_custom_data = is_fire
	multimesh.mesh = quad
	multimesh.instance_count = cap
	multimesh.visible_instance_count = 0
	var mmi: MultiMeshInstance3D = MultiMeshInstance3D.new()
	mmi.name = "Fx_%s" % fx_name
	mmi.multimesh = multimesh
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mmi)
	return {
		"bit": bit,
		"loop_name": StringName("unit_%s_loop" % fx_name),
		"height": height,
		"toward_cam": toward_cam,
		"cap": cap,
		"mm": multimesh,
		"material": material,
		"textures": textures,
	}


## Asset texture (single image or horizontal strip of square frames) when
## present, otherwise the procedural placeholder frames.
func _load_textures(fx_name: StringName) -> Array[Texture2D]:
	var sheet: Array[Texture2D] = _sheet_frames(fx_name)
	if not sheet.is_empty():
		return sheet
	match fx_name:
		&"panic":
			return [_panic_frame(0), _panic_frame(1)]
		&"hypnotized":
			return [_hypnotized_frame(0), _hypnotized_frame(1),
				_hypnotized_frame(2), _hypnotized_frame(3)]
		&"buff":
			return [_buff_frame(0), _buff_frame(1)]
		_:
			return [_injured_frame(0), _injured_frame(1)]


## The game-wide fire material, cached. Shared by units, burning trees AND the
## fire ram's flame cone, so every flame in the game looks the same and there is
## exactly one asset override point (assets/textures/effects/burning.png, a
## horizontal strip of square frames — played by the shader instead of the
## procedural fire). Users must enable MultiMesh custom data: INSTANCE_CUSTOM.x
## is the flame's seed (0..1).
static var _flame_material: ShaderMaterial = null


static func flame_material() -> ShaderMaterial:
	if _flame_material == null:
		_flame_material = ShaderMaterial.new()
		_flame_material.shader = load("res://shaders/flame.gdshader") as Shader
		var img: Image = AssetLibrary.image("textures/effects/burning.png")
		if img != null:
			if img.get_format() != Image.FORMAT_RGBA8:
				img.convert(Image.FORMAT_RGBA8)
			img.generate_mipmaps()
			_flame_material.set_shader_parameter(&"use_sheet", true)
			_flame_material.set_shader_parameter(&"sheet",
				ImageTexture.create_from_image(img))
			_flame_material.set_shader_parameter(&"sheet_frames",
				float(maxi(img.get_width() / maxi(img.get_height(), 1), 1)))
			_flame_material.set_shader_parameter(&"sheet_fps", 1.0 / FRAME_TIME)
	return _flame_material


## Stable per-object flicker seed in 0..1 (no randf: render paths stay out of
## the RNG stream).
static func flame_seed(obj: Object) -> float:
	return float(hash(obj.get_instance_id()) % 1000) / 1000.0


## Writes one fire of size `s` (burn_fx_scale) centred at `centre` into `mm`
## starting at slot `idx`: one flame for a small fire, a cluster of tongues
## (FLAME_TONGUES) spread in the screen plane for a big one, each with its own
## seed and its own depth (FLAME_TONGUES forward). Returns the next free slot
## (stops at `cap`).
static func write_fire(mm: MultiMesh, idx: int, cap: int, centre: Vector3, s: float,
		seed: float, up: Vector3, right: Vector3, toward: Vector3) -> int:
	var n: int = 1
	if s >= FLAME_SPLIT_ALL:
		n = FLAME_TONGUES.size()
	elif s >= FLAME_SPLIT_3:
		n = 3
	for i in range(n):
		if idx >= cap:
			break
		var tongue: Array = FLAME_TONGUES[i]
		var ts: float = s * (float(tongue[2]) if n > 1 else 1.0)
		var at: Vector3 = centre \
			+ right * (float(tongue[0]) * FLAME_SIZE.x * s) \
			+ up * (float(tongue[1]) * FLAME_SIZE.y * s) \
			+ toward * (float(tongue[3]) * FLAME_SIZE.x * s)
		mm.set_instance_transform(idx, Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * ts), at))
		mm.set_instance_custom_data(idx, Color(fposmod(seed + 0.137 * float(i), 1.0), 0, 0, 0))
		idx += 1
	return idx


## Slices assets/textures/effects/<name>.png (single image or horizontal strip
## of square frames) into textures; empty when the file is absent.
static func _sheet_frames(fx_name: StringName) -> Array[Texture2D]:
	var frames: Array[Texture2D] = []
	var img: Image = AssetLibrary.image("textures/effects/%s.png" % fx_name)
	if img == null:
		return frames
	var fh: int = img.get_height()
	var count: int = maxi(img.get_width() / maxi(fh, 1), 1)
	if img.get_format() != Image.FORMAT_RGBA8:
		img.convert(Image.FORMAT_RGBA8)
	for i in range(count):
		var frame: Image = Image.create(fh, fh, false, Image.FORMAT_RGBA8)
		frame.blit_rect(img, Rect2i(i * fh, 0, fh, fh), Vector2i.ZERO)
		frames.append(ImageTexture.create_from_image(frame))
	return frames


func _process(delta: float) -> void:
	if _unit_manager == null or _effects.is_empty():
		return
	_frame_timer += delta
	if _frame_timer >= FRAME_TIME:
		_frame_timer = 0.0
		_frame += 1
		for e in _effects:
			var textures: Array[Texture2D] = e.textures
			if textures.size() > 1:
				(e.material as StandardMaterial3D).albedo_texture = \
					textures[_frame % textures.size()]
	var camera: Camera3D = get_viewport().get_camera_3d()
	# Perf 2026-12-12: icon positions follow the units (30 Hz simulation step) and the
	# camera's orientation; render frames with neither changed keep last frame's icons.
	var cam_basis: Basis = camera.global_transform.basis if camera != null else Basis.IDENTITY
	var physics_frame: int = Engine.get_physics_frames()
	if physics_frame == _placed_physics_frame and cam_basis == _placed_basis:
		return
	_placed_physics_frame = physics_frame
	_placed_basis = cam_basis
	_tick += 1
	# Along the camera's up axis the icons sit above the billboard sprite's
	# head at every pitch (same reasoning as the StarsRenderer).
	var up: Vector3 = camera.global_transform.basis.y if camera != null \
		else Vector3.UP
	# Toward the viewer (camera looks along -Z): used to pull body-level icons
	# like the flame in front of the unit's own billboard.
	var toward: Vector3 = camera.global_transform.basis.z if camera != null \
		else Vector3.ZERO
	var right: Vector3 = camera.global_transform.basis.x if camera != null \
		else Vector3.RIGHT
	var counts: Array[int] = [0, 0, 0, 0, 0]   # panic, burning, injured, hypnotized, buff
	var panic: int = Unit.State.PANIC
	for unit in _unit_manager.units:
		# Fast path (perf 2026-12-07, ~2000 units per frame): no icon last frame and
		# none now — the fields status_mask() reads, without its six calls. Vehicles
		# answer is_burning() themselves and always take the full path.
		if unit._status_fx_mask == 0 and unit.state != panic and unit._burn_time <= 0.0 \
				and unit._hypnosis_time <= 0.0 and unit.buff_mask == 0 \
				and unit.health > int(float(unit.max_health) * Unit.BADLY_HURT_FRAC) \
				and not (unit is CrewedVehicle):
			continue
		var mask: int = status_mask(unit)
		if mask != 0 and FogOfWar.active != null and FogOfWar.active.hides_unit(unit):
			mask = 0   # fog of war: nothing of an enemy out of sight shows
		# Visuals use the FULL additive mask; the loop SOUND is reduced to a
		# single highest-priority state (Brand > Panik > krit. Schaden) — only
		# ONE loop per unit at a time (user spec). _tracked holds that reduced
		# loop mask so _cleanup_departed stops the right loop on departure.
		var loop_mask: int = _priority_loop_mask(mask)
		var prev_loop: int = int(_tracked.get(unit, 0))
		if loop_mask != prev_loop:
			_sync_loops(unit, prev_loop, loop_mask)
			if loop_mask == 0:
				_tracked.erase(unit)
			else:
				_tracked[unit] = loop_mask
		unit._status_fx_mask = mask
		if mask == 0:
			continue
		unit._status_fx_seen = _tick
		# Display priority (user spec): BURNING overrides every other status
		# icon; crit damage (INJURED) is drawn as circling stars by the
		# StarsRenderer, never here. Loop sounds above follow the FULL mask.
		var visual_mask: int = visual_mask_of(mask)
		for i in range(_effects.size()):
			var e: Dictionary = _effects[i]
			if visual_mask & int(e.bit) and counts[i] < int(e.cap):
				# A larger drawn sprite (shaman) carries its icons higher.
				var height: float = float(e.height) * unit._render_scale
				var s: float = 1.0
				if int(e.bit) == FX_BURNING:
					# Per-object flame size (vehicles burn bigger than braves).
					s = unit.burn_fx_scale()
					var h: float = unit.burn_fx_height()
					if h >= 0.0:
						height = h
				# A THROWN unit is drawn LYING (the UnitRenderer rolls the
				# airborne pose), so every icon — the flame included — drops
				# onto the body instead of hovering where a standing head would
				# be. Corpses carry no icons at all (mask 0 above).
				if unit.state == Unit.State.THROWN:
					height *= UnitRenderer.LIE_HEIGHT_FRAC
				if int(e.bit) == FX_BURNING:
					# A big body (golem, vehicle) would hide a fire sitting at
					# its centre: the fire comes forward with its size.
					counts[i] = write_fire(e.mm, counts[i], int(e.cap),
						unit.position + up * height
							+ toward * (float(e.toward_cam) * maxf(1.0, s * 0.6)),
						s, flame_seed(unit), up, right, toward)
					continue
				(e.mm as MultiMesh).set_instance_transform(counts[i],
					Transform3D(Basis.IDENTITY, unit.position
						+ up * height + toward * float(e.toward_cam)))
				counts[i] += 1
	_append_tree_flames(counts, up, right, toward)
	_append_animal_flames(counts, up, right, toward)
	for i in range(_effects.size()):
		(_effects[i].mm as MultiMesh).visible_instance_count = counts[i]
	_cleanup_departed()


## Burning trees share the units' flame MultiMesh/frames (unified fire visual).
## Trees keep their own tint/shrink and play no per-object loop sound here.
func _append_tree_flames(counts: Array[int], up: Vector3, right: Vector3,
		toward: Vector3) -> void:
	if _tree_manager == null:
		return
	var e: Dictionary = _effects[BURNING_INDEX]
	var mm: MultiMesh = e.mm
	for tree in _tree_manager.burning_trees():
		if counts[BURNING_INDEX] >= int(e.cap):
			return
		if not is_instance_valid(tree) or not tree.shows_flame():
			continue
		counts[BURNING_INDEX] = write_fire(mm, counts[BURNING_INDEX], int(e.cap),
			tree.position + up * tree.burn_fx_height() + toward * float(e.toward_cam),
			tree.burn_fx_scale(), flame_seed(tree), up, right, toward)


## Burning animals: one flame on the body (no loop sound; fog of war hides them as it
## hides the animals). Deer and stags burn a little larger and higher than monkeys.
func _append_animal_flames(counts: Array[int], up: Vector3, right: Vector3,
		toward: Vector3) -> void:
	if animal_manager == null:
		return
	var e: Dictionary = _effects[BURNING_INDEX]
	var mm: MultiMesh = e.mm
	var fog: FogOfWar = FogOfWar.active
	if fog != null and not fog.enabled:
		fog = null
	for a: Animal in animal_manager.get("animals"):
		if counts[BURNING_INDEX] >= int(e.cap):
			return
		if not a.is_burning() or (fog != null and not fog.sees_animal(fog.player_tribe, a.position)):
			continue
		var grow: float = a.size_scale()
		var s: float = (ANIMAL_FLAME_MONKEY if a.is_monkey() else ANIMAL_FLAME_DEER) * grow
		var height: float = (ANIMAL_FLAME_HEIGHT_MONKEY if a.is_monkey() else ANIMAL_FLAME_HEIGHT_DEER) * grow
		counts[BURNING_INDEX] = write_fire(mm, counts[BURNING_INDEX], int(e.cap),
			a.position + up * (a.lift + height) + toward * float(e.toward_cam),
			s, float(hash(a.id) % 1000) / 1000.0, up, right, toward)


## Units that left the world (unregistered but kept alive, e.g. training or
## garrison) are no longer iterated above — their frame stamp goes stale and
## their loops must stop. Freed units are cleaned by the AudioManager itself.
func _cleanup_departed() -> void:
	if _tracked.is_empty():
		return
	var stale: Array = []
	for unit in _tracked:
		if not is_instance_valid(unit) or unit._status_fx_seen != _tick:
			stale.append(unit)
	for unit in stale:
		if is_instance_valid(unit):
			_sync_loops(unit, _tracked[unit], 0)
			unit._status_fx_mask = 0
		_tracked.erase(unit)


## Full additive status mask of a unit. Its own function so the rule is testable
## without a viewport (the draw loop needs a camera).
##
## FX_HYPNOTIZED marks a unit that fights for its current tribe only
## TEMPORARILY (spell 12). The effect was declared, given art and a MultiMesh in
## phase 10k — but nobody ever set the bit, so the sign over the head was never
## drawn at all (user report). It is deliberately side-agnostic: that an enemy
## took one of MY followers matters as much as seeing my own borrowed troops.
func status_mask(unit: Unit) -> int:
	if unit.state == Unit.State.DEAD:
		return 0
	var mask: int = 0
	if unit.state == Unit.State.PANIC:
		mask |= FX_PANIC
	if unit.is_burning():
		mask |= FX_BURNING
	# Badly hurt: sprite units only (the siege engine's 1 HP is a
	# "never targetable" convention, not damage).
	if unit.renders_as_sprite() \
			and unit.health <= int(float(unit.max_health) * Unit.BADLY_HURT_FRAC):
		mask |= FX_INJURED
	if unit.is_hypnotized():
		mask |= FX_HYPNOTIZED
	if unit.has_any_buff():
		mask |= FX_BUFF
	return mask


## Icons actually drawn for a status mask. Display priority (user spec): crit
## damage is drawn as circling stars by the StarsRenderer (never here), and
## BURNING suppresses the other status icons.
##
## Hypnosis is the ONE exception to that suppression: it is not a status
## flourish but the answer to "whose unit is this?", and losing it exactly while
## the unit burns would be the worst moment. The two never collide — the flame
## sits at body height, the spiral above the head.
## The buff glyph has the LOWEST priority of all: it says something helpful is
## running, which matters less than "this one is on fire / panicking / not
## really mine". Burning, panic and hypnosis all push it aside.
static func visual_mask_of(mask: int) -> int:
	var visual: int = mask & ~FX_INJURED
	if visual & FX_BURNING:
		visual = FX_BURNING | (visual & FX_HYPNOTIZED)
	elif visual & (FX_PANIC | FX_HYPNOTIZED):
		visual &= ~FX_BUFF
	return visual


## Reduces the full additive status mask to the SINGLE loop that may play
## (user spec: only one status loop per unit). Priority: Brand (burning) >
## Panik (panic) > kritischer Schaden (injured). 0 = no loop.
func _priority_loop_mask(full: int) -> int:
	if full & FX_BURNING:
		return FX_BURNING
	if full & FX_PANIC:
		return FX_PANIC
	if full & FX_INJURED:
		return FX_INJURED
	return 0


func _sync_loops(unit: Unit, old_mask: int, new_mask: int) -> void:
	if _audio == null:
		return
	var changed: int = old_mask ^ new_mask
	for e in _effects:
		if changed & int(e.bit):
			if new_mask & int(e.bit):
				_audio.start_loop(e.loop_name, unit)
			else:
				_audio.stop_loop(e.loop_name, unit)


# --- Procedural placeholder icons ------------------------------------------------------

const C_PANIC: Color = Color(0.95, 0.15, 0.1)
## Hypnose-Spirale (Phase 10k).
const C_HYPNO: Color = Color(0.72, 0.45, 0.95)
const C_HYPNO_DIM: Color = Color(0.42, 0.24, 0.62)
const C_BLOOD: Color = Color(0.8, 0.08, 0.08)
const C_BUFF: Color = Color(0.45, 0.95, 0.6)      # buff glyph: friendly green
const C_BUFF_DIM: Color = Color(0.22, 0.55, 0.32)


## Red exclamation mark, wobbling one pixel between the two frames.
static func _panic_frame(phase: int) -> ImageTexture:
	var img: Image = Image.create_empty(12, 16, false, Image.FORMAT_RGBA8)
	var x: int = 5 + (phase % 2)
	img.fill_rect(Rect2i(x - 1, 1, 3, 9), C_PANIC)
	img.fill_rect(Rect2i(x - 1, 12, 3, 3), C_PANIC)
	img.fill_rect(Rect2i(x, 2, 1, 7), Color(1.0, 0.5, 0.4))
	return ImageTexture.create_from_image(img)


## Red drops beside the head, alternating positions between the frames.
## Kreisende Spirale ueber dem Kopf: die Einheit steht nur VORUEBERGEHEND unter
## fremder Kontrolle (Hypnose, Zauber 12). Prozeduraler Platzhalter wie die
## anderen Zeichen, ersetzbar ueber assets/textures/effects/hypnotized.png.
## Hypnose-Zeichen: zwei gegenlaeufige Spiralarme, je Frame um eine
## Vierteldrehung weiter (Fremdkontrolle, Zauber 12).
##
## Die Arme werden als 2x2-Bloecke gezeichnet, nicht als Einzelpixel: auf dem
## 0,6-m-Quad ist ein Pixel des 16er-Bildes nur ~3,7 cm breit, ein einzelner
## Pixelpfad war aus RTS-Kamerahoehe nicht zu erkennen (Nutzerreport). Der
## Panik-Ausrufezeichen-Platzhalter zieht seine Striche aus demselben Grund
## 3 Pixel breit.
static func _hypnotized_frame(phase: int) -> ImageTexture:
	var size: int = 16
	var img: Image = Image.create_empty(size, size, false, Image.FORMAT_RGBA8)
	var mid: float = float(size) * 0.5 - 1.0
	var start: float = float(phase) * PI * 0.5
	for arm in range(2):
		var base: float = start + float(arm) * PI
		for i in range(12):
			var t: float = float(i) / 11.0
			var ang: float = base + t * PI * 1.1
			var r: float = 1.0 + t * 5.6
			var x: int = int(round(mid + cos(ang) * r))
			var y: int = int(round(mid + sin(ang) * r))
			img.fill_rect(Rect2i(x, y, 2, 2),
				C_HYPNO if i % 3 != 2 else C_HYPNO_DIM)
	return ImageTexture.create_from_image(img)


## Buff placeholder: an upward chevron ("something is lifting this one"),
## breathing between two sizes. Green, so it never reads as damage, and drawn
## in 2-pixel blocks for the same reason as the hypnosis spiral — a single
## pixel is ~3.7 cm on the quad and invisible from RTS camera height.
static func _buff_frame(phase: int) -> ImageTexture:
	var size: int = 16
	var img: Image = Image.create_empty(size, size, false, Image.FORMAT_RGBA8)
	var lift: int = 0 if phase % 2 == 0 else 1
	for i in range(6):
		var y: int = 4 + i - lift
		var col: Color = C_BUFF if i < 4 else C_BUFF_DIM
		img.fill_rect(Rect2i(7 - i, y, 2, 2), col)
		img.fill_rect(Rect2i(7 + i, y, 2, 2), col)
	return ImageTexture.create_from_image(img)


static func _injured_frame(phase: int) -> ImageTexture:
	var img: Image = Image.create_empty(24, 12, false, Image.FORMAT_RGBA8)
	var offsets: Array = [[2, 2], [10, 5], [19, 3]] if phase % 2 == 0 \
		else [[4, 5], [12, 2], [17, 6]]
	for o in offsets:
		var x: int = o[0]
		var y: int = o[1]
		img.fill_rect(Rect2i(x + 1, y, 1, 1), C_BLOOD)
		img.fill_rect(Rect2i(x, y + 1, 3, 2), C_BLOOD)
		img.fill_rect(Rect2i(x + 1, y + 3, 1, 1), C_BLOOD)
	return ImageTexture.create_from_image(img)
