class_name Weather extends Node

## The weather of the running match (user spec 2026-12-22, plans/10q_weather.md): sunny,
## foggy, rain or storm. This node is the STATE — which weather, how far a change has got,
## what follows next — and the few numbers the rules ask for; it runs headless and in the
## tests. What it looks like is WeatherView's job.
##
## A change fades: `weights` holds the share of every kind (they add up to 1), so a new
## change may start in the middle of a running one without a jump. The RULES know no
## shares: they follow `effect_kind`, which turns over in the middle of the fade.
##
## CHANGEABLE checks the weather every few minutes with its own random generator (seed and
## state are in the save), so neither the tests' random stream nor a loaded game is
## disturbed.
##
## Child of Main, published as Weather.active; null (bare test worlds) or OFF means sunny
## and no effect at all — the static queries below then answer neutrally.

enum Kind { SUNNY, FOG, RAIN, STORM }

## Turned over to a new effective weather (in the middle of the fade).
signal effect_changed(kind: Kind)
## A bolt of the storm came down.
signal struck(at: Vector3)

## Ids of the kinds (menu, missions, save), index = Kind.
const IDS: Array[StringName] = [&"sunny", &"fog", &"rain", &"storm"]
const NAMES: Array[String] = ["Sonnig", "Neblig", "Regen", "Sturm"]
## MatchConfig.weather: no weather (as before 2026-12-23), or changing by itself.
const OFF: StringName = &""
const CHANGEABLE: StringName = &"changeable"
const CHANGEABLE_NAME: String = "Wechselhaft"

## The weather of the running match (see FogOfWar.active for the reason of the static).
static var active: Weather = null

## What the match asked for: OFF, CHANGEABLE or one of IDS.
var choice: StringName = OFF
## Share of every kind right now, index = Kind.
var weights: PackedFloat32Array = PackedFloat32Array([1.0, 0.0, 0.0, 0.0])
## The kind the fade leads to, and the one whose rules apply.
var target_kind: Kind = Kind.SUNNY
var effect_kind: Kind = Kind.SUNNY

var _from: PackedFloat32Array = PackedFloat32Array([1.0, 0.0, 0.0, 0.0])
var _fade_time: float = 0.0
var _fade_left: float = 0.0
## CHANGEABLE only. The match mode comes from MatchConfig, including on load.
var _skirmish: bool = true
## Seconds until the next weather decision.
var _next_in: float = 0.0
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()

## Storm: the world its bolts strike (null, as in bare tests: none come down), seconds until
## the next one and its own random generator, so that bolts do not change the course of
## CHANGEABLE.
var strike_ctx: SpellContext = null
var _next_strike: float = Balance.WEATHER_STRIKE_MAX
var _strike_rng: RandomNumberGenerator = RandomNumberGenerator.new()
var _bolt: LightningSpell = null


# --- What the rules ask (user spec 2026-12-22) ------------------------------------------

## The weather whose rules apply right now (sunny without any).
static func current() -> Kind:
	return active.effect_kind if active != null else Kind.SUNNY


## Metres every unit, vehicle, golem and building sees less far (fog, storm).
static func sight_loss() -> float:
	var kind: Kind = current()
	return Balance.WEATHER_SIGHT_LOSS if kind == Kind.FOG or kind == Kind.STORM else 0.0


## True while units pick only targets their tribe sees (fog, storm): with the shorter
## sight they would otherwise shoot at foes the player cannot see.
static func limits_targeting() -> bool:
	return sight_loss() > 0.0


static func _is_wet() -> bool:
	var kind: Kind = current()
	return kind == Kind.RAIN or kind == Kind.STORM


## Damage of a fireball, siege stone or bolt in this weather (rain, storm: -20 %).
static func ranged_damage(amount: int) -> int:
	if amount <= 0 or not _is_wet():
		return amount
	return maxi(1, int(roundf(float(amount) * Balance.WEATHER_RANGED_FACTOR)))


## How long units and animals burn (rain, storm: half). The damage per second stays.
static func burn_duration() -> float:
	return Balance.BURN_DURATION * (Balance.WEATHER_BURN_FACTOR if _is_wet() else 1.0)


## Growth and reproduction of the trees (rain only: +50 %).
static func tree_factor() -> float:
	return Balance.WEATHER_TREE_FACTOR if current() == Kind.RAIN else 1.0


# --- Names ------------------------------------------------------------------------------

static func is_choice(id: StringName) -> bool:
	return id == OFF or id == CHANGEABLE or id in IDS


static func choice_name(id: StringName) -> String:
	if id == CHANGEABLE:
		return CHANGEABLE_NAME
	var i: int = IDS.find(id)
	return NAMES[i] if i >= 0 else NAMES[Kind.SUNNY]


static func skirmish_forecast() -> String:
	return ("Alle %d bis %d Minuten kann das Wetter wechseln.\n" \
		+ "Im Schnitt ist es zwei Drittel der Zeit sonnig. Ein Sechstel der Zeit regnet es, " \
		+ "je ein Zwölftel entfällt auf Nebel und Sturm.") % [
			roundi(Balance.WEATHER_CHANGE_MIN / 60.0), roundi(Balance.WEATHER_CHANGE_MAX / 60.0)]


## One line on what the weather does, from the balance values (notice, handbook).
static func effect_text(kind: Kind) -> String:
	var sight: String = "Sichtweite −%d m" % int(Balance.WEATHER_SIGHT_LOSS)
	var wet: String = "Feuerkrieger, Katapulte, Bolzenwerfer und Dampfpanzer −%d %% Schaden, Einheiten und Tiere brennen %d %% kürzer" % [
		int(round((1.0 - Balance.WEATHER_RANGED_FACTOR) * 100.0)),
		int(round((1.0 - Balance.WEATHER_BURN_FACTOR) * 100.0))]
	match kind:
		Kind.FOG:
			return sight
		Kind.RAIN:
			return "%s, Bäume wachsen und vermehren sich %d %% schneller" % [wet,
				int(round((Balance.WEATHER_TREE_FACTOR - 1.0) * 100.0))]
		Kind.STORM:
			return "%s, %s; Blitze schlagen an zufälligen Stellen ein und treffen jeden" % [sight, wet]
	return "keine Wirkung"


# --- Running ----------------------------------------------------------------------------

## Starts the match's weather, at once and without a fade. `p_seed` drives CHANGEABLE.
func setup(p_choice: StringName, p_seed: int, skirmish: bool = true) -> void:
	choice = p_choice if is_choice(p_choice) else OFF
	_skirmish = skirmish
	_rng.seed = p_seed
	_strike_rng.seed = p_seed ^ 0x57024
	_next_strike = _draw_strike()
	var first: Kind = Kind.SUNNY
	if choice == CHANGEABLE:
		if _skirmish:
			first = _draw_skirmish_weather(12)
		else:
			first = _rng.randi_range(0, IDS.size() - 1) as Kind
		_next_in = _draw_pause()
	elif choice != OFF:
		first = IDS.find(choice) as Kind
	set_weather(first, 0.0)


## Fades to `kind` within `seconds` (0 = at once). Missions call it through
## MissionDirector.set_weather; CHANGEABLE calls it itself.
func set_weather(kind: Kind, seconds: float = Balance.WEATHER_FADE_TIME) -> void:
	target_kind = kind
	_from = weights.duplicate()
	_fade_time = maxf(seconds, 0.0)
	_fade_left = _fade_time
	_apply_fade()


## Nothing but the plain sun, now and later: nothing to save.
func is_idle() -> bool:
	return choice == OFF and target_kind == Kind.SUNNY and not is_fading()


## Is a change under way?
func is_fading() -> bool:
	return _fade_left > 0.0


func _physics_process(delta: float) -> void:
	tick(delta)


func tick(delta: float) -> void:
	if _fade_left > 0.0:
		_fade_left = maxf(_fade_left - delta, 0.0)
		_apply_fade()
	if effect_kind == Kind.STORM and strike_ctx != null:
		_next_strike -= delta
		if _next_strike <= 0.0:
			_next_strike += _draw_strike()
			strike_at(_draw_target())
	if choice != CHANGEABLE:
		return
	_next_in -= delta
	if _next_in <= 0.0:
		_next_in += _draw_pause()
		var next := _draw_next()
		if next != target_kind:
			set_weather(next)


## Skirmish starts with 8 sunny slots, 2 rain, 1 fog and 1 storm. After sunshine
## use 4 sunny slots instead. All other weather clears after one interval.
## With equally long intervals on average this keeps the initial 8:2:1:1 mix:
## 2/3 of the time is sunny and half of those decisions keep the sun.
func _draw_skirmish_weather(slots: int) -> Kind:
	match _rng.randi_range(1, slots):
		1, 2: return Kind.RAIN
		3: return Kind.FOG
		4: return Kind.STORM
	return Kind.SUNNY


func _draw_next() -> Kind:
	if _skirmish:
		return _draw_skirmish_weather(8) if target_kind == Kind.SUNNY else Kind.SUNNY
	# Missions keep the original equal draw among the three other kinds.
	var step: int = _rng.randi_range(1, IDS.size() - 1)
	return ((int(target_kind) + step) % IDS.size()) as Kind


func _draw_pause() -> float:
	return _rng.randf_range(Balance.WEATHER_CHANGE_MIN, Balance.WEATHER_CHANGE_MAX)


func _draw_strike() -> float:
	return _strike_rng.randf_range(Balance.WEATHER_STRIKE_MIN, Balance.WEATHER_STRIKE_MAX)


## Any spot of the disc, all equally likely (the sea included).
func _draw_target() -> Vector3:
	var td: TerrainData = strike_ctx.terrain_data
	var angle: float = _strike_rng.randf() * TAU
	var dist: float = sqrt(_strike_rng.randf()) * (td.rim_radius() - 1.0)
	var middle: float = float(td.size) * 0.5 * TerrainData.CELL_SIZE
	return Vector3(middle + cos(angle) * dist, 0.0, middle + sin(angle) * dist)


## A bolt comes down at `at` (x/z): the strike of the spell, on every tribe alike (user spec
## 2026-12-23). Missions may call it for a bolt of their own.
func strike_at(at: Vector3) -> void:
	if strike_ctx == null:
		return
	at.y = maxf(strike_ctx.terrain_data.get_height(at.x, at.z), TerrainData.SEA_LEVEL)
	if _bolt == null:
		_bolt = LightningSpell.new()
	_bolt.strike_from_storm(at, strike_ctx)
	struck.emit(at)


func _apply_fade() -> void:
	var t: float = 1.0 if _fade_time <= 0.0 else 1.0 - _fade_left / _fade_time
	var share: float = smoothstep(0.0, 1.0, t)
	for i in range(weights.size()):
		weights[i] = lerpf(_from[i], 1.0 if i == int(target_kind) else 0.0, share)
	if t >= 0.5 and effect_kind != target_kind:
		effect_kind = target_kind
		effect_changed.emit(effect_kind)


func _exit_tree() -> void:
	if active == self:
		active = null


# --- Save game --------------------------------------------------------------------------

func save_state() -> Dictionary:
	return {
		"choice": String(choice),
		"target": int(target_kind),
		"effect": int(effect_kind),
		"weights": weights.duplicate(),
		"from": _from.duplicate(),
		"fade_time": _fade_time,
		"fade_left": _fade_left,
		"next_in": _next_in,
		"rng_seed": _rng.seed,
		"rng_state": _rng.state,
		"next_strike": _next_strike,
		"strike_seed": _strike_rng.seed,
		"strike_state": _strike_rng.state,
	}


func load_state(data: Dictionary) -> void:
	var saved: StringName = StringName(String(data.get("choice", "")))
	choice = saved if is_choice(saved) else OFF
	target_kind = clampi(int(data.get("target", 0)), 0, IDS.size() - 1) as Kind
	weights = _four(data.get("weights", null), target_kind)
	_from = _four(data.get("from", null), target_kind)
	_fade_time = float(data.get("fade_time", 0.0))
	_fade_left = float(data.get("fade_left", 0.0))
	_next_in = float(data.get("next_in", Balance.WEATHER_CHANGE_MIN))
	_rng.seed = int(data.get("rng_seed", 0))
	_rng.state = int(data.get("rng_state", _rng.state))
	_next_strike = float(data.get("next_strike", Balance.WEATHER_STRIKE_MAX))
	_strike_rng.seed = int(data.get("strike_seed", 0))
	_strike_rng.state = int(data.get("strike_state", _strike_rng.state))
	effect_kind = clampi(int(data.get("effect", int(target_kind))), 0, IDS.size() - 1) as Kind
	effect_changed.emit(effect_kind)


## The saved shares, or all of `kind` when they are missing or damaged.
static func _four(value: Variant, kind: Kind) -> PackedFloat32Array:
	if value is PackedFloat32Array and (value as PackedFloat32Array).size() == IDS.size():
		return (value as PackedFloat32Array).duplicate()
	var out: PackedFloat32Array = PackedFloat32Array([0.0, 0.0, 0.0, 0.0])
	out[int(kind)] = 1.0
	return out
