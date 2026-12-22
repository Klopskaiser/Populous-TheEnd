class_name Spell extends RefCounted

## Base class for the shaman's spells. Charge system: the tribe's mana income
## is spread over ALL active, not-yet-full spells at once (see
## Tribe._distribute_mana, driven from Tribe.tick); casting consumes one stored
## charge, there is no separate cooldown. Because every spell gets the same
## share but they cost differently, cheap spells come back far sooner than
## expensive ones — that is the whole balance of the system. Subclasses
## implement execute() against the injected SpellContext so every effect is
## headless-testable.

var id: StringName = &"spell"
var display_name_de: String = "Zauber"
## Mana converted per stored charge (start values, balancing in phase 8).
## Verzoegerung des Effekts nach dem Wind-up (Phase 10k-Nachtrag); 0 = sofort.
var effect_delay: float = 0.0
var charge_cost: float = 50.0
var max_charges: int = 4
## Range (metres) from which the shaman can release this spell at its target;
## she walks closer first when the target lies beyond it. The targeting UI
## shows this radius around her while the spell is armed.
var cast_range: float = 9.0
## Damage spells (user spec 2026-12-22): aimed at an enemy golem, the range counts to the rim of
## her hit circle (Shaman._cast_dist), not to the aimed point.
var reaches_body: bool = false
var charges: int = 0
## Whether the tribe pays mana into this spell. Toggled with a right-click on
## its button; every spell starts ON. Switching one OFF frees its share of the
## income for the others — the stored charges stay castable and the partial
## fill below is KEPT, so re-enabling resumes where it left off.
var active: bool = true
## Zaubersperre (Nutzervorgabe 2026-12-20): true while the tribe lacks the building
## this spell needs (Tribe.SPELL_PREREQUISITES, refreshed every tick by
## Tribe.refresh_spell_locks). A locked spell takes no mana, like a switched-off one;
## stored charges stay castable and the partial fill is kept.
var locked: bool = false
## Mana already paid toward the NEXT charge. Survives deactivation.
var charge_mana: float = 0.0
## 0..1 partial fill of the next charge (drives the sidebar bar and pips),
## derived from charge_mana whenever the tribe feeds this spell.
var charge_progress: float = 0.0


## True while the tribe should pay mana into this spell: switched on, not locked
## and not already at max_charges. A full spell costs nothing (user spec).
func wants_mana() -> bool:
	return active and not locked and not is_full()


## Adds up to `amount` mana, capped by what this spell can still store, and
## converts every full charge_cost into a charge. Returns the mana actually
## taken — the caller hands the rest to the other spells.
func add_charge_mana(amount: float) -> float:
	var room: float = float(max_charges - charges) * charge_cost - charge_mana
	var take: float = minf(amount, maxf(room, 0.0))
	if take <= 0.0:
		return 0.0
	charge_mana += take
	while charge_mana >= charge_cost and not is_full():
		charge_mana -= charge_cost
		charges += 1
	if is_full():
		charge_mana = 0.0
	_sync_charge_progress()
	return take


func _sync_charge_progress() -> void:
	charge_progress = 0.0 if is_full() \
		else clampf(charge_mana / maxf(charge_cost, 0.001), 0.0, 1.0)


## Spell effect. Returns false when the cast cannot happen (e.g. lightning
## without a target in range) — the charge is then kept.
func execute(_tribe: Tribe, _target: Vector3, _ctx: SpellContext) -> bool:
	return false


## Runs execute() and consumes exactly one stored charge on success.
func cast(tribe: Tribe, target: Vector3, ctx: SpellContext) -> bool:
	if charges <= 0:
		return false
	if not execute(tribe, target, ctx):
		return false
	consume_charge()
	return true


## Verbraucht eine gespeicherte Ladung. Getrennt von cast(), weil die schweren
## Zauber ihren Effekt VERZOEGERT zuenden (effect_delay): die Ladung ist mit dem
## Wind-up weg, der Effekt kommt spaeter.
func consume_charge() -> void:
	if charges <= 0:
		return
	charges -= 1
	# Dropping out of "full" reopens the partial fill display.
	_sync_charge_progress()


func is_full() -> bool:
	return charges >= max_charges


## One fresh set of all twelve spells (phase 6 + 7c + 10k) — charges are per-tribe
## state, so every tribe gets its own instances (Tribe.set_spells).
static func create_default_set() -> Array[Spell]:
	return [
		FireballSpell.new(),
		LightningSpell.new(),
		SwarmSpell.new(),
		LandbridgeSpell.new(),
		TornadoSpell.new(),
		EarthquakeSpell.new(),
		VolcanoSpell.new(),
		FirestormSpell.new(),
		FlattenSpell.new(),
		SinkSpell.new(),
		SupertornadoSpell.new(),
		HypnosisSpell.new(),
		GolemSpell.new(),
	]


## The FULL set: the default set plus the demon golem (Zauber 14, 2026-11-16) and the
## Genesis golem (Zauber 15, 2026-11-17). Until 2026-11-21 the human player's alone; since
## then every tribe in the game gets it (Main), the AI too (AIGolems). The default set stays
## the thirteen spells the headless tests build their worlds with.
static func create_player_set() -> Array[Spell]:
	var set: Array[Spell] = create_default_set()
	set.append(DemonGolemSpell.new())
	set.append(GenesisGolemSpell.new())   # Zauber 15 (2026-11-17), also the player's alone
	set.append(TreeGrowthSpell.new())     # Zauber 16 "Baumwachstum" (2026-12-06), the AI too
	set.append(AngelGolemSpell.new())     # Zauber 17 "Engelsgolemin" (2026-12-19); the AI since 2026-12-21
	set.append(GodVisionSpell.new())      # Zauber 18 "Göttervision" (2026-12-22), not used by the AI
	set.append(StampedeSpell.new())       # Zauber 19 "Stampede" (2026-12-22), not used by the AI yet
	return set


## True for a spell without a range limit (Göttervision): no range ring, "unbegrenzt".
func unlimited_range() -> bool:
	return is_inf(cast_range)


## Zuendet einen Zaubereffekt VERZOEGERT (Phase 10k-Nachtrag). Die Schamanin ist
## nach ihrem 0,5-s-Wind-up wieder frei; die schweren Zauber (Vulkan, Erdbeben,
## Supertornado 1,0 s; Feuerregen, Absinken 0,5 s) treten erst danach ein.
##
## Ein winziger Traeger auf der Projektilliste statt einer Warteschlange auf der
## Schamanin — dasselbe Muster wie FirestormShower, und damit ueberlebt der Effekt
## auch ihren Tod im Wind-up-Nachlauf.
class DelayedEffect extends Node3D:
	var done: bool = false
	var _spell: Spell = null
	var _tribe: Tribe = null
	var _target: Vector3 = Vector3.ZERO
	var _ctx: SpellContext = null
	var _timer: float = 0.0

	func setup(spell: Spell, tribe: Tribe, target: Vector3, ctx: SpellContext,
			delay: float) -> void:
		_spell = spell
		_tribe = tribe
		_target = target
		_ctx = ctx
		_timer = maxf(delay, 0.0)
		position = target

	func tick(delta: float) -> void:
		if done:
			return
		_timer -= delta
		if _timer > 0.0:
			return
		done = true
		if _spell != null:
			_spell.execute(_tribe, _target, _ctx)
