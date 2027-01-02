class_name Golem extends Unit

## Golem (Zauber 13, 2026-09-06): eine beschworene Riesin — so hoch wie der
## Wachturm (GOLEM_HEIGHT), schlank (Koerperbox 1,55 m breit x 1,22 m tief, eigenes 3D-Modell
## statt Sprite), stark (GOLEM_HP), langsam im Angriff und zeitlich begrenzt.
##
## Kampf: Flaechenangriffe (Nutzervorgabe 2026-11-15), sobald das Ziel innerhalb
## GOLEM_REACH steht. Ihre Grundwerte (Schaden, Ziele, Abklingzeit, Ausholzeit, Clip,
## Flaeche) stehen in Balance.GOLEM_STAND_ATTACKS (stand_attack()):
##   HANDSCHLAG (slam) — sie bueckt sich und schlaegt beide Haende auf den Boden:
##     Schaden RUNDHERUM, ein Kreis um den Aufschlagpunkt GOLEM_SLAM_FORWARD vor
##     ihr; Ueberlebende werden je nach Groesse hochgewirbelt oder ins Rollen
##     gebracht, vom Golem weg.
##   TRITT (kick) — ein Fussballtritt: Schaden in einer SCHNEISE nach vorn
##     (GOLEM_KICK_LENGTH, dahinter GOLEM_KICK_BACK_SHARE davon). Mehr Schaden
##     und viel Rueckstoss.
##   TROMMELN (drum) und LUFTSCHLAG (swat) s. Balance.
##   SPRUNG (stomp, 2026-11-16) — sie springt auf der Stelle und landet auf beiden
##     Fuessen: Schaden rundherum um sie selbst (Trampelradius mal 5/3, doppelter
##     Trampelschaden, doppelt so viele Ziele wie das Trampeln). Nur aus dem Stand; nach der
##     Landung ist sie GEBUECKT und bleibt es oder richtet sich sofort wieder auf
##     (_tick_stance).
## Wahl (_choose_attack, seit 2026-11-16 nach erwartetem Schaden je Sekunde; frueher: stehen mindestens 3 Feinde in der
## Flaeche des Handschlags, schlaegt sie, sonst tritt sie. Alle Angriffe haben
## eine AUSHOLZEIT (windup): der Angriff wird angesetzt, der Schaden
## faellt erst beim Aufschlag der Animation — in der dann aktuellen Blickrichtung.
## Jedes feindliche Gebaeude in der Wirkflaeche verliert eine Zerstoerungsstufe.
## Sitzende (Bekehrung) werden wie beim Katapult mitgetroffen; eigene Einheiten
## nie. Ziele in Reichweite gehen immer vor dem Verfolgen weggeschleuderter
## (_tick_attack).
##
## Der Golem haelt sich NICHT an die Kampfgruppenregeln (3er-Ringe, Warteringe):
## `_is_ranged()` ist der vorhandene Schalter dafuer — kein _bind_to_fight, der
## Naechster-nach-Distanz-Scan, und der Gebaeudeangriff laeuft ueber
## _bombard_building (von aussen, ohne Raider-Platz). Luftziele lehnt er ab
## (Nahkampf).
##
## Lebenszeit GOLEM_LIFETIME, +GOLEM_LIFE_PER_KILL je Kill. Ein Kill hebt ausserdem
## seine Lebensobergrenze um GOLEM_MAX_HP_PER_KILL und heilt ihn um
## GOLEM_HP_PER_KILL (bis zur Obergrenze); danach zerfaellt er (golem_death) und
## versinkt.
##
## STUFEN (Nutzervorgabe 2026-11-15): nach GOLEM_LEVEL_KILLS Kills steigt er
## je eine Stufe auf (0 .. GOLEM_MAX_LEVEL). Je Stufe +20 s Lebenszeit, +3 Leben/s
## Dauerheilung (bis zur Lebensobergrenze), +5 Schaden und 20 % groesser als davor
## (aufgezinst, size_factor()). Reichweite und Wirkflaechen wachsen langsamer —
## 10 % je Stufe (reach_factor()) —, das Tempo mit der Wurzel der Groesse. Ab
## Stufe 1 (Balance.GOLEM_TRAMPLE_STAGE, wie alle Golemins) laeuft er durch Einheiten hindurch (ignores_unit_collision) und
## TRAMPELT Feinde unter seinem Koerper, solange er sich bewegt (_tick_trample).
## Auf der hoechsten Stufe laeuft die Lebenszeit nicht mehr ab, und er schlaegt
## auch nach Luftschiffen in Reichweite (ATTACK_SWAT, ein Huellentreffer je
## Schlag) und laeuft ihnen nach, wenn er sie zu Fuss erreichen kann. Kein Anhaenger: zaehlt nicht als Bevoelkerung
## (kein Mana, kein Wohnraum, haelt keinen Stamm am Leben), aber gegen den
## Einheiten-Hardcap. Immun gegen Bekehrung, Hypnose, Panik, Wurf und Rollen;
## brennt ohne Panik. KONTER: Feuer macht vollen Schaden, der Blitz doppelten, ein
## Katapult-Volltreffer mehr, je groesser er ist — nur der ausgewachsene Golem
## (100 m) ist dagegen gehaertet. Je Schadenstick trifft er hoechstens
## max_targets() Ziele.

const REACH: float = Balance.GOLEM_REACH
## The model (golem.glb and the placeholder alike) is BUILT 4 m tall.
## Since 2026-12-06 (user: "im spiel die 10% skalierung wieder rausnehmen ... breite und
## tiefe wieder normal gesetzt", with the refined model) the GOLEM is scaled EVENLY with
## MODEL_SCALE_Y: as tall as before (Balance.GOLEM_HEIGHT), no longer wider than the model.
## Until then all golems were scaled in WIDTH AND DEPTH with MODEL_SCALE (the build of a
## 5,25-m figure) and in HEIGHT with MODEL_SCALE_Y (10 percent less — she looked too
## slender, user 2026-11-15); the demon golem still is (its model is not refined yet;
## the Genesis golem's is since 2026-12-07 and is scaled evenly too). The squash is applied at the model root, above the
## skeleton, so it is a plain vertical scale in every pose.
## What lies WHERE follows the model (model_scale(): walk stride, seat, hands, feet), and
## since 2026-12-07 so does the body width the balance counts with (body_width_scale():
## the model's, factor 1 for all three golems; until then MODEL_SCALE, the squashed build).
## MODEL_SCALE is only the build of a 5,25-m figure now (Balance.GOLEM_BUILD_HEIGHT).
const MODEL_HEIGHT: float = 4.0
const MODEL_SCALE: float = Balance.GOLEM_BUILD_HEIGHT / MODEL_HEIGHT
const MODEL_SCALE_Y: float = Balance.GOLEM_HEIGHT / MODEL_HEIGHT
const BODY_HALF_WIDTH: float = Balance.GOLEM_BODY_HALF_WIDTH
const BODY_HALF_DEPTH: float = Balance.GOLEM_BODY_HALF_DEPTH
## The two attacks. The names double as animation clip names of the model.
const ATTACK_SLAM: StringName = &"slam"
const ATTACK_KICK: StringName = &"kick"
## The upward strike at an airship (maximum level only).
const ATTACK_SWAT: StringName = &"swat"
## Three hand hits on the ground (left, right, left) — the slam's longer variant.
const ATTACK_DRUM: StringName = &"drum"
## The jump on the spot (2026-11-16): she lands on both feet and the damage falls
## all around her. Struck only from standing — and it leaves her CROUCHED.
const ATTACK_STOMP: StringName = &"stomp"
## Damage categories of the attack table (column category): slam, kick, drum, swat — and trample,
## a multiple of the trample damage (from the height).
const CATEGORY_TRAMPLE: StringName = &"trample"
## Extra clips the model may bring for the same attacks: the kick with the other
## leg, and the level strike at an airship hovering at chest height.
const CLIP_KICK_LEFT: StringName = &"kick_l"
const CLIP_SWIPE: StringName = &"swipe"
const ATTACK_CLIPS: Array[StringName] = [
	&"slam", &"kick", &"kick_l", &"swat", &"swipe", &"drum", &"slam_low", &"drum_low", &"stomp"]
## The two stances (see Balance.GOLEM_STANCE_*): standing kicks, swats and walks;
## crouched slams and drums — faster, but rooted.
const STANCE_STAND: int = 0
const STANCE_CROUCH: int = 1
## Clips of the crouched stance: rest pose, bending down, getting up, and the two
## ground attacks starting and ending in the crouch.
const CLIP_CROUCH_IDLE: StringName = &"crouch_idle"
const CLIP_CROUCH_DOWN: StringName = &"crouch_down"
const CLIP_CROUCH_UP: StringName = &"crouch_up"
const CLIP_SLAM_LOW: StringName = &"slam_low"
const CLIP_DRUM_LOW: StringName = &"drum_low"
## Length of the stance-switch clips at speed 1 (golem_bewegung.mjs).
const STANCE_CLIP_LENGTH: float = 0.45
## The third stance (2026-11-17): SITTING, for every golem from GOLEM_SIT_MIN_HEIGHT.
## It is reached only through the crouch (stand -> crouch -> sit, and back the same
## way, ending standing) and ONLY BY HAND (sit_down / stand_up: key V, the sidebar
## button). From the first step down to the last step up she is sit-locked
## (is_sit_locked): no orders, no walking, no attacks. The numbers keep their order:
## a stance change always goes one step along 0 - 1 - 2 (_begin_stance).
const STANCE_SIT: int = 2
const CLIP_SIT_IDLE: StringName = &"sit_idle"
const CLIP_SIT_DOWN: StringName = &"sit_down"
const CLIP_SIT_UP: StringName = &"sit_up"
## Length of the sit-down / sit-up clips at speed 1 (golem_bewegung_niedlich_sitzen.mjs).
const SIT_CLIP_LENGTH: float = 1.5
## Death while seated or in the crab stand (clip sit_death, 1,4 s, keeps its end pose).
const CLIP_SIT_DEATH: StringName = &"sit_death"
## CRAB WALK (user spec 2026-11-18): with the switch "stationary" off a seated golem lifts her
## bottom (crab_up), crawls feet first on all fours (crab_idle / crab_walk, loops, blended like
## idle / walk) and sits down again (crab_down). She stays in STANCE_SIT the whole time; _crab
## tells the phase. Clip lengths at speed 1 (golem_bewegung_niedlich_krebs.mjs).
const CRAB_NONE: int = 0
const CRAB_UP: int = 1
const CRAB_STAND: int = 2
const CRAB_DOWN: int = 3
const CLIP_CRAB_UP: StringName = &"crab_up"
const CLIP_CRAB_IDLE: StringName = &"crab_idle"
const CLIP_CRAB_WALK: StringName = &"crab_walk"
const CLIP_CRAB_DOWN: StringName = &"crab_down"
## The airship strike in the crab stand: a headbutt backward with the head-shoe (1,0 s, impact at
## GOLEM_CRAB_AIR_IMPACT; without the clip the strike lands unseen).
const CLIP_CRAB_HEADBUTT: StringName = &"crab_headbutt"
## Turning in the crab stand (user spec 2026-11-18): the clip only shifts hands and feet, the game turns
## the figure. Left = counter-clockwise from above (like sit_turn_l). One loop (1,0 s) goes with
## CRAB_TURN_CLIP_ANGLE of turn about the middle of the seat, the same for all three golems — played at
## turn rate / that angle, nothing slides (golem_bewegung_niedlich_krebs.mjs, CRAB_TURN_WINKEL).
const CLIP_CRAB_TURN_L: StringName = &"crab_turn_l"
const CLIP_CRAB_TURN_R: StringName = &"crab_turn_r"
const CRAB_TURN_CLIP_ANGLE: float = 0.581   # rad per loop (33,3 degrees)
## Below this turn rate (rad/s) she counts as not turning.
const CRAB_TURN_MIN_RATE: float = 0.05
const CRAB_CLIP_LENGTH: float = 0.6
## Ground covered by one loop of crab_walk at 4 m (metres of the model, measured on the export).
const CRAB_CLIP_STRIDE: float = 1.029
## How often she looks for a goal while seated (airship, focus) and re-aims a crawl at a moving target.
const CRAB_THINK: float = 0.25
const CRAB_REPATH: float = 1.0
## Failed paths toward a target before she gives up and sits down.
const CRAB_MAX_FAILS: int = 3
## Chasing an airship of her own accord without a strike for this long, she lets it be for
## CRAB_IGNORE_TIME (no endless crawling after a ship she cannot catch; bug report 2026-11-18).
const CRAB_SHIP_GIVE_UP: float = 20.0
const CRAB_IGNORE_TIME: float = 10.0
## The stretch she does when she grows: clip name and its length at speed 1.
const CLIP_GROW: StringName = &"grow"
const GROW_CLIP_LENGTH: float = 1.0
## Growing on the seat: the stretched legs strike this share into the stretch (the clip
## sit_grow has them stretched out from 0,42 s of its 1,0 s).
const GROW_STRIKE_SHARE: float = 0.43
## Strike areas in the heading frame (along = forward, side = right), flat in XZ:
## slam = circle of SLAM_RADIUS around the point SLAM_FORWARD ahead,
## kick = lane -KICK_BACK <= along <= KICK_LENGTH, |side| <= KICK_HALF_WIDTH (the
## leg swings back first, so the lane reaches behind her too).
const SLAM_RADIUS: float = Balance.GOLEM_STAND_ATTACKS[&"slam"]["area"]
const SLAM_FORWARD: float = Balance.GOLEM_SLAM_FORWARD
const KICK_HALF_WIDTH: float = Balance.GOLEM_STAND_ATTACKS[&"kick"]["area"] * 0.5
const KICK_LENGTH: float = Balance.GOLEM_KICK_LENGTH
const KICK_BACK: float = Balance.GOLEM_KICK_LENGTH * Balance.GOLEM_KICK_BACK_SHARE
const STRIKE_COOLDOWN: float = Balance.GOLEM_STRIKE_COOLDOWN
## THE MODEL'S ATTACK CLIPS (golem_export.mjs) — model data, not balance: their length at
## speed 1 and when the impact falls in them. Every attack clip plays so fast that it fills
## the attack's cooldown exactly (user spec 2026-11-19: no standing idle in a fight, one
## value to balance); the damage falls with the impact, at the same share of the cooldown.
## The drum strikes three times (DRUM_HITS, from the crouch, clip drum_low); the stomp's
## impact is the landing; slam_low is the slam's clip.
const DRUM_HITS: Array[float] = [0.35, 0.8, 1.25]
const ATTACK_CLIP: Dictionary = {
	&"slam": {length = 0.9, impact = 0.35},
	&"kick": {length = 1.2, impact = 0.5},
	&"drum": {length = 1.7, impact = 0.35},
	&"stomp": {length = 1.0, impact = 0.6},
	&"swat": {length = 1.2, impact = 0.5},
}
## The crab stand's headbutt at an airship (clip crab_headbutt, 1,0 s; impact Balance.GOLEM_CRAB_AIR_IMPACT):
## it fills the swat's cooldown like every attack clip.
const CRAB_HEADBUTT_LENGTH: float = 1.0
## A swat still hits an airship that drifted this far beyond reach() during the
## wind-up (factor on the reach).
const SWAT_SLACK: float = 1.15
## Above this many remembered vertices the flatten memory drops what lies far
## behind the golem (see _prune_flatten_memory).
const FLATTEN_MEMORY_MAX: int = 6000
## How often the airship chase re-aims (s), and how close to the ship (share of
## reach()) the golem stops walking and just swats.
const AIR_CHASE_INTERVAL: float = 0.7
const AIR_CHASE_STAND: float = 0.8
## Fraction of REACH the golem walks in to when closing on a building (see
## Unit.stand_off_point / SiegeEngine.APPROACH_RANGE_FRACTION).
const APPROACH_RANGE_FRACTION: float = 0.85
## Wreck sink speed after the crumble (m/s), like the vehicle wrecks, and how
## long the collapse may play before the sinking starts.
const SINK_SPEED: float = 0.8
const SINK_DELAY: float = 1.2
## Summoning: the figure rises out of the ground over RISE_TIME (visual only —
## the unit acts from its first tick). RISE_DEPTH = its height.
const RISE_TIME: float = 0.9
## How fast the model's size follows a level-up (size factor per second).
const GROW_SPEED: float = 0.25
const RISE_DEPTH: float = Balance.GOLEM_HEIGHT + 0.2

# --- Model animation (assets/models/units/golem.glb) ---------------------------------
## Clip names the model may bring. All optional: a model without them (or the
## placeholder) still works, it just does not move its limbs.
const CLIP_IDLE: StringName = &"idle"
const CLIP_WALK: StringName = &"walk"
const CLIP_DEATH: StringName = &"death"
## Ground speed (m/s) the walk clip covers at speed scale 1 — the model's stride
## per cycle divided by the cycle length (golem_export.mjs reports 2,658 m per
## 1-s cycle at the 4-m model height), scaled with the figure. The clip is played
## faster or slower so the feet match the real speed.
const WALK_CLIP_SPEED: float = 2.658 * MODEL_SCALE_Y
## Cross-fade between clips (s), and the speed (m/s) above which she walks.
const CLIP_BLEND: float = 0.15
const WALK_THRESHOLD: float = 0.3

const C_STONE: Color = Color(0.46, 0.45, 0.43)
const C_STONE_DARK: Color = Color(0.32, 0.31, 0.3)
const C_STONE_LIGHT: Color = Color(0.58, 0.57, 0.54)

## Seconds of life left; the golem crumbles at zero (never at the maximum level).
var life_left: float = Balance.GOLEM_LIFETIME
## Kills credited to the golem (attacks AND trampling; each one extends the life).
var kills: int = 0
## Level 0 .. Balance.GOLEM_MAX_LEVEL (see level_for_kills).
var level: int = 0
## The spell context of the summoning (set by GolemSpell): the level-7 giant
## needs it to level the ground. Null (tests, odd spawns) = no levelling.
## Outer radius of the selection ring mesh (SelectionRingRenderer) at scale 1.
const SELECTION_RING_MESH_RADIUS: float = 0.34
var terrain_ctx: SpellContext = null
## The running ground-levelling morph and the seconds until the next check.
var _flatten_morph: TerrainMorph = null
var _flatten_timer: float = 0.0
## Heights the terrain had BEFORE this golem lowered it: vertex index -> height.
## The level he flattens to is the lowest NATURAL ground under him — without
## this memory his own pit would count as "the lowest spot", he would drag it
## along as he walks and cut the whole route down to the first shore he stood
## on (user report 2026-11-15).
var _flatten_natural: Dictionary = {}
## Growth steps beyond level 7 (see growth_steps_for_kills).
var growth_steps: int = 0

## Fraction of a health point the level regeneration has built up.
var _level_regen_frac: float = 0.0
## Position at the end of the previous tick (INF = none yet) — how far it walked.
var _tick_pos: Vector3 = Vector3.INF
## Heading at the end of the previous tick (ZERO = none yet) — how far it turned (the crab walk tramples
## turning on the spot as well, user spec 2026-11-20).
var _tick_heading: Vector3 = Vector3.ZERO
## Trample cooldowns: victim instance id -> seconds until it can be hit again.
var _trampled: Dictionary = {}
## The same for her OWN side under her feet (overdrive friendly fire) — apart, so it never fills
## the target cap the enemies are counted against.
var _trampled_friends: Dictionary = {}
## Size the model is drawn at right now; eases toward size_factor() on a level-up.
var _shown_size: float = 1.0

## She had to walk to her target (or came at it out of a march): she closes in to
## strike_distance() instead of stopping at the edge of her reach (user spec
## 2026-11-17). False while she fights from where she stands.
var _closing_in: bool = false
## Counts down to her next look whether the shaman or one who fights her deserves more attention than the
## target she picked herself (_priority_recheck, GOLEM_PRIORITY_RECHECK).
var _priority_timer: float = 0.0

## The attack that is wound up right now (&"" = none) and the seconds until it
## lands. `_pending_building` is the assault target that is guaranteed its stage.
var _pending_attack: StringName = &""
var _pending_time: float = 0.0
var _pending_building = null
## The airship a wound-up swat is aimed at.
var _pending_airship: Airship = null
## Seconds until the next attack may begin OUTSIDE the melee loop (the swat at
## an airship while idle or walking). Every wind-up resets it, so the overall
## cadence stays GOLEM_STRIKE_COOLDOWN whichever attack comes next.
var _air_cooldown: float = 0.0
## The airship the golem is walking after (maximum level, see _tick_air_chase),
## and the seconds until the chase looks again.
var _chase_ship: Airship = null
## The airship the player ordered her against standing (order_attack_airship, user report 2026-11-19):
## she walks under it and swats it, before any other — until it falls or another order comes.
var _ordered_ship: Airship = null
## Seated, not stationary: the distances of the enemy units in her aggro radius at the last look (_foe_closing_in).
var _crab_closing_seen: Dictionary = {}
## The look it was judged in, and the answer (called twice in one look, it must not compare with itself).
var _crab_closing_round: int = -1
var _crab_closing_last: bool = false
## The building an explicit ORDER sent her against (order_attack_building) — see
## has_ordered_building().
var _ordered_building = null
var _chase_timer: float = 0.0
## True only while the chase issues its own move order (see order_move).
var _own_order: bool = false

var _model: Node3D = null
## Burst at 1 km (explode_overdrive): no body left to show, the death sound is the burst.
var _exploded: bool = false
var _arm: Node3D = null
var _flag_mesh: MeshInstance3D = null
var _anim: AnimationPlayer = null
var _clip: StringName = &""
## Step sounds (_tick_steps): the clip and its phase (0..1) last frame, the skeleton.
var _step_clip: StringName = &""
var _step_phase: float = 0.0
var _step_skeleton: Skeleton3D = null
## Seconds until the delayed golem_grow plays (0 = none pending; _tick_grow_sfx).
var _grow_sfx_left: float = 0.0
## The body's real direction: it follows `facing` at turn_rate() (see
## _slew_heading). Unset (ZERO) until the first tick — then `facing` counts.
var _heading: Vector3 = Vector3.ZERO
## >= 0 while the attack choice is weighed as if already turned: the turn time
## it would really take (see _stomp_while_turning, turn_time_needed).
var _assumed_turn_time: float = -1.0
## The next kick uses the left leg (alternates with every kick) — still used for the low
## strike at an airship.
var _kick_left: bool = false
## The leg of the next kick on the ground (user spec 2026-11-18): +1 right (clip kick), -1 left
## (kick_l). Each leg has its own lane; the choice takes the leg that strikes more
## (_pick_kick_leg). _last_kick_side: the leg of the last kick (ties alternate).
## _kick_leg_locked: the next wind-up keeps kick_side as it is (felling trees).
var kick_side: float = 1.0
var _last_kick_side: float = -1.0
var _kick_leg_locked: bool = false
## A kick struck without turning first (_kick_while_turning): the body holds its heading until it lands.
var _kick_holds_heading: bool = false
## Which of the drum's hits lands next (0-based) while a drum is wound up.
var _pending_hit: int = 0
## Stance right now (STANCE_STAND / STANCE_CROUCH), the one a running switch
## leads to, the seconds that switch still takes (0 = none running), and how long
## she has been in the current stance (starts "long ago": the first switch is free).
var stance: int = STANCE_STAND
var _stance_target: int = STANCE_STAND
var _stance_switch: float = 0.0
var _stance_age: float = 1000.0
## She has been asked to sit (sit_down) and nothing has called her up since.
var _wants_sit: bool = false
## She has been called up from the sit (stand_up) and is not standing yet.
var _leaving_sit: bool = false
## Ground her feet still have to cover toward the free seat (find_seat) while she
## bends down.
var _sit_shift: Vector3 = Vector3.ZERO
## While seated: the middle of the seat (her logic position), its long axis (her
## heading), its half extents (x = across, y = along) — fixed when she sat down —,
## the units (and enemy vehicles) under it then, and the time to the next tick.
var _seat_center: Vector3 = Vector3.INF
var _seat_fwd: Vector3 = Vector3(0, 0, 1)
var _seat_half: Vector2 = Vector2.ZERO
var _sit_victims: Array = []
var _sit_damage_timer: float = 0.0
## While seated she never lies lower than this (the ground under feet, seat and
## hands when she sat down, see _seat_floor_height).
var _seat_floor_y: float = -INF
## The levelling under her while she sits down (TerrainMorph), if any.
var _sit_level_morph = null
## While seated (user spec 2026-11-18): the height the ground under her body evens out to (her
## feet's when she sat down; INF = none), the timer and the running step of that gradual levelling.
var _sit_level_y: float = INF
var _sit_level_timer: float = 0.0
var _sit_level_step = null
## The attacks of her limbs while she sits (GolemSitCombat) and the animation layers
## for them (GolemSitAnim; only with a model that has the clips).
var sit_combat: GolemSitCombat = null
## Off = no sit attacks (tests of the sit damage switch them off).
var sit_attacks_enabled: bool = true
var _sit_anim: GolemSitAnim = null
## Switch "stationary" (user spec 2026-11-18, sidebar): on = seated she never moves (as before);
## off = she crab-walks for orders and of her own accord. A fresh golem is stationary.
var sit_stationary: bool = true
## Crab walk: phase (CRAB_*), seconds left of crab_up / crab_down, the goal of a move order
## (INF = none), the unit / building / airship she crawls toward, the target the player ordered
## (it stays her focus after she sat down), the spot correction while she sits down, timers.
var _crab: int = CRAB_NONE
var _crab_time: float = 0.0
var _crab_goal: Vector3 = Vector3.INF
var _crab_target: Object = null
var _crab_focus: Object = null
var _crab_shift: Vector3 = Vector3.ZERO
var _crab_think: float = 0.0
var _crab_repath: float = 0.0
var _crab_aimed: Vector3 = Vector3.INF
var _crab_fails: int = 0
var _crab_wait: float = 0.0
## Seconds she has chased the current airship without a strike, and the targets she lets be for a
## while (instance id -> seconds left).
var _crab_chase_time: float = 0.0
var _crab_idle_time: float = 0.0
## Crawling backward (head first) right now, and the heading her goal asks for at the end (ZERO = any:
## she takes the way round that turns her less).
var _crab_backward: bool = false
var _crab_want_heading: Vector3 = Vector3.ZERO
var _crab_ignore: Dictionary = {}
## Enemy buildings she sat down on (from the stand or the crab walk): they take part of the sit damage.
var _sit_buildings: Array = []
## The airship strike in the crab stand: the ship it is wound up at, seconds to the impact,
## seconds to the next strike.
var _crab_air_ship: Airship = null
## Diagnostics (tests/diag_golem_sit_waves.gd): per attack kind [strikes, units hit, kills, damage dealt]
## — standing attacks, sit attacks, the crab headbutt, trampling and the sit damage.
var attack_stats: Dictionary = {}
## Diagnostics: damage she took, by the attacker's kind (unit_kind(); &"other" without an attacker).
var damage_taken: Dictionary = {}
var _crab_air_time: float = 0.0
var _crab_air_cooldown: float = 0.0
## The stomp has landed and its clip is still settling into the crouch: once it
## has played out she decides whether to stay down or get up again (_tick_stance).
var _stomp_landed: bool = false
## Off = she never jumps of her own accord (the tests of the plain stance change
## switch the stomp off; `_wind_up(ATTACK_STOMP)` still works).
var stomp_enabled: bool = true
## Tests: the body height the knockback chances are read at (-1 = the real one).
var knock_height_override: float = -1.0
## She has grown and still owes the stretch (it starts once the running attack
## animation is through), the seconds a running stretch still takes, and the
## seconds the current attack clip still plays.
var _stretch_queued: bool = false
## Seconds the seated stretch (sit_grow) still runs.
var _sit_stretch_left: float = 0.0
var _stretch_time: float = 0.0
var _attack_anim_left: float = 0.0
## Strike swing progress of the placeholder arms (0 = just begun, 1 = at rest).
var _arm_anim: float = 1.0
var _rise: float = 0.0
var _dead_time: float = 0.0
var _last_pos: Vector3 = Vector3.INF
## The body's heading angle at the last visual tick (the crab turn clips play by the real turn rate).
var _last_heading_angle: float = INF


func _init() -> void:
	max_health = Balance.GOLEM_HP
	health = max_health
	speed = Balance.GOLEM_SPEED
	push_immune = true                 # infantry does not shove the giant around
	vehicle_separation = Balance.GOLEM_SEPARATION   # ...but big bodies keep apart
	joins_idle_groups = false          # never docks onto idle 6-packs
	counts_population = false          # a construct, not a believer


# --- Identity & rules --------------------------------------------------------------

func unit_kind() -> StringName:
	return &"golem"


func is_golem() -> bool:
	return true


func display_name() -> String:
	return "Golemin"


## The radius she picks her fights in grows with her body (user report
## 2026-11-15: the grown golem hardly attacked anything on her own any more —
## the plain 8 m lay INSIDE her own reach by then). Capped, or the 100-m giant
## would see the whole map. Never below GOLEM_AGGRO_MIN_REACH_SHARE of her reach (user spec 2026-12-15,
## the overdrive: 500 m reach, 60 m aggro).
func aggro_radius() -> float:
	return maxf(minf(AGGRO_RADIUS * size_factor(), Balance.GOLEM_AGGRO_MAX),
		reach() * Balance.GOLEM_AGGRO_MIN_REACH_SHARE)


## The golem's vital numbers for the sidebar panel (shown while it is selected):
## stage and the kills to the next one, size, health, lifetime.
func status_text() -> String:
	var next: String = ""
	var at: int = panel_stage()
	if level < Balance.GOLEM_MAX_LEVEL:
		next = "   noch %d Kills bis Stufe %d" % [kills_for_level(level + 1) - kills, at + 1]
	elif growth_steps < max_growth_steps():
		var base: int = kills_for_level(Balance.GOLEM_MAX_LEVEL)
		next = "   noch %d Kills bis Stufe %d" % [base + kills_for_growth_steps(growth_steps + 1) - kills, at + 1]
	elif overdrive_active() and not overdrive_complete():
		# Overdrive (user spec 2026-12-15): when the next growth spurt comes. Without it nothing grows past 80 m.
		next = "   noch %d Kills bis Stufe %d (Overdrive)" % [
			kills_for_overdrive_steps(overdrive_steps() + 1) - kills, at + 1]
	var life: String = "unbegrenzt" if level >= Balance.GOLEM_FINAL_BONUS_LEVEL \
		else "%d s" % int(ceil(maxf(life_left, 0.0)))
	return status_lines("%s   Stufe %d/%d%s" % [display_name(), at, panel_max_stage(), next], "Lebenszeit: %s" % life)


## Her stage for the panel (user spec 2026-12-21, display only): the kill levels 0..7, then one stage
## per growth step to 80 m (28), with the fox mage's overdrive one per growth spurt to 1 km (61).
func panel_stage() -> int:
	return level + growth_steps + overdrive_steps()


## The last stage she can reach: 28 at 80 m, with the overdrive 61 at 1 km.
func panel_max_stage() -> int:
	var top: int = Balance.GOLEM_MAX_LEVEL + max_growth_steps()
	return top + max_overdrive_steps() if overdrive_active() else top


## The panel's lines, the same for all three golems (user spec 2026-11-18): the head (name, step, what
## comes next), size and health, healing and walking speed, then `extra` (lifetime, wood; may be empty)
## with the target cap (since 2026-11-23 for all three: the base count, and once she can sit the count of
## her sit attacks), then kills and stance.
func status_lines(head: String, extra: String) -> String:
	var targets: String = "Ziele: %d" % max_targets()
	if can_sit():
		targets += " (sitzend %d)" % sit_max_targets()
	var line4: String = targets if extra == "" else "%s   %s" % [extra, targets]
	return "%s\nGröße: %.1f m   Leben: %d/%d\nHeilung: %.1f LP/s   Tempo: %.1f m/s\n%s\nKills: %d   Haltung: %s" % [
		head, height_m(), health, max_health, regen_per_second(), current_speed(), line4, kills, stance_name()]


## Her target cap seated: the base count times GOLEM_SIT_MULT_TARGETS, rounded down (what a sit attack with
## the full share strikes; GolemSitCombat.max_targets applies each attack's own share on top).
func sit_max_targets() -> int:
	return maxi(int(floor(float(max_targets()) * Balance.GOLEM_SIT_MULT_TARGETS + 0.000001)), 1)


## Her mana upkeep per second (user spec 2026-11-18, all golems): mana_upkeep_share() of her tribe's gross
## income (the population's, Tribe.mana_rate — no bonus mana such as the ritual chamber's) plus
## GOLEM_MANA_UPKEEP_FLAT.
func mana_upkeep_rate() -> float:
	var income: float = tribe.mana_rate() if tribe != null else 0.0
	return mana_upkeep_share() * income + mana_upkeep_flat()


## The flat part of her upkeep per second (the angel golem overrides it).
func mana_upkeep_flat() -> float:
	return Balance.GOLEM_MANA_UPKEEP_FLAT


## Share of the gross income she costs: GOLEM_MANA_UPKEEP_SHARE (golem and demon golem; the genesis golem
## overrides it).
func mana_upkeep_share() -> float:
	return Balance.GOLEM_MANA_UPKEEP_SHARE


## Pays her upkeep for `delta` — the forester's pattern: a claim on the tribe's income, paid before any
## spell charges. A tribe that earns less gives what it earns; no debt is left that would run on after her
## death.
func _pay_upkeep(delta: float) -> void:
	if tribe == null or delta <= 0.0:
		return
	var granted: float = tribe.claim_upkeep_rate(mana_upkeep_rate())
	tribe.consume_mana(granted * delta)


## Golems take no part in the ordinary units' rest healing (REGEN_RATE after REGEN_DELAY out of combat;
## user spec 2026-11-18) — their own healing (regen_per_second, from GOLEM_BASE_REGEN on) runs through
## every fight instead. The combat-free time still counts.
func _tick_regen(delta: float) -> void:
	_no_combat_timer += delta


## The healing over time still running (demon golem: kills and growth steps; Genesis golem: his braves):
## one entry per heal, x = seconds left, y = health per second. They run side by side (stacking).
var _heal_stacks: Array[Vector2] = []
var _heal_frac: float = 0.0


func _tick_kill_heal(delta: float) -> void:
	if _heal_stacks.is_empty() or delta <= 0.0:
		return
	for i in range(_heal_stacks.size() - 1, -1, -1):
		var s: Vector2 = _heal_stacks[i]
		_heal_frac += s.y * minf(delta, s.x)
		s.x -= delta
		if s.x <= 0.0:
			_heal_stacks.remove_at(i)
		else:
			_heal_stacks[i] = s
	if _heal_frac >= 1.0:
		var heal: int = int(_heal_frac)
		_heal_frac -= float(heal)
		health = mini(health + heal, max_health)


## Starts a heal of `amount` health spread over `duration` seconds; it runs beside
## all others (stacking).
func _add_heal_over_time(amount: int, duration: float) -> void:
	if amount > 0 and duration > 0.0:
		_heal_stacks.append(Vector2(duration, float(amount) / duration))


## Leben, das die Heilung ueber Zeit noch nachliefert (fuer die Anzeige).
func pending_kill_heal() -> float:
	var left: float = _heal_frac
	for s in _heal_stacks:
		left += s.x * s.y
	return left


# --- Animals (plans/10p stage 3b) -------------------------------------------------------

## A golem attacks an animal with her standing attacks: the kick when it stands in a leg's
## lane, the stomp when it stands in her stomp circle (the landing hits every animal in the
## zone, _strike_animals). Not while she sits. Her trample still hits them on the way.
func can_hunt_animals() -> bool:
	return not is_sit_locked()


## A blow on its way, a stance change or a stretch: wait for it.
func _hunt_busy(delta: float) -> bool:
	if _pending_attack != &"" or is_switching_stance() or is_stretching():
		_attack_cooldown -= delta
		return true
	return false


func _hunt_reach() -> float:
	var r: float = _kick_extent().x * 0.8
	if stomp_enabled:
		r = maxf(r, stomp_radius() * 0.8)
	return maxf(r, Balance.HUNT_MELEE_REACH)


func _hunt_in_reach(a: Animal, delta: float) -> void:
	_attack_cooldown -= delta
	if _attack_cooldown > 0.0:
		return
	if stance != STANCE_STAND:
		if stance_settled():
			_begin_stance(STANCE_STAND)   # up from the crouch a stomp left her in
		return
	if not is_turned_to_facing():
		return   # still turning toward it
	var frame: Array[Vector3] = _heading_frame()
	var kind: StringName = &""
	var keep: float = kick_side
	for side in [kick_side, -kick_side]:
		kick_side = side
		if _in_hit_zone(ATTACK_KICK, a.position, frame[0], frame[1]):
			kind = ATTACK_KICK
			break
	if kind == &"":
		kick_side = keep
		if can_stomp() and _in_hit_zone(ATTACK_STOMP, a.position, frame[0], frame[1]):
			kind = ATTACK_STOMP
	if kind == &"":
		_hunt_walk(a.position, delta)   # in no zone yet: a step closer
		return
	_hunt_striking = true
	if kind == ATTACK_KICK:
		_kick_leg_locked = true   # the leg whose lane holds the animal
	_wind_up(kind)


func _is_combatant() -> bool:
	return true


## The existing "no melee groups" switch (see class doc). Side effects handled
## here: airborne targets are refused in _begin_attack, buildings are struck from
## outside in _bombard_building.
func _is_ranged() -> bool:
	return true


func renders_as_sprite() -> bool:
	return false   # own 3D model


func is_conversion_immune() -> bool:
	return true


func is_hypnosis_immune() -> bool:
	return true


func is_panic_immune() -> bool:
	return true


func can_crew_siege() -> bool:
	return false


func can_garrison() -> bool:
	return false


## Fire is a counter again (user spec 2026-11-15): the golem burns like every
## unit (still without panic). Only the hardened one is fire-resistant.
func burn_damage_per_second() -> float:
	return Balance.GOLEM_BURN_DPS if is_hardened() else super.burn_damage_per_second()


## Lightning strikes the golem twice as hard — except the hardened one.
func lightning_damage(base: int) -> int:
	return base if is_hardened() else int(round(float(base) * Balance.GOLEM_LIGHTNING_MULT))


## A catapult hits his BODY (see SiegeShot._shockwave) — in the crab stand all of it.
func body_hit_radius() -> float:
	return collision_radius()


## Area spells, lava and the tornado hit her body too, not her middle (user spec 2026-12-22): her
## body circle, seated or in the crab stand the wider target circle.
func hit_radius() -> float:
	return maxf(collision_radius(), target_radius())


## Every second in lava costs her twice what it costs others (user spec 2026-12-22), hardened or not.
func lava_contact_damage() -> int:
	return Balance.LAVA_GOLEM_CONTACT_DAMAGE


## A catapult's DIRECT hit — the stone lands inside his body circle — hurts more
## the bigger he is: from the plain shock damage at the starting size linearly up
## to GOLEM_SIEGE_DAMAGE_MAX just below 100 m. The full-grown golem takes at most
## GOLEM_SIEGE_DAMAGE_FULL_SIZE. A stone that only grazes him with its shock ring
## does the plain damage.
func siege_shock_damage(base: int, dist: float) -> int:
	if dist > maxf(trample_radius(), 1.0):
		return base
	var scaled: int = siege_damage_for_height(base, height_m())
	return mini(scaled, Balance.GOLEM_SIEGE_DAMAGE_FULL_SIZE) if is_hardened() else scaled


static func siege_damage_for_height(base: int, height: float) -> int:
	var k: float = clampf((height - Balance.GOLEM_HEIGHT)
		/ (Balance.GOLEM_MAX_HEIGHT - Balance.GOLEM_HEIGHT), 0.0, 1.0)
	return int(round(lerpf(float(base), float(Balance.GOLEM_SIEGE_DAMAGE_MAX), k)))


## Extra range of catapults and the firewarriors on an airship's deck against `u` (user spec 2026-11-23):
## GOLEM_RANGED_REACH_BONUS for every full GOLEM_RANGED_REACH_STEP metres of a golem's height; 0 for
## anything that is not a golem. `per_step`: metres per step (the cannon tank has its own).
static func ranged_reach_bonus(u, per_step: float = Balance.GOLEM_RANGED_REACH_BONUS) -> float:
	if not is_instance_valid(u) or not (u is Golem):
		return 0.0
	var steps: float = floorf((u as Golem).height_m() / Balance.GOLEM_RANGED_REACH_STEP + 0.000001)
	return steps * per_step


## Largest ranged_reach_bonus of any enemy golem of `tribe` (scans widen by it); 0 without one.
static func max_ranged_reach_bonus(mgr, tribe: int) -> float:
	var best: float = 0.0
	if not (mgr is UnitManager):
		return best
	for v in (mgr as UnitManager).vehicles:
		if is_instance_valid(v) and v is Golem and v.tribe_id != tribe and v.state != State.DEAD:
			best = maxf(best, ranged_reach_bonus(v))
	return best


## How much harder her blows hit other golems (user spec 2026-11-23): by her own height, 1 at the
## starting size, 4 at 80 m, 6 at 120 m, linear between (Balance.GOLEM_VS_GOLEM_DAMAGE_MULT).
func golem_damage_mult() -> float:
	return golem_damage_mult_for_height(height_m())


## What one of her blows is worth against `u` in her attack choice: another golem takes it multiplied.
func golem_hit_mult(u) -> float:
	return golem_damage_mult() if u is Golem and u != self else 1.0


## Target priority (user spec 2026-12-06): how much of her attention the enemy `u` gets. One that fights
## her right now (fights_me) GOLEM_ATTACKER_WEIGHT times as much as one that does not; the enemy shaman
## always the most (GOLEM_SHAMAN_WEIGHT). In the attack choice its damage counts that many times, in the
## choice of target and the order of the target cap its distance counts that much less (attention_dist).
func foe_weight(u) -> float:
	if u is Shaman:
		return Balance.GOLEM_SHAMAN_WEIGHT
	return Balance.GOLEM_ATTACKER_WEIGHT if fights_me(u) else 1.0


## Does `u` fight her right now: its target is she, it fights (striking or shooting — not walking up),
## and it does not wait in the second row of her melee ring?
func fights_me(u) -> bool:
	if not (u is Unit) or not is_instance_valid(u) or u == self:
		return false
	var x: Unit = u as Unit
	return x.state == State.ATTACK and x.attack_target == self and x._in_melee and not x._combat_waiting


## The distance to `u` (to the rim of a big body) as her attention sees it: divided by foe_weight.
func attention_dist(u: Unit) -> float:
	return reach_dist_to(u) / foe_weight(u)


## Damage `amount` dealt to `u` as her attack choice values it (foe_weight times as much).
func weighted_damage(u, amount: float) -> float:
	return amount * foe_weight(u)


static func golem_damage_mult_for_height(h: float) -> float:
	var pts: Array = Balance.GOLEM_VS_GOLEM_DAMAGE_MULT
	if h <= float(pts[0][0]):
		return float(pts[0][1])
	for i in range(1, pts.size()):
		var h1: float = float(pts[i][0])
		if h <= h1:
			var h0: float = float(pts[i - 1][0])
			return lerpf(float(pts[i - 1][1]), float(pts[i][1]), (h - h0) / (h1 - h0))
	return float(pts[pts.size() - 1][1])


## True once the body has reached GOLEM_MAX_HEIGHT (no growth step left).
func is_full_size() -> bool:
	return level >= Balance.GOLEM_MAX_LEVEL and growth_steps >= max_growth_steps()


## Hardened: fire at most GOLEM_BURN_DPS, plain lightning, catapult hits capped. The full-grown
## golem (and whatever each kind calls full size); the angel golem from her own height on, without
## the full-size bonuses (user spec 2026-12-21).
func is_hardened() -> bool:
	return is_full_size()


func burn_fx_scale() -> float:
	return 2.5 * size_factor()


func burn_fx_height() -> float:
	return Balance.GOLEM_HEIGHT * 0.75 * size_factor()


## Too heavy to be thrown, rolled or shoved (damage still applies).
func throw_airborne(_velocity: Vector3, _fall_damage: int = 0,
		_force: bool = false) -> void:
	pass


func start_roll(_dir: Vector3, _duration: float = MINI_ROLL_DURATION,
		_initial_speed: float = 0.0, _stumble: bool = false) -> void:
	pass


func displace(_dir: Vector3, _dist: float) -> void:
	pass


## Bugfix 2026-11-16: golems walking along the shore died without a fight. A
## shore cell counts as walkable while the mean of its corners is above the sea,
## so a point on it can lie at the waterline; any terrain change nearby then
## drowned whoever stood there - and the giant's own levelling is such a change,
## at his feet, every few seconds, lowering the shore towards the waterline.
## So the golem drowns only when the ground under him lies GOLEM_DROWN_DEPTH
## below the waterline - deeper than any walkable cell can dip (mean of the
## corners above the sea, at most MAX_SLOPE apart: never below SEA_LEVEL - 0.75).
## Wading along the shore is safe; sinking the land under him still kills him.
## (The giant's levelling also leaves the shore alone now: _next_to_water.)
func is_flooded_on(td: TerrainData) -> bool:
	if crosses_water():
		return false   # from 30 m on she wades through any water (user spec 2026-11-18)
	return td.get_height(position.x, position.z) \
		<= TerrainData.SEA_LEVEL - Balance.GOLEM_DROWN_DEPTH


## From GOLEM_WATER_WALK_HEIGHT on she does not drown and walks through water (user spec
## 2026-11-18): on the sea bed, straight lines only (giant_line_clear with water allowed).
func crosses_water() -> bool:
	return height_m() >= Balance.GOLEM_WATER_WALK_HEIGHT - 0.0001


## Whole hull is clickable; the selection ring encloses the body.
func pick_size_m() -> Vector2:
	return Vector2(body_half_width() * 2.0, Balance.GOLEM_HEIGHT) * size_factor()


## The pick rect is framed by the 3D BODY BOX (heading frame, world up), not by the
## billboard formula of the sprites: that one stacks the height along the CAMERA up
## axis, and for a 30-120 m figure standing below the bottom edge of the screen it
## threw a rect over half the screen — the golem landed in box selects although it
## was neither visible nor inside the box (user report 2026-11-26).
func pick_world_points() -> PackedVector3Array:
	var fwd: Vector3 = heading()
	var right: Vector3 = Vector3(-fwd.z, 0.0, fwd.x)
	var s: float = size_factor()
	var half_w: float = body_half_width() * s
	var half_d: float = body_half_depth() * s
	var up: Vector3 = Vector3(0.0, height_m(), 0.0)
	# Seated (and in the crab stand) her standpoint is the middle of the seat and
	# the legs reach forward to the feet: the box runs from the seat to the toes.
	var front: float = half_d
	if _seat_center != Vector3.INF or is_crabbing():
		front += seat_back_m()
	var pts: PackedVector3Array = PackedVector3Array()
	for sd in [-half_d, front]:
		for sw in [-half_w, half_w]:
			var foot: Vector3 = position + fwd * sd + right * sw
			pts.append(foot)
			pts.append(foot + up)
	return pts


func selection_ring_scale() -> float:
	return 2.43 * size_factor()   # ring radius 0,83 m around the 1,55-m-wide body


## Radius of the selection ring (the ring mesh is 0,34 m at scale 1).
func selection_ring_radius() -> float:
	return SELECTION_RING_MESH_RADIUS * selection_ring_scale()


## The ring as drawn: seated or in the crab stand it shows her target circle (user spec 2026-11-20 — since the
## sit factor fell below 2 the ring was larger than the circle enemies strike); standing the plain ring (there the
## target circle is half of it on purpose). selection_ring_radius() itself stays (target radius, sit levelling).
func selection_ring_extents() -> Vector2:
	if _seat_center != Vector3.INF or is_crabbing():
		var s: float = target_radius() / SELECTION_RING_MESH_RADIUS
		return Vector2(s, s)
	return super.selection_ring_extents()


## Others strike her as a big object (user spec 2026-11-16): they are in range
## once within their range of a circle half the selection ring's radius
## (GOLEM_TARGET_RADIUS_SHARE) — they attack from further away instead of
## crowding right under her. The giant levels the ground only in this circle.
func target_radius() -> float:
	# (times body_footprint_scale: her body's footprint, user spec 2026-12-06)
	var r: float = selection_ring_radius() * Balance.GOLEM_TARGET_RADIUS_SHARE * body_footprint_scale()
	if is_crabbing():
		# In the crab stand her whole body is the target (user spec 2026-11-18).
		return maxf(r * Balance.GOLEM_SIT_TARGET_RADIUS_FACTOR, crab_body_radius())
	return r * Balance.GOLEM_SIT_TARGET_RADIUS_FACTOR if _seat_center != Vector3.INF else r


# --- Lifetime -----------------------------------------------------------------------

func tick(delta: float) -> void:
	super.tick(delta)
	_tick_grow_sfx(delta)
	if state != State.DEAD and not doomed:
		_pay_upkeep(delta)
		_tick_kill_heal(delta)
	if state != State.DEAD:
		_slew_heading(delta)
		_tick_stance(delta)
		_tick_crab(delta)
		_tick_stretch(delta)
	_tick_pending_attack(delta)
	if state != State.DEAD and not doomed and not garrison_housed:
		_tick_sit_damage(delta)
		_tick_sit_combat(delta)
		_tick_air_strike(delta)
		_tick_air_chase(delta)
		_tick_level_regen(delta)
		_tick_trample(delta)
		_tick_flatten(delta)
		_tick_sit_levelling(delta)
		_tick_golem_separation(delta)   # after the trampling: being pushed is not walking
		# From the final-bonus level on the lifetime no longer runs out (user spec).
		if has_lifetime():
			life_left -= delta
			if life_left <= 0.0:
				_crumble()
	if state == State.IDLE:
		_closing_in = false
	if _seat_center != Vector3.INF and position.y < _seat_floor_y:
		position.y = _seat_floor_y
		_sync_soa_pos()
	_tick_pos = position
	_tick_heading = heading()
	_tick_visual(delta)


# --- Levels -------------------------------------------------------------------------

## Kills needed for `p_level` in total: the sum of GOLEM_LEVEL_KILLS up to it
## (5, 11, 18, 25, 33, 42 and 87 for the giant).
static func kills_for_level(p_level: int) -> int:
	var kills_needed: int = 0
	for i in range(mini(p_level, Balance.GOLEM_LEVEL_KILLS.size())):
		kills_needed += Balance.GOLEM_LEVEL_KILLS[i]
	return kills_needed


## Most targets ONE damage tick of the golem strikes (slam, kick; trampling: per
## second): GOLEM_MAX_TARGETS by level, plus GOLEM_GROWTH_TARGETS_PER_STEP for every growth step
## beyond level 7, summed and rounded down (1,5 since 2026-11-23), and GOLEM_FULL_SIZE_TARGETS
## more for the full-grown golem (80 m; 0 since 2026-11-23).
static func max_targets_for(p_level: int, p_growth_steps: int) -> int:
	var table: Array[int] = Balance.GOLEM_MAX_TARGETS
	var full_size: bool = p_level >= Balance.GOLEM_MAX_LEVEL and p_growth_steps >= max_growth_steps()
	return table[clampi(p_level, 0, table.size() - 1)] \
		+ int(floor(float(p_growth_steps) * Balance.GOLEM_GROWTH_TARGETS_PER_STEP + 0.000001)) \
		+ (Balance.GOLEM_FULL_SIZE_TARGETS if full_size else 0)


## Plus GOLEM_OVERDRIVE_TARGETS per overdrive step.
func max_targets() -> int:
	return max_targets_for(level, growth_steps) + Balance.GOLEM_OVERDRIVE_TARGETS * overdrive_steps()


# --- The attack table (Balance.GOLEM_STAND_ATTACKS, user spec 2026-11-19) ------------

## The row of the standing attack `kind` in the attack table (empty for anything else).
static func stand_attack(kind: StringName) -> Dictionary:
	return Balance.GOLEM_STAND_ATTACKS.get(kind, {})


## Length of the model's clip of the attack `kind` at speed 1 (seconds, ATTACK_CLIP).
static func clip_length(kind: StringName, fallback: float = 0.0) -> float:
	return float(ATTACK_CLIP.get(kind, {}).get("length", fallback))


## Share of the base target count (max_targets) the attack `kind` strikes, in
## per cent (column targets): slam (and trampling) the base, kick 40 % fewer, drum a
## quarter more, stomp twice as many — twice the trampling's (user spec 2026-11-16).
static func target_percent(kind: StringName) -> int:
	return int(stand_attack(kind).get("targets", 100))


## The cap for ONE landing of the attack `kind`: its share of the base count,
## rounded DOWN, at least one.
func max_targets_of(kind: StringName) -> int:
	return maxi(max_targets() * target_percent(kind) / 100, 1)


## Permanent healing per second right now: GOLEM_BASE_REGEN, GOLEM_LEVEL_REGEN per level,
## GOLEM_GROWTH_REGEN per growth step, and GOLEM_FULL_SIZE_REGEN on top for the full-grown golem.
func regen_per_second() -> float:
	var regen: float = Balance.GOLEM_BASE_REGEN + Balance.GOLEM_LEVEL_REGEN * float(level) \
		+ Balance.GOLEM_GROWTH_REGEN * float(growth_steps) \
		+ Balance.GOLEM_OVERDRIVE_REGEN * float(overdrive_steps())
	return regen + Balance.GOLEM_FULL_SIZE_REGEN if is_full_size() else regen


## Health ceiling right now: GOLEM_MAX_HP_CAP, plus GOLEM_GROWTH_MAX_HP for every
## growth step beyond level 7.
func max_health_cap() -> int:
	if level < Balance.GOLEM_MAX_LEVEL:
		return Balance.GOLEM_MAX_HP_CAP
	return Balance.GOLEM_MAX_HP_CAP + Balance.GOLEM_GIANT_MAX_HP + Balance.GOLEM_GROWTH_MAX_HP * growth_steps \
		+ (Balance.GOLEM_FULL_SIZE_MAX_HP if is_full_size() else 0) \
		+ Balance.GOLEM_OVERDRIVE_MAX_HP * overdrive_steps()


## Level a golem with `p_kills` kills has reached.
static func level_for_kills(p_kills: int) -> int:
	var lvl: int = 0
	while lvl < Balance.GOLEM_MAX_LEVEL and p_kills >= kills_for_level(lvl + 1):
		lvl += 1
	return lvl


## How much bigger than a fresh golem a golem of `p_level` is: every level is
## GOLEM_LEVEL_GROWTH bigger than the one before (compounded, user spec —
## 1,2 ^ level: level 5 is 2,49 times the starting size).
static func size_factor_for(p_level: int) -> float:
	var regular: int = mini(p_level, Balance.GOLEM_FINAL_BONUS_LEVEL)
	var f: float = pow(1.0 + Balance.GOLEM_LEVEL_GROWTH, float(regular))
	if p_level > Balance.GOLEM_FINAL_BONUS_LEVEL:
		# Level 7, the giant: half as big again (user spec).
		f *= pow(1.0 + Balance.GOLEM_TOP_LEVEL_GROWTH,
			float(p_level - Balance.GOLEM_FINAL_BONUS_LEVEL))
	return f


## Ground speed at `p_level`: the stride grows with the body, the cadence eases
## off with it (speed ~ square root of the size) — deliberately modest.
static func speed_for(p_level: int) -> float:
	return speed_for_size(size_factor_for(p_level))


## Ground speed of ANY golem of this size (user spec 2026-11-17: the same size
## walks equally fast): the root of the size up to the giant's (level 7), beyond
## it only GOLEM_GROWTH_SPEED_EXPONENT of the growth.
static func speed_for_size(s: float) -> float:
	var giant: float = size_factor_for(Balance.GOLEM_MAX_LEVEL)
	var v: float = Balance.GOLEM_SPEED * sqrt(minf(s, giant))
	if s > giant:
		v *= pow(s / giant, Balance.GOLEM_GROWTH_SPEED_EXPONENT)
	return v


## Growth steps a golem with `p_kills` kills has taken BEYOND level 7: one per
## GOLEM_GROWTH_KILLS, until the body would pass GOLEM_MAX_HEIGHT.
static func growth_steps_for_kills(p_kills: int) -> int:
	var extra: int = p_kills - kills_for_level(Balance.GOLEM_MAX_LEVEL)
	var steps: int = 0
	while steps < max_growth_steps() and extra >= kills_for_growth_step(steps + 1):
		extra -= kills_for_growth_step(steps + 1)
		steps += 1
	return steps


## Kills growth step `step` (1 = the first after level 7) costs by itself (user spec 2026-11-18):
## GOLEM_GROWTH_KILLS_RISE more than the step before, rounded down, from the GOLEM_GROWTH_KILLS of level 7.
static func kills_for_growth_step(step: int) -> int:
	var k: int = Balance.GOLEM_GROWTH_KILLS
	for i in range(step):
		k = int(floor(float(k) * (1.0 + Balance.GOLEM_GROWTH_KILLS_RISE) + 0.000001))
	return k


## Kills the first `steps` growth steps cost together (beyond level 7).
static func kills_for_growth_steps(steps: int) -> int:
	var total: int = 0
	for s in range(1, steps + 1):
		total += kills_for_growth_step(s)
	return total


## The step at which the body reaches GOLEM_MAX_HEIGHT (its size is clamped there).
static func max_growth_steps() -> int:
	var room: float = max_size_factor() / size_factor_for(Balance.GOLEM_MAX_LEVEL)
	if room <= 1.0:
		return 0
	return int(ceil(log(room) / log(1.0 + Balance.GOLEM_GROWTH_SIZE) - 0.000001))


## Size factor at which the figure is GOLEM_MAX_HEIGHT tall.
static func max_size_factor() -> float:
	return Balance.GOLEM_MAX_HEIGHT / Balance.GOLEM_HEIGHT


func size_factor() -> float:
	var f: float = minf(size_factor_for(level)
		* pow(1.0 + Balance.GOLEM_GROWTH_SIZE, float(growth_steps)), max_size_factor())
	var od: int = overdrive_steps()
	if od > 0:
		f = minf(max_size_factor() * pow(1.0 + Balance.GOLEM_OVERDRIVE_GROWTH, float(od)),
			Balance.GOLEM_OVERDRIVE_MAX_HEIGHT / Balance.GOLEM_HEIGHT)
	return f


# --- Overdrive (user spec 2026-12-10; Balance.GOLEM_OVERDRIVE_*) -----------------------------
## Since 2026-12-15 no options switch any more: the fox mage's boon, for the golems of her tribe
## (Tribe.golem_overdrive, overdrive_active).


## Overdrive steps `p_kills` kills are worth for a golem with the overdrive: from
## GOLEM_OVERDRIVE_START_KILLS one per further GOLEM_OVERDRIVE_KILLS, until GOLEM_OVERDRIVE_MAX_HEIGHT.
static func overdrive_steps_for_kills(p_kills: int) -> int:
	if p_kills < Balance.GOLEM_OVERDRIVE_START_KILLS:
		return 0
	return mini((p_kills - Balance.GOLEM_OVERDRIVE_START_KILLS) / Balance.GOLEM_OVERDRIVE_KILLS,
		max_overdrive_steps())


## Kills needed for `steps` overdrive steps.
static func kills_for_overdrive_steps(steps: int) -> int:
	return Balance.GOLEM_OVERDRIVE_START_KILLS + steps * Balance.GOLEM_OVERDRIVE_KILLS


## The overdrive step at which the body reaches GOLEM_OVERDRIVE_MAX_HEIGHT (33).
static func max_overdrive_steps() -> int:
	return int(ceil(log(Balance.GOLEM_OVERDRIVE_MAX_HEIGHT / Balance.GOLEM_MAX_HEIGHT)
		/ log(1.0 + Balance.GOLEM_OVERDRIVE_GROWTH) - 0.000001))


## Does the overdrive apply to this golem at all? Only the normal one (demon and genesis: false).
func overdrive_capable() -> bool:
	return true


## Does the overdrive apply to her in this match? A normal golem of a fox mage's tribe.
func overdrive_active() -> bool:
	return overdrive_capable() and tribe != null and tribe.golem_overdrive()


## Overdrive steps this golem has taken (0 when it does not apply). 2000 kills lie far beyond the
## 912 of full size, so a golem in the overdrive is always full-grown.
func overdrive_steps() -> int:
	if not overdrive_active():
		return 0
	return overdrive_steps_for_kills(kills)


## Is one of `units` a living golem the overdrive has made taller than 80 m (any tribe)? Only then
## the camera offers its extra zoom (Main._tick_overdrive_zoom, user spec 2026-12-15).
static func overdrive_giant_in(units: Array) -> bool:
	for u in units:
		if not is_instance_valid(u) or not (u is Golem):
			continue
		var g: Golem = u as Golem
		if g.state != Unit.State.DEAD and g.overdrive_steps() > 0 \
				and g.height_m() > Balance.GOLEM_MAX_HEIGHT + 0.0001:
			return true
	return false


## Has the overdrive brought her to 1 km (the world breaks)?
func overdrive_complete() -> bool:
	return overdrive_steps() >= max_overdrive_steps()


## From GOLEM_OVERDRIVE_FRIENDLY_FIRE_HEIGHT on her blows, feet and seat hit her own side too.
func hits_friends() -> bool:
	return overdrive_steps() > 0 and height_m() >= Balance.GOLEM_OVERDRIVE_FRIENDLY_FIRE_HEIGHT - 0.0001


## The height her timings are taken at: never beyond GOLEM_TEMPO_MAX_HEIGHT (120 m, user spec
## 2026-12-21; before: 80 m and only in the overdrive) — above it she turns, sits, switches and
## strikes as fast as at 120 m. Every golem kind; the walk is not affected.
func tempo_height() -> float:
	return minf(height_m(), Balance.GOLEM_TEMPO_MAX_HEIGHT)


## The tempo height as a share of the way from the starting size (0) to 80 m (1): above 1 up to
## 120 m, below 0 for a body under the golem's starting size (the small demon).
func tempo_t() -> float:
	return (tempo_height() - Balance.GOLEM_HEIGHT) / (Balance.GOLEM_MAX_HEIGHT - Balance.GOLEM_HEIGHT)


## Flat overdrive damage bonus for attacks of `category` (none for trampling: that grows with the height).
func overdrive_damage_bonus(category: StringName) -> int:
	if category == CATEGORY_TRAMPLE:
		return 0
	return Balance.GOLEM_OVERDRIVE_DAMAGE * overdrive_steps()


## Factor of the strike areas from the growth beyond level 7 (1 below that): the
## body's growth since then to GOLEM_GROWTH_AREA_EXPONENT — far slower.
func growth_area_factor() -> float:
	if growth_steps <= 0:
		return 1.0
	return pow(size_factor() / size_factor_for(Balance.GOLEM_MAX_LEVEL),
		Balance.GOLEM_GROWTH_AREA_EXPONENT)


## How much further a golem of `p_level` reaches and strikes than a fresh one:
## GOLEM_LEVEL_REACH_GROWTH per level, compounded — on purpose slower than the
## body grows (user spec: about 10 percent a level).
static func reach_factor_for(p_level: int) -> float:
	var regular: int = mini(p_level, Balance.GOLEM_FINAL_BONUS_LEVEL)
	var f: float = pow(1.0 + Balance.GOLEM_LEVEL_REACH_GROWTH, float(regular))
	if p_level > Balance.GOLEM_FINAL_BONUS_LEVEL:
		f *= pow(1.0 + Balance.GOLEM_TOP_LEVEL_REACH_GROWTH,
			float(p_level - Balance.GOLEM_FINAL_BONUS_LEVEL))
	return f


## From GOLEM_BODY_SCALE_HEIGHT on, areas and reach grow exactly with the body (user spec
## 2026-11-18, all three golems): the normal golem's values at its first seated size, times
## her body width over its width there. Below, each golem's own (slower) growth.
func body_scaled() -> bool:
	return height_m() >= Balance.GOLEM_BODY_SCALE_HEIGHT - 0.0001


## Her body width (body_width_scale x size) over the normal golem's at its first seated size.
func body_anchor_ratio() -> float:
	return body_width_scale() * size_factor() / Balance.GOLEM_BODY_ANCHOR_WIDTH


## Scale of the SIZE of both strike areas at the current level (the slam's
## radius, the lane's width) — the slow one, 10 % a level. Where the areas lie and
## how far she reaches follows limb_factor() since 2026-11-16. From 30 m: with the body.
func reach_factor() -> float:
	if body_scaled():
		return Balance.GOLEM_BODY_REACH_FACTOR_AT_ANCHOR * body_anchor_ratio()
	return _base_reach_factor()


func _base_reach_factor() -> float:
	return reach_factor_for(level) * growth_area_factor()


## Scale of the slam's (and the drum's) circle: the slow area growth up to level
## 7, and beyond it an even growth per step up to GOLEM_SLAM_RADIUS_AT_MAX at
## 100 m — stronger than the 0,75 percent the other areas take there.
func slam_scale() -> float:
	if body_scaled():
		return Balance.GOLEM_BODY_SLAM_SCALE_AT_ANCHOR * body_anchor_ratio()
	return _base_slam_scale()


func _base_slam_scale() -> float:
	var base: float = reach_factor_for(level)
	var steps: int = max_growth_steps()
	if growth_steps <= 0 or steps <= 0:
		return base
	var at_max: float = Balance.GOLEM_SLAM_RADIUS_AT_MAX / SLAM_RADIUS
	return base * pow(at_max / reach_factor_for(Balance.GOLEM_MAX_LEVEL),
		float(growth_steps) / float(steps))


## Radius of the slam's circle right now (metres).
func slam_radius() -> float:
	return SLAM_RADIUS * slam_scale()


## Radius of the circle around the hands for the ground attack `kind` (slam or drum):
## its area in the attack table, grown like the slam's circle — the drum's is 10 %
## larger than the slam's (user spec 2026-11-16).
func ground_radius(kind: StringName) -> float:
	return slam_radius() * _ground_factor(kind)


## The drum's circle over the slam's (1 for the slam itself).
static func _ground_factor(kind: StringName) -> float:
	if kind != ATTACK_DRUM:
		return 1.0
	return float(stand_attack(ATTACK_DRUM)["area"]) / SLAM_RADIUS


## Exponent of the limb factor: chosen so that at GOLEM_LIMB_ANCHOR_HEIGHT (the
## old 100 m) the limbs are GOLEM_LIMB_SHARE_AT_MAX of what a body-proportional
## growth would give.
static func limb_exponent() -> float:
	return 1.0 + log(Balance.GOLEM_LIMB_SHARE_AT_MAX) / log(limb_anchor_size())


## Size factor at GOLEM_LIMB_ANCHOR_HEIGHT (user spec 2026-11-17: the limbs keep
## their curve although the golem stops at 80 m — levels 1-6 stay unchanged).
static func limb_anchor_size() -> float:
	return Balance.GOLEM_LIMB_ANCHOR_HEIGHT / Balance.GOLEM_HEIGHT


## How much longer her arms and legs are than a fresh golem's: the size factor,
## damped (size ^ 0,83), and its GAIN over 1 raised by GOLEM_LIMB_GROWTH_BONUS —
## level 6: 2,63, level 7: 3,73, 100 m: 13,9. Scales the reach, the length of the
## kick's lane and how far ahead the hands come down.
func limb_factor() -> float:
	if body_scaled():
		return Balance.GOLEM_BODY_LIMB_FACTOR_AT_ANCHOR * body_anchor_ratio()
	return _base_limb_factor()


func _base_limb_factor() -> float:
	return limb_factor_for(size_factor())


static func limb_factor_for(size: float) -> float:
	return 1.0 + (pow(size, limb_exponent()) - 1.0) * Balance.GOLEM_LIMB_GROWTH_BONUS


## How much longer the kick's lane is than a fresh golem's: the limb factor's
## gain over 1, shortened so that at GOLEM_LIMB_ANCHOR_HEIGHT the lane is
## GOLEM_KICK_LENGTH_SHARE_AT_MAX of what the limbs alone would give.
func kick_limb_factor() -> float:
	if body_scaled():
		return Balance.GOLEM_BODY_KICK_LIMB_AT_ANCHOR * body_anchor_ratio()
	return 1.0 + (limb_factor() - 1.0) * kick_growth_share()


static func kick_growth_share() -> float:
	var top: float = limb_factor_for(limb_anchor_size())
	return (Balance.GOLEM_KICK_LENGTH_SHARE_AT_MAX * top - 1.0) / (top - 1.0)


## The distance at which she strikes — it grows with her limbs.
func reach() -> float:
	return REACH * limb_factor()


## How close she walks up when she has to walk to her target anyway (user spec
## 2026-11-17): until it lies well inside the slam's circle — the spot where the
## hands come down plus GOLEM_CLOSE_IN_SLAM_SHARE of the circle's radius —, never
## farther out than her reach. From a standstill she keeps striking at reach().
func strike_distance() -> float:
	return minf(reach(), SLAM_FORWARD * limb_factor()
		+ slam_radius() * Balance.GOLEM_CLOSE_IN_SLAM_SHARE)


# --- Sit attacks: base values at 30 m (user spec 2026-11-19) --------------------------------

## The normal golem's body width at GOLEM_SIT_MIN_HEIGHT (30 m): what the areas of the sit table refer to.
static func sit_ref_body_width() -> float:
	return MODEL_SCALE_Y * Balance.GOLEM_SIT_MIN_HEIGHT / Balance.GOLEM_HEIGHT   # the model's width (2026-12-07; before MODEL_SCALE)


## The normal golem's rhythm at 30 m (strike_cooldown there): what the cooldowns of the sit table refer to.
static func sit_ref_strike_cooldown() -> float:
	return lerpf(STRIKE_COOLDOWN, Balance.GOLEM_STRIKE_COOLDOWN_MAX,
		(Balance.GOLEM_SIT_MIN_HEIGHT - Balance.GOLEM_HEIGHT) / (Balance.GOLEM_MAX_HEIGHT - Balance.GOLEM_HEIGHT))


## Her body width over the normal golem's at 30 m: the sit areas grow exactly with it.
## Since 2026-12-06 times body_footprint_scale() (user: "ja, beide 0,95"): the places of the sit zones
## had followed the narrower, unsquashed model (10 % nearer to her body) while the areas kept the old
## width — gathered around her target circle they struck far more (diag_golem_sit_waves, 8 seeds: +13 %
## kills without growth, +52 % with). The model's footprint is ~5 % smaller than the old build's, so are
## her sit areas now; the demon and the Genesis golem keep theirs (1). Standing stays on
## body_width_scale() (body_anchor_ratio).
func sit_body_ratio() -> float:
	return body_width_scale() * body_footprint_scale() * size_factor() / sit_ref_body_width()


## Her rhythm over the normal golem's at 30 m: the sit cooldowns grow with it (the demon golem's is 15 %
## shorter, so his sit attacks stay quicker).
func sit_rhythm() -> float:
	return strike_cooldown() / sit_ref_strike_cooldown()


## This golem's modifiers on its sit attacks (damage, cooldown, area; whatever its level).
func sit_mod() -> Dictionary:
	return Balance.GOLEM_SIT_MOD


## What the sit attacks of `category` gain on top of their damage at 30 m: only growth steps that begin at
## 30 m or more count. The normal golem: only the full-size bonus at 80 m (his last step; GOLEM_FULL_SIZE_DAMAGE).
func sit_damage_growth(category: StringName) -> float:
	return float(full_size_damage_bonus(category) + overdrive_damage_bonus(category))


## The full-grown golem's (80 m) extra damage for attacks of `category` (user spec 2026-11-19), standing and seated.
func full_size_damage_bonus(category: StringName) -> int:
	return int(Balance.GOLEM_FULL_SIZE_DAMAGE.get(category, 0)) if is_full_size() else 0


## Flat damage bonus of the current level for attacks of `category`: GOLEM_LEVEL_DAMAGE of the
## category per level (user spec 2026-11-19; level 7 too since 2026-11-17). Nothing beyond level 7.
func level_damage_bonus(category: StringName) -> int:
	return int(Balance.GOLEM_LEVEL_DAMAGE.get(category, 0)) * level


## Damage of an attack of the attack table right now, with its fraction (user spec 2026-11-19): its OWN
## base damage (row damage, level 0) plus this golem's bonus for its category — no attack depends on
## another one's value, nothing grows with the size. Category trample: a multiple of the trample damage
## (that comes from the height). The demon and genesis golems add their own bonuses (damage_value there).
func damage_value(row: Dictionary) -> float:
	var category: StringName = row["category"]
	if category == CATEGORY_TRAMPLE:
		return float(row["damage"]) * float(trample_damage())
	return float(row["damage"]) + float(level_damage_bonus(category) + full_size_damage_bonus(category)
		+ overdrive_damage_bonus(category))


## Damage of the standing attack `kind` right now (Balance.GOLEM_STAND_ATTACKS, damage_value).
func attack_damage(kind: StringName) -> int:
	var row: Dictionary = stand_attack(kind)
	return roundi(damage_value(row if not row.is_empty() else stand_attack(ATTACK_SLAM)))


## Damage of ONE of the drum's hits: the whole attack split evenly, the last hit takes the
## remainder (level 7: 32 / 32 / 34).
func drum_hit_damage(hit: int) -> int:
	var hits: int = DRUM_HITS.size()
	var total: int = attack_damage(ATTACK_DRUM)
	var each: int = total / hits
	return total - each * (hits - 1) if hit >= hits - 1 else each


## Trample damage comes from the SIZE (user spec 2026-11-15): body height in
## metres / GOLEM_TRAMPLE_HEIGHT_PER_DAMAGE, rounded, at least 1.
func trample_damage() -> int:
	return trample_damage_for_height(height_m())


## The same for a body of `h` metres: beyond GOLEM_TRAMPLE_SLOW_HEIGHT (only the overdrive gets there)
## each further metre counts GOLEM_TRAMPLE_SLOW_SHARE (user spec 2026-12-15).
static func trample_damage_for_height(h: float) -> int:
	var eff: float = h
	if h > Balance.GOLEM_TRAMPLE_SLOW_HEIGHT:
		eff = Balance.GOLEM_TRAMPLE_SLOW_HEIGHT \
			+ (h - Balance.GOLEM_TRAMPLE_SLOW_HEIGHT) * Balance.GOLEM_TRAMPLE_SLOW_SHARE
	return maxi(1, int(round(eff / Balance.GOLEM_TRAMPLE_HEIGHT_PER_DAMAGE)))


## Body height in metres right now.
func height_m() -> float:
	return Balance.GOLEM_HEIGHT * size_factor()


## Radius around the golem's centre it tramples in: its body. It grows WITH the
## body, also beyond level 7 (user spec 2026-11-15 — until then it only took the
## slow area growth there and the 100-m giant trampled a 5-m circle).
func trample_radius() -> float:
	return body_half_width() * size_factor()


## Radius of the stomp around her own centre: the body circle and two thirds more
## (its area in the attack table is a share of the body radius).
func stomp_radius() -> float:
	return trample_radius() * float(stand_attack(ATTACK_STOMP)["area"])


func is_stretching() -> bool:
	return _stretch_time > 0.0


## How long the stretch takes at her size (user spec 2026-11-18): GOLEM_GROW_TIME at the starting size,
## slightly exponentially up to GOLEM_GROW_TIME_MAX at GOLEM_GROW_TIME_MAX_HEIGHT.
func grow_time() -> float:
	return Golem.grow_time_for(height_m())


static func grow_time_for(h: float) -> float:
	var t: float = clampf((h - Balance.GOLEM_HEIGHT) / (Balance.GOLEM_GROW_TIME_MAX_HEIGHT - Balance.GOLEM_HEIGHT), 0.0, 1.0)
	return Balance.GOLEM_GROW_TIME * pow(Balance.GOLEM_GROW_TIME_MAX / Balance.GOLEM_GROW_TIME, t)


## Seated: is the stretch running (sit_grow)? Then she neither strikes nor turns.
func sit_stretching() -> bool:
	return _sit_stretch_left > 0.0


## She grows (level-up or growth step): the stretch is owed.
func _queue_stretch() -> void:
	_stretch_queued = true


## The stretch of a growing golem (user spec 2026-11-16): it starts as soon as no
## attack is wound up and the last attack's animation has played out, takes
## GOLEM_GROW_TIME, and leaves her STANDING and free to strike at once (and to
## bend down again at once — the stance's minimum time does not count here).
func _tick_stretch(delta: float) -> void:
	_attack_anim_left = maxf(_attack_anim_left - delta, 0.0)
	if is_stretching():
		_stretch_time -= delta
		if _stretch_time <= 0.0:
			_stretch_time = 0.0
			_stance_age = 1000.0
		return
	if is_sit_locked():
		# Growing while seated (user spec 2026-11-17): she stays seated and stretches her legs
		# (sit_grow). On the way down or up it waits until she sits — and (user spec 2026-11-18)
		# it queues like the standing one: not before her wound-up attacks have landed and their
		# clips have played out. The growth itself (size, health) is there at once.
		_sit_stretch_left = maxf(_sit_stretch_left - delta, 0.0)
		if _stretch_queued and stance == STANCE_SIT and not is_switching_stance() and _sit_stretch_left <= 0.0 \
				and not _sit_layers_busy() and not is_crabbing():
			_stretch_queued = false
			var t: float = grow_time()
			_sit_stretch_left = t
			_start_grow_sfx()
			if _sit_anim != null and _sit_anim.is_active():
				_sit_anim.fire(GolemSitAnim.LAYER_FULL, GolemSitAnim.CLIP_GROW, t)
			# The stretched legs strike like the kick, in both legs' lanes (user spec
			# 2026-11-17), when they are stretched out in the clip.
			if sit_combat == null:
				sit_combat = GolemSitCombat.new(self)
			sit_combat.grow_strike(t * GROW_STRIKE_SHARE)
		return
	if not _stretch_queued or _pending_attack != &"" or _attack_anim_left > 0.0 \
			or is_switching_stance():
		return
	_stretch_queued = false
	_stretch_time = grow_time()
	_stomp_landed = false   # the stretch gets her up by itself
	stance = STANCE_STAND
	_stance_target = STANCE_STAND
	_start_grow_sfx()
	_play_clip(CLIP_GROW, GROW_CLIP_LENGTH / _stretch_time, true)


## Seated: is an attack wound up, or does a clip still play on her leg, arm or body layer?
func _sit_layers_busy() -> bool:
	if sit_combat != null and sit_combat.is_busy():
		return true
	if _sit_anim != null and _sit_anim.is_active():
		for layer in [GolemSitAnim.LAYER_LEGS, GolemSitAnim.LAYER_ARMS, GolemSitAnim.LAYER_ARM_TORSO, GolemSitAnim.LAYER_FULL]:
			if _sit_anim.layer_running(layer):
				return true
	return false


## The stance an attack needs: the ground attacks are struck crouched,
## everything else standing.
static func stance_for(kind: StringName) -> int:
	return STANCE_CROUCH if kind == ATTACK_SLAM or kind == ATTACK_DRUM else STANCE_STAND


## KNOCKBACK BY SIZE (user spec 2026-11-16, see GOLEM_KNOCK_* in Balance): below
## GOLEM_KNOCK_MIN_HEIGHT nothing is thrown or rolled; from there each chance
## climbs `per_step` every `step_m` metres — the first step counts from exactly
## that height on — up to `cap`.
static func knock_chance(height: float, step_m: float, per_step: float, cap: float) -> float:
	if height < Balance.GOLEM_KNOCK_MIN_HEIGHT - 0.0001:
		return 0.0
	var steps: int = int(floor((height - Balance.GOLEM_KNOCK_MIN_HEIGHT) / step_m + 0.0001)) + 1
	return minf(per_step * float(steps), cap)


## Body height the knockback is read at (tests may pin it).
func knock_height() -> float:
	return knock_height_override if knock_height_override >= 0.0 else height_m()


## Chance that a survivor of the kick is thrown.
func kick_throw_chance() -> float:
	return knock_chance(knock_height(), Balance.GOLEM_KICK_THROW_STEP_M,
		Balance.GOLEM_KICK_THROW_PER_STEP, Balance.GOLEM_KICK_THROW_MAX)


## Chances that a survivor of the slam is whirled up / sent rolling.
func slam_lift_chance() -> float:
	return knock_chance(knock_height(), Balance.GOLEM_SLAM_LIFT_STEP_M,
		Balance.GOLEM_SLAM_LIFT_PER_STEP, Balance.GOLEM_SLAM_LIFT_MAX)


func slam_roll_chance() -> float:
	return knock_chance(knock_height(), Balance.GOLEM_SLAM_ROLL_STEP_M,
		Balance.GOLEM_SLAM_ROLL_PER_STEP, Balance.GOLEM_SLAM_ROLL_MAX)


## The drum never throws; its last hit sends survivors rolling with this chance.
func drum_roll_chance() -> float:
	return knock_chance(knock_height(), Balance.GOLEM_DRUM_ROLL_STEP_M,
		Balance.GOLEM_DRUM_ROLL_PER_STEP, Balance.GOLEM_DRUM_ROLL_MAX)


## The stance in words, for the sidebar panel.
func stance_name() -> String:
	if stance == STANCE_SIT:
		return "sitzend"
	return "gebückt" if stance == STANCE_CROUCH else "stehend"


## Big enough to sit (GOLEM_SIT_MIN_HEIGHT)?
func can_sit() -> bool:
	return height_m() >= Balance.GOLEM_SIT_MIN_HEIGHT - 0.0001


## The player asks her to sit (key V, sidebar). Whatever she was doing ends; she
## bends down — moving onto a free seat nearby on the way, if hers is taken —, sits
## and stays seated until stand_up(). Returns false when she will not: too small,
## already sitting / on her way, or no free seat (find_seat).
func sit_down() -> bool:
	if state == State.DEAD or doomed or garrison_housed or not can_sit() or is_sit_locked():
		return false
	var feet: Vector3 = find_seat()
	if feet == Vector3.INF:
		return false
	_on_sit_requested()
	_end_attack()
	_clear_building_target()
	_ordered_building = null
	_chase_ship = null
	_ordered_ship = null
	waypoint_queue.clear()
	_pending_target = Vector3.INF
	_clear_path()
	_closing_in = false
	if state != State.IDLE:
		_set_state(State.IDLE)
	_sit_shift = Vector3(feet.x - position.x, 0.0, feet.z - position.z)
	_wants_sit = true
	return true


## Hook for subclasses: the sit request ends their own business (the Genesis
## golem's harvest).
func _on_sit_requested() -> void:
	pass


## The player calls her up: sit -> crouch -> stand, without the stance's waiting
## time; she stays sit-locked until she stands. Also cancels a sit still on its way
## down. Returns false when she was not sitting or on her way.
func stand_up() -> bool:
	if not _wants_sit:
		return false
	_wants_sit = false
	_sit_shift = Vector3.ZERO
	_leaving_sit = stance != STANCE_STAND or is_switching_stance()
	_crab_clear_goals()   # in the crab stand she sits down first (crab_down), then gets up
	_crab_focus = null
	return true


func is_sitting() -> bool:
	return stance == STANCE_SIT


## From the request to sit until she stands again: no orders, no walking, no
## attacks, not pushed by other golems (user spec 2026-11-17).
func is_sit_locked() -> bool:
	return _wants_sit or stance == STANCE_SIT or _leaving_sit


## Seated or on her way: she takes no orders — only stand_up() reaches her. Not stationary and
## seated (or in the crab stand) she takes move and attack orders: she crab-walks (user spec 2026-11-18).
## (Bugfix 2026-11-18: with "stationary" off this used to let the idle scan of Unit start a building
## assault while she sat — the assault faced her toward the building every tick, the sit turn the other
## way, and she hung in an endless turn. Orders to a crawling golem go through sit_refuses_orders.)
func can_take_orders() -> bool:
	return super.can_take_orders() and not is_sit_locked()


## No building assault of the unit logic while she sits (the sit attacks strike buildings).
func _begin_attack_building(building) -> void:
	if is_sit_locked():
		return
	super._begin_attack_building(building)


## Sit-locked and no crab walk possible right now: move and attack orders do not reach her
## (TribeCommands, SelectionManager: rejected cue).
func sit_refuses_orders() -> bool:
	return is_sit_locked() and not crab_takes_orders()


## Does she take move and attack orders for the crab walk? Not stationary and sitting — or still on her
## way down: then the order waits until she sits (bug report 2026-11-18: an order given while she sat
## down was lost). Not while she gets up.
func crab_takes_orders() -> bool:
	return not sit_stationary and _wants_sit and not _leaving_sit and state != State.DEAD and not doomed


## An order waits for the crab walk while she sits (a move goal, or the target the player sent her
## against): the sit attacks start nothing new, so she gets up as soon as the wound-up ones have landed
## (bug report 2026-11-18: in a fight one channel was always busy and she never got up).
func crab_order_pending() -> bool:
	if _crab != CRAB_NONE:
		return false
	return _crab_goal != Vector3.INF or (_crab_focus != null and _crab_target == _crab_focus)


## May she crab-walk now? Not stationary, seated for good (not on her way down or up) — or
## already in the crab stand.
func crab_ready() -> bool:
	return not sit_stationary and _wants_sit and not _leaving_sit and stance == STANCE_SIT \
		and not is_switching_stance() and state != State.DEAD and not doomed


## Seconds sitting down / getting up from the sit takes: GOLEM_SIT_TIME at
## GOLEM_SIT_REF_HEIGHT, with the root of the height, no cap (user spec 2026-11-17).
func sit_switch_time() -> float:
	return Balance.GOLEM_SIT_TIME * sqrt(tempo_height() / Balance.GOLEM_SIT_REF_HEIGHT)


## How far behind her feet the middle of the seat lies at her size (metres).
func seat_back_m() -> float:
	return Balance.GOLEM_SIT_SEAT_BACK * model_scale().z * size_factor()


## Radius around her beyond which no sit attack reaches (GolemSitCombat scans this far; the AI asks it
## before it lets her sit, 2026-11-21).
func sit_reach_radius() -> float:
	return seat_back_m() + reach() + ground_radius(ATTACK_DRUM)


## Half extents of the seat at her size: x across, y along her heading.
func seat_half_extent() -> Vector2:
	return Vector2(Balance.GOLEM_SIT_SEAT_WIDTH * 0.5 * model_scale().x,
		Balance.GOLEM_SIT_SEAT_LENGTH * 0.5 * model_scale().z) * size_factor()


## Where her FEET have to stand for a possible seat: her own spot, else a spot up to
## GOLEM_SIT_SEARCH_SHARE of her body radius aside (two rings of eight); INF = none. Only the
## terrain counts, buildings do not — as from the crab walk (user spec 2026-11-23, seat_spot_near).
func find_seat() -> Vector3:
	var back: Vector3 = heading() * seat_back_m()
	var seat: Vector3 = seat_spot_near(position - back)
	return seat + back if seat != Vector3.INF else Vector3.INF


## Where the middle of her seat can go down near `seat` (facing her heading): there, else up to
## GOLEM_SIT_SEARCH_SHARE of her body radius aside (two rings of eight); INF = none. The seat on the
## disc and her feet and hands on possible ground (seat_on_disc, sit_pose_ok) — buildings do not
## count. One rule for sitting down from the stand (find_seat) and from the crab walk (user spec
## 2026-11-23; until then the stand also kept the seat off buildings, seat_free).
func seat_spot_near(seat: Vector3) -> Vector3:
	var fwd: Vector3 = heading()
	var half: Vector2 = seat_half_extent()
	var search: float = trample_radius() * Balance.GOLEM_SIT_SEARCH_SHARE
	var offsets: Array[Vector2] = [Vector2.ZERO]
	for ring in [0.5, 1.0]:
		for k in range(8):
			offsets.append(Vector2.from_angle(float(k) * TAU / 8.0) * search * ring)
	for off in offsets:
		var c: Vector3 = Vector3(seat.x + off.x, seat.y, seat.z + off.y)
		if seat_on_disc(c, fwd, half) and sit_pose_ok(c, fwd):
			return c
	return Vector3.INF


## Where her feet and hands rest when she sits facing `fwd` with the middle of the seat at
## `seat` (clip sit_idle): left foot, right foot, left hand, right hand.
func sit_contacts(seat: Vector3, fwd: Vector3) -> Array[Vector3]:
	var right: Vector3 = Vector3(fwd.z, 0.0, -fwd.x)
	var sx: float = model_scale().x * size_factor()
	var sz: float = model_scale().z * size_factor()
	var feet: Vector3 = seat + fwd * seat_back_m()
	var foot: Vector3 = right * (Balance.GOLEM_SIT_FOOT_SIDE * sx)
	var hands: Vector3 = feet - fwd * (sit_hand_back() * sz)
	var hand: Vector3 = right * (Balance.GOLEM_SIT_HAND_SIDE * sx)
	return [feet + foot, feet - foot, hands + hand, hands - hand]


## Can she sit like this (user spec 2026-11-18)? The seat and every foot and hand on ground (not the
## void), and from the middle of the seat to each of them no cliff she could not walk up
## (giant_line_clear: GOLEM_GIANT_STEP_SHARE of her height per metre). Water does not count.
func sit_pose_ok(seat: Vector3, fwd: Vector3) -> bool:
	if terrain_data == null:
		return true
	if not terrain_data.has_ground(seat.x, seat.z):
		return false
	var limit: float = giant_step_limit()
	for p in sit_contacts(seat, fwd):
		if not terrain_data.has_ground(p.x, p.z) or not giant_line_clear(terrain_data, seat, p, limit, true):
			return false
	return true


## Seated: may she face `fwd`? Her limbs on possible ground (sit_pose_ok). Buildings do not
## count here (user spec 2026-11-18), and since 2026-11-23 not when she sits down either.
func sit_heading_ok(fwd: Vector3) -> bool:
	return sit_pose_ok(position, fwd)


## Is the seat (middle, long axis, half extents) free: wholly inside the disc (water is
## fine since 2026-11-18 — she sits from 30 m on, and from there she wades), touching no
## building or construction site of any tribe? A query only: since 2026-11-23 no way of sitting
## down asks it any more (buildings do not matter there, seat_spot_near).
func seat_free(center: Vector3, fwd: Vector3, half: Vector2) -> bool:
	if not seat_on_disc(center, fwd, half):
		return false
	if building_manager != null:
		var c: Vector2 = Vector2(center.x, center.z)
		var f: Vector2 = Vector2(fwd.x, fwd.z)
		for b in building_manager.buildings:
			if not is_instance_valid(b):
				continue
			var box: Rect2 = Rect2(Vector2(b.cell) * TerrainData.CELL_SIZE,
				Vector2(b.footprint) * TerrainData.CELL_SIZE)
			if seat_overlaps_box(c, f, half, box):
				return false
	return true


## Does the seat lie wholly on the disc (water is fine)? From the crab walk this is all the seat
## needs — she may sit down on buildings then (user spec 2026-11-18).
func seat_on_disc(center: Vector3, fwd: Vector3, half: Vector2) -> bool:
	if terrain_data == null:
		return true
	var right: Vector3 = Vector3(fwd.z, 0.0, -fwd.x)
	for i in range(-2, 3):
		for j in range(-2, 3):
			var p: Vector3 = center + right * (half.x * float(i) / 2.0) + fwd * (half.y * float(j) / 2.0)
			if not terrain_data.has_ground(p.x, p.z):
				return false
	return true


## Does the seat rectangle (middle c, long axis fwd, half extents half: x
## across, y along) overlap or touch the axis-aligned box? Separating axes.
static func seat_overlaps_box(c: Vector2, fwd: Vector2, half: Vector2, box: Rect2) -> bool:
	var right: Vector2 = Vector2(fwd.y, -fwd.x)
	var bh: Vector2 = box.size * 0.5
	var d: Vector2 = box.get_center() - c
	if absf(d.x) > bh.x + absf(right.x) * half.x + absf(fwd.x) * half.y:
		return false
	if absf(d.y) > bh.y + absf(right.y) * half.x + absf(fwd.y) * half.y:
		return false
	if absf(d.dot(right)) > half.x + absf(right.x) * bh.x + absf(right.y) * bh.y:
		return false
	if absf(d.dot(fwd)) > half.y + absf(fwd.x) * bh.x + absf(fwd.y) * bh.y:
		return false
	return true


## Is the point p on the seat she sat down on (the rectangle fixed then)?
func on_seat(p: Vector3) -> bool:
	if _seat_center == Vector3.INF:
		return false
	var d: Vector3 = Vector3(p.x - _seat_center.x, 0.0, p.z - _seat_center.z)
	var right: Vector3 = Vector3(_seat_fwd.z, 0.0, -_seat_fwd.x)
	return absf(d.dot(right)) <= _seat_half.x and absf(d.dot(_seat_fwd)) <= _seat_half.y


## GOLEM_SIT_SEAT_LEAD before she touches down, her logic position moves from the
## feet onto the middle of the seat (the model is drawn that far forward again,
## _tick_visual — the figure does not jump; the selection ring does). The seat is
## fixed now, and she lies no lower than the ground under feet, seat and hands.
func _move_onto_seat() -> void:
	if _seat_center != Vector3.INF:
		return
	if _sit_shift != Vector3.ZERO:
		position += _sit_shift
		_sit_shift = Vector3.ZERO
		_snap_to_ground()
	_seat_fwd = heading()
	facing = _seat_fwd   # no slewing left over: seated she turns only on purpose
	_seat_half = seat_half_extent()
	_seat_floor_y = _seat_floor_height(position, _seat_fwd)
	position -= _seat_fwd * seat_back_m()
	_snap_to_ground()
	position.y = maxf(position.y, _seat_floor_y)
	_seat_center = position
	_after_seat_shift()


## The highest ground under the seated figure with her feet at `feet`: feet, seat,
## both hands (user spec 2026-11-17: she may lie higher, never lower).
func _seat_floor_height(feet: Vector3, fwd: Vector3) -> float:
	if terrain_data == null:
		return feet.y
	var s: float = model_scale().z * size_factor()
	var right: Vector3 = Vector3(fwd.z, 0.0, -fwd.x)
	var hand_back: Vector3 = fwd * (-sit_hand_back() * s)
	var side: Vector3 = right * (Balance.GOLEM_SIT_HAND_SIDE * model_scale().x * size_factor())
	var h: float = terrain_data.get_height(feet.x, feet.z)
	for p in [feet - fwd * seat_back_m(), feet + hand_back + side, feet + hand_back - side]:
		h = maxf(h, terrain_data.get_height(p.x, p.z))
	return h


## Ground moved under her (TerrainMorph): seated, she never sinks below her seat level.
func settle_on_ground(h: float) -> void:
	position.y = maxf(h, _seat_floor_y) if _seat_center != Vector3.INF else h


## She sits down (sit_down step begins): the ground in her selection circle around the
## middle of the seat comes down to the height of her feet (never raised) over the time she takes
## (user spec 2026-11-18; until then the whole figure at once). The rest of her body
## follows while she sits (_tick_sit_levelling). Needs the terrain context.
func _start_sit_levelling(feet: Vector3 = Vector3.INF, duration: float = -1.0) -> void:
	_sit_level_y = INF
	if terrain_ctx == null or terrain_data == null or path_service == null:
		return
	if feet == Vector3.INF:
		feet = position + _sit_shift
	if duration < 0.0:
		duration = sit_switch_time() - Balance.GOLEM_SIT_SEAT_LEAD
	_sit_level_y = maxf(terrain_data.get_height(feet.x, feet.z),
		TerrainData.SEA_LEVEL + Balance.GOLEM_FLATTEN_ABOVE_WATER)
	_sit_level_timer = Balance.GOLEM_FLATTEN_INTERVAL
	var seat: Vector3 = feet - heading() * seat_back_m()
	var plan: Dictionary = sit_level_plan(terrain_data, seat, heading(), 0.0, 0.0, 0.0,
		_sit_level_y, Balance.GOLEM_FLATTEN_SLOPE,
		TerrainData.SEA_LEVEL + Balance.GOLEM_FLATTEN_ABOVE_WATER, _sit_blocked_cells(),
		INF, selection_ring_radius(), Balance.GOLEM_LEVEL_MAX_SPAN)
	if (plan.indices as PackedInt32Array).is_empty():
		return
	var morph: TerrainMorph = TerrainMorph.new()
	morph.setup(terrain_ctx, plan, maxf(duration, 0.1))
	path_service.register_projectile(morph)
	_sit_level_morph = morph


## The height map that evens out the ground under a seated figure: every vertex in
## the rectangle from `front` ahead of `feet` to `back` behind them, `half_w` to each
## (since 2026-11-18 only LOWERED: what lies above `level` comes down, nothing is raised)
## side, goes to `level` (raised or lowered); around it a bank of at most `slope`
## metres per metre joins the old ground. Untouched: vertices on a `blocked` cell
## (buildings), the sea bed and the shore; nothing goes below `floor_height`. Plan
## format as flatten_plan.
##
## `max_step`: no vertex moves further than this (the gradual levelling while she sits).
## `circle_r` > 0: the region is the circle of that radius around `feet` instead of the
## rectangle (the selection circle when she sits down).
## `max_span` (user spec 2026-12-06): only ground at most this far above `level` is touched - a
## cliff higher than that stays.
static func sit_level_plan(td: TerrainData, feet: Vector3, fwd: Vector3, front: float,
		back: float, half_w: float, level: float, slope: float, floor_height: float,
		blocked: Array[Rect2i] = [], max_step: float = INF, circle_r: float = -1.0,
		max_span: float = INF) -> Dictionary:
	var cs: float = TerrainData.CELL_SIZE
	var empty: Dictionary = {"indices": PackedInt32Array(), "targets": PackedFloat32Array(),
		"rect": Rect2i()}
	var right: Vector3 = Vector3(fwd.z, 0.0, -fwd.x)
	level = maxf(level, floor_height)
	var corners: Array = []
	if circle_r > 0.0:
		front = circle_r
		back = circle_r
		half_w = circle_r
	for a in [front, -back]:
		for b in [half_w, -half_w]:
			corners.append(feet + fwd * a + right * b)
	var lo: Vector2 = Vector2(INF, INF)
	var hi: Vector2 = Vector2(-INF, -INF)
	for c in corners:
		lo = Vector2(minf(lo.x, c.x), minf(lo.y, c.z))
		hi = Vector2(maxf(hi.x, c.x), maxf(hi.y, c.z))
	# How far the bank reaches: the biggest step inside the rectangle, at the slope.
	var spread: float = 0.0
	for vz in range(maxi(int(floor(lo.y / cs)), 0), mini(int(ceil(hi.y / cs)), td.verts - 1) + 1):
		for vx in range(maxi(int(floor(lo.x / cs)), 0), mini(int(ceil(hi.x / cs)), td.verts - 1) + 1):
			var dh: float = td.heights[vz * td.verts + vx] - level
			if dh <= max_span:
				spread = maxf(spread, absf(dh))
	var bank: float = spread / maxf(slope, 0.05) + cs
	var box: Rect2i = _vertex_box(maxi(int(floor((lo.x - bank) / cs)), 0),
		maxi(int(floor((lo.y - bank) / cs)), 0), mini(int(ceil((hi.x + bank) / cs)), td.verts - 1),
		mini(int(ceil((hi.y + bank) / cs)), td.verts - 1))
	if box.size.x <= 0 or box.size.y <= 0:
		return empty
	# First pass: which vertices the levelling may pass (not a barrier) and what each one would become.
	var guard: PackedByteArray = _guard_mask(box, blocked)
	var passable: PackedByteArray = PackedByteArray()
	passable.resize(box.size.x * box.size.y)
	var want: PackedFloat32Array = PackedFloat32Array()
	want.resize(box.size.x * box.size.y)
	want.fill(INF)
	var seed_local: int = -1
	var seed_d2: float = INF
	for vz in range(box.position.y, box.end.y):
		for vx in range(box.position.x, box.end.x):
			var idx: int = vz * td.verts + vx
			var h: float = td.heights[idx]
			if h <= floor_height or _next_to_water(td, vx, vz):
				continue   # sea bed and shore stay
			if h - level > max_span or guard[(vz - box.position.y) * box.size.x + vx - box.position.x] != 0:
				continue   # a cliff high above her feet, or the guard zone of a building (2026-12-06)
			var local: int = (vz - box.position.y) * box.size.x + (vx - box.position.x)
			passable[local] = 1
			var d: Vector3 = Vector3(float(vx) * cs - feet.x, 0.0, float(vz) * cs - feet.z)
			var along: float = d.dot(fwd)
			var outside: float
			if circle_r > 0.0:
				outside = maxf(Vector2(d.x, d.z).length() - circle_r, 0.0)
			else:
				var dx: float = maxf(absf(d.dot(right)) - half_w, 0.0)
				var dz: float = maxf(maxf(along - front, -back - along), 0.0)
				outside = sqrt(dx * dx + dz * dz)
			if outside <= 0.0 and d.x * d.x + d.z * d.z < seed_d2:
				seed_d2 = d.x * d.x + d.z * d.z
				seed_local = local
			var dev: float = outside * slope
			# Only lowered, never raised (user spec 2026-11-18): ground below her feet stays as it is.
			var target: float = minf(h, level + dev)
			target = maxf(target, minf(h, floor_height + 0.0))
			target = maxf(target, h - max_step)
			if absf(target - h) >= 0.01:
				want[local] = target
	return _reachable_plan(td, box, passable, want, seed_local)


## The vertex box from (x0, z0) to (x1, z1), both inclusive, as a Rect2i (size 0 when it is empty).
static func _vertex_box(x0: int, z0: int, x1: int, z1: int) -> Rect2i:
	return Rect2i(x0, z0, maxi(x1 - x0 + 1, 0), maxi(z1 - z0 + 1, 0))


## The plan of a levelling from its first pass (user spec 2026-12-10): only the vertices CONNECTED to the
## reference spot (`seed_local`, the passable vertex of the levelled region nearest to her) through passable
## vertices - edge to edge, no diagonal - are changed. What a guard zone, a cliff or the shore cuts off stays
## as it is, so no lowered patch appears behind a building with untouched ground in between. `passable` and
## `want` (target height, INF = no change) are indexed box-locally, row by row. Plan format as flatten_plan.
static func _reachable_plan(td: TerrainData, box: Rect2i, passable: PackedByteArray,
		want: PackedFloat32Array, seed_local: int) -> Dictionary:
	var empty: Dictionary = {"indices": PackedInt32Array(), "targets": PackedFloat32Array(),
		"rect": Rect2i()}
	if seed_local < 0:
		return empty
	var w: int = box.size.x
	var h: int = box.size.y
	var reached: PackedByteArray = _flood_from(passable, w, h, seed_local)
	var indices: PackedInt32Array = PackedInt32Array()
	var targets: PackedFloat32Array = PackedFloat32Array()
	var min_v: Vector2i = Vector2i(td.verts, td.verts)
	var max_v: Vector2i = Vector2i(-1, -1)
	for local in range(w * h):
		if reached[local] == 0 or want[local] == INF:
			continue
		var vx: int = box.position.x + local % w
		var vz: int = box.position.y + local / w
		indices.append(vz * td.verts + vx)
		targets.append(want[local])
		min_v = Vector2i(mini(min_v.x, vx), mini(min_v.y, vz))
		max_v = Vector2i(maxi(max_v.x, vx), maxi(max_v.y, vz))
	if indices.is_empty():
		return empty
	var cmin: Vector2i = Vector2i(clampi(min_v.x - 1, 0, td.size - 1),
		clampi(min_v.y - 1, 0, td.size - 1))
	var cmax: Vector2i = Vector2i(clampi(max_v.x, 0, td.size - 1),
		clampi(max_v.y, 0, td.size - 1))
	return {"indices": indices, "targets": targets,
		"rect": Rect2i(cmin, cmax - cmin + Vector2i.ONE)}


## Box-local flags of every passable vertex connected to `seed_local` edge to edge (4-neighbourhood).
static func _flood_from(passable: PackedByteArray, w: int, h: int, seed_local: int) -> PackedByteArray:
	var reached: PackedByteArray = PackedByteArray()
	reached.resize(w * h)
	reached[seed_local] = 1
	var stack: PackedInt32Array = PackedInt32Array([seed_local])
	while not stack.is_empty():
		var cur: int = stack[stack.size() - 1]
		stack.resize(stack.size() - 1)
		var cx: int = cur % w
		var cz: int = cur / w
		for n in [cur - 1 if cx > 0 else -1, cur + 1 if cx < w - 1 else -1,
				cur - w if cz > 0 else -1, cur + w if cz < h - 1 else -1]:
			if n >= 0 and passable[n] == 1 and reached[n] == 0:
				reached[n] = 1
				stack.append(n)
	return reached


## The guard zones the levelling of the golem (standing and seated) leaves alone: one around every
## building, own and enemy (user spec 2026-12-06; see level_guard_rect).
func _sit_blocked_cells(area: Rect2i = Rect2i()) -> Array[Rect2i]:
	var blocked: Array[Rect2i] = []
	if building_manager != null:
		for b in building_manager.buildings:
			if is_instance_valid(b):
				var guard: Rect2i = level_guard_rect(b.footprint_rect())
				if not area.has_area() or area.intersects(guard):
					blocked.append(guard)
	return blocked


## The guard zone around a building footprint (user spec 2026-12-06): GOLEM_LEVEL_GUARD_SCALE times its
## width and depth, centred on it - at least one cell of margin all round (the old guard).
static func level_guard_rect(footprint: Rect2i) -> Rect2i:
	var extra: float = Balance.GOLEM_LEVEL_GUARD_SCALE - 1.0
	var mx: int = maxi(int(ceil(float(footprint.size.x) * extra * 0.5 - 0.0001)), 1)
	var mz: int = maxi(int(ceil(float(footprint.size.y) * extra * 0.5 - 0.0001)), 1)
	return footprint.grow_individual(mx, mz, mx, mz)


## Does a vertex belong to one of the `blocked` cells? A vertex is a corner of the four cells around it.
static func _vertex_blocked(blocked: Array[Rect2i], vx: int, vz: int) -> bool:
	for r in blocked:
		if vx >= r.position.x and vx <= r.end.x and vz >= r.position.y and vz <= r.end.y:
			return true
	return false


## Rasterize the building guards once per box. Rect2i.end is the last
## protected vertex (the outer corner of the last cell), so include it.
static func _guard_mask(box: Rect2i, blocked: Array[Rect2i]) -> PackedByteArray:
	var mask: PackedByteArray = PackedByteArray()
	mask.resize(box.get_area())
	for r in blocked:
		var overlap: Rect2i = box.intersection(Rect2i(r.position, r.size + Vector2i.ONE))
		for z in range(overlap.position.y, overlap.end.y):
			var row: int = (z - box.position.y) * box.size.x - box.position.x
			for x in range(overlap.position.x, overlap.end.x):
				mask[row + x] = 1
	return mask


## While she sits (user spec 2026-11-18): the ground under her whole body — the rectangle of
## the seated figure as she faces NOW (turning, it turns with her) — evens out toward the height
## of her feet when she sat down, every GOLEM_FLATTEN_INTERVAL at most GOLEM_FLATTEN_RATE metres
## a second — only lowered, lower ground stays. One step at a time.
func _tick_sit_levelling(delta: float) -> void:
	if stance != STANCE_SIT or is_switching_stance() or _seat_center == Vector3.INF or _sit_level_y == INF \
			or is_crabbing():
		return
	if terrain_ctx == null or terrain_data == null or path_service == null:
		return
	_sit_level_timer -= delta
	if _sit_level_timer > 0.0:
		return
	_sit_level_timer = Balance.GOLEM_FLATTEN_INTERVAL
	if _sit_level_step != null and is_instance_valid(_sit_level_step) and not _sit_level_step.done:
		return
	_sit_level_step = null
	var fwd: Vector3 = heading()
	var feet: Vector3 = position + fwd * seat_back_m()   # seated, her position is the middle of the seat
	# The ground under feet, seat and hands has moved (or she has turned): she lies on what is
	# there now — never lower than it, but no longer on a bump that has come down.
	_seat_floor_y = _seat_floor_height(feet, fwd)
	settle_on_ground(terrain_data.get_height(position.x, position.z))
	var s: Vector2 = Vector2(model_scale().x, model_scale().z) * size_factor()
	var plan: Dictionary = sit_level_plan(terrain_data, feet, fwd,
		Balance.GOLEM_SIT_LEVEL_FRONT * s.y, sit_level_back() * s.y,
		Balance.GOLEM_SIT_LEVEL_HALF_WIDTH * s.x, _sit_level_y, Balance.GOLEM_FLATTEN_SLOPE,
		TerrainData.SEA_LEVEL + Balance.GOLEM_FLATTEN_ABOVE_WATER, _sit_blocked_cells(),
		Balance.GOLEM_FLATTEN_RATE * Balance.GOLEM_FLATTEN_INTERVAL, -1.0, Balance.GOLEM_LEVEL_MAX_SPAN)
	if (plan.indices as PackedInt32Array).is_empty():
		return
	var morph: TerrainMorph = TerrainMorph.new()
	morph.setup(terrain_ctx, plan, Balance.GOLEM_FLATTEN_DURATION)
	path_service.register_projectile(morph)
	_sit_level_step = morph


## She has touched down: whoever is under the seat now takes the first sit damage
## (the position moved onto the seat already, _move_onto_seat).
func _on_seated() -> void:
	_move_onto_seat()
	_sit_victims.clear()
	if path_service != null:
		var reach_r: float = _seat_half.length()
		for u in path_service.get_units_in_radius(_seat_center, reach_r):
			if u == self or u.state == State.DEAD or u.doomed or u is Golem:
				continue
			if u is CrewedVehicle:
				if u is Airship or (u.tribe_id == tribe_id and not crushes_own_vehicle(u)):
					continue
			elif not u.is_targetable() or u.is_airborne():
				continue
			if on_seat(u.position):
				_sit_victims.append(u)
	# Enemy buildings under the seat (she may sit down on them, user spec 2026-11-23: from the stand as from the crab walk);
	# with the overdrive friendly fire her own as well.
	_sit_buildings.clear()
	if building_manager != null:
		var c: Vector2 = Vector2(_seat_center.x, _seat_center.z)
		var f: Vector2 = Vector2(_seat_fwd.x, _seat_fwd.z)
		var friends: bool = hits_friends()
		for b in building_manager.buildings:
			if not is_instance_valid(b) or b.health <= 0 or (b.tribe_id == tribe_id and not friends) \
					or not b.is_attackable():
				continue
			var box: Rect2 = Rect2(Vector2(b.cell) * TerrainData.CELL_SIZE,
				Vector2(b.footprint) * TerrainData.CELL_SIZE)
			if seat_overlaps_box(c, f, _seat_half, box):
				_sit_buildings.append(b)
	_sit_damage_tick()
	_sit_damage_timer = Balance.GOLEM_SIT_DAMAGE_INTERVAL


## She gets up from the sit: back onto her feet (they lie in front of the seat).
func _on_rising() -> void:
	if _seat_center == Vector3.INF:
		return
	position += heading() * seat_back_m()
	_snap_to_ground()
	_seat_center = Vector3.INF
	_seat_floor_y = -INF
	facing = heading()
	if sit_combat != null:
		sit_combat.reset()
	_sit_victims.clear()
	_sit_buildings.clear()
	_after_seat_shift()


func _after_seat_shift() -> void:
	_sync_soa_pos()
	_tick_pos = position
	_last_pos = position
	_apply_speed()   # the manager's copy of the target radius


## While she sits (and is not getting up): the attacks of her limbs (GolemSitCombat).
func _tick_sit_combat(delta: float) -> void:
	if stance != STANCE_SIT or is_switching_stance() or _seat_center == Vector3.INF \
			or not sit_attacks_enabled or is_crabbing():
		return
	if sit_combat == null:
		sit_combat = GolemSitCombat.new(self)
	sit_combat.tick(delta)


## One tick of turning on the seat (GolemSitCombat): she turns about her hips —
## her logic position — and the seat turns with her (the victims stay who they were).
func sit_turn_tick() -> void:
	_seat_fwd = heading()


## A sit attack has been wound up: play it on its animation layer, if the model can.
func sit_attack_started(kind: StringName, windup: float) -> void:
	if _sit_anim != null and _sit_anim.is_active():
		_sit_anim.fire(GolemSitCombat.layer_of(kind), kind, windup)


## Should the limbs of channel `ch` hold the combat rest pose now (GolemSitCombat.rest_wanted)? Never while
## she turns on the seat: the rest replaces sit_idle only, the turn clip moves arms, legs and head (user
## report 2026-11-19: the turn animation was gone).
func sit_rest_wanted(ch: int) -> bool:
	return sit_combat != null and sit_combat.rest_wanted(ch) and not is_sit_turning()


## Is she turning on the seat right now?
func is_sit_turning() -> bool:
	return sit_combat != null and sit_combat.turning


## Every GOLEM_SIT_DAMAGE_INTERVAL while she sits: the damage on whoever is still
## under the seat.
func _tick_sit_damage(delta: float) -> void:
	if stance != STANCE_SIT or is_switching_stance() or _seat_center == Vector3.INF or is_crabbing():
		return
	_sit_damage_timer -= delta
	if _sit_damage_timer > 0.0:
		return
	_sit_damage_timer += Balance.GOLEM_SIT_DAMAGE_INTERVAL
	_sit_damage_tick()


## One tick of the sit damage: GOLEM_SIT_DAMAGE_MULT x the trample damage on every
## unit she sat down on that is still under the seat — of any tribe; enemy ground
## vehicles take a crush hit. Who left the seat drops out for good. Only enemy
## victims count as kills.
func _sit_damage_tick() -> void:
	var damage: int = Balance.GOLEM_SIT_DAMAGE_MULT * trample_damage()
	var kept: Array = []
	for u in _sit_victims:
		if not is_instance_valid(u) or u.state == State.DEAD or u.doomed:
			continue
		if not on_seat(u.position):
			continue
		if u is CrewedVehicle:
			if u.tribe_id == tribe_id:
				(u as CrewedVehicle).take_crush_hit(position)   # overdrive friendly fire: no kill
			else:
				_crush_vehicle(u)
			if is_instance_valid(u) and u.state != State.DEAD:
				kept.append(u)
			continue
		var hp: int = kill_hp_of(u)
		var foe: bool = u.tribe_id != tribe_id
		var before: int = u.health
		u.take_damage(damage, self)
		var gone: bool = not is_instance_valid(u) or u.state == State.DEAD or u.doomed
		tally(&"sit_damage", 0, 1, 1 if gone and foe else 0, before - (maxi(u.health, 0) if is_instance_valid(u) else 0))
		if gone:
			if foe:
				_credit_kill(hp)
			continue
		kept.append(u)
	_sit_victims = kept
	# Animals under the seat take the sit damage as well (plans/10p stage 2).
	for a in AnimalHarm.near(_seat_center, _seat_half.length()):
		if a.state != Animal.State.FLY and on_seat(a.position):
			AnimalHarm.hurt(a, damage, self, _seat_center)
	# Enemy buildings she sat down on (user spec 2026-11-18, from the stand too since 2026-11-23): half the sit
	# damage in hit points, like every golem attack on a building.
	var standing: Array = []
	for b in _sit_buildings:
		if not is_instance_valid(b) or b.health <= 0:
			continue
		if b.tribe_id == tribe_id:
			b.take_damage(building_damage_for(damage))   # overdrive friendly fire: no kill
		else:
			_strike_building(b, building_damage_for(damage))
		if is_instance_valid(b) and b.health > 0:
			standing.append(b)
	_sit_buildings = standing


## Debug view (RangeRenderer, key G; user request 2026-11-18): the outlines to draw for her, flat in world
## x/z, as [[group, PackedVector2Array], ...] — group "legs", "arms", "big", "seat" while she sits; "body",
## "limb", "air" in the crab stand. Standing or crouched (user request 2026-11-21): her stand attacks,
## see stand_zone_outlines. Empty while she sits down or gets up from the seat.
func debug_zone_outlines() -> Array:
	var out: Array = []
	if stance != STANCE_SIT:
		return stand_zone_outlines()
	if is_switching_stance() or _seat_center == Vector3.INF:
		return out
	if is_crabbing():
		out.append(["body", _debug_circle(position, crab_body_radius())])
		for p in crab_contacts():
			out.append(["limb", _debug_circle(p, crab_limb_radius())])
		out.append(["air", _debug_circle(crab_air_center(), crab_air_radius())])
		return out
	if sit_combat == null:
		sit_combat = GolemSitCombat.new(self)
	for z in sit_combat.zone_outlines():
		out.append([GolemSitCombat.debug_group(z[0]), z[1]])
	var right: Vector3 = Vector3(_seat_fwd.z, 0.0, -_seat_fwd.x)
	var seat: PackedVector2Array = PackedVector2Array()
	for c in [Vector2(-1, -1), Vector2(-1, 1), Vector2(1, 1), Vector2(1, -1)]:
		var p: Vector3 = _seat_center + right * (_seat_half.x * c.x) + _seat_fwd * (_seat_half.y * c.y)
		seat.append(Vector2(p.x, p.z))
	out.append(["seat", seat])
	return out


## Debug view of her STAND attacks (user request 2026-11-21, like the sit zones): built from the same
## measures _in_hit_zone uses, in her current heading. "legs": the kick's lanes of both legs (kick, kick_l);
## "arms": the circles of the slam and the drum around the spot where the hands come down; "big": the
## stomp around her centre (only when she may jump at all); "air": the reach of the swat at airships
## (only when she can strike them).
func stand_zone_outlines() -> Array:
	var out: Array = []
	var frame: Array[Vector3] = _heading_frame()
	var forward: Vector3 = frame[0]
	var right: Vector3 = frame[1]
	var ext: Vector2 = _kick_extent()
	var half: float = KICK_HALF_WIDTH * reach_factor() + Balance.GOLEM_KICK_LANE_SLACK
	for side in [1.0, -1.0]:
		var mid: float = side * kick_leg_offset()
		var lane: PackedVector2Array = PackedVector2Array()
		for c in [Vector2(-half, -ext.y), Vector2(-half, ext.x), Vector2(half, ext.x), Vector2(half, -ext.y)]:
			var p: Vector3 = position + right * (mid + c.x) + forward * c.y
			lane.append(Vector2(p.x, p.z))
		out.append(["legs", lane])
	var hands: Vector3 = position + forward * (SLAM_FORWARD * limb_factor())
	out.append(["arms", _debug_circle(hands, ground_radius(ATTACK_SLAM))])
	out.append(["arms", _debug_circle(hands, ground_radius(ATTACK_DRUM))])
	if stomp_enabled:
		out.append(["big", _debug_circle(position, stomp_radius())])
	if can_strike_air():
		out.append(["air", _debug_circle(position, reach(), 64)])
	return out


static func _debug_circle(c: Vector3, r: float, n: int = 40) -> PackedVector2Array:
	var pts: PackedVector2Array = PackedVector2Array()
	for i in range(n):
		var a: float = TAU * float(i) / float(n)
		pts.append(Vector2(c.x + cos(a) * r, c.z + sin(a) * r))
	return pts


## Blows of another golem hurt her more the bigger THAT golem is (its golem_damage_mult, user spec 2026-11-23).
func take_damage(amount: int, attacker = null) -> void:
	if amount > 0 and attacker != self and is_instance_valid(attacker) and attacker is Golem:
		amount = int(round(float(amount) * (attacker as Golem).golem_damage_mult()))
	# Steam tanks (Paket 3) do double damage against golems.
	if amount > 0 and is_instance_valid(attacker) and attacker is SteamTank:
		amount = int(round(float(amount) * Balance.STEAM_TANK_GOLEM_DAMAGE_MULT))
	if state != State.DEAD and amount > 0:
		var k: StringName = (attacker as Unit).unit_kind() if is_instance_valid(attacker) and attacker is Unit else &"other"
		damage_taken[k] = int(damage_taken.get(k, 0)) + amount
	super.take_damage(amount, attacker)


## Her melee cap by size (user spec 2026-11-18): the circumference of her melee ring, floored to whole
## metres, over GOLEM_MELEE_CALC_SPACING, times GOLEM_MELEE_SLOT_SHARE, floored — at least the usual
## three (Unit.MAX_MELEE_ATTACKERS). Seated her target circle doubles, and so does the ring.
func max_melee_attackers() -> int:
	var ring: float = floorf(TAU * (MELEE_SLOT_RADIUS + target_radius()))
	return maxi(MAX_MELEE_ATTACKERS,
		int(floorf(ring / Balance.GOLEM_MELEE_CALC_SPACING * Balance.GOLEM_MELEE_SLOT_SHARE)))


## Seats on her melee ring: as many as may fight her, evenly round it — her attackers spread out
## instead of crowding the side they came from.
func melee_slot_count() -> int:
	return max_melee_attackers()


## Adds to the diagnostics tally of `kind` (attack_stats).
func tally(kind: StringName, strikes: int, hit: int, killed: int, dealt: int) -> void:
	var st: Array = attack_stats.get(kind, [0, 0, 0, 0])
	st[0] += strikes
	st[1] += hit
	st[2] += killed
	st[3] += dealt
	attack_stats[kind] = st


## The victims she sat down on that are still in the list (tests, panel).
func sit_victims() -> Array:
	return _sit_victims


## Enemy buildings she sat down on that still stand (tests).
func sit_buildings() -> Array:
	return _sit_buildings


# --- Crab walk (user spec 2026-11-18) -------------------------------------------------
# With the switch "stationary" off a seated golem crawls on all fours, feet first: for a move
# order, toward an ordered target until a sit attack reaches it, and of her own accord toward a
# foe in her aggro radius when nothing is within reach from the seat — and toward an airship,
# which only the strike from the crab stand can hit. At the goal she sits down again (also on
# buildings; the ground rules of the seat stay, the sit damage strikes anew). Phases: crab_up ->
# crab stand (crab_idle / crab_walk) -> crab_down. She stays in STANCE_SIT throughout; her logic
# position stays the middle of her body (as on the seat), the model is drawn forward as there.

func is_crabbing() -> bool:
	return _crab != CRAB_NONE


## In the crab stand and free to walk (not winding up the airship strike).
func crab_walking() -> bool:
	return _crab == CRAB_STAND and _crab_air_ship == null


## Rooted: seated (or getting into / out of the crab stand) — other golems do not push her.
func is_rooted() -> bool:
	return is_sit_locked() and _crab != CRAB_STAND


## Her collision circle (other golems, vehicles' clearance) and the catapult's: the body circle —
## in the crab stand her whole body (user spec 2026-11-18: bigger, and open to attacks).
func collision_radius() -> float:
	return crab_body_radius() if is_crabbing() else trample_radius()


func crab_body_radius() -> float:
	return Balance.GOLEM_CRAB_BODY_RADIUS * model_scale().z * size_factor()


## Radius of the circle each limb treads in the crab walk.
func crab_limb_radius() -> float:
	return Balance.GOLEM_CRAB_LIMB_RADIUS * model_scale().x * size_factor()


## Where her feet and hands rest in the crab stand: left foot, right foot, left hand, right hand
## (the feet a little further ahead, the hands a little further back than on the seat).
func crab_contacts() -> Array[Vector3]:
	var fwd: Vector3 = heading()
	var right: Vector3 = Vector3(fwd.z, 0.0, -fwd.x)
	var sx: float = model_scale().x * size_factor()
	var sz: float = model_scale().z * size_factor()
	var sit_feet: Vector3 = position + fwd * seat_back_m()
	var feet: Vector3 = sit_feet + fwd * (Balance.GOLEM_CRAB_FOOT_FORWARD * sz)
	var foot: Vector3 = right * (Balance.GOLEM_SIT_FOOT_SIDE * sx)
	var hands: Vector3 = sit_feet - fwd * ((sit_hand_back() + Balance.GOLEM_CRAB_HAND_BACK) * sz)
	var hand: Vector3 = right * (Balance.GOLEM_SIT_HAND_SIDE * sx)
	return [feet + foot, feet - foot, hands + hand, hands - hand]


## The body's turn rate since the last visual tick (rad/s, + = left, counter-clockwise from above).
func _measure_turn(angle: float, delta: float) -> float:
	var rate: float = 0.0
	if _last_heading_angle != INF and delta > 0.0:
		rate = wrapf(angle - _last_heading_angle, -PI, PI) / delta
	_last_heading_angle = angle
	return rate


## Mean distance of her hands and feet from the middle of her body in the crab stand: how fast they
## move over the ground when she turns (crab turn clip against crab walk clip).
func crab_limb_reach() -> float:
	var sum: float = 0.0
	for p in crab_contacts():
		sum += Vector2(p.x - position.x, p.z - position.z).length()
	return sum / 4.0


## Seconds crab_up / crab_down take: GOLEM_CRAB_SWITCH_TIME at GOLEM_SIT_REF_HEIGHT, with the root of
## the height like sitting down.
func crab_switch_time() -> float:
	return Balance.GOLEM_CRAB_SWITCH_TIME * sqrt(tempo_height() / Balance.GOLEM_SIT_REF_HEIGHT)


## Ground one loop of crab_walk covers at 4 m (each model its own, measured on the export).
func crab_stride() -> float:
	return CRAB_CLIP_STRIDE


## Ground one loop of crab_walk covers at size factor 1 (world metres).
func crab_clip_speed() -> float:
	return crab_stride() * model_scale().z


## The switch "stationary" (sidebar). Switched on during a crawl she sits down where she is.
## The figure shows her real size at once instead of growing into it at GROW_SPEED (a golem put on
## the map already grown — start mission, golem survival; user report 2026-11-19: she seemed to grow
## for a long while at the start).
func snap_shown_size() -> void:
	_shown_size = size_factor()
	if _model != null:
		_model.scale = model_scale() * _shown_size


func set_sit_stationary(on: bool) -> void:
	sit_stationary = on
	if on:
		_crab_clear_goals()
		_crab_focus = null


## Sends her crawling: to `goal` (a move order; INF = none) or toward `target` (unit, building,
## airship) until she can strike it. False when she may not crab-walk now.
func crab_to(goal: Vector3, target: Object) -> bool:
	if not crab_takes_orders():
		return false
	_crab_goal = goal
	_crab_target = target
	_crab_aimed = Vector3.INF
	_crab_fails = 0
	_crab_repath = 0.0
	_crab_think = 0.0
	if _crab == CRAB_STAND:
		_crab_plan()
	return true


func _crab_clear_goals() -> void:
	_crab_goal = Vector3.INF
	_crab_target = null
	_crab_aimed = Vector3.INF


## The goal of the current crawl (tests, panel): the move goal, else the target's place, else INF.
func crab_goal() -> Vector3:
	if _crab_goal != Vector3.INF:
		return _crab_goal
	if _crab_target_alive(_crab_target):
		return _crab_target_point(_crab_target)
	return Vector3.INF


func crab_target() -> Object:
	return _crab_target if is_instance_valid(_crab_target) else null


## Is `o` still worth crawling to? A living, targetable enemy unit; a crewed enemy airship; a
## standing, attackable enemy building.
## (Untyped on purpose: a target that has been freed in the meantime must reach the validity check —
## a typed parameter fails at the call already, bug report 2026-11-18.)
func _crab_target_alive(o) -> bool:
	if o == null or not is_instance_valid(o):
		return false
	if o is Airship:
		return (o as Airship).state != State.DEAD and (o as Airship).tribe_id != tribe_id \
			and (o as Airship).auto_attackable()
	if o is Unit:
		var u: Unit = o as Unit
		return u.state != State.DEAD and not u.doomed and u.tribe_id != tribe_id and u.is_targetable()
	return o.health > 0 and o.tribe_id != tribe_id and o.is_attackable()


func _crab_target_point(o: Object) -> Vector3:
	return (o as Unit).position if o is Unit else o.center_world()


## Would she reach `o` from where she is, facing as she does? An airship: inside the area behind
## her head. Anything else: inside the area of one of her single sit attacks (legs or arms) — she
## sits down there and strikes.
func _crab_reaches(o: Object) -> bool:
	if o is Airship:
		return in_crab_air_zone((o as Airship).position)
	if sit_combat == null:
		sit_combat = GolemSitCombat.new(self)
	var kinds: Array[StringName] = [GolemSitCombat.STOMP_L, GolemSitCombat.STOMP_R, GolemSitCombat.KICK_L,
		GolemSitCombat.KICK_R, GolemSitCombat.WIPE_L, GolemSitCombat.WIPE_R, GolemSitCombat.DOUBLE_STOMP,
		GolemSitCombat.CLAP, GolemSitCombat.HOP, GolemSitCombat.HAND_SLAM_L, GolemSitCombat.HAND_SLAM_R]   # (crawling backward she may arrive head first)
	for k in kinds:
		if o is Unit:
			if sit_combat.in_area(k, (o as Unit).position):
				return true
		elif sit_combat.building_in_area(k, o):
			return true
	return false


## Crawling: is `o` well within reach — not just at the edge? The point GOLEM_CRAB_REACH_DEPTH of her
## seat length beyond it (away from her middle) must be in reach too. A building (user report 2026-11-20:
## she sat down as soon as the tip of her leg's lane touched it): some point of its footprint inside a
## zone with the point that far beyond it inside a zone as well. Airships: as _crab_reaches.
func _crab_reaches_deep(o) -> bool:
	if o is Airship:
		return _crab_reaches(o)
	if not _crab_reaches(o):
		return false
	if not (o is Unit):
		return _crab_reaches_building_deep(o)
	var p: Vector3 = (o as Unit).position
	return _deep_in_reach(p)


## Is the point GOLEM_CRAB_REACH_DEPTH of her seat length beyond `p` (away from her middle) in one of her
## sit zones? (`p` itself is taken as reached.)
func _deep_in_reach(p: Vector3) -> bool:
	var away: Vector3 = Vector3(p.x - position.x, 0.0, p.z - position.z)
	if away.length_squared() < 0.0001:
		return true
	var deeper: Vector3 = p + away.normalized() * (seat_back_m() * Balance.GOLEM_CRAB_REACH_DEPTH)
	for k in _crab_reach_kinds():
		if sit_combat.in_area(k, deeper):
			return true
	return false


## The building version: the footprint sampled every half cell (as GolemSitCombat.building_in_area).
func _crab_reaches_building_deep(b) -> bool:
	var r: Rect2i = b.footprint_rect()
	var step: float = TerrainData.CELL_SIZE * 0.5
	for i in range(r.size.x * 2 + 1):
		for k in range(r.size.y * 2 + 1):
			var p: Vector3 = Vector3(float(r.position.x) * TerrainData.CELL_SIZE + step * float(i), 0.0,
				float(r.position.y) * TerrainData.CELL_SIZE + step * float(k))
			var reached: bool = false
			for kind in _crab_reach_kinds():
				if sit_combat.in_area(kind, p):
					reached = true
					break
			if reached and _deep_in_reach(p):
				return true
	return false


## The sit attacks a crawl aims to bring into reach (all of them: crawling backward she may arrive head first).
static func _crab_reach_kinds() -> Array[StringName]:
	return [GolemSitCombat.STOMP_L, GolemSitCombat.STOMP_R, GolemSitCombat.KICK_L, GolemSitCombat.KICK_R,
		GolemSitCombat.WIPE_L, GolemSitCombat.WIPE_R, GolemSitCombat.DOUBLE_STOMP, GolemSitCombat.CLAP,
		GolemSitCombat.HOP, GolemSitCombat.HAND_SLAM_L, GolemSitCombat.HAND_SLAM_R]


## GolemSitCombat found nothing within reach and did not turn: not stationary, she crawls toward
## the target the player ordered (her focus), else toward the nearest foe in her aggro radius
## (user spec 2026-11-18: "wenn er nichts mehr zum Angreifen hat").
func sit_nothing_in_reach(foes: Array[Unit]) -> void:
	_crab_prune()
	if not crab_ready() or is_crabbing() or _crab_goal != Vector3.INF or _crab_target != null:
		return
	if _crab_target_alive(_crab_focus):
		if not _crab_reaches(_crab_focus):
			crab_to(Vector3.INF, _crab_focus)
			return
		# (within reach from the seat: no crawl for it — it must not block every other goal)
	else:
		_crab_focus = null
	var best: Object = null
	var best_d: float = aggro_radius()
	var waiting: bool = false
	if _foe_closing_in():
		# An enemy unit in her aggro radius comes nearer (user report 2026-11-19: she got up, crawled toward
		# it and sat down again as soon as it arrived, 5 s without a strike): she lets it come. For an
		# airship neither.
		return
	var best_score: float = INF
	for u in foes:
		if not _crab_target_alive(u) or u.is_airborne() or _crab_ignored(u):
			continue
		var d: float = _flat_dist(position, u.position)
		# The shaman and whoever fights her first (user spec 2026-12-06): by distance / foe_weight.
		if d <= aggro_radius() and d / foe_weight(u) <= best_score:
			best_score = d / foe_weight(u)
			best_d = d
			best = u
	if best is Unit and sit_combat != null and best_d <= sit_combat._scan_radius() \
			and sit_combat.nothing_for < Balance.GOLEM_CRAB_PATIENCE:
		best = null   # nearly within reach: give it a moment to come (bug report 2026-11-18)
		waiting = true
	# An airship only now (bug report 2026-11-18: she got up for one while foes stood in her reach)
	# — the strike from the crab stand is the only way to hit it from the seat.
	var ship: Airship = _crab_ship_near(aggro_radius())
	if ship != null and _flat_dist(position, ship.position) < best_d:
		best = ship
	if best == null and not waiting and building_manager != null:
		# No unit, no airship: the nearest enemy building in her aggro radius (bug report 2026-11-18:
		# she stayed put with a building left in reach of her aggro).
		var here: Vector2 = Vector2(position.x, position.z)
		for b in building_manager.buildings:
			if not _crab_target_alive(b) or _crab_ignored(b):
				continue
			var d: float = b.footprint_distance_to(here)
			if d <= best_d:
				best_d = d
				best = b
	if best != null:
		crab_to(Vector3.INF, best)


## Does an enemy unit on the ground in her aggro radius come nearer? Compares each one's distance with the
## last look (sit_nothing_in_reach, every GolemSitCombat.THINK_INTERVAL while nothing is within reach): nearer
## by GOLEM_CRAB_CLOSING_MIN or more. A unit she sees for the first time counts as closing in: she gives it one
## look's time.
func _foe_closing_in() -> bool:
	var look: int = sit_combat.think_round if sit_combat != null else -2
	if look == _crab_closing_round:
		return _crab_closing_last
	_crab_closing_round = look
	var seen: Dictionary = {}
	var closing: bool = false
	if path_service != null:
		for u in path_service.get_units_in_radius(position, aggro_radius()):
			if u == self or u.tribe_id == tribe_id or Golem.plain_vehicle(u) or not _crab_target_alive(u):
				continue
			if u.state == Unit.State.THROWN or u.state == Unit.State.ROLL:
				# Knocked away (her sit attacks throw and roll since 2026-11-20): it lands and comes back —
				# she waits for it instead of getting up for something else.
				closing = true
				continue
			if u.is_airborne():
				continue
			var id: int = u.get_instance_id()
			var d: float = _flat_dist(position, u.position)
			seen[id] = d
			if not _crab_closing_seen.has(id) or float(_crab_closing_seen[id]) - d >= Balance.GOLEM_CRAB_CLOSING_MIN:
				closing = true
	_crab_closing_seen = seen
	_crab_closing_last = closing
	return closing


## Anything to strike in her aggro radius: an enemy unit on the ground or a crewed enemy airship?
func _foe_in_aggro() -> bool:
	if path_service == null:
		return false
	for u in path_service.get_units_in_radius(position, aggro_radius()):
		if u != self and u.tribe_id != tribe_id and not Golem.plain_vehicle(u) and _crab_target_alive(u) \
				and not u.is_airborne():
			return true
	return _crab_ship_near(aggro_radius()) != null


func _crab_ignored(o) -> bool:
	return o != null and is_instance_valid(o) and _crab_ignore.has(o.get_instance_id())


## Is an enemy unit within reach of one of her sit attacks right now (as she faces)? Then a crawl
## of her own accord ends: she sits down and fights (bug report 2026-11-18).
func _foe_in_sit_reach() -> bool:
	if path_service == null:
		return false
	if sit_combat == null:
		sit_combat = GolemSitCombat.new(self)
	for u in path_service.get_units_in_radius(position, sit_combat._scan_radius()):
		if u == self or u.tribe_id == tribe_id or Golem.plain_vehicle(u) or not _crab_target_alive(u) \
				or u.is_airborne():
			continue
		if _crab_reaches_deep(u):
			return true
	return false


## Where her middle has to go so that `ship` comes into the area behind her head: far off, she crawls
## toward it — backward, head first (user spec 2026-11-18), turning her back to it on the way — until it
## is as far as the area lies behind her; about that far, she only turns her back to it; nearer, she
## crawls away from it. Returns [goal (INF = only turn), heading she ends up with (her back to it)].
func _crab_ship_goal(ship: Airship) -> Array:
	var back: float = crab_air_back() * model_scale().z * size_factor()
	var r: float = crab_air_radius()
	var to: Vector3 = Vector3(ship.position.x - position.x, 0.0, ship.position.z - position.z)
	var d: float = to.length()
	var dir: Vector3 = to / d if d > 0.001 else heading()
	var s: Vector3 = Vector3(ship.position.x, position.y, ship.position.z)
	if absf(d - back) <= r * 0.5:
		return [Vector3.INF, -dir]   # as far as the area lies behind her: she only turns her back to it
	# The spot on her side of the ship first; where that lies off the disc (her body would hang over
	# the rim — a big golem near the edge, bug report 2026-11-18), the next one round the ship, every
	# 22,5 degrees either way: she ends up with her back to the ship there.
	var away: Vector3 = -dir
	var a0: float = atan2(away.x, away.z)
	var n: int = 16
	for i in range(n / 2 + 1):
		for sgn in ([1.0] if i == 0 or i == n / 2 else [1.0, -1.0]):
			var a: float = a0 + sgn * TAU * float(i) / float(n)
			var u: Vector3 = Vector3(sin(a), 0.0, cos(a))
			var goal: Vector3 = s + u * back
			if _crab_spot_on_disc(goal):
				return [goal, u]
	return [s + away * back, away]   # nowhere fits: the plain spot (the give-up takes over)


## Does her body fit on the disc with its middle at `p` (the crab body circle, sampled)?
func _crab_spot_on_disc(p: Vector3) -> bool:
	if terrain_data == null:
		return true
	var r: float = crab_body_radius()
	if not terrain_data.has_ground(p.x, p.z):
		return false
	for k in range(8):
		var a: float = TAU * float(k) / 8.0
		if not terrain_data.has_ground(p.x + sin(a) * r, p.z + cos(a) * r):
			return false
	return true


## Is an enemy airship in her aggro radius she may go after (not stationary, can strike the air, not one
## she has let be for now)? It goes before buildings and vehicles in reach of her sit attacks (bug report
## 2026-11-18: she battered a hut while the airship shot at her) — not before units in reach.
func crab_ship_waiting() -> bool:
	if not crab_ready() or is_crabbing() or _crab_goal != Vector3.INF or _crab_target != null:
		return false
	var ship: Airship = _crab_ship_near(aggro_radius())
	return ship != null


## Drops crab references whose object has been freed meanwhile (a sunk corpse, a wreck taken away). A
## freed object compares equal to null but fails `is` and typed calls — check it first (bug report
## 2026-11-18: SCRIPT ERROR "previously freed").
func _crab_prune() -> void:
	if not is_instance_valid(_crab_target):
		_crab_target = null
	if not is_instance_valid(_crab_focus):
		_crab_focus = null
	if not is_instance_valid(_crab_air_ship):
		_crab_air_ship = null


## One tick of the crab walk (after the stance logic).
func _tick_crab(delta: float) -> void:
	_crab_prune()
	if stance != STANCE_SIT or is_switching_stance():
		if _crab != CRAB_NONE:
			_crab = CRAB_NONE   # (cannot happen: the stance waits for the crab walk)
		return
	if not _crab_ignore.is_empty():
		for id in _crab_ignore.keys():
			_crab_ignore[id] -= delta
			if _crab_ignore[id] <= 0.0:
				_crab_ignore.erase(id)
	if _crab == CRAB_NONE:
		_tick_crab_seated(delta)
		return
	_tick_crab_air(delta)
	if sit_combat != null:
		sit_combat.cool(delta)
	match _crab:
		CRAB_UP:
			_crab_time -= delta
			if _crab_time <= 0.0:
				_crab_time = 0.0
				_crab = CRAB_STAND
				_crab_plan()
		CRAB_STAND:
			_tick_crab_stand(delta)
		CRAB_DOWN:
			if _crab_shift != Vector3.ZERO:
				var step: Vector3 = _crab_shift * clampf(delta / maxf(_crab_time, delta), 0.0, 1.0)
				position += step
				_crab_shift -= step
				_snap_to_ground()
				_sync_soa_pos()
			_crab_time -= delta
			if _crab_time <= 0.0:
				_crab_seated()
				return
	if _crab != CRAB_NONE:
		# Her body moves with her: the seat layout (model offset, floor) follows.
		_seat_center = position
		_seat_fwd = heading()
		_seat_floor_y = _seat_floor_height(position + _seat_fwd * seat_back_m(), _seat_fwd)


## Seated and not stationary: every CRAB_THINK she checks whether to get up into the crab stand for
## a goal (an order, or what GolemSitCombat found out of reach: sit_nothing_in_reach).
func _tick_crab_seated(delta: float) -> void:
	_crab_think -= delta
	if _crab_think > 0.0:
		return
	_crab_think = CRAB_THINK
	if not crab_ready():
		return
	if sit_stretching() or _stretch_queued or _sit_layers_busy():
		return   # a wound-up attack lands and a stretch runs out first
	if _crab_goal != Vector3.INF:
		if _flat_dist(position, _crab_goal) <= arrive_eps() + 0.5:
			_crab_goal = Vector3.INF   # she sits there already
			return
		_begin_crab_up()
		return
	if _crab_target == null:
		return
	if not _crab_target_alive(_crab_target):
		_crab_target = null
		return
	if _crab_target is Airship or not _crab_reaches(_crab_target):
		_begin_crab_up()
	else:
		_crab_target = null   # within reach from the seat: the sit attacks take it


func _begin_crab_up() -> void:
	_crab = CRAB_UP
	_crab_backward = false
	_crab_want_heading = Vector3.ZERO
	_crab_time = crab_switch_time()
	if sit_combat != null:
		sit_combat.leave_seat()   # (a turn on the seat ends; the cooldowns keep running)
	facing = heading()
	_sit_victims.clear()   # no sit damage on the way (user spec 2026-11-18)
	_sit_buildings.clear()
	_sit_level_y = INF   # the levelling of the old seat stops
	_crab_fails = 0
	_crab_aimed = Vector3.INF
	_crab_chase_time = 0.0
	_crab_idle_time = 0.0
	_after_seat_shift()   # the target radius grows to her whole body


## In the crab stand: (re)plans the crawl toward the move goal or the target.
func _crab_plan() -> void:
	move_aggressive = false
	waypoint_queue.clear()
	_crab_want_heading = Vector3.ZERO
	if _crab_goal != Vector3.INF:
		_crab_aimed = _crab_goal
		_start_path_to(_crab_goal)
		return
	if not _crab_target_alive(_crab_target) or _crab_reaches_deep(_crab_target):
		return   # (deep, not the edge: the crawl goes on until the target lies well within reach)
	_crab_repath = CRAB_REPATH
	_crab_aimed = _crab_target_point(_crab_target)
	if _crab_target is Airship:
		var plan: Array = _crab_ship_goal(_crab_target as Airship)
		_crab_want_heading = plan[1]   # crawling there she already turns her back to it
		if plan[0] == Vector3.INF:
			_crab_stop()
			facing = plan[1]   # she only turns her back to it
			return
		_start_path_to(plan[0])
		return
	_start_path_to(_crab_aimed)


func _crab_stop() -> void:
	if state == State.MOVE:
		_clear_path()
		_pending_target = Vector3.INF
		_set_state(State.IDLE)


func _tick_crab_stand(delta: float) -> void:
	if _crab_air_ship != null:
		return   # winding up the strike at an airship: she stands
	if not _wants_sit:
		_crab_clear_goals()
		_crab_stop()
		_begin_crab_down()   # called up: she sits down first, then gets up
		return
	_crab_repath -= delta
	_crab_wait -= delta
	_crab_think -= delta
	var think: bool = _crab_think <= 0.0
	if think:
		_crab_think = CRAB_THINK
	if _crab_target != null and not _crab_target_alive(_crab_target):
		if _crab_focus == _crab_target:
			_crab_focus = null
		_crab_target = null
		if _crab_goal == Vector3.INF:
			_crab_stop()
	if _crab_goal != Vector3.INF:
		if state == State.MOVE:
			_crab_idle_time = 0.0
			return
		_crab_goal = Vector3.INF   # arrived (or no way further)
	# Standing idle in the crab stand GOLEM_CRAB_IDLE_SIT_TIME with nothing to strike in her aggro
	# radius: she sits down (user spec 2026-11-18).
	if state == State.MOVE:
		_crab_idle_time = 0.0
	else:
		_crab_idle_time += delta
		if think and _foe_in_aggro():
			_crab_idle_time = 0.0
		if _crab_idle_time >= Balance.GOLEM_CRAB_IDLE_SIT_TIME:
			_crab_idle_time = 0.0
			_crab_target = null
			_crab_focus = null
			_try_crab_down()
			return
	if _crab_target != null and _crab_target != _crab_focus and think:
		# A crawl of her own accord: a foe within reach of a sit attack goes first — she sits down
		# and fights (bug report 2026-11-18: she stayed in the crab walk after an airship).
		if _foe_in_sit_reach():
			_crab_target = null
			_try_crab_down()
			return
	if _crab_target is Airship:
		_tick_crab_ship(delta)
		return
	if _crab_target != null:
		if _crab_reaches_deep(_crab_target):
			_crab_stop()
			_crab_fails = 0
			_crab_target = null
			_try_crab_down()
			return
		if state != State.MOVE:
			_crab_fails += 1
			if _crab_fails > CRAB_MAX_FAILS:
				if _crab_focus == _crab_target:
					_crab_focus = null
				_crab_target = null   # no way to it: she sits down where she is
			else:
				_crab_plan()
			return
		if _crab_repath <= 0.0:
			_crab_repath = CRAB_REPATH
			if _flat_dist(_crab_target_point(_crab_target), _crab_aimed) > 1.0:
				_crab_plan()
		return
	_try_crab_down()


## After an airship: once it is in the area behind her head she stands (the strike comes from
## _tick_crab_air); else she re-aims every CRAB_REPATH — the ship drifts. Unordered, she gives up
## after CRAB_SHIP_GIVE_UP without a strike and lets it be for CRAB_IGNORE_TIME.
func _tick_crab_ship(delta: float) -> void:
	var ship: Airship = _crab_target as Airship
	if in_crab_air_zone(ship.position):
		_crab_stop()
		_crab_fails = 0
		return
	if ship != _crab_focus:
		_crab_chase_time += delta
		if _crab_chase_time >= CRAB_SHIP_GIVE_UP:
			_crab_ignore[ship.get_instance_id()] = CRAB_IGNORE_TIME
			_crab_target = null
			_crab_stop()
			_try_crab_down()
			return
	if state != State.MOVE and _crab_repath > 0.0 and _crab_aimed != Vector3.INF:
		var plan: Array = _crab_ship_goal(ship)
		if plan[0] == Vector3.INF:
			facing = plan[1]   # turning her back to it
		if _flat_dist(ship.position, _crab_aimed) <= 1.0:
			return
	if _crab_repath <= 0.0 or state != State.MOVE:
		_crab_plan()


## Nowhere to go any more: she sits down — if she can sit here (or nearby); else she stays in the
## crab stand and looks again every CRAB_REPATH.
func _try_crab_down() -> void:
	if _crab_wait > 0.0:
		return
	if not _begin_crab_down():
		_crab_wait = CRAB_REPATH


## Sits down from the crab stand. Called up (stand_up) anywhere; otherwise only where the seat lies
## on the disc and her feet and hands rest on possible ground — buildings do not matter here (user
## spec 2026-11-18), up to half her body radius aside (she shifts there on the way down).
func _begin_crab_down() -> bool:
	_crab_stop()
	facing = heading()
	var shift: Vector3 = Vector3.ZERO
	if _wants_sit:
		var spot: Vector3 = seat_spot_near(position)
		if spot == Vector3.INF:
			return false
		shift = Vector3(spot.x - position.x, 0.0, spot.z - position.z)
		_start_sit_levelling(spot + heading() * seat_back_m(), crab_switch_time())
	_crab_shift = shift
	_crab = CRAB_DOWN
	_crab_time = crab_switch_time()
	return true


## crab_down has played out: she sits — the seat fixed anew, the sit damage strikes who is under it now.
func _crab_seated() -> void:
	_crab = CRAB_NONE
	_crab_time = 0.0
	if _crab_shift != Vector3.ZERO:
		position += _crab_shift
		_snap_to_ground()
	_crab_shift = Vector3.ZERO
	var fwd: Vector3 = heading()
	facing = fwd
	_seat_fwd = fwd
	_seat_half = seat_half_extent()
	_seat_floor_y = _seat_floor_height(position + fwd * seat_back_m(), fwd)
	position.y = maxf(position.y, _seat_floor_y)
	_seat_center = position
	_after_seat_shift()
	_crab_think = 0.0
	if _wants_sit:
		_on_seated()


# --- The airship strike from the crab stand (user spec 2026-11-18) ---------------------------
# The only way a seated golem hits an airship: in the crab stand, area behind her head. Like the
# standing swat a hull hit (two bring a ship down), with the swat's wind-up and cooldown.

## Middle of the area behind her head.
func crab_air_center() -> Vector3:
	return position - heading() * (crab_air_back() * model_scale().z * size_factor())


func crab_air_radius() -> float:
	return float(Balance.GOLEM_SIT_ATTACKS[&"crab_headbutt"]["area"]) * sit_body_ratio() 		* Balance.GOLEM_SIT_MULT_AREA * float(sit_mod()["area"])


## The headbutt's cooldown (sit table, crab_headbutt): its own at 30 m, grown with her rhythm, times the
## sit factor and her sit modifier — like every sit attack (user spec 2026-11-19).
func crab_headbutt_cooldown() -> float:
	return float(Balance.GOLEM_SIT_ATTACKS[&"crab_headbutt"]["cooldown"]) * sit_rhythm() 		* Balance.GOLEM_SIT_MULT_COOLDOWN * float(sit_mod()["cooldown"])


## How far from her middle an airship may be to come into the area once she turns her back to it.
func crab_air_reach() -> float:
	return crab_air_back() * model_scale().z * size_factor() + crab_air_radius()


func in_crab_air_zone(p: Vector3, slack: float = 1.0) -> bool:
	return _flat_dist(p, crab_air_center()) <= crab_air_radius() * slack


## Nearest crewed enemy airship within `radius` of her middle.
func _crab_ship_near(radius: float) -> Airship:
	if not can_strike_air() or path_service == null:
		return null
	var best: Airship = null
	var best_d: float = INF
	for u in path_service.get_enemy_vehicles_in_radius(position, radius, tribe_id):
		if not (u is Airship) or not (u as Airship).auto_attackable() or _crab_ignored(u):
			continue
		var d: float = _flat_dist(position, u.position)
		if d < best_d:
			best_d = d
			best = u as Airship
	return best


## Nearest crewed enemy airship inside the area behind her head.
func _crab_ship_in_zone() -> Airship:
	if not can_strike_air() or path_service == null:
		return null
	var best: Airship = null
	var best_d: float = INF
	for u in path_service.get_enemy_vehicles_in_radius(position, crab_air_reach(), tribe_id):
		if not (u is Airship) or not (u as Airship).auto_attackable() or not in_crab_air_zone(u.position):
			continue
		var d: float = _flat_dist(crab_air_center(), u.position)
		if d < best_d:
			best_d = d
			best = u as Airship
	return best


func _tick_crab_air(delta: float) -> void:
	_crab_air_cooldown = maxf(_crab_air_cooldown - delta, 0.0)
	if _crab_air_ship != null:
		if not is_instance_valid(_crab_air_ship):
			_crab_air_ship = null   # the ship is gone (freed) before the strike landed
			return
		_crab_air_time -= delta
		if _crab_air_time <= 0.0:
			var ship: Airship = _crab_air_ship
			_crab_air_ship = null
			_land_crab_headbutt(ship)
		return
	if _crab != CRAB_STAND or _crab_air_cooldown > 0.0:
		return
	var target: Airship = _crab_ship_in_zone()
	if target == null:
		return
	_crab_air_ship = target
	_crab_air_cooldown = crab_headbutt_cooldown()
	_crab_air_time = _crab_air_cooldown * Balance.GOLEM_CRAB_AIR_IMPACT / CRAB_HEADBUTT_LENGTH   # the clip fills the cooldown
	_no_combat_timer = 0.0
	_play_clip(CLIP_CRAB_HEADBUTT, Balance.GOLEM_CRAB_AIR_IMPACT / maxf(_crab_air_time, 0.05), true)


## Is the strike from the crab stand wound up (tests)?
func crab_air_pending() -> bool:
	return _crab_air_ship != null


## The strike lands: a hull hit on the ship, if it is still in the area (a little slack for its drift).
func _land_crab_headbutt(ship: Airship) -> bool:
	_no_combat_timer = 0.0
	if ship == null or not is_instance_valid(ship) or ship.state == State.DEAD \
			or ship.tribe_id == tribe_id or not ship.auto_attackable():
		return false
	if not in_crab_air_zone(ship.position, SWAT_SLACK):
		return false
	_play_strike_sfx(ATTACK_SWAT)
	var built: int = ship.build_wood()
	ship.register_hull_hit(position)
	_crab_chase_time = 0.0
	var wrecked: bool = not is_instance_valid(ship) or ship.state == State.DEAD
	tally(CLIP_CRAB_HEADBUTT, 1, 1, 1 if wrecked else 0, 0)
	if wrecked:
		_on_vehicle_wrecked(built)
	return true


## Seconds a stance switch takes at the current size.
func stance_switch_time() -> float:
	return minf(Balance.GOLEM_STANCE_SWITCH_TIME * sqrt(tempo_height() / Balance.GOLEM_HEIGHT),
		Balance.GOLEM_STANCE_SWITCH_MAX)


func is_switching_stance() -> bool:
	return _stance_switch > 0.0


## May she change the stance of her own accord again? (Not right after the last
## change — she would rock up and down.)
func stance_settled() -> bool:
	return _stance_age >= Balance.GOLEM_STANCE_MIN_TIME


## Starts the next step toward the stance `target`: bending down / getting up,
## sitting down / getting up from the sit. The stances lie in a row (stand -
## crouch - sit) and one switch goes ONE step — from standing, sitting down is two
## switches (see _tick_stance). Returns false when nothing was started.
func _begin_stance(target: int) -> bool:
	if is_switching_stance() or is_stretching() or stance == target:
		return false
	var step: int = stance + (1 if target > stance else -1)
	_stance_target = step
	if stance == STANCE_SIT:
		_on_rising()
	if step == STANCE_SIT:
		_start_sit_levelling()
	if step == STANCE_SIT or stance == STANCE_SIT:
		_stance_switch = sit_switch_time()
		_play_clip(CLIP_SIT_DOWN if step == STANCE_SIT else CLIP_SIT_UP,
			SIT_CLIP_LENGTH / _stance_switch, true)
		return true
	_stance_switch = stance_switch_time()
	var clip: StringName = CLIP_CROUCH_DOWN if step == STANCE_CROUCH else CLIP_CROUCH_UP
	_play_clip(clip, STANCE_CLIP_LENGTH / _stance_switch, true)
	return true


## Runs a stance switch to its end, and gets her up on her own when the crouch
## no longer serves: she has to walk (at once), or she has nothing to strike any
## more (once the stance has settled).
func _tick_stance(delta: float) -> void:
	_stance_age += delta
	if is_switching_stance():
		if _wants_sit and _stance_target == STANCE_SIT and _seat_center == Vector3.INF \
				and _stance_switch - delta <= Balance.GOLEM_SIT_SEAT_LEAD:
			_move_onto_seat()   # the selection ring moves a little ahead of the touch-down
		if _wants_sit and _sit_shift != Vector3.ZERO and _seat_center == Vector3.INF:
			# On the way down she moves onto the free seat (find_seat), evenly.
			var step: Vector3 = _sit_shift * clampf(delta / _stance_switch, 0.0, 1.0)
			position += step
			_sit_shift -= step
			_snap_to_ground()
			_after_seat_shift()
		_stance_switch -= delta
		if _stance_switch <= 0.0:
			_stance_switch = 0.0
			# Up from the sit she is only passing through the crouch: no waiting time.
			_stance_age = 1000.0 if stance == STANCE_SIT else 0.0
			stance = _stance_target
			if stance == STANCE_SIT:
				_sit_shift = Vector3.ZERO
				_on_seated()
			elif stance == STANCE_STAND:
				_leaving_sit = false
		return
	if _stomp_landed:
		# The stomp left her crouched (_land_attack). While its clip still settles
		# she stays put. Then she stays down if she means to strike on from there —
		# or gets up again at once: that getting-up still belongs to the attack and
		# does not wait for the stance's minimum time.
		if _attack_anim_left > 0.0 or _pending_attack != &"":
			return
		_stomp_landed = false
		if not _stays_down_after_stomp():
			_begin_stance(STANCE_STAND)
		return
	if stance == STANCE_SIT:
		if is_crabbing():
			return   # in the crab stand she sits down first (_tick_crab)
		# Only stand_up() gets her up (user spec 2026-11-17) — through the crouch.
		if not _wants_sit:
			_leaving_sit = true
			_begin_stance(STANCE_CROUCH)
		return
	if _wants_sit:
		# A blow already wound up or an attack clip still playing comes first.
		if _pending_attack == &"" and _attack_anim_left <= 0.0 and not is_stretching():
			_begin_stance(STANCE_SIT)   # bending down first, then sitting down: one step each
		return
	if _leaving_sit:
		_begin_stance(STANCE_STAND)   # up from the sit: on to standing, no waiting time
		return
	if stance != STANCE_CROUCH or _pending_attack != &"":
		return
	if state == State.ATTACK and (_in_melee or _target_in_reach()):
		return   # striking from here: the attack choice decides (see _attack_or_switch)
	if state == State.IDLE and not stance_settled():
		return   # nothing to do, but she only just bent down
	_begin_stance(STANCE_STAND)


## Is her current target (unit or building) within reach right now? Asked by the
## stance logic instead of trusting `_in_melee` alone: every target switch
## (_begin_attack -> _end_attack) clears that flag, and _tick_attack only sets it
## again in the NEXT tick. In between, _tick_stance took the switch for "she has to
## walk" and got her up — with a new target right in front of her — and the
## stance's minimum time then left her nothing but kicks (user report 2026-11-16:
## "bueckt sich, steht wieder auf und tritt"; 32 of 36 stand-ups mid-fight in
## tests/diag_golem_fight.gd happened on such a switch).
func _target_in_reach() -> bool:
	if _unit_target_attackable(attack_target) and attack_target.tribe_id != tribe_id:
		return not attack_target.is_airborne() \
			and reach_dist_to(attack_target) <= reach()
	if _building_target_valid():
		return attack_building.footprint_distance_to(Vector2(position.x, position.z)) <= reach() - 0.5
	return false


## After a stomp: does she stay crouched? Only while she stands in the fight and
## her best attack from down there is a ground attack (the plain choice, seen
## from the crouch). With nothing to strike, a march ahead or an owed stretch she
## gets up.
func _stays_down_after_stomp() -> bool:
	if _stretch_queued or not (state == State.ATTACK and (_in_melee or _target_in_reach())):
		return false
	return stance_for(_choose_attack()) == STANCE_CROUCH


## The attack is due: strike — or change the stance first when the best attack
## needs the other one. `building` = the assault target, if any.
func _attack_or_switch(building = null) -> void:
	if _stretch_queued:
		return   # she has grown: the stretch comes first (see _tick_stretch)
	if stance == STANCE_SIT:
		return   # she gets up first (_tick_stance); nothing is struck from the sit
	var ship: Airship = _airship_in_reach()
	if ship != null and airship_beats_ground(ship):
		# An airship overhead is worth more than the crowd at her feet (it counts as
		# GOLEM_AIRSHIP_UNIT_COUNT units, user spec 2026-12-10) — standing.
		if stance == STANCE_STAND:
			_swat(ship)
			return
		if stance_settled():
			_begin_stance(STANCE_STAND)
			return
	# Nothing she weighs changes until the wind-up: each attack (and kick leg) is
	# measured once per decision, not again for the stomp plan and the stance check.
	_worth_memo = {}
	var kind: StringName = _choose_attack()
	if stance_for(kind) != stance:
		# Not right after the last change (she would rock up and down) — unless
		# she cannot strike anything at all from the stance she is in.
		var stay: StringName = _attack_in_stance()
		if (stance_settled() or attack_worth(stay) <= 0.0) \
				and _begin_stance(stance_for(kind)):
			_worth_memo = null
			return
		kind = stay   # too early to change again: make do
	_worth_memo = null
	_wind_up(kind, building)


## The best attack she can strike WITHOUT changing the stance.
func _attack_in_stance() -> StringName:
	if stance != STANCE_CROUCH:
		return ATTACK_KICK
	return ATTACK_DRUM if attack_value(ATTACK_DRUM) > attack_value(ATTACK_SLAM) else ATTACK_SLAM


## What the attack `kind` would be worth if it landed right now: for every unit
## it would strike (same area, same target cap as the real landing) the damage it
## really takes — never more than the unit has left —, plus
## GOLEM_STRUCTURE_VALUE for every building or vehicle.
func attack_worth(kind: StringName) -> float:
	if kind == ATTACK_KICK:
		return _pick_kick_leg()
	return _worth_now(kind)


## Each leg kicks into its own lane (user spec 2026-11-18): weighs both, keeps the better in
## kick_side and returns its worth. A tie: the leg on the side of her target, else the other
## leg than last time.
func _pick_kick_leg() -> float:
	kick_side = 1.0
	var right: float = _worth_now(ATTACK_KICK)
	kick_side = -1.0
	var left: float = _worth_now(ATTACK_KICK)
	if absf(right - left) > 0.0001:
		kick_side = 1.0 if right > left else -1.0
	else:
		kick_side = _kick_side_of_target()
	return maxf(right, left)


## The leg on the side of her target (unit or building); none, or straight ahead: the other
## leg than last time.
func _kick_side_of_target() -> float:
	var at: Vector3 = Vector3.INF
	if _target_valid(attack_target):
		at = attack_target.position
	elif _building_target_valid():
		at = attack_building.center_world()
	if at != Vector3.INF:
		var side: float = (at - position).dot(_heading_frame()[1])
		if absf(side) > 0.05:
			return signf(side)
	return -_last_kick_side


## Where the lane of the kicking leg runs: this far to the side of her middle (+ right).
## Grows with the body; from GOLEM_BODY_SCALE_HEIGHT on it is half the lane's width, so the
## two lanes just touch in the middle — below, the normal golem's lane is wider and they overlap.
## Never more than half the lane's width (bugfix 2026-11-22): below 30 m the demon and the genesis
## golem grow their lanes more slowly than their bodies, and from ~17 m on a gap opened in the
## middle — a target right ahead of her stood between both lanes and was never struck.
func kick_leg_offset() -> float:
	return minf(KICK_HALF_WIDTH * Balance.GOLEM_BODY_REACH_FACTOR_AT_ANCHOR * body_anchor_ratio(),
		KICK_HALF_WIDTH * reach_factor())


## Worth per attack (and kick leg) during one decision in _attack_or_switch, else null
## (perf 2026-12-07: a decision measured up to nine crowds of a thousand-strong melee).
var _worth_memo = null


func _worth_now(kind: StringName) -> float:
	if _worth_memo == null:
		return _measure_worth(kind)
	var key: String = String(kind)
	if kind == ATTACK_KICK:
		key += "+" if kick_side > 0.0 else "-"
	if not _worth_memo.has(key):
		_worth_memo[key] = _measure_worth(kind)
	return float(_worth_memo[key])


func _measure_worth(kind: StringName) -> float:
	var struck: Dictionary = _struck_targets(kind)
	var worth: float = 0.0
	if kind == ATTACK_DRUM:
		worth = _drum_unit_worth()
	else:
		var damage: float = float(attack_damage(kind))
		for u in struck.units:   # (weighted by her attention, user spec 2026-12-06)
			worth += weighted_damage(u, blow_worth(u, damage))
	# A building: GOLEM_BUILDING_VALUE_SHARE of what the same hit is worth against a unit (user spec
	# 2026-11-18), no more than it has left; a vehicle: GOLEM_STRUCTURE_VALUE.
	var per_building: float = building_value(kind)
	for b in struck.buildings:
		if is_instance_valid(b):
			worth += minf(per_building, float(b.health))
	return worth + Balance.GOLEM_STRUCTURE_VALUE * float((struck.vehicles as Array).size())


## The health one blow of `damage` takes off `u`: never more than it has left; a tank she crushes loses a
## whole stage, whatever the blow (_crush_vehicle).
func blow_worth(u, damage: float) -> float:
	if u is SteamTank and crushes_vehicle(u):
		return minf(float((u as SteamTank).stage_health()), float(u.health))
	return minf(damage * golem_hit_mult(u), float(u.health))


## What one hit worth `amount` against a unit takes off a building (user spec 2026-11-18):
## GOLEM_BUILDING_DAMAGE_SHARE of it, at least 1.
static func building_damage_for(amount: int) -> int:
	return maxi(int(floor(float(amount) * Balance.GOLEM_BUILDING_DAMAGE_SHARE)), 1)


## What the attack `kind` is worth in the choice against one (healthy) building: GOLEM_BUILDING_VALUE_SHARE
## of its damage against a unit (the drum: all three hits).
func building_value(kind: StringName) -> float:
	var dmg: float = 0.0
	if kind == ATTACK_DRUM:
		for hit in range(DRUM_HITS.size()):
			dmg += float(drum_hit_damage(hit))
	else:
		dmg = float(attack_damage(kind))
	return dmg * Balance.GOLEM_BUILDING_VALUE_SHARE


## All the hit points the attack `kind` takes off one building (the drum: its three hits).
func building_damage_total(kind: StringName) -> int:
	if kind == ATTACK_DRUM:
		var sum: int = 0
		for hit in range(DRUM_HITS.size()):
			sum += building_damage_for(drum_hit_damage(hit))
		return sum
	return building_damage_for(attack_damage(kind))


## The drum's worth on units, hit by hit (Bugfix 2026-11-16): every one of the
## three hits picks its own targets (its own cap), so whoever the first hits kill
## is replaced by the next unit in the area. Counting the drum as one blow of its
## whole damage on one cap of targets undervalued it against crowds of weak units.
func _drum_unit_worth() -> float:
	var order: Array[Unit] = _ordered_victims(ATTACK_DRUM)
	var room: int = max_targets_of(ATTACK_DRUM)
	if _building_target_valid() and _buildings_in_area(ATTACK_DRUM).has(attack_building):
		room -= 1
	var left: Array[float] = []
	var weight: Array[float] = []
	for u in order:
		left.append(float(u.health))
		weight.append(foe_weight(u))   # (her attention, user spec 2026-12-06)
	var worth: float = 0.0
	for hit in range(DRUM_HITS.size()):
		var damage: float = float(drum_hit_damage(hit))
		var struck: int = 0
		for i in range(left.size()):
			if struck >= room:
				break
			if left[i] <= 0.0:
				continue
			var dealt: float = minf(damage, left[i])
			if order[i] is SteamTank and crushes_vehicle(order[i]):
				# A tank loses one stage, with the last hit only (_land_attack).
				dealt = blow_worth(order[i], damage) if hit == DRUM_HITS.size() - 1 else 0.0
			worth += dealt * weight[i]
			left[i] -= dealt
			struck += 1
	return worth


## The seconds the attack `kind` costs from the current stance: its cooldown,
## plus a share of the stance switch when it needs the other stance (the switch
## pays off over several attacks — GOLEM_STANCE_PLAN_ATTACKS).
func attack_time(kind: StringName) -> float:
	var t: float = cooldown_for(kind)
	if stance_for(kind) != stance:
		t += stance_switch_time() / float(Balance.GOLEM_STANCE_PLAN_ATTACKS)
	# A directed attack waits until the body has turned (2026-11-16): that time
	# is a lead-in like the stance switch. The stomp needs no aim.
	if kind != ATTACK_STOMP:
		t += turn_time_needed() / float(Balance.GOLEM_STANCE_PLAN_ATTACKS)
	return t


## Seconds the body still has to turn before a directed attack may begin: the
## angle to the facing beyond GOLEM_ATTACK_ALIGN_DEG at turn_rate(). 0 when
## aligned. While the choice is weighed as if already turned (see
## _stomp_while_turning) the real value is held in _assumed_turn_time.
func turn_time_needed() -> float:
	if _assumed_turn_time >= 0.0:
		return _assumed_turn_time
	var want: Vector3 = Vector3(facing.x, 0.0, facing.z)
	if want.length_squared() < 0.000001:
		return 0.0
	var angle: float = acos(clampf(heading().dot(want.normalized()), -1.0, 1.0))
	var left: float = angle - deg_to_rad(Balance.GOLEM_ATTACK_ALIGN_DEG)
	return maxf(left, 0.0) / maxf(turn_rate(), 0.001)


## The stomp needs no aim (user spec 2026-11-16): while the body is still
## turning toward its target, she may jump right away — when the stomp is her
## best plan, with the turn counted against every directed attack. The other
## attacks are weighed as if she were already turned (their areas lie ahead of
## the body), only their time carries the turn. Returns true when she jumped.
func _stomp_while_turning(building = null) -> bool:
	if _stretch_queued or not can_stomp() or _airship_in_reach() != null:
		return false
	var want: Vector3 = Vector3(facing.x, 0.0, facing.z)
	if want.length_squared() < 0.000001:
		return false
	var saved: Vector3 = _heading
	_assumed_turn_time = turn_time_needed()
	_heading = want.normalized()
	var kind: StringName = _choose_attack()
	_heading = saved
	_assumed_turn_time = -1.0
	if kind != ATTACK_STOMP:
		return false
	_wind_up(ATTACK_STOMP, building)
	return true


## The kick without turning (user spec 2026-11-19): its lane runs ahead of her and, as the leg swings
## back, behind her. When the lane of one leg already reaches her target in the body's REAL direction,
## kicking now (its worth over its cooldown, no turn) is weighed against the best plan once turned (which
## pays the turn, as in _stomp_while_turning). At least as good: she kicks at once with that leg and
## holds her heading until it lands, so the lane does not swing off the target. Standing only.
func _kick_while_turning(building = null) -> bool:
	if _stretch_queued or stance != STANCE_STAND or is_switching_stance() or _airship_in_reach() != null:
		return false
	var best_side: float = 0.0
	var best_worth: float = 0.0
	var saved_side: float = kick_side
	for side in [1.0, -1.0]:
		kick_side = side
		if not _target_in_kick_lane(building):
			continue
		var worth: float = _worth_now(ATTACK_KICK)
		if worth > best_worth + 0.0001:
			best_worth = worth
			best_side = side
	kick_side = saved_side
	if best_side == 0.0:
		return false
	var now: float = best_worth / maxf(cooldown_for(ATTACK_KICK), 0.01)
	var turned: float = 0.0
	var want: Vector3 = Vector3(facing.x, 0.0, facing.z)
	if want.length_squared() > 0.000001:
		var saved: Vector3 = _heading
		_assumed_turn_time = turn_time_needed()
		_heading = want.normalized()
		turned = attack_value(_choose_attack())
		_heading = saved
		_assumed_turn_time = -1.0
	if now + 0.0001 < turned:
		return false
	kick_side = best_side
	_kick_leg_locked = true
	_wind_up(ATTACK_KICK, building)
	_kick_holds_heading = true
	return true


## Does the lane of the leg kick_side reach her current target (unit or building) right now?
func _target_in_kick_lane(building = null) -> bool:
	if building != null:
		return _building_target_valid() and _buildings_in_area(ATTACK_KICK).has(attack_building)
	return _target_valid(attack_target) and _victims(ATTACK_KICK).has(attack_target)


## Expected damage per second of the attack `kind` right now (see attack_worth).
## Read as a PLAN this is "a lead-in plus GOLEM_STANCE_PLAN_ATTACKS attacks":
## without a lead-in the attack's worth over its cooldown, with a stance switch
## the switch's time spread over those attacks (attack_time). The stomp is a
## lead-in of its own kind — see stomp_plan_value.
func attack_value(kind: StringName) -> float:
	if kind == ATTACK_STOMP:
		return stomp_plan_value()
	return attack_worth(kind) / attack_time(kind)


## Seconds the clip of the attack `kind` plays at the current size.
func attack_duration(kind: StringName) -> float:
	return clip_length(kind) / attack_speed(kind)


## The stomp as a plan (damage per second over the whole plan): it costs its
## cooldown, brings its own damage and leaves her crouched — so the ground
## attacks follow without a stance switch. Or she gets up again afterwards (the
## cooldown, or the clip plus the switch if that takes longer) and goes on
## kicking. The better continuation counts. A stomp that would strike nothing is
## worth nothing: she never jumps just to get down.
func stomp_plan_value() -> float:
	var lead: float = attack_worth(ATTACK_STOMP)
	if lead <= 0.0:
		return 0.0
	var n: float = float(Balance.GOLEM_STANCE_PLAN_ATTACKS)
	# From the crouch (may_plan_stomp: the angel golem) she gets up first — that whole switch
	# belongs to the plan.
	var rise: float = stance_switch_time() if stance == STANCE_CROUCH else 0.0
	var cooldown: float = rise + cooldown_for(ATTACK_STOMP)
	# The stomp itself needs no aim; she turns while she jumps, and only what is
	# left of the turn afterwards delays the directed attacks that follow.
	var turn: float = turn_time_needed()
	var best: float = 0.0
	for kind in [ATTACK_SLAM, ATTACK_DRUM]:
		best = maxf(best, (lead + n * attack_worth(kind))
			/ (maxf(cooldown, turn) + n * cooldown_for(kind)))
	var up: float = maxf(cooldown, rise + attack_duration(ATTACK_STOMP) + stance_switch_time())
	return maxf(best, (lead + n * attack_worth(ATTACK_KICK))
		/ (maxf(up, turn) + n * cooldown_for(ATTACK_KICK)))


## May she jump right now? Only standing, and not right after a stance change
## (the stomp ends crouched: she would rock up and down).
func can_stomp() -> bool:
	return stomp_enabled and stance == STANCE_STAND and not is_switching_stance() and stance_settled()


## Does she get up from the crouch just to jump (again)? Only the angel golem (user spec 2026-12-29).
func rises_to_stomp() -> bool:
	return false


## Is the stomp among the attacks she weighs right now? Standing when she may jump (can_stomp); a golem
## that rises_to_stomp() also from the crouch — she then gets up first (_attack_or_switch).
func may_plan_stomp() -> bool:
	return can_stomp() or (rises_to_stomp() and stomp_enabled and stance == STANCE_CROUCH
		and not is_switching_stance() and stance_settled())


## Seconds between two attacks at the current size (1,8 s .. 3 s at 80 m, linear on to 3,64 s at
## GOLEM_TEMPO_MAX_HEIGHT and no slower beyond — user spec 2026-12-21, before: 3 s from 80 m on).
func strike_cooldown() -> float:
	return lerpf(STRIKE_COOLDOWN, Balance.GOLEM_STRIKE_COOLDOWN_MAX, maxf(tempo_t(), 0.0))


## The cooldown the attack `kind` leaves behind: its cooldown in the attack table, grown
## with the rhythm (strike_cooldown over GOLEM_STRIKE_COOLDOWN). The slam is struck
## crouched and comes back faster; the stomp as long as its clip.
func cooldown_for(kind: StringName) -> float:
	return strike_cooldown() * (float(stand_attack(kind).get("cooldown", STRIKE_COOLDOWN)) / STRIKE_COOLDOWN)


## How fast the body turns (rad/s): GOLEM_TURN_RATE_FULL_SHARE of the fire ram's rate at 80 m, with the
## root of the size below and above (user spec 2026-11-19). Seated: sit_turn_rate().
func turn_rate() -> float:
	# (the crab walk turns as slowly as the sit — user spec 2026-11-18; it stays in STANCE_SIT)
	return sit_turn_rate() if stance == STANCE_SIT else standing_turn_rate(tempo_height())


## The standing turn rate of a golem `h` metres tall (rad/s).
static func standing_turn_rate(h: float) -> float:
	var at_max: float = Balance.FIRERAM_TURN_RATE * Balance.GOLEM_TURN_RATE_FULL_SHARE
	return at_max * sqrt(Balance.GOLEM_MAX_HEIGHT / maxf(h, Balance.GOLEM_HEIGHT))


## The seated turn rate (rad/s, user spec 2026-11-19/20): GOLEM_SIT_TURN_RATE_AT_MAX_DEG at
## GOLEM_MAX_HEIGHT, times (80 m / height) to the power GOLEM_SIT_TURN_EXPONENT below and above (flatter
## than the root: at 30 m 20 % slower than with it); below GOLEM_SIT_MIN_HEIGHT as at it.
func sit_turn_rate() -> float:
	return Golem.sit_turn_rate_at(tempo_height())


static func sit_turn_rate_at(h: float) -> float:
	var ratio: float = Balance.GOLEM_MAX_HEIGHT / maxf(h, Balance.GOLEM_SIT_MIN_HEIGHT)
	return deg_to_rad(Balance.GOLEM_SIT_TURN_RATE_AT_MAX_DEG) * pow(ratio, Balance.GOLEM_SIT_TURN_EXPONENT)


## Has her body turned to within `deg` degrees of the flat direction `dir`?
func is_turned_to(dir: Vector3, deg: float) -> bool:
	var d: Vector3 = Vector3(dir.x, 0.0, dir.z)
	if d.length_squared() < 0.000001:
		return true
	return heading().dot(d.normalized()) >= cos(deg_to_rad(deg))


## The direction the body really points (flat): `_heading` once it has been
## slewed, `facing` before the first tick.
func heading() -> Vector3:
	var h: Vector3 = _heading if _heading != Vector3.ZERO else facing
	h.y = 0.0
	return h.normalized() if h.length_squared() > 0.000001 else Vector3(0, 0, 1)


## Turns the body at once into the facing (tests, summoning).
func snap_heading() -> void:
	_heading = Vector3.ZERO


## Rotates the body toward `facing` at turn_rate() — the fire ram's slew.
func _slew_heading(delta: float) -> void:
	if _kick_holds_heading:
		if _pending_attack == ATTACK_KICK and state != State.DEAD:
			return   # a kick without turning: its lane stays on the target until it lands
		_kick_holds_heading = false
	var want_dir: Vector3 = Vector3(facing.x, 0.0, facing.z)
	if want_dir.length_squared() < 0.000001:
		return
	want_dir = want_dir.normalized()
	if _heading == Vector3.ZERO:
		_heading = want_dir
		return
	var cur: float = atan2(_heading.x, _heading.z)
	var diff: float = wrapf(atan2(want_dir.x, want_dir.z) - cur, -PI, PI)
	var step: float = turn_rate() * delta
	if absf(diff) <= step:
		_heading = want_dir
	else:
		var a: float = cur + signf(diff) * step
		_heading = Vector3(sin(a), 0.0, cos(a))


## Has the body turned to within GOLEM_ATTACK_ALIGN_DEG of the facing? Attacks
## only begin then.
func is_turned_to_facing() -> bool:
	var want_dir: Vector3 = Vector3(facing.x, 0.0, facing.z)
	if want_dir.length_squared() < 0.000001:
		return true
	return heading().dot(want_dir.normalized()) >= cos(deg_to_rad(Balance.GOLEM_ATTACK_ALIGN_DEG))


## While the body is still turning toward where it wants to go it walks slower
## (it does not glide sideways): full speed when aligned, down to
## GOLEM_TURN_MIN_SPEED_SHARE when it would have to walk backward.
func _slope_speed(slope: float) -> float:
	var crab: bool = crab_walking()
	if not crab and (stance != STANCE_STAND or is_switching_stance() or is_stretching()):
		return 0.0   # crouched, bending down, getting up or stretching: rooted
	if crab:
		_crab_pick_direction()   # (the path step has just pointed `facing` where she goes)
	var want_dir: Vector3 = Vector3(facing.x, 0.0, facing.z)
	var share: float = 1.0
	if want_dir.length_squared() > 0.000001:
		share = maxf(Balance.GOLEM_TURN_MIN_SPEED_SHARE, heading().dot(want_dir.normalized()))
	if crab:
		share *= Balance.GOLEM_CRAB_SPEED_SHARE   # 40 % of her walking speed (user spec 2026-11-19, before a third)
	return super._slope_speed(slope) * share


## Crab walk (user spec 2026-11-18): she may crawl backward, head first. `facing` points where she
## goes; she turns it round when going backward — when her goal asks for that heading at the end, or
## (no such wish) when it saves turning (hysteresis around the cross direction).
func _crab_pick_direction() -> void:
	var move: Vector3 = Vector3(facing.x, 0.0, facing.z)
	if move.length_squared() < 0.000001:
		return
	move = move.normalized()
	if _crab_want_heading != Vector3.ZERO:
		_crab_backward = _crab_want_heading.dot(move) < 0.0
	else:
		var d: float = heading().dot(move)
		if d < -0.1:
			_crab_backward = true
		elif d > 0.1:
			_crab_backward = false
	if _crab_backward:
		facing = -move


## Ground speed right now: that of her size (speed_for_size).
func current_speed() -> float:
	return speed_for_size(size_factor())


## Every golem walks straight through other units exactly while she tramples the enemies among
## them: from her first level / growth step / stage (user spec 2026-12-12, Balance.GOLEM_TRAMPLE_STAGE).
func ignores_unit_collision() -> bool:
	return tramples()


## SWITCHES of the level system (2026-11-16). The base golem answers them from
## its level; the demon golem (DemonGolem) has no levels and answers them from
## its height. Everything that used to ask `level` directly for one of these
## asks here.
## Does she trample what stands under her while she walks? (From level GOLEM_TRAMPLE_STAGE = 1.)
func tramples() -> bool:
	return level >= Balance.GOLEM_TRAMPLE_STAGE


## The giant's package (level 7): levels the ground, walks straight, tramples
## buildings and wrecks vehicles.
func is_giant() -> bool:
	return level >= Balance.GOLEM_MAX_LEVEL


## Does her trampling also hit buildings (hit points) and wreck ground vehicles? The giant; the
## Genesis golem from his giant stage (user spec 2026-11-23).
func tramples_structures() -> bool:
	return is_giant()


## Is `u` spared by her trampling? Another golem at least GOLEM_TRAMPLE_IMMUNE_SHARE of her height
## (user spec 2026-11-23).
func tramples_off(u) -> bool:
	return u is Golem and (u as Golem).height_m() >= height_m() * Balance.GOLEM_TRAMPLE_IMMUNE_SHARE - 0.0001


## Does he level the ground under him? Every golem from GOLEM_FLATTEN_MIN_HEIGHT on (user spec
## 2026-11-18; before: the giant of level 7, the genesis golem from stage 4).
func flattens() -> bool:
	return height_m() >= Balance.GOLEM_FLATTEN_MIN_HEIGHT - 0.0001


## Does the lifetime still run out? (Until the final-bonus level.)
func has_lifetime() -> bool:
	return level < Balance.GOLEM_FINAL_BONUS_LEVEL


## A kill — by an attack or underfoot: buys time, raises the health limit, patches
## the construct up (to that limit) and counts toward the next level.
## `_victim_hp`: the victim's health limit (kill_hp_of), -1 for one without health
## (building, vehicle, the ritual chamber's reward) — only the demon golem uses it.
func _credit_kill(_victim_hp: int = -1) -> void:
	kills += 1
	life_left += Balance.GOLEM_LIFE_PER_KILL
	var stage_ups: int = 0   # Stufenheilung (2026-12-11): levels 1-7 and growth steps, not overdrive
	while level < level_for_kills(kills):
		_level_up()
		stage_ups += 1
	var steps: int = growth_steps_for_kills(kills)
	if steps != growth_steps:
		stage_ups += maxi(steps - growth_steps, 0)
		growth_steps = steps
		_apply_speed()
		_queue_stretch()
	elif overdrive_active() \
			and overdrive_steps_for_kills(kills) != overdrive_steps_for_kills(kills - 1):
		_apply_speed()   # overdrive: the body grows on beyond 80 m
		_queue_stretch()
		if overdrive_complete():
			_announce_overdrive_complete()
	# The ceiling: +5 per kill up to 1000; the giant has the full 1000 at once,
	# and every growth step beyond level 7 lifts it by GOLEM_GROWTH_MAX_HP; the
	# overdrive adds GOLEM_OVERDRIVE_MAX_HP per step.
	if level >= Balance.GOLEM_MAX_LEVEL:
		max_health = max_health_cap()
	else:
		max_health = mini(max_health + Balance.GOLEM_MAX_HP_PER_KILL, max_health_cap())
	health = mini(health + Balance.GOLEM_HP_PER_KILL + Balance.GOLEM_STAGE_HEAL * stage_ups, max_health)


## She has reached 1 km in the overdrive: Main's WorldBreak lets the world break (Events bus;
## absent in headless tests).
func _announce_overdrive_complete() -> void:
	var bus: Node = get_node_or_null("/root/Events") if is_inside_tree() else null
	if bus != null:
		bus.golem_overdrive_complete.emit(self)


## Overdrive at 1 km, the end (user spec 2026-12-10, WorldBreak): she bursts like the fire
## ram (VehicleWreck.BLAST) — pieces of her size, in her current pose, thrown in proportion
## to her and slowed by GOLEM_OVERDRIVE_BURST_SLOWDOWN — and dies. Harms nobody: no blast
## damage, nobody's kill (as _crumble). Headless (no mesh data) she just dies.
func explode_overdrive() -> void:
	if state == State.DEAD:
		return
	_exploded = true
	if _model != null:
		if path_service != null:
			var k: float = maxf(_shown_size, 1.0)
			var slow: float = Balance.GOLEM_OVERDRIVE_BURST_SLOWDOWN
			var seed: int = int(position.x * 10.0) * 7919 + int(position.z * 10.0)
			var shards: BuildingShards = VehicleWreck.shatter(_model, VehicleWreck.BLAST,
				terrain_data, seed, Balance.GOLEM_OVERDRIVE_BURST_CELL, k / slow,
				Balance.GOLEM_OVERDRIVE_BURST_PIECES, true)
			if shards != null:
				# Same arcs as the fire ram's, scaled up by k and stretched in time by slow.
				shards.gravity = BuildingShards.GRAVITY * k / (slow * slow)
				shards.rest_time = Balance.GOLEM_OVERDRIVE_BURST_REST
				shards.sink_depth = BuildingShards.SINK_DEPTH * k
				shards.max_time = BuildingShards.MAX_TIME * slow + Balance.GOLEM_OVERDRIVE_BURST_REST
				shards.fall_off_disc = true
				path_service.register_projectile(shards)
		_model.visible = false
	life_left = 0.0
	health = 0
	last_harm_tribe = -1
	_die()


func death_sfx_key() -> StringName:
	return &"siege_death_burst" if _exploded else &"golem_death"


## A crewed vehicle WITHOUT its own hit points (the attack goes to its crew or crushes
## it); the steam tanks (CrewedVehicle.has_hull_health) are fought like any target.
static func plain_vehicle(u) -> bool:
	return u is CrewedVehicle and not (u as CrewedVehicle).has_hull_health()


## Health limit of a victim for the kill reward: a unit's max_health, -1 for a
## vehicle (it has no health) — read BEFORE the blow, the victim may be gone after.
static func kill_hp_of(u) -> int:
	if u is CrewedVehicle or not (u is Unit) or u.max_health <= 1:
		return -1
	return u.max_health


func _level_up() -> void:
	level += 1
	_queue_stretch()
	life_left += Balance.GOLEM_LEVEL_LIFETIME
	if level >= Balance.GOLEM_MAX_LEVEL:
		max_health = max_health_cap()   # the giant: 1000 + GOLEM_GIANT_MAX_HP (user spec 2026-11-18)
	_apply_speed()
	_sync_soa_flags()   # level 1 switches the unit collision off


func _apply_speed() -> void:
	speed = current_speed()
	# The manager mirrors the walk speed at registration ("static per unit kind")
	# — keep its copy in step, even though the golem is not kernel-walked today.
	if _idx >= 0 and path_service is UnitManager:
		(path_service as UnitManager).soa_speed[_idx] = speed
		# The target radius grows with the body (ranges against her).
		(path_service as UnitManager).soa_reach[_idx] = target_radius()


## Radius of the ground the giant levels: only where others can strike him —
## his target radius (user spec 2026-11-16; before: his whole body).
func flatten_radius() -> float:
	return target_radius()


## The height map of one levelling step under the golem at `at`: every terrain
## vertex within `radius` goes down to the LOWEST one among them, and around that
## plate the ground is cut back to a walkable bank (at most `slope` metres of
## rise per metre) — never raised. `max_drop` limits how far any vertex sinks in
## this one step (the levelling is gradual). Same plan format as
## FlattenSpell.flatten_targets. Empty when the ground under him is already
## level (spread <= `min_spread`).
##
## `natural` (vertex index -> height before this golem touched it) decides the
## LEVEL: the plate goes to the lowest NATURAL ground under him, so ground he has
## already lowered does not pull the level down any further. Vertices that
## already lie below that level are left alone (never raised).
##
## `floor_height` is the waterline guard: no vertex is lowered below it, and
## ground that already lies at or below it (the sea bed) is not touched at all.
##
## `blocked` (user spec 2026-12-06): vertices on these cells stay - the guard zones around buildings
## (level_guard_rect); they neither count for the level nor are lowered. `max_span` (same day): only
## ground at most this far above the level is touched - higher ground (a cliff) stays as it is.
## Since 2026-12-10 the level, the spread and the lowered ground come only from ground connected to the
## spot under him (_flatten_reached, _reachable_plan).
static func flatten_plan(td: TerrainData, at: Vector3, radius: float, slope: float,
		min_spread: float, max_drop: float = INF, natural: Dictionary = {},
		floor_height: float = -INF, blocked: Array[Rect2i] = [], max_span: float = INF) -> Dictionary:
	var cs: float = TerrainData.CELL_SIZE
	var empty: Dictionary = {"indices": PackedInt32Array(), "targets": PackedFloat32Array(),
		"rect": Rect2i()}
	var cx: float = at.x / cs
	var cz: float = at.z / cs
	var rv: float = radius / cs
	# A first guess from every free vertex under him: it only sizes the box the level is looked for in.
	var lo: float = INF
	var hi: float = -INF
	var core: Rect2i = _vertex_box(maxi(ceili(cx - rv), 0), maxi(ceili(cz - rv), 0),
		mini(floori(cx + rv), td.verts - 1), mini(floori(cz + rv), td.verts - 1))
	if not core.has_area():
		return empty
	var core_guard: PackedByteArray = _guard_mask(core, blocked)
	for vz in range(core.position.y, core.end.y):
		var row: int = (vz - core.position.y) * core.size.x - core.position.x
		for vx in range(core.position.x, core.end.x):
			var d2: float = (float(vx) - cx) * (float(vx) - cx) + (float(vz) - cz) * (float(vz) - cz)
			if d2 > rv * rv or core_guard[row + vx] != 0:
				continue
			var idx0: int = vz * td.verts + vx
			lo = minf(lo, float(natural.get(idx0, td.heights[idx0])))
			hi = maxf(hi, td.heights[idx0])
	if lo == INF:
		return empty
	# Never below the waterline: at the shore the plate stops just above the sea.
	lo = maxf(lo, floor_height)
	# The level (lowest NATURAL ground) and the spread (from what is there NOW, so a finished plate is
	# recognised as level; only ground within max_span of the level, a cliff above it stays - 2026-12-06)
	# count only ground CONNECTED to the spot under him (user spec 2026-12-10): a low spot behind a
	# guard zone or a cliff does not pull the level down. The barriers depend on the level, so it is
	# settled in a few rounds; the box holds every bank the final level can need.
	var lbank: float = minf(max_span, maxf(hi - lo, 0.0)) / maxf(slope, 0.05) + cs
	var lreach: float = rv + lbank / cs
	var lbox: Rect2i = _vertex_box(maxi(int(ceil(cx - lreach)), 0), maxi(int(ceil(cz - lreach)), 0),
		mini(int(floor(cx + lreach)), td.verts - 1), mini(int(floor(cz + lreach)), td.verts - 1))
	var reached: PackedByteArray = PackedByteArray()
	var level_guard: PackedByteArray = _guard_mask(lbox, blocked)
	for _round in range(4):
		reached = _flatten_reached(td, lbox, cx, cz, radius, lo, level_guard, max_span)
		if reached.is_empty():
			return empty
		var lo2: float = INF
		for local in range(reached.size()):
			if reached[local] == 0 or not _box_vertex_within(lbox, local, cx, cz, rv):
				continue
			var idx1: int = _box_vertex_index(td, lbox, local)
			lo2 = minf(lo2, float(natural.get(idx1, td.heights[idx1])))
		lo2 = maxf(lo2, floor_height)
		if absf(lo2 - lo) < 0.001:
			break
		lo = lo2
	hi = -INF
	for local in range(reached.size()):
		if reached[local] == 0 or not _box_vertex_within(lbox, local, cx, cz, rv):
			continue
		var h: float = td.heights[_box_vertex_index(td, lbox, local)]
		if h - lo <= max_span:
			hi = maxf(hi, h)
	if hi == -INF or hi - lo <= min_spread:
		return empty
	# The bank reaches as far as the highest ground under him needs to come down.
	var bank: float = (hi - lo) / maxf(slope, 0.05) + cs
	var reach_v: float = rv + bank / cs
	var box: Rect2i = _vertex_box(maxi(int(ceil(cx - reach_v)), 0), maxi(int(ceil(cz - reach_v)), 0),
		mini(int(floor(cx + reach_v)), td.verts - 1), mini(int(floor(cz + reach_v)), td.verts - 1))
	if box.size.x <= 0 or box.size.y <= 0:
		return empty
	# First pass: the barriers and the targets; then only what is connected to the spot under him
	# (user spec 2026-12-10, _reachable_plan).
	var guard: PackedByteArray = _guard_mask(box, blocked)
	var passable: PackedByteArray = PackedByteArray()
	passable.resize(box.size.x * box.size.y)
	var want: PackedFloat32Array = PackedFloat32Array()
	want.resize(box.size.x * box.size.y)
	want.fill(INF)
	var seed_local: int = -1
	var seed_d: float = INF
	for vz in range(box.position.y, box.end.y):
		for vx in range(box.position.x, box.end.x):
			var d: float = sqrt((float(vx) - cx) * (float(vx) - cx)
				+ (float(vz) - cz) * (float(vz) - cz)) * cs
			var limit: float = lo + maxf(d - radius, 0.0) * slope
			var idx: int = vz * td.verts + vx
			if td.heights[idx] <= floor_height:
				continue   # sea bed
			if td.heights[idx] - lo > max_span or guard[(vz - box.position.y) * box.size.x + vx - box.position.x] != 0:
				continue   # a cliff high above the level, or the guard zone of a building (2026-12-06)
			if floor_height > -INF and _next_to_water(td, vx, vz):
				continue   # the shore itself stays: lowering it moves the sea inland
			var local: int = (vz - box.position.y) * box.size.x + (vx - box.position.x)
			passable[local] = 1
			if d <= radius and d < seed_d:
				seed_d = d
				seed_local = local
			if td.heights[idx] <= limit + 0.01:
				continue   # already at or below the plate / the bank
			want[local] = maxf(limit, td.heights[idx] - max_drop)
	return _reachable_plan(td, box, passable, want, seed_local)


## Which vertices of `box` count for the level of the standing levelling at level `lo`: those connected to
## the vertex nearest to (cx, cz) within `radius` (box-local flags, empty when there is none). Barriers are the
## guard zones and cliffs more than max_span above the level. Sea bed and shore are NOT barriers here (unlike
## for the lowering itself): water next to his ground still sets the level to the waterline, as before.
static func _flatten_reached(td: TerrainData, box: Rect2i, cx: float, cz: float, radius: float,
		lo: float, guard: PackedByteArray, max_span: float) -> PackedByteArray:
	var cs: float = TerrainData.CELL_SIZE
	var passable: PackedByteArray = PackedByteArray()
	passable.resize(box.size.x * box.size.y)
	var seed_local: int = -1
	var seed_d: float = INF
	for vz in range(box.position.y, box.end.y):
		for vx in range(box.position.x, box.end.x):
			var h: float = td.heights[vz * td.verts + vx]
			if h - lo > max_span or guard[(vz - box.position.y) * box.size.x + vx - box.position.x] != 0:
				continue
			var local: int = (vz - box.position.y) * box.size.x + (vx - box.position.x)
			passable[local] = 1
			var d: float = sqrt((float(vx) - cx) * (float(vx) - cx) + (float(vz) - cz) * (float(vz) - cz)) * cs
			if d <= radius and d < seed_d:
				seed_d = d
				seed_local = local
	if seed_local < 0:
		return PackedByteArray()
	return _flood_from(passable, box.size.x, box.size.y, seed_local)


## The terrain vertex index of a box-local vertex.
static func _box_vertex_index(td: TerrainData, box: Rect2i, local: int) -> int:
	return (box.position.y + local / box.size.x) * td.verts + box.position.x + local % box.size.x


## Whether a box-local vertex lies within `rv` vertices of (cx, cz).
static func _box_vertex_within(box: Rect2i, local: int, cx: float, cz: float, rv: float) -> bool:
	var dx: float = float(box.position.x + local % box.size.x) - cx
	var dz: float = float(box.position.y + local / box.size.x) - cz
	return dx * dx + dz * dz <= rv * rv


## Whether a vertex touches the sea (one of its eight neighbours at or below the
## waterline). Bugfix 2026-11-16: lowering such a vertex pulled the waterline
## inland - right under the giant who was levelling there, who then drowned.
static func _next_to_water(td: TerrainData, vx: int, vz: int) -> bool:
	for dz in range(-1, 2):
		for dx in range(-1, 2):
			var nx: int = vx + dx
			var nz: int = vz + dz
			if (dx == 0 and dz == 0) or nx < 0 or nz < 0 or nx >= td.verts or nz >= td.verts:
				continue
			if td.heights[nz * td.verts + nx] <= TerrainData.SEA_LEVEL + WATER_EPS:
				return true
	return false


## Level 7, the giant: the ground he stands on becomes level — it sinks to the
## lowest spot under his body (user spec) — gradually, at most GOLEM_FLATTEN_RATE
## metres per second. Checked every GOLEM_FLATTEN_INTERVAL, one morph at a time; the usual terrain rules apply (TerrainMorph: buildings on
## a new edge burst, the flooded drown, everything rides the moving ground).
# Only cache an empty plan. The exact height rows cover the widest possible
# bank plus the one-vertex shoreline check, including changes by other spells.
var _level_at: Vector2 = Vector2.INF
var _level_radius: float = 0.0
var _level_rows: Array[PackedFloat32Array] = []
var _level_guards: Array[Rect2i] = []


func _level_snapshot(radius: float) -> bool:
	var at := Vector2(position.x, position.z)
	var cs: float = TerrainData.CELL_SIZE
	var extent: int = ceili((radius + Balance.GOLEM_LEVEL_MAX_SPAN /
		maxf(Balance.GOLEM_FLATTEN_SLOPE, 0.05)) / cs) + 2
	var n: int = terrain_data.verts
	var box: Rect2i = Rect2i(floori(at.x / cs), floori(at.y / cs), 1, 1).grow(extent)
	box = box.intersection(Rect2i(0, 0, n, n))
	var guards := _sit_blocked_cells(box.grow(1))
	var rows: Array[PackedFloat32Array] = []
	for z in range(box.position.y, box.end.y):
		rows.append(terrain_data.heights.slice(z * n + box.position.x, z * n + box.end.x))
	if _level_at == at and _level_radius == radius and _level_guards == guards and _level_rows == rows:
		return true
	_level_at = at
	_level_radius = radius
	_level_guards = guards
	_level_rows = rows
	return false


func _tick_flatten(delta: float) -> void:
	if not flattens() or terrain_ctx == null or terrain_data == null \
			or path_service == null or is_sit_locked():
		return
	_flatten_timer -= delta
	if _flatten_timer > 0.0:
		return
	_flatten_timer = Balance.GOLEM_FLATTEN_INTERVAL
	if _flatten_morph != null and is_instance_valid(_flatten_morph) and not _flatten_morph.done:
		return
	_flatten_morph = null
	var radius: float = flatten_radius()
	if _level_snapshot(radius):
		return
	var plan: Dictionary = flatten_plan(terrain_data, position, radius,
		Balance.GOLEM_FLATTEN_SLOPE, Balance.GOLEM_FLATTEN_MIN_SPREAD,
		Balance.GOLEM_FLATTEN_RATE * Balance.GOLEM_FLATTEN_INTERVAL, _flatten_natural,
		TerrainData.SEA_LEVEL + Balance.GOLEM_FLATTEN_ABOVE_WATER, _level_guards,
		Balance.GOLEM_LEVEL_MAX_SPAN)
	var touched: PackedInt32Array = plan.indices
	if touched.is_empty():
		return
	_level_at = Vector2.INF
	# Remember what the ground looked like before he lowered it (first touch only).
	for idx in touched:
		if not _flatten_natural.has(idx):
			_flatten_natural[idx] = terrain_data.heights[idx]
	_prune_flatten_memory()
	var morph: TerrainMorph = TerrainMorph.new()
	morph.setup(terrain_ctx, plan, Balance.GOLEM_FLATTEN_DURATION)
	path_service.register_projectile(morph)
	_flatten_morph = morph


## Keeps the memory of natural heights from growing without bound: once it is
## large, everything far behind him is forgotten (ground he returns to later then
## simply counts as natural again).
func _prune_flatten_memory() -> void:
	if _flatten_natural.size() < FLATTEN_MEMORY_MAX or terrain_data == null:
		return
	var keep: float = flatten_radius() * 4.0 + 20.0
	var verts: int = terrain_data.verts
	for idx in _flatten_natural.keys():
		var dx: float = float(idx % verts) * TerrainData.CELL_SIZE - position.x
		var dz: float = float(idx / verts) * TerrainData.CELL_SIZE - position.z
		if dx * dx + dz * dz > keep * keep:
			_flatten_natural.erase(idx)


## Permanent healing from level 1 on: GOLEM_LEVEL_REGEN health per second and
## level, right through a fight — up to max_health, which only kills raise
## (without that limit he would heal himself up endlessly).
func _tick_level_regen(delta: float) -> void:
	if regen_per_second() <= 0.0 or health >= max_health:
		_level_regen_frac = 0.0
		return
	_level_regen_frac += regen_per_second() * delta
	if _level_regen_frac >= 1.0:
		var heal: int = int(_level_regen_frac)
		_level_regen_frac -= float(heal)
		health = mini(health + heal, max_health)


## Trampling (from level 1): every enemy under the body takes damage while the
## golem WALKS — never while it stands, and the same victim at most once per
## GOLEM_TRAMPLE_INTERVAL. Same victims as the attacks: living, targetable, on
## the ground, no devices; own units are never hurt.
func _tick_trample(delta: float) -> void:
	if not _trampled.is_empty():
		for id in _trampled.keys():
			_trampled[id] -= delta
			if _trampled[id] <= 0.0:
				_trampled.erase(id)
	if not _trampled_friends.is_empty():
		for id in _trampled_friends.keys():
			_trampled_friends[id] -= delta
			if _trampled_friends[id] <= 0.0:
				_trampled_friends.erase(id)
	var crab: bool = crab_walking()
	# Turning on the seat she treads under her feet and hands as in the crab walk (user spec 2026-11-20).
	var sit_turn: bool = not crab and sit_turn_tramples()
	if not tramples() or path_service == null or _tick_pos == Vector3.INF or delta <= 0.0 \
			or (is_sit_locked() and not crab and not sit_turn):
		return
	if not sit_turn:
		var walked: float = Vector2(position.x - _tick_pos.x, position.z - _tick_pos.z).length()
		# In the crab walk turning on the spot counts as well (user spec 2026-11-20): her limbs step round.
		var turned: bool = crab and _tick_heading != Vector3.ZERO \
			and _tick_heading.angle_to(heading()) / delta > CRAB_TURN_MIN_RATE
		if walked / delta < Balance.GOLEM_TRAMPLE_MIN_SPEED and not turned:
			return
	# Target cap (max_targets): at most that many things are under his feet "at
	# once" — everything trampled stays in _trampled for its interval (units 1 s,
	# vehicles 2 s, buildings 4 s), and while that list is full nothing new is
	# trampled. Units first (nearest first), then vehicles, then buildings.
	var room: int = max_targets() - _trampled.size()
	var damage: int = trample_damage()
	# Where she treads: her body circle — in the crab walk only her four limbs (user spec
	# 2026-11-18), one circle each; the target cap counts for all four together.
	var circles: PackedVector3Array = _trample_circles()
	var radius: float = collision_radius() if crab else trample_radius()
	# Scan as far as her limbs reach — in the crab walk too (2026-12-07: with the refined models' sit
	# posture her hands lie just outside the crab body circle, GOLEM_CRAB_BODY_RADIUS, which only sets her
	# collision and hit circle).
	if sit_turn or crab:
		radius = 0.0 if sit_turn else radius
		for c in circles:
			radius = maxf(radius, Vector2(c.x - position.x, c.z - position.z).length() + c.y)
	var limbs: bool = crab or sit_turn
	# Animals under her feet (plans/10p stage 2): outside her target cap — walking, she
	# tramples a whole herd that stays in her way.
	AnimalHarm.trample(self, position, radius, circles if limbs else PackedVector3Array(), damage,
		Balance.GOLEM_TRAMPLE_INTERVAL)
	if room <= 0 and not hits_friends():
		return
	var under: Array[Unit] = []
	for u in path_service.get_units_in_radius(position, radius):
		if not limbs or _trample_gap(circles, u.position) <= 0.0:
			under.append(u)
	under.sort_custom(func(a: Unit, b: Unit) -> bool:
		return _trample_gap(circles, a.position) < _trample_gap(circles, b.position))
	if hits_friends():
		_trample_friends(under, circles, damage)
	for u in under:
		if room <= 0:
			return
		if u == self or u.state == State.DEAD or u.tribe_id == tribe_id:
			continue
		if not u.is_targetable() or u.is_airborne() or Golem.plain_vehicle(u):
			continue
		if crushes_vehicle(u):
			continue   # a tank under a giant's feet loses stages like every vehicle (below)
		if tramples_off(u):
			continue   # a golem at least a quarter her height is not hurt by her feet (2026-11-23)
		var id: int = u.get_instance_id()
		if _trampled.has(id):
			continue
		_trampled[id] = Balance.GOLEM_TRAMPLE_INTERVAL
		room -= 1
		_no_combat_timer = 0.0
		var hp: int = kill_hp_of(u)
		var before: int = u.health
		u.take_damage(damage, self)
		var gone: bool = not is_instance_valid(u) or u.state == State.DEAD or u.doomed
		tally(&"crab_trample" if crab else (&"sit_turn_trample" if sit_turn else &"trample"), 0, 1, 1 if gone else 0,
			before - (maxi(u.health, 0) if is_instance_valid(u) else 0))
		if gone:
			_credit_kill(hp)
	if not tramples_structures():
		return
	# The giant (maximum level) also walks over vehicles that do not fly his
	# flag: one crush hit per vehicle every GOLEM_TRAMPLE_VEHICLE_INTERVAL.
	for u in under:
		if room <= 0:
			return
		if u == self or not crushes_vehicle(u):
			continue
		var vid: int = u.get_instance_id()
		if _trampled.has(vid):
			continue
		_trampled[vid] = Balance.GOLEM_TRAMPLE_VEHICLE_INTERVAL
		room -= 1
		_no_combat_timer = 0.0
		_crush_vehicle(u)
	# ... and walks buildings down as well: half the trampling damage in hit points every
	# GOLEM_TRAMPLE_BUILDING_INTERVAL for each enemy building under him (2026-11-18).
	if building_manager == null:
		return
	for b in building_manager.buildings.duplicate():
		if room <= 0:
			return
		if not is_instance_valid(b) or b.health <= 0 or b.tribe_id == tribe_id \
				or not b.is_attackable():
			continue
		var touched: bool = false
		for c in circles:
			if b.footprint_distance_to(Vector2(c.x, c.z)) <= c.y:
				touched = true
				break
		if not touched:
			continue
		var bid: int = b.get_instance_id()
		if _trampled.has(bid):
			continue
		_trampled[bid] = Balance.GOLEM_TRAMPLE_BUILDING_INTERVAL
		room -= 1
		_no_combat_timer = 0.0
		_strike_building(b, building_damage_for(damage))


## Overdrive friendly fire under her feet: her own units (no golems), ground vehicles and buildings
## where she treads take the trampling like enemies — each on its own interval, outside the target
## cap, never as a kill, without passing herself on as the attacker.
func _trample_friends(under: Array[Unit], circles: PackedVector3Array, damage: int) -> void:
	for u in under:
		if u == self or u.tribe_id != tribe_id or u.state == State.DEAD or u.is_golem():
			continue
		var id: int = u.get_instance_id()
		if _trampled_friends.has(id):
			continue
		if u is CrewedVehicle:
			if crushes_own_vehicle(u):
				_trampled_friends[id] = Balance.GOLEM_TRAMPLE_VEHICLE_INTERVAL
				(u as CrewedVehicle).take_crush_hit(position)
			continue
		if not u.is_targetable() or u.is_airborne():
			continue
		_trampled_friends[id] = Balance.GOLEM_TRAMPLE_INTERVAL
		u.take_damage(damage)
	if building_manager == null or not tramples_structures():
		return
	# Destruction immediately removes a building and shifts the remaining indices.
	# Resolve all contacts before the first hit can change the list.
	var touched: Array[Building] = []
	for bi in building_manager.building_indices_touching(position, trample_radius() * 2.0):
		var b: Building = building_manager.buildings[bi]
		if not is_instance_valid(b) or b.health <= 0 or b.tribe_id != tribe_id or not b.is_attackable():
			continue
		if _trampled_friends.has(b.get_instance_id()):
			continue
		for c in circles:
			if b.footprint_distance_to(Vector2(c.x, c.z)) <= c.y:
				touched.append(b)
				break
	for b in touched:
		if not is_instance_valid(b) or b.health <= 0:
			continue
		_trampled_friends[b.get_instance_id()] = Balance.GOLEM_TRAMPLE_BUILDING_INTERVAL
		b.take_damage(building_damage_for(damage))


## Does she tread while she turns on the seat (user spec 2026-11-20)? Seated (not in the crab stand), turning.
func sit_turn_tramples() -> bool:
	return stance == STANCE_SIT and _seat_center != Vector3.INF and not is_crabbing() and is_sit_turning()


## Where she treads (x, z = middle, y = radius): her body circle, in the crab walk her four limbs, turning on
## the seat her feet and hands where they rest (circles as large as the crab walk's limbs).
func _trample_circles() -> PackedVector3Array:
	var out: PackedVector3Array = PackedVector3Array()
	if crab_walking():
		var r: float = crab_limb_radius()
		for p in crab_contacts():
			out.append(Vector3(p.x, r, p.z))
	elif sit_turn_tramples():
		var r: float = crab_limb_radius()
		for p in [sit_combat.foot_point(1.0), sit_combat.foot_point(-1.0), sit_combat.hand_point(1.0),
				sit_combat.hand_point(-1.0)]:
			out.append(Vector3(p.x, r, p.z))
	else:
		out.append(Vector3(position.x, trample_radius(), position.z))
	return out


## How far p lies outside the nearest of the circles (negative: inside).
static func _trample_gap(circles: PackedVector3Array, p: Vector3) -> float:
	var best: float = INF
	for c in circles:
		best = minf(best, Vector2(p.x - c.x, p.z - c.z).length() - c.y)
	return best


## Golems never stand inside one another (user spec 2026-11-16): whichever
## level or tribe, two of them keep the sum of their body radii apart. While they
## overlap each steps away from the other — the smaller body yields more —, the
## pair at most at walking speed, and never onto ground it could not walk on. (The ordinary
## unit separation is switched off for golems from level 1 on, so they need their
## own.)
func _tick_golem_separation(delta: float) -> void:
	if not (path_service is UnitManager) or delta <= 0.0 or is_rooted():
		return   # (a sitting golem is not pushed: the other one yields all the way)
	var mine: float = collision_radius()
	var push: Vector2 = Vector2.ZERO
	for u in (path_service as UnitManager).vehicles:
		if u == self or not is_instance_valid(u) or not (u is Golem) or u.state == State.DEAD:
			continue
		var other: Golem = u as Golem
		var theirs: float = other.collision_radius()
		var need: float = _golem_need(other)
		var away: Vector2 = Vector2(position.x - other.position.x, position.z - other.position.z)
		var dist: float = away.length()
		if dist >= need:
			continue
		if dist < 0.001:
			# Exactly on top of each other: a fixed direction per pair, no dice.
			away = Vector2(1.0, 0.0) if get_instance_id() < other.get_instance_id() \
				else Vector2(-1.0, 0.0)
			dist = 0.0
		else:
			away /= dist
		# The pair closes its overlap at most at the faster one's walking speed, and
		# each takes its share of that: the bigger the OTHER body, the more she
		# yields — so a giant hardly moves for a small golem.
		var close: float = minf(need - dist, maxf(current_speed(), other.current_speed()) * delta)
		var share: float = 1.0 if other.is_rooted() else theirs / (mine + theirs)
		push += away * close * share
	if push == Vector2.ZERO:
		_tick_golem_yield(delta)
		return
	var next: Vector3 = Vector3(position.x + push.x, position.y, position.z + push.y)
	if not _can_be_pushed_to(next):
		return
	position = next
	_snap_to_ground()
	_sync_soa_pos()


## Distance at which this golem and `other` touch (centre to centre).
func _golem_need(other: Golem) -> float:
	return golem_pair_need(collision_radius(), height_m(), other.collision_radius(), other.height_m())


## Touching distance of two golems with body radii `ra`, `rb` and heights `ha`, `hb`: GOLEM_BODY_GAP of
## the sum of the radii — but a golem that reaches no higher than the other's knees
## (GOLEM_KNEE_HEIGHT_SHARE) only meets that one's legs: GOLEM_LEG_RADIUS_SHARE of its radius (user spec
## 2026-11-18). The same number for both of the pair.
static func golem_pair_need(ra: float, ha: float, rb: float, hb: float) -> float:
	if ha <= hb * Balance.GOLEM_KNEE_HEIGHT_SHARE:
		rb *= Balance.GOLEM_LEG_RADIUS_SHARE
	elif hb <= ha * Balance.GOLEM_KNEE_HEIGHT_SHARE:
		ra *= Balance.GOLEM_LEG_RADIUS_SHARE
	return (ra + rb) * Balance.GOLEM_BODY_GAP


## Is another golem (or a ground vehicle) standing right in her way toward `point`
## — touching her and ahead of her (within 60 degrees of the direction)? Then she
## does not shove it (user spec 2026-11-17): the attack is struck from the full
## reach.
func _golem_in_the_way(point: Vector3) -> bool:
	var dir: Vector2 = Vector2(point.x - position.x, point.z - position.z)
	if dir.length_squared() < 0.000001:
		return false
	dir = dir.normalized()
	var contact: float = maxf(Balance.GOLEM_CONTACT_MIN,
		trample_radius() * Balance.GOLEM_CONTACT_SHARE)
	for other in CrewedVehicle.big_bodies_near(self):
		var rel: Vector2 = Vector2(other.position.x - position.x, other.position.z - position.z)
		var d: float = rel.length()
		if d > CrewedVehicle.clearance(self, other) + contact or d < 0.001:
			continue
		if rel.dot(dir) / d >= 0.5:
			return true
	return false


## The goal of her march is taken by other golems or ground vehicles (her body
## would not fit there)
## and she is already close to it — closer than the blocker's touching distance
## plus GOLEM_BLOCKED_ARRIVE_BODIES of her own body radii (user spec 2026-11-17:
## near enough counts as arrived; she does not try to push them off the spot).
func blocked_goal_reached(goal: Vector3) -> bool:
	var to_goal: float = _flat_dist(position, goal)
	var slack: float = trample_radius() * Balance.GOLEM_BLOCKED_ARRIVE_BODIES
	for other in CrewedVehicle.big_bodies_near(self):
		var need: float = CrewedVehicle.clearance(self, other)
		if _flat_dist(goal, other.position) < need and to_goal <= need + slack:
			return true
	return false


## A march whose goal other golems occupy ends close to it (blocked_goal_reached).
func _tick_move(delta: float) -> void:
	if _pending_target == Vector3.INF and _has_path() \
			and blocked_goal_reached(_path[_path.size() - 1]):
		_clear_path()
		_on_path_finished()
		return
	super._tick_move(delta)


## Out of the way (user spec 2026-11-17): an idle, standing golem that another golem
## or a ground vehicle is marching into steps aside — across its course, toward the
## side she already leans to — instead of being shoved along in front of it
## (CrewedVehicle.yield_offset). Not when the walker wants to get to the very spot
## she stands on (it stops short, see blocked_goal_reached) or stops before it gets
## to her.
func _tick_golem_yield(delta: float) -> void:
	if state != State.IDLE or stance != STANCE_STAND or is_switching_stance() 			or is_stretching() or _pending_attack != &"":
		return
	var step_max: float = current_speed() * Balance.BODY_YIELD_SPEED_SHARE * delta
	for other in CrewedVehicle.big_bodies_near(self):
		var off: Vector2 = CrewedVehicle.yield_offset(self, other,
			CrewedVehicle.clearance(self, other), step_max)
		if off == Vector2.ZERO:
			continue
		for s in [1.0, -1.0]:
			var next: Vector3 = Vector3(position.x + off.x * s, position.y, position.z + off.y * s)
			if _can_be_pushed_to(next):
				position = next
				_snap_to_ground()
				_sync_soa_pos()
				return
		return


## May another golem push her onto this spot? Only where she could walk herself.
func _can_be_pushed_to(next: Vector3) -> bool:
	if terrain_data == null:
		return true
	if walks_straight():
		return giant_line_clear(terrain_data, position, next, giant_step_limit(), crosses_water())
	if crosses_water() and terrain_data.get_height(next.x, next.z) <= TerrainData.SEA_LEVEL + WATER_EPS:
		return giant_line_clear(terrain_data, position, next, giant_step_limit(), true)
	return nav_grid == null or nav_grid.is_cell_walkable(nav_grid.world_to_cell(next))


## Time is up: the construct falls apart (a normal death — corpse, sink, removal).
func _crumble() -> void:
	if state == State.DEAD:
		return
	life_left = 0.0
	health = 0
	# Falling apart (lifetime, the demon's last growth step) is nobody's kill.
	last_harm_tribe = -1
	_die()


# --- Combat -------------------------------------------------------------------------

## Sent off WITHOUT an attack order (a plain move), the golem walks to his goal
## and lets himself be beaten on the way (user spec 2026-11-15): the base rule
## "a fleeing unit hits back after every third melee hit" would stop him at every
## skirmish he passes. Standing still or on an attack-move he fights as usual.
func _maybe_retaliate(attacker) -> void:
	if (state == State.MOVE and not move_aggressive) or is_sit_locked():
		return
	super._maybe_retaliate(attacker)


## An attacking animal by the same rule; at a building she goes on (user spec 2026-12-28).
func defend_against_animal(a: Animal, bitten: bool) -> void:
	if state == State.ATTACK or (state == State.MOVE and not move_aggressive) or is_sit_locked():
		return
	super.defend_against_animal(a, bitten)


## Melee cannot reach flyers — _is_ranged() would otherwise let the base lock
## onto airborne targets.
func _begin_attack(enemy: Unit) -> void:
	if is_sit_locked():
		return   # seated (or on the way): no attacks in this first stage
	if enemy != null and is_instance_valid(enemy) and enemy.is_airborne():
		return
	# Out of a march (attack-move) or while already walking up to a target she
	# closes in; from a standstill she strikes at full reach (user spec 2026-11-17).
	var walking: bool = state == State.MOVE or (state == State.ATTACK and _closing_in)
	super._begin_attack(enemy)
	_closing_in = walking


## Lean attack loop without the group machinery: close to REACH, then attack on
## cooldown. Stays object-ticked (no SoA melee hold) — there are only ever a
## handful of golems.
##
## Target discipline (user feedback 2026-09-06): the golem does NOT run after a
## target it just hurled away while other enemies stand within reach — it turns
## on the nearest one in reach instead. Only when nobody is in reach does it
## chase; a target still in the air is waited for, not followed.
## That holds for targets she picked HERSELF. An ordered target (order_attack:
## player, AI) is kept and followed through the crowd (user report 2026-11-16).
##
## While an attack is wound up she stands and finishes it: no retargeting, no
## chasing in mid-swing.
func _tick_attack(delta: float) -> void:
	if _pending_attack != &"" or is_switching_stance() or is_stretching():
		_attack_cooldown -= delta
		return
	if not _unit_target_attackable(attack_target) or attack_target.tribe_id == tribe_id:
		_tick_no_unit_target(delta)
		return
	var target: Unit = attack_target
	if has_ordered_building() and not _near_ordered_building(target):
		_retarget_or_idle()   # it left the building's surroundings: next one there, or the building
		return
	if _priority_recheck(delta, target):
		return
	# To the rim of its target circle (bugfix 2026-11-23): a big golem is struck at its edge —
	# measured to its middle, a small golem never got close enough (the bodies keep apart).
	var dist: float = reach_dist_to(target)
	if dist > reach() or target.is_airborne():
		# An ORDERED target is kept (user report 2026-11-16: the order was ignored
		# while others fought around her — a golem is never tied down in melee):
		# she walks after it through the crowd. Only a target she picked herself
		# gives way to whoever stands in reach.
		var near: Unit = null if _target_ordered else _nearest_enemy_in_reach()
		if near != null and has_ordered_building() and not _near_ordered_building(near):
			near = null
		# Only to one that deserves more attention (2026-12-06, attention_dist): with equal weight the one
		# in reach always does; the shaman she chases is not given up for a brave at her feet.
		if near != null and near != target and attention_dist(near) < attention_dist(target):
			_begin_attack(near)   # retarget keeps the cooldown (state stays ATTACK)
			return
		if target.is_airborne():
			_in_melee = false
			if _has_path():
				_clear_path()
			_face_point(target.position)   # wait for the body to land
			return
		_in_melee = false
		_closing_in = true   # she has to walk: she will close in to strike distance
		if not _approach(target.position, delta):
			_mark_target_unreachable(target)
			_retarget_or_idle()
			return
		_face_point(target.position)
		return
	if _keeps_closing_in(dist, target.position) and _approach(target.position, delta):
		_in_melee = false
		_attack_cooldown -= delta   # the next blow is ready when she gets there
		_face_point(target.position)
		return
	_closing_in = false
	if _has_path():
		_clear_path()
	_in_melee = true
	_face_point(target.position)
	_attack_cooldown -= delta
	if _attack_cooldown <= 0.0:
		_aim_at_airship()   # an airship in reach goes first: she turns to it (2026-12-06)
		if not is_turned_to_facing():
			# Still turning toward it (see turn_rate) — a kick whose lane (ahead or behind
			# her) already reaches it, or the stomp, may come at once when it pays.
			if not _kick_while_turning():
				_stomp_while_turning()
			return
		_attack_or_switch()


## Target priority in a fight she picked herself (user spec 2026-12-06): every GOLEM_PRIORITY_RECHECK
## seconds she looks whether an enemy fighting her (in her aggro radius) or the shaman — only within
## her REACH (user spec 2026-12-06: she does not drop every target because the shaman marches into her
## aggro radius out of reach) — deserves more attention than `target` (attention_dist); then she turns
## on it. Ordered targets (player, AI) and the ordered building assault stay as they are. True when she
## switched.
func _priority_recheck(delta: float, target: Unit) -> bool:
	if _target_ordered or has_ordered_building():
		return false
	_priority_timer -= delta
	if _priority_timer > 0.0:
		return false
	_priority_timer = Balance.GOLEM_PRIORITY_RECHECK
	var pri: Unit = _priority_foe(aggro_radius(), reach())
	if pri == null or pri == target or attention_dist(pri) >= attention_dist(target):
		return false
	_begin_attack(pri)   # retarget keeps the cooldown (state stays ATTACK)
	return true


## Does she walk on although the target (`dist` away) is already within her reach?
## Only when she had to walk to it anyway (_closing_in), stands upright, it is
## still beyond strike_distance() and no other golem stands in her way — then the
## full reach will do (user spec 2026-11-17).
func _keeps_closing_in(dist: float, point: Vector3) -> bool:
	return _closing_in and stance == STANCE_STAND and dist > strike_distance() \
		and not _golem_in_the_way(point)


## Nearest living, standing enemy within reach() that the golem can strike (no
## flyers, no sitting converts, no devices); null when nobody is that close.
## "Nearest" by attention_dist (2026-12-06): the shaman first, whoever fights her at half the distance.
func _nearest_enemy_in_reach() -> Unit:
	if path_service == null:
		return null
	var best: Unit = null
	var best_d: float = INF
	for u in path_service.get_units_in_radius(position, reach() + _max_target_radius()):
		if u == self or u.tribe_id == tribe_id or u.state == State.DEAD \
				or u.state == State.SIT:
			continue
		if not u.is_targetable() or u.is_airborne() or Golem.plain_vehicle(u) \
				or FogOfWar.veiled(tribe_id, u):
			continue
		var d: float = reach_dist_to(u)   # to the rim of a big body (bugfix 2026-11-23)
		# The shaman and whoever fights her count nearer (user spec 2026-12-06, attention_dist).
		if d <= reach() and d / foe_weight(u) < best_d:
			best_d = d / foe_weight(u)
			best = u
	return best


## Building assault from OUTSIDE (the _is_ranged() dispatch lands here): walk to
## just inside REACH of the footprint, then attack on cooldown. The target
## building is guaranteed its stage per attack even when the area geometry
## misses it (e.g. an odd footprint corner) — see _land_attack.
func _bombard_building(building, delta: float) -> void:
	if _pending_attack != &"" or is_switching_stance() or is_stretching():
		_attack_cooldown -= delta
		return
	var center: Vector3 = building.center_world()
	var flat: Vector2 = Vector2(position.x, position.z)
	var gap: float = building.footprint_distance_to(flat)
	if gap > reach() - 0.5:
		_in_melee = false
		_closing_in = true   # she has to walk: she will close in to strike distance
		# Never path onto the footprint itself (unwalkable): stop short of it.
		_approach(stand_off_point(position, center, reach() * APPROACH_RANGE_FRACTION), delta)
		_face_point(center)
		return
	# Closing in on the building: toward the nearest point of its footprint (the
	# A* goal snaps off the footprint itself).
	if _keeps_closing_in(gap + 0.5, center) \
			and _approach(stand_off_point(position, center, 0.0), delta):
		_in_melee = false
		_attack_cooldown -= delta
		_face_point(center)
		return
	_closing_in = false
	if _has_path():
		_clear_path()
	_in_melee = true
	_face_point(center)
	_attack_cooldown -= delta
	if _attack_cooldown <= 0.0:
		_aim_at_airship()   # an airship in reach goes first: she turns to it (2026-12-06)
		if not is_turned_to_facing():
			if not _kick_while_turning(building):   # a lane that already reaches it
				_stomp_while_turning(building)   # the stomp needs no aim
			return
		_attack_or_switch(building)


## True when the point at (along, side) in the heading frame lies inside the
## slam: the circle around the spot where the hands come down. `scale` = the
## golem's reach_factor() (1 = level 0) and sizes the circle; `limb` = her
## limb_factor() and says how far ahead the hands land (omitted: like `scale`).
static func in_slam_area(along: float, side: float, scale: float = 1.0,
		limb: float = -1.0) -> bool:
	var a: float = along - SLAM_FORWARD * (limb if limb > 0.0 else scale)
	var r: float = SLAM_RADIUS * scale
	return a * a + side * side <= r * r


## True when the point lies in the kick's lane: straight ahead of the golem and,
## for the backswing, a shorter stretch behind her.
## `scale` sizes the lane's width, `limb` its length (omitted: like `scale`).
static func in_kick_lane(along: float, side: float, scale: float = 1.0,
		limb: float = -1.0) -> bool:
	var long: float = limb if limb > 0.0 else scale
	return along >= -KICK_BACK * long and along <= KICK_LENGTH * long \
		and absf(side) <= KICK_HALF_WIDTH * scale


static func in_attack_area(kind: StringName, along: float, side: float,
		scale: float = 1.0, limb: float = -1.0) -> bool:
	if kind == ATTACK_KICK:
		return in_kick_lane(along, side, scale, limb)
	return in_slam_area(along, side, scale, limb)


## Where the impact of the attack `kind` lies in its clip at speed 1 (seconds, ATTACK_CLIP;
## the drum: its first hit, the stomp: the landing).
static func attack_windup(kind: StringName) -> float:
	return float(ATTACK_CLIP.get(kind, ATTACK_CLIP[ATTACK_SLAM])["impact"])


## Playback speed of an attack animation (user spec 2026-11-19): exactly so fast that
## the clip fills the attack's cooldown — one attack flows straight into the next, she
## never stands idle in a fight, and the cooldown is the only time to balance. The
## cooldown grows with the size (strike_cooldown; the demon golem's is 15 % shorter),
## so a giant's clips stretch further.
func attack_speed(kind: StringName) -> float:
	var clip: float = clip_length(kind)
	return clip / cooldown_for(kind) if clip > 0.0 else 1.0


## Seconds from the start of an attack to its impact at the current size: the impact's
## share of its clip, of the cooldown.
func current_windup(kind: StringName) -> float:
	return attack_windup(kind) / attack_speed(kind)


# --- The giant's straight routes (maximum level) ---------------------------------------

## Sample distance along a line the giant wants to walk (metres).
const GIANT_LINE_STEP: float = 0.5

## From the highest level on the giant walks in straight lines: buildings, trees
## and ordinary terrain no longer stop him (user spec 2026-11-15). Only the sea,
## the rim of the world and big cliffs do.
func walks_straight() -> bool:
	return is_giant()


## The tallest step the giant still takes: metres of height per metre of way.
func giant_step_limit() -> float:
	return height_m() * Balance.GOLEM_GIANT_STEP_SHARE


## True when a giant can walk the straight line from `from` to `to`: ground all
## the way (no void), never the sea, and no cliff taller than `max_step` metres
## within one metre of way. Buildings and the walkability grid are NOT asked —
## that is the point.
## `allow_water`: the sea does not stop the line (golems from 30 m on, user spec 2026-11-18).
static func giant_line_clear(td: TerrainData, from: Vector3, to: Vector3,
		max_step: float, allow_water: bool = false) -> bool:
	var a: Vector2 = Vector2(from.x, from.z)
	var b: Vector2 = Vector2(to.x, to.z)
	var dist: float = a.distance_to(b)
	var steps: int = maxi(1, int(ceil(dist / GIANT_LINE_STEP)))
	# Heights of the two samples before the current one: the cliff test compares
	# over a full metre (two samples), so a slope sampled finely is not mistaken
	# for level ground.
	var h_prev: float = td.get_height(a.x, a.y)
	var h_prev2: float = h_prev
	for i in range(1, steps + 1):
		var p: Vector2 = a.lerp(b, float(i) / float(steps))
		if not td.has_ground(p.x, p.y):
			return false
		var h: float = td.get_height(p.x, p.y)
		if h <= TerrainData.SEA_LEVEL + WATER_EPS and not allow_water:
			return false
		if absf(h - h_prev2) > max_step:
			return false
		h_prev2 = h_prev
		h_prev = h
	return true


## Where a route to `target` ends for the giant: the point itself, or — when it
## lies inside a building or on ground nobody can stand on — the nearest
## walkable cell (he walks THROUGH buildings, he does not stop inside one).
func _giant_goal(target: Vector3) -> Vector3:
	var goal: Vector3 = target
	var wet: bool = crosses_water() and terrain_data.has_ground(target.x, target.z) \
		and terrain_data.get_height(target.x, target.z) <= TerrainData.SEA_LEVEL + WATER_EPS
	if nav_grid != null and not wet:   # (from 30 m a goal in the water stays where it is)
		var cell: Vector2i = nav_grid.world_to_cell(target)
		if not nav_grid.is_cell_walkable(cell):
			var near: Vector2i = nav_grid.nearest_walkable_cell(cell)
			if near.x >= 0:
				goal = nav_grid.cell_to_world(near)
	goal.y = terrain_data.get_height(goal.x, goal.z)
	return goal


## Pulls a planned route straight: from each point on, every waypoint is skipped
## that the giant can reach in one straight line. What is left are the few bends
## the sea or a big cliff really force — no zigzag along the grid, no detour
## around a house. (Binary search for the furthest reachable waypoint: not exact
## where reachability flips back and forth, but cheap and always a valid route —
## the next waypoint of the planned path is taken when nothing further works.)
func _straighten(path: PackedVector3Array) -> PackedVector3Array:
	if path.size() < 2 or terrain_data == null:
		return path
	var limit: float = giant_step_limit()
	var out: PackedVector3Array = PackedVector3Array()
	var anchor: Vector3 = position
	var i: int = 0
	var last: int = path.size() - 1
	while i <= last:
		var far: int = i
		if giant_line_clear(terrain_data, anchor, path[last], limit, crosses_water()):
			far = last
		else:
			var lo: int = i
			var hi: int = last - 1
			while lo < hi:
				var mid: int = (lo + hi + 1) / 2
				if giant_line_clear(terrain_data, anchor, path[mid], limit, crosses_water()):
					lo = mid
				else:
					hi = mid - 1
			far = lo
		out.append(path[far])
		anchor = path[far]
		i = far + 1
	return out


## A move order: the giant takes the straight line when it is free — at once,
## without the path queue. Otherwise the normal search runs (and its result is
## straightened, see _plan_path_to / _apply_worker_path).
func _start_path_to(target: Vector3) -> void:
	if (walks_straight() or crosses_water()) and terrain_data != null:
		var goal: Vector3 = _giant_goal(target)
		if _straight_ok(position, goal):
			_clear_soa_hold()
			_pending_target = Vector3.INF   # cancels a queued request, like set_path
			_path = PackedVector3Array([goal])
			_path_index = 0
			_set_state(State.MOVE)
			return
	super._start_path_to(target)


func _plan_path_to(target: Vector3, allow_partial: bool = false) -> bool:
	if not (walks_straight() or crosses_water()) or terrain_data == null:
		return super._plan_path_to(target, allow_partial)
	var goal: Vector3 = _giant_goal(target)
	if _straight_ok(position, goal):
		_path = PackedVector3Array([goal])
		_path_index = 0
		return true
	if not super._plan_path_to(target, allow_partial):
		return false
	if not walks_straight():
		return true
	_path = _straighten(_path)
	_path_index = 0
	return true


## May she take the straight line from `a` to `b`? The giant always when it is clear (from 30 m
## also through water); a golem of 30 m or more that does not walk straight otherwise (the genesis
## golem) only where the line crosses water — on land she keeps her paths.
func _straight_ok(a: Vector3, b: Vector3) -> bool:
	if not giant_line_clear(terrain_data, a, b, giant_step_limit(), crosses_water()):
		return false
	return walks_straight() or line_touches_water(terrain_data, a, b)


## Does the straight line from `a` to `b` run over water anywhere (sampled every metre)?
static func line_touches_water(td: TerrainData, a: Vector3, b: Vector3) -> bool:
	var d: float = Vector2(a.x, a.z).distance_to(Vector2(b.x, b.z))
	var n: int = maxi(1, int(ceil(d)))
	for i in range(n + 1):
		var p: Vector3 = a.lerp(b, float(i) / float(n))
		if td.get_height(p.x, p.z) <= TerrainData.SEA_LEVEL + WATER_EPS:
			return true
	return false


## A path from the PathWorker (the game's path queue); the giant straightens it.
## The base class drops the centre of her own cell (_trim_own_cell_waypoint): with
## her slow turn the body first swung up to 170 degrees the wrong way toward it
## (user report 2026-11-16).
func _apply_worker_path(request_id: int, cells: PackedVector2Array) -> void:
	super._apply_worker_path(request_id, cells)
	if walks_straight() and _has_path() and _path_index == 0:
		_path = _straighten(_path)


## The last metres to a target (combat approach): everyone else stops at a cell
## that is not walkable, the giant only at the sea, the void or a big cliff.
func _step_toward(point: Vector3, delta: float) -> void:
	if not walks_straight() or terrain_data == null:
		super._step_toward(point, delta)
		return
	var flat: Vector2 = Vector2(position.x, position.z)
	var flat_target: Vector2 = Vector2(point.x, point.z)
	var to_target: Vector2 = flat_target - flat
	if to_target.length_squared() > 0.000001:
		facing = Vector3(to_target.x, 0.0, to_target.y).normalized()
	var next: Vector2 = flat.move_toward(flat_target, _slope_speed(_slope_ahead(to_target)) * delta)
	if not giant_line_clear(terrain_data, position, Vector3(next.x, 0.0, next.y),
			giant_step_limit(), crosses_water()):
		return
	position = Vector3(next.x, position.y, next.y)
	_snap_to_ground()


# --- Airships (maximum level) ---------------------------------------------------------

func can_strike_air() -> bool:
	return level >= Balance.GOLEM_FINAL_BONUS_LEVEL


## Nearest enemy airship the golem can swat right now: maximum level only, a
## crewed ship (a neutral one is nobody's target), within reach() — measured
## FLAT, the same reach as on the ground.
func _airship_in_reach() -> Airship:
	if not can_strike_air() or path_service == null:
		return null
	if _ordered_ship != null and is_instance_valid(_ordered_ship) and _ordered_ship.auto_attackable() 			and _flat_dist(position, _ordered_ship.position) <= reach():
		return _ordered_ship   # the ordered one first
	var best: Airship = null
	var best_d: float = INF
	for u in path_service.get_enemy_vehicles_in_radius(position, reach(), tribe_id):
		if not (u is Airship) or not (u as Airship).auto_attackable():
			continue
		var d: float = _flat_dist(position, u.position)
		if d < best_d:
			best_d = d
			best = u as Airship
	return best


## Is `ship` worth more than the ground right now? No priority (user spec 2026-12-10): it counts as
## Balance.GOLEM_AIRSHIP_UNIT_COUNT units against the most her ground attacks would strike from where
## she stands (ground_target_count); a tie goes to the ground. The ship the player ordered always wins.
func airship_beats_ground(ship: Airship) -> bool:
	if ship == null:
		return false
	if ship == _ordered_ship:
		return true
	return float(Balance.GOLEM_AIRSHIP_UNIT_COUNT) > best_ground_count()


## The most targets one of her ground attacks would strike right now (ground_target_count), over every
## attack she has standing or crouched, both kick legs. Leaves kick_side as it was.
func best_ground_count() -> float:
	var kinds: Array[StringName] = [ATTACK_SLAM, ATTACK_DRUM]
	if may_plan_stomp():
		kinds.append(ATTACK_STOMP)
	var best: float = 0.0
	for kind in kinds:
		best = maxf(best, ground_target_count(kind))
	var side: float = kick_side
	for leg in [1.0, -1.0]:
		kick_side = leg
		best = maxf(best, ground_target_count(ATTACK_KICK))
	kick_side = side
	return best


## How many targets the attack `kind` would strike as the airship comparison counts them: every unit
## its foe_weight (her attention: one fighting her counts double, the shaman always wins), a building
## GOLEM_BUILDING_VALUE_SHARE, a vehicle 1 — after the target cap, like the landing.
func ground_target_count(kind: StringName) -> float:
	var struck: Dictionary = _struck_targets(kind)
	var n: float = 0.0
	for u in struck.units:
		n += foe_weight(u)
	n += Balance.GOLEM_BUILDING_VALUE_SHARE * float((struck.buildings as Array).size())
	return n + float((struck.vehicles as Array).size())


## Enemies on the ground in her aggro radius, as the airship comparison counts them (foe_weight each):
## so many keep her from walking after a ship (_tick_air_chase).
func ground_foes_in_aggro() -> float:
	if path_service == null:
		return 0.0
	var n: float = 0.0
	for u in path_service.get_units_in_radius(position, aggro_radius()):
		if u == self or u.tribe_id == tribe_id or u.state == State.DEAD or u.is_airborne() \
				or not u.is_targetable() or FogOfWar.veiled(tribe_id, u):
			continue
		n += foe_weight(u)
	return n


## Where the golem has to walk to get under `ship`: the spot below it when he
## can reach that on foot, else the nearest walkable spot that still lies within
## striking distance of the ship. Vector3.INF = out of his reach (open water, the
## void, another island).
func _chase_point(ship: Airship) -> Vector3:
	if nav_grid == null:
		return Vector3.INF
	var below: Vector3 = Vector3(ship.position.x, position.y, ship.position.z)
	var cell: Vector2i = nav_grid.nearest_walkable_cell(nav_grid.world_to_cell(below))
	if cell.x < 0:
		return Vector3.INF
	var spot: Vector3 = nav_grid.cell_to_world(cell)
	if _flat_dist(spot, below) > reach() * AIR_CHASE_STAND:
		return Vector3.INF
	if not nav_grid.same_island(position, spot):
		return Vector3.INF
	return spot


## Nearest crewed enemy airship within GOLEM_AIR_CHASE_RADIUS that the golem can
## get under on foot.
func _chase_target() -> Airship:
	if not can_strike_air() or path_service == null:
		return null
	var best: Airship = null
	var best_d: float = INF
	for u in path_service.get_enemy_vehicles_in_radius(position,
			Balance.GOLEM_AIR_CHASE_RADIUS, tribe_id):
		if not (u is Airship) or not (u as Airship).auto_attackable():
			continue
		var d: float = _flat_dist(position, u.position)
		if d < best_d and _chase_point(u as Airship) != Vector3.INF:
			best_d = d
			best = u as Airship
	return best


## The airship chase (maximum level): an IDLE golem walks after a reachable enemy
## airship and keeps re-aiming while it moves; the swat itself comes from
## _tick_air_strike as soon as the ship is in reach. It is an attack-move, so he
## still deals with what stands in his way. Any order from outside ends it.
func _tick_air_chase(delta: float) -> void:
	if not can_strike_air() or is_sit_locked():
		return
	_chase_timer -= delta
	if _chase_timer > 0.0:
		return
	_chase_timer = AIR_CHASE_INTERVAL
	if _ordered_ship != null:
		if is_instance_valid(_ordered_ship) and _ordered_ship.state != State.DEAD 				and _ordered_ship.auto_attackable():
			_chase_ship = _ordered_ship
			_aim_at_ordered_ship()   # the ship drifts: re-aim
			return
		_ordered_ship = null   # it fell (or nobody serves aboard): back to her own choices
		_chase_ship = null
	var chasing: bool = _chase_ship != null and state == State.MOVE
	if state != State.IDLE and not chasing:
		return
	if float(Balance.GOLEM_AIRSHIP_UNIT_COUNT) <= ground_foes_in_aggro():
		# More foes around her than the ship is worth (user spec 2026-12-10): she lets it be.
		_chase_ship = null
		if chasing:
			_clear_path()
			_pending_target = Vector3.INF
			_set_state(State.IDLE)
		return
	var ship: Airship = _chase_target()
	_chase_ship = ship
	if ship == null:
		return
	if _flat_dist(position, ship.position) <= reach() * AIR_CHASE_STAND:
		return   # close enough: stand and swat
	_own_order = true
	order_move(_chase_point(ship), false, true)
	_own_order = false


## An order from outside (player, AI) ends the airship chase; the chase's own
## move orders pass through.
## Her own marches (air chase, ship approach) are no player order: the Shift queue stays.
func _is_internal_order() -> bool:
	return _own_order


func order_move(target: Vector3, queue_up: bool = false, aggressive: bool = false) -> void:
	if is_sit_locked():
		# Seated: only stand_up() reaches her — unless she may crab-walk (user spec 2026-11-18; on her way
		# down the order waits until she sits).
		if crab_takes_orders():
			_crab_focus = null
			crab_to(target, null)
		return
	if not _own_order:
		_chase_ship = null
		_ordered_ship = null
	_ordered_building = null
	super.order_move(target, queue_up, aggressive)


## The airship `u` rides on as deck crew (null: none).
static func airship_of_rider(u: Unit) -> Airship:
	if u != null and is_instance_valid(u) and u.rides_airborne() and u.siege_engine is Airship:
		return u.siege_engine as Airship
	return null


## Attack order on an enemy AIRSHIP (user report 2026-11-19: the order went to a deck passenger, whom
## she took for a unit on the ground — she sat down "within reach" and fought on below it). Seated and
## not stationary: the ship becomes her crawl target — backward to it, her back to it, the headbutt from
## the crab stand (GolemSitCombat starts nothing new until she is up, she does not sit down for other
## foes on the way and does not give up on it). Standing, once she can strike the air: she walks under
## it and swats it. False when she can do nothing against it now.
func order_attack_airship(ship: Airship) -> bool:
	if ship == null or not is_instance_valid(ship) or ship.tribe_id == tribe_id or not ship.auto_attackable():
		return false
	if is_sit_locked():
		if not crab_takes_orders():
			return false
		_crab_focus = ship
		return crab_to(Vector3.INF, ship)
	if not can_strike_air():
		return false
	_end_attack()
	_clear_building_target()
	_ordered_building = null
	_ordered_ship = ship
	_chase_ship = ship
	_chase_timer = 0.0
	_aim_at_ordered_ship()
	return true


## Standing after the ordered airship: under it she stops (the swat comes from _tick_air_strike), far off
## she walks to the spot below it — a plain march, she does not stop for the fights on the way.
func _aim_at_ordered_ship() -> void:
	if _flat_dist(position, _ordered_ship.position) <= reach() * AIR_CHASE_STAND:
		if state == State.MOVE:
			_clear_path()
			_pending_target = Vector3.INF
			_set_state(State.IDLE)
		return
	var spot: Vector3 = _chase_point(_ordered_ship)
	if spot == Vector3.INF:
		return   # not to be reached on foot (over open water): she swats it if it comes by
	_own_order = true
	order_move(spot, false, false)
	_own_order = false


func order_attack(enemy: Unit) -> void:
	var ship: Airship = airship_of_rider(enemy)
	if ship != null:
		order_attack_airship(ship)   # a deck passenger: she goes for the ship (user report 2026-11-19)
		return
	if is_sit_locked():
		if crab_takes_orders() and enemy != null and is_instance_valid(enemy) and enemy.tribe_id != tribe_id:
			_crab_focus = enemy   # crawl within reach, sit down, strike (user spec 2026-11-18)
			crab_to(Vector3.INF, enemy)
		return
	_chase_ship = null
	_ordered_ship = null
	_ordered_building = null
	super.order_attack(enemy)


func order_attack_building(building) -> void:
	if is_sit_locked():
		if crab_takes_orders() and building != null and is_instance_valid(building) and building.tribe_id != tribe_id:
			_crab_focus = building
			crab_to(Vector3.INF, building)
		return
	_chase_ship = null
	_ordered_ship = null
	var walking: bool = state == State.MOVE or (state == State.ATTACK and _closing_in)
	super.order_attack_building(building)
	_ordered_building = attack_building if attack_building == building else null
	_closing_in = walking


## EXPLICIT BUILDING ORDER (user report 2026-11-16): sent against a building she
## still went for units that did not stand anywhere near it — the base takes any
## enemy in the aggro radius (for her up to 60 m). While the ordered building
## stands she only fights units in reach OF THE BUILDING (footprint distance up to
## her reach: the ones she strikes from her place there anyway); the others she
## lets be. A unit that moves out of that range is dropped, and she goes back to
## the building. A building she picked herself keeps the old rule (units first).
func has_ordered_building() -> bool:
	if _ordered_building == null:
		return false
	if attack_building != _ordered_building or not _building_target_valid():
		_ordered_building = null
		return false
	return true


## Is `u` within her reach of the ordered building's footprint?
func _near_ordered_building(u: Unit) -> bool:
	return u != null and is_instance_valid(u) and has_ordered_building() \
		and _ordered_building.footprint_distance_to(Vector2(u.position.x, u.position.z)) <= reach()


## Nearest enemy unit she may fight during the ordered assault (see above), or null.
func _enemy_near_ordered_building() -> Unit:
	if path_service == null:
		return null
	var b = _ordered_building
	var centre: Vector3 = b.center_world()
	var half: float = Vector2(b.footprint.x, b.footprint.y).length() * 0.5 * TerrainData.CELL_SIZE
	var best: Unit = null
	var best_d: float = INF
	for u in path_service.get_units_in_radius(centre, half + reach()):
		if u == self or u.tribe_id == tribe_id or u.state == State.DEAD or u.state == State.SIT:
			continue
		if not u.is_targetable() or u.is_airborne() or Golem.plain_vehicle(u):
			continue
		if not _near_ordered_building(u) or FogOfWar.veiled(tribe_id, u):
			continue
		var d: float = _flat_dist(position, u.position)
		if d < best_d:
			best_d = d
			best = u
	return best


## The base's enemy scan (assault fallback, retargeting) — during the ordered
## assault only units near the building count.
func _scan_for_enemy(radius: float, max_examined: int = 0) -> Unit:
	if is_sit_locked():
		return null
	if has_ordered_building():
		return _enemy_near_ordered_building()
	var best: Unit = super._scan_for_enemy(radius, max_examined)
	# The base scan measures to the middle; an enemy golem counts from the rim of its target circle
	# (bugfix 2026-11-23: a small golem at a giant's feet never noticed it).
	var big: Unit = _nearest_enemy_golem(radius)
	if big != null and (best == null or attention_dist(big) < attention_dist(best)):
		best = big
	# The shaman and whoever fights her get more attention (user spec 2026-12-06, foe_weight).
	var pri: Unit = _priority_foe(radius)
	if pri != null and (best == null or attention_dist(pri) < attention_dist(best)):
		best = pri
	return best


## Of the enemies with more than the plain attention (foe_weight > 1: the shaman, whoever fights her)
## within `radius` (to the rim) the one with the least attention_dist — null if none. The shaman only
## within `shaman_radius`.
func _priority_foe(radius: float, shaman_radius: float = INF) -> Unit:
	if path_service == null:
		return null
	var best: Unit = null
	var best_d: float = INF
	var now: int = UnitManager.game_ms
	for u in path_service.get_units_in_radius(position, radius + _max_target_radius()):
		if not _strikable_foe(u) or foe_weight(u) <= 1.0 or FogOfWar.veiled(tribe_id, u):
			continue
		if int(_unreach_targets.get(u.get_instance_id(), 0)) > now:
			continue
		if reach_dist_to(u) > radius or (u is Shaman and reach_dist_to(u) > shaman_radius):
			continue
		var d: float = attention_dist(u)
		if d < best_d:
			best_d = d
			best = u
	return best


## An enemy unit she can strike: living, standing (no sitting converts), targetable, on the ground,
## no device.
func _strikable_foe(u) -> bool:
	if u == null or not is_instance_valid(u) or u == self or not (u is Unit):
		return false
	if u.tribe_id == tribe_id or u.state == State.DEAD or u.state == State.SIT or u.doomed:
		return false
	return u.is_targetable() and not u.is_airborne() and not Golem.plain_vehicle(u)


## The nearest enemy golem whose target circle lies within `radius` (to its rim) — null if none.
func _nearest_enemy_golem(radius: float) -> Golem:
	if not (path_service is UnitManager):
		return null
	var best: Golem = null
	var best_d: float = radius
	var now: int = UnitManager.game_ms
	for v in (path_service as UnitManager).vehicles:
		if not (v is Golem) or not is_instance_valid(v) or v == self or v.tribe_id == tribe_id:
			continue
		var g: Golem = v as Golem
		if g.state == State.DEAD or g.doomed or not g.is_targetable() or g.is_airborne() \
				or FogOfWar.veiled(tribe_id, g):
			continue
		if int(_unreach_targets.get(g.get_instance_id(), 0)) > now:
			continue
		var d: float = reach_dist_to(g)
		if d <= best_d:
			best_d = d
			best = g
	return best


## Retargeting after a fight: during the ordered assault no "fight on against my
## own attackers" (they may stand anywhere) — the next unit near the building,
## else back to the building.
func _retarget_or_idle() -> void:
	if not has_ordered_building():
		super._retarget_or_idle()
		return
	_end_attack()
	var enemy: Unit = _enemy_near_ordered_building()
	if enemy != null:
		_begin_attack(enemy)
		return
	_set_state(State.ATTACK)


## Winds up the upward strike at `ship` — only once her body has turned to it (within
## GOLEM_ATTACK_ALIGN_DEG, like every directed attack; user spec 2026-12-06: before, she struck at once
## and hit a ship right behind her). Until then she only turns toward it. True when she wound up.
func _swat(ship: Airship) -> bool:
	_face_point(ship.position)
	if not is_turned_to_facing():
		return false
	_wind_up(ATTACK_SWAT, null, ship)
	return true


## An attack is due in melee (unit or building): with an airship in reach that is worth more than the
## ground (airship_beats_ground) she turns to IT, not to her ground target — it goes first
## (_attack_or_switch), and the swat waits until she faces it (_swat).
func _aim_at_airship() -> void:
	if stance == STANCE_SIT:
		return
	var ship: Airship = _airship_in_reach()
	if ship != null and airship_beats_ground(ship):
		_face_point(ship.position)


## Swats at an airship in reach while NOT in the melee loop (idle, walking,
## closing in on something) — in melee the attack loop does it on its own
## cooldown. One shared cadence: _wind_up resets _air_cooldown.
func _tick_air_strike(delta: float) -> void:
	_air_cooldown = maxf(_air_cooldown - delta, 0.0)
	if _air_cooldown > 0.0 or _pending_attack != &"" or not can_strike_air() or is_sit_locked():
		return
	if stance != STANCE_STAND or is_switching_stance() or is_stretching() or _stretch_queued:
		return   # the strike at an airship is a standing one; a stretch goes first
	if state == State.ATTACK and _in_melee:
		return
	var ship: Airship = _airship_in_reach()
	if ship == null:
		return
	if not airship_beats_ground(ship):
		_air_cooldown = AIR_CHASE_INTERVAL   # more on the ground: look again a little later
		return
	_swat(ship)


## Heading frame of the golem: [forward, right], flat in XZ.
func _heading_frame() -> Array[Vector3]:
	var forward: Vector3 = heading()   # where the body really points
	return [forward, Vector3(-forward.z, 0.0, forward.x)]


## Every enemy unit the attack `kind` would strike right now: living, targetable,
## on the ground, no devices (they have no HP) — sitting converts included.
## `friends` (overdrive friendly fire): her OWN units in the area instead of the enemies — no golems.
func _victims(kind: StringName, friends: bool = false) -> Array[Unit]:
	var out: Array[Unit] = []
	if path_service == null:
		return out
	var frame: Array[Vector3] = _heading_frame()
	var forward: Vector3 = frame[0]
	var right: Vector3 = frame[1]
	# The zone's measures once per scan, not per candidate (perf 2026-12-07: a giant
	# in a thousand-strong melee spent ~3 ms per scan on them). Point targets get the
	# same arithmetic as _in_hit_zone; big bodies (target_radius > 0) still go through it.
	var here: Vector3 = position
	var lim2: float = 0.0   # stomp: radius²; slam/drum: area radius²
	var front: float = 0.0   # kick: lane ahead; slam/drum: the hit point's distance ahead
	var back: float = 0.0
	var mid: float = 0.0
	var half: float = 0.0
	if kind == ATTACK_STOMP:
		lim2 = stomp_radius() * stomp_radius()
	elif kind == ATTACK_KICK:
		var ext: Vector2 = _kick_extent()
		front = ext.x
		back = ext.y
		mid = kick_side * kick_leg_offset()
		half = KICK_HALF_WIDTH * reach_factor() + Balance.GOLEM_KICK_LANE_SLACK
	else:
		var scale: float = slam_scale() * _ground_factor(kind)
		var limb: float = limb_factor()
		front = SLAM_FORWARD * (limb if limb > 0.0 else scale)
		var r: float = SLAM_RADIUS * scale
		lim2 = r * r
	for u in path_service.get_units_in_radius(position, _hit_zone_reach(kind) + _max_target_radius()):
		if u == self or u.state == State.DEAD or (u.tribe_id == tribe_id) != friends:
			continue
		if friends and u.is_golem():
			continue
		var inside: bool
		if u.target_radius() > 0.0:
			inside = _in_hit_zone(kind, _zone_point_of(kind, u, forward, right), forward, right)
		else:
			var rel: Vector3 = u.position - here
			if kind == ATTACK_STOMP:
				inside = rel.x * rel.x + rel.z * rel.z <= lim2
			else:
				var along: float = rel.x * forward.x + rel.z * forward.z
				var side: float = rel.x * right.x + rel.z * right.z
				if kind == ATTACK_KICK:
					inside = along >= -back and along <= front and absf(side - mid) <= half
				else:
					var a: float = along - front
					inside = a * a + side * side <= lim2
		if not inside:
			continue
		if not u.is_targetable() or u.is_airborne() or Golem.plain_vehicle(u):
			continue   # protected reserves, flyers, and devices (no HP) are out
		out.append(u)
	return out


## Largest target circle of any unit right now (UnitManager.max_target_radius): broad scans
## widen by it, so a big body whose middle lies outside the scan is still found.
func _max_target_radius() -> float:
	return (path_service as UnitManager).max_target_radius() if path_service is UnitManager else 0.0


## The point of `u` her attack `kind` is tested at (bugfix 2026-11-23: small golems never struck big
## ones): an ordinary unit is a point; a big body (another golem, Unit.target_radius) is struck
## anywhere on its target circle — the point of that circle nearest to the hit zone. For the round
## zones (slam, drum, stomp) that is the point nearest the zone's middle, for the kick's lane the
## point nearest the lane — the zone touches the circle exactly when that point lies in it.
func _zone_point_of(kind: StringName, u: Unit, forward: Vector3, right: Vector3) -> Vector3:
	var r: float = u.target_radius()
	if r <= 0.0:
		return u.position
	var ref: Vector3 = position
	if kind == ATTACK_KICK:
		var rel: Vector3 = u.position - position
		var ext: Vector2 = _kick_extent()
		var mid: float = kick_side * kick_leg_offset()
		var half: float = KICK_HALF_WIDTH * reach_factor() + Balance.GOLEM_KICK_LANE_SLACK
		var along: float = clampf(rel.x * forward.x + rel.z * forward.z, -ext.y, ext.x)
		var side: float = clampf(rel.x * right.x + rel.z * right.z, mid - half, mid + half)
		ref = position + forward * along + right * side
	elif kind != ATTACK_STOMP:
		ref = position + forward * (SLAM_FORWARD * limb_factor())
	return nearest_on_circle(u.position, r, ref)


## The point of the flat circle (centre `c`, radius `r`) nearest to `p` — `p` itself when it lies inside.
static func nearest_on_circle(c: Vector3, r: float, p: Vector3) -> Vector3:
	var d: Vector2 = Vector2(p.x - c.x, p.z - c.z)
	var l: float = d.length()
	if l <= r:
		return Vector3(p.x, c.y, p.z)
	return c + Vector3(d.x, 0.0, d.y) * (r / l)


## Radius around the golem that contains the whole hit zone of `kind` (broad phase).
func _hit_zone_reach(kind: StringName) -> float:
	var size: float = reach_factor()
	if kind == ATTACK_KICK:
		var ext: Vector2 = _kick_extent()
		return Vector2(maxf(ext.x, ext.y), KICK_HALF_WIDTH * size + kick_leg_offset()).length() + 0.5
	if kind == ATTACK_STOMP:
		return stomp_radius() + 0.5
	return maxf(SLAM_FORWARD * limb_factor() + ground_radius(kind), trample_radius()) + 0.5


## How far the kick's lane reaches ahead (x) and behind her (y): its own length,
## but never shorter than her body — the lane always runs through the whole body
## circle. (Only matters late in the growth beyond level 7, when the body
## outgrows the slowly growing lane.) Its length follows kick_limb_factor.
func _kick_extent() -> Vector2:
	var long: float = kick_limb_factor()   # the leg's length, not the lane's width
	var body: float = trample_radius()
	# From 30 m on: as far as the clip's toe reaches ahead and its leg swings back (2026-11-22).
	var front: float = kick_front_share() if body_scaled() else 1.0
	var back: float = kick_back_share() if body_scaled() else 1.0
	return Vector2(maxf(KICK_LENGTH * long * front, body), maxf(KICK_BACK * long * back, body))


## Is this point struck by the attack `kind`? (User spec 2026-11-15.)
##  * KICK: the lane of the kicking leg (kick_side, offset kick_leg_offset), nothing else —
##    it runs through her body circle, but it is NOT widened to the body there.
##  * SLAM: the circle around the hands, nothing else (since 2026-11-18 without the front
##    half of her body circle — the circle grows with the body from 30 m on).
##  * STOMP: the circle around her own centre (stomp_radius), all around.
func _in_hit_zone(kind: StringName, point: Vector3, forward: Vector3, right: Vector3) -> bool:
	var rel: Vector3 = point - position
	if kind == ATTACK_STOMP:
		return rel.x * rel.x + rel.z * rel.z <= stomp_radius() * stomp_radius()
	var along: float = rel.x * forward.x + rel.z * forward.z
	var side: float = rel.x * right.x + rel.z * right.z
	if kind == ATTACK_KICK:
		var ext: Vector2 = _kick_extent()
		return along >= -ext.y and along <= ext.x \
			and absf(side - kick_side * kick_leg_offset()) <= KICK_HALF_WIDTH * reach_factor() + Balance.GOLEM_KICK_LANE_SLACK
	return in_slam_area(along, side, slam_scale() * _ground_factor(kind), limb_factor())


## What ONE landing of the attack `kind` strikes, after the target cap
## (max_targets): {"units", "vehicles", "buildings"}. Units go before vehicles
## and buildings, within each the nearest to the blow first. The target she is
## attacking — unit or building — is always struck and counts toward the cap.
func _struck_targets(kind: StringName) -> Dictionary:
	var room: int = max_targets_of(kind)
	var units: Array[Unit] = _ordered_victims(kind)
	var buildings: Array = _buildings_in_area(kind)
	var prime_building = null
	if _building_target_valid() and buildings.has(attack_building):
		prime_building = attack_building
		buildings.erase(prime_building)
		room -= 1
	if units.size() > room:
		units.resize(maxi(room, 0))
	room -= units.size()
	var vehicles: Array = _vehicles_in_area(kind)
	if vehicles.size() > room:
		vehicles.resize(maxi(room, 0))
	room -= vehicles.size()
	if buildings.size() > room:
		buildings.resize(maxi(room, 0))
	if prime_building != null:
		buildings.push_front(prime_building)
	return {"units": units, "vehicles": vehicles, "buildings": buildings}


## Every unit in the area of the attack `kind`, in the order the cap picks them:
## the shaman, the current target, then the nearest to the point of impact — the distance
## divided by foe_weight (user spec 2026-12-06: whoever fights her counts at half the distance).
func _ordered_victims(kind: StringName) -> Array[Unit]:
	var origin: Vector3 = position
	if kind != ATTACK_KICK and kind != ATTACK_STOMP:
		origin += _heading_frame()[0] * (SLAM_FORWARD * limb_factor())
	var units: Array[Unit] = _victims(kind)
	var key: Dictionary = {}
	for u in units:
		var d: float = _flat_dist(u.position, origin) - u.target_radius()
		key[u] = d / foe_weight(u) if d >= 0.0 else d * foe_weight(u)   # (overlapping: weight pulls it ahead too)
	units.sort_custom(func(a: Unit, b: Unit) -> bool:
		return float(key[a]) < float(key[b]))
	if state == State.ATTACK and _target_valid(attack_target) and units.has(attack_target):
		units.erase(attack_target)
		var at: int = 0
		while at < units.size() and units[at] is Shaman:
			at += 1   # the shaman stays ahead of every other target
		units.insert(at, attack_target)
	return units


## Enemy buildings the attack `kind` would strike right now (`friends`: her own instead).
func _buildings_in_area(kind: StringName, friends: bool = false) -> Array:
	var out: Array = []
	if building_manager == null:
		return out
	var forward: Vector3 = _heading_frame()[0]
	# Only buildings whose footprint can touch the zone (perf 2026-12-07: the attack
	# choice ran this for every kind over the whole list — ~4 ms/frame for two golems
	# on a 150-hut map). Indices come ascending, so the order is the full scan's.
	var all: Array = building_manager.buildings
	var reach: float = _hit_zone_reach(kind) + KICK_HALF_WIDTH * reach_factor()
	for bi in building_manager.building_indices_touching(position, reach):
		var b = all[bi]
		if not is_instance_valid(b) or b.health <= 0:
			continue
		if (b.tribe_id == tribe_id) != friends or not b.is_attackable():
			continue
		if _building_in_area(b, kind, forward):
			out.append(b)
	return out


## Whether the giant's blows and feet wreck this vehicle (maximum level only):
## every GROUND vehicle that does not fly his own tribe's flag — manned or
## abandoned. Vehicles under his own flag are always spared, also while their
## crew fights on foot beside them or before a crew has arrived (ownership
## follows the crew, so an abandoned ENEMY vehicle keeps the enemy flag).
## Airships fly above feet and ground blows; the swat is theirs.
func crushes_vehicle(v) -> bool:
	if not tramples_structures() or not (v is CrewedVehicle) or v is Airship:
		return false
	if not is_instance_valid(v) or v.state == State.DEAD:
		return false
	return v.tribe_id != tribe_id


## Overdrive friendly fire: does she wreck this OWN ground vehicle (from GOLEM_OVERDRIVE_FRIENDLY_FIRE_HEIGHT)?
func crushes_own_vehicle(v) -> bool:
	if not (v is CrewedVehicle) or v is Airship or not is_instance_valid(v) or v.state == State.DEAD:
		return false
	return v.tribe_id == tribe_id and tramples_structures() and hits_friends()


## Ground vehicles the attack `kind` would wreck right now (see crushes_vehicle; `friends`: her own,
## crushes_own_vehicle). Without the steam tanks: they are targets like any unit and stand among the
## _victims already — listed here too, one blow cost them hit points AND a stage (bugfix 2026-12-29).
func _vehicles_in_area(kind: StringName, friends: bool = false) -> Array:
	var out: Array = []
	if not is_giant() or path_service == null:
		return out
	if not tramples_structures():
		return out   # crushes_vehicle refuses every one (checked once, not per unit of the crowd)
	var frame: Array[Vector3] = _heading_frame()
	for u in path_service.get_units_in_radius(position, _hit_zone_reach(kind)):
		if u == self or not Golem.plain_vehicle(u):
			continue
		var crushed: bool = crushes_own_vehicle(u) if friends else crushes_vehicle(u)
		if crushed and _in_hit_zone(kind, u.position, frame[0], frame[1]):
			out.append(u)
	return out


## One blow or one step on a vehicle: its own damage steps apply (catapult gone
## at once, fire ram three lives, steam tank one of its three stages — never hit points on top).
## A wrecked vehicle counts as ONE kill.
func _crush_vehicle(v) -> void:
	var cv: CrewedVehicle = v as CrewedVehicle
	var built: int = cv.build_wood() if cv.tribe_id != tribe_id else 0
	if cv is SteamTank:
		(cv as SteamTank).take_stage_hit(self)   # (it remembers who struck it)
	else:
		cv.take_crush_hit(position)
	if not is_instance_valid(v) or v.state == State.DEAD:
		_credit_kill()
		_on_vehicle_wrecked(built)


## An enemy vehicle she hit has just been wrecked by that hit (crush, swat, crab headbutt);
## `built` = its build_wood (0 for an own vehicle). Base: nothing — the genesis golem
## collects wood from it (user spec 2026-12-07).
func _on_vehicle_wrecked(_built: int) -> void:
	pass


## Slam when a crowd stands around her, kick otherwise (single targets and
## buildings): the kick hurts more but only clears a lane.
##
## Everything the slam would strike counts — units, enemy BUILDINGS and (for the
## giant) vehicles: three huts around her are a crowd too (user report
## 2026-11-15: she only ever kicked buildings, one at a time).
##
## Since 2026-11-16 by DAMAGE (user spec): the attack with the highest expected
## damage per second wins (attack_value) — what it would strike right now, without
## overkill, over the time it costs including a share of a stance switch. A tie
## goes to the attack of the current stance, otherwise to the kick; with nothing
## to strike at all she kicks.
##
## With the stomp (2026-11-16) the same comparison reads as PLANS — a lead-in
## plus GOLEM_STANCE_PLAN_ATTACKS attacks, valued by damage per second over the
## whole plan (attack_value): no lead-in (the attack of the stance she is in), a
## stance switch (costs time, brings nothing), or — standing only, the angel golem
## also from the crouch (may_plan_stomp) — the stomp
## (costs its cooldown, brings its own damage, and ends crouched). The returned
## kind is what she does FIRST; the stomp comes last in the order, so a tie goes
## to the plain attacks.
func _choose_attack() -> StringName:
	var order: Array[StringName] = [ATTACK_KICK, ATTACK_SLAM, ATTACK_DRUM]
	if stance == STANCE_CROUCH:
		order = [ATTACK_SLAM, ATTACK_DRUM, ATTACK_KICK]
	if may_plan_stomp():
		order.append(ATTACK_STOMP)
	var best: StringName = ATTACK_KICK
	var best_value: float = 0.0
	for kind in order:
		var value: float = attack_value(kind)
		if value > best_value + 0.0001:
			best = kind
			best_value = value
	return best


## The clip an attack plays. The kick alternates its leg; the strike at an
## airship follows the ship's height against her body (see GOLEM_AIR_*_SHARE).
## A model without the extra clips falls back on the plain one.
func _clip_for(kind: StringName, ship: Airship = null) -> StringName:
	var clip: StringName = kind
	if kind == ATTACK_SLAM:
		clip = CLIP_SLAM_LOW
	elif kind == ATTACK_DRUM:
		clip = CLIP_DRUM_LOW
	elif kind == ATTACK_KICK:
		clip = ATTACK_KICK if kick_side > 0.0 else CLIP_KICK_LEFT   # right leg: kick, left: kick_l
	elif kind == ATTACK_SWAT and ship != null and is_instance_valid(ship):
		var share: float = (ship.position.y - position.y) / maxf(height_m(), 0.01)
		if share < Balance.GOLEM_AIR_LOW_SHARE:
			clip = _next_kick_clip()
		elif share < Balance.GOLEM_AIR_HIGH_SHARE:
			clip = CLIP_SWIPE
	if _anim != null and not _anim.has_animation(clip):
		return kind
	return clip


func _next_kick_clip() -> StringName:
	_kick_left = not _kick_left
	return ATTACK_KICK if _kick_left else CLIP_KICK_LEFT


## Begins an attack: the animation starts now, the damage lands after the
## wind-up (_tick_pending_attack). `building` = the assault target, if any.
func _wind_up(kind: StringName, building = null, ship: Airship = null) -> void:
	# Called directly (tests, the swat) the stance simply follows the attack.
	if not is_switching_stance() and stance != stance_for(kind):
		stance = stance_for(kind)
		_stance_age = 0.0
	_kick_holds_heading = false
	if kind == ATTACK_KICK:
		if not _kick_leg_locked:
			_pick_kick_leg()   # the leg that strikes more (its lane is fixed until it lands)
		_kick_leg_locked = false
		_last_kick_side = kick_side
	_pending_attack = kind
	_pending_time = current_windup(kind)
	_pending_hit = 0
	_pending_building = building
	_pending_airship = ship
	# One shared cadence: whatever she strikes with, the next attack — on the
	# ground or at an airship — waits for this attack's cooldown.
	_attack_cooldown = cooldown_for(kind)
	_air_cooldown = cooldown_for(kind)
	attack_anim = kind
	anim_base_name = attack_anim
	anim_start_ms = Time.get_ticks_msec()
	_arm_anim = 0.0
	_no_combat_timer = 0.0
	var clip: StringName = _clip_for(kind, ship)
	var rate: float = attack_speed(kind)
	_attack_anim_left = clip_length(kind) / rate
	_play_clip(clip, rate, true)


func _tick_pending_attack(delta: float) -> void:
	if _pending_attack == &"":
		return
	if state == State.DEAD or doomed:
		_pending_attack = &""
		_pending_building = null
		_pending_airship = null
		return
	_pending_time -= delta
	if _pending_time > 0.0:
		return
	var kind: StringName = _pending_attack
	var building = _pending_building
	var ship: Airship = _pending_airship if is_instance_valid(_pending_airship) else null
	# The drum lands three times; she stays wound up until the last hit.
	if kind == ATTACK_DRUM and _pending_hit < DRUM_HITS.size() - 1:
		_land_attack(kind, _pending_hit)
		_pending_time += (DRUM_HITS[_pending_hit + 1]
			- DRUM_HITS[_pending_hit]) / attack_speed(kind)
		_pending_hit += 1
		return
	_pending_attack = &""
	_pending_building = null
	_pending_airship = null
	if kind == ATTACK_SWAT:
		_land_swat(ship)
		return
	var struck: Dictionary = _land_attack(kind, _pending_hit)
	if building != null and is_instance_valid(building) and building.health > 0 \
			and not struck.has(building) and state == State.ATTACK \
			and attack_building == building and kind != ATTACK_STOMP:
		_strike_building(building, building_damage_for(drum_hit_damage(DRUM_HITS.size() - 1)
			if kind == ATTACK_DRUM else attack_damage(kind)))   # (the stomp only strikes what stands around her)


## The swat LANDS: one hull hit on the airship it was aimed at — like a catapult
## hit, AIRSHIP_HULL_HITS of them bring the ship down. Misses when the ship has
## left the reach in the meantime (a little slack for its drift) or lost its crew.
## Returns whether it hit.
func _land_swat(ship: Airship) -> bool:
	_no_combat_timer = 0.0
	if ship == null or not is_instance_valid(ship) or ship.state == State.DEAD \
			or ship.tribe_id == tribe_id or not ship.auto_attackable():
		return false
	if _flat_dist(position, ship.position) > reach() * SWAT_SLACK:
		return false
	_play_strike_sfx(ATTACK_SWAT)
	var built: int = ship.build_wood()
	ship.register_hull_hit(position)
	if not is_instance_valid(ship) or ship.state == State.DEAD:
		_on_vehicle_wrecked(built)
	return true


## Sound of an attack landing (user spec 2026-12-05): every attack has its own key, and
## while its file is missing it falls back on its CATEGORY's key, last of all on the
## common golem_strike:
##   kick  — golem_kick; the strike at an airship (golem_swat) falls back on it
##   slam  — golem_slam; the drum (golem_drum) and the seated hand attacks
##           (golem_sit_hand_slam, golem_sit_clap)
##   stomp — golem_stomp; the seated stomps and the hop (golem_sit_stomp,
##           golem_sit_double_stomp, golem_sit_hop)
##   wipe  — golem_sit_wipe; the seated leg stretch (golem_sit_kick, also the stretch
##           when she grows on the seat)
## Seated attacks come in as their GolemSitCombat kind; left and right share a key.
const STRIKE_SFX: Dictionary = {
	&"kick": [&"golem_kick"],
	&"swat": [&"golem_swat", &"golem_kick"],
	&"slam": [&"golem_slam"],
	&"drum": [&"golem_drum", &"golem_slam"],
	&"sit_hand_slam": [&"golem_sit_hand_slam", &"golem_slam"],
	&"sit_clap": [&"golem_sit_clap", &"golem_slam"],
	&"stomp": [&"golem_stomp"],
	&"sit_stomp": [&"golem_sit_stomp", &"golem_stomp"],
	&"sit_double_stomp": [&"golem_sit_double_stomp", &"golem_stomp"],
	&"sit_hop": [&"golem_sit_hop", &"golem_stomp"],
	&"sit_wipe": [&"golem_sit_wipe"],
	&"sit_kick": [&"golem_sit_kick", &"golem_sit_wipe"],
	&"sit_grow": [&"golem_sit_kick", &"golem_sit_wipe"],
}
const STRIKE_SFX_COMMON: StringName = &"golem_strike"

## The keys to try for an attack landing, own key first, golem_strike last.
static func strike_sfx_chain(kind: StringName) -> Array[StringName]:
	var chain: Array[StringName] = []
	chain.assign(STRIKE_SFX.get(GolemSitCombat.TABLE_KEY.get(kind, kind), []))
	chain.append(STRIKE_SFX_COMMON)
	return chain


## The attack's own key (the first of its chain).
static func strike_sfx_key(kind: StringName) -> StringName:
	return strike_sfx_chain(kind)[0]


## The first key of `chain` that `has_sound` (key -> bool) knows; empty when none.
static func pick_sfx(chain: Array[StringName], has_sound: Callable) -> StringName:
	for key in chain:
		if has_sound.call(key):
			return key
	return &""


## The growth sounds (user spec 2026-12-06): golem_grow_deep at once, lower the bigger she is
## (grow_pitch), golem_grow at normal pitch Balance.GOLEM_GROW_SFX_DELAY seconds later — the two
## may overlap. Each has its own files (variants _0, _1, ...), no fallback.
const GROW_DEEP_SFX: Array[StringName] = [&"golem_grow_deep"]
const GROW_SFX: Array[StringName] = [&"golem_grow"]


## Pitch of golem_grow_deep at the height `h` (m): 1 up to the summoning size, then falling with
## the logarithm of the height to GOLEM_GROW_PITCH_AT_LOW at GOLEM_GROW_PITCH_LOW_HEIGHT.
static func grow_pitch(h: float) -> float:
	var t: float = clampf(log(maxf(h, Balance.GOLEM_HEIGHT) / Balance.GOLEM_HEIGHT)
		/ log(Balance.GOLEM_GROW_PITCH_LOW_HEIGHT / Balance.GOLEM_HEIGHT), 0.0, 1.0)
	return lerpf(1.0, Balance.GOLEM_GROW_PITCH_AT_LOW, t)


func _start_grow_sfx() -> void:
	_play_golem_sfx(GROW_DEEP_SFX, 0, 1.0, grow_pitch(height_m()))
	_grow_sfx_left = Balance.GOLEM_GROW_SFX_DELAY


## Counts down to the delayed golem_grow (in game time: a paused game holds it back too).
func _tick_grow_sfx(delta: float) -> void:
	if _grow_sfx_left <= 0.0:
		return
	_grow_sfx_left -= delta
	if _grow_sfx_left <= 0.0:
		_play_golem_sfx(GROW_SFX, 0)


func _play_strike_sfx(kind: StringName) -> void:
	_play_golem_sfx(strike_sfx_chain(kind), 200)


## Plays the first key of `chain` that has a file, at her position (`volume` linear 0..1,
## `pitch` the pitch_scale of this play).
func _play_golem_sfx(chain: Array[StringName], min_interval_ms: int, volume: float = 1.0,
		pitch: float = 1.0) -> void:
	if not _audio_checked:
		_audio_checked = true
		if is_inside_tree():
			_audio_node = get_node_or_null("/root/AudioManager")
	if _audio_node == null:
		return
	var key: StringName = pick_sfx(chain, Callable(_audio_node, &"has_sfx"))
	if key != &"":
		_audio_node.play_sfx(key, position, min_interval_ms, AudioSlots.PRIO_AUTO, volume, pitch)


## Step sounds (user spec 2026-12-05, see GolemSteps): a foot touching down in walk —
## golem_step —, a foot or hand in crab_walk — golem_crab_step / golem_crab_hand, which
## fall back on golem_crab_step and golem_step.
const STEP_SFX: Array[StringName] = [&"golem_step"]
const CRAB_STEP_SFX: Array[StringName] = [&"golem_crab_step", &"golem_step"]
const CRAB_HAND_SFX: Array[StringName] = [&"golem_crab_hand", &"golem_crab_step", &"golem_step"]
## Per-name throttle of the steps (several golems walking share one name).
const STEP_SFX_INTERVAL_MS: int = 60


## Plays a step for every touchdown the walk or crab_walk clip went over since the last
## frame — silent below Balance.GOLEM_STEP_SILENT_HEIGHT, louder up to
## GOLEM_STEP_FULL_HEIGHT (GolemSteps.volume).
func _tick_steps() -> void:
	var clip: StringName = _anim.current_animation if _anim != null and _anim.is_playing() else &""
	if _sit_anim != null and _sit_anim.is_active():
		clip = &""   # seated the layer tree drives the figure: no walking there
	if clip != CLIP_WALK and clip != CLIP_CRAB_WALK:
		_step_clip = &""
		return
	var length: float = _anim.current_animation_length
	if length <= 0.0:
		return
	var phase: float = fposmod(_anim.current_animation_position / length, 1.0)
	if clip != _step_clip:
		_step_clip = clip   # just started: the next frame counts from here
		_step_phase = phase
		return
	var from: float = _step_phase
	_step_phase = phase
	var volume: float = GolemSteps.volume(height_m())
	if volume <= 0.0:
		return
	var crab: bool = clip == CLIP_CRAB_WALK
	var forward: bool = _anim.speed_scale >= 0.0
	for c in GolemSteps.contacts(model_file(), _anim, _skeleton(), clip, crab):
		if GolemSteps.crossed(from, phase, float(c.phase), forward):
			var chain: Array[StringName] = STEP_SFX
			if crab:
				chain = CRAB_HAND_SFX if c.hand else CRAB_STEP_SFX
			_play_golem_sfx(chain, STEP_SFX_INTERVAL_MS, volume)


## The model's skeleton (null for the placeholder figure).
func _skeleton() -> Skeleton3D:
	if _step_skeleton == null and _model != null:
		var found: Array[Node] = _model.find_children("*", "Skeleton3D", true, false)
		if not found.is_empty():
			_step_skeleton = found[0] as Skeleton3D
	return _step_skeleton


## The hand slam landing (see class doc). Returns the buildings it hit (keys).
func _smash() -> Dictionary:
	return _land_attack(ATTACK_SLAM)


## The kick landing (see class doc). Returns the buildings it hit (keys).
func _kick() -> Dictionary:
	return _land_attack(ATTACK_KICK)


## An attack LANDS: every enemy in its area takes the damage, survivors are
## thrown (slam: by chance, away from the golem; kick: all of them, along the
## kick), every enemy building in the area loses a stage. Kills extend the
## lifetime AND heal the golem. Returns the buildings it hit (keys) so the
## building assault can top up its target.
##
## The DRUM lands three times (`hit` 0..2): each hit deals its share of the
## damage to the units in the slam's area; only the LAST one throws them and
## strikes vehicles and buildings.
##
## The STOMP lands around her own centre, throws nobody — and leaves her
## crouched (_tick_stance decides what follows once its clip has settled).
func _land_attack(kind: StringName, hit: int = 0) -> Dictionary:
	_no_combat_timer = 0.0
	_play_strike_sfx(kind)
	var frame: Array[Vector3] = _heading_frame()
	var forward: Vector3 = frame[0]
	var kick: bool = kind == ATTACK_KICK
	var drum: bool = kind == ATTACK_DRUM
	var stomp: bool = kind == ATTACK_STOMP
	if stomp:
		stance = STANCE_CROUCH
		_stance_target = STANCE_CROUCH
		_stance_age = 0.0
		_stomp_landed = true
	var last_hit: bool = not drum or hit >= DRUM_HITS.size() - 1
	var damage: int = drum_hit_damage(hit) if drum else attack_damage(kind)
	# Everything struck is collected first: a kill can raise the level, and the
	# area and the target cap of THIS attack must not grow while it lands.
	var struck: Dictionary = _struck_targets(kind)
	var dealt: int = 0
	var killed: int = 0
	for u in struck.units:
		var hp: int = kill_hp_of(u)
		var before: int = u.health
		if crushes_vehicle(u):
			# A steam tank: one stage instead of the damage, the drum's with its last hit.
			if last_hit:
				_crush_vehicle(u)   # (credits the kill)
				dealt += before - (maxi(u.health, 0) if is_instance_valid(u) else 0)
				if not is_instance_valid(u) or u.state == State.DEAD:
					killed += 1
			continue
		u.take_damage(damage, self)
		dealt += before - (maxi(u.health, 0) if is_instance_valid(u) else 0)
		if not is_instance_valid(u) or u.state == State.DEAD or u.doomed:
			killed += 1
			_credit_kill(hp)
			continue
		if kick:
			# Thrown or not: the size decides (kick_throw_chance). No dice at 0 or
			# 100 percent — the seeded random stream stays as it was there.
			var throw_chance: float = kick_throw_chance()
			if throw_chance <= 0.0 or (throw_chance < 1.0 and randf() >= throw_chance):
				continue
			# In front she kicks them away forward; whoever the backswing catches
			# behind her flies off backward.
			var rel: Vector3 = u.position - position
			var ahead: bool = rel.x * forward.x + rel.z * forward.z >= 0.0
			u.apply_lift(forward if ahead else -forward,
				Balance.GOLEM_KICK_PUSH, Balance.GOLEM_KICK_UP)
			continue
		if not last_hit or stomp:
			continue   # the drum's first two hits and the stomp only hurt
		# Whirled up, rolled or only hurt: one roll of the dice against the chances of
		# her size (the drum never throws) — and none at all where both are 0.
		var lift_chance: float = 0.0 if drum else slam_lift_chance()
		var roll_chance: float = drum_roll_chance() if drum else slam_roll_chance()
		if lift_chance + roll_chance <= 0.0:
			continue
		var away: Vector3 = Vector3(u.position.x - position.x, 0.0,
			u.position.z - position.z)
		var dice: float = 0.0 if lift_chance + roll_chance >= 1.0 and lift_chance <= 0.0 else randf()
		match Fireball.impact_outcome(dice, lift_chance, roll_chance):
			Fireball.OUTCOME_LIFT:
				u.apply_lift(away, Balance.GOLEM_LIFT_PUSH, Balance.GOLEM_LIFT_UP)
			Fireball.OUTCOME_ROLL:
				if away.length_squared() < 0.000001:
					away = forward
				u.start_roll(away.normalized(), Balance.GOLEM_ROLL_DURATION,
					Balance.GOLEM_ROLL_SPEED)
	_strike_animals(kind, damage, last_hit, forward, frame[1])
	# Buildings lose hit points with every hit — the drum's three as well (2026-11-18).
	var struck_buildings: Dictionary = {}
	var to_building: int = building_damage_for(damage)
	for b in struck.buildings:
		if not is_instance_valid(b) or b.health <= 0:
			continue
		struck_buildings[b] = true
		_strike_building(b, to_building)
	if hits_friends():
		_strike_friends(kind, damage, last_hit)
	tally(kind, 1 if last_hit else 0, (struck.units as Array).size(), killed, dealt)
	if not last_hit:
		return struck_buildings
	# The giant's blows wreck vehicles too.
	for v in struck.vehicles:
		_crush_vehicle(v)
	return struck_buildings


## The animals in the area of the attack `kind` (plans/10p stage 2): outside the target cap,
## `damage` each; survivors are thrown or rolled like the units, without dice — the kick
## throws whenever she throws at all, the slam lifts where it may lift, else rolls; the
## drum's last hit rolls; the stomp and the drum's first hits only hurt.
func _strike_animals(kind: StringName, damage: int, last_hit: bool, forward: Vector3,
		right: Vector3) -> void:
	for a in AnimalHarm.near(position, _hit_zone_reach(kind)):
		if a.state == Animal.State.FLY or not _in_hit_zone(kind, a.position, forward, right):
			continue
		if AnimalHarm.hurt(a, damage, self, position):
			continue
		var away: Vector3 = Vector3(a.position.x - position.x, 0.0, a.position.z - position.z)
		if kind == ATTACK_KICK:
			if kick_throw_chance() > 0.0:
				var ahead: bool = away.x * forward.x + away.z * forward.z >= 0.0
				AnimalHarm.lift(a, forward if ahead else -forward, Balance.GOLEM_KICK_PUSH, Balance.GOLEM_KICK_UP)
			continue
		if not last_hit or kind == ATTACK_STOMP:
			continue
		if kind != ATTACK_DRUM and slam_lift_chance() > 0.0:
			AnimalHarm.lift(a, away, Balance.GOLEM_LIFT_PUSH, Balance.GOLEM_LIFT_UP)
		elif (drum_roll_chance() if kind == ATTACK_DRUM else slam_roll_chance()) > 0.0:
			AnimalHarm.roll(a, away.normalized() if away.length_squared() > 0.000001 else forward,
				Balance.GOLEM_ROLL_DURATION, Balance.GOLEM_ROLL_SPEED)


## Overdrive friendly fire (from GOLEM_OVERDRIVE_FRIENDLY_FIRE_HEIGHT): her own units, buildings and
## (with `vehicles_too`, the attack's last hit) ground vehicles in the area of `kind` take the blow as
## well — outside the target cap, without knock-back, and never as a kill. No attacker is passed on,
## so nobody turns against her.
func _strike_friends(kind: StringName, damage: int, vehicles_too: bool) -> void:
	for u in _victims(kind, true):
		if is_instance_valid(u) and u.state != State.DEAD:
			if u is CrewedVehicle:   # (a steam tank: a stage instead of the damage)
				if vehicles_too:
					(u as CrewedVehicle).take_crush_hit(position)
				continue
			u.take_damage(damage)
	var to_building: int = building_damage_for(damage)
	for b in _buildings_in_area(kind, true):
		if is_instance_valid(b) and b.health > 0:
			b.take_damage(to_building)
	if vehicles_too:
		for v in _vehicles_in_area(kind, true):
			if is_instance_valid(v) and v.state != State.DEAD:
				(v as CrewedVehicle).take_crush_hit(position)


## `amount` hit points off a building (since 2026-11-18 its stages fall by hit points, as under
## every other attacker). A building the golem brings down counts as ONE kill, like a unit (user
## spec 2026-11-15).
func _strike_building(b, amount: int) -> void:
	b.take_damage(amount)
	if not is_instance_valid(b) or b.health <= 0:
		_credit_kill()


## One whole destruction stage of `b` in hit points (a construction site: all it has — sites are
## fragile, as under the spells).
static func _stage_hp(b) -> int:
	if b.under_construction:
		return maxi(b.health, 1)
	return int(ceil(Building.STAGE_DAMAGE * float(b.max_health)))


## Does the attack's area touch the building's footprint? Slam: the footprint
## comes within the radius of the impact point. Kick: centreline samples along
## the lane, each with the lane's half-width (like the fire ram's blast).
func _building_in_area(b, kind: StringName, forward: Vector3) -> bool:
	var size: float = reach_factor()
	if kind == ATTACK_STOMP:
		return Balance.GOLEM_STOMP_BUILDING_STAGES > 0 \
			and b.footprint_distance_to(Vector2(position.x, position.z)) <= stomp_radius()
	if kind != ATTACK_KICK:
		var hit: Vector3 = position + forward * (SLAM_FORWARD * limb_factor())
		return b.footprint_distance_to(Vector2(hit.x, hit.z)) <= ground_radius(kind)
	var ext: Vector2 = _kick_extent()
	var along: float = -ext.y + 0.5
	var leg: Vector3 = Vector3(-forward.z, 0.0, forward.x) * (kick_side * kick_leg_offset())   # the kicking leg's lane
	# Conservative projection of the footprint onto the kicking lane. Keep
	# the original one-metre samples for contact, even at grazing angles.
	var axis: Vector2 = Vector2(forward.x, forward.z)
	var end: float = ext.x
	if is_equal_approx(axis.length_squared(), 1.0):
		var side: Vector2 = axis.orthogonal()
		var half: Vector2 = Vector2(b.footprint) * (0.5 * TerrainData.CELL_SIZE)
		var offset: Vector2 = Vector2(b.cell) * TerrainData.CELL_SIZE + half \
			- Vector2(position.x + leg.x, position.z + leg.z)
		var pad: float = KICK_HALF_WIDTH * size + 0.01
		if absf(offset.dot(side)) > half.dot(side.abs()) + pad:
			return false
		var span: float = half.dot(axis.abs()) + pad
		var mid: float = offset.dot(axis)
		along += maxf(0.0, floorf(mid - span - along))
		end = minf(end, mid + span)
	while along < end:
		var sample: Vector3 = position + forward * along + leg
		if b.footprint_distance_to(Vector2(sample.x, sample.z)) <= KICK_HALF_WIDTH * size:
			return true
		along += 1.0
	return false


# --- Visuals (own 3D model, in-game only) -------------------------------------------

func _ready() -> void:
	_create_model()
	_refresh_flag_color()


## BUILD of the figure (2026-11-16): the base golem's is fixed; the demon golem
## (DemonGolem) brings its own model, is stockier and starts smaller.
## File of the model under assets/.
func model_file() -> String:
	return "models/units/golem.glb"


## Scale of the 4-m model at size factor 1. The golem: evenly (no squash, since 2026-12-06).
func model_scale() -> Vector3:
	return Vector3(MODEL_SCALE_Y, MODEL_SCALE_Y, MODEL_SCALE_Y)


## Body width the BALANCE counts with (areas and reach from GOLEM_BODY_SCALE_HEIGHT on, standing):
## since 2026-12-07 the model's own (user spec: "body_scale bei allen auf 1 setzen"), for all three
## golems — until then the squashed build's (MODEL_SCALE, 11 % wider), the demon golem's 25 % more.
## Her values did not change: GOLEM_BODY_ANCHOR_WIDTH and sit_ref_body_width shrank by the same 0,9.
## The sit areas and the target circle are scaled with body_footprint_scale() on top (2026-12-06).
func body_width_scale() -> float:
	return model_scale().x


## Her body's footprint over the squashed build's (user spec 2026-12-06, Balance.GOLEM_FINE_BODY_SCALE,
## measured from above on both models): scales her target circle (target_radius) and the size of her
## sit areas (sit_body_ratio). The demon golem and the Genesis golem: 1.
func body_footprint_scale() -> float:
	return Balance.GOLEM_FINE_BODY_SCALE


## Her own factor on the area of the sit attack row `key` (user spec 2026-12-06, Balance.GOLEM_FINE_SIT_AREA):
## hand stomp behind and wipe smaller, side hand slam larger. The demon golem and the Genesis golem
## inherit them (2026-12-07).
func sit_area_factor(key: StringName) -> float:
	return float(Balance.GOLEM_FINE_SIT_AREA.get(key, 1.0))


## --- Measures of HER model (4-m model), on which zones hang (2026-12-06) ---------------------------
## The golem has the refined model (Balance.GOLEM_FINE_*), the Genesis golem and the demon golem too since
## 2026-12-07 (they inherit these; both override the kick lengths with their own, DEMON_/GENESIS_GOLEM_*).
## Places scale like the model.

## The seated leg's lane: from this far behind feet_point (the hip joint) ...
func sit_kick_from() -> float:
	return Balance.GOLEM_FINE_SIT_KICK_FROM


## ... to this far ahead (just beyond the tip of the stretched shoe).
func sit_kick_to() -> float:
	return Balance.GOLEM_FINE_SIT_KICK_TO


## How far behind feet_point her hands rest while she sits.
func sit_hand_back() -> float:
	return Balance.GOLEM_FINE_SIT_HAND_BACK


## How far behind feet_point the ground under her seated figure is levelled.
func sit_level_back() -> float:
	return Balance.GOLEM_FINE_SIT_LEVEL_BACK


## How far behind the middle of the seat the headbutt's area lies (crab stance).
func crab_air_back() -> float:
	return Balance.GOLEM_FINE_CRAB_AIR_BACK


## From GOLEM_BODY_SCALE_HEIGHT on the kick's lane reaches as far as the model's toe ahead and its leg
## behind: shares of the lane's own length (KICK_LENGTH x kick_limb_factor, which counts with
## body_width_scale), so that the lane ends at the toe of the model as it is shown (model_scale).
func kick_front_share() -> float:
	return kick_anim_toe() * model_scale().z / body_width_scale() \
		* Balance.GOLEM_BODY_ANCHOR_WIDTH / (Balance.GOLEM_KICK_LENGTH * Balance.GOLEM_BODY_KICK_LIMB_AT_ANCHOR)


func kick_back_share() -> float:
	return kick_anim_back() * model_scale().z / body_width_scale() \
		* Balance.GOLEM_BODY_ANCHOR_WIDTH / (Balance.GOLEM_KICK_LENGTH * Balance.GOLEM_KICK_BACK_SHARE
		* Balance.GOLEM_BODY_KICK_LIMB_AT_ANCHOR)


## The standing kick in HER 4-m model: toe ahead at the hit, leg behind at the wind-up.
func kick_anim_toe() -> float:
	return Balance.GOLEM_FINE_KICK_ANIM_TOE


func kick_anim_back() -> float:
	return Balance.GOLEM_FINE_KICK_ANIM_BACK


## Half the body box at size factor 1 (selection, shadow, trample radius).
func body_half_width() -> float:
	return BODY_HALF_WIDTH


func body_half_depth() -> float:
	return BODY_HALF_DEPTH


## Ground covered by one loop of the walk clip at size factor 1 (metres).
func walk_clip_speed() -> float:
	return WALK_CLIP_SPEED


## How deep under the ground the figure starts when it is summoned.
func rise_depth() -> float:
	return RISE_DEPTH


## User-provided model (assets/models/units/golem.glb) when present: built
## MODEL_HEIGHT (4 m) tall — scaled here to Balance.GOLEM_HEIGHT —, front +Z,
## origin at the feet. Optional parts: an AnimationPlayer with the
## clips idle / walk / slam / kick / death, a MeshInstance3D "Flag" that takes
## the tribe colour, a Node3D "Arm" that swings on an attack (models without
## clips). Otherwise a blocky stone figure of the same size.
func _create_model() -> void:
	var root: Node3D = Node3D.new()
	root.name = "Model"
	root.scale = model_scale() * _shown_size   # (1 for the base golem; the demon golem starts small)
	add_child(root)
	_model = root
	var custom: Node3D = AssetLibrary.instantiate_model(model_file())
	if custom != null:
		root.add_child(custom)
		_arm = custom.find_child("Arm", true, false) as Node3D
		_flag_mesh = custom.find_child("Flag", true, false) as MeshInstance3D
		_anim = custom.find_child("AnimationPlayer", true, false) as AnimationPlayer
		_prepare_clips()
		if _anim != null:
			_sit_anim = GolemSitAnim.new(_anim)
		use_vertex_colors(custom)
		_finish_model(root)
		return
	# Legs.
	for sx in [-0.45, 0.45]:
		_add_box(root, Vector3(0.6, 1.9, 0.7), Vector3(sx, 0.95, 0.0), C_STONE_DARK)
	# Torso (1.5 wide, 1.0 deep).
	_add_box(root, Vector3(1.5, 1.3, 1.0), Vector3(0.0, 2.5, 0.0), C_STONE)
	# Shoulders and head.
	_add_box(root, Vector3(1.8, 0.4, 0.9), Vector3(0.0, 3.25, 0.0), C_STONE_LIGHT)
	_add_box(root, Vector3(0.7, 0.7, 0.7), Vector3(0.0, 3.65, 0.1), C_STONE)
	# Arms under one pivot at shoulder height: they hang beside the torso and
	# swing forward/down on an attack (_tick_visual).
	_arm = Node3D.new()
	_arm.name = "Arm"
	_arm.position = Vector3(0.0, 3.1, 0.1)
	root.add_child(_arm)
	for sx in [-0.75, 0.75]:
		_add_box(_arm, Vector3(0.4, 1.7, 0.45), Vector3(sx, -0.85, 0.0), C_STONE_DARK)
		_add_box(_arm, Vector3(0.5, 0.5, 0.55), Vector3(sx, -1.9, 0.05), C_STONE)
	# Chest rune in the tribe colour (the "flag").
	_flag_mesh = _add_box(root, Vector3(0.6, 0.6, 0.1), Vector3(0.0, 2.6, 0.53), Color.WHITE)
	_flag_mesh.name = "Flag"
	_finish_model(root)


## Idle and walk loop; everything else plays once. Starts in idle.
func _prepare_clips() -> void:
	if _anim == null:
		return
	for clip in [CLIP_IDLE, CLIP_WALK, CLIP_CROUCH_IDLE, CLIP_SIT_IDLE, GolemSitAnim.CLIP_TURN_L, GolemSitAnim.CLIP_TURN_R,
			CLIP_CRAB_IDLE, CLIP_CRAB_WALK, CLIP_CRAB_TURN_L, CLIP_CRAB_TURN_R]:
		if _anim.has_animation(clip):
			_anim.get_animation(clip).loop_mode = Animation.LOOP_LINEAR
	_play_clip(CLIP_IDLE)


## The clip under the sit layers: sit_idle, while turning sit_turn_l / sit_turn_r.
func _sit_base_clip() -> StringName:
	if not is_sit_turning():
		return CLIP_SIT_IDLE
	var h: Vector3 = heading()
	var diff: float = wrapf(atan2(facing.x, facing.z) - atan2(h.x, h.z), -PI, PI)
	return GolemSitAnim.CLIP_TURN_L if diff > 0.0 else GolemSitAnim.CLIP_TURN_R


## The clip she dies with: seated or in the crab stand sit_death (user spec 2026-11-18), else death.
func death_clip() -> StringName:
	if stance == STANCE_SIT and _anim != null and _anim.has_animation(CLIP_SIT_DEATH):
		return CLIP_SIT_DEATH
	return CLIP_DEATH


## The crab walk's clips: crab_up / crab_down stretched to their time, in the stand crab_walk by the
## real speed (CRAB_CLIP_STRIDE per loop, or the hands and feet slide), crab_turn_l / _r by the real
## turn rate (`turn_rate`, rad/s, + = left) or crab_idle; the strike at an airship (crab_headbutt)
## plays out first. Turning and crawling at once: the clip of what moves hands and feet faster.
func _crab_visual(ground_speed: float, turn_rate: float = 0.0) -> void:
	match _crab:
		CRAB_UP:
			_play_clip(CLIP_CRAB_UP, CRAB_CLIP_LENGTH / crab_switch_time())
		CRAB_DOWN:
			_play_clip(CLIP_CRAB_DOWN, CRAB_CLIP_LENGTH / crab_switch_time())
		_:
			if _clip == CLIP_CRAB_HEADBUTT and _anim.is_playing():
				return
			if absf(turn_rate) > CRAB_TURN_MIN_RATE and absf(turn_rate) * crab_limb_reach() > ground_speed:
				# At most GOLEM_TURN_CLIP_MAX_LOOPS loops a second (user spec 2026-11-19).
				var turn_clip: StringName = CLIP_CRAB_TURN_L if turn_rate > 0.0 else CLIP_CRAB_TURN_R
				var loop: float = _anim.get_animation(turn_clip).length if _anim.has_animation(turn_clip) else 1.0
				_play_clip(turn_clip, minf(absf(turn_rate) / CRAB_TURN_CLIP_ANGLE, Balance.GOLEM_TURN_CLIP_MAX_LOOPS * loop))
			elif ground_speed > WALK_THRESHOLD:
				# Backward the walk clip runs backward (head first, user spec 2026-11-18).
				var sp: float = ground_speed / (crab_clip_speed() * _shown_size)
				_play_clip(CLIP_CRAB_WALK, -sp if _crab_backward else sp)
			else:
				_play_clip(CLIP_CRAB_IDLE)


## Plays `clip` if the model has it. `restart` re-triggers a clip that is
## already running (two kicks in a row).
func _play_clip(clip: StringName, speed: float = 1.0, restart: bool = false) -> void:
	if _anim == null or not _anim.has_animation(clip):
		return
	if _clip == clip and not restart:
		_anim.speed_scale = speed
		return
	_clip = clip
	if restart:
		_anim.stop()
	_anim.play(clip, CLIP_BLEND)
	_anim.speed_scale = speed


func _add_box(parent: Node3D, size: Vector3, at: Vector3, color: Color) -> MeshInstance3D:
	var m: MeshInstance3D = MeshInstance3D.new()
	var box: BoxMesh = BoxMesh.new()
	box.size = size
	m.mesh = box
	m.material_override = _mat(color)
	m.position = at
	parent.add_child(m)
	return m


## Same rig as CrewedVehicle._finish_model: no real-time shadows on units, a
## blob shadow quad instead.
func _finish_model(root: Node3D) -> void:
	for m in root.find_children("*", "MeshInstance3D", true, false):
		(m as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var blob: MeshInstance3D = MeshInstance3D.new()
	blob.name = "BlobShadow"
	# Child of the scaled model root, so its size is given in model units.
	blob.mesh = UnitRenderer.make_blob_mesh(
		Vector2(body_half_width() * 2.6, body_half_depth() * 2.8) / model_scale().x)
	blob.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	blob.position.y = 0.04 / model_scale().x
	root.add_child(blob)


## Imported materials whose vertex colours were switched on (use_vertex_colors), keyed by the imported material's
## instance id: one copy per material, shared by every golem.
static var _vertex_color_mats: Dictionary = {}


## Turns the vertex colours on for every surface of `root` that has them (bugfix 2026-12-06): glTF multiplies
## COLOR_0 into the base colour, but Godot's import left the flag off on the golem's "Schulter" surface (the
## skin over shoulders and chest, coloured per vertex, no texture) — it was drawn white, unlike in the viewer.
## The material is replaced by a copy with vertex_color_use_as_albedo (shared through _vertex_color_mats).
static func use_vertex_colors(root: Node) -> void:
	for m in root.find_children("*", "MeshInstance3D", true, false):
		var mi: MeshInstance3D = m as MeshInstance3D
		if mi.mesh == null:
			continue
		for s in range(mi.mesh.get_surface_count()):
			if (mi.mesh.surface_get_format(s) & Mesh.ARRAY_FORMAT_COLOR) == 0:
				continue
			var mat: BaseMaterial3D = mi.get_active_material(s) as BaseMaterial3D
			if mat == null or mat.vertex_color_use_as_albedo:
				continue
			var key: int = mat.get_instance_id()
			if not _vertex_color_mats.has(key):
				var copy: BaseMaterial3D = mat.duplicate() as BaseMaterial3D
				copy.vertex_color_use_as_albedo = true
				_vertex_color_mats[key] = copy
			mi.set_surface_override_material(s, _vertex_color_mats[key])


func _mat(color: Color) -> StandardMaterial3D:
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = 1.0
	return mat


func _refresh_flag_color() -> void:
	if _flag_mesh == null:
		return
	var mat: StandardMaterial3D = _mat(TRIBE_COLORS[tribe_id % TRIBE_COLORS.size()])
	mat.emission_enabled = true
	mat.emission = TRIBE_COLORS[tribe_id % TRIBE_COLORS.size()]
	mat.emission_energy_multiplier = 0.6
	_flag_mesh.material_override = mat


## Rotates the model with the facing, drives its clips (or swings the
## placeholder arms), lets it rise on the summoning and sinks the crumbled wreck
## into the ground (the base corpse timer removes it).
func _tick_visual(delta: float) -> void:
	if not is_inside_tree():
		return
	if state == State.DEAD:
		if _dead_time == 0.0:
			# Seated or in the crab stand she dies sitting (sit_death); the model keeps its
			# seated offset. The layer tree hands the figure back to the player first.
			if _sit_anim != null and _sit_anim.is_active():
				_sit_anim.set_active(false)
			_play_clip(death_clip(), 1.0, true)
		_dead_time += delta
		# With a collapse clip the body falls first and sinks afterwards.
		if _dead_time >= SINK_DELAY or (_clip != CLIP_DEATH and _clip != CLIP_SIT_DEATH):
			position.y -= SINK_SPEED * delta
		return
	var body_dir: Vector3 = heading()
	rotation.y = atan2(body_dir.x, body_dir.z)
	var turn_speed: float = _measure_turn(rotation.y, delta)
	if _model != null:
		# Seated, her logic position lies on the seat: the figure (origin at the
		# feet) is drawn that far forward again (_on_seated).
		_model.position.z = seat_back_m() * _shown_size / size_factor() \
			if _seat_center != Vector3.INF else 0.0
	# A level-up lets the figure grow over about a second.
	if _model != null and not is_equal_approx(_shown_size, size_factor()):
		_shown_size = move_toward(_shown_size, size_factor(), delta * GROW_SPEED)
		_model.scale = model_scale() * _shown_size
	if _rise < 1.0 and _model != null:
		_rise = minf(_rise + delta / RISE_TIME, 1.0)
		var left: float = 1.0 - _rise
		_model.position.y = -rise_depth() * left * left
	var ground_speed: float = 0.0
	if _last_pos != Vector3.INF and delta > 0.0:
		ground_speed = Vector2(position.x - _last_pos.x, position.z - _last_pos.z).length() / delta
	_last_pos = position
	if _anim != null:
		# An attack clip plays out; afterwards walk or idle by the real speed.
		var attacking: bool = ATTACK_CLIPS.has(_clip) and _anim.is_playing()
		var layered: bool = _sit_anim != null and _sit_anim.usable() \
			and stance == STANCE_SIT and not is_switching_stance() and not is_crabbing()
		if _sit_anim != null and _sit_anim.is_active() != layered:
			_sit_anim.set_active(layered)
			if not layered:
				_clip = &""   # the player takes over again: replay its clip
				_sit_anim.update_rest(false, false, GolemSitAnim.REST_FADE_OUT)   # sits down again without it
		if layered:
			_sit_anim.set_base(_sit_base_clip())
			# The turn clip steps at the real turn rate (user spec 2026-11-19), capped against one-frame jumps.
			_sit_anim.set_turn_speed(minf(absf(turn_speed), turn_rate() * 1.5) if is_sit_turning() else 0.0)
			# Combat rest (user report 2026-11-19): limbs whose attacks are possible hold the rest pose —
			# over sit_idle only; while she turns, the turn clip moves arms, legs and head (it blends out
			# as fast as the base blends over to the turn clip).
			var turning: bool = is_sit_turning()
			_sit_anim.update_rest(sit_rest_wanted(GolemSitCombat.CH_LEGS), sit_rest_wanted(GolemSitCombat.CH_ARMS),
				delta, GolemSitAnim.BASE_XFADE if turning else GolemSitAnim.REST_FADE_OUT)
		elif not attacking and not is_switching_stance() and not is_stretching():
			if is_crabbing():
				_crab_visual(ground_speed, turn_speed)
			elif stance == STANCE_SIT:
				_play_clip(CLIP_SIT_IDLE)
			elif stance == STANCE_CROUCH:
				_play_clip(CLIP_CROUCH_IDLE)
			elif ground_speed > WALK_THRESHOLD:
				# A bigger body covers more ground per stride.
				_play_clip(CLIP_WALK, ground_speed / (walk_clip_speed() * _shown_size))
			else:
				_play_clip(CLIP_IDLE)
	if _anim != null:
		_tick_steps()
	if _arm != null and _arm_anim < 1.0:
		_arm_anim = minf(_arm_anim + delta * 2.0, 1.0)
		# Raise, then slam down and settle: a half sine over the swing.
		_arm.rotation.x = -sin(_arm_anim * PI) * 1.3
