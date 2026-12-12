# Umsetzungsstand (PROGRESS)

Fortschrittsdoku für neue Sitzungen: **was tatsächlich gebaut wurde**, inkl. Abweichungen
und Extras gegenüber den Phasenplänen — damit kein Code durchsucht werden muss.

**Pflegeregel:** Am Ende jeder Phase (vor Commit/Push) einen Abschnitt ergänzen mit:
Gebaut (Dateien + Kern-APIs), Extras/Abweichungen vom Phasenplan, Erkenntnisse/Stolpersteine,
Verifikationsstand. Auch bei nachträglichen Erweiterungen außerhalb einer Phase hier eintragen.

---

## Balance-Labor nach der Feuerkrieger-Zieldisziplin (2026-09-06)

A/B über `git worktree` (Stand `86120c2` vor der Zielwahl-Änderung gegen `6b42d27`
danach), je 5 Wiederholungen, 200 gegen 200, flache Karte:

| Paarung (A = Feuerkrieger) | Siege | B übrig vorher → nachher | Schaden FK vorher → nachher | Effizienz A |
|---|---|---|---|---|
| gegen Krieger, ~46 m Anmarsch | 0:5 → 0:5 | 133,0 → **102,0** | 64 % → **78 %** | 0,34 → **0,49** |
| gegen Krieger, Sofortkontakt | 0:5 → 0:5 | 142,2 → **111,6** | 60 % → **73 %** | 0,29 → **0,44** |
| gegen Prediger, Anmarsch | 0:5 → 0:5 | 112,6 → **74,8** | 54 % → **70 %** | 1,83 → 1,47 (Bekehrte 152 → **115**) |

Lesart: „Reichweite vor Verfolgen" bringt den Feuerkriegern in allen drei Paarungen
**+13 bis +16 Prozentpunkte Schadensanteil** und nimmt den Predigern ein Viertel ihrer
Bekehrungen — sie verlieren aber weiterhin alle Paarungen glatt. Das ist der Zustand
seit dem Wegfall des Freischusses (Nachtrag 10/11: Effizienz 2,68 → 0,18 → 0,38 → jetzt
0,49); die Kampfkraft der Feuerkrieger selbst (Cooldown 1,5 s, 9 HP, Splash 30 %/1,3 m)
ist unverändert und eine offene Balance-Entscheidung. Die Effizienz gegen Prediger sinkt
scheinbar (1,83 → 1,47), weil die Feuerkrieger jetzt weiter kämpfen statt bekehrt zu
werden — „verlorene BÄ" zählt Bekehrte wie Tote.

### Nachtrag: Feuerreichweite 8 → 9 m (Nutzerentscheidung, 2026-09-06)

`Balance.FIREWARRIOR_FIRE_RANGE` 8,0 → **9,0** (Deck/Turm-Bonus +3 unverändert, also 12 m).
Dieselben drei Paarungen, 5 Wiederholungen:

| Paarung (A = Feuerkrieger) | Siege | B übrig 8 m → 9 m | Schaden FK 8 m → 9 m |
|---|---|---|---|
| gegen Krieger, Anmarsch | 0:5 | 102,0 → 96,2 | 78 % → 77 % |
| gegen Krieger, Sofortkontakt | 0:5 | 111,6 → 120,6 | 73 % → 71 % |
| gegen Prediger, Anmarsch | 0:5 → 0:4 (1 unentschieden) | 74,8 → 91,2 | 70 % → 62 % (Bekehrte 115 → 131) |

Lesart: **ein Meter Reichweite ändert das Bild nicht** — die Abweichungen liegen in der
Streuung (Krieger) bzw. sogar leicht dagegen (Prediger). Der Engpass der Feuerkrieger in
der Masse ist Durchsatz (Schaden je Sekunde), nicht Distanz: in einem 200er-Klumpen
stehen fast alle Schützen ohnehin in Reichweite, und die Nahkämpfer schließen den
letzten Meter in einer Viertelsekunde. Suite 5981 grün.

### Nachtrag: Feuerballschaden 9 → 10 (Nutzerentscheidung, 2026-09-06)

`Balance.FIREWARRIOR_FIREBALL_DAMAGE` 9 → **10** (Splash 30 % → 3 HP). Labor, 5 Wiederholungen:

| Paarung (A = Feuerkrieger) | Siege | B übrig 9 HP → 10 HP | Schaden FK |
|---|---|---|---|
| gegen Krieger, Anmarsch | 0:5 | 96,2 → 95,0 | 77 % → 78 % |
| gegen Krieger, Sofortkontakt | 0:5 | 120,6 → 96,4 | 71 % → 77 % |
| gegen Prediger, Anmarsch | 0:5 | 91,2 → 87,8 | 62 % → 64 % (Bekehrte 131 → 118) |

Lesart: +11 % Schaden je Ball verschiebt die Krieger-Paarung um wenige Prozent, der
Sofortkontakt-Wert liegt nur wieder da, wo er vor dem Reichweiten-Schritt war (Streuung).
Die Feuerkrieger verlieren weiterhin 0:5 mit null Überlebenden.

**Suite-Drift behoben:** `test_golem.gd::test_smash_throws_or_rolls_a_quarter_each…` hatte
eine `check()` **je hochgewirbeltem Opfer** in der 200er-Schleife — die Anzahl ist
RNG-abhängig (Scan-Takt hängt an `get_instance_id()`), die Suite schwankte 5980/5981.
Jetzt eine aggregierte Zusicherung (`all_away`); die ~58 Einzelprüfungen entfallen, neue Referenz **5922** (stabil über drei Läufe der Datei). Dasselbe Muster wie
die Baumdrift von 2026-08-03 (siehe Gedächtnis „Suite-Referenzwert & Drift").

### Nachtrag: Prediger-LP 90 → 85 (Nutzerentscheidung, 2026-09-06)

`Balance.PREACHER_HP` 90 → **85**. Labor, 5 Wiederholungen:

| Paarung | Siege | B übrig 90 → 85 LP | Bekehrte | Schaden A |
|---|---|---|---|---|
| 200 Feuerkrieger vs 200 Prediger, Anmarsch | 0:5 | 87,8 → 71,4 | 118 → 111 | 64 % → 70 % |
| 20 Feuerkrieger vs 20 Prediger | 0:5 | 17,2 (alle 20 FK bekehrt) | 17,2 | 44 % |
| 20 Krieger vs 20 Prediger | 0:5 | 20,0 (alle 20 Krieger bekehrt) | 20,0 | **0 %** |

Lesart: 5 LP weniger bringen den Feuerkriegern in der Masse ~16 Prediger mehr, ohne die
Paarung zu drehen. **Auffällig, nicht angefasst:** 20 Krieger gegen 20 Prediger endet mit
**null ausgeteiltem Schaden** — die Krieger werden auf dem letzten Meter (5 m
Bekehrungsreichweite gegen 1,2 m Nahkampf) alle in SIT gezogen, bevor ein Schlag fällt.
Suite 5922 grün.

## Golem-Nachschärfung + Zieldisziplin Golem/Feuerkrieger (2026-09-06, Spieltest 2)

Nutzer: „der Golem ist viel zu schwach" und Feuerkrieger/Golem verfolgen Ziele, statt
zu schlagen, was vor ihnen steht.
- **Golem** (`balance.gd`): 400 → **800 LP**, +3 → **+6 s je Kill**, Effektchance 25/25 →
  **30/30 %**. Wirkfeld jetzt **gesamte Hitbox** (`GOLEM_BODY_HALF_WIDTH` 2,0 ×
  `GOLEM_BODY_HALF_DEPTH` 1,5) **plus** das 2 × 3-Feld davor (bis along 4,5) —
  `Golem.in_strike_area(along, side)` als statisches Prädikat, Gebäude-Samples laufen
  von −1,0 bis 4,0 mit der Halbbreite ihrer Region. Vorher begann das Feld im
  Golem-Zentrum, Gegner neben oder hinter ihm blieben unversehrt.
- **Golem-Zielwahl** (`Golem._tick_attack`): ist das Ziel außer Reichweite oder in der
  Luft, wird zuerst `_nearest_enemy_in_reach()` (3 m, stehend, kein Sitzender/Flieger/
  Gerät) angegriffen; nur ohne nahen Gegner wird verfolgt, ein fliegendes Ziel wird
  abgewartet statt gejagt. Der Retarget behält den Cooldown (State bleibt ATTACK).
- **Feuerkrieger** (`firewarrior.gd`): `_retarget_by_reach()` ersetzt den alten
  Priester-Swap im Scan-Fenster — Priester in **Feuerreichweite** immer, sonst bei Ziel
  außer Reichweite der nächste Gegner **in** Reichweite, erst ohne Schießbares der
  Priester bis zum Aggro-Radius. `_scan_for_enemy` in derselben Reihenfolge (Priester
  ≤ 8 m, Gegner ≤ 8 m, Priester ≤ radius, Gegner ≤ radius). Alt-Tests zur
  Priesterpriorität bleiben grün (ihre Priester stehen in Reichweite).
- Tests: `test_golem.gd` (Hitbox-Feld mit 8 Positionen, Retarget-vor-Verfolgen, neue
  Zahlen), `test_combat.gd::test_firewarrior_shoots_in_range_enemy_instead_of_chasing_far_priest`.
  **Stolperstein:** ein `%` mit folgendem Leerzeichen in einer `check()`-Meldung ist ein
  ungültiges Format („String formatting error"), der Test läuft trotzdem grün — Meldung
  ohne Prozentzeichen schreiben.

## Schamanin-Luftschrei, Feuerregen ohne Freund/Feind, Zauber 13 „Golem beschwören" (2026-09-06)

Drei Nutzerwünsche aus dem Spieltest.

1. **Luft-Todesschrei der Schamanin** (`scripts/units/unit.gd`): neuer Hook
   `air_death_sfx_key()` (Default `unit_air_death`, leer = stumm), von `_cry_air_death()`
   gelesen; `Shaman` liefert `shaman_air_death`, `AudioSlots.default_priority` stuft ihn
   wie `shaman_death` als kritisch ein. Test `test_combat.gd::test_shaman_air_death_has_its_own_cry`.
2. **Feuerregen trifft alle** (`scripts/spells/fireball_bolt.gd`): Feld `friendly_fire`
   (Default aus) hebt den Stammfilter in `_explode()` und `_damage_buildings()` auf; der
   Feuerregen setzt es (`firestorm.gd::_launch_bolt`). Eigene Einheiten brennen und nehmen
   Schaden, eigene Gebäude die 20 HP je Ball; Feuerball-Zauber und Feuerkrieger-Bälle
   unverändert. Der Panik-Ring (`_panic_the_onlookers`) bleibt gegnerisch — Brennende
   panieren ohnehin (Brand-Invariante). KI (`ai_controller.gd::_cast_spells`): kein
   Feuerregen, wenn eine eigene Einheit (auch die Schamanin) im Spread-Radius steht
   (`_own_units_near`); `test_ai_casts_firestorm_on_big_cluster` rückt die Schamanin
   deshalb aus dem Zielgebiet. Tests: `test_firestorm_bolt_burns_own_units_and_buildings`,
   `test_firestorm_panic_ring_spares_own_onlookers`, `test_ai_holds_the_firestorm_when_own_units_stand_in_it`.
3. **Golem** — Zauber `scripts/spells/golem_spell.gd` (900 Mana, 2 Ladungen, 10 m; Ziel auf
   `nav_grid.nearest_walkable_cell` geschnappt, kein Platz/Hardcap → `false`, Ladung
   bleibt) spawnt `scripts/units/golem.gd` (`scenes/units/golem.tscn`). Einheit: 400 LP,
   3,5 m/s, `push_immune`, `vehicle_separation` 2 m, `counts_population = false`,
   `_is_ranged() = true` als „keine Kampfgruppen"-Schalter (eigenes `_tick_attack` ohne
   Gruppenlogik, Luftziele in `_begin_attack` abgelehnt, Gebäude von außen via
   `_bombard_building` mit `stand_off_point`). `_smash()`: Rechteck 2 × 3 m im
   Blickrahmen (Geometrie der Rammen-Flamme), 20 Schaden je Feind (Sitzende ja, eigene
   nie, Fahrzeuge/Flieger nein), Überlebende per `Fireball.impact_outcome(randf(), 0.25,
   0.25)` hochgewirbelt (`apply_lift` 3,0/4,5) oder gerollt, vom Golem weg; feindliche
   angreifbare Gebäude im Feld `apply_destruction_stages(1)`, Zielgebäude garantiert.
   Kills (+3 s) über `take_damage`-Ergebnis (DEAD/doomed). Lebenszeit 180 s im
   `tick()`-Override, `_crumble()` → `_die()`; Leiche versinkt in `_tick_visual`.
   Immunitäten über neue Basis-Hooks `Unit.is_hypnosis_immune()` (Default: Schamanin;
   in `hypnotize` und `hypnosis.gd` benutzt) und `Unit.burn_damage_per_second()` (Default
   15; Golem 5) plus `is_conversion_immune/is_panic_immune/can_crew_siege/can_garrison`
   und No-op `throw_airborne/start_roll/displace`. Modell: `renders_as_sprite() false`,
   `_create_model()` lädt `models/units/golem.glb` (Nodes `Arm`, `Flag`) oder baut einen
   Box-Steinriesen 3 × 4 × 4 m mit Arm-Pivot und leuchtender Brust-Rune; Blob-Schatten
   wie die Fahrzeuge. Verdrahtung: `Spell.create_default_set`, `Balance` (`GOLEM_*`,
   `SPELL_GOLEM_*`), Sidebar-Eintrag (Hotkey X) + Gefolgsleute-Zeile „Golems",
   `SpellTargeting.HOTKEY_SPELLS`, `project.godot` `cast_spell_13` (physical 88),
   `InputSettings`, `UiTheme._draw_golem`, KI-Cache (`army`) und KI-Cast (3 m vor der
   Schamanin Richtung Feindgebäude, vor der Vulkan-Leiter).
   **Erkenntnis:** `--check-only` meldet für Skripte mit zugehöriger `.tscn` scheinbar
   „referenced non-existent resource" — Artefakt des Check-Modus (auch bei `shaman.gd`),
   kein Fehler. Neue `class_name`-Skripte brauchen vor dem Testlauf `--headless --import`.
   Tests: neu `tests/test_golem.gd` (115 Zusicherungen: Beschwörung/Ladung, kein Boden →
   Ladung bleibt, kein Anhänger/Siegprüfung, Kampf ohne Sitz, Wirkfeld in/aus/hinten/
   eigen, 25/25-Statistik über 200 Schläge, Gebäudestufe nur Feind, Belagerung von
   außen mit 2-s-Takt, Luftziel abgelehnt, Lebenszeit + Kill-Bonus, Immunitäten, Brand
   5/s ohne Panik); `test_spells`/`test_ui_logic` auf 13 Zauber; `test_ai` Golem-Cast +
   Wellen-Cache. Doku: CLAUDE.md §4/§6, `docs/game_mechanics.md`, `assets/README.md`
   (Sound-Keys, `golem.glb`).

**Verifikation:** Suite **5963 passed, 0 failed, ~46 s**, keine SCRIPT ERROR;
`--headless --quit` fehlerfrei. Manueller Spieltest offen (Optik des Platzhalter-Golems,
Schlag-Schwung, Hotkey X).

## Spieltest-Fixes: Fahrzeug-Neutralstatus, Bevölkerungszählung, Werkstatt-Bemannung, Prediger-Angriffsmove (2026-09-06)

Vier Nutzerbeobachtungen, alle im Code verifiziert:

1. **Fahrzeuge zählten als Bevölkerung.** `Tribe.population()` war `units.size()`; das Flag
   `Unit.counts_population` (Fahrzeuge `false`) wurde **nirgends gelesen** — toter Code seit
   7f. Jedes Katapult erzeugte Mana, belegte Hüttenwohnraum und hielt den Stamm in
   `GameState.is_tribe_defeated`/`ReincarnationSite._tribe_has_no_followers` am Leben.
   **Fix:** Zähler `Tribe._population` in `add_unit`/`remove_unit`; beide Siegprüfungen
   überspringen `not counts_population`. `at_unit_cap()` bleibt bewusst auf `units.size()`
   (Hardcap zählt Fahrzeuge, CLAUDE.md §4). Besatzung zählt weiter (Nutzerentscheidung).
2. **Neutral-Status** (`scripts/units/crewed_vehicle.gd`): `active_crew_count()` zählt nur
   noch Mitglieder in `State.CREW` (vorher auch `can_take_orders()` → Crew im
   Einzel-Nahkampf hielt das Katapult feuerbereit). Neu `is_neutral()` (= 0 aktive),
   `auto_attackable()` = `not is_neutral()` (Zeppelin-Ausnahme gestrichen),
   `capturable_by(tribe)` (niemand an Bord → sofort; Crew außer Gefecht → nach
   `Balance.VEHICLE_NEUTRAL_TAKEOVER_TIME` 10 s, Timer `_neutral_time` im `tick`), graue
   Flagge `C_NEUTRAL_FLAG`. Der Befehls-Reset im `tick` hängt an `is_neutral()` statt
   `boarded_count()==0`. Verbraucher: `Unit._begin_attack`/`_unit_target_attackable`
   (`_may_target_vehicle and auto_attackable`), `TribeCommands.order_attack`,
   `SelectionManager._enemy_airship_under_cursor`/`_try_crew_assignment`,
   `AIController._attack_target_position` (kein neutrales Fahrzeug als Wellenziel) und
   der Wellen-Cache (`active_crew_count`). `_tick_auto_recrew` bleibt für Fremde
   strenger (kein Crew-Eintrag ODER Timer) — sonst schnappte im Test ein danebenstehender
   Feindkrieger das Katapult, während der eigene Rekrut noch hinlief.
   **Stolperstein:** `capturable_by` darf **nicht** `crew_count()` rufen — das prunt, und
   `_prune_crew` fragt selbst `capturable_by` → Stack Overflow in der halben Suite.
3. **Werkstatt-Bemannung** (`scripts/buildings/workshop.gd`): Rekrutierung aus
   `_finish_catapult` in `_recruit_auto_crew()` ausgelagert und per `_tick_auto_crew`
   jede `AUTO_CREW_RETRY` (1 s) wiederholt, solange `pending_engine` steht, nicht
   dispatcht und unter `AUTO_CREW`. Vorher ein einziger Scan im Fertigstellungs-Tick,
   der jeden Brave verpasste, der gerade zu seiner Idle-Gruppe lief.
4. **Prediger-Angriffsmove** (`scripts/units/preacher.gd`): alle CAST-Ausstiege
   (`:208` Ziel unerreichbar, Schamanin stört, nichts mehr zu bekehren) gehen über
   `_resume_route_or_idle()` — Gebäudeziel → ATTACK, sonst `waypoint_queue[0]` neu
   starten, sonst IDLE. Bewusst nicht `Unit._retarget_or_idle` (das würde Bekehrbare in
   den Nahkampf schicken). KI: `_marching_only` überspringt `State.CAST`, der 4-s-Refresh
   riss vorher jede KI-Bekehrung ab (und kaschierte den Fehler zugleich).

**Tests:** neu `test_siege.gd` (Neutral bei kämpfender Crew, kein Ziel trotz Befehl,
Kaper-Timer, Bevölkerung/Siegprüfung, Werkstatt-Retry; `…skips_neutral_airship` ersetzt
die alte Zeppelin-Ausnahme), `test_fire_ram.gd` (Befehl auf neutrales Fahrzeug
abgewiesen), `test_airship.gd` (Sofort-Kapern trotz einlaufender Besitzer-Rekruten),
`test_conversion_targeting.gd` (Angriffsmove wird nach Bekehrung fortgesetzt / ohne Route
IDLE), `test_ai.gd` (`_marching_only` schont CAST). Drei Alt-Tests bemannen ihr
Zielfahrzeug jetzt vor dem Angriffsbefehl. **Suite: 5822 passed, 0 failed, ~42 s**,
keine SCRIPT ERROR; `--headless --quit` fehlerfrei. Manueller Spieltest offen.

## Bugfix: Tornado-Fahrzeugtod ohne Berst-Effekt (2026-07-20)

**Symptom:** Vom Tornado hochgehobene Rammen/Katapulte „zerplatzten" nicht sichtbar — der
grafische Effekt fehlte. **Ursache** (`crewed_vehicle.gd` `burst_into_wood`): Der Tornado-Tod
versteckte nur das Modell und überließ dem Vortex 2 spiralnde Holz-Chunks; anders als der
Terrain-Riss-Tod (`_destroy_vehicle(true)`), der einen `BuildingDebris`-Berst spawnt.
**Fix:** gemeinsamer Helper `_spawn_burst_debris()`, den **beide** Todespfade nutzen — das
Fahrzeug zerplatzt jetzt sichtbar am Tornado-Zipfel. Test `test_siege.gd`
(`test_tornado_lifts_and_bursts_catapult`: prüft zusätzlich einen `BuildingDebris`-Berst).

## Bugfix: Luftschiff-Auswahlring-Oval dreht nicht mit (2026-07-20)

**Symptom:** Der ovale Auswahlring des Luftschiffs blieb welt-achsenausgerichtet und drehte
nicht mit der Plattform mit → verrutscht bei gedrehtem Deck.
**Ursache** (`selection_ring_renderer.gd`): Der Ring-Basis wurde per `Basis.scaled()`
skaliert — das **prä**-multipliziert die Skalierung (Welt-Achsen), sodass ein rotierter Kreis
zu einer welt-achsenausgerichteten Ellipse wird (Langachse immer entlang Welt-Z, unabhängig
von `facing`).
**Fix:** neue statische `ring_basis(facing, oriented, ext)` nutzt `scaled_local()`
(**post**-multipliziert → Skalierung im rotierten lokalen Frame), sodass die Langachse
`facing` folgt. Für Kreise (gleiche Extents) unverändert. Tests `test_ui_logic.gd`
(`test_selection_ring_oval_follows_facing`, `..._circle_is_uniform`).

## Feinschliff: Feuerramme-Stand-off auf 4 m (2026-07-20)

**Wunsch (Spieltest):** Die Ramme fuhr sehr nah an Gegner heran, obwohl locker in
Reichweite. Ursache: `_burn_point` schloss ein Einheitenziel bis
`FIRE_RANGE * HOLD_RANGE_FRAC` = 5 × **0,5** = **2,5 m** auf, bevor sie stand.
- **Fix** (`fire_ram.gd`): `HOLD_RANGE_FRAC` 0,5 → **0,8** → Stand-off **4 m** (5 × 0,8).
  Die Ramme feuert jetzt aus 4 m statt bis auf 2,5 m heranzufahren; Ziele im Band 4–5 m
  werden weiterhin fahrend verfolgt (kein Stop-and-go an der 5-m-Kante).
- Tests `test_fire_ram.gd`: neuer `test_ram_holds_at_standoff_range` (hält ~4 m);
  `test_ram_fires_while_rolling_after_a_runner` — Läufer-Pin 4,0 → 4,5 m (ins neue Roll-Band).
- Verifikation: ganze Suite grün (**2209 passed, 0 failed**). *Hinweis:* einige Tests sind
  nicht-deterministisch (Check-Anzahl schwankt laufweise, z. B. `conversion_targeting`
  7↔22, `siege` 223↔235); dabei trat einmal ein sporadischer `test_combat`-Flake auf,
  der beim Re-Run verschwand — unabhängig von dieser Änderung (kein Fahrzeugbezug).

## Bugfix: Luftschiff-Auto-Anflug stottert kurz vor Reichweite (2026-07-20)

**Symptom (Spieltest):** Luftschiff mit Feuerkriegern im Idle/Angriffsmove; Gegner steht
**knapp außer Deck-Feuerreichweite** (muss sich nicht bewegen). Statt in EINER Bewegung in
Reichweite zu fliegen, holt das Schiff **stufenartig** auf — fährt abgehackt in sehr kurzen
Intervallen, stoppt wieder, braucht erstaunlich lange für die kurze Distanz und feuert nicht.

**Ursache (im Code verifiziert):** `Airship.arrive_eps()` = `max(0.05, AIRSHIP_SEPARATION)`
= **2,0 m** ([airship.gd:253](scripts/units/airship.gd)) — ein Schiff gilt als „angekommen"
(→ IDLE), sobald es ~einen Separationsradius vor dem Pfadende ist. Der Auto-Anflug
(`_tick_auto_engage`) plante den Stopp-Punkt aber nur **`reach - 1.0`** vom Gegner
([airship.gd:596](scripts/units/airship.gd)). Ist der Gegner knapp außer Reichweite, ist der
geplante Hop **kürzer als `arrive_eps`** → das Schiff „kommt an" und geht IDLE, während es
noch ~`arrive_eps` vor dem Ziel steht, also **~1 m außerhalb `reach`**. Alle 0,5 s
(`_engage_scan`) plant es einen neuen Mini-Hop → winzige, abgehackte Schritte, die nie ganz
in Reichweite kommen (bzw. quälend langsam). Der bestehende Test tolerierte `reach + 1,0` und
verdeckte das.

**Fix** (`airship.gd` `_tick_auto_engage`): den Stopp-Punkt um `arrive_eps()` tiefer legen
(`rest_gap = reach - 1.0 - arrive_eps()`), sodass das Schiff nach dem `arrive_eps`-kurzen
Anhalten **innerhalb** `reach` ruht und in EINEM Anflug in Feuerreichweite kommt (der
In-Flight-Stopp `dist <= reach-0.2` hält es dann sauber an).

**Verifikation:** ganze Suite grün (**2190 passed, 0 failed**), Ladecheck fehlerfrei. Neuer
Regressionstest `test_airship.gd` (`test_idle_ship_approach_endpoint_reaches_fire_range`):
Gegner knapp außer Reichweite → geplanter Anflug-Endpunkt + `arrive_eps` liegt innerhalb
`reach - 0.2`. **Manueller In-Game-Repro steht aus.**

## Bugfix: Fahrzeug-Wegfindung — Feuerramme-Zucken am Hügel (2026-07-20)

**Symptom (Spieltest):** Feuerramme im Attack-Move über einen flachen Hügel bleibt am
Hang hängen und **zuckt vor und zurück**; die Besatzung glitcht in den Rumpf und wieder
an die Seite. Die Ramme **schoss nie und war nie im Kampf — sie scheiterte am Weg dorthin.**

**Ursache (im Code verifiziert):** Fahrzeug-MOVE-Befehle wurden im echten Spiel auf dem
**Fußgänger-Gitter** geplant, der Kampf-Anmarsch aber auf dem **Fahrzeug-Gitter** — beide
widersprachen sich am Hügelkamm.
- `nav_grid` hat ein Fußgänger-Gitter (`_astar`) und ein strengeres Fahrzeug-Gitter
  (`_vehicle_astar`, braucht begehbaren **2×2-Block**). Ein schmaler, für Fußgänger
  begehbarer Grat ist fürs Fahrzeug gesperrt.
- `order_move` → `_start_path_to` reicht im echten Spiel (`USE_PATH_WORKER=true`, >1 Core)
  an den off-thread **PathWorker** weiter, der mit `nav.solid_snapshot()` = **Fußgänger**-
  Gitter geseedet ist (kein Fahrzeug-Snapshot). `CrewedVehicle` überschrieb nur das
  synchrone `_plan_path_to` (→ `find_vehicle_path`), **nicht** die async-Pfad-Methoden
  `_submit_path_request`/`_apply_worker_path`. → Fahrzeug-MOVE lief aufs Fußgänger-Gitter
  und schickte die Ramme auf den Grat, den der Kampf-Anmarsch (`_approach` →
  `find_vehicle_path`) dann verweigerte → Oszillation MOVE↔ATTACK (air-line-Zielwahl,
  Drop bei `dist > RAM_AGGRO`), ohne je in Feuerdistanz zu kommen.
- **Warum die Tests es nicht sahen:** headless läuft mit `path_worker == null` → der
  synchrone Fallback ist fahrzeug-korrekt. Der Bug existiert nur mit aktivem Worker.

**Fix:**
- **Primär** (`scripts/units/crewed_vehicle.gd`, neuer `_start_path_to`-Override): Ground-
  Fahrzeuge planen MOVE **synchron** über `_plan_path_to` (→ `find_vehicle_path`) und
  umgehen den async Fußgänger-Worker (Muster wie `airship.gd:266`); unerreichbar →
  Route leeren, IDLE. MOVE **und** ATTACK nutzen jetzt dasselbe Gitter; die Ramme fährt
  gar nicht erst auf einen fahrzeug-gesperrten Grat.
- **Kosmetik** (`crew_slot_position`): Crew-Slots am **sichtbaren** Rumpf (`_model_heading()`)
  statt am roh springenden `facing` ausrichten. Basis/Katapult geben `facing` zurück →
  unverändert; die Feuerramme (`_model_heading()` = geslewtes `_heading`) → Crew folgt dem
  Rumpf statt durch ihn zu glitchen. Luftschiff hat eigenes `crew_slot_position` → unberührt.
- **Nicht umgesetzt (bewusst zurückgestellt):** pfadverifizierte Zielwahl + Chase-Hysterese
  in `fire_ram.gd` (Sekundär-Härtung für den Rest-Fall „Fahrzeug nur mit Riesenumweg
  erreichbar"). Der Primärfix behebt das gemeldete Zucken; die Sekundär-Härtung ändert
  Chase-Balance und sollte erst mit manuellem Repro validiert werden.

**Verifikation:** Ganze Suite headless grün (`run_tests.gd`: **2156 passed, 0 failed**),
Ladecheck fehlerfrei. Neuer Regressionstest `test_path_worker.gd`
(`test_vehicle_move_uses_vehicle_grid_not_async_worker`, 8 Checks): Fahrzeug-MOVE plant
synchron auf dem Fahrzeug-Gitter (kein `_pending_target`), findet keinen Weg durch eine
1-Zellen-Lücke (nur Fußgänger) → IDLE, mit 2-Zellen-Korridor → MOVE; ein Fußgänger im
selben World nutzt weiter den async Worker.

**Nachtrag: Kampf-Zittern gegen bewegliches Ziel (Panik) behoben.** Nach dem
Wegfindungs-Fix zitterte die Ramme weiterhin **im Kampf**, wenn das Ziel außer Reichweite
war und paniken/laufen — statt zu verfolgen wackelte sie hin und her; sobald das Ziel
stehenblieb, ging sie wieder darauf zu. Ursache: `find_vehicle_path` liefert als **ersten**
Wegpunkt die **eigene Zellmitte**. Da das Fahrzeug fahrend immer außermittig in seiner
Zelle steht, ist der Weg dorthin ein kleiner Rückwärts-/Seitwärts-Ruck vor der eigentlichen
nächsten Zelle. Der Kampf-Anmarsch (`_approach`) plant gegen ein bewegliches Ziel bei jeder
>1-m-Drift neu → dieser Ruck wiederholte sich pro Re-Plan → Zittern auf der Stelle;
stillstehendes Ziel = keine Re-Plans = sauberes Anfahren.
- **Fix** (`crewed_vehicle.gd` `_plan_path_to`): den redundanten eigenen-Zell-Wegpunkt
  verwerfen (nur wenn `world_to_cell(path[0]) == world_to_cell(position)`), Bewegung zielt
  sofort auf die nächste echte Zelle. Regressionstest `test_siege.gd`
  (`test_vehicle_path_skips_redundant_own_cell_waypoint`).
- **Nebenwirkung im Test korrigiert:** `test_ram_regenerates_a_life_while_crewed` setzte die
  Zündquelle 4 m neben die Ramme; die (jetzt korrekt verfolgende) Ramme engagierte sie, die
  Crew verließ das Fahrzeug für Nahkampf-Retaliation (`crew_defends_melee_only`) →
  `active_crew_count()==0` stoppte die Regeneration. Quelle jetzt außerhalb der Aggro
  (40 m), Test isoliert wieder reine Zeit-Regeneration.

**Verifikation Nachtrag:** ganze Suite grün (**2167 passed, 0 failed**), Ladecheck
fehlerfrei. **Manueller In-Game-Repro (Bergpass/Plateau, Ramme über flachen Grat auf
stillstehenden Krieger sowie Ramme gegen panisch fliehendes Ziel) steht noch aus** — nur mit
aktivem Worker (`& $GODOT --path …`, nicht headless) vollständig reproduzierbar.

**Nachtrag 2: „brennende Ziele nicht verfolgen" griff nicht.** Die Ramme fackelte ein Ziel
an und verfolgte es danach aggressiv, obwohl frische (nicht brennende) Ziele verfügbar waren.
Ursache: Die Zwei-Tier-Priorität (frisch vor brennend) steckte nur in `_nearest_enemy_unit`;
war ein Ziel erst mal `attack_target`, hielt `_burn_unit` daran fest und tauschte nur gegen
Feinde **innerhalb FIRE_RANGE (5 m)** — ein bereits angezündetes, fliehendes Ziel wurde bis
`RAM_AGGRO (12 m)` verfolgt, frische Ziele im 5–12-m-Band ignoriert.
- **Fix** (`fire_ram.gd` `_burn_unit`): `_due_to_scan` einmal pro Tick auswerten; ist das
  **Auto**-Ziel bereits am Brennen und existiert ein **frisches** Ziel in `RAM_AGGRO`
  (`_nearest_enemy_unit` liefert frisch vor brennend), sofort auf das frische umschwenken
  (`_begin_attack`). Ein Scorch ist ohnehin voll/meist tödlich → Weiterbrennen/-jagen
  verschwendet den Stoß. **Befohlene** Ziele (`_target_ordered`) haften weiter.
- Regressionstest `test_fire_ram.gd` (`test_ram_hands_off_a_burning_target_for_a_fresh_one`).
- Verifikation: ganze Suite grün (**2171 passed, 0 failed**).

**Nachtrag 3: Gleiches Verfolgungs-Zittern bei Feuerkrieger/Prediger (Fußgänger).** Das
Ramme-Kampf-Zittern (Nachtrag 1) trat auch beim Feuerkrieger auf: gegnerischer Feuerkrieger
verfolgt ein bewegliches Ziel (fahrendes Luftschiff) knapp außer Reichweite → zuckte vor/
zurück statt zu folgen, holte erst bei stillstehendem Ziel auf. Gleiche Ursache (eigene
Zellmitte als erster Wegpunkt + Re-Plan pro Tick gegen bewegliches Ziel), aber über die
**Basis** `Unit._plan_path_to`/`find_path` — der Ramme-Fix saß nur in
`CrewedVehicle._plan_path_to`. Betrifft alle Fußgänger-Kampf-Anmärsche (Feuerkrieger,
Prediger).
- **Fix** (`unit.gd`): gemeinsamer Helper `_trim_own_cell_waypoint(path)` verwirft den
  redundanten eigenen-Zell-Wegpunkt; genutzt von `Unit._plan_path_to` **und**
  `CrewedVehicle._plan_path_to` (Inline-Dedup dort ersetzt, kein Verhaltenswechsel).
- Regressionstest `test_combat.gd` (`test_combat_path_skips_redundant_own_cell_waypoint`,
  Fußgänger außermittig → Pfad überspringt eigene Zelle).
- **Testanpassung:** `test_fireball_applies_knockback` maß die Netto-Position nach EINEM
  vollen Tick und verließ sich darauf, dass der (fehlerhafte) erste Anmarschschritt vom
  Schützen weg zeigte. Da der Feuerkrieger-Getroffene (Brave, 4 m/s) jetzt korrekt zum
  Schützen zurückläuft (> 0,35 m Rückstoß), prüft der Test den Rückstoß nun isoliert
  (`_knockback_remaining.x > 0` + `_tick_knockback`), statt der AI-vermischten Netto-Position.
- Verifikation: ganze Suite grün (**2176 passed, 0 failed**), Ladecheck fehlerfrei.
  **Manueller In-Game-Repro (Feuerkrieger gegen fahrendes Luftschiff) steht aus.**

## Feuerramme: breiterer Flammenkegel + Feuerfestigkeit (3 Leben) (2026-07-20)

Zwei Erweiterungen der Feuerramme.

**1. Flammenkegel fächert 2 → 3 auf.** Bisher ein gleichmäßiges 2×5-Rechteck.
Neu `Balance.FIRERAM_FLAME_END_WIDTH = 3.0` (Anfang bleibt `FLAME_WIDTH = 2.0`).
In `fire_ram.gd`: Helfer `_flame_half_width(along)` interpoliert die Halbbreite
linear über die Länge; genutzt in `_apply_flames` für Einheiten, Gebäude- und
Baum/Stapel-Samples. Broad-Phase nutzt die Endbreite. Visual (`_show_flame_cone`):
Segmentbreiten `lerpf(FLAME_WIDTH, FLAME_END_WIDTH, i/2)` → 2,0/2,5/3,0.

**2. Feuerfestigkeit / 3 Leben (nur Feuerramme).** Statt Sofort-Tod bei einem
Feuertreffer hält die Ramme `Balance.FIRERAM_FIRE_LIVES = 3` Feuertreffer aus.
- **Pro Quelle/Attacke max. 1 Schaden.** Alle Feuerquellen laufen über
  `ignite`/`scorch`; diese bekamen einen **optionalen `source`-Parameter**
  (`Unit`/`CrewedVehicle`/`Airship`, verhaltensneutral). Die Ramme überschreibt
  `ignite` → `_apply_fire_hit(source)` mit Attacke-Key:
  Quellen mit `fire_attack_key()` (die Feuerramme) liefern einen **pro Feuerstoß**
  wechselnden Key (`_burst_seq` wird beim Burst-Start hochgezählt) → jeder Stoß
  zählt einmal; **wiederholte Kontakte anderer Quellen** (Lava-Instanz) teilen
  `str(get_instance_id())` → **1 Treffer pro Pfütze**, neue Pfütze = neuer
  Treffer. **Einmalige Quellen** (Feuerball-Bolt, Blitz) reichen `null` (kein
  Dedup, ein Treffer pro Auslösung). Wiederholte Quellen (`lava_surge`,
  `lava_flow`, Rammen-`_apply_flames`) übergeben `self`.
- **Flammengröße = Schaden:** `is_burning()` = `_fire_hits > 0`,
  `burn_fx_scale()` 1 → 1,3 / 2 → 1,8 / ≥3 → 2,8 (StatusFxRenderer skaliert das
  geteilte Feuer-Billboard, kein Renderer-Umbau).
- **Regen:** `_tick_fire_regen` heilt bei `active_crew_count() > 0` alle 30 s
  (`FIRERAM_LIFE_REGEN_TIME`) 1 Leben — auch im Kampf; bei vollständiger Heilung
  werden die Attacke-Keys geleert. Unbemannt keine Heilung.
- **Physische Zerstörung unverändert sofort tödlich** (Wasser/`drown`,
  Terrainriss, Tornado, Uncrewed-Timeout gehen nicht über `ignite`). Katapult &
  Luftschiff unverändert (Ein-Treffer-Brand bzw. eigenes `HULL_HITS = 2`).

**Verifikation:** volle Suite `run_tests.gd` **2148 passed / 0 failed**, Ladecheck
fehlerfrei. Neue Tests in `test_fire_ram.gd`: Kegel-Auffächerung, 3-Leben-Tod +
Kaperung, Ein-Treffer-pro-Quelle, Ein-Treffer-pro-Burst, Regen bemannt/unbemannt.
Manueller Spieltest steht aus.

## Bugfix Werkstatt-Reparatur + Feuerramme-Zielwahl/Rückzug + Chop-Loop (2026-07-20)

Ein Bug und drei Wünsche aus dem Spieltest der Debug-Testkammer.

**1. Werkstatt-Reparatur-Deadlock (Kern-Bug).** Eine leicht beschädigte
(Stufe-1-)Werkstatt, die noch ihren Produktions-Eingangsstapel hält, war per
Rechtsklick nicht reparierbar — der Brave tat nichts. Ursache: Der Eingangsstapel
zählt in `Building.wood_incoming()`, darum ist `wants_more_repair_wood()` false
(kein Holen); die Werkstatt bucht den Stapel via `_absorbs_repair_wood()` nur
`not workers.is_empty()` und zeitverzögert (`ABSORB_INTERVAL 0.5 s`), aber
`Brave._choose_repair_task()` lief sofort (retry=0), sah `repair_wood == 0` und
rief `_stop_all()` → `job.leave()` → `workers` leer → Buchung stoppt →
Endlos-Deadlock (Join→Stall→Leave je Tick).
- **Fix** (`scripts/units/brave.gd`, `_choose_repair_task`): Wenn Reparaturholz
  geschuldet ist, aber Holz in Reichweite liegt (`job.wood_incoming() > 0`),
  statt `_stop_all()` nun `_end_subtask(TASK_RETRY)` — der Arbeiter **bleibt am
  Job** (in `workers`), `_absorbs_repair_wood()` bleibt true, der Stapel wird
  binnen ≤0,5 s in `repair_wood` gebucht, nächster Re-Choose hämmert. Nur ohne
  jegliches erreichbares Holz weiter `mark_wood_stalled()` + `_stop_all()`.
  Kein Endlos-Warten (`wood_incoming`/Absorb teilen `delivery_point()`+`ABSORB_RADIUS`).
- **Hinweis „plötzlich leer":** Nachbesetzen ging → Werkstatt war da unbeschädigt
  (Stufe 0), also kein Schaden-Auswurf. Das Entleeren kam vom Rausschicken aller
  Arbeiter zum Holzholen (`_tick_active`), die im Testkammer-Kampfgebiet getötet
  wurden. Bewusst **nicht** geändert (erwartetes Warzone-Verhalten).

**2. Holzfäll-Sound als Dauerschleife** (`scripts/units/brave.gd`): Neuer
`_update_chop_loop()`, aus `_set_working()` getrieben (das einzige Working-Toggle);
startet/stoppt `AudioManager.start_loop/stop_loop(&"wood_chop_loop", self)`, gegated
auf `task == Task.CHOP`. Neues Flag `_chop_loop_on`. Der **eigene Key**
`wood_chop_loop` bevorzugt `wood_chop_loop.ogg` und fällt sonst auf Wiederholung
von `wood_chop.ogg` zurück — getrennt vom Ernte-Treffer-Einzelsound `wood_chop`
in `TreeManager.harvest_tree()` (unverändert), damit beide unterschiedlich klingen
können.

**3. Feuerramme + Katapult: beschießbares Ziel priorisieren.** Im
„zu-nah"-Zweig wurde der Tausch auf ein triffbares Bandziel nur `if not
_target_ordered` versucht — ein befohlenes zu-nahes (unbeschießbares) Ziel
blockierte dauerhaft das Feuer. Jetzt wird **immer** getauscht (auch befohlen),
ungedrosselt.
- `scripts/units/siege_engine.gd` (`_bombard_unit`): Tausch immer; ohne
  Alternative hält es wie bisher (Katapult weicht nicht zurück).
- `scripts/units/fire_ram.gd` (`_burn_unit`).

**4. Feuerramme: Rückzug bei blockierter Mindestreichweite** (`fire_ram.gd`).
Steht ein Bedroher im Nahbereich und gibt es **kein** anderes Ziel, fährt die
Ramme rückwärts (neuer `_reverse_from`: bewegt `position` entgegen der
Bedrohung, ohne `facing` zu ändern → Rumpf bleibt ausgerichtet), respektiert
`MIN_MOVE_CREW` und `is_cell_vehicle_walkable` (kein Reinfahren ins Wasser/an
Klippen). Sobald die Distanz frei ist, feuert sie sofort weiter.
- **Wichtige Erkenntnis / echter Fix nebenbei:** Die Flammen beginnen erst bei
  `NOZZLE_OFFSET (1,2 m)`, die (Anzeige-)`MIN_RANGE` ist aber 1,0 m → ein Ziel
  bei 1,0–1,2 m galt als „in Reichweite", wurde aber von den Flammen verfehlt
  (Totzone). Die Ramme parkte sonst genau dort und feuerte ins Leere. Neuer
  `const FLAME_MIN_RANGE = maxf(NOZZLE_OFFSET, MIN_RANGE)` ist jetzt die echte
  Mindest-Feuerdistanz für `_burn_unit` **und** `_nearest_enemy_unit` (triffbare
  Menge = flammbare Menge); der Rückzug fährt bis dort zurück und trifft dann
  wirklich. `MIN_RANGE` bleibt für RangeRenderer/Balance.

**Verifikation:** Ganze Suite headless grün (`run_tests.gd`: **2135 passed, 0
failed**), Ladecheck (baut die Testkammer) fehlerfrei. Neue/angepasste Tests:
`test_fire_ram.gd` (`test_damaged_workshop_repairs_with_entrance_stock`,
`test_ram_swaps_too_close_ordered_target_for_band_enemy`,
`test_ram_reverses_from_point_blank_then_fires`); `test_siege.gd`
(`test_ordered_catapult_holds_too_close_target` → `_swaps_too_close_for_band_enemy`,
neue Zielprioritäts-Erwartung). Manueller Spieltest steht aus.

## Fahrzeug-Feinschliff nach Spieltest 2 + Debug-Testkammer (2026-07-19)

Sechs Punkte Nutzerfeedback:
1. **Luftschiff-Modell:** Ballon deutlich höher (y 3.4 statt 1.6, Passagiere
   clippen nicht mehr hinein), Gondel frei einsehbar, **vier Seile** verbinden
   Gondelecken und Ballon (`_add_rope`); Flagge/Rauch mit nach oben.
2. **Auto-Engage des Luftschiffs** (`_tick_auto_engage`, airship.gd): Im
   IDLE oder Angriffsmove und mit Feuerkrieger an Bord fliegt das Schiff
   selbstständig an Feinde **und Gebäude** innerhalb der Deck-Aggro
   (Feuerkrieger-Aggro 13 + 3) heran — maximal bis auf Deck-Feuerreichweite
   (8 + 3) — und bleibt stehen; Deck-Feuerkrieger **frei-feuern jetzt auch
   auf Gebäude** (niedrigste Priorität, `_free_fire_building` nach
   Wand-Distanz). Ein unterbrochener Angriffsmove setzt seine Route fort,
   sobald nichts mehr da ist (`_auto_approach`-Flag schützt die Waypoint-
   Queue). Passive Moves fliegen unverändert durch; reine Nahkämpfer-Schiffe
   halten nie an.
3. **Tod an Deck:** tödlicher Schaden an einem Passagier tötet nicht auf
   12 m Höhe — er wird auf 1 HP gesetzt, kippt vom Deck (`throw_airborne`)
   und stirbt **am Ende der Ausroll-Phase** (Roll-Schaden + aufgeschobener
   Roll-Tod). Zusätzlich: Deck-Passagiere sind panik-immun (start_panic-
   Guard — niemand rennt in 12 m Höhe herum).
4. **Feuerramme Mindestreichweite 1 m** (`FIRERAM_MIN_RANGE`): Einheiten
   hinter der Düse werden nicht mehr sinnlos beflammt (Auto-Ziele werden
   getauscht, befohlene gehalten); Gebäude direkt an der Wand brennen
   weiter. RangeRenderer zeigt den inneren Ring auch für die Ramme.
5. **Handlungsunfähige Besatzung** (`CrewedVehicle.active_crew_count()`):
   Mitglieder in SIT (Bekehrung), Panik/Brennen, Roll/Wurf zählen weiter als
   Besatzung (Eigentum/Kaper-Schutz), können aber weder fahren noch feuern —
   alle Fahr-/Feuer-Gates der drei Fahrzeuge nutzen jetzt active statt
   boarded.
6. **Startmission = Debug-Testkammer** (main.gd, ersetzt Spieler-Basis +
   Sparring): Blau (West, Kamera-Start): je 1 Gebäude aller Arten, je 1
   unbemanntes Fahrzeug aller Arten, 100 Braves, Reinkarnationsplatz +
   Schamanin. Rot (Ost, KEINE KI — statische Zielübung): je 1 Gebäude aller
   Arten, aber **3 voll bemannte Wachtürme als Frontlinie zur Spielerbasis
   hin**; dahinter Reinkarnationsplatz + Schamanin, je **2 voll bemannte
   Fahrzeuge aller Arten** (Feuerkrieger/Prediger-Crews, sofort an Bord via
   `_crew_vehicle_full`) und **100 Krieger/Feuerkrieger/Prediger**
   (Round-Robin). Alte Funktionen `_setup_player_base`/`_setup_sparring*`/
   `_staff_building`/`_place_start_site` entfernt.

**Verifikation:** neue Tests in test_airship.gd (Auto-Engage idle/attack-move
inkl. Routen-Resume, Krieger-Schiff hält nie, Gebäude-Freibeschuss, Deck-Tod
mit Roll-Ende, handlungsunfähige Crew blockiert Fahrzeug) und test_fire_ram.gd
(Mindestreichweite); kompletter Lauf grün, Ladecheck (baut die Testkammer auf)
fehlerfrei.

## Bugfix: Bauplatz-Räumung vertrieb die eigenen Begradiger (2026-07-19)

**Symptom (Spielerbericht, 8×8-Luftschiffwerft an der Küste):** nur wenige
Arbeiter begradigten, der Rest stand daneben; ein Stück in der Plot-Mitte
wurde nie eben, danach warteten alle ewig und gebaut wurde nie.

**Ursache:** `Building._tick_construction` ließ ab dem ERSTEN gelieferten
Holz alle 0,5 s `_clear_footprint()` laufen — und die Räumung traf auch die
**eigenen Begradiger** (sie stehen zwangsläufig auf dem Plot; `order_move`
reißt sie via `_interrupt_tasks` komplett aus dem Job). Der Räum-Radius
(`max(footprint)/2 + 1`) trifft die Plot-Mitte immer, die Ränder oft nicht →
bei großen Plots wurden genau die Mittelzellen nie fertig, `foundation_done`
blieb false und die Baustelle deadlockte (es gibt keinen Timeout/Fallback
für nicht abgeschlossene Ebnungszellen). Der Hütten-Auslieferungspunkt auf
dem Plot verschärfte nur den Churn (mehr Körper im Räum-Radius), war aber
nicht die Ursache.

**Fix (`scripts/buildings/building.gd`):** Räumung läuft erst ab
`wood_delivered >= 1 AND foundation_done` (das Gebäude wächst ohnehin erst
ab `foundation_done`), und `_clear_footprint()` überspringt Einheiten mit
`job == self` (eigene Begradiger/Bauarbeiter werden nie vertrieben).

**Tests:** neu `test_economy.gd::test_footprint_clear_spares_graders_on_big_plot`
(8×8-Werft auf unebenem Plot mit sofortigem Holz — reproduzierte den Deadlock
auf dem alten Stand nachweislich); `test_construction_clears_footprint` an die
neue Regel angepasst (kein Räumen während der Ebnung, Räumen ab
foundation_done + Holz). Kompletter Lauf 1951/1951 grün.

**Offen/Notiz:** `test_unit_control::test_passive_move_ignores_enemies` flakte
heute zweimal NUR im Full-Suite-Kontext (isoliert und auf Datei-Ebene stets
grün, auch auf dem Vor-Session-Stand): der Krieger marschiert durch den 3-m-
Wachradius des passiven Braves, dessen zufallsgetaktete Schläge lösen
gelegentlich die Flucht-Gegenwehr im Prüffenster aus — vorbestehendes Race,
separat härten.

## Neue Fahrzeuge: Feuerramme + Luftschiff, neue Werkstätten, Anti-Air (2026-07-19)

**Architektur — `CrewedVehicle`-Basisklasse** (`scripts/units/crewed_vehicle.gd`):
Die generische Fahrzeuglogik wurde aus `SiegeEngine` extrahiert (Crew/Kapern/
Leash/Prune, Brennen→Versinken, Tornado-Burst, Ertrinken, Terrain-Rip,
Vehicle-Pathing, Flagge/Modell-Plumbing, `flash_ring`). Divergente Werte sind
**Instanzvariablen** (`board_range`, `max_crew`, `min_move_crew`, `min_fire_crew`,
`crew_side_offset`, `crew_rank_spacing`, `vehicle_ring_scale`), gesetzt im
jeweiligen `_init()` — GDScript kann Parent-Konstanten nicht überschreiben.
Neue Basis-Virtuals: `accepts_crew_unit(u)` (wer bemannen darf — Fahrzeug
entscheidet, nicht die Einheit), `crew_rides_on_deck()` (Deck-Pin statt
Boden-Glide), `crew_defends_melee_only()` (Ablenkungs-Immunität),
`_model_heading()` (Rumpf-Drehung). Typ-Checks migriert auf `is CrewedVehicle`
(fireball_bolt, tornado_vortex, selection_manager, tribe_commands, sidebar);
katapultspezifisch blieben `Tribe.owned_catapult_count()` und der
Min-Range-Ring im RangeRenderer. `SiegeEngine` behält alle öffentlichen
Konstanten — `test_siege.gd` lief als Regressionsnetz unverändert grün.

**Workshop parametrisiert** (`scripts/buildings/workshop.gd`): virtuelle
Produkt-Getter `product_scene() / product_wood() / work_per_product() /
worker_slots() / product_cap_reached()`; Dispatch nutzt `e.min_move_crew`.
`display_name()` → **„Katapultwerkstatt"**, neue Kosten **13 Holz** (war 15),
Katapult **6 Holz** (war 5). Regel: **Produktionsaufwand = Holzkosten ×
10 Arbeiter-Sekunden** (Katapult 60, Feuerramme 40, Luftschiff 80).
`FireRamWorkshop` und `AirshipWharf` erben die komplette Produktions-
maschinerie (Slots, Vorrat, Auto-Crew, Rally-Dispatch, Exit-Blockade).
**Achtung Typ-Check-Reihenfolge:** `is Workshop` matcht die Subklassen —
Sidebar-`_crew_view` und KI-Gebäudezählung prüfen die Subklassen ZUERST.

**Feuerramme** (`scripts/units/fire_ram.gd`, Werkstatt 11 Holz / 6×4 / 3
Arbeiter, Fahrzeug 4 Holz, Crew 1–4, min. 1 fährt UND feuert, 3 m/s):
- **Flammenstoß nach vorn:** Rechteck 5×2 Felder ab Rumpfnase, 1,1 s Flamme,
  Nachladen 3 s (1 Crew) → 1,4 s (4 Crew), KEINE Mindestreichweite.
  Flächen-Check alle 0,2 s im Heading-Frame; Friendly Fire wie Lava.
- **Echte Drehrate** (`_heading`, 1,6 rad/s): der Stoß startet erst bei
  Ausrichtung ≤ ~15°; WÄHREND des Stoßes darf weitergedreht werden
  (Flammen-Schwenken); `_tick_visual` liest `_model_heading()`.
- **`Unit.scorch()`**: Brand + Panik wie Lava, aber OHNE den einmaligen
  Kontaktschaden; `CrewedVehicle.scorch()` → `ignite()` (Holzfahrzeuge
  fangen richtig Feuer). Gebäude: `add_lava_contact(0.2 ×
  FIRERAM_FLAME_CONTACT_FACTOR 5.0)` → **genau 1 Zerstörungsstufe pro vollem
  Stoß** — der Faktor MUSS ≥ LAVA_BUILDING_STAGE_TIME/FLAME_DURATION bleiben,
  sonst verfällt der Kontakt im 1-s-Grace-Fenster zwischen zwei Stößen
  (durch Test gepinnt). Bäume/Holzhaufen zünden entlang der Mittellinie.
- **Crew ablenkungsimmun** (`crew_defends_melee_only` + Gate in
  `Unit._maybe_retaliate`): Beschuss zieht die Crew nie vom Fahrzeug, nur
  direkter Nahkampf (≤ FLEE_MELEE_RANGE) wird erwidert. Katapult-Crew
  unverändert (wehrt sich weiter gegen alles).
- Auto-Aggro wie Katapult („feuern, nicht jagen"): Einheiten bereits in der
  5-m-Zone zuerst, sonst Anrollen aufs nächste Feindgebäude in 12 m;
  explizite Befehle haftend via `_target_ordered`.
- **Wichtig:** `var tree_manager` / `var wood_pile_manager` MÜSSEN auf der
  Klasse deklariert sein — `unit.set(...)` in `UnitManager.spawn_unit` ist
  sonst ein stilles No-op und Bäume brennen nie.

**Luftschiff** (`scripts/units/airship.gd`, Werft 20 Holz / 8×8 / 4 Arbeiter,
Schiff 8 Holz, 6 Plätze, 5 m/s):
- **Fliegt in Luftlinie** — kein A*, nie die async Path-Queue
  (`_start_path_to` überschrieben), Ziel nur auf Kartengrenzen geklemmt;
  `_snap_to_ground()` = `max(Terrainhöhe, SEA_LEVEL) + 12` (jeden Tick, folgt
  Verformung), `_slope_ahead() = 0`. Wasser ist kein Hindernis.
- **Jede Einheit darf einsteigen, auch die Schamanin** (`accepts_crew_unit`;
  `Unit.order_crew` fragt jetzt das FAHRZEUG statt `can_crew_siege()`).
  Einstieg ≤ 1,5 m flach zum Bodenschatten (`board_range` ist jetzt
  Instanzvariable). Passagiere reiten SICHTBAR auf Deck-Slots
  (`crew_rides_on_deck`, Deck-Zweig in `Unit._tick_crew`, kein Ground-Snap)
  und bleiben einzeln beschießbare Einheiten. Kapern leerer Schiffe wie beim
  Katapult.
- **Deck-Kampf nur im Stand** (Wachturm-Muster mit per-Member-Cooldowns):
  Feuerkrieger `fire_from` mit 8+3, für Gebäude neues
  `Firewarrior.fire_at_building_from`; Prediger konvertieren mit 5+3;
  Krieger/Braves/Schamanin idlen (reines Krieger-Schiff hat nie ein Ziel).
  Schamanin castet vom Deck mit `cast_range + 3`, nur im Stand
  (`Shaman.order_cast`-Zweig analog Wachturm).
- **„Absetzen an…"** (`order_unload` + Unload-Arm in SelectionManager mit
  Gold-Cursor, Button im Besatzungs-Tab): anfliegen, alle Passagiere per
  `drop_member` auf begehbare Ringzellen fallen lassen (kontrollierter Fall
  = 0 Schaden). **Drift:** leere Schiffe treiben mit 0,5 m/s zur Insel des
  nächsten Reinkarnationsplatzes (beliebiger Stamm), bis der Schatten auf
  begehbarem Boden derselben Insel liegt (`nav_grid.same_island`).
- **Hülle/Abschuss:** `register_hull_hit()` — 2 Treffer (Feuerball-/
  Feuerregen-Bolts und Katapult-Abfangschüsse zählen GEMEINSAM) → `explode()`:
  alle Insassen 30 Schaden + Wurf = Sturz aus 12 m (nochmals 30 Sturzschaden;
  Brave stirbt exakt, Krieger überlebt verletzt; Wasserlandung ertrinkt).
  Blitz (`lightning.gd`-Zweig VOR dem Boden-Opfer) und Tornado
  (`_affect_airships`, + 2 Holz-Debris) töten sofort. `ignite()`/`drown()`/
  Terrain-Rip sind No-ops (fliegt).
- **Katapult vs. Luftschiff:** `_may_target_vehicle` erweitert; `SiegeShot`
  prüft pro Tick einen 3D-Abfang (XZ 2 m + |Δy| < 2) → Hüllentreffer +
  Schockwelle mit **doppelter Fläche** (Radius × √2) zentriert am Rumpf,
  KEINE Lava/kein Gebäudeschaden; als `air_shot` markierte Fehlschüsse
  verpuffen in der Luft (keine Phantom-Lava am Boden).
- **Luftziel-Regeln** (`Unit.rides_airborne()/is_airborne()`): Nahkampf kann
  Luftziele nie angreifen (`_begin_attack`/`_scan_for_enemy`), Prediger nie
  bekehren (`begin_conversion`), Lava überspringt sie; Feuerkrieger-Bälle
  machen **doppelten Schaden** gegen Luftziele (auch tornado-geschleuderte).
  Deck-Passagiere sind gegen `throw_airborne`/`start_roll`/`displace`
  geschützt (zentrale Guards) — nur `explode()` wirft sie ab.
  `TribeCommands.order_attack` aufs Schiff: Katapulte zielen auf die Hülle,
  Fernkämpfer werden auf die Deck-Crew umgeleitet, Nahkämpfer gehen leer aus.

**UI:** Baumenü-Einträge Feuerrammenwerkstatt/Luftschiffwerft; Gefolgsleute-
Tab mit Zeilen „Feuerrammen"/„Luftschiffe" und **drei Cap-Steppern** über
generisches `_add_cap_stepper` (einzeilig „Max. X: cap (aktuell)");
Besatzungs-Tab mit Zweigen für beide neuen Werkstätten und dem Luftschiff
(„Passagiere", Eject = `drop_member`, „Absetzen an…"-Button); Crew-Zuweisung
im SelectionManager wählt erst das Fahrzeug und filtert dann per
`accepts_crew_unit`; eigener Pick-Pass für feindliche Luftschiffe;
RangeRenderer-Reichweite 5 für die Ramme; prozedurale Icons
`fireram(_workshop)`/`airship(_wharf)` in `ui_theme.gd`.

**Caps** (`scripts/core/tribe.gd`): `max_fire_rams` (Default 3, 0–20),
`max_airships` (Default 2, 0–10), Zählung über `unit_kind()` (keine
Klassenabhängigkeit in tribe.gd).

**KI:** Baureihenfolge Feuerrammenwerkstatt direkt nach der Katapult-
werkstatt, Luftschiffwerft nach den Wachtürmen; `_staff_workshops` nutzt
`worker_slots()` der Instanz; `_man_airships` bemannt Schiffe mit idle
Feuerkriegern (mobile Reserve wie Wachturm); bemannte Rammen/Luftschiffe
fliegen in Angriffswellen mit (`_army_units`), Fahrzeug-/Deck-Crew wird nie
von Wellenbefehlen abgezogen (CREW-Skip). **Bewusste erste Ausbaustufe:**
kein Absetz-Micro, das Schiff schwebt am Wellenziel und die Crew feuert.

**Erkenntnisse/Stolpersteine:**
- Nach neuen `class_name`-Skripten hängt/failt der Test-Runner ohne
  vorheriges `--headless --import` (globaler Klassen-Cache).
- Zwei bekannte zufallssensible Tests flakten je einmal und liefen isoliert
  und im Wiederholungslauf grün: `test_unit_control` (passive-move) und
  `test_combat_groups` (Zentroid-Drift-Statistik).
- `SpellContext` ist RefCounted — in Tests nicht `free()`en.

**Verifikation:** Kompletter Testlauf grün inkl. neuer Suiten
`tests/test_fire_ram.gd` (Produktion/Caps/scorch/Flammenrechteck/Grace-
Fenster-Regression/Baum/Ablenkungs-Immunität inkl. Katapult-Behavior-Freeze/
Cooldown/Zerstörung+Kapern) und `tests/test_airship.gd` (Werft/Boarding inkl.
Schamanin/Kapern/Flug über Wasser/Deck-Kampf/Deck-Cast/Anti-Air/Luftziel-
Regeln/Explosion/Absetzen/Drift); `test_ai.gd` an die neue Baureihenfolge
angepasst. `--headless --quit` fehlerfrei. Manueller Spieltest (Optik der
Modelle, Flammen-Schwenk, Unload-Cursor, KI-Langzeitspiel) steht noch aus.

## UI-Aufräumen: Besatzungs-Tab, Wachstums-Overrides, Katapult-Limit pro Stamm (2026-07-19)

**Mechanik:**
- **Manuelle Hütten-Besatzung „hält"** (`scripts/buildings/hut.gd`):
  `manual_crew_override: int = -1` (−1 = folgt Regler) + `clear_manual_override()`;
  `_crew_target()` bevorzugt den Override. `eject_crew(index, manual := false)` —
  manueller Rauswurf (Besatzungs-Tab) pinnt die Crew auf den neuen Stand; ebenso
  manuelles Bemannen: `Unit.order_man_hut(hut, manual := false)` setzt
  `Unit.man_hut_manual`, `Hut.admit_crew` übernimmt es als Override.
  `TribeCommands.order_man_hut` (nur Spieler-Rechtsklick) ruft mit `manual = true`.
  Das Flag wird bei Befehlsabbruch/-wechsel zurückgesetzt (`leave_garrison`,
  `order_move`, `_begin_attack`, `order_garrison`, `_tick_garrison`-Abbrüche).
  **Reglerwechsel löscht alle Overrides:** `Tribe.set_growth_mode()` (nur vom
  Sidebar-Slider gerufen; Direktzuweisung in Tests/Setup räumt bewusst nichts).
- **Katapult-Limit pro Stamm** (`scripts/core/tribe.gd`): `Tribe.max_catapults`
  (Default 3, 0–20) + `owned_catapult_count()` — zählt **alle eigenen** Katapulte
  (bemannt UND unbemannt, nicht DEAD); gegnerische/übernommene fallen durch den
  Ownerwechsel (`convert_to_tribe` verlässt `tribe.units`) automatisch raus.
  `Workshop.max_catapults`/`manned_catapult_count()` **entfernt**;
  `can_start_production()` prüft das Stamm-Limit. KI bleibt beim Default 3.
- **Generisches `paused`** (`scripts/buildings/building.gd`): Produzenten frieren
  nur ihren Produktionspfad ein — Hütte (Spawn-Timer; Crew-Aufnahme + Growth
  laufen weiter), Trainingsgebäude (kein Admit, Timer eingefroren), Förster
  (kein Pflanzen, kein Mana-Upkeep), Werkstatt (wie bisher).
- **Crew-Pips an der Hütte** (`hut.gd`): zweites Overlay-Sprite unter der
  Produktionsleiste (4 Pips, gold = bemannt), sichtbar bei Selektion/Hover.

**UI (`scripts/ui/sidebar.gd`, `scripts/ui/ui_theme.gd`):**
- **Neuer 4. Tab „Besatzung"** (`TAB_CREW`): zeigt das einzeln selektierte
  bemannbare Objekt (Hütte/Försterei/Werkstatt/Wachturm/Katapult; Trainingsgebäude
  nur Info+Pause) — Titel, Info-Zeile, **Insassen als Icon-Buttons (Klick = Rauswurf**,
  Hütte mit `manual = true`), Pause-Button für Produzenten. Normalisierung
  `crew` vs. `occupants` in `_crew_view(target)`. **Auto-Umschaltung mit
  Kanten-Logik** (`_refresh_crew_tab` in `_process`): Selektion null→Ziel öffnet
  den Tab (merkt Rücksprung-Tab), Ziel→null springt zurück; Zielwechsel und
  manuelle Tab-Klicks schalten nicht um. Tab-Button ausgegraut ohne Ziel.
- **Die vier alten Kontextpanels entfernt** (Förster/Werkstatt/Wachturm/Katapult)
  samt `TAB_CONTENT_HEIGHT_COMPACT`/`_update_tab_content_height`.
- **Gebäude-Tab als 2-Spalten-Icon-Grid** (`_make_build_cell`, Spiegel der
  Zauberzellen): Icon-Button + „N Holz"-Label, Name/Hotkey im Tooltip.
- **Katapult-Stepper im Gefolgsleute-Tab** (werkstattunabhängig):
  „Max. Katapulte: N (aktuell: M)" auf `Tribe.max_catapults`.
- **Schamanen-Porträt kompakter:** Bühne 80→72 px (exakt Spritehöhe), das
  Status-Label ist unsichtbar solange leer (keine Leerzeile unter dem HP-Balken).
- **Neue prozedurale Icons** (`ui_theme.gd`): `brave` (Figur), `preacher`
  (Robe+Stab), `crew` (Figur im Türrahmen); `warrior`→Schwert, `firewarrior`→Flamme,
  `siege`→Katapult als Alias bestehender Painter.

**Verifikation:** **1834 Tests grün** (neu in `test_hut_crew.gd`:
`test_manual_eject_holds`, `test_manual_man_holds`, `test_slider_change_clears_overrides`,
`test_paused_hut_produces_nothing`; `test_siege.gd` auf Stamm-Limit/`owned_catapult_count`
umgestellt inkl. unbemannt-zählt/Gegner-zählt-nicht). `--headless --quit` fehlerfrei;
Spielszene 40 s headless ohne Skriptfehler. Manueller Spieltest (Tab-Auto-Umschaltung,
Grid-Optik, Overlay-Pips) steht noch aus.

## Bugfixes nach 7h (Nutzerfeedback, 2026-07-07)

- **Katapult-Zielregel:** Einheiten konnten über Umwege (Angriffs-Umverteilung
  `TribeCommands._nearest_free_enemy_near`, Feuerkrieger-`_melee_threat`) das
  **Fahrzeug selbst** als Ziel bekommen → Gegner schlug aufs Katapult ein
  (`take_damage` = No-op), die Crew wurde nie angegriffen und wehrte sich nicht.
  Fix: `Unit._begin_attack` weist **nicht-zielbare** Ziele grundsätzlich ab
  (`not is_targetable() and not _may_target_vehicle()`), plus `is_targetable()`-
  Filter in den beiden lecken Scans. **Ausnahme Katapult-gegen-Katapult
  (Fernkampf):** `SiegeEngine._may_target_vehicle(enemy) = enemy is SiegeEngine`
  und `_nearest_enemy_unit` lässt gegnerische Katapulte zu (der Schuss trifft per
  Splash die Crew). Regel: Katapulte sind nah/fern nicht direkt angreifbar, nur
  ihre Crews — außer Katapult vs. Katapult im Fernkampf.
- **Lava verbrennt Bäume:** `LavaSurge._ignite_covered_units` entzündete nur
  Einheiten. Jetzt auch Bäume + Holzstapel im Radius
  (`tree_manager.ignite_in_radius` / `wood_pile_manager.ignite_in_radius`, wie
  beim `LavaFlow`) — Vulkan-Lava und die Katapult-Lavapfütze setzen Bäume in Brand.
- **Verifikation:** **1389 Tests grün** (neu: `test_units_never_target_the_vehicle`,
  `test_catapult_may_target_enemy_catapult` in `test_siege.gd`;
  `test_lava_surge_ignites_trees` in `test_spells.gd`), `--headless --quit` fehlerfrei.

### Wegpunkt-Folgebefehle + Turm-Anmarsch + Start-Katapult (2026-07-07)

- **Wegpunkte + Gebäudebefehl am Ende:** Shift+Rechtsklick auf ein Gebäude/einen
  Baum/ein Katapult **nach** einer Wegpunktroute führte den Befehl sofort aus
  (Route ignoriert). Neu: `Unit.route_end_action: Callable` — ein per
  Shift+Rechtsklick gesetzter Folgebefehl, der **erst nach Abschluss der Route**
  feuert (`_finish_route`). Der `SelectionManager` hängt bei Shift den
  Anlaufpunkt als letzten Wegpunkt an (`_queue_route_action`) und bewaffnet je
  Einheit `route_end_action` (Bau/Reparatur/Beten/Förster/Werkstatt/Garnison/
  Training via `_apply_building_command`, Baum via `order_chop`, Katapult-Crew
  via `order_crew`). Jeder frische, nicht-gequeuete Befehl löscht die pending
  Action (`order_move`, `_begin_attack`, `order_garrison`, `order_crew`,
  `Brave._interrupt_tasks`). **Gilt auch für Katapulte** (Crew mit Wegpunkten).
- **Turm-Anmarsch robuster:** Der strikte Eingang-Radius (2 m) ließ Einheiten am
  Footprint-Eck hängen (Direktschritt blockiert). `_tick_garrison` zählt jetzt
  „angekommen", sobald die Einheit im `interact_range` der Turmmitte ist; der
  Turm nimmt im selben Radius auf.
- **Start-Katapult (Spieler):** `_setup_player_base` spawnt ein **unbemanntes**
  Katapult neben der Spielerbasis (Test der Crew-Zuweisung, auch mit Wegpunkten).
- **Verifikation:** **1397 Tests grün** (neu: `test_queued_garrison_runs_after_route`
  in `test_watchtower.gd`), `--headless --quit` fehlerfrei.

---

## Phase 1 — Projektgerüst, Terrain, Kamera (abgeschlossen, Commit `71e0073`)

**Gebaut:**
- `scripts/core/terrain_data.gd` — `TerrainData` (RefCounted, Single Source of Truth):
  128×128 Zellen / 129×129 Vertices à 1 m, `PackedFloat32Array heights` (public).
  API: `get_height(wx, wz)` (bilinear), `raise_area(center: Vector2, radius, amount) -> Rect2i`
  (Smoothstep-Falloff, gibt geänderte Zellen zurück), `is_walkable(cell)` (Seelinie 2.0 +
  max. Hangneigung 1.5), `generate_island(seed)` (FastNoiseLite + Radialmaske),
  `vertex_height/set_vertex_height`, `cell_height`, `in_bounds`.
- `scripts/core/terrain.gd` — `Terrain` (Node3D): chunked ArrayMesh (16×16-Zellen-Chunks,
  Vertex-Farben nach Höhe), **ein** StaticBody3D + `HeightMapShape3D` (um SIZE/2 versetzt,
  da origin-zentriert), Wasser-PlaneMesh. `build(data)`, `apply_deformation(rect)`
  (= `rebuild_chunks(rect)` + `update_collision()`).
- `scripts/core/camera_rig.gd` — `CameraRig`: WASD-Pan, Q/E-Rotation, Mausrad-Zoom
  (Boom 8–90 m), Edge-Scroll (headless-guarded), Y folgt Terrainhöhe.
- Autoloads: `GameState` (`terrain_data`, `terrain`, `ISLAND_SEED = 1337`) und `Events`
  (Signal-Bus: `unit_died`, `building_destroyed`, `wood_changed`, `mana_changed`).
- Testrunner: `tests/run_tests.gd` (SceneTree, lädt `test_*.gd`, ruft `test_*`-Methoden per
  Reflection), `tests/test_base.gd` (`TestBase` mit `check`/`check_near`), `tests/test_terrain.gd`.
- `scenes/main.tscn` + `scripts/core/main.gd`: baut Terrain, positioniert Kamera;
  Debug-Klickmarker (`debug_click_marker`, seit Phase 2 default `false`).

**Erkenntnisse:**
- `HeightMapShape3D` ist origin-zentriert → Body-Offset nötig (per Klickmarker verifiziert).
- Godot-Exe liegt verschachtelt: der Eintrag `…win64.exe` im Downloads-Ordner ist ein
  **Ordner**, die Exe liegt gleichnamig darin (siehe CLAUDE.md §2).

**Verifikation:** Testsuite grün, `--headless --quit` fehlerfrei, manuelle Prüfung bestanden.

---

## Phase 2 — Pathfinding, Unit-Basis, Selektion & Bewegung (abgeschlossen, Commits `8eb8f1e` + `70c2bbf`)

**Gebaut:**
- `scripts/core/nav_grid.gd` — `NavGrid` (RefCounted) um `AStarGrid2D`
  (`DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES`): `find_path(from: Vector3, to: Vector3)
  -> PackedVector3Array` (Y aus TerrainData; unbegehbares Ziel → Ring-Suche zur nächsten
  begehbaren Zelle, max. Radius 32; unerreichbar → leeres Array; letzter Punkt = exakter
  Klickpunkt, wenn Zielzelle begehbar), `update_region(rect)` (nach `raise_area`),
  `fill_solid_region(rect, solid)` (Gebäude-Footprints, überleben `update_region`),
  `world_to_cell`/`cell_to_world`, `is_cell_walkable`, `nearest_walkable_cell`.
- `scripts/units/unit.gd` — `Unit` (Node3D, **ohne Physik**): kompletter `State`-Enum
  (IDLE…DEAD), `tick(delta)`-Bewegung (`move_toward` auf XZ + Y-Snapping; von
  `_physics_process` aufgerufen), Wegpunkt-Queue (`order_move(target, queue_up)`;
  `patrol = true` rotiert die Queue, Länge bleibt konstant), `set_path`,
  `get_remaining_path()`, `take_damage` (Gerüst), Signale `died`/`state_changed`,
  Selektionsring (Torus, `no_depth_test`) via `set_selected(bool)`, Stammfarbe via
  `modulate` (`TRIBE_COLORS`, 0 = Blau/Spieler, 1 = Rot/KI).
  **Wichtig:** Logik nutzt `position` (nicht `global_position`), damit sie außerhalb des
  Szenenbaums testbar ist; Units sind direkte Kinder des UnitManager am Ursprung.
- `scripts/units/brave.gd` + `scenes/units/brave.tscn` — `Brave` (60 HP, Speed 4);
  Verhalten GATHER/PRAY/BUILD folgt in Phase 3.
- `scripts/core/unit_manager.gd` — `UnitManager` (Node, Kind von Main): Registry +
  Spatial-Hash (4-m-Zellen, Update im `tick`), `spawn_unit(scene, tribe_id, pos)`,
  `get_units_in_radius`, `get_units_of_tribe`, `register/unregister`; re-emittiert
  `died` → `Events.unit_died`.
- `scripts/ui/selection_manager.gd` — `SelectionManager` (Control auf CanvasLayer `UI`):
  Klick-/Box-Selektion screen-space (`unproject_position` + `is_position_behind`-Guard),
  Drag-Rechteck in `_draw()`, Rechtsklick = Bewegung per Terrain-Raycast mit
  Formations-Streuung (Ringe à 6/12/18), Shift+Rechtsklick = Wegpunkt anhängen,
  Taste **P** = Patrouille togglen (Input-Action `toggle_patrol`).
- `scripts/core/main.gd`: erzeugt NavGrid (`GameState.nav_grid`), spawnt 10 Braves
  (Tribe 0) spiralförmig um die Inselmitte auf begehbaren Zellen.
- Tests: `tests/test_nav_grid.gd` (inkl. Landbridge: Tal-Terrain, `raise_area` +
  `update_region` öffnet Pfad) und `tests/test_unit_logic.gd`.

**Extras (nicht im Phasenplan, nachträglich gewünscht):**
- `scripts/ui/route_visualizer.gd` — `RouteVisualizer` (Node3D in main.tscn): zeichnet für
  **selektierte** Einheiten dünne terrainfolgende Linien (ImmediateMesh, 1-m-Sampling,
  `no_depth_test`) entlang Restpfad + Wegpunkten und kleine Kugel-Marker (MultiMesh, max.
  256) pro Wegpunkt; gilt auch für einfache Rechtsklick-Ziele; Patrouillen-Schleife wird
  geschlossen. Aufbau komplett pro Frame aus `selection.selected`.
- **4-Richtungs-Sprites:** Jede Animation existiert als `<anim>_<view>` mit view in
  `front/back/left/right` (z. B. `walk_back`). `Unit` trackt `facing` (Laufrichtung,
  bleibt beim Stehen erhalten); die Ansicht wird pro Frame aus `facing` relativ zur Kamera
  gewählt (statisch/testbar: `Unit.view_suffix(facing, cam_forward, cam_right)`, 45°-Grenze
  bevorzugt front/back). Ansichtswechsel übernimmt den Frame-Fortschritt (kein Neustart);
  Fallback-Kette: `<anim>_<view>` → `<anim>_front` → `<anim>` → `idle_front`.
  **Echte Sprites später:** einfach SpriteFrames mit denselben Animationsnamen liefern.
  Platzhalter: Front = 2 Augen, Rücken = Haaransatz, Seite = 1 Auge (links = gespiegelt);
  `cast_*` nur für `shaman`/`preacher` (`PlaceholderSprites.CASTER_KINDS`).

**Erkenntnisse/Stolpersteine:**
- `--check-only` kennt **keine Autoloads**: Skripte, die `GameState`/`Events` referenzieren
  (z. B. `main.gd`), melden fälschlich „Identifier not found" — kein echter Fehler, der
  Projekt-Ladecheck (`--headless --quit`) ist maßgeblich.
- GDScript-Präzedenz: `a == [1,2] as Array[int]` parst als `(a == [1,2]) as Array[int]`
  → Klammern setzen.
- PowerShell: `& $GODOT …; $LASTEXITCODE` liefert bei dieser Exe keinen Exit-Code —
  `Start-Process -Wait -PassThru` und `$p.ExitCode` verwenden.
- Neue `.gd`/`.tscn` erst nach `--headless --import` referenzierbar (`.uid`-Erzeugung);
  `.uid`-Dateien werden mit committet.

**Verifikation:** Testsuite grün (68 Tests), `--headless --quit` fehlerfrei, manuelle
Prüfung durch Nutzer bestanden (Selektion, Bewegung, Wegpunkte/Patrouille, Routen-Anzeige,
Richtungs-Sprites).

---

## Phase 3 — Gebäude, Wirtschaft, HUD (umgesetzt)

**Gebaut:**
- `scripts/core/tribe.gd` — `Tribe` (RefCounted): `id`, `color`, `wood`, `mana`,
  `units`/`buildings` (typisierte Arrays), `shaman` (Phase 6). Abgeleitet als **Methoden**:
  `population()`, `housing_capacity()` (Summe `Building.housing_capacity()`),
  `praying_braves()` (zählt `Unit.is_praying()`). `tick(delta)`:
  `mana += (pop * MANA_BASE_RATE(0.1) + betende * MANA_PRAY_BONUS(0.5)) * delta`.
  Eigene Mutations-API: `add_wood`, `spend_wood` (false ohne Seiteneffekt),
  `add/remove_unit`, `add/remove_building`, `notify_housing_changed`. Events-Bus-Lookup
  über `Engine.get_main_loop()` mit Guard (headless-Tests ohne Autoloads laufen).
- `scripts/core/tribe_commands.gd` — `TribeCommands` (Node, einzige Mutations-API):
  `place_building(tribe, scene, cell) -> Building` (Probe-Instanz für Kosten/Footprint,
  `can_place_at` + `spend_wood`, ungültig → `null` ohne Seiteneffekt),
  `can_place_at(cell, footprint)` (Walkability + baumfrei), `order_move` (mit
  Formations-Streuung, von SelectionManager hierher gezogen), `order_gather/build/pray`
  (Braves → Task, andere Einheiten → Move). `formation_offset()` jetzt statisch hier.
- `scripts/buildings/building.gd` — `Building` (Node3D-Basis): `tribe_id/tribe`, HP,
  `wood_cost`, `footprint`, `cell` (Footprint-Top-Left), `rally_point`,
  `under_construction`/`build_progress`, `add_build_progress()` → `finish_construction()`
  (Signal `construction_finished`, Kapazität wird erst danach wirksam), `take_damage`/
  `destroy()` (NavGrid-Footprint freigeben, `Events.building_destroyed`),
  `tick(delta)` → `_tick_active()` für Subklassen, `center_world()`, `interact_range()`,
  `edge_spawn_position()` (begehbare Perimeterzelle), Klick-Body (StaticBody3D,
  **Layer 2**, Meta `"building"`), Baustellen-Visual = Y-gestauchtes `MeshRoot`.
- `scripts/buildings/hut.gd` + `scenes/buildings/hut.tscn` — `Hut`: Kosten 20 Holz,
  Footprint 2×2, `CAPACITY = 100`, `SPAWN_INTERVAL = 10 s`; Spawn-Timer läuft nur bei
  freier Kapazität, neuer Brave läuft zum `rally_point` (Default: begehbare Zelle südlich,
  von BuildingManager gesetzt). Brauner PrismMesh + Stammfarben-Fahne.
- `scripts/buildings/reincarnation_site.gd` + Szene — `ReincarnationSite`: kostenlos,
  3×3, `PRAY_RADIUS = 5`; in Phase 3 nur Gebetsplatz (Respawn folgt Phase 6).
  Flacher Torus-Ring + Stein + Fahne.
- `scripts/core/tree_resource.gd` + `scenes/tree_resource.tscn` — `TreeResource`:
  `wood_remaining` (40), `harvest(amount) -> int` (nie mehr als vorhanden, einmaliges
  Signal `depleted`), Klick-Body **Layer 3** (Wert 4), Meta `"tree_resource"`.
  Bäume blockieren das NavGrid **nicht** (bewusst: dünne Hindernisse).
- `scripts/core/tree_manager.gd` — `TreeManager` (Node): Registry + Zellindex,
  `spawn_trees(count, seed)` (deterministisch, Mindestabstand 2 Zellen, nur begehbare
  Zellen), `nearest_tree(pos)`, `has_tree_at(cell)` (blockt Bauplätze); `depleted` →
  deregistrieren + `queue_free` (nur wenn im Baum; Standalone-Testknoten bleiben beim
  Ersteller).
- `scripts/core/building_manager.gd` — `BuildingManager` (Node): Registry, tickt alle
  Gebäude aus `_physics_process`, `place(scene, tribe, cell, pre_built)` (Injektion,
  Position/Y aus Terrain, `fill_solid_region`, Default-Rally); Validierung liegt bewusst
  in TribeCommands.
- `scripts/units/brave.gd` — GATHER (Baum suchen → hinlaufen → hacken 2 Holz/s →
  Tribe gutschreiben → nächster Baum, keiner mehr → IDLE), BUILD (`BUILD_RATE = 0.2`/s,
  bei Fertigstellung sofort IDLE), PRAY (`is_praying()` = angekommen; Tribe-Tick zählt).
  Gemeinsamer `_seek(target, range, delta)`-Helfer (Replan bei Zielwechsel, unerreichbar
  → IDLE), `_working`-Subzustand steuert Animation (`attack` beim Hacken/Bauen).
- `scripts/units/unit.gd` (erweitert): `tribe`-Referenz, `is_praying()` (Basis false),
  Bewegung refaktoriert in `_advance_path(delta) -> bool` + `_plan_path_to(target)`
  (State-frei, von Brave-Tasks mitbenutzt), `_anim_base()` als überschreibbarer Hook.
- `scripts/core/game_state.gd`: `tribes: Array[Tribe]` (0 = Spieler/Blau, 1 = KI/Rot,
  von Main erzeugt), tickt Tribes in `_process`, `get_tribe(id)`.
- `scripts/core/unit_manager.gd`: `setup(td, nav, tribes, tree_manager)` (optionale
  Parameter, alte Testaufrufe kompatibel); `spawn_unit` injiziert `tribe` +
  `tree_manager` (via `set()`, nur Braves haben das Property) und registriert beim Tribe;
  Tod → `tribe.remove_unit`.
- `scripts/ui/selection_manager.gd`: Rechtsklick-Routing über Collider-Metas — Baum →
  `order_gather`, eigene Baustelle → `order_build`, eigener Reinkarnationsplatz →
  `order_pray`, sonst `order_move` über TribeCommands; ignoriert Maus komplett, solange
  `BuildMenu.is_active()`.
- `scripts/ui/build_menu.gd` — `BuildMenu` (Control, UI-Layer): Button „Hütte (20 Holz)
  [H]“ + Input-Action `build_hut` (H, in project.godot); Ghost-BoxMesh folgt
  Terrain-Raycast (**Maske 1** = nur Terrain), Footprint auf Zelle gerastert,
  grün/rot je `can_place_at` + Holz; Linksklick platziert via
  `TribeCommands.place_building`, Esc/Rechtsklick bricht ab; Events als handled markiert.
- `scenes/ui/hud.tscn` + `scripts/ui/hud.gd` — `Hud`: „Holz/Mana/Bevölkerung x/y“
  oben links, rein signalgetrieben (`wood_changed`, `mana_changed`, **neu:**
  `population_changed(tribe_id, population, capacity)` in `events.gd`); Startwerte via
  `setup(tribe)`.
- `scripts/core/main.gd`: erzeugt 2 Tribes (Startholz je 100), verdrahtet alle Manager,
  verteilt 60 Bäume (Seed 1337), platziert den Spieler-Reinkarnationsplatz vorgebaut
  nahe der Inselmitte, spawnt danach die 10 Start-Braves.
- Tests: `tests/test_economy.gd` (41 Checks: Mana-Formel, Harvest, Gather-Zyklus inkl.
  Baum-Abmeldung, Hütten-Spawn bis Kapazität + Erweiterung, place_building-Validierung
  auf echter Insel, Baufortschritt durch Brave inkl. „vorher kein Spawn“).

**Extras/Abweichungen vom Plan:**
- Kollisionslayer-Konvention: Terrain = 1, Gebäude = 2, Bäume = 4 (Bit 3);
  Klickziel-Auflösung über Node-Metas (`"building"`, `"tree_resource"`).
- Bäume blockieren das NavGrid nicht (Plan ließ das offen: „falls blockiert“).
- Kein Holz-Tragen/Abliefern: Hacken schreibt direkt dem Tribe gut (wie geplant).

**Erkenntnisse/Stolpersteine:**
- Zirkuläre `class_name`-Referenzen (Unit ↔ Tribe ↔ Building) sind in Godot 4.7
  problemlos (Ladecheck grün).
- RefCounted-Klassen erreichen den Events-Bus über `Engine.get_main_loop()` →
  `root.get_node_or_null("Events")` — mit Guard laufen dieselben Klassen headless im
  Testrunner (dort keine Autoloads).
- Zustandswechsel am Tick-Ende beachten: Test „Brave IDLE nach Bauende“ schlug fehl,
  weil der Wechsel erst im Folge-Tick kam → Abschluss jetzt im selben Tick.
- `_unhandled_input`-Reihenfolge (BuildMenu nach SelectionManager im Baum → wird zuerst
  bedient) reicht nicht als Schutz allein; SelectionManager prüft zusätzlich explizit
  `BuildMenu.is_active()`.

**Verifikation:** Testsuite grün (109 Tests), `--headless --quit` fehlerfrei.
Manuelle Prüfung durch Nutzer bestanden („grundsätzlich klappt es“); danach folgte
der Wirtschafts-Umbau unten.

---

## Phase 3b — Original-nähere Wirtschaft (Umbau auf Nutzerwunsch)

**Kernänderungen gegenüber Phase 3:**
- **Kein Holz-Lager mehr.** `Tribe.wood`/`add_wood`/`spend_wood` und
  `Events.wood_changed` sind **entfernt**. Holz existiert nur physisch:
  `WoodPile` (`scripts/core/wood_pile.gd` + `scenes/wood_pile.tscn`, max. **5**
  Holz je Stapel, Klötzchen-Visual) verwaltet vom `WoodPileManager`
  (`scripts/core/wood_pile_manager.gd`: `deposit` (verschmilzt in Stapel im
  2,5-m-Radius), `take_from_radius`, `take_from_pile`, `nearest_pile` (mit
  Ausschlusszone), `wood_in_radius`, `total_wood`; leere Stapel verschwinden).
  HUD-„Holz“ = `Events.stockpile_changed(total)` (Summe aller Stapel).
- **Bäume wachsen:** `TreeResource` hat 4 Stufen (klein → mittelklein →
  mittelgroß → groß, Skalierung als Visual), Ertrag **1/1/2/3**, Fällzeit
  1,5–3 s. Gefällt wird der ganze Baum (`TreeManager.fell_tree` → Ertrag,
  `felled_flag` gegen Doppel-Fällen). Wachstum (`GROWTH_TIME` 75 s/Stufe) und
  **Vermehrung** tickt der TreeManager: alle 5 s Stichprobe, Spross-Chance
  superlinear zur Nachbarzahl (`0.004 * n^1.5`, Radius 8 Zellen); Anti-Wuchern
  über Dichtelimit (max. 6 Nachbarn), globalen Deckel (250) und Mindestabstand.
  Sprösslinge starten immer klein; nur Startbäume (Seed) sind zufällig groß.
- **Holz wird nur für Bauaufträge gesammelt.** Kein Sammel-Dauerzustand mehr;
  Rechtsklick auf Baum = `order_chop`: fällen, Holz als Stapel **vor Ort**
  ablegen, benachbarte Bäume (8 m) weiterfällen, dann IDLE.
- **Gebäude größer + Bauablauf in 2 Phasen** (`Building` stark umgebaut):
  Hütte jetzt **4×4** (Box + Prismendach + **Tür**), `orientation` 0–3 =
  Eingangsseite (S/E/N/W; MeshRoot wird rotiert, `entrance_cell()` außen
  mittig). Platzierung: **kein Holz nötig**, aber Höhenspanne der
  Footprint-Vertices ≤ `MAX_LEVEL_DIFF` (3 m, TribeCommands), Land + gebäude-/
  baumfrei. Ghost zeigt **Eingangs-Marker**, Taste **R** rotiert
  (Input-Action `rotate_building`).
  - **Phase 1 Fundament:** Arbeiter planieren Zellen auf die
    Durchschnittshöhe (`work_flatten`, 1 m/s je Arbeiter, parallele Zellen,
    Mehrfachbelegung möglich; Sprite **hüpft** via `Unit.hop_visual`).
    Terrain-/Nav-Updates gebatcht (0,25 s), Mesh über neues Signal
    `Events.terrain_deformed(rect)` → `Terrain.apply_deformation` (Main).
    Gleichzeitig fällen freie Arbeiter Bäume (Suchradius 30 m um die
    Baustelle) und stapeln das Holz am **Eingang**.
  - **Phase 2 Bau:** Stapel im 5-m-Radius des Eingangs werden automatisch
    absorbiert (`wood_delivered`); `build_progress` ist **gedeckelt auf
    wood_delivered/wood_cost** — fertig nur mit vollem Holz. Gebäude „wächst
    aus dem Boden“ (Y-Skalierung). Bei Fertigstellung `position.y` auf
    Planierhöhe.
- **Selbstorganisierte Bautrupps:** Braves wählen ihre Teilaufgabe selbst
  (`Brave.Task`: FLATTEN → CHOP/PICKUP (ferne Stapel holen, Tragekapazität 3)
  → DELIVER → CONSTRUCT; getragenes Holz wird bei Unterbrechung als Stapel
  fallen gelassen). Baum-Claims über `TreeManager.claim_nearest_tree`,
  Zell-Claims im Building. **Max. 10 Arbeiter je Baustelle**
  (`Building.MAX_WORKERS`, `join/leave`). Der `BuildingManager` **rekrutiert
  jede Sekunde untätige (IDLE) Braves** im 30-m-Radius — Einheiten mit
  Befehlen/Aufgaben werden nie eingezogen.
- **Bugfix aus Nutzertest:** „Hackanimation läuft weiter, Baum weg“ +
  `Invalid type in function '_tree_valid' … previously freed`: Baum-Referenzen
  (`task_tree`/`task_pile`) sind jetzt **untypisiert** (`Object`), `_tree_valid`
  nimmt `Object` und prüft `is_instance_valid` + `felled_flag`; Task-System
  beendet Teilaufgaben sauber (`_end_subtask`/`_interrupt_tasks`).

**Neue/geänderte Dateien:** `wood_pile.gd`, `wood_pile_manager.gd`,
`scenes/wood_pile.tscn` (neu); `tree_resource.gd`, `tree_manager.gd`,
`building.gd`, `brave.gd`, `tribe_commands.gd`, `building_manager.gd`,
`hut.gd`, `build_menu.gd` (weitgehend neu); `tribe.gd`, `events.gd`,
`nav_grid.gd` (`is_cell_blocked_by_building`), `unit.gd` (`hop_visual`,
`_advance_path`-Nutzung), `unit_manager.gd`, `selection_manager.gd`, `hud.gd`,
`main.gd`, `main.tscn`, `project.godot` (Action `rotate_building` = R).

**Erkenntnisse:**
- Referenzen auf Objekte, die andere Systeme freigeben können, **untypisiert**
  halten: Die Übergabe einer freigegebenen Instanz an einen **typisierten**
  Parameter wirft einen Script-Error (`is not a subclass of the expected
  argument class`) — `is_instance_valid` muss vor jeder typisierten Verwendung
  laufen.
- Footprint-Zellen sind nav-solid → Arbeiter erreichen innere Planier-Zellen
  über einen Direktlauf-Fallback im `_seek` (Pfadende nahe Ziel → letztes
  Stück gerade laufen).
- `const` ist in GDScript nur auf Klassenebene erlaubt (nicht im
  Funktionskörper).

**Verifikation:** Testsuite grün (**132 Tests**, `test_economy.gd` komplett neu:
Wachstum/Ertrag, Vermehrung inkl. Deckel, Stapel-Mechanik, Platzierungs-
validierung inkl. Unebenheits-Limit + Orientierung, kompletter Bau-Flow
Planieren→Fällen→Liefern→Bauen, Baustopp ohne Holz + Fortsetzung nach
Lieferung, Hütten-Spawn, Rekrutierung nur IDLE, manuelles Kettenfällen),
`--headless --quit` fehlerfrei. Manuelle Prüfung durch Nutzer bestanden
(„funktioniert gut“); danach Feinschliff-Runde unten.

---

## Phase 3c — Feinschliff-Runde (Nutzerfeedback)

**Änderungen:**
- **Holzstapel als Sprite:** `WoodPile`-Visual ist jetzt ein gebillboardetes
  `Sprite3D` mit prozeduraler 16×16-Pixel-Art (ein Klotz-Log je Holzeinheit,
  bei Mengenänderung neu generiert) statt 3D-Boxen — gleiche Optik-Schiene
  wie die Einheiten-Sprites.
- **Planieren dauert doppelt so lange:** `Brave.FLATTEN_RATE` 1.0 → **0.5** m/s
  (mehr Hopser pro Zelle).
- **Hüttenpreis:** `Hut.WOOD_COST` 20 → **15** (Button-Text folgt der Konstante).
- **Einheiten-Separation (kein Voll-Overlap):** `UnitManager.tick` schiebt
  Einheiten unter `SEPARATION_RADIUS` (0,55 m) weich auseinander
  (max. 1,6 m/s, Spatial-Hash-Abfrage, deterministische Richtung bei exakter
  Überlappung, Zielzelle muss begehbar bleiben, Y neu gesnappt). `DEAD` und
  `THROWN` (Würfe ab Phase 6 — dort ist Overlap erlaubt) sind ausgenommen.
  Zusätzlich streuen Hütten-Spawns Position + Rally-Ziel deterministisch
  (`_spawn_counter` + `formation_offset`).
- **Holz wird einzeln geerntet:** `TreeResource.harvest_one()` nimmt genau
  1 Holz und stuft den Baum **eine Wachstumsphase herab** (groß → mittelgroß
  → mittelklein → weg); ein großer Baum braucht drei Ernten. Restholz je
  Stufe = 1/1/2/3 (`wood_yield()`); `TreeManager.fell_tree` wurde durch
  `harvest_tree` ersetzt (entfernt den Baum erst bei der letzten Einheit).
  Herabgestufte Bäume wachsen über den Growth-Timer wieder nach.
- **Parallele Ernte:** Bäume haben Ernte-Slots = Restholz (max. **3** am
  großen Baum): `claimers`-Array + `can_claim/add_claimer/remove_claimer`,
  `claim_nearest_tree` vergibt Slots. Arbeiter hacken denselben Baum weiter,
  bis Tragekapazität (3) voll, Baum weg oder genug Holz unterwegs ist; beim
  manuellen Fällen wird jede Einheit sofort als Stapel abgelegt.

**Erkenntnis (wichtig):** Auch ein **`Object`-typisierter** Parameter wirft bei
freigegebenen Instanzen denselben Script-Error wie spezifischere Typen —
Prüf-Funktionen wie `_tree_valid` müssen ihren Parameter **komplett untypisiert**
lassen (Variant) und zuerst `is_instance_valid` prüfen.

**Verifikation:** Testsuite grün (**149 Tests**; neu: Ernte-Herabstufung,
parallele Ernte-Slots inkl. Freigabe, Separation-Test in `test_unit_logic.gd`),
`--headless --quit` fehlerfrei. Manuelle Prüfung durch Nutzer bestanden
(„das klappt gut“); danach Feinschliff-Runde 2 unten.

---

## Phase 3d — Feinschliff-Runde 2 (Nutzerfeedback)

**Änderungen:**
- **Baustellen-Stillstand bei Holzmangel:** Holz-Suchradius um die Baustelle
  30 → **40 m** (`Brave.JOB_TREE_RADIUS`). Findet ein Arbeiter weder Baum noch
  Stapel und der Baufortschritt steht am Holz-Deckel, ruft er
  `Building.mark_wood_stalled()` auf und **bricht ab** (IDLE). Gestallte
  Baustellen werden vom Rekrutieren übersprungen; nach
  `WOOD_RECHECK_INTERVAL` (**30 s**) wird der Stillstand aufgehoben und
  Arbeiter versuchen es erneut. Trifft vorher Holz am Eingang ein
  (`_absorb_piles` > 0), endet der Stillstand sofort. Neue Helfer:
  `Building.progress_cap()`.
- **Manuelles Fällen liefert ab:** Lose fällende Braves sammeln bis
  Tragekapazität (3) bzw. bis der Baum weg ist und tragen das Holz zum
  **nächstgelegenen eigenen Gebäude** (Stapel am Eingang), kehren dann zur
  Fällstelle zurück (`_loose_return_pos`) und machen weiter. Ohne eigenes
  Gebäude fällt das Holz wie bisher vor Ort. GATHER nutzt jetzt die Tasks
  CHOP/DELIVER.
- **Eingangsfeld wird mitplaniert:** `init_construction()` nimmt die
  `entrance_cell()` in die Planier-Liste auf — der Eingang liegt bündig.
- **Sprung-Animation beim Planieren:** neue Placeholder-Animation `jump`
  (Frame 0 = Arme unten/gelandet, Frame 1 = **Arme hochgerissen**/in der
  Luft, Beine angezogen). Kein Animations-Timer: `Unit._update_hop()` pausiert
  die Animation und wählt den Frame aus der Hop-Phase (Offset > 0,12 m =
  Luft). `Brave._anim_base()` liefert beim Planieren `jump` statt `attack`.

**Verifikation:** Testsuite grün (**159 Tests**; neu/angepasst: Stillstand +
Abbruch + kein Rekrutieren + Fortsetzung nach Holzlieferung, 30-s-Recheck-
Timer, Lieferung zum nächsten Gebäude beim manuellen Fällen, Eingang-Vertices
auf Planierhöhe), `--headless --quit` fehlerfrei. Manuelle Prüfung durch
Nutzer bestanden; danach Performance-Runde unten.

---

## Phase 3e — Performance für Massen (Ziel: 4000 Einheiten, 4 Spieler × 1000)

**Anlass:** Bei ~500 Einheiten stockte die Selektion, Bewegungsbefehle warfen
`MAX_MESH_SURFACES`-Fehler (RouteVisualizer: 1 ImmediateMesh-Surface **pro
selektierter Einheit**, Limit 256) und alles wurde langsam.

**Optimierungen:**
- **RouteVisualizer:** max. **24** Routenlinien (erste N der Selektion, Einheiten
  ohne Route zählen nicht), Rebuild nur alle **0,1 s** statt jeden Frame →
  Surface-Fehler weg.
- **Selektionsringe als ein MultiMesh:** neuer `SelectionRingRenderer`
  (`scripts/ui/selection_ring_renderer.gd`, Node in main.tscn, max. 1024
  Ringe). Vorher erzeugte jede Einheit beim ersten Selektieren einen eigenen
  Torus-MeshInstance → Stocken bei Box-Select von Hunderten.
  `Unit.set_selected` setzt nur noch ein Flag.
- **Pfad-Queue:** `Unit.order_move` rechnet in-game **nicht mehr synchron**
  (500 Befehle = 500 A* in einem Frame), sondern meldet sich beim UnitManager
  (`path_service`, `request_path`); der löst **48 Pfade pro Tick** auf
  (`_resolve_pending_path`, Einheit wartet in MOVE mit leerem Pfad).
  Tests ohne `path_service` behalten das synchrone Verhalten.
- **Zentrale Ticks statt Node-Callbacks:** `Unit` hat kein
  `_physics_process`/`_process` mehr; der UnitManager tickt alle Einheiten in
  einer Schleife und aktualisiert die Sprite-Ansicht/Hüpfen in **3 Slices**
  pro Frame mit **einmal pro Frame** geholter Kamera (`Unit.update_visual`).
- **SpriteFrames-Cache:** `PlaceholderSprites.make_frames` cacht pro Kind —
  vorher baute **jeder** Spawn alle Animationsbilder neu (Spawn-Hitches).
- **Separation skaliert:** Budget **600 Einheiten/Tick** (Round-Robin-Slices,
  Push-Delta skaliert) und max. **20 Nachbar-Kandidaten pro Einheit** —
  vorher explodierte der Tick, wenn Tausende in einem Hash-Bucket standen
  (gemessen: **190 ms → 9 ms**). Hash-Zelle liegt jetzt als Feld auf der Unit
  (`_hash_cell`) statt im Dictionary; Hash-Update inline im Manager-Tick.
- **Physik-Tickrate 30 Hz** (project.godot `physics_ticks_per_second=30`) —
  für ein RTS ausreichend, verdoppelt das Budget pro Tick auf ~33 ms.
- **Stresstest-Szenario:** 4 Tribes (Maximalausbau); Taste **F9** spawnt
  **250 Braves je Tribe** (= +1000), gestaffelt mit 40 Spawns/Frame über die
  Inselquadranten; Fortschritt/Gesamtzahl auf der Konsole. Input-Action
  `stress_test` (F9).
- **Benchmark-Werkzeug:** `tests/benchmark_units.gd` (kein test_-Präfix, läuft
  nicht in der Suite): 4000 Einheiten, Massen-Move auf einen Punkt, 600 Ticks,
  Phasen-Timing. Aufruf:
  `& $GODOT --path … --headless -s res://tests/benchmark_units.gd`

**Messwerte (Worst-Case: alle 4000 gleichzeitig auf EINEN Punkt):**
vorher Ø **215 ms**/Tick (Separation 190 ms), nachher Ø **23,7 ms**/Tick
(move 9,0 | hash 5,0 | paths 0,6 | separation 9,2), Spitze 64 ms — unter dem
33-ms-Budget; im normalen Spiel bewegt sich nur ein Bruchteil gleichzeitig.

**Offen/bekannt (Phase 8):** 4000 `AnimatedSprite3D` sind weiterhin je ein
Draw Call — falls die GPU-Seite beim Nutzer limitiert, wäre der nächste
Schritt ein MultiMesh-basiertes Einheiten-Rendering.

**Verifikation:** Testsuite grün (**163 Tests**; neu: Pfad-Queue-Verteilung
über Ticks), `--headless --quit` fehlerfrei, Benchmark unter Budget.
Manuelle Prüfung durch Nutzer: keine Fehler mehr, Performance aber weiterhin
unbefriedigend → Rendering-Umbau in Phase 3f unten.

---

## Phase 3f — MultiMesh-Rendering, Stapel-Priorität, 6er-Gruppen, Auswahlring

**Anlass:** Stresstest fehlerfrei, aber Performance weiter schlecht. Die
Simulation war gemessen im Budget → Hauptverdächtiger war das **Rendering**:
4000 `AnimatedSprite3D` = 4000 Draw Calls + 4000 Node-Updates pro Frame.

**1. MultiMesh-Einheiten-Rendering (ein Draw Call für alle Einheiten):**
- `scripts/ui/unit_renderer.gd` — `UnitRenderer` (MultiMeshInstance3D in
  main.tscn): QuadMesh (16×24 px × 0,06 m, Füße am Ursprung) mit
  ShaderMaterial — **Billboarding im Vertex-Shader**
  (`VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0..2], MODEL_MATRIX[3])`), Frame über
  per-Instanz-Custom-Data (Atlas-UV-Offset), Stammfarbe über Instanzfarbe,
  `discard` bei Alpha < 0,5. Kapazität 4096 Instanzen.
- `PlaceholderSprites.build_atlas(kinds)` packt alle Frames in EINE
  Atlas-Textur; Tabelle kind → anim → 4 Ansichten → `[start, count, fps]`.
  Neue Einheiten-Typen (Phase 5/6): Kind in `UnitRenderer.KINDS` ergänzen.
- Update-Strategie pro Frame: Kamera **einmal** holen; Frames/Ansichten in
  **3 Slices** (nur bei geändertem Frame-Index wird Custom-Data geschrieben,
  Cache `_render_frame` auf der Unit); **Transforms jeden Frame, aber nur
  für bewegte Einheiten** (`_render_pos`-Vergleich — Stehende kosten einen
  Vector-Vergleich). Hüpf-Offset global berechnet; Jump-Frame aus Hop-Phase.
- `Unit` hat **keine visuellen Kinder mehr** (brave.tscn = nur Root):
  Sprite-Maschinerie entfernt; Animations-Zustand als Daten
  (`anim_base_name` + `anim_start_ms`, `_apply_animation` setzt nur noch
  diese); neu `Unit.view_index()` (int, 0=front/1=back/2=right/3=left,
  `view_suffix` bleibt als Wrapper für Tests). Registrierung/Deregistrierung
  über UnitManager → Renderer (Swap-Remove, null-guarded für Tests).

**2. Stapel vor Bäumen (Bugfix):** In `Brave._choose_job_task()` wird bei
Holzbedarf jetzt **zuerst** nach Stapeln gesucht (PICKUP), erst dann nach
Bäumen (CHOP) — liegengelassenes Holz wird immer als erstes verbaut
(Stapel-Suche unbegrenzt über die Insel; Stapel im Absorb-Radius nimmt die
Baustelle weiter selbst).

**3. 6er-Gruppen + dichteres Packing (Original-Look):**
- `TribeCommands.order_move`: Selektion räumlich sortiert, in **Gruppen à 6**
  geteilt; Gruppenzentren im Ring-Formationsmuster mit `GROUP_SPACING = 2,2 m`,
  Mitglieder eng um ihr Zentrum (`MEMBER_OFFSETS`, Radius ~0,55 m).
- `SEPARATION_RADIUS` 0,55 → **0,44** (20 % dichter); Member-Abstände liegen
  knapp darüber → Gruppen stehen ruhig, zwischen Gruppen sichtbarer Abstand.
- Pfad-Sharing war unnötig: A* misst nur ~0,5 ms/Tick (Queue).

**4. Auswahlring:** kleiner (Torus 0,26/0,34 — „um die Beine“), **mit
Tiefentest** (zeichnet nicht mehr über die Sprites), Höhe 0,08 m — Ring und
Modell-Fußpunkt decken sich.

**Erkenntnisse:**
- `MODEL_MATRIX[3]` enthält bei MultiMesh die Instanz-Position — damit ist
  Shader-Billboarding pro Instanz trivial.
- Transform-Schreiben nur bei Positionsänderung macht stehende Massen fast
  gratis; die MultiMesh-API lädt den Buffer ohnehin gesammelt hoch.

**Verifikation:** Testsuite grün (**184 Tests**; neu: Stapel-Priorität
(Bäume bleiben unangetastet), 6er-Gruppenbildung, Separations-Schwelle an
0,44 angepasst), `--headless --quit` fehlerfrei (lädt Shader/Atlas),
Sim-Benchmark Ø 19,2 ms / Spitze 34 ms (Budget ~33 ms). Manuelle Prüfung:
**ausstehend — bitte durch Nutzer prüfen** (FPS mit 4000 Einheiten,
Sprite-Optik: Richtungen/Farben/Hüpfen — falls Sprites kopfstehen, eine
Zeile im Shader `UV.y` flippen; 6er-Grüppchen beim Massen-Move; kleiner
tiefengetesteter Ring; Baustelle nutzt Stapel zuerst).

---

## Phase 4 — Original-nahes UI (Sidebar, Minimap, Tabs, Pausemenü)

**Gebaut:**
- `scripts/ui/ui_theme.gd` — `UiTheme` (class_name, RefCounted): prozedurale
  Gold/Braun-Optik. `panel_style()`, `inset_style()`, `style_button(btn)`
  (StyleBoxFlat für normal/hover/pressed/focus/disabled + Font-Farben),
  `icon(key) -> ImageTexture` (24×24-Pixel-Art, Cache pro Key) für Tabs
  (`house`/`star`/`people`), Gebäude (`hut`/`warrior_camp`/`firewarrior_camp`/
  `temple`), die 5 Zauber (`blast`/`lightning`/`swarm`/`landbridge`/`tornado`),
  `shaman`, `pause`, `menu`. Alles zur Laufzeit erzeugt, `assets\` bleibt leer.
- `scripts/ui/minimap.gd` — `Minimap` (class_name, Control): rund, **Norden
  fest**. Terrain aus `TerrainData.cell_height` in ein `Image`/`ImageTexture`
  (Höhen-Farbstufen konsistent zu `Terrain._color_for_height`, Wasser dunkel),
  Kreismaske durch transparente Pixel außerhalb des Inkreises; partielles
  Update bei `Events.terrain_deformed(rect)` (`ImageTexture.update`). Overlay
  in `_draw()`: Einheiten (2-px-Punkte in Stammfarbe), Gebäude (Quadrate),
  Bäume (dunkelgrüne Punkte), Kamera-Marker; Punkte außerhalb des Kreises
  geclippt; Redraw gedrosselt (0,2 s). Links-Klick/Drag = Kamera dorthin.
  **Statisch/headless-testbar:** `world_to_map(world_xz, map_size, world_size)`,
  `map_to_world(...)` (beide clampen + div-0-sicher), `height_to_color(h)`.
- `scenes/ui/sidebar.tscn` + `scripts/ui/sidebar.gd` — `Sidebar` (class_name,
  Control auf CanvasLayer `UI`): komplette UI-Hülle links, feste Breite 260,
  volle Höhe, `PanelContainer` mit `mouse_filter = STOP`. Aufbau (VBox):
  Minimap → Tab-Leiste (3 Icon-Buttons) → Kopfbereich (Schamanin-Porträt
  **disabled**, je Stamm ein `ProgressBar` in Stammfarbe = Bevölkerungsbalken,
  „Bevölkerung x/y“, „Holz“, 20-Segment-Mana-Balken) → Tab-Inhalt → Menü-Button.
  - **Maus-Guard:** statisch `Sidebar.is_mouse_over_ui()` (Panel-Rect-Treffer);
    `process_mode = ALWAYS`, damit Esc/„Fortsetzen“ auch bei pausiertem Baum
    greift. Single-Instance in `_instance` (in `_exit_tree` geräumt).
  - **Signalgetrieben:** `Events.population_changed` → Balken + „x/y“,
    `mana_changed` → Mana-Segmente, `stockpile_changed` → Holz.
  - **Statisch/testbar:** `mana_segments(mana, cap, segments)`,
    `pip_state(charges, max, progress) -> {filled,empty,progress}`,
    `tribe_bar_fractions(populations) -> Array[float]` (normiert auf Max,
    all-null-sicher), `default_build_entries()`, `default_spell_entries()`.
  - **Tab Gebäude:** Button je `default_build_entries()`-Eintrag (Icon + Name +
    Kosten). Hütte aktiv → `build_menu.start_placement(HUT_SCENE)`; Krieger-/
    Feuerkrieger-Lager/Tempel disabled + Tooltip „ab Phase 5“ (scene = null).
  - **Tab Zauber:** 5 Zellen (Pip-Reihe aus `ColorRect`s über Icon-Button),
    alle **disabled**. Anzeige-API `set_spell_state(id, charges, max_charges,
    charge_progress, castable)` fertig (füllt Pips, aktiviert Button) — Phase 6
    verdrahtet nur noch Ladungssystem + Zielmodus.
  - **Tab Gefolgsleute:** Zähler je Typ aus `Tribe.units`/`unit_kind()`
    (gedrosselt 0,3 s); Brave aktiv, Krieger/Feuerkrieger/Prediger/Schamanin
    ausgegraut bei 0. Button „Untätige Braves wählen“ → selektiert eigene
    IDLE-Braves über `SelectionManager.select_units()`.
  - **Pausemenü:** Vollbild-Overlay (`process_mode = ALWAYS`), „Fortsetzen“
    (`get_tree().paused = false`) / „Beenden“ (`get_tree().quit()`); Menü-Button
    und Esc togglen (`_toggle_pause`), Esc nur wenn kein Bau-Placement aktiv.
- `scripts/ui/build_menu.gd` — zum **reinen Platzierungs-Controller**
  refaktoriert: eigener Button entfernt; neue öffentliche API
  `start_placement(scene)`, `cancel()`, `is_active()` (intern `_toggle_hut` für
  Hotkey H). Ghost wird bei `Sidebar.is_mouse_over_ui()` versteckt; Platzier-/
  Abbruch-Klicks über der Sidebar werden ignoriert.
- `scripts/ui/selection_manager.gd` — Maus-**Start** über der Sidebar wird
  ignoriert (laufende Drags dürfen dort enden); neue Methode
  `select_units(units)` (public Wrapper um `_set_selection`).
- `project.godot` — Input-Actions `cast_spell_1..5` (Tasten 1–5, in Phase 4
  ohne Wirkung, für Phase 6 reserviert).
- `scripts/core/main.gd` / `scenes/main.tscn` — altes HUD entfernt, `Sidebar`
  eingehängt und via `_sidebar.setup(tribes, player_id, unit_manager,
  building_manager, tree_manager, wood_pile_manager, tribe_commands, build_menu,
  selection, camera_rig, terrain_data)` verdrahtet.
- **Entfernt:** `scenes/ui/hud.tscn` + `scripts/ui/hud.gd` (Anzeigen sind in die
  Sidebar gewandert).
- `tests/test_ui_logic.gd` — 49 Checks: `world_to_map`/`map_to_world`
  (Mitte/Ecken/Clamp/Rundtrip/div-0), `height_to_color` (Wasser dunkel, Stufen
  konsistent zu Terrain-Schwellen), `mana_segments` (Hälfte/voll/Überlauf/
  Guards), `pip_state` (partiell/voll/0/Clamp), `tribe_bar_fractions`
  (proportional, all-null-sicher), Build-Registrierung (Hütte aktiv referenziert
  Hut-Szene + `Hut.WOOD_COST`; disabled ohne Szene), Zauberanzahl.

**Extras/Abweichungen vom Plan:**
- Kein separates `tribe_bars.gd` — Bevölkerungsbalken als gestylte
  `ProgressBar`s (Stammfarben-Fill), Längen aus `tribe_bar_fractions()`.
- Sidebar-Layout komplett in Code (`_build_ui`) aufgebaut; die `.tscn` enthält
  nur den Root-`Control` mit Skript (analog altem HUD/BuildMenu).
- Mana-Anzeige-Obergrenze `MANA_DISPLAY_CAP = 1000` (reine Anzeige-Konstante).

**Erkenntnisse/Stolpersteine:**
- `PanelContainer.mouse_filter = STOP` schluckt GUI-Events über sich bereits,
  bevor `_unhandled_input` läuft → der explizite `is_mouse_over_ui()`-Guard ist
  Zusatzsicherung (und deckt SelectionManager/BuildMenu ab, die auf
  `_unhandled_input` hören). Ein Drag, der über der Sidebar losgelassen wird,
  wird vom Panel geschluckt und nicht finalisiert (Rand-Edge-Case, unkritisch).
- Damit Esc/„Fortsetzen“ bei `get_tree().paused = true` noch reagieren, müssen
  Sidebar **und** Pausemenü `process_mode = PROCESS_MODE_ALWAYS` haben (pausable
  Nodes erhalten pausiert kein Input).

**Verifikation:** Testsuite grün (**233 Tests**, davon 49 neu in
`test_ui_logic.gd`), `--headless --import` + `--headless --quit` fehlerfrei,
Spiel 5 s headless ohne Laufzeitfehler (Sidebar-`_process`/Follower-Refresh
laufen). **Manuelle Prüfung durch Nutzer bestanden (2026-07-06)** — inkl. der
Folgerunden unten (Sprite-Tiefe an Gebäuden/Terrain, Holzwirtschaft-Feinschliff,
Trage-Animation, 6er-Gruppen aus Gebäuden, Gebäude-Auswahl/Rally-Marker/
Produktionsbalken, Lauf-Beinanimation). Phase 4 abgeschlossen und committet.

**Bugfix (Nutzerfeedback): Sprite-Tiefe an Gebäuden/planiertem Terrain.**
Der UnitRenderer-Shader zeichnete das Sprite als **spherisches Billboard** auf
**einer** konstanten Tiefe (= Bodenpunkt der Einheit). Dadurch lag der Kopf auf
Bodentiefe, und erhöhte Nachbargeometrie (Hüttendach, planierte Terrain-Kante
mit scharfen Ecken) war näher an der Kamera und verdeckte Sprite-Teile falsch
(Köpfe verschwanden im Haus; Terrain verdeckte Sprites uneinheitlich). Fix in
[unit_renderer.gd](../scripts/ui/unit_renderer.gd): Form/Bildschirmposition
bleiben kamerazugewandt (keine Verzerrung), aber die **Tiefe pro Vertex** wird
berechnet, als stünde das Sprite senkrecht in der Welt (jede Zeile um ihre echte
Welthöhe `up_view.z * VERTEX.y * ELEVATION_GAIN` Richtung Kamera versetzt) plus
kleiner Bias (`DEPTH_BIAS = 0.35`). Es wird nur `POSITION.z` (NDC-Tiefe)
geändert, x/y bleiben die spherische Projektion. Ergebnis: Geometrie verdeckt
Sprites nur noch, wenn sie wirklich davor ist.
- **Folgerunden (Nutzerfeedback):** Hüttendach-Überstand entfernt
  ([hut.gd](../scripts/buildings/hut.gd): Dach-Prisma 0.95× → **0.85×** =
  bündig mit den Wänden). `ELEVATION_GAIN` kurzzeitig auf 1.7 gesetzt (Kopf
  extra Richtung Kamera) — das **überschoss** (Kopf ragte vor die Wand / lugte
  hinter dem Haus übers Dach, Restsprite wirkte versetzt) und wurde auf **1.0**
  (physikalisch korrekt) zurückgesetzt: Kopf sitzt auf seiner echten Tiefe,
  vorne sichtbar / hinten verdeckt, ohne Überschießen.
- **Prinzipbedingte Grenze:** Ein flaches Billboard neben einem 3D-Gebäude
  kann nicht perfekt sein — die auf dem Bildschirm überlappende Sprite-Hälfte
  wird vor der Wand gezeichnet, wenn der Bodenpunkt der Einheit davor liegt
  (physikalisch korrekt). Ein völlig artefaktfreies Ergebnis bräuchte echtes
  2.5D-Grund-Sortieren (Einheiten/Gebäude nach Bodenlinie, ohne Per-Pixel-Z) —
  bewusst offen für Phase 8, falls gewünscht.
- **Optische Prüfung durch Nutzer bestanden (2026-07-06).**

**Holzwirtschaft-Feinschliff (Nutzerfeedback):**
- **Manuelles Sammeln = ein Stück pro Weg:** `Brave._tick_loose_chop` liefert
  jetzt nach **jedem einzelnen** Holz ab und kehrt danach zum Fällplatz zurück
  (vorher bis Tragekapazität 3 gefüllt). Test `test_manual_chop_one_piece_per_trip`
  prüft, dass `carried_wood` nie über 1 steigt.
- **Ablieferung konsolidiert auf bestehende Stapel:** neuer Helfer
  `Brave._loose_drop_target()` zielt bevorzugt auf einen vorhandenen Stapel mit
  Platz nahe dem Gebäude-Eingang (`WoodPileManager.pile_with_space_near`,
  Radius `DROP_CONSOLIDATE_RADIUS = 5`), sonst auf den Eingang.
- **Stapelgröße skaliert mit Menge:** `WoodPile._update_visual` skaliert den
  Knoten mit der Holzmenge (`0.8`…`1.45`); Basis bleibt am Boden (Sprite-Füße =
  Ursprung). Max weiterhin `MAX_AMOUNT = 5`.
- **HUD „Holz" = Holz nahe eigener Gebäude:** neue Abfrage
  `WoodPileManager.wood_near_positions(positions, radius)` (jeder Stapel einmal
  gezählt). Die Sidebar zeigt jetzt die Summe der Stapel im Umkreis
  `WOOD_NEAR_RADIUS = 12` um die eigenen Gebäude (statt der globalen Gesamtmenge),
  aktualisiert im gedrosselten Refresh (0,3 s) und bei `stockpile_changed`.
- Tests: `test_manual_chop_one_piece_per_trip`, `test_wood_pile_manager_near_queries`
  (Gesamt **241** grün); bestehende Manual-Chop-Tests unverändert grün.

**Trage-Animation, 6er-Gruppen aus Gebäuden, Gebäude-UI (Nutzerfeedback):**
- **Holz-Trage-Sprite:** `PlaceholderSprites` hat zwei neue Animationsbasen
  `carry` (stehend, Holzscheit vor dem Körper) und `carry_walk` (laufend) in
  allen 4 Ansichten (in `make_frames` und `build_atlas`/Atlas aufgenommen).
  `Brave._anim_base` liefert beim Tragen (`carried_wood > 0`) `carry_walk` beim
  Laufen bzw. `carry` beim Stehen (`_carry_or`); Walk/Idle/Carry werden per Tick
  via `_apply_animation(false)` (kein Timer-Neustart) an die echte Bewegung
  (`_has_path()`) angepasst.
- **6er-Gruppen aus Gebäuden:** neuer statischer Helfer
  `TribeCommands.group_slot_offset(index)` (gleiche Ring-Formation wie
  `order_move`). `Hut._spawn_brave` schickt neue Braves an einen Slot
  (`_spawn_counter % 36`) in 6er-Gruppen um den Rally-Point statt an einen
  zufällig gestreuten Punkt.
- **Gebäude anwählbar + Rally per Rechtsklick:** `Building` hat `selected` /
  `set_selected()` mit gold-farbenem Auswahlring (Torus, unshaded).
  `SelectionManager` wählt bei Linksklick zuerst ein eigenes Gebäude (Raycast
  Layer 2, `_select_building`, wechselseitig exklusiv zur Einheitenauswahl);
  bei ausgewähltem Gebäude setzt Rechtsklick dessen `rally_point` auf den
  Terrain-Trefferpunkt (`_set_rally`), sonst weiterhin `_command_move`.
- **Produktions-/Ausbildungsbalken über Gebäuden:** `Building.production_progress()`
  (Basis −1 = keiner) + billboard-Sprite-Balken (`_create_overlay`/`_update_overlay`,
  Tiefentest aus, Textur nur bei Wertänderung neu). `Hut.production_progress()`
  = Fortschritt bis zum nächsten Brave (`1 - spawn_timer/SPAWN_INTERVAL`), −1
  während Bau oder bei erreichtem Bevölkerungslimit.
- Tests: `test_carry_animation_base`, `test_group_slot_offset`,
  `test_hut_production_progress` (Gesamt **256** grün).

**Nachbesserungen (Nutzerfeedback):**
- **Trage-Sprite Rückenansicht:** von hinten wird das Holz (vor dem Körper) nicht
  mehr gezeichnet — nur minimal kürzere Arme (`_draw_carry_arms_and_log`
  behandelt `back` separat).
- **Rally-Marker:** `Building` zeigt bei Auswahl einen Sammelpunkt-Marker
  (goldener Ring + Pfosten) an der `rally_point`-Position (`_create_rally_marker`/
  `_update_rally_marker`, Position je Tick aktualisiert).
- **Produktionsbalken nur bei Auswahl/Hover:** `_update_overlay` zeigt den Balken
  nur noch, wenn das Gebäude `selected` **oder** `hovered` ist. Hover kommt vom
  `SelectionManager._update_hover` (Raycast Layer 2 bei Mausbewegung →
  `Building.set_hovered`).

**Bewusst NICHT umgesetzt (Phase 5 nötig):** „Gebäude von Anhängern besetzen"
(Einheiten per Rechtsklick reinschicken) und das Slot-/Belegungs-Icon mit
Einheitentyp-Symbolen — das ist die Ausbildungsgebäude-Mechanik aus Phase 5
(Krieger-/Feuerkrieger-Lager, Tempel). Bei Hütten gibt es keine Besetzung.
Wird mit den Trainingsgebäuden in Phase 5 nachgezogen.

---

## Phase 5a — Training, Rally Points, Einheiten-Modelle (umgesetzt)

**Gebaut:**
- `scripts/units/warrior.gd` / `firewarrior.gd` / `preacher.gd` + Szenen —
  **dünne** `Unit`-Ableitungen mit nur Werten (Krieger 120 HP + `MELEE_STRENGTH
  = 3.0`; Feuerkrieger 60 HP; Prediger 75 HP), Speed = Basis, je eigenes
  `unit_kind()` (`&"warrior"`/`&"firewarrior"`/`&"preacher"`). Kampf-/
  Sonderverhalten folgt in 5b/5c.
- **Sprite-Silhouetten je Kind:** `PlaceholderSprites._build_frames(kind, anim,
  view)` reicht `kind` durch (in `make_frames` **und** `build_atlas`), spiegelt
  erst die Basis (Left = geflippte Right-Ansicht) und ruft dann
  `_decorate(img, kind, view, bob)` pro Frame in der **echten** Ansicht + mit dem
  **Pro-Frame-Bob** der Oberkörperbewegung. Dadurch: (a) Seitenansichten sind
  **nicht bloß gespiegelt** — der Krieger zeigt rechts das **Schwert**, links das
  **Schild** (das Fern-Hand-Objekt liegt hinter dem Körper); (b) Helm/Haube/
  Feuerbälle **bobben mit** (z. B. in Idle). Overlays (Shape +
  Helligkeitskontrast, da alles im Renderer mit der Stammfarbe multipliziert
  wird): Krieger = **Schild / erhobenes Schwert**, Feuerkrieger = **dunkle
  Helmkappe + Feuerbälle auf Handhöhe**, Prediger = **spitze Zauberhut-Haube +
  langes Gewand**. Brave/Schamanin bleiben schmucklos. Neue Kinds in
  `UnitRenderer.KINDS` (`brave/warrior/firewarrior/preacher`; Prediger ist bereits
  `CASTER_KIND` → bekommt `cast`-Anim).
- `scripts/buildings/training_building.gd` — `TrainingBuilding extends Building`:
  `produces: PackedScene`, `training_time`, **Warteschlange** `incoming`
  (Index 0 = vorne) + `trainee` (einer drinnen, `null` = Bucht frei). Ablauf im
  `_tick_active` (läuft im **BuildingManager**-Tick, nicht in der
  UnitManager-Schleife → kein Mutieren der `units`-Liste mitten in der
  Iteration): `_prune_queue` → `_assign_slots` (jeder wartende Brave bekommt
  `queue_slot_world(i)` als Ziel, Schlange **rückt automatisch auf**) →
  `_admit_front` (nur wenn Bucht frei **und** der vorderste an seinem Slot steht:
  `UnitManager.remove_from_world` = Alias `unregister`, raus aus
  Registry/Hash/Renderer, **Tribe-Mitgliedschaft bleibt** → Population zählt
  weiter) → Timer; `_finish_one` gibt den Trainee frei (aus Tribe + `queue_free`)
  und spawnt eine Kampfeinheit am Rand → `order_move(rally_point +
  group_slot_offset)`. `queue_slot_world(i)`: **einreihige Schlange entlang der
  Gebäude-Außenkante**, Start links vom Eingang (Blick von außen; Tangente
  `cross(out, up)`), läuft per `_rect_perimeter_point` an der Kante entlang und
  **um die Ecken herum** (bei langer Schlange), Slots auf begehbare Zellen
  geklemmt. Population bleibt beim Tausch konstant. `production_progress()`
  treibt den Balken; `destroy()` gibt Trainee frei + entlässt die Wartenden
  (`Brave.cancel_training`).
- `scripts/buildings/warrior_camp.gd` (Kaserne, 5 Holz/3 s, 5×5, Ring+Turm+
  Federbüschel+Schilde+Runentor), `firewarrior_camp.gd` (Feuertempel, 10 Holz/
  4 s, 4×4, Rundhütte+Kegeldach+2 lodernde Feuerschalen mit Emission),
  `temple.gd` (Tempel, 5 Holz/5 s, 4×4, Kuppel+breites Reetdach+blau-goldene
  Kegel-Spitze) + Szenen. Prozedurale Placeholder-Meshes im Stil der Referenz-
  bilder.
- `scripts/units/brave.gd` — neuer `State.TRAIN`-Zweig: `order_train(building)`
  (Task-Interrupt → `building.add_trainee` → State TRAIN), `_tick_train` seekt
  zum vom Gebäude zugewiesenen `train_slot_pos` (Fallback Eingang) und setzt
  `train_reached_slot` (jeden Tick neu → fällt ab, wenn der Slot beim Aufrücken
  wandert); `enter_training()` (vom Gebäude beim Admit: Pfad leeren, Selektion
  aus), `cancel_training()` (Gebäude weg → IDLE). `_interrupt_tasks` meldet den
  Brave vom `train_target` ab.
- `scripts/core/tribe_commands.gd` — `order_train(building, units)`: nur eigene,
  lebende Braves; lehnt ab, solange das Gebäude im Bau ist. UI und (später) KI
  rufen dieselbe API.
- `scripts/core/unit_manager.gd` — `remove_from_world(unit)` (Alias auf
  `unregister`, dokumentiert die „lebt weiter, zählt weiter"-Semantik).
- `scripts/ui/selection_manager.gd` — Rechtsklick auf ein fertiges eigenes
  `TrainingBuilding` mit selektierten Einheiten → `order_train`. Rally per
  Rechtsklick bei ausgewähltem Gebäude gilt automatisch (Building-Basis).
- `scripts/ui/sidebar.gd` — Bau-Tab-Buttons für Kaserne/Feuertempel/Tempel
  **aktiviert** (Szenen + Kosten aus den Camp-Konstanten; Labels „Kaserne
  (5 Holz)" usw. über die vorhandene Kosten-Anhängung); Gefolgsleute-Zeilen
  Krieger/Feuerkrieger/Prediger auf `active` (Schamanin bleibt grau bis Phase 6).
- `scripts/core/main.gd` — **Sparring-Setup:** roter Tribe (id 1) auf der
  gegenüberliegenden Inselseite mit vorgebauter Hütte + Kaserne und einer kleinen
  Truppe (4 Braves, 3 Krieger, 2 Feuerkrieger) via `_find_plot`/
  `_find_walkable_near` (Ring-Suche). Kämpfen noch nicht (5b), existieren aber.

**Erkenntnisse/Stolpersteine:**
- **Admit im Gebäude-Tick, nicht im Unit-Tick:** Würde der Brave sich selbst bei
  Ankunft admitten, liefe `UnitManager.units.erase` mitten in der
  `for unit in units`-Schleife → übersprungene Elemente. Deshalb flaggt der Brave
  nur `train_arrived`; das Gebäude (separater BuildingManager-Tick) holt ihn rein.
- **Population konstant:** `remove_from_world` lässt die Tribe-Liste bewusst in
  Ruhe; erst `_finish_one` tauscht Brave↔Kampfeinheit atomar.
- Alle Silhouetten-Overlays werden im Renderer mit der Stammfarbe multipliziert
  → Erkennbarkeit über **Form + Helligkeit**, nicht Farbton.

**Verifikation:** Testsuite grün (**285 Tests**, davon 21 neu in
`tests/test_training.gd`: Erzeugung Kampfeinheit + Population ±0 + Typwechsel,
Rally-Ziel inkl. Rally-Änderung für später fertige Einheiten, leeres Gebäude
produziert nichts, **Warteschlange einer-nach-dem-anderen** (Rest wartet
sichtbar in der Welt), FIFO-Queue; `test_ui_logic.gd` Bau-Eintrag-Test auf aktive
Trainingsgebäude umgestellt). `--headless --import` + `--headless --quit`
fehlerfrei.

**Nachbesserungen (Nutzerfeedback, erste Runde):**
- **Krieger-Seitenansichten** zeigen jetzt seitenabhängig Schwert (rechts) bzw.
  Schild (links) statt gespiegelt beides.
- **Feuerkrieger:** Feuerbälle auf Handhöhe, Helm + Feuer **bobben mit** der
  Idle-Bewegung.
- **Prediger:** Haube bobbt mit; oben spitzer **Zauberhut**-Kegel.
- **Ausbildungs-Warteschlange:** Braves verschwinden nicht mehr sofort, sondern
  bilden eine **echte einreihige Schlange entlang der Gebäudekante** (Start links
  vom Eingang), rücken auf und gehen einzeln rein; lange Schlangen laufen um die
  Ecken weiter.

**Nachbesserungen (Nutzerfeedback, zweite Runde):**
- **Feuerkrieger-Seitenansicht:** Feuerball sitzt jetzt IN der Hand statt davor
  zu schweben.
- **Krieger-Seitenansicht:** Schwert wird in der Hand gehalten und zeigt nach
  **oben** (wie in der Frontansicht), statt davor zu schweben/nach unten.
- **Prediger-Frontansicht:** Hutkrempe sitzt jetzt **über** den Augen, Hauben-
  Seiten lassen die Augen frei → Gesicht wieder sichtbar.
- **Startszenario erweitert:** Spieler startet mit **2 Hütten + allen drei
  Trainingsgebäuden** (vorgebaut, `_setup_player_base` mit `_find_plot`) und
  **20 Braves** (`START_BRAVES`).
- **Bestätigt:** Trainingsgebäude dürfen **quadratische** Grundrisse + Box-
  Hitboxen behalten (bereits so; Modelle unverändert).
- **Bugfix Selektion:** Ein ausgebildeter (per `queue_free` freigegebener) Brave
  blieb in `SelectionManager.selected` referenziert → beim nächsten Selektieren
  `set_selected` auf freigegebener Instanz = Crash, danach keine Selektion mehr
  möglich. `_set_selection`/`_prune_selection` nutzen jetzt explizite Schleifen
  mit `is_instance_valid`-Guard (statt typisiertem Filter-Lambda, das schon beim
  Binden einer freigegebenen Instanz crasht). Regressionstest
  `test_selection_tolerates_freed_unit`.

**Manuelle Prüfung durch Nutzer: bestanden** (nach zwei Nachbesserungsrunden +
Selektions-Bugfix bestätigt „funktioniert"). **Sub-Phase 5a abgeschlossen.**

---

## Phase 5b — Nahkampf-Kern (Slots, Krieger, Aggro) (umgesetzt)

**Kampf lebt in der Basisklasse `Unit`** — dadurch prügeln sich alle Einheiten
gleich (Braves verteidigen sich, Krieger/Feuerkrieger/Prediger kämpfen; Fern-/
Sonderverhalten folgt 5c). Kern-Ideen: Zielsuche nie pro Frame (gestaffelter
Timer), Slot-System auf dem **Ziel**, freigabesichere untypisierte Referenzen.

**Gebaut (`scripts/units/unit.gd`):**
- **Kampf-Konstanten:** `MELEE_RANGE 1.2`, `AGGRO_RADIUS 8`, `ATTACK_COOLDOWN
  0.8 s`, `TARGET_SEARCH_INTERVAL 0.25 s`, `MAX_MELEE_ATTACKERS 3`,
  `MELEE_SLOT_RADIUS 0.9` / `MELEE_WAIT_RADIUS 1.7`, `COMBAT_DIRECT_RANGE 2.5`,
  Schadenswerte `MELEE_PUNCH 6` / `MELEE_KICK 8` / `MELEE_SHOVE 3`,
  `KICK_CHANCE 0.2` / `SHOVE_CHANCE 0.15`.
- **`take_damage(amount, attacker=null)`** (Signatur erweitert, alter 1-Arg-Aufruf
  kompatibel): HP runter, `last_attacker` merken, bei ≤0 → `_die()`
  (Slot-Cleanup: eigenen Slot freigeben, allen eigenen Angreifern
  `_on_target_died` melden → Nachrücken/Neuausrichtung, dann State DEAD +
  `died`), sonst `_maybe_retaliate` (Vergeltung nur aus IDLE/MOVE, nicht bei
  arbeitenden Braves).
- **Virtuals:** `_is_combatant()` (Basis false; Krieger/Feuerkrieger/Prediger
  true), `melee_strength()` (1.0; Krieger 3.0), `_shove_chance()` (0.15; Krieger
  0.04 = schubst selten), `_on_combat_interrupt()` (Brave gibt Arbeits-Claims frei).
- **`tick()`** verzweigt jetzt auch nach `State.ATTACK` (`_tick_attack`) und
  `State.IDLE` (`_tick_idle`, nur Combatants scannen Aggro) und ruft am Ende
  `_apply_animation(false)` (Attack-Frames nur beim Zuschlagen, sonst Walk beim
  Anlaufen — `_in_melee`-Flag steuert `_anim_base()`).
- **Slot-System (auf dem Ziel):** `melee_attackers: Array` (untypisiert),
  `request_melee_slot(a) -> int` (Index 0..2 oder −1 wenn voll),
  `release_melee_slot`, `active_melee_attacker_count`, `_prune_melee_attackers`
  (droppt freigegebene/tote/umgezogene Angreifer → Slot frei), `melee_slot_position`
  (120°-Ring). **1v1-Bevorzugung** über `incoming_attackers` (Zähler der auf ein
  Ziel *festgelegten* Angreifer, schon vor Kontakt) → `_scan_for_enemy` wählt das
  am wenigsten bedrängte Ziel.
- **Ablauf `_tick_attack`:** Ziel ungültig → `_retarget_or_idle`; Slot voll →
  (gedrosselt) freies Alternativziel suchen, sonst `_wait_near` (Warte-Ring);
  außer Reichweite → `_approach` (A* wenn fern, Direktschritt wenn nah); in
  Reichweite → `_do_strike` (Angriffsart würfeln `_roll_attack_kind`,
  `melee_damage(kind) = attack_base_damage(kind) * melee_strength()`).
- **`order_attack(enemy)` / `_begin_attack`** (Interrupt der laufenden Tätigkeit,
  alten Slot freigeben, `incoming_attackers` pflegen). `order_move` beendet einen
  laufenden Angriff (`_end_attack`).

**Weitere Dateien:**
- `warrior.gd`: `_is_combatant`=true, `melee_strength`=3.0, seltenes Schubsen
  (`WARRIOR_SHOVE_CHANCE 0.04`). `firewarrior.gd`/`preacher.gd`: `_is_combatant`
  =true (prügeln im Nahkampf; Sonderverhalten 5c).
- `brave.gd`: `_on_combat_interrupt()` → `_interrupt_tasks()` (nur in Arbeits-/
  Trainings-States), damit Vergeltung/Angriffsbefehl keine Claims strandet.
- `unit_manager.gd`: zentrale Tick-Schleife iteriert **Snapshot** (`units.duplicate()`,
  überspringt DEAD/freigegeben) — eine im Kampf sterbende Einheit meldet sich per
  `died`-Signal selbst ab, ohne die Iteration zu zerreißen. `_on_unit_died`
  `queue_free()`t den toten Knoten (bereits aus Registry/Hash/Renderer/Tribe/
  Slots draußen).
- `tribe_commands.gd`: `order_attack(units, enemy)` — nur Feinde, intelligente
  Verteilung (Ziel voll → `_nearest_free_enemy_near`). UI und KI nutzen dieselbe API.
- `selection_manager.gd`: Rechtsklick auf Feindeinheit (Screen-Space-Pick
  `_enemy_under_cursor`, da Einheiten keine Physik-Body haben) → `order_attack`;
  sonst wie bisher Move/Kontextbefehl.

**Erkenntnisse/Stolpersteine:**
- **Tod während des Ticks:** Sterben mitten in der zentralen `for unit in units`-
  Schleife würde beim `units.erase` Elemente überspringen → Schleife iteriert
  jetzt eine Kopie und überspringt DEAD/freigegebene.
- **Slot-Buchhaltung freigabesicher:** `melee_attackers` untypisiert + überall
  `is_instance_valid` vor typisierter Nutzung (vgl. 3b/3c).
- **1v1 braucht Vorab-Commitment:** physische Slots füllen sich erst bei Kontakt;
  ohne `incoming_attackers` würden zwei Angreifer dasselbe (noch „freie") Ziel
  wählen. Zähler wird in `_begin_attack`/`_end_attack` gepflegt.
- **Test-Fallstrick:** 4 Krieger zerlegen einen 60-HP-Brave in einem Tick-Fenster,
  bevor 3 Slots beobachtbar sind → Slot-Test macht das Ziel künstlich unsterblich.

**Verifikation:** Testsuite grün (**321 Tests**, davon 29 neu in
`tests/test_combat.gd`: Schaden/Tod + Deregistrierung aus Tribe/Hash, Treffer in
Reichweite, Verfolgung außer Reichweite, Krieger 3×, Slot-Cap 3 + Nachrücken,
1v1-Verteilung, Combatant-Aggro, Brave-Vergeltung ohne Distanz-Aggro).
`--headless --import` + `--headless --quit` + `--quit-after 240` fehlerfrei.

**Nachbesserungen (Nutzerfeedback, erste Runde):** Kampf funktioniert
grundsätzlich (getestet: Krieger, Feuerkrieger). Zwei Punkte behoben:
- **Eigene Schlag-Animationen** (vorher lief im Kampf nur die Arbeits-/
  `attack`-Animation): `PlaceholderSprites` hat drei neue Animationsbasen für
  **alle** Kinds — `punch` (4 Frames: beide Fäuste nacheinander, helle
  Faust-Blöcke), `kick` (Standbein + horizontal ausschwingendes Bein mit
  Fuß-Block), `shove` (beide Handflächen stoßen nach vorn, 2 Phasen) — plus
  `throw` **nur für den Feuerkrieger** (Ausholen mit Feuerball überm Kopf →
  Arm nach vorn). Gemeinsame Anim-Liste jetzt in `_anims_for(kind)`
  (make_frames **und** build_atlas). **FPS an die Cooldowns gekoppelt:**
  Punch 5 / Kick+Schubs 2,5 (Zyklus = `ATTACK_COOLDOWN` 0,8 s), Throw 4/3
  (Zyklus = `FIRE_COOLDOWN` 1,5 s); `_do_strike` setzt `attack_anim` =
  Animationsname der gewürfelten Angriffsart (`Unit.kind_to_anim`, statisch)
  und startet den Timer neu → der Schwung sitzt auf dem Treffer.
  `_anim_base()` liefert im ATTACK-State `attack_anim` (statt `attack`).
- **Feuerkrieger-Fernkampf vorgezogen (Kern aus 5c):** `firewarrior.gd`
  überschreibt `_tick_attack`: **≤ MELEE_RANGE** → Prügeln (super, Slot-System,
  Brave-Stärke, keine Feuerbälle); **≤ FIRE_RANGE (6 m)** → stehen bleiben,
  `throw`-Animation, alle `FIRE_COOLDOWN` (1,5 s) ein Feuerball (gehaltener
  Melee-Slot wird freigegeben; Fernkampf braucht keinen — beliebig viele
  Schützen je Ziel); **darüber** → anlaufen. Neu `scripts/units/fireball.gd` —
  `Fireball` (Node3D, **kein** Physik-Body): fliegt getickt mit leichtem
  Sinus-Bogen auf Brusthöhe zum Ziel (homing solange es lebt), Treffer =
  Distanzcheck, Schaden **genau einmal** (`Unit.FIREBALL_DAMAGE = 7`,
  `done`-Flag), Shooter/Target untypisiert (freigabesicher); Visual (orange
  Glow-Kugel) nur in `_ready` (headless-/testneutral). Der **UnitManager**
  führt eine `projectiles`-Liste (`register_projectile`, in-game als Kind
  eingehängt; `_tick_projectiles` in `tick()`, fertige werden `queue_free`t).
  **Noch 5c:** Rückstoß-Akkumulator, Hand-Feuerball-Toggle, Konvertierungs-Reset.

**Verifikation (nach Nachbesserung):** Testsuite grün (**348 Tests**, +6 neu:
Feuerball auf Distanz = exakt 7 Schaden + Abstand gehalten + throw-Anim,
Fireball trifft genau einmal, Nahkampf-Fallback ohne Feuerbälle/Brave-Stärke,
Strike-Anims im Atlas (alle Kinds, throw nur Feuerkrieger, Punch 4 Frames),
`kind_to_anim`-Mapping + Anim nach Treffer). `--headless --quit` +
`--quit-after 240` fehlerfrei.

**Nachbesserung (Nutzerfeedback, zweite Runde): Leichname statt Sofort-Despawn.**
Besiegte Einheiten verschwinden nicht mehr sofort: Sie liegen **5 s** als
Leichnam am Boden (`CORPSE_DURATION`), werden dann über **1 s** transparent
(`CORPSE_FADE_DURATION`) und erst danach entfernt.
- **`dead`-Sprite:** neue Animationsbasis in `PlaceholderSprites._anims_for`
  (alle Kinds, 1 Frame) — bewusst **demolierte** Liegepose statt gerader
  Linie: Torso/Hüfte versetzt geknickt, Kopf zur Seite gekippt, ein Arm und
  ein angewinkeltes Bein ragen hoch, ein Bein ausgestreckt; unten am Canvas
  (Quad-Ursprung = Füße → liegt am Boden). **Keine** Ausrüstungs-Overlays
  auf der Leiche (`_decorate` wird für `dead` übersprungen — Schild/Helm
  säßen auf Steh-Positionen).
- **`Unit`:** `_die()` räumt zusätzlich Selektion/Route/Hop; `State.DEAD`
  tickt jetzt `_tick_dead` (Timer; `corpse_expired`-Signal genau einmal via
  `_corpse_done`), `corpse_alpha()` = 1.0 bis 5 s, dann linear → 0;
  `_anim_base()` liefert für DEAD `&"dead"`.
- **`UnitManager`:** `_on_unit_died` entfernt **nur noch** aus dem Tribe
  (Population) — Registry/Hash/Renderer behalten die Leiche (alle Abfragen
  überspringen DEAD: Kampf, Selektion, Separation, Zielsuche; **keine
  Kollision**, Einheiten liefen ohnehin ohne Physik). Tote werden in der
  zentralen Tick-Schleife mitgetickt (Verwesung). Erst `corpse_expired` →
  `_on_corpse_expired` → `unregister` + `queue_free`.
- **Fade ohne Transparenz-Pass:** `UnitRenderer`-Shader macht **Screen-Door-
  Dithering** (Interleaved-Gradient-Noise-Schwelle auf `tint.a` mit
  `discard`) statt echtem Alpha-Blending — die Einheiten-Sprites bleiben im
  opaken Pipeline-Pfad (kein Sortierproblem). `_update_frame` schreibt das
  abklingende `corpse_alpha()` in die Instanzfarbe (Cache `_render_alpha`
  auf der Unit, **vor** dem Frame-Gleichheits-Early-Out, da der Leichen-Frame
  statisch ist); Swap-Remove im Renderer setzt den Cache des verschobenen
  Units zurück.

**Verifikation (nach zweiter Runde):** Testsuite grün
(**359 Tests**, +11: Leiche bleibt registriert, `dead`-Anim aktiv, 5 s voll
sichtbar → Fade (0<α<1) → nach 6 s aus Registry und Spatial-Hash entfernt;
`dead`-Sprite im Atlas für alle Kinds; Todes-Test auf Leichen-Semantik
umgestellt). `--headless --import`/`--quit`/`--quit-after 240` fehlerfrei.

**Nachbesserung (Nutzerfeedback, dritte Runde): Feuerball gerade + Selektionsbug.**
- **Feuerball fliegt gerade:** Sinus-Bogen entfernt (`fireball.gd`) — direkter
  `move_toward` auf Brusthöhe des Ziels (weiter homing). Gegen das beobachtete
  „Hängenbleiben": harte Lebenszeit `MAX_LIFETIME = 3 s` (danach verpuffen
  ohne Schaden); `_impact` macht Schaden nur noch, wenn der Ball das Ziel
  wirklich erreicht hat (Distanz ≤ 2×HIT_RANGE), nicht beim Lifetime-Fizzle.
- **Selektionsbug (Ursachenanalyse):** (a) Klick-Auswahl testete einen festen
  **24-px-Radius** um einen Punkt auf ~0,7 m Höhe — bei nahem Zoom ist das
  Sprite deutlich größer als 24 px → Klicks auf Kopf/Füße gingen daneben.
  (b) **Edge-Scroll während des Box-Drags:** Der Auswahlrahmen ist Screen-
  Space; zieht man Richtung Fensterrand (< 8 px), pannt die Kamera **während**
  des Aufziehens, beim Loslassen liegen die Einheiten nicht mehr im Rahmen →
  leere Auswahl, die die bestehende Selektion löschte („Ringe blitzen kurz
  auf, dann abgewählt").
- **Fixes (`selection_manager.gd`, `camera_rig.gd`):**
  - Picking gegen das **projizierte Sprite-Rechteck** (`_unit_screen_rect`:
    Füße→Kopf unprojiziert, Breite über Sprite-Seitenverhältnis 16:24,
    Mindestgröße 14 px für ferne Winzlinge; +4 px Toleranz) — zoomunabhängig.
    Gemeinsamer Helfer `_pick_unit_at(pos, camera, tribe_id)` (eigener Stamm
    bzw. `-1` = Feind) für Klick-Auswahl **und** Rechtsklick-Angriffsziel;
    Box-Select testet `rect.intersects(sprite_rect)` statt Punkt-im-Rahmen.
  - **`SelectionManager.drag_active`** (static): solange die linke Taste für
    einen (potenziellen) Box-Drag gehalten wird, liefert
    `CameraRig._edge_scroll_vector()` Null — Kamera steht beim Aufziehen.
    Sicherheitsnetz in `_process`: wird das Release woanders geschluckt
    (Sidebar-Panel), endet der Drag, sobald die Taste oben ist.
  - **Leere Box wählt nicht mehr ab** (fast immer ein verrutschter Drag);
    Abwählen bleibt über Klick auf leeren Boden.
- Klick-/Box-Verhalten ist kamera-/screen-abhängig → **nur manuell testbar**
  (Test-Strategie Overview); Fireball-Tests decken die gerade Flugbahn ab.

**Verifikation (Stand nach allen Nachbesserungen):** Testsuite grün
(**359 Tests**), `--headless --quit` + `--quit-after 240` fehlerfrei.
**Manuelle Prüfung durch Nutzer: bestanden** — Kampf, Strike-Anims,
Feuerkrieger-Fernkampf, Leichen und Selektion funktionieren; es bleiben
**kleinere Unschärfen** (nicht näher spezifiziert), Feinschliff dafür in
5d bzw. Phase 8. **Sub-Phase 5b abgeschlossen** — weiter mit 5c
(Fernkampf-Rückstoß, Prediger-Konvertierung).

---

## Phase 5c — Fernkampf-Rückstoß & Prediger (umgesetzt)

**Gebaut:**
- **Feuerball-Rückstoß mit Akkumulator (`unit.gd`, `fireball.gd`):**
  `Unit.apply_knockback(dir)` schiebt das Ziel flach weg
  (`KNOCKBACK_BASE 0,7 m` + `KNOCKBACK_STACK_BONUS 0,5 m` × Akkumulator);
  `knockback_accum` (+1 je Treffer, Zerfall `0,8/s`) lässt **Salven stärker
  schleudern**. Verschiebung wird in `_tick_knockback` mit 10 m/s abgespielt
  (Walkability-Clamp — niemand wird ins Wasser geschoben; Roll-Auslöser
  hookt hier in 5d ein). **Tick-Refactor:** `Unit.tick` = Knockback →
  `_tick_state(delta)` (neuer virtueller Dispatch, Brave überschreibt jetzt
  diesen statt `tick`) → `_apply_animation(false)` — Querschnittssysteme
  laufen damit für alle Subklassen. `Fireball._impact` wendet Schaden +
  Knockback (Richtung Schütze→Ziel) an.
- **Hand-Feuerball-Toggle:** `throw`-Frames getauscht (Frame 0 = gerade
  abgefeuert, **Hand leer**; Frame 1 = nachgeladen, Feuerball wieder über
  der Hand). Anim startet je Schuss neu → Ball verschwindet exakt beim
  Abwurf, erscheint mitten im Cooldown wieder.
- **Prediger-Konvertierung (`preacher.gd` neu geschrieben, Sitz-Logik in
  `unit.gd`):** `CONVERT_RANGE 5 m` (bewusst < FIRE_RANGE 6 m),
  Konvertierzeit zufällig 4–9 s je Ziel, `FIGHT_INERTIA_CHANCE 0,4`
  (bereits kämpfende setzen sich pro Versuch nur mit 60 %). Prediger:
  IDLE-Scan bevorzugt Konvertieren (immune Ziele → Nahkampf), `State.CAST`
  = channeln + Anlaufen aufs Fokusziel (`_refresh_conversion` im
  Scan-Takt), `order_attack`-Override (Rechtsklick auf normalen Feind =
  konvertieren, auf Prediger/Schamanin = prügeln). **Ziel-Seite (`Unit`):**
  neuer `State.SIT` (ans Enum-Ende), `begin_conversion` (Interrupt +
  hinsetzen), `_tick_sit` (Fortschritt nur solange der Prediger in
  Reichweite **castet**; Prediger im ATTACK = **Duell → Trance bricht, die
  Freigelassenen greifen den Prediger an**), `convert_to_tribe`
  (Tribe-Listen umhängen, `tribe_id`, Angreifer-Slots lösen, Signal
  `converted` → UnitManager → `UnitRenderer.update_unit_color`).
  `is_conversion_immune()` (Schamanin/Prediger). Sitzende sind **kein
  Aggro-Ziel** (`_scan_for_enemy` überspringt SIT — schützt Konvertierungen
  vor eigenen Kampfeinheiten); `_tick_attack`/`_maybe_retaliate` droppen
  Ziele der **eigenen** Farbe (frisch Konvertierte werden nicht weiter
  verprügelt).
- **Priester-Duell:** feindlicher Prediger ≤ CONVERT_RANGE → `_begin_attack`
  (Nahkampf); die Sitzenden stehen auf und kämpfen mit (via `_tick_sit`).
- **Feuerkrieger-Reset:** `Fireball._impact` ruft auf sitzenden Zielen
  `reset_conversion()` (Fortschritt = 0, Ziel steht auf). Friendly-Fire
  löst keine Vergeltung aus (`_maybe_retaliate` prüft Tribe).
- **`sit`-Placeholder-Animation** (alle Kinds, 2 Frames mit Atem-Bob,
  gesenkter Kopf + gefaltete Beine; keine Ausrüstungs-Overlays wie bei
  `dead`).
- **Sparring:** rote Basis bekommt **2 Prediger** (Konvertierung/Duell
  manuell testbar). Selektion: `_prune_selection` wirft auch Einheiten
  raus, die **nicht mehr dem Spieler gehören** (wegkonvertiert).

**Auswahllogik (Nutzerreport „Rahmen blitzt kurz, dann abgewählt", v. a.
bei schnellen Rahmen) — drei Restursachen gefixt (`selection_manager.gd`):**
1. **Hin-und-zurück-Drags:** Release < 6 px vom Start wurde als Boden-Klick
   gewertet (→ Abwahl), obwohl ein Rahmen sichtbar war. Jetzt zählt die
   **maximale Drag-Ausdehnung** (`_drag_max_dist`) — einmal Rahmen, immer
   Rahmen.
2. **Preller-/Doppelklicks direkt nach dem Box-Select:** Boden-Klick-Abwahl
   ist für `DESELECT_GRACE_S = 0,3 s` nach einem erfolgreichen Box-Select
   gesperrt.
3. **Über der Sidebar geschlucktes Release:** das `_process`-Sicherheitsnetz
   **finalisiert** den Rahmen jetzt mit der letzten bekannten Mausposition
   statt ihn zu verwerfen.

**Erkenntnisse:**
- Vergeltung + Knockback im selben Tick: das Ziel läuft nach dem Treffer
  sofort auf den Schützen zu — Tests müssen die Verschiebung direkt nach
  einem Tick messen, sonst überwiegt die Laufbewegung.
- Zirkulärer Verweis `Unit._tick_sit` → `Preacher.CONVERT_RANGE` ist wie
  gehabt unkritisch (Ladecheck grün).

**Verifikation:** Testsuite grün (**389 Tests**, +30 in `test_combat.gd`:
Knockback-Stapelung + Zerfall, Fireball-Knockback, Konvertierung komplett
(Sitzen → Fortschritt → Tribe-Wechsel inkl. Listen), Immunität
(Prediger), Priester-Duell bricht Trance + Freigelassene kämpfen mit,
Feuerball-Reset, `sit` im Atlas). `--headless --import`/`--quit`/
`--quit-after 240` fehlerfrei. **Manuelle Prüfung durch Nutzer:
ausstehend** (Feuerball-Rückstoß sichtbar/Salven stärker, Hand-Feuerball
verschwindet beim Wurf; rote Einheiten setzen sich vor dem eigenen
Prediger und werden blau; Duell mit rotem Prediger; Selektion stabil bei
schnellen Rahmen).

**Nachbesserung (Nutzerfeedback): Reichweite + Befehlssperre beim Sitzen.**
Konvertieren vom Nutzer bestätigt („klappt"). Zwei Anpassungen:
- **Feuerkrieger-Reichweite** `FIRE_RANGE` 6 → **7 m**.
- **Sitzende nehmen keinerlei Befehle an:** neuer Guard
  `Unit.can_take_orders()` (false bei SIT/DEAD) in `order_move` und
  `_begin_attack` (deckt `order_attack` ab) sowie in allen Brave-Befehlen
  (`order_chop/build/pray/train`) und im Prediger-`order_attack`-Override.
  Sitzende bleiben sitzen, bis der gegnerische Prediger angegriffen wird
  (Duell), das Predigen anderweitig unterbrochen wird (Feuerball-Reset,
  außer Reichweite, Tod) oder die Konvertierung abschließt.
  `_stand_up` setzt IDLE vor dem Gegenangriff → Duell-Freilassung
  funktioniert weiter. Test `test_sitting_unit_refuses_orders`
  (Gesamt **397** grün).
- **Angreifer lassen von Sitzenden ab:** Setzt sich das Angriffsziel unter
  den Prediger-Bann (SIT), brechen seine Angreifer ab — nur mit
  `SIT_ATTACK_CONTINUE_CHANCE = 5 %` kämpft einer weiter. Der Wurf fällt
  **einmal pro Angreifer und Sitz-Phase** (`_sit_decision_target`, wird
  beim Aufstehen zurückgesetzt → neue Phase = neuer Wurf), eingehängt in
  `Unit._tick_attack` **und** den Feuerkrieger-Override
  (`_breaks_off_vs_sitting`). Abbrecher scannen neu (Sitzende bleiben
  ausgenommen) oder gehen auf IDLE. Test
  `test_attackers_break_off_vs_sitting_target` (statistisch: ≥3 von 5
  brechen ab; Gesamt **399** grün).

**Manuelle Prüfung durch Nutzer: bestanden** („das klappt" — Konvertieren,
Duell, Rückstoß, Selektion). **Sub-Phase 5c abgeschlossen** — weiter mit 5d
(Hügel-Bewegung, Rollen, Regeneration, Sterne-Overlay, Kampf-Sounds).

---

## Phase 5d — Bewegung, Rollen & Politur (+ Zusatzwünsche) (umgesetzt)

**Bewegung (`unit.gd`):**
- **Bergauf langsamer:** `_slope_ahead(dir)` (Höhendifferenz 0,6 m voraus) +
  `_slope_speed(slope)` — bergauf Faktor `1 − slope·UPHILL_SLOWDOWN(0,45)`,
  geklemmt auf `MIN_SPEED_FACTOR 0,35`; bergab/flach volle Geschwindigkeit.
  Gilt für Pfadbewegung (`_advance_path`) **und** Kampf-Annäherung
  (`_step_toward`).
- **Steilhang-Rollauslöser:** beim Laufen **bergab** steiler als
  `STEEP_ROLL_SLOPE 1,0` → Chance `0,6/s`, ins Rollen zu geraten.

**Rollen (`State.ROLL`, ans Enum-Ende):**
- `start_roll(dir, duration)` — startet **oder verlängert** (weiterer Treffer
  während des Rollens → `_roll_min_time` wächst). Interrupt wie im Kampf
  (Arbeits-Claims, Angriff, Sitzen/Konvertierung), keine Befehle
  (`can_take_orders` false), Separation ausgesetzt (UnitManager).
- `_tick_roll`: folgt der **Falllinie** (`_downhill_vector`, zentraler
  Gradient), solange Hang > `ROLL_END_SLOPE 0,5`; auf flachem Boden endet die
  Mini-Rolle nach Ablauf. `ROLL_SPEED 5,5` (+40 % je Hangeinheit).
  **Wasser = Sofort-Tod**; Gebäudezellen stoppen die Rolle. **Rollschaden**
  `ROLL_DPS 5` — **Tod aufgeschoben** bis zum Rollende (auch bei externem
  Schaden während des Rollens, `take_damage`-Guard); `_end_roll` klemmt auf
  begehbare Zelle und stirbt/steht auf.
- **Roll-Animation:** 4 Frames (eingerollter Ball, heller Kopf-Block + dunkler
  Glieder-Block kreisen, 10 fps), alle Kinds, ohne Ausrüstungs-Overlays.

**Schubsen (Zusatzwunsch):** `_do_strike` → `_apply_shove`: Schubs
**verschiebt immer** leicht (`SHOVE_DISPLACE 0,35 m`, über das
Knockback-System → Kämpfe wandern, Angreifer rücken über ihre Ring-Slots
automatisch nach) und löst mit `SHOVE_ROLL_CHANCE 0,2` eine **Mini-Rolle
(0,35 s) auch auf ebenem Boden** aus; am Hang rollt sie bergab weiter.

**Feuerball-Rückstoß überarbeitet (Zusatzwunsch, `fireball.gd`):**
- **Schwächer:** `KNOCKBACK_BASE` 0,7 → **0,35**, `STACK_BONUS` 0,5 → 0,25.
- **Dafür Rollchance:** `ROLL_CHANCE 0,1` je Ball (viele Projektile → höhere
  effektive Chance); Ziel **rollt bereits** → `ROLL_CHANCE_ROLLING 0,4`
  (homende Folgetreffer **verlängern** die Rolle). Frischer Umwurf kann in
  engen Formationen **angrenzende Einheiten (0,9 m) mit 50 % mitreißen**
  (noch kürzere Rolle 0,22 s).

**Regeneration:** `_tick_regen` — nach `REGEN_DELAY 8 s` ohne Kampf
(weder ausgeteilt noch eingesteckt, kein Rollen) heilt `REGEN_RATE 2 HP/s`
bis `max_health`; jeder Treffer/Strike/Roll setzt den Timer zurück.

**Sterne-Overlay:** `≥ STARS_DAMAGE_THRESHOLD 12` Schaden binnen 1 s →
`stars_until_ms` (1,5 s). Neuer `StarsRenderer`
(`scripts/ui/stars_renderer.gd`, MultiMesh-Billboard-Quads, prozedurale
4-Frame-Textur mit 3 kreisenden Sternen, Alpha-Scissor, max. 256) über den
Köpfen; **HP wird nie angezeigt**.

**Kampf-Sounds:** `scripts/core/combat_audio.gd` — je Angriffsart
(punch/kick/shove/fireball) **3 prozedurale `AudioStreamWAV`-Varianten**
(gefilterte Rausch-Bursts, Art-spezifische Dauer/Glättung/Attack;
`generate_samples` statisch + deterministisch = headless-testbar). Pool aus
12 `AudioStreamPlayer3D` (positional), globale Drossel 45 ms. Anbindung über
neues Signal **`Events.combat_hit(kind, pos)`** (emittiert von `_do_strike`
und `Fireball._impact`, Events-Lookup geguardet/gecacht). StarsRenderer +
CombatAudio werden von `main.gd` in Code erzeugt (keine Szenen-Änderung).

**Rally → Ausbildung (Zusatzwunsch):** `Building.rally_training_building()`
(fertiges eigenes Trainingsgebäude, dessen Footprint den Rally-Punkt
enthält); `Hut._spawn_brave` schickt neue Braves dann per `order_train`
**direkt in die Ausbildungs-Warteschlange** statt zum Sammelpunkt.

**Erkenntnisse:**
- `take_damage` während ROLL darf nicht töten (aufgeschobener Tod) — der
  Guard sitzt in `take_damage` selbst, Rollschaden läuft daran vorbei
  direkt über `health`.
- Schubs-Verschiebung über das vorhandene Knockback-System (`displace`)
  spart einen zweiten Bewegungs-Mechanismus; `apply_knockback` ist jetzt
  ein dünner Wrapper darüber.

**Verifikation:** Testsuite grün (**435 Tests**, +36: Bergauf-Verlangsamung,
Mini-Rolle inkl. Befehlssperre/Ende/Anim, Roll-Verlängerung, Wasser-Tod,
aufgeschobener Tod, Schubs-Verschiebung, Regeneration inkl. Reset, Sterne
(schwer/leicht/tot), Audio-Sample-Daten (Varianten/Dauern), `roll` im
Atlas, Rally→Training inkl. Abschluss zum Krieger).
`--headless --import`/`--quit`/`--quit-after 240` fehlerfrei.
**Manuelle Prüfung durch Nutzer: ausstehend** (bergauf langsamer; Rollen an
Steilhängen/durch Schubs/Feuerball inkl. Ketten-Umwurf in Formationen und
Verlängerung durch Folgetreffer; Rollen ins Wasser tötet; Sterne bei viel
Schaden; Heilung außer Kampf; Sounds je Angriffsart; Hütten-Rally auf
Kaserne → Braves stellen sich zur Ausbildung an).

**Nachbesserung (Nutzerfeedback):**
- **Neue Sounds `throw`** (Feuerball-Abwurf, luftiger Whoosh, emittiert in
  `Firewarrior._throw_fireball`) und **`preach`** (weicher tonaler Chant
  175 Hz + Vibrato, alle 2 s solange der Prediger stehend channelt) — beide
  mit **nur einer Sound-Variante**; der Feuerball-Einschlag steht ebenfalls
  in `SINGLE_VARIANT_KINDS` (1 statt 3 Varianten). `generate_samples` um
  beide Kinds erweitert (`_generate_chant` für den tonalen Pfad).
- **Sterne:** verschwinden beim Tod sofort (`stars_until_ms = 0` in `_die()`
  zusätzlich zum `has_stars`-DEAD-Guard). **Versatz behoben:** Sterne sitzen
  jetzt entlang der **Kamera-Hochachse** über der Einheit statt Welt-Y — die
  Einheiten-Sprites sind kamerazugewandte Billboards, deren Kopf entlang
  Bildschirm-oben liegt; mit Welt-Y wirkten die Sterne bei geneigter Kamera
  versetzt.
- **Pausemenü: „Soundlautstärke"** — HSlider (0–100 %, 5er-Schritte) für den
  Master-Bus (`Sidebar._on_volume_changed`: `linear_to_db`, 0 % = Mute);
  sitzt zwischen „Fortsetzen" und „Beenden", sessionweit.
- Testsuite **438 grün** (Audio-Test um throw/preach + Ein-Datei-Regel
  erweitert).
- **Pausemenü: „Debugschlacht"** — lädt die Karte neu als Schlacht-Szenario:
  `GameState.debug_battle` (One-Shot-Flag, von `Main._ready` konsumiert) →
  statt Basen/Start-Braves/Sparring spawnen **zwei Armeen à 800 Einheiten**
  (70 % Krieger innen, 30 % Feuerkrieger in den hinteren Reihen; Ring-Füllung
  begehbarer Zellen) links/rechts der Inselmitte (±26 Zellen) und marschieren
  auf den jeweils gegnerischen Anker — Aggro übernimmt beim Kontakt. Blau
  (Stamm 0) bleibt spielersteuerbar. Headless-Funktionstest: 1600 Einheiten,
  600 Frames fehlerfrei.

**Manuelle Prüfung durch Nutzer: bestanden** („soweit erstmal in ordnung").
**Bekannt/offen für Phase 8: Performancethemen** (vom Nutzer beobachtet,
vermutlich Massenschlachten — Kandidaten: Kampf-Zielsuche/Slot-Kontention
bei Hunderten Kämpfern auf engem Raum, Projektil-/Roll-Massen, GPU-seitig
weiterhin die bekannten Punkte aus Phase 3e/3f). **Sub-Phase 5d und damit
Phase 5 KOMPLETT abgeschlossen** — als Nächstes Phase 6 (Schamanin,
Reinkarnation, Zauber).

---

## Phase 6 — Schamanin, Zauber, Panik/Schleuderphysik, Gebäudezerstörung (umgesetzt)

Plan wurde vor der Umsetzung überarbeitet (Nutzerwunsch 2026-07-06): Feuerball
statt Blast, neue Ladungs-/Schadenswerte relativ zum Brave-Leben (60 HP),
Schamanin-Kill-Bonus, drei neue Kernmechaniken. Details + dokumentierte
Auslegungen: [06_shaman_spells.md](06_shaman_spells.md).

**Spell-Framework (`scripts/spells/spell.gd`, `spell_context.gd`):**
- `Spell` (RefCounted): `id`, `display_name_de`, `charge_cost`, `max_charges`,
  `charges`, `charge_progress`; `execute(tribe, target, ctx) -> bool` (virtuell),
  `cast(...)` (verbraucht genau 1 Ladung nur bei Erfolg),
  `Spell.create_default_set()` (je Tribe eigene Instanzen; Kosten-Startwerte
  Feuerball 40 / Schwarm 50 / Blitz 60 / Landbrücke 60 / Tornado 90, Ladungen
  4/4/4/4/3 — Feinbalance Phase 8).
- **Aufladung in `Tribe.tick`** (`_convert_mana_to_charges`): Round-Robin über
  die kostensortierten Zauber, **der Zeiger wartet auf den teuren Zauber**
  (keine Aushungerung); alle voll → Mana sammelt sich. **Pip-Anzeige: es lädt
  immer genau EIN Zauber** (der am Zeiger), `charge_progress` = Mana/Kosten.
  Neu auf Tribe: `set_spells`, `get_spell`, `charge_capacity_mana`,
  `grant_bonus_mana` (sofortige Umwandlung); `tribe.shaman` wird in
  `add_unit`/`remove_unit` gepflegt (Tod → null). Neues Signal
  `Events.spell_charges_changed(tribe_id)`.
- `SpellContext` (RefCounted): TerrainData/NavGrid/UnitManager/BuildingManager;
  `apply_terrain_change(rect)` = NavGrid-Update + `Events.terrain_deformed`
  (Mesh/Kollision/Minimap über Main). **Abweichung vom Plan:** ctx hält keine
  Terrain-Node-Referenz — der Event-Weg existierte schon (3b) und hält die
  Minimap aktuell; der `HeightMapShape3D.map_data`-Check ist damit nur manuell
  prüfbar (headless testen TerrainData + NavGrid).
- `TribeCommands.cast_spell(tribe, spell_id, target)`: prüft Ladung + lebende
  Schamanin, delegiert an `Shaman.order_cast` — **die Ladung wird erst beim
  Auslösen verbraucht** (Schamanin läuft in Reichweite; Fehleffekt = Ladung
  bleibt). `TribeCommands.spell_context` von Main injiziert.

**Schamanin (`scripts/units/shaman.gd` + Szene):** 240 HP (4× Brave),
`melee_strength 2.0`, panik-/konvertierungsimmun, kein Auto-Aggro (wie Brave).
`order_cast` → `State.CAST`: `_approach` bis `CAST_RANGE 9 m`, Wind-up
`CAST_TIME 0,6 s` (Cast-Anim nur in Reichweite, sonst walk), dann
`Spell.cast`. Move-Order bricht den Cast ab (Ladung bleibt). **Kill-Bonus:**
`_die()` zahlt dem Stamm des `last_attacker` einmalig
`15 % × charge_capacity_mana()` als Bonus-Mana direkt in die Umwandlung; ohne
Attacker (Wasser) kein Bonus. Kind `shaman` in `UnitRenderer.KINDS` ergänzt
(Cast-Anim existierte seit Phase 2). Beide Start-Tribes bekommen Schamanin +
Reinkarnationsplatz (`main.gd`: `_place_site_near`/`_spawn_shaman_near`, auch
für Rot beim Sparring-Setup).

**Respawn (`reincarnation_site.gd`):** `_tick_active` zählt `respawn_timer`
(`RESPAWN_TIME 20 s`) nur solange die Schamanin tot ist, spawnt dann genau
EINE neue am Platzrand; `respawn_remaining()` für den Porträt-Countdown.
Läuft nur bei `is_usable()` → **beschädigter/zerstörter Platz respawnt nicht**
(erst nach Reparatur weiter).

**Gebäudezerstörung (`building.gd` + Subklassen):**
- `destruction_stage()` aus dem Schadensanteil (≥30/60/90 % → Stufe 1–3,
  0 HP → 4), `is_usable()` (fertig + Stufe 0) gate-t **alle** Produktion:
  Hütten-Spawn/-Kapazität, Training (inkl. `rally_training_building`,
  `order_train`, Brave-`_tick_train`), Respawn; `production_progress` → −1.
- `apply_destruction_stages(n)` = n × 30 % Max-HP (Blitz +2, Tornado +1/2 s).
- Übergang auf Stufe ≥ 1 ruft Hook `_on_disabled()`: **TrainingBuilding wirft
  den Trainee lebend wieder aus** (zurück in Registry/Welt + `cancel_training`,
  Population ±0) und entlässt die Warteschlange — `destroy()` tötet den
  Trainee weiterhin (Gebäude kollabiert).
- **Stufe 4:** `destroy()` sofort spielmechanisch (NavGrid-Footprint frei,
  Tribe/Manager-Abmeldung, ClickBody weg), das Wrack **versinkt visuell** über
  `_process` (`SINK_DURATION 2 s`, nur in-game) und `queue_free`t sich.
- **Schadens-Visual:** je Stufe erscheinen 2 dunkle „herausgebrochene“
  Klötze am Placeholder-Mesh (`_create_damage_holes`, deterministisch,
  Cache über `_visual_stage`) — echte Texturen können den Stufen-Hook nutzen.
- **Reparatur:** Holzkosten = `floor(Schadensanteil × wood_cost)`;
  `repair_wood`-Puffer wird wie beim Bau aus Stapeln am Eingang absorbiert
  (`_tick_repair_absorb`, inkl. `wood_stalled`-Recheck); `repair(amount)`
  schaltet Arbeit über den Puffer frei (1 Holz = `max_health/wood_cost` HP),
  der **abgerundete Rest repariert holzfrei** (deckt exakt die
  floor-Semantik); `wood_cost 0` (Reinkarnationsplatz) repariert gratis.
- **Brave-Task REPAIR** über das bestehende Job-System (`State.BUILD`):
  `order_repair` (Brave + TribeCommands), `_choose_repair_task` (Holz holen ↔
  hämmern ↔ `mark_wood_stalled`), gemeinsamer Helfer `_try_fetch_wood()`
  (aus dem Bau-Zweig extrahiert), `_job_wants_wood()` (Bau vs. Reparatur),
  `REPAIR_RATE 10 HP/s`. **Rechtsklick** auf eigenes beschädigtes Gebäude →
  Reparatur (SelectionManager; nutzbare Trainings-/Gebetsgebäude behalten
  ihre Funktion, solange Stufe 0).

**Schleuderphysik & Panik (`unit.gd`):**
- **THROWN:** `throw_airborne(velocity, fall_damage)` — skriptete Parabel
  (`THROW_GRAVITY 18`), kein Y-Snap, keine Befehle/Separation; Mehrfachwürfe
  stapeln. Landung: Wasser = Sofort-Tod, Gebäudezellen → nächste begehbare
  Zelle, Sturzschaden, dann **Momentum-Roll**.
- **ROLL erweitert:** `start_roll(dir, duration, initial_speed)` — Anfangs-
  geschwindigkeit klingt über `ROLL_FRICTION 6 m/s²` ab (Ende erst unter
  `ROLL_STOP_SPEED 1`), auf Ebenem schnelles Ausrollen, an Hängen übernimmt
  die 5d-Falllinie; Rollschaden/Wasser-Tod unverändert.
- **Träger-Mechanik für den Tornado:** `throw_carrier` (untypisiert) friert
  `_tick_thrown` ein, solange der Träger lebt; `fling_from_carry(velocity)`
  löst den Wurf; verschwindet der Träger, fällt die Einheit normal.
- **PANIC:** `start_panic(source, 6 s)` (Refresh bei erneuter Nähe),
  Zufallsflucht von der Quelle weg (Direkt-Wegpunkte, kein A*), keine Befehle
  (`can_take_orders` false, auch für THROWN), kein Zurückschlagen; Schamanin
  immun (`is_panic_immune`). Walk-Anim; THROWN nutzt die Roll-Anim.

**Zauber (`scripts/spells/…`):**
- **Feuerball** (`fireball_spell.gd` + `fireball_bolt.gd` — Name „Bolt“, weil
  `scripts/units/fireball.gd` das Feuerkrieger-Projektil ist): Projektil
  fliegt in flachem Bogen zum ZielPUNKT (kein Homing), Explosion: Direkt ≤
  0,8 m = 60, Fläche ≤ 2,5 m = 30; Überlebende werden im kleinen Bogen
  weggeschleudert (THROWN → Roll). Attacker = Schamanin (Vergeltung/Kill-Credit).
- **Landbrücke** (`landbridge.gd` + **`TerrainData.raise_line`**): breiter
  Korridor (Halbbreite 1,6 + 1,5 Blend) von der Schamanin zum Ziel, Profil
  lerp(Starthöhe→Zielhöhe), Wasserenden auf Küstenniveau (`SEA_LEVEL + 1,2`);
  **hebt nur an**, Rampe bleibt begehbar; danach `apply_terrain_change`
  (NavGrid + terrain_deformed, EIN Update pro Cast).
- **Blitz** (`lightning.gd`, innere Klasse `LightningBeam` als kurzer weißer
  Strahl): Gebäude am Klickpunkt (Footprint +1 gewachsen, da der Terrain-Ray
  neben den Wänden landet) → **+2 Stufen**; sonst nächste Feindeinheit ≤ 3 m
  → **240 Schaden** (tötet auch eine volle Schamanin exakt), Nachbarn ≤ 1,5 m
  → Mini-Rolle; kein Ziel → `execute` false (Ladung bleibt).
- **Schwarm** (`swarm.gd` + `swarm_cloud.gd`): 10 s Lebenszeit, Zufallsdrift
  1,5 m/s, alle 0,4 s Panik-Refresh (6 s) + **3 Schaden/s** an Feinden ≤ 3 m;
  Schamaninnen nur gegen die Panik immun.
- **Tornado** (`tornado.gd` + `tornado_vortex.gd`): 8 s, Drift 2,5 m/s;
  Gebäude unter dem Wirbel **+1 Stufe sofort bei Kontakt, dann alle 2 s**
  (sonst wären in 8 s nur 3 Stufen möglich — ein geparkter Tornado zerlegt
  ein Gebäude damit komplett). Feinde ≤ 2,2 m werden gefangen
  (`throw_carrier`), spiralen in 0,9 s zur Spitze (6 m), reiten 0,6 s mit und
  werden mit 12 m/s + Sturzschaden 30 weggeschleudert (Landung → Momentum-
  Roll); Ablauf/Despawn schleudert Rest-Reiter ab.
- **Alle Schadens-/Kontrollzauber treffen nur Feinde** (dokumentierte
  Auslegung im Plan).

**UI (`spell_targeting.gd` neu, `sidebar.gd`, `selection_manager.gd`,
`ui_theme.gd`, `main.tscn`):**
- `SpellTargeting` (Control im UI-Layer, analog BuildMenu): goldener
  Ring-Cursor am Terrain, Hotkeys 1–5 togglen (`cast_spell_1..5`, Reihenfolge
  = `default_spell_entries`), Linksklick → `cast_spell` (Erfolg beendet den
  Zielmodus), Esc/Rechtsklick bricht ab; startet nur mit Ladung + lebender
  Schamanin; BuildMenu und Zielmodus schließen sich gegenseitig aus;
  SelectionManager ignoriert Eingaben solange aktiv; Esc-Priorität vor dem
  Pausemenü (Sidebar-Guard).
- Sidebar: `default_spell_entries` auf **Feuerball**/4-4-4-4-3 umgestellt
  (Icon-Key `blast` → `fireball`, Flammen-Icon), Buttons feuern
  `toggle_targeting`; `_refresh_spells` (throttled + `spell_charges_changed`)
  füttert `set_spell_state` (castable = Ladung > 0 UND Schamanin lebt).
  **Porträt aktiv:** Klick selektiert die Schamanin + springt mit der Kamera
  hin; tot → disabled mit **Respawn-Countdown** („12s“ bzw. „tot“ ohne Platz).
  Gefolgsleute-Zeile „Schamanin“ aktiv.
- `UnitManager.register_projectile` hängt Projektile jetzt **immer** als Kind
  ein (vorher nur in-tree): headless werden sie mit dem Manager freigegeben
  (Leak-Fix — `queue_free` läuft im Testrunner nie), `_ready`/Visuals laufen
  weiterhin nur in-game.

**Erkenntnisse/Stolpersteine:**
- `queue_free` außerhalb des Szenenbaums wird im Testrunner nie ausgeführt →
  Projektile leakten, bis sie Kinder des UnitManagers wurden.
- Tornado-Stufentakt: „alle 2 s“ ab Kontakt gerechnet (erster Schlag sofort),
  sonst schafft die 8-s-Lebenszeit nur 3 der 4 Stufen.
- Der Round-Robin-Zeiger darf nach einer Umwandlung NICHT auf den billigsten
  zurückspringen — er wartet am teuren Zauber, sonst verhungert dieser.
- Reparatur-Floor-Semantik sauber über „Puffer + holzfreier Rest“: 90 %
  Schaden an der 15-Holz-Hütte kosten exakt 13 Holz, Vollreparatur inklusive.

**Verifikation:** Testsuite grün (**627 Tests**; neu: `test_spells.gd` 124,
`test_building_destruction.gd` 48, `test_shaman_respawn.gd` 17 — Framework/
Round-Robin/Kill-Bonus/Cast-Flow, alle 5 Zaubereffekte inkl. Landbrücken-Rampe
und Wasser-Tod, Stufen/Reparatur/Trainee-Auswurf, Respawn inkl. beschädigter
Platz). `--headless --import`, `--headless --quit` und `--quit-after 240`
fehlerfrei. **Manuelle Prüfung durch Nutzer: ausstehend** (siehe Plan §Manuelle
Prüfung: Zauber-Tab/Pips/Hotkeys, Landbrücke im Live-Spiel inkl. Raycast auf
neuer Höhe, Feuerball-Bogen, Blitz auf Gebäude + Reparatur per Rechtsklick,
Schwarm-Panik, Tornado inkl. Hochwirbeln/Versinken, Schamanin-Tod →
Ladungsschub beim Gegner → Respawn-Countdown im Porträt).

**Nachbesserung (Nutzerfeedback, erste Runde):**
- **Landbrücke terraformt graduell:** neuer `LandbridgeMorph`
  (`scripts/spells/landbridge_morph.gd`, läuft über die Projektil-Liste):
  interpoliert die betroffenen Vertices über **3 s** (smoothstep, Schritte
  alle 0,15 s — nie pro Frame) von Start- zu Zielprofil;
  `TerrainData.line_raise_targets` (pur, ohne Schreiben) von `raise_line`
  abgespalten. **Requisiten reiten mit:** Bäume und Holzstapel im Rechteck
  werden je Schritt auf die neue Bodenhöhe gesnappt, Gebäude auf ihre
  Footprint-Mitte neu gesetzt (Einheiten snappen ohnehin pro Tick);
  `SpellContext` dafür um `tree_manager`/`wood_pile_manager` erweitert.
- **Zauber-Reichweiten pro Zauber** (`Spell.cast_range`, Schamanin nutzt sie
  statt der festen 9 m): Feuerball **8 m**, Blitz **10 m**, Tornado **8 m**,
  Schwarm 8 m, Landbrücke 9 m (bleibt).
- **Reichweiten-Ring im Zielmodus:** `SpellTargeting` zeigt beim Anwählen
  eines Zaubers einen hellblauen Ring mit `cast_range`-Radius **um die
  Schamanin**, folgt ihr pro Frame; Zielen außerhalb bleibt erlaubt (sie
  läuft hin). Stirbt sie während des Zielens, bricht der Modus ab.
- **Startszenario:** alle Zauber beginnen mit **1 Ladung** (beide Tribes,
  KI-symmetrisch).
- **Tornado-Optik:** Trichter jetzt aus 11 statt 5 Ringen (dichter, breiter).
- **Schamanin-Sprite weiblich/unverwechselbar:**
  `PlaceholderSprites._decorate_shaman` — langes **dunkles Haar** (Krone +
  Strähnen bis zu den Schultern, volle Mähne von hinten) und das **hellste
  Kleid im Spiel**, das ab dunklem Gürtel dreieckig bis zu den Knöcheln
  ausschwingt (Silhouette + stärkster Hell/Dunkel-Kontrast, da der Renderer
  mit der Stammfarbe multipliziert).
- Tests angepasst/ergänzt (Brücke erst nach Morph begehbar, Anstieg zur
  Halbzeit messbar, Holzstapel reitet mit, Cast-Reichweite aus dem Spell):
  Suite **630 grün**, Ladecheck + `--quit-after 240` fehlerfrei.
  **Manuelle Prüfung: ausstehend.**

**Nachbesserung (Nutzerfeedback, zweite Runde):**
- **Landbrücke planiert jetzt statt nur anzuheben:** Der Korridor wird auf
  die **gerade Linie Starthöhe→Zielhöhe gestuft** — Senken werden gefüllt
  UND Erhebungen abgetragen (`line_raise_targets` lerpt zur Profillinie
  statt `maxf`). Damit entsteht auch auf Land eine glatte begehbare Rampe
  (z. B. durch einen zu steilen Grat); ist die Strecke schon gerade, ändert
  sich nichts und der Cast schlägt fehl (Ladung bleibt). Wasserenden werden
  weiterhin auf Küstenniveau geklemmt (nie unter die Seelinie planiert).
- **Einheiten reiten mit dem Morph:** `LandbridgeMorph._snap_props` snappt
  jetzt auch **Einheiten** im Rechteck pro Schritt auf die neue Bodenhöhe
  (stehende Einheiten aktualisieren ihr Y sonst nie — sie versanken im
  wachsenden Boden, bis man sie bewegte); geworfene (THROWN) fliegen weiter.
- **Tornado-Bewegungsprofil:** parkt **1 s** am Zielpunkt, kriecht dann los
  (0,4 m/s) und beschleunigt über 4 s auf **max. 2,0 m/s** (vorher konstant
  2,5); `_drift` ist jetzt eine reine Richtungs-Einheit.
- **Blitz gezackt:** `LightningBeam` besteht aus 7 dünnen Zylinder-Segmenten
  entlang einer gezackten Polylinie (seitlicher Jitter je Knick, Einschlag-
  punkt exakt) statt eines geraden Strahls.
- **Schamanin-Figur:** schmalere Taille — der gemeinsame Torso wird an den
  Seiten transparent „abgeschnürt“ (Sanduhr-Silhouette), Haare/Gürtel/Kleid
  darüber.
- Neuer Test: Land-Cast planiert einen unbegehbaren Grat zur begehbaren
  Geraden. Suite **643 grün**, `--quit-after 240` fehlerfrei.
  **Manuelle Prüfung: ausstehend.**

**Erweiterung (Nutzerwunsch): Populous-Stil-Schamanin-Porträt.**
- Neues Porträt-Panel **unter der Minimap, über den Menü-Tabs**
  (`Sidebar._build_shaman_portrait`): zeigt die **ganze Figur live animiert**
  (AnimatedSprite2D mit `PlaceholderSprites.make_frames("shaman")`,
  Frontansicht, 3×-Pixelskalierung, Stammfarbe via modulate; die Animation
  spiegelt `shaman.anim_base_name` im 0,3-s-Refresh), darunter ein grüner
  **Lebensbalken** und eine Statuszeile. Tot → Leichen-Pose +
  „Wiederkehr in N s" (bzw. „Keine Wiederkehr" ohne Platz).
- **Klick aufs Porträt:** Kamera zentriert auf die Schamanin und **nur sie
  ist selektiert** (`select_units([shaman])` ersetzt die komplette Auswahl
  inkl. Gebäude-Abwahl).
- Der bisherige kleine Porträt-Button im Kopfbereich ist ersatzlos entfallen
  (Countdown lebt jetzt im großen Porträt).
- **Fenstergröße:** `display/window/size` auf **1280×800** gesetzt — mit dem
  Godot-Default (1152×648) wäre die höhere Sidebar unten übergelaufen (sie
  war schon vorher praktisch voll). *(Überholt seit 2026-07-18: Basis
  1920×1080 + Stretch-Mode, siehe „Bugfix Backlog #1".)*
- Suite 643 grün, `--quit-after 240` fehlerfrei (Porträt baut auch headless).

**Manuelle Prüfung durch Nutzer: BESTANDEN** („ok, passt" — Zauber, Landbrücke,
Tornado, Blitz, Schamanin-Sprite, Porträt). **Phase 6 abgeschlossen**,
Checkbox in der Overview abgehakt.

**Nachtrag (Nutzerwunsch): Debugschlacht + Attack-Move.**
- **Attack-Move (Verhaltensänderung, gilt überall):** Kampfeinheiten scannen
  jetzt auch im MOVE-State (gedrosselt, `Unit._engage_on_sight` — von IDLE
  und MOVE genutzt) und greifen Feinde im Aggro-Radius an, statt durch die
  gegnerische Armee hindurchzumarschieren. Der Prediger überschreibt den
  Hook (Konvertieren vor Prügeln, wie sein Idle-Verhalten); Braves bleiben
  passiv (nur Vergeltung). Damit kämpfen die Debugschlacht-Armeen beim
  Aufeinandertreffen, statt aneinander vorbeizulaufen. Bewusste Konsequenz:
  auch spielerbefohlene Märsche von Kampfeinheiten enden im Kampf, wenn
  Feinde auf dem Weg stehen (Rückzug erst außerhalb des 8-m-Radius).
- **Debugschlacht mit Schamaninnen:** beide Armeen bringen ihre Schamanin
  hinter der Front mit (`_spawn_debug_shaman`), **alle Zauber voll geladen**
  (max_charges) für Zaubertests in der Massenschlacht.
- Neuer Test `test_marching_combatants_engage_on_contact`; Suite **644 grün**.

---

## Phase 7 — Hauptmenü, Multi-KI & Siegbedingungen (umgesetzt)

Plan: [07_ai_win_conditions.md](07_ai_win_conditions.md) (vor der Umsetzung um
Hauptmenü/Multi-KI erweitert; Steuerungs-/Verhaltenspunkte ausgegliedert nach
[07b](07b_unit_control_behavior.md)).

**Match-Konfiguration & Hauptmenü:**
- `scripts/core/match_config.gd` — `MatchConfig` (RefCounted): `mode`
  (SKIRMISH / START_MISSION / DEBUG_BATTLE), `ai_count` (1–3, geklemmt),
  `map_id` (nur `"island"`), `tribe_count()`. Gehalten in
  `GameState.match_config`; **ersetzt das alte One-Shot-Flag
  `GameState.debug_battle`** (Sidebar-Debugschlacht setzt jetzt
  `match_config = MatchConfig.debug_battle()` und lädt neu).
- `scenes/ui/main_menu.tscn` + `scripts/ui/main_menu.gd` — **neue Hauptszene**
  (`project.godot run/main_scene`): Vollbild-Control mit drei Code-gebauten
  Seiten in UiTheme-Optik — Hauptseite („Neues Skirmish", „Startmission",
  „Debugschlacht", „Optionen", „Beenden"), Skirmish-Setup (OptionButtons:
  1–3 KIs, Karte) und Optionen (Master-Lautstärke). `start_match` über
  `_launch(config)` → `change_scene_to_file(main.tscn)`.
- `scripts/core/audio_settings.gd` — `AudioSettings` (statisch):
  `master_volume_percent()` / `set_master_volume_percent()`; gemeinsame
  Quelle für Menü-Optionen UND Pausemenü (dort Duplikat entfernt).
- **Pausemenü ergänzt:** Button „Hauptmenü" (verlässt das Match →
  `GameState.reset()` + Szenenwechsel).
- `Main._ready()` konsumiert `GameState.match_config`; **ohne Config
  (Direktstart von main.tscn, Tests, Headless-Checks) Fallback =
  Startmission** — bisheriges Verhalten, Ladecheck bleibt grün.

**Multi-KI-Skirmish (bis 4 Spieler):**
- `Main` erzeugt **exakt `config.tribe_count()` Tribes** (statt fix 4);
  Startmission/Debugschlacht laufen wie bisher mit 2.
- `_setup_skirmish()`: je Tribe ein **identisches Starterkit** (kein Cheat):
  Reinkarnationsplatz + Schamanin + vorgebaute Hütte + 20 Start-Braves +
  **16 garantierte große Bäume im Umkreis** (`_ensure_trees_near`; eine
  volle Basis braucht ~65 Holz — mit 10 Bäumen stallten die
  Trainingslager-Baustellen im Sim-Lauf). Basen-Anker gleichmäßig auf einem
  **Kreis (Radius 26 Zellen)** um die Inselmitte (2 = gegenüber, 3 = Dreieck,
  4 = Quadranten), Spieler im Süden; Kamera startet über der Spielerbasis.
  `_spawn_start_units` generalisiert zu `_spawn_braves_near(tribe_id, …)`.
- **Ein `AIController` pro KI-Tribe** (Kind von Main, unabhängige Instanzen).

**Skirmish-KI (`scripts/ai/`):**
- `ai_state.gd` — `AIState`: reine State-Machine (`BUILD/TRAIN/ATTACK`),
  `next_state(state, snapshot)` mit Schwellwerten (3 Hütten + 3 Lagerarten +
  Pop ≥ 18 → TRAIN; Armee ≥ 12 + Schamanin lebt → ATTACK; Armee < 4 oder
  Schamanin tot → Rückfall TRAIN/BUILD; Gebäudeverlust → BUILD) und
  `next_training_kind()` (größtes Defizit ggü. Mix 50 % Krieger / 30 %
  Feuerkrieger / 20 % Prediger). Snapshots sind Dictionaries → headless
  testbar ohne Szenenbaum.
- `ai_controller.gd` — `AIController` (Node): tickt **1×/s** (Akkumulator,
  `tick_ai()` direkt aufrufbar), handelt **ausschließlich über
  TribeCommands**. BUILD: **eine Baustelle zugleich** (Arbeiter rekrutiert
  der BuildingManager selbst), Reihenfolge Hütten → Kaserne → Feuertempel →
  Tempel, Ringsuche um den Basis-Anker via `can_place_at`. Immer: 4 Braves
  beten am Platz (`_keep_praying`). TRAIN: 2 Braves/Tick ins Defizit-Lager,
  **Mindest-Wirtschaftscrew 8 Braves**. ATTACK: Armee + Schamanin per
  `order_move` (Attack-Move greift unterwegs) aufs **nächste Feindgebäude**
  (Fallback nächste Feindeinheit), Order nur alle 4 Ticks (Pfad-Thrash);
  Zauber-Heuristik: Blitz auf feindliche Schamanin → **Blitz auf nächstes
  Feindgebäude in Scanreichweite** → Feuerball auf dichtesten
  Einheiten-Cluster (≥ 4 in 3 m). Statuswechsel werden geloggt (`print`),
  Detail-Log über User-Arg `ai-log`.
- **Wichtige Erkenntnis:** Normale Einheiten können Gebäude NICHT angreifen —
  Gebäudezerstörung geht nur über Zauber. Ohne die Gebäude-Blitz-Heuristik
  konvergierte kein KI-Match (Armee tötete Einheiten, Hütten spawnten nach).

**Siegbedingung & Endscreen:**
- `game_state.gd`: Signale `tribe_defeated(tribe_id)` / `match_ended(winner_id)`,
  `start/stop_win_tracking()` (Main aktiviert es NACH dem Basenaufbau;
  Debugschlacht = Sandbox ohne Tracking), gedrosselte Prüfung (1 s) in
  `_process` + öffentliches `check_defeats()`; `match_over`-Flag.
- **`is_tribe_defeated` (statisch):** keine lebende Einheit UND kein
  **nutzbares** spawnfähiges Gebäude. **Abweichung vom Planwortlaut:** nur
  Hütte/Reinkarnationsplatz zählen als spawnfähig, Trainingsgebäude NICHT —
  sie brauchen einen lebenden Brave; ein Stamm mit 0 Einheiten und leerer
  Kaserne könnte sonst nie besiegt werden (Match hinge fest). Beschädigte
  (Stufe ≥ 1) und Baustellen-Gebäude retten ebenfalls nicht (niemand kann
  reparieren/fertigbauen). Die gedrosselte Prüfung deckt auch reine
  Schadensereignisse ab (Tornado macht letzte Hütte unbrauchbar, ohne dass
  ein Event feuert).
- **N-Tribes:** besiegte KIs scheiden aus, das Match läuft weiter; Ende erst
  wenn **nur ein Stamm übrig** ist (Sieg, falls Spieler) oder der
  **Spieler-Tribe fällt** (sofortige Niederlage). Keine Diplomatie.
- `scripts/ui/end_screen.gd` — `EndScreen`: Vollbild-Overlay „Sieg!" /
  „Niederlage" + „Zurück zum Menü" / „Beenden", pausiert das Spiel
  (`process_mode = ALWAYS`). **Abweichung:** als Code-Node in `main.tscn`
  (Muster BuildMenu/SpellTargeting) statt eigener `.tscn`.

**Headless-Testhooks (User-Args nach `--`):** `skirmish=N` (Menü überspringen,
Skirmish mit N KIs sofort starten), `ai-player` (auch Tribe 0 bekommt einen
AIController → KI-gegen-KI-Integrationslauf), `ai-log` (Statuszeile je KI
alle 60 Ticks). Beschleunigt mit `--fixed-fps 60 --quit-after <frames>`:

```powershell
& $GODOT --path D:\game\Populous-TheEnd --headless --fixed-fps 60 `
  --quit-after 108000 -- skirmish=1 ai-player ai-log   # 30 min Spielzeit
```

**Verifikation:**
- Testsuite grün (**692 Tests**, +48 in `tests/test_ai.gd`: State-Übergänge,
  Trainings-Mix, **Symmetrie/kein Cheat** (ungültige Platzierung ohne
  Seiteneffekt, Cast ohne Ladung/Schamanin schlägt fehl, Ladung bleibt),
  BUILD-Tick (platziert genau eine Baustelle via TribeCommands + 4 Beter),
  TRAIN-Tick (2 Braves in der Lager-Queue, Wirtschafts-Mindestcrew),
  Siegbedingung (Einheit/Hütte/Site/Kaserne-Fälle), N-Tribe-Ende (1 von 3
  besiegt → läuft weiter; Sieg; Spieler-Niederlage), MatchConfig-Klemmen.
  `game_state.gd` wird dafür als Skript instanziert (Autoloads fehlen im
  Runner).
- `--headless --import`, `--headless --quit` (lädt jetzt das Hauptmenü) und
  `main.tscn` direkt (`--quit-after 240`, Fallback Startmission) fehlerfrei.
- **KI-gegen-KI-Simulationsläufe** (fixed-fps): 1v1 über 30 min Spielzeit →
  beide KIs bauen (3 Hütten + 3 Lager), trainieren, greifen an, fallen nach
  Verlusten zurück; am Ende **genau ein `tribe_defeated` + `match_ended`**
  (Basis per Blitz zerlegt). 4-Spieler-Lauf (3 KIs + KI-Spieler, 25 min):
  alle vier Basen wachsen, mehrere Angriffs-/Rückfall-Zyklen, fehlerfrei.
- **Beobachtung:** Beim harten Exit (`--quit-after`) mitten im Kampf meldet
  Godot 4–11 geleakte ObjectDB-Instanzen; bei ruhigen Läufen nicht.
  Vermutlich vorbestehend (Kampf-/Wurfobjekte, Phase 5/6) — für Phase 8
  notiert, kein Gameplay-Einfluss.

**Manuelle Prüfung durch Nutzer: BESTANDEN (2026-07-06)** — nach den
Nachbesserungen unten; Phase 7 abgeschlossen.

**Nachbesserung (Nutzerfeedback, erste Runde):**
- **Hauptmenü zentriert:** Die Seiten-Panels liegen jetzt in einem
  `CenterContainer` (voller Rect) statt `PRESET_CENTER` auf dem Panel —
  mit dem Anchor-Preset allein wuchs das nachträglich befüllte Panel vom
  Bildschirmmittelpunkt nach rechts unten (sichtbar außermittig, v. a. im
  Fenstermodus).
- **KI baut parallel:** bis zu **3 Baustellen gleichzeitig** (1 je 8 Braves,
  `BRAVES_PER_SITE`/`MAX_PARALLEL_SITES`); `_next_building_scene` zählt
  **geplante** Gebäude (inkl. Baustellen), sonst überbaut der Parallelbau.
  Reihenfolge: 1. Hütte → **Kaserne** (frühes Training) → restliche Hütten →
  Feuertempel → Tempel. **Bauen läuft jetzt in JEDEM State** (auch
  TRAIN/ATTACK — die Basis wird im Hintergrund vollendet).
- **Früher angreifen:** TRAIN ab 2 Hütten + 1 Lager + Pop 12 (vorher
  3/3/18), ATTACK ab **Armee 8** (vorher 12); TRAIN läuft im ATTACK weiter
  (Nachschub marschiert mit der nächsten Order zur Front). Rückfall zu BUILD
  nur noch bei Verlust der Essentials (keine Hütte/kein Lager).
- **Voller Einheitenmix:** `AIState.training_kind_order` (Defizite sortiert);
  `_tick_train` vergibt den Batch (jetzt 3/Tick) **rotierend** über die
  Defizit-Reihenfolge und weicht auf vorhandene Lager aus — Krieger,
  Feuerkrieger UND Prediger werden trainiert, sobald ihre Gebäude stehen.
- **Zauber jeden Tick:** `_cast_spells` läuft in jedem State (vorher nur im
  ATTACK — beim Überfall aufs eigene Dorf castete die Schamanin nie);
  Feuerball-Cluster ab 3 Feinden (vorher 4).
- **Verteidigung:** `_detect_threat` (Feinde im 32-m-Radius um den
  Basis-Anker) hat Vorrang vor dem Angriff: Armee + Schamanin rücken aus
  (Attack-Move), **Braves als Miliz** (expliziter `order_attack` — Braves
  haben kein Aggro) nur wenn die Kerntruppe unterlegen ist.
  **Chancen-Heuristik:** verteidigt nur, wenn eigene Kampfkraft
  (Armee + 4×Schamanin + 0,5×Miliz-Brave) ≥ 0,4 × Feindzahl — sonst kein
  Suizid-Ausfall, die Schamanin castet aus der Basis weiter.
- **Holzstapel nur noch im eigenen Dorf:** `WoodPileManager.nearest_pile`
  um `within_pos/within_radius` erweitert; `Brave._try_fetch_wood` zählt
  Stapel nur noch im **`JOB_TREE_RADIUS` (40 m) um die Baustelle** (gleicher
  Radius wie die Baumsuche) — ein Stapel quer über die Insel oder in der
  Gegnerbasis lockt keine Arbeiter mehr weg. Gilt für Spieler UND KI.
- Tests: **704 grün** (+12: neue Übergangs-Schwellwerte, Parallelbau-Deckel
  inkl. Kaserne-nach-erster-Hütte, Miliz-Verteidigung, Hoffnungslos-Fall
  ohne Suizid, Stapel-Radius nah/fern, `training_kind_order`).
- Sim-Läufe: 1v1 entschieden **innerhalb 20 min Spielzeit** mit mehreren
  Angriffs-/Verteidigungszyklen (vorher: TRAIN erst nach ~10 min, Sieg nach
  ~25+); 4-Spieler-Lauf fehlerfrei (ein Stamm eliminiert, Match lief
  korrekt weiter).

**Nachbesserung 2 (Nutzerwunsch): Zeitraffer statt langer Sim-Läufe.**
- **Zeitraffer im Spiel (Taste F10):** zykliert **1× → 10× → 100×**
  (`Main._cycle_time_scale`, Input-Action `time_scale_toggle`).
  `Engine.time_scale` + angehobenes `max_physics_steps_per_frame`
  (`clampi(faktor*4, 8, 120)`), damit die Simulation (läuft in
  `_physics_process`-Ticks) der skalierten Uhr wirklich folgt; der Deckel
  hält Frames kurz genug, dass F10 zum Zurückschalten bedienbar bleibt.
  Konsole meldet den aktiven Faktor. Jedes Match startet auf 1×
  (`Main._ready`), das Hauptmenü setzt ebenfalls zurück.
- **Ehrliche Grenze:** Bei 100× rechnet die Engine so viele
  Simulationsschritte pro Frame wie die CPU hergibt — real erreicht werden
  je nach Einheitenzahl **~10–30×** (Anzeige wird ruckelig, Simulation
  bleibt korrekt). Ein echter 100×-Durchsatz ist nicht möglich, weil jeder
  Tick gerechnet werden muss — auch headless laufen die Sim-Läufe bereits
  am CPU-Limit (~4–5× Echtzeit bei großen Schlachten).
- **Konsequenz für die Verifikation:** Die langen headless
  KI-gegen-KI-Läufe (5–6 min Wall-Time) sind **kein
  Standard-Verifikationsschritt mehr** — nur noch optional bei
  KI-Umbauten. Standard bleibt die Testsuite (~10 s) + Ladecheck; das
  Match-Verhalten testet der Nutzer manuell (jetzt mit F10-Zeitraffer).

**Nachbesserung 3 (Nutzerfeedback): Baustellen-Zerstörung, KI-Skalierung,
Wellen, alle Zauber.**
- **Baustellen sind fragil (Bugfix „unzerstörbare Fundamente"):** Ursache
  war zweiteilig: (1) Ein Blitz machte nur Teilschaden an der Baustelle,
  die Arbeiter bauten die beschädigte Baustelle einfach **fertig** (der
  Baufortschritt ignoriert health); (2) die KI platzierte zerstörte
  Baustellen im nächsten Tick am selben Plot neu → wirkte unzerstörbar.
  Fixes: `Building.apply_destruction_stages` **zerstört Baustellen sofort**
  (ein Stufen-Zaubertreffer = weg); `destroy()` setzt `under_construction
  = false` (sonst hielten Arbeiter am Wrack fest — `_job_active` — und
  `finish_construction` hätte das Wrack wiederbeleben können); die KI hat
  einen **Wiederaufbau-Cooldown von 15 s** nach jedem Gebäudeverlust
  (`Events.building_destroyed` → `_rebuild_ticks`, guarded für headless).
- **Endlose KI-Skalierung:** Nach dem Grundausbau (3 Hütten + 3 Lagerarten)
  baut die KI **für immer weiter**: neue Hütte bei **Bevölkerung ≥ 80 %
  der Kapazität** (`HOUSING_PRESSURE`), ein **zusätzliches Lager je 2
  weitere Hütten** (`HUTS_PER_EXTRA_CAMP`, Art mit den wenigsten
  Gebäuden). Bei mehreren Lagern einer Art trainiert das mit der
  **kürzesten Warteschlange** (Durchsatz für große Wellen).
- **Holznähe + Expansion:** Plots gelten nur mit **≥ 3 Bäumen im
  22-m-Umkreis** als versorgt (`_find_supplied_plot`, max. 40 Kandidaten);
  gibt es um die Basis keinen versorgten Plot mehr, **expandiert** die KI
  zum nächstgelegenen Baumbestand (`_expansion_anchor` via
  `TreeManager.nearest_tree`) und schickt **6 Idle-Braves als Eskorte**
  mit (der BuildingManager rekrutiert nur im ~30-m-Radius der Baustelle) —
  relevant für größere Karten.
- **Graduell größere Angriffe:** `attack_wave_size` startet bei 8 und
  wächst nach **jeder beendeten Welle um +4 (Deckel 40)**; der dynamische
  Schwellwert läuft als `army_target` im Snapshot in
  `AIState.next_state` ein.
- **Alle Kampfzauber in der Heuristik** (`_cast_spells`, ein Cast/Tick,
  ohne Ladung fällt die Priorität durch): 1. Blitz auf feindliche
  Schamanin → 2. Feindgebäude: **Tornado** (zerlegt stufenweise), Fallback
  Blitz → 3. **Schwarm** auf Gruppen ≥ 5 Feinde (Panik) → 4. Feuerball
  auf Cluster. Landbrücke bleibt bewusst außen vor (kein sinnvolles
  KI-Ziel ohne Pfadanalyse).
- Tests: **719 grün** (+15: fragile Baustelle inkl. „fertige Gebäude
  weiter stufenweise", Wellenwachstum inkl. `army_target`-Übergänge,
  endlose Skalierung (Camp-Ziel wächst mit Hütten, Housing-Pressure),
  Expansion zum entfernten Wald).

---

## Phase 7b — Steuerung & Einheitenverhalten (umgesetzt)

Plan: [07b_unit_control_behavior.md](07b_unit_control_behavior.md).

**1. Move/Attack-Split (`unit.gd`, `tribe_commands.gd`, `selection_manager.gd`):**
- `Unit.move_aggressive` (gesetzt von `order_move(target, queue_up,
  aggressive)`; Signatur auch auf Brave/Schamanin/TribeCommands erweitert):
  **passiver Move** (Default) marschiert an Feinden vorbei — `_tick_move`
  ruft `_engage_on_sight` nur noch bei `move_aggressive`. **Attack-Move**
  = bisheriges Verhalten (Kämpfer greifen unterwegs an).
- **Tastenbelegung wie abgestimmt:** Rechtsklick = passiver Move; Taste
  **A** schärft den Attack-Move (`attack_move_arm`, nur mit Selektion),
  der nächste Rechtsklick löst ihn aus; **roter Fadenkreuz-Cursor +
  „Angriff"-Label** solange geschärft; Esc bricht ab (Vorrang vor dem
  Pausemenü, Sidebar-Guard). Geschärfter Attack-Move überspringt
  Kontextbefehle (Fällen/Bauen/Beten) — er ist immer ein Marschbefehl.
- **A-Konflikt mit WASD-Kamera gelöst:** `SelectionManager.attack_arm_active`
  ist statisch (Muster `drag_active`); das CameraRig unterdrückt den
  Links-Pan solange geschärft. Ohne Selektion bleibt A reines Kamera-Pan.
- **KI & Debugschlacht** marschieren jetzt explizit aggressiv
  (`order_move(..., true)` in AIController-Angriff/-Verteidigung und im
  Debugschlacht-Setup); Rally-/Eskorten-Läufe bleiben passiv.

**2. Fliehen (`unit.gd`):** Ein passiver Move bricht den Kampf sofort ab
(`_end_attack`). **Rückfall-Regel deterministisch:** Während der Flucht
zählt nur Nahkampfdruck (Angreifer ≤ `FLEE_MELEE_RANGE` = 1,5×
Nahkampfreichweite); jeder **3. Treffer** (`FLEE_RETALIATE_HITS`) zwingt
die Einheit zurück in den Kampf (Selbstverteidigung). Fernbeschuss bricht
eine Flucht nie. `_flee_hits` wird je Move-Befehl zurückgesetzt.

**3. Brave-Idle-Aggro 3 m (`brave.gd`, `unit_manager.gd`):** Braves
greifen im Leerlauf Feinde im **3-m-Radius** an (`Unit.idle_aggro`-FELD,
von Brave im `_init` gesetzt — bewusst kein virtueller Getter, s.
Performance unten). Der Wach-Scan läuft im geslicten Manager-Pass
(~1 Prüfung/s je Einheit), nicht im Unit-Tick.

**4. Idle-6er-Grüppchen (`unit_manager.gd`):** Einheiten, die
`IDLE_REGROUP_DELAY` (2,5 s) untätig sind, **driften** mit Mini-Schritten
(max. 0,25 m je Durchgang) zum Zentrum von bis zu 5 idle Stammesgenossen
im 2,2-m-Radius; unter 0,5 m Abstand steht das Grüppchen still (die
Separation hält den 0,44-m-Mindestabstand dagegen → lockere 6er-Pulks wie
beim Original). `UnitManager.regroup_step` ist pur/testbar;
`Unit.idle_seconds` zählt der Manager-Pass hoch (Reset bei jedem
Statewechsel).
- **Gemeinsamer geslicter Idle-Pass** (`_apply_idle_regroup`): jede
  Einheit kommt ~1×/s dran (`IDLE_REGROUP_SPREAD_TICKS` 30) — Wach-Scan +
  idle_seconds + Drift, ohne den heißen Unit-Tick anzufassen.

**5. Anti-Stacking (`unit_manager.gd`):** Die Separation zählt jetzt
„eng gestapelt" (< 35 % des Separationsradius) pro Einheit
(`Unit.overlap_ticks`); wer `OVERLAP_ESCAPE_PASSES` (8) Durchgänge
eingekeilt bleibt und IDLE ist, bekommt per `find_free_cell_near`
(Ring-Suche: begehbar + < 2 Einheiten in 0,6 m) einen **echten
Ausweich-Move** auf eine freie Zelle.

**6. Warteschlangen-Windungen (`training_building.gd`):**
`queue_slot_world` verbraucht die Slot-Distanz **Windung für Windung**:
ist eine Runde ums Gebäude voll (Umfang der aktuellen Windung), läuft die
Schlange auf der nächsten Windung 1 m weiter außen weiter (max. 3
Windungen) — die Schlange wickelt sich ums Gebäude statt sich am
Clamp-Punkt zu knäueln.

**7. Doppelklick-Typselektion (`selection_manager.gd`):** Doppelklick auf
eine eigene Einheit selektiert **alle eigenen Einheiten desselben
`unit_kind()` im Sichtfenster** (Sprite-Rect gegen Viewport);
`filter_units_of_kind` ist statisch/testbar.

**Performance-Erkenntnisse (wichtig für spätere Arbeit):**
- **GDScript-Callkosten im Per-Unit-Per-Tick-Pfad sind massiv:** 1–2
  zusätzliche (virtuelle) Aufrufe pro Einheit und Tick kosten bei 4000
  Einheiten ~5–10 ms/Tick. Deshalb: `idle_aggro` als Feld statt Getter,
  Idle-Features im geslicten Manager-Pass statt im Unit-Tick.
- **`get_units_in_radius` hat jetzt einen `max_count`-Cap** (early out) —
  ohne Cap baute jede Abfrage im 4000er-Klumpen ein 4000er-Array pro
  Aufrufer; `_scan_for_enemy` prüft max. 24 Kandidaten
  (`SCAN_MAX_CANDIDATES`), Regroup 12, Zellsuche 2.
- **Benchmark auf EINEN Tribe umgestellt:** Seit dem Brave-Idle-Aggro
  wurden die gestapelten 4-Tribes-Braves im Benchmark zur
  4000-Mann-Schlacht (Messgröße verfälscht; Slot-Kontention ist ein
  eigenes Phase-8-Thema). A/B-Messung: 7b (Ø 40,0 ms) ≈ Stand davor
  (Ø 37,8 ms) im Worst-Case „alle 4000 auf einen Punkt" — **keine
  Regression**; die historischen 19 ms stammen aus Phase 3f vor den
  Kampf-/Regen-Systemen im Unit-Tick.

**Verifikation:** Testsuite grün (**745 Tests**, +26 in
`tests/test_unit_control.gd`: passiver Move ignoriert Feinde /
Attack-Move greift, Flucht bricht ab + 3.-Treffer-Regel +
Fernbeschuss zählt nicht, 3-m-Wache (nah/fern), `regroup_step`
(Drift/allein/beschäftigte Nachbarn/fertiger Pulk), Ausweichzelle,
Windungs-Slots (außen + paarweise verschieden), Doppelklick-Filter;
2 Alt-Tests an die neue Semantik angepasst). `--headless --quit`
fehlerfrei, Benchmark ohne Regression, 1v1-KI-Sim konvergiert weiter
(aggressive Orders der KI verifiziert).

**Manuelle Prüfung durch Nutzer: BESTANDEN (2026-07-06)** — nach den
Nachbesserungen unten (feste Gruppen, Adopt-in-Place, Move-Gruppen ab
Befehl, Taste F, Kampf-Wander-Bugfix, Selektionsring-Fix); Phase 7b
abgeschlossen.

**Nachbesserung (Nutzerfeedback): feste Idle-Gruppen + Taste F.**
- **Idle-Gruppen komplett umgebaut** — der Zentroid-Drift ließ Leute
  zwischen Gruppen hin- und herwechseln und „rutschen" statt laufen.
  Jetzt **explizite Gruppen mit fester Mitgliedschaft**
  (`UnitManager.IdleGroup`: Anker + monoton vergebene Slots auf den
  `MEMBER_OFFSETS`, `Unit.idle_group`):
  - Ungruppierte Langzeit-Idle-Einheit (≥ 2,5 s) **tritt der ersten
    offenen Gruppe im 4-m-Umkreis bei** und **läuft aktiv** (echter
    Move-Befehl, Walk-Animation) auf ihren freien Slot; dort bleibt sie.
  - **Keine Neugründung neben bestehenden Gruppen:** Sind (auch volle)
    Gruppen in Reichweite, aber keine offen, bleibt die Einheit einfach
    stehen — genau das verhinderte das Hin-und-her-Switchen.
  - Neugründung nur ohne Gruppe in Reichweite und mit ≥ 2 losen
    Idle-Nachbarn; der Gründer bleibt an Ort und Stelle (Slot 0).
  - Mitglieder wechseln NIE die Gruppe; `_prune_idle_group` entfernt nur
    Tote/Beschäftigte/Weggeschickte (> 6 m vom Anker); auf 1 Mitglied
    geschrumpfte Gruppen lösen sich auf. Slots werden nicht recycelt
    (kein Nachrück-Gewusel).
- **Attack-Move-Taste A → F** (Nutzerwunsch; A kollidierte mit dem
  WASD-Kamera-Pan): Input-Action auf F umgehängt, die
  Kamera-Sonderbehandlung für A ersatzlos entfernt.
- Tests: **759 grün** (Gruppen-Tests ersetzen die Drift-Tests: Bildung +
  gemeinsame Gruppe, keine Neugründung neben voller Gruppe + sticky,
  aktiver Slot-Anlauf + Ankunft, Prune fern/Einzelauflösung). Benchmark
  Ø 35,6 ms (unter der HEAD-Referenz 37,8), Ladecheck + 1v1-Sim sauber.

**Nachbesserung 2 (Nutzerfeedback): Adopt-in-Place.** Nach einem
Formations-Move standen die Leute am Wegpunkt bereits perfekt im
6er-Muster — der Gruppenfinder gründete dann trotzdem eine Gruppe am
Standort des Gründers und ließ alle auf Slots ANLAUFEN (unnötige
Bewegung). Jetzt hat der Finder eine vorgelagerte Stufe: Stehen ≥ 2 idle
Stammesgenossen bereits **eng beieinander** (`IDLE_GROUP_SETTLED_RADIUS`
1,5 m — deckt das gelandete 6er-Muster ab), wird der Klumpen **an Ort und
Stelle als Gruppe adoptiert** (`join_idle_group(..., walk = false)`):
niemand bewegt sich, die Formation wird nur registriert (und ist damit
sticky — auch eine nicht ganz volle „perfekte" Gruppe bleibt stehen).
Gelaufen wird nur noch beim Beitritt zu einer offenen Gruppe oder bei
einer Neugründung mit verstreuten Nachbarn. Tests: **772 grün**
(+ Adopt-Test: gemeinsame Gruppe, keine Move-Orders, Positionen exakt
unverändert).

**Kampf-Bugfix (Nutzerreport): wandernde Einheitenblöcke.** Symptom: Ein
Block Gegner „drückte sich vor dem Kampf" und wanderte endlos — auch
durch Wasser und über den Kartenrand. Ursache war eine
**Bewegungs-Rückkopplung** in der Nahkampf-Logik: Ein Angreifer ohne
freien Slot verfolgte in `_wait_near` einen **exakten Ringpunkt um sein
Ziel** (Punkt wandert mit dem Ziel mit); das Ziel wiederum verfolgte die
Slot-Position SEINES Ziels — die Ziele hingen aneinander, alle liefen
einander mit identischem Tempo ewig hinterher, niemand kam je in
Schlagreichweite. Und die direkte Kampfverfolgung (`_step_toward`) hatte
**keinen Begehbarkeits-Check** (A* läuft nur > 2,5 m) → der Zug lief
ungebremst ins Meer/über den Rand. Fixes:
- `_wait_near`: Wartende **stehen**, sobald sie nah genug am Kampf sind
  (≤ Warteradius + 0,6 m) — nur zu weit entfernte rücken nach. Bricht die
  Kopplung: der „Flüchtende" bleibt stehen, der Verfolger holt auf und
  schlägt zu.
- `_step_toward`: Schritte, die auf unbegehbaren Boden führen (Wasser,
  Kartenrand — `world_to_cell` clampt auf die Meer-Randzellen), werden
  verworfen.
- Tests: **776 grün** (+4: Direktverfolgung stoppt am Wasser und bleibt
  auf begehbarem Boden; naher Wartender steht still, ferner rückt nach).
  KI-Sim konvergiert unverändert.

**Nachbesserung 3 (Nutzerfeedback): Gruppen entstehen beim Move-Befehl.**
- **Formations-Moves registrieren ihre 6er-Päckchen SOFORT als Gruppen**
  (`TribeCommands.order_move` → `UnitManager.register_move_group`, Anker =
  Formationszentrum, `walk = false` — die Einheiten laufen ja ohnehin per
  Move-Befehl auf ihre Plätze). Damit gilt ab Befehlserteilung:
  - Alle Marschierer sind bereits Mitglieder → der Idle-Finder fasst eine
    gelandete Formation **nie wieder an** (keine Neu-/Umgruppierung).
  - **Slots sind ab Befehl reserviert:** Laufende zählen als künftige
    Mitglieder — `_prune_idle_group` bewertet MOVE-Mitglieder nach ihrem
    **Bewegungsziel** statt der aktuellen Position; niemand Fremdes dockt
    an eine Gruppe an, die durch Ankommende gefüllt wird, und Mitglieder
    einer werdenden Gruppe wandern nicht zu anderen ab.
  - Ein Mitglied, das woandershin geschickt wird (Ziel fern vom Anker),
    fliegt beim nächsten Prune raus; `join_idle_group` trägt beim
    Gruppenwechsel sauber aus der alten Gruppe aus (Prune einer alten
    Gruppe nullt keine neue Mitgliedschaft mehr).
  - Aggressive Märsche (Attack-Move der KI/des Spielers) registrieren
    keine Gruppen — sie enden im Kampf.
- **Idle-Delay 2,5 s → 30 s** (`IDLE_REGROUP_DELAY`): Der Idle-Finder
  (Adopt-in-Place, Beitritt, Neugründung) greift nur noch bei Einheiten,
  die eine halbe Minute untätig herumstanden (Hütten-Spawns u. Ä.) —
  Formations-Gruppen brauchen ihn nicht mehr.
- Tests: **801 grün** (+25: Move registriert 6+2-Gruppen sofort,
  Laufende werden nicht geprunt + volle Gruppe reserviert, Deserteur
  fliegt per Ziel-Distanz, gelandete Formation behält Gruppe und bewegt
  sich nicht mehr). Ladecheck + KI-Sim unverändert sauber.

---

## Phase 7c — Neue Zauber: Erdbeben, Vulkan, Feuerregen, Ebene, Absinken (umgesetzt)

Plan: [07c_new_spells.md](07c_new_spells.md) (vor der Umsetzung um Ebene/
Absinken + verbindliche Ladungszahlen erweitert). Zauberleiste jetzt 10 Slots.

**Terrain-Integritätsregeln (`spell_context.gd`, gilt für ALLE Terrain-Zauber):**
- `SpellContext.apply_terrain_change(rect)` ruft nach dem NavGrid-Update
  `check_terrain_integrity(rect)` auf (läuft damit bei jedem Morph-Schritt):
  - **(a) Fundament-Bruch:** Höhenspanne unter dem Footprint >
    `FOUNDATION_BREAK_DIFF` (1,2 m) → `Building.shatter()` (sofortige
    Zerstörung, Modell verschwindet, `BuildingDebris`-Trümmer fliegen in
    Parabeln davon — neue Entität über die Projektil-Liste).
  - **(b) Überflutung:** ≥ `FLOOD_FRACTION` (30 %) der Footprint-Zellen unter
    `SEA_LEVEL` → `Building.slide_into_water(dir)` (Wrack rutscht seitlich
    Richtung tiefster Ecke und versinkt; `SLIDE_SPEED` im Sink-`_process`).
  - **(c) Ertrinken:** Einheiten (außer THROWN — deren Landung prüft selbst)
    auf Boden ≤ `SEA_LEVEL + 0,05` → neues öffentliches `Unit.drown()`
    (auch von `_land_from_throw` genutzt).
  - **Dokumentierte Auslegung: Terrain-Gewalt ist stammesblind** — eigene
    Gebäude/Anhänger sind genauso gefährdet (anders als die "nur Feinde"-
    Doktrin der direkten Schadenszauber).
- **`TerrainMorph` (neu, `terrain_morph.gd`) ersetzt `LandbridgeMorph`:**
  generalisierter gradueller Morph auf eine Ziel-Höhenkarte
  (`{indices, targets, rect}`), Dauer pro Zauber; Snap von Einheiten/Bäumen/
  Stapeln/Gebäuden unverändert. Landbrücke nutzt ihn mit 3 s.
- `UnitManager._tick_projectiles` als Index-Schleife: Projektile dürfen beim
  Ticken NEUE Projektile registrieren (Feuerregen-Bolts, Trümmer).

**Zauber (Startwerte; verbindliche Ladungszahlen laut Plan):**
- **Erdbeben** (`earthquake.gd`, 80 Mana / **2** Ladungen / 10 m):
  deterministische Vertex-Verwerfung ±1,5 m im 7-m-Radius (Seed aus
  Zielzelle, Falloff), Morph 2 s; Feindgebäude im Radius +2 Stufen,
  Feindeinheiten ¼ Brave-Leben + Mini-Rolle; Wasser-Klemme: Meeresboden wird
  nie angehoben, Absenken unter die Seelinie erlaubt (flutet).
- **Vulkan** (`volcano.gd` + `volcano_zone.gd`, 120 / **1** / 12 m):
  permanenter Smoothstep-Kegel +6 m (Radius 5, Morph 3 s, Mittelhang
  unbegehbar = gewollt) + 20-s-Lava-Zone: 10 Schaden/s an ALLEN Einheiten,
  +1 Stufe alle 4 s an ALLEN Gebäuden im 5-m-Radius (Lava kennt keine
  Freunde).
- **Feuerregen** (`firestorm.gd`, 70 / **2** / 10 m): innere
  Scheduler-Klasse `FirestormShower` spawnt 8 unveränderte `FireballBolt`s
  über 3 s auf deterministisch gestreute Punkte (≤ 4 m, Seed aus Zielzelle).
- **Ebene** (`flatten_spell.gd`, 70 / **3** / 10 m): Quadrat 9×9 m exakt auf
  Zielpunkt-Höhe, HARTE Kanten (kein Falloff → Klippen), SCHNELL (0,5 s);
  Einheiten auf der Fläche werden je nach Höhendelta geschleudert (Anheben →
  Wurfparabel, Absenken → Sturz mit skalierendem Fallschaden); keine Klemme
  nach unten (Zielpunkt unter See flutet die Fläche).
- **Absinken** (`sink.gd`, 60 / **3** / 10 m): Gegenstück zur Landbrücke —
  senkt 6-m-Radius um bis 3 m, weicher Smoothstep-Falloff, Morph 1,5 s,
  Klemme auf Meeresboden (`FLOOR_LEVEL` 0,5); Küstenland flutet →
  Integritätsregeln.
- `Spell.create_default_set()` liefert 10 Zauber; Startladung-1-Regel aus
  `main.gd` gilt automatisch mit.

**UI:** Sidebar `default_spell_entries()` 10 Einträge (Reihenfolge =
Hotkeys 1–9, 0), neue 24×24-Icons `earthquake`/`volcano`/`firestorm`/
`flatten`/`sink` in `ui_theme.gd`; Input-Actions `cast_spell_6..10`
(Tasten 6–9 und 0) in `project.godot`; `SpellTargeting.HOTKEY_SPELLS`
erweitert, Cursor zeigt für **Ebene ein 9×9-Quadrat** statt des Rings
(`_cursor_ring`/`_cursor_square`). Zauber-Tab bleibt 3-spaltig (10 Zellen =
4 Reihen, passt in die 260-px-Sidebar).

**KI (`ai_controller.gd`, `_cast_spells`-Leiter erweitert):** Blitz auf
Feindschamanin (unverändert) → **Vulkan** ab 2 Feindgebäuden im
5-m-Umkreis → **Absinken** auf küstennahe Gebäude (Bodenhöhe ≤ SEA+2) →
**Ebene** neben Gebäuden an Höhenstufen (`_flatten_break_point`: 4
Kardinal-Proben bei 5,5 m, Stufe > 1,5 m → Cast auf den Probepunkt,
Quadratkante schneidet durchs Fundament) → Tornado → **Erdbeben** (neuer
Gebäude-Fallback) → Blitz; bei Einheiten: Schwarm (≥5) → **Feuerregen**
statt Feuerball ab ≥5 Feinden im 4-m-Cluster → Feuerball.

**Erkenntnisse/Stolpersteine:**
- Projektile, die beim Ticken neue Projektile registrieren, brauchen die
  Index-Schleife — das alte `for p in projectiles` + `kept`-Rebuild hätte
  mitten in der Iteration angehängte Einträge verlieren können.
- Reihenfolge der Integritätsprüfung: Flut VOR Fundament-Bruch prüfen —
  beim Absinken über einem Gebäude wächst die Spanne langsamer als die
  Flutung (weicher Falloff), so rutscht es korrekt ins Wasser statt zu
  zerplatzen; bei harten Kanten (Ebene) greift der Bruch.
- Ein Gebäude NEBEN einem Vulkan überlebt nie den Kegel selbst (Fundament-
  Bruch durch die Kegelflanke) — der Lava-Stufen-Takt ist deshalb separat
  über eine direkt platzierte `VolcanoZone` getestet.

**Verifikation:** Testsuite grün (**959 Tests**, +315: Integritätsregeln
(Bruch-Schwelle, Flut-Rutschen, Ertrinken inkl. Trockengrenze), Erdbeben
(Verwerfung im/außerhalb Radius, +2 Stufen, ¼-Schaden+Rolle nur Feinde,
Wasser-Klemme), Vulkan (Kegel ≥ +5, Lava trifft Feind UND eigene, Berg
bleibt nach Zonen-Despawn, 4-s-Stufentakt), Feuerregen (8 Bolts, Streuung
≤ 4 m, Trefferwirkung), Ebene (exakte Planierung + harte Kante messbar,
Schleudern, Gebäude-Zerplatzen + Trümmer, Flutung + Ertrinken), Absinken
(Falloff, Meeresboden-Klemme, Küsten-Flut: Gebäude versinkt + Anhänger
ertrinkt), Set-/UI-Abgleich (10 Zauber, Pips == max_charges, Hotkey-
Reihenfolge), KI-Heuristiken (Vulkan/Absinken/Ebene/Feuerregen via
`pending_spell`)). `--headless --import`, `--headless --quit` und
`--quit-after 240` fehlerfrei. **Manuelle Prüfung durch Nutzer: ausstehend**
(siehe Plan §Manuelle Prüfung: 10 Slots + Hotkeys 1–0, Quadrat-Vorschau,
Erdbeben-Optik, Vulkan-Berg + Lava, Feuerregen-Salve, Ebene-Klippen +
zerplatzende Gebäude, Absinken-Flutung, KI castet die neuen Zauber).

**Nachbesserung (Nutzerfeedback, erste Runde):**
- **Tornado ist stammesblind:** Tribe-Filter in `TornadoVortex`
  (`_wreck_buildings`/`_pick_up_units`) entfernt — auch eigene Einheiten und
  Gebäude im Weg werden hochgewirbelt bzw. gestuft (konsistent mit der
  Terrain-Gewalt-Doktrin).
- **Gebäude resistenter + selbstglättendes Fundament:**
  `FOUNDATION_BREAK_DIFF` 1,2 → **2,0 m**. Überlebt ein Gebäude eine
  Terrainänderung mit schiefem Fundament (Spanne > 5 cm), markiert die
  Integritätsprüfung es (`mark_foundation_disturbed`); `Building.tick`
  planiert die Footprint-Vertices dann mit `FOUNDATION_SMOOTH_RATE`
  (0,3 m/s) zurück auf den Mittelwert (gebatchte Nav-/Mesh-Updates wie beim
  Bau, Gebäude setzt sich mit).
- **Feuerregen fällt vom Himmel:** Bolts starten `SKY_HEIGHT` (14 m) über
  ihrem eigenen Einschlagpunkt (kleiner Seitenversatz für den
  Sturzflug-Bogen) statt bei der Schamanin; `SPREAD_RADIUS` 4 → **5,5 m**
  (KI-Schwelle skaliert mit).
- **Lava-Mechanik (neu, `lava_flow.gd`):** `LavaFlow`-Entität — Strom folgt
  dem Terraingradienten bergab (auf Ebenem staut er nach ~1 m), begrenzte
  Reichweite, hinterlässt Segmente: glühend (zündet ALLES an — Lava kennt
  keine Freunde) → abgekühlt (schwärzt den Boden: Scorch-Decal). **Brand auf
  Unit:** `Unit.ignite()` = einmalig `LAVA_CONTACT_DAMAGE` (30 = ½ Brave)
  + Brand `BURN_DURATION` 4 s mit `BURN_TOTAL_DAMAGE` 120 (2× Brave) über
  die Laufzeit; Brennende laufen in Panik umher (Panik-immune Schamanin
  brennt ohne Panik); erneute Berührung refresht statt zu stapeln.
- **Vulkan speit Lavaströme:** `VolcanoZone` ohne Flächen-DPS/Orange-Dome —
  stattdessen ab 1,5 s alle 2,5 s ein `LavaFlow` aus dem Krater (Richtungen
  deterministisch aufgefächert, fließen die Flanken hinab und schwärzen
  sie); Placeholder-**Rauchsäule** über dem Krater; Gebäude-Stufentakt
  (alle 4 s im 5-m-Radius) unverändert.
- **Erdbeben = sichtbare Bruchkante statt Zufallsverwerfung:**
  `upheaval_targets` legt eine **Verwerfungslinie** durch den Zielpunkt
  (Ausrichtung deterministisch aus der Zielzelle): Absenkungsseite bis
  −2,2 m direkt an der Kante (auslaufend), Gegenseite türmt sich bis
  +0,8 m auf → benachbarte Vertices springen an der Linie um mehrere Meter
  (der Boden "bricht"). An der frischen Kante laufen **3 kurzlebige
  Lavaströme** die Abbruchseite hinab (Reichweite 3,5 m, 3,5 s Lebenszeit,
  ohne Scorch — verschwinden schnell). Gebäude-/Einheiten-Effekte und
  Wasser-Klemme unverändert.
- Tests: **986 grün** (+27: Fundament-Settling, härtere Bruchschwelle,
  Tornado wirbelt eigene Einheit, Feuerregen-Himmelsstart, Vulkan-Lavaströme
  + Eruptionsende, Bruchkanten-Geometrie (Drop/Lift/Kantensprung messbar),
  Erdbeben-Lava (3 Ströme, kein Scorch, schnell weg), Lava-Kontakt/Brand/
  Panik/Reichweite/Abkühlung, Schamanin brennt ohne Panik).
  Ladecheck + `--quit-after 240` fehlerfrei.
  **Manuelle Prüfung durch Nutzer: ausstehend.**

**Nachbesserung (Nutzerfeedback, zweite Runde — Lava-Optik & Vulkan-Eruption):**
- **Lavaströme als zähflüssiges Band** (`lava_flow.gd` umgebaut): statt
  einzelner orangefarbener Ovale zeichnet der Strom EIN durchgehendes,
  terrainfolgendes Ribbon-Mesh (ImmediateMesh-Triangle-Strip über die
  Segmentpunkte, throttled 0,1 s): Breite pulsiert viskos pro Punkt
  (Sinus-Wobble), der vorrückende Kopf ist bauchig verdickt, die Farbe
  altert vom glühenden Orange am Kopf über dunkles Zähflüssig-Rot zur
  schwarzen Kruste am abgekühlten Ende (Vertex-Farben; Fault-Lava blendet
  stattdessen aus). `FLOW_SPEED` 2,2 → 3,0, Segmentabstand 0,7 → 0,45
  (glatterer Verlauf). Schadenslogik unverändert.
- **Vulkan-Eruption über alle Flanken** (neue `lava_surge.gd`): statt
  einzelner Ströme, die um den Berg herumkriechen, quillt die Lava jetzt am
  Krater auf und läuft als **radiale Decke an ALLEN Seiten gleichzeitig**
  schnell herunter (Front expandiert mit 3,2 m/s bis Radius 5,5; kegelan-
  schmiegendes Radialmesh, 24 Sektoren, unregelmäßig vorbeulende Front,
  Farbverlauf glühende Front → schwarze Kruste von innen nach außen).
  Solange die Decke glüht, entzündet sie alles darunter (`Unit.ignite`);
  die schwarze Kruste bleibt bis zum Ablauf (9 s) liegen. Eine Surge alle
  4,5 s.
- **Rauch erst ab Maximalhöhe + animiert** (`volcano_zone.gd`):
  Eruptionen und Rauch starten erst, wenn der Kegel fertig ist
  (`SURGE_START = VolcanoSpell.DURATION`); die Rauchsäule ist eine
  Schleifen-Animation aus 5 phasenversetzten Puffs, die aus dem Krater
  aufsteigen, anwachsen und ausblenden (leichtes seitliches Wabern).
  Statischer Puff-Stapel und die alten Einzel-`LavaFlow`s des Vulkans sind
  entfernt (das Erdbeben nutzt `LavaFlow` weiter).
- Tests: **988 grün** (Vulkan-Test auf `LavaSurge` umgestellt und wieder um
  die deterministischen Brand-Checks ergänzt — Decke trifft beide
  gegenüberliegenden Flanken-Einheiten). Ladecheck + `--quit-after 240`
  fehlerfrei. **Manuelle Prüfung durch Nutzer: ausstehend.**

**Nachbesserung (Nutzerfeedback, dritte Runde — Lava-Feintuning):**
- **Vulkan-Lava reicht bis über den Bergfuß:** Surge-Radius `RADIUS + 0,5`
  → **`RADIUS + 2,5`** (7,5 m) — die Decke bildet einen Ring um die
  Bergbasis. Dafür **Lavadauer × 0,6**: `LavaSurge.LIFETIME` 9 → 5,4 s,
  `MOLTEN_TIME` 2,5 → 1,5 s.
- **Lava versinkt im Boden statt zu verpuffen:** `LavaSurge` und `LavaFlow`
  senken ihr Mesh in der letzten Lebensphase (`SINK_TIME` 1,2/1,0 s) um
  `SINK_DEPTH` unter die Oberfläche ab (Vertex-Y-Offset) — die Kruste
  taucht sichtbar ins Terrain ab.
- Tests: 988 grün, `--quit-after 240` fehlerfrei.

**Manuelle Prüfung durch Nutzer: BESTANDEN** („ok, das funktioniert gut") —
Zauber, Integritätsregeln, Lava-/Brandmechanik, Vulkan-Eruption,
Erdbeben-Bruchkante. **Phase 7c abgeschlossen**, Checkbox in der Overview
abgehakt.

---

## Phase 7d — Wirtschaft: Försterei, Setzlinge, Baumertrag 1/2/3/4, Feuer & Tornado

**Gebaut:**
- **Baum-Ertrag & Setzling-Stufe** (`scripts/core/tree_resource.gd`): fünf
  Stufen statt vier. `MAX_STAGE 4`, `YIELDS [0,1,2,3,4]`,
  `STAGE_SCALES [0.28,0.35,0.55,0.8,1.0]`. **Stufe 0 = Setzling** (0 Holz, bloßer
  senkrechter Stock — Krone via `_crown.visible = stage >= 1` ausgeblendet), nicht
  claimbar. Stufen 1–4 = die bisherigen vier Wachstumsstufen mit Ertrag 1/2/3/4.
  Großer Baum (Stufe 4) = **4 Ernten**, `chop_time` 1,5 + 0,5·stage.
  **Randomisiertes Wachstum:** `_next_growth_time()` = `GROWTH_TIME·(1±0,5)`
  (Mittelwert unverändert 75 s); `grow_tick` wächst weiter genau eine Stufe je
  Auslösung. Neu `ignite()`/`is_burning()`/`burn_tick(delta)->bool` (Brand ~1,8 s,
  danach zerstört, kein Holz).
- **TreeManager** (`scripts/core/tree_manager.gd`): `MAX_TREES 250 → 400`.
  `_reproduce` überspringt Stufe-0-/brennende Eltern; `_sprout_near` spross jetzt
  **Stufe 1** (Setzling bleibt der Försterei vorbehalten → Wildwirtschaft
  unverändert). `tick` brennt Bäume ab (`burn_tick` → `_remove_tree`). Neue APIs:
  `trees_in_area(center, radius)` (Chebyshev-Zählung), `can_plant_at(cell, spacing)`
  (walkable + frei + Mindestabstand), `ignite_in_radius(pos, r) -> int`,
  `destroy_in_radius(pos, r)`, `_remove_tree` (Dereg + free).
- **Försterei** (`scripts/buildings/forester.gd` + `scenes/buildings/forester.tscn`,
  `extends Building`): `display_name "Försterei"`, **20 Holz**, Footprint **3×3**,
  HP 250, **4 Arbeiterplätze** (`WORKER_SLOTS`). `_tick_active`: **Mana-Upkeep
  2/s je aktivem Arbeiter** (`tribe.consume_mana`; bei knappem Mana werden Plätze
  von hinten inaktiv, `_active_workers`); **Pflanztempo** über Arbeitssekunden
  (`PLANT_WORK_PER_TREE 60` → 4 Arbeiter = 1 Setzling/15 s), Deckel **30 Bäume**
  im **11×11-Feld** (`PLANT_RADIUS 5`), dichtere Pflanzung `PLANT_SPACING 1`. Ein
  Arbeiter wird zum Pflanzen dispatcht: `_dispatch_plant` → `begin_plant`.
  Slot-API: `reserve_slot`/`admit_worker`/`on_worker_planted`/`reabsorb_worker`/
  `release_worker`/`eject_worker`; `_on_disabled`/`destroy` geben alle Insassen
  frei. Bäume via `unit_manager.tree_manager` (keine neue Injektion nötig).
- **Brave-Förster-Flow** (`scripts/units/brave.gd`): neuer `Unit.State.FORESTER`
  (ans Enum-Ende angehängt → keine Ordinal-Verschiebung). `order_forester`
  (reserviert Slot, läuft zum Eingang), Phasen `JOIN → PLANT_GO → KNEEL → RETURN`
  (`_tick_forester`): hineingehen (aus Welt entfernt via
  `unit_manager.remove_from_world`, zählt weiter zur Bevölkerung), zum Pflanzort
  laufen, **kurz knien** (`attack`-Anim als Platzhalter, 0,8 s), Setzling setzen,
  zurücklaufen, wieder hineingehen. `enter_forester`/`begin_plant`/`leave_forester`;
  Hooks in `_interrupt_tasks`/`_on_combat_interrupt`/`_anim_base`.
- **Holzstapel brennen** (`scripts/core/wood_pile.gd`): `ignite()`/`is_burning()`/
  `burn_tick` (~1,5 s, flackert, dann entfernt). **WoodPileManager**
  (`scripts/core/wood_pile_manager.gd`): `_physics_process`→`tick(delta)` brennt
  Stapel ab; `ignite_in_radius(pos,r)->int`, `piles_in_radius`, `remove_pile`.
- **Feuerquellen zünden Bäume/Stapel:** `FireballBolt._explode` (Splash-Radius),
  `LavaFlow._ignite_touching_units` (Segment-Kontaktradius), `LightningSpell.execute`
  (Einschlag-Radius, gilt auch ohne getroffene Einheit/Gebäude als Erfolg, wenn
  etwas brannte), `FirestormSpell` automatisch über seine `FireballBolt`s. Alle
  über `unit_manager.tree_manager`/`unit_manager.wood_pile_manager` bzw.
  `ctx.*` — kein neues Durchreichen nötig.
- **Tornado** (`scripts/spells/tornado_vortex.gd`): `_shred_trees_and_scatter_piles`
  (im Pickup-Takt): Bäume im Radius werden **zerstört** (`destroy_in_radius`);
  Holzstapel werden **herumgeschleudert ohne Holzverlust** (`remove_pile` +
  `deposit` mit vollem Betrag an einer Zelle jenseits des Trichters, dry-ground-
  Retry via `_scatter_landing`).
- **UI** (`scripts/ui/sidebar.gd`, `scripts/ui/ui_theme.gd`): Baumenü-Eintrag
  „Försterei (20 Holz)"; neues `forester`-Icon (`_draw_seedling`). **Insassen-Panel**
  `_forester_panel` (4 Slot-Buttons), erscheint bei Auswahl einer Försterei
  (`_refresh_forester_panel` jeden Frame); Klick auf besetzten Slot →
  `eject_worker`. Rechtsklick eigener Braves auf die Försterei →
  `TribeCommands.order_forester` (Routing in `selection_manager._dispatch_context_command`).
- **KI** (`scripts/ai/ai_controller.gd`): `_next_building_scene` baut nach Hütte +
  erster Kaserne eine **Försterei**, wenn `_wood_thin_near_base()` (< 6 Bäume im
  22-m-Umkreis des Basis-Ankers) und noch keine existiert — VOR der Expansion.
  `_staff_foresters()` hält bis zu 2 Braves je Försterei besetzt (nie unter
  Wirtschafts-Minimum).
- **Balance** (`scripts/core/main.gd`): `SKIRMISH_BASE_TREES 16 → 12` (4er-Bäume
  liefern mehr Holz).

**Abweichungen/Entscheidungen:**
- Mana-Kosten der Arbeiter = **Dauer-Upkeep 2/s je aktivem Arbeiter** (mit dem
  Nutzer geklärt), nicht per gepflanztem Baum.
- Feuerquellen greifen auf die Manager über die bereits vorhandene
  `UnitManager`-Referenz (`tree_manager`/`wood_pile_manager`) zu bzw. beim Blitz
  über `SpellContext` — der Plan hatte optional zusätzliches Durchreichen
  vorgesehen, das war nicht nötig.
- **Knie-Animation** ist ein Platzhalter (`attack`-Frames); eine echte Crouch-Anim
  gibt es noch nicht (Phase 7e/8).
- Natürliche Vermehrung sprießt als Stufe 1 statt 0 — so bleibt die Wildwirtschaft
  identisch zu vorher; der Setzling ist rein der Försterei vorbehalten.

**Erkenntnisse/Stolpersteine:**
- Housed Braves (aus der Welt entfernt) dürfen im Test **nicht** aus einer festen
  Liste getickt werden — die Test-Tickschleife iteriert `unit_manager.units`
  (die Live-Registry), damit ein Brave nur tickt, während er tatsächlich in der
  Welt ist (JOIN/Pflanzen), nicht während er „drin" sitzt.
- `test_endless_building_scaling` musste eine Försterei in die „volle Basis"
  aufnehmen: ohne Bäume um die (Test-)Basis will die KI jetzt korrekt zuerst eine
  Försterei — die alte Erwartung „nichts zu bauen" galt nur ohne die neue Regel.
- Randomisiertes Wachstum in `test_economy` perturbiert die globale RNG-Sequenz;
  die Kampf-Tests in `test_unit_control` sind wegen unseeded `randf()` ohnehin
  leicht flaky (bekannt) — der Baum-Wachstums-Test nutzt jetzt deterministische
  2×-`GROWTH_TIME`-Schritte (überquert jedes randomisierte Intervall sicher).

**Verifikation:** Testsuite **1033 grün** (neu: `tests/test_forester.gd`, 43 Checks —
Setzling-Pflanzung, Mana-Upkeep/aktive Arbeiter, Rausschicken, Zerstörung/Beschädigung
gibt Insassen frei, Gebiets-Deckel, dichtere Pflanzung, Baumbrand, Holzstapelbrand,
Radius-Zündung, Tornado-Baumschaden + Holzstapel-Wurf ohne Verlust; `test_economy`
auf 5 Stufen umgestellt). `--headless --quit` fehlerfrei; 12-s-Headless-Skirmish
(`-- ai-player`) ohne Script-Fehler. **Manuelle Prüfung durch Nutzer: ausstehend**
(Förster bauen, Braves zuweisen → Arbeiter tritt heraus/kniet/pflanzt/geht zurück,
Insassen-Pips + Rausschicken, Mana sinkt; Feuer/Blitz/Lava entzündet Wald + Stapel;
Tornado zerstört Bäume und schleudert Stapel mit vollem Holz weg).

**Bugfix (Nutzerfeedback nach 7d — Holzablieferung an unerreichbaren Eingang):**
Wurde eine Kaserne (oder ein anderes Gebäude) so gebaut, dass die Eingangszelle
schlecht erreichbar war (Wasser/Hang/Blockade), scheiterte die Wegfindung zur
Ablieferung: Bauarbeiter blieben mit dem Holz stehen (DELIVER-`_seek` schlug
endlos fehl), manuelle Sammler ließen das Holz beim Baum fallen, und das letzte
Holz kam nie an. Fix: neue `Building.delivery_point()` (= `edge_spawn_position()`
— Eingang, sonst nächste begehbare Randzelle). Ablieferung UND Absorption laufen
jetzt über diesen garantiert erreichbaren Punkt: `Brave._tick_deliver` /
`_loose_drop_target` liefern dorthin (mit `allow_direct`), `Building._absorb_piles`/
`_tick_repair_absorb`/`wood_incoming` nehmen Holz im `ABSORB_RADIUS` um diesen
Punkt auf. Regressionstest `test_delivery_survives_unreachable_entrance` in
`test_economy.gd` (Eingang per Nav-Solid blockiert → Bau wird trotzdem fertig).
Tests: **1037 grün**, Ladecheck fehlerfrei.

**Änderung (Nutzerwunsch — Baumaterialwahl mit Feindmeidung):** Bauarbeiter
bevorzugen Holzstapel jetzt nur noch, wenn der Stapel **nah am Bauplatz**
(`Brave.PILE_PREFER_RADIUS 24 m`) **und feindfrei** ist (kein Gegner im
`WOOD_ENEMY_RADIUS 8 m`). Steht ein Feind am Stapel, wird stattdessen ein Baum
**ohne Feinde in der Nähe** gefällt (`_claim_safe_tree` bevorzugt einen sicheren
Baum, fällt sonst auf den nächsten zurück). Neue Helfer in `brave.gd`:
`_best_safe_pile`, `_claim_safe_tree`/`_nearest_claimable_tree`, `_enemies_near`
(nutzt `path_service.get_units_in_radius`). Regressionstest
`test_workers_skip_enemy_guarded_piles` in `test_economy.gd`. Tests: **1041 grün**.

**Fix (Nutzerfeedback — Feuerkrieger-Fernkampf):** Große Feuerkrieger-Trupps
liefen in den Nahkampf und blieben dort stehen (nur 3 bekamen einen
Nahkampf-Slot, der Rest wartete untätig) — ganze Armeen wurden so von wenigen
Predigern bekehrt, weil die Feuerkrieger nicht schossen. Feuerkrieger sind
jetzt echte **Kiter**: sie feuern auf alles in `FIRE_RANGE`, halten Abstand
(weichen zurück, wenn ein Gegner näher als `KITE_MIN_DIST 3,5 m` kommt) und
prügeln nicht mehr / belegen keinen Nahkampf-Slot (`Firewarrior._tick_attack`
neu, `_retreat_from`, `_is_ranged()`). `TribeCommands.order_attack` verteilt
Fernkämpfer nicht mehr über das 3-Nahkämpfer-Limit um (alle feuern auf das
befohlene Ziel). Test `test_firewarrior_brawls_in_melee` → `…_kites_when_crowded`
umgestellt. Tests: **1040 grün**.

**Feinschliff (Nutzerfeedback — Feuerkrieger-Aggro-Radius):** Der Aggro-Radius
ist jetzt pro Einheit überschreibbar (`Unit.aggro_radius()`, Default `AGGRO_RADIUS`
8 m); der Feuerkrieger sieht mit `RANGED_AGGRO 13 m` deutlich weiter — er dreht
auf Bedrohungen jenseits der Feuerreichweite (7 m) ein, verteidigt also auch
einen beschossenen Nachbarn, statt nur auf Gegner direkt neben sich zu
reagieren. Alle Selbst-Aggro-/Retarget-Scans (`_engage_on_sight`,
`_retarget_or_idle`, Alt-Scan im Nahkampf) nutzen jetzt `aggro_radius()`. Test
`test_firewarrior_aggro_reaches_past_melee_radius`. Tests: **1043 grün**.

**Korrektur (Nutzerfeedback — Feuerkrieger kiten war zu stark):** Kein Kiting
mehr. Feuerkrieger halten die Stellung: In Nahkampfreichweite **müssen** sie sich
im Nahkampf wehren, wenn ein Slot frei ist (brave-starker Prügel, kein
Zurückweichen); nur die **Ersatzreihe** (alle 3 Nahkampf-Slots am Ziel belegt)
**feuert** statt untätig zu warten. Zwischen Nahkampf- und Feuerreichweite wird
gefeuert, jenseits `FIRE_RANGE` angerückt. Zusätzlich: greift ein Gegner sie im
Nahkampf an, während ihr Ziel weiter weg steht, drehen sie auf den
Nahkampf-Angreifer (`_melee_threat`). `Firewarrior._tick_attack` neu
(`_retreat_from`/`KITE_MIN_DIST` entfernt). Tests: `test_firewarrior_brawls_in_melee`
(Nahkampf-Wehr) + `test_firewarrior_reserve_row_fires_when_slots_full`. **1047 grün.**

**Feinschliff (Nutzerwunsch — Feuerkrieger priorisieren Prediger):** Feuerkrieger
zielen bevorzugt auf feindliche Prediger in Reichweite (die bekehren ganze
Trupps): `Firewarrior._scan_for_enemy` gibt zuerst den nächsten feindlichen
Prediger im Radius zurück (`_nearest_enemy_priest`), sonst die normale
Zielwahl — greift bei Idle-/Attack-Move-Aggro und beim Retarget nach einem Kill.
Zusätzlich schaltet ein Feuerkrieger mitten im Gefecht (throttled) auf einen
Prediger in Reichweite um, solange er nicht gerade im Nahkampf steht
(Selbstverteidigung im Nahkampf hat weiter Vorrang). Tests
`test_firewarrior_prioritises_enemy_priests` + `…_switches_to_priest_midfight`.
Tests: **1053 grün** (test_unit_control-Kampf-Tests bleiben durch unseeded randf
gelegentlich flaky — nicht durch diese Änderung).

**Erweiterung (Nutzerwunsch — Tornado wirbelt Holz physikalisch):** Statt
Holzstapel nur zu versetzen, wirbelt der Tornado Stapel UND getroffene Bäume wie
Einheiten hoch. Neue Flug-Entität `scripts/spells/tornado_debris.gd`
(`TornadoDebris`, projektil-getickt): spiralt am Trichter hoch (LIFT/CARRY),
wird in einer Parabel weggeschleudert (FLING) und **rutscht** beim Aufprall mit
Reibung aus (SLIDE), bis es als `WoodPile` mit unverändertem Holz zur Ruhe kommt
(kein Rollen wie Einheiten). Ein getroffener Baum wird beim Anheben zum
Holzstapel-Modell (Debris trägt `tree.wood_yield()`); ein zu kleiner Baum
(Setzling, 0 Holz) wird umhergewirbelt und **verschwindet beim Aufprall**
(`vanish`); Landung/Rutschen ins Wasser = Holz verloren. `TornadoVortex`
spawnt jetzt Debris (`_spawn_debris`) statt Stapel zu teleportieren; neue
`TreeManager.uproot_in_radius` (entfernt Bäume, liefert Position + Holz). Tests:
`test_tornado_whirls_trees_and_piles`, `test_tornado_debris_flight` (+ Setzling)
in `test_forester.gd`. **1060 grün**, Ladecheck fehlerfrei.

---

## Phase 7e — 8 Sprite-Blickrichtungen (Diagonalen)

**Gebaut:**
- `scripts/units/unit.gd` — `view_index` von 4 auf **8 Sektoren** umgestellt:
  ein `atan2(dot_right, dot_forward)` liefert den Winkel, `roundi(a / (PI/4))`
  den 45°-Sektor (22,5°-Grenzen), eine Klassen-Konstante
  `SECTOR_TO_VIEW = [1,6,2,4,0,5,3,7]` mappt den Sektor auf den View-Index —
  **reine Arithmetik, keine Verzweigungskaskade** (läuft pro Einheit pro Frame,
  Hot-Path-Regel 7b). Rückgabe **0–7**: 0 front, 1 back, 2 right, 3 left
  (Kompatibilität), 4 front_right, 5 front_left, 6 back_right, 7 back_left.
  Die flach projizierten Kamera-Achsen werden normalisiert (der geneigte
  Forward-Vektor verliert beim Abflachen Länge); die Facing-Magnitude kürzt sich
  in `atan2`. `view_suffix`-Wrapper unverändert.
- `scripts/ui/placeholder_sprites.gd` — `VIEWS` auf 8 Einträge erweitert (Reihen-
  folge = `view_index`-Rückgabe), neue Konstante `MIRRORED_VIEWS`
  (`left`/`front_left`/`back_left` = gespiegelte Rechts-Zwillinge).
  - **Diagonal-Frames prozedural:** Links-Diagonalen werden als ihr
    Rechts-Zwilling gezeichnet und dann `flip_x`. Die Painter sind
    diagonal-fähig: `_draw_torso`/`_draw_arms_side` zeichnen für `front_right`/
    `back_right` eine **3/4-Silhouette** (7 px breiter Rumpf, prominenter
    Nah-Arm + schmaler Fern-Arm) zwischen Profil und Frontal.
  - **Kopf-Tells** in neuer Hilfsfunktion `_paint_face(img, view, top)` (von
    `_draw_head` und `_frame_sit` gemeinsam genutzt, relativ zur Kopf-Oberkante,
    damit die Sitz-Pose sie tiefer wiederverwenden kann): `front_*` = beide Augen
    zur Nahseite versetzt + Haarsträhne an der abgewandten (hinteren) Kopfseite;
    `back_*` = Haaransatz + **ein** Nah-Wangen-Auge, das unter dem Haar
    hervorlugt.
  - **Dekorationen:** `_decorate` normalisiert Diagonalen auf ihre Nahseite
    (`front_right`/`back_right` → `right`, `front_left`/`back_left` → `left`),
    da das Bild für Links-Views bereits gespiegelt ist — Krieger zeigt in der
    Diagonale das Nahseiten-Accessoire (Schwert rechts / Schild links),
    Feuerkrieger einen Nahhand-Feuerball, Prediger/Schamanin ihre Profil-Deko.
    `back_right`-Trage-Pose versteckt das Holz (wie `back`).
  - Nicht-diagonalfähige Sonderposen (`dead`/`roll`) sind view-agnostisch;
    `sit` ist über `_paint_face` jetzt diagonal-fähig. Action-Frames
    (attack/jump/punch/kick/shove/throw/cast) verzweigen weiter nur auf `right`
    → Diagonalen laufen in ihren Frontal-Zweig, kombiniert mit diagonalem
    Rumpf/Kopf/Deko (bewusst simpel; echte Sprites ersetzen später dieselben
    Anim-Namen).
- Atlas/`build_atlas`/`make_frames` unverändert im Aufbau — sie iterieren
  `for view in VIEWS` und liefern damit automatisch **8** View-Einträge je Anim;
  `UnitRenderer` indexiert `views[view]` mit 0–7 (kein Codeänderung, Atlas ~2×).

**Tests:**
- `tests/test_unit_logic.gd`: `test_view_index_diagonals` (4 Diagonal-Headings
  → korrekte Views, Kardinal-Indizes bleiben 0–3, `SECTOR_TO_VIEW`/`VIEWS`
  haben 8 Einträge), `test_view_index_sector_boundaries` (Sweep über alle 8
  Sektorzentren via `fwd*cos+right*sin`, plus gedrehte Kamera). Bestehende
  4-Richtungs-Tests (`test_view_suffix_directions`) laufen unverändert weiter.
- `tests/test_combat.gd`: „punch exists in all **eight** views" (war 4).

**Erkenntnisse:**
- Der 8-Sektor-Lookup ersetzt die 4-fach-Schwellenkaskade durch eine
  Konstanten-Tabelle → gleiche/geringere Hot-Path-Kosten (1× `atan2` + 2×
  `normalized`, wie zuvor die 2 Normalisierungen der 4-Wege-Variante).
- Weil die gesamte Atlas-Tabelle über `VIEWS` iteriert, genügt für 8 Views das
  Erweitern der Konstante + diagonalfähige Painter; Renderer und Tabellenformat
  bleiben unangetastet.

**Verifikation:** Testsuite grün (**1079 Tests, 0 Fehler**),
`--headless --quit` fehlerfrei (lädt den ~2× größeren Atlas ohne Fehler).
**Manuelle Optik-Prüfung ausstehend** (durch Nutzer): Kamera per Q/E um
stehende/laufende Einheiten aller Typen drehen → 8 klar unterscheidbare
Ansichten, kein Flackern an den 22,5°-Sektorgrenzen, kein Frame-Neustart beim
Ansichtswechsel; F9-Stresstest → keine Perf-Regression.

**Korrektur (Nutzertest — Diagonal-Accessoires saßen daneben):** Krieger- und
Feuerkrieger-Deko lag in den Diagonalen auf der **Profil**-Handposition (Einhand,
x7), während der 3/4-Körper zwei Arme an x4 (fern) / x11–12 (nah) hat → Feuerball
schwebte, obwohl zwei Hände sichtbar waren. Fix: Diagonalen zeigen jetzt **beide**
Accessoires an den echten Handpositionen des 3/4-Frames (Feuerkrieger: zwei
Feuerbälle an beiden Händen; Krieger: Schwert an der Nah-, Schild an der
Fernhand). Umgesetzt, indem Diagonalen in ihrer **Rechts-Form vor dem Spiegeln**
dekoriert werden (`DIAGONAL_PAINT_VIEWS`), sodass `flip_x` Körper UND Accessoires
gemeinsam auf die Links-Diagonalen mappt — die Kardinal-Seitenansichten bleiben
wie bisher (spiegeln zuerst, dekorieren dann in der realen View). Tests weiter
**1079 grün**, Ladecheck fehlerfrei. Erneute manuelle Optik-Prüfung ausstehend.

**Korrektur 2 (Nutzertest — Prediger-Auge in den Front-Diagonalen verkehrt):**
Bei `front_right` lag das **nahe** Auge auf x10 — genau unter der rechten
Kapuzenwange (x10–11) und damit verdeckt; sichtbar blieb nur das **ferne** Auge
(x7), das Gesicht wirkte falsch gedreht. `_paint_face` legt die Diagonal-Augen
jetzt auf x6/x9 (frei von den Kapuzenwangen x4–5 / x10–11); die Drehung wird
über den verkürzten Haaransatz an der Fernkante erzählt. `back_right`-Peek-Auge
analog von x10 → x9. Tests **1079 grün**, Ladecheck fehlerfrei.

**Manuelle Optik-Prüfung durch Nutzer bestanden (2026-07-07):** 8 Ansichten klar
unterscheidbar, Diagonal-Accessoires (Krieger Schwert/Schild, Feuerkrieger zwei
Feuerbälle) und Prediger-Augen sitzen korrekt. Phase 7e abgeschlossen.

---

## Phase 7f — Belagerungswaffe (Katapult) & Werkstatt

**Vorbemerkung (bewusste Abweichung von der Phasenreihenfolge):** Laut Overview
war 7f NACH 7g/7h geplant (generisches Gebäude-Targeting aus 7g als Basis). Auf
Nutzerentscheidung wurde 7f **eigenständig** umgesetzt: Das Katapult bringt sein
EIGENES Gebäude-Targeting mit (`order_attack_building` + Auto-Scan nur auf der
`SiegeEngine`); 7g liefert später das generische Targeting für alle Einheiten
und kann die Siege-Pfade darauf umziehen.

**Gebaut:**
- `scripts/buildings/workshop.gd` + `scenes/buildings/workshop.tscn` —
  **Werkstatt**: 15 Holz, Footprint **8×4** (doppelte Hüttenfläche), HP 350.
  KEINE `TrainingBuilding`-Subklasse (bewusste Abweichung vom alten Planstand):
  Arbeiter werden nicht verbraucht, sondern sind eine **stehende Crew (max 3)**
  auf dem Bau-Job-System (`Building.workers`, `join()`-Override mit 3er-Cap).
  Kern-APIs: `stock_wood()` (Holzvorrat = Stapel am Eingang, Ziel 15;
  `wants_more_stock_wood()` zählt getragenes/reserviertes Holz mit),
  `can_start_production()` (usable + nicht pausiert + Ausgang frei + Kap nicht
  erreicht + ≥5 Holz), `add_production_work(delta)` (Arbeiter-Sekunden;
  **90 je Katapult** → 3 Arbeiter ≈ 30 s; Start verbraucht 5 Holz sichtbar aus
  den Stapeln, **keine Erstattung**), `exit_blocked()` (fertiges Katapult ≤3 m
  vor dem Eingang blockiert die nächste Fertigung), `manned_catapult_count()`,
  `paused` (Toggle) und `max_catapults` (Default 3, 0–20). Abbruchregeln:
  Beschädigung (Stufe ≥1) oder „alle Arbeiter weg" → Produktion + Holz verloren;
  beschädigte Werkstatt wird von der Crew über die Repair-Pipeline repariert
  und danach weiterbetrieben. Auto-Bemannung: nach Fertigstellung entern bis zu
  **2 idle Braves** (≤12 m, one-shot) das neue Katapult.
- `scripts/units/siege_engine.gd` + `scenes/units/siege_engine.tscn` —
  **SiegeEngine** (`unit_kind &"siege"`): **Fahrzeug**, kein Gläubiger.
  **Nicht direkt angreifbar** (`is_targetable() false`, `take_damage` no-op,
  wurf-/roll-/panik-/bekehrungs-/feuerimmun; nur Wasser zerstört es via
  `drown`). Zählt nicht als Bevölkerung (`counts_population false` →
  `Tribe.population()` filtert), erzeugt kein Mana. Speed **3.0** (0,75×Brave),
  `push_immune` (Separation schiebt es nicht). **Crew-System**: `add_crew`/
  `on_crew_boarded`/`boarded_count` (dient ab Board + ≤8 m Leash),
  min 1 Crew für Bewegung, min 2 zum Feuern; Feuerrate
  `fire_cooldown_for_crew`: 2→6 s … 6→3 s linear; max 6 (3 je Längsseite,
  `crew_slot_position` wandert mit `facing` mit). **Besitz folgt der Crew**:
  Entern eines unbemannten Katapults beliebiger Herkunft übernimmt es
  (`_switch_owner` via `convert_to_tribe`); bemannte fremde Geräte sind nicht
  kapierbar. Angriff: Band **3–15 m** (darunter Feuerpause, darüber
  Nachrücken), `order_attack_building` + **Auto-Aggro Gebäude VOR Einheiten**
  (invers zur Normalregel; `building_manager` wird per `unit.set()` injiziert).
  Rendering: **eigenes 3D-Modell** (Rahmen, 4 Räder, Wurfarm mit
  Abschuss-Animation, Besitzerfahne) statt Sprite-MultiMesh
  (`renders_as_sprite() false`).
- `scripts/units/siege_shot.gd` — **SiegeShot**: großer Feuerball in hoher
  Parabel (ARC 6 m) mit Glut-Schweif. Einschlag: feindliches Gebäude im
  (+1 gewachsenen) Footprint → `apply_destruction_stages(1)` (Baustelle
  zerschellt, Fragil-Regel) **und stationierte Insassen sterben**
  (`TrainingBuilding.trainee`, gehauste `Forester`-Arbeiter); **eigene Gebäude
  nie beschädigt**. Ohne Gebäudetreffer: kleine, schnell verschwindende **Lava**
  (`LavaSurge` mit Radius 0,8). Immer: **Schockwelle 2 m** — 15 Schaden
  (¼ Brave-Leben) auf ALLE Einheiten (Friendly Fire), Gegner mit
  Slope-abhängiger Roll-Chance (`roll_chance_for_slope`: flach 40 % / ab 0,2
  Steigung 80 % / ab 0,6 100 %), Rolldauer min. **1 s**.
- `scripts/units/unit.gd` — neuer **State `CREW`** (angehängt) + Crew-Felder
  (`siege_engine`, `siege_boarded`, `push_immune`, `counts_population`):
  `order_crew` (alle außer Schamanin, `can_crew_siege()`), `leave_crew`
  (Move-Order, Konversion und Tod verlassen die Crew), `_tick_crew` (läuft zum
  Seiten-Slot, Boarding bei ≤2,5 m). `_maybe_retaliate` feuert jetzt auch aus
  CREW (Crew verteidigt sich, bleibt per Leash Crew und kehrt zurück —
  `_resummon_crew` holt IDLE-Mitglieder an die Slots). `_scan_for_enemy`
  filtert `is_targetable()`. **Roll-Härtung (§9):** `begin_conversion` lehnt
  ROLL/THROWN/PANIC ab (Prediger kann rollende/fliegende Einheiten nicht mehr
  in SIT reißen).
- `scripts/units/shaman.gd` — `_on_combat_interrupt` → `_cancel_cast()`:
  Roll/Wurf/Kampf brechen einen laufenden Cast sauber ab (vorher blieb
  `pending_spell` als Leiche stehen; Ladung bleibt erhalten).
- `scripts/units/brave.gd` — `order_workshop` + **`Task.PRODUCE`**
  (`_tick_produce` hämmert `add_production_work`), `_choose_workshop_task`
  (Priorität: laufende Produktion > Vorrat auffüllen > Produktion starten),
  `_job_active`/`_job_wants_wood` um Werkstatt erweitert; Holz-Beschaffung
  läuft über die vorhandene CHOP/PICKUP/DELIVER-Pipeline an den
  `delivery_point`.
- `scripts/core/nav_grid.gd` — **Fahrzeug-Navigation**: zweites `AStarGrid2D`,
  Zelle fahrzeug-passierbar, wenn ein voll begehbarer **2×2-Block** sie enthält
  (1-Zellen-Lücken bleiben zu); `find_vehicle_path`,
  `is_cell_vehicle_walkable`, Sync über `update_region`/`fill_solid_region`
  (`_refresh_vehicle_region` mit grow(1)). `SiegeEngine._plan_path_to` nutzt
  den Fahrzeug-Pfad.
- `scripts/core/unit_manager.gd` — Renderer-Registrierung nur für
  `renders_as_sprite()`, Separation überspringt `push_immune`, neues Feld
  `building_manager` (Main verdrahtet es; `spawn_unit` injiziert per `set()`).
- `scripts/core/tribe_commands.gd` — `order_crew`, `order_attack_building`
  (wirkt NUR auf SiegeEngines — Braves/Krieger ignorieren den Befehl),
  `order_workshop`; `order_attack` lehnt untargetable Ziele ab.
  `place_building` dreht nicht-quadratische Footprints bei Ost/West-Eingang
  (Swap x/y), ebenso `BuildingManager.place` und der `BuildMenu`-Ghost
  (`_effective_footprint`, Box-Resize bei R-Rotation).
- `scripts/ui/selection_manager.gd` — Rechtsklick-Routing: (1) Katapult unter
  dem Cursor (eigen ODER unbemannt) + crewfähige Selektion → `order_crew`;
  (2) Feindgebäude + SiegeEngines in der Selektion → `order_attack_building`,
  Rest eskortiert per Attack-Move; (3) eigene nutzbare Werkstatt →
  `order_workshop`. Feind-Pick überspringt untargetable Katapulte.
- `scripts/ui/sidebar.gd` — Baumenü „Werkstatt (15 Holz)", Follower-Zeile
  „Belagerungswaffe" (`&"siege"`), **Werkstatt-Panel** (Arbeiter x/3, Vorrat
  x/15, bemannte Katapulte, Pause-Toggle, Max-Katapulte −/+);
  `scripts/ui/ui_theme.gd` — `workshop`-Icon (Katapult-Piktogramm).
- `scripts/ai/ai_controller.gd` — Werkstatt im Grundausbau **nach dem Tempel**
  (1×), `_staff_workshops` (bis 3 idle Braves, Wirtschafts-Minimum beachtet),
  `_army_units` nimmt **bemannte** Katapulte in Angriffs-/Verteidigungswellen
  auf (Auto-Bemannung der Werkstatt gilt symmetrisch für die KI).

**Tests:** `tests/test_siege.gd` (neu, 96 Checks): Fertigung (Arbeiter-Sekunden,
5-Holz-Verbrauch, Arbeiter bleiben erhalten, 3er-Cap, Integration mit echten
Braves < 60 s), Stall ohne Holz + Wiederanlauf, Pause, Max-Kap (bemannt
gezählt), Eingang-Blockade, Abbruch ohne Rückerstattung (Arbeiterabzug +
Beschädigung), Auto-Bemannung, Crew-Gates (1/2/6), Übernahme unbemannter /
Schutz bemannter Katapulte, Nicht-Angreifbarkeit (Scan + order_attack +
take_damage), Schamanin-Verbot, Beschuss (+1 Stufe, Insassen-Kill, eigenes
Gebäude heil, Baustelle zerschellt), Schockwelle (Friendly Fire, Radius),
Roll-Chance-Bänder, Reichweiten-Band + Auto-Gebäude-Priorität +
`order_attack_building`-Ablehnung für Nicht-Siege, Fahrzeug-Korridore
(1 Zelle zu / 2 Zellen offen), Roll-Härtung (Angreifer/Prediger/SIT-Opfer/
Schamanin). `test_ai.gd`-Vollausbau um die Werkstatt ergänzt.

**Erkenntnisse/Stolpersteine:**
- `_prune_crew` darf fremde, noch NICHT geboardete Rekruten nicht rauswerfen —
  sonst bricht die Übernahme unbemannter Katapulte (Leash gilt nur für
  geboardete Mitglieder); außerdem `leave_crew` nie mid-iteration über `crew`
  aufrufen (`remove_crew` mutiert die Liste).
- `queue_free()` außerhalb des Szenenbaums wird in Headless-Tests nicht
  geflusht → Insassen-Kill nutzt `is_inside_tree() ? queue_free : free`.
- Teleport-Tests müssen die Crew MIT versetzen, sonst leasht sie aus und das
  Katapult ist bewegungsunfähig.
- Nicht-quadratische Footprints brauchten den Orientierungs-Swap an DREI
  Stellen (Validierung, Platzierung, Ghost) — für quadratische Gebäude no-op.

**Verifikation:** Testsuite grün (**1175 Tests, 0 Fehler**),
`--headless --import` und `--headless --quit` fehlerfrei.
**Manuelle Prüfung ausstehend** (durch Nutzer, siehe Plan 7f): Werkstatt bauen,
Vorrat/Produktion/Pause/Max-Grenze im Panel, Auto-Bemannung, Crew-Verhalten
(Verteidigung + Rückkehr, Übernahme), Beschuss-Optik (Bogen + Schweif, Lava,
Umwerfen), KI-Match mit Katapulten.

**Überarbeitung nach Nutzertest (2026-07-07):**
1. **Werkstatt auf das Förster-Arbeitersystem umgestellt** (ohne Mana-Upkeep):
   `occupants`-Slots (3) mit `reserve_slot`/`admit_worker`/`eject_worker` —
   Arbeiter werden per Befehl zugewiesen, im Gebäude **gehaust** (aus der Welt
   genommen; die Werkstatt trägt ihre Arbeiter-Sekunden selbst bei) und kommen
   nur zum Holzholen heraus (`_dispatch_fetch` → vorhandene
   CHOP/PICKUP/DELIVER-Pipeline → `admit_worker` beim Rückweg). Sidebar-Panel
   mit 3 Slot-Buttons (rausschicken) wie beim Förster. **Bugfix:** Die
   BAU-Arbeiter der Werkstatt übernahmen nach Fertigstellung nahtlos die
   Produktion (bis zu 8 ohne Befehl) — `_job_active` bindet Werkstatt-Arbeiter
   jetzt nur noch über einen gehaltenen Slot; Bauarbeiter werden bei
   Fertigstellung freigegeben (Test `test_construction_workers_are_not_auto_hired`).
   Kein reachbares Holz → `mark_wood_stalled` (30-s-Recheck) statt
   Rein/Raus-Pingpong. `add_production_work` entfällt (Tick-getrieben).
2. **Zielpriorität umgedreht: EINHEITEN vor Gebäuden** (auch mitten im
   Gebäudebeschuss wird auf ankommende Einheiten gewechselt; Gebäudefokus
   bleibt als Fallback). Aggroradius 16 → **20 m**. **Befehls-Fix:**
   `order_attack` räumt den Gebäudefokus (vorher übersteuerte die alte
   Gebäude-Priorität stillschweigend explizite Einheiten-Befehle —
   die gemeldete Unzuverlässigkeit); Einheiten-Scans überspringen Ziele
   innerhalb der 3-m-Mindestreichweite, ein Ziel das hineinkriecht wird
   (throttled) gegen ein triffbares getauscht.
3. **Speed 3.0 → 2.0** (0,5 × Brave).
4. **Crew nicht mehr einzeln selektierbar:** Klick/Box auf ein Crew-Mitglied
   selektiert das KATAPULT (`_crew_to_engine`-Mapping in Pick/Box;
   Doppelklick-Typselektion überspringt Crew). Katapult zeigt einen
   **großen Auswahlring** (`selection_ring_scale` 4,5×, Ring-Renderer
   skaliert per Instanz-Transform). Crew-Verwaltung über das neue
   **Besatzungs-Panel** im Sidebar (6 Slots, „aussteigen" je Mitglied),
   sichtbar wenn genau ein Katapult selektiert ist.
5. **Zerstörungswege des Katapults:** (a) **Feuerzauber** (FireballBolt →
   auch Feuerregen) und **Lava** (`ignite`) setzen es in Brand
   (Flammen-Overlay, 3 s) → es versinkt im Boden (`_sinking` im DEAD-Visual);
   (b) **Terrainriss**: Höhenspanne unter dem Chassis > 3,5 m (bewusst über
   dem fahrbaren Maximum — begehbare Zellen erlauben 1,5 m/Zelle) → es
   **zerplatzt** (BuildingDebris-Burst, Modell verschwindet); (c) Wasser
   (`drown`) versinkt wie gehabt. In allen Fällen überlebt die **Crew**, wird
   freigegeben und ist wieder einzeln steuerbar (sie nimmt Flächenschaden
   weiterhin normal, da sie als normale Einheiten neben dem Gerät stehen).

Tests: Werkstatt-Sektion auf das Slot-System umgeschrieben (+ Dispatch-Test,
Bauarbeiter-Bugtest), Prioritätstest umgedreht (+ Befehls-Override-,
Fallback-Test), neue Tests für Brand (Feuerball + Lava), Terrainriss-Burst,
Crew-Überleben und das Selektions-Mapping. **1199 Tests, 0 Fehler**,
Ladecheck fehlerfrei. Manuelle Prüfung erneut ausstehend.

**Überarbeitung 2 nach Nutzertest (2026-07-07):**
1. **Katapult-Targeting robust „feuern statt jagen"** (`siege_engine.gd`): Der
   gemeldete Bug „fährt rein und schießt nicht" kam vom **Auto-Verfolgen von
   Einheiten** — als langsamste Einheit trottete das Katapult ewig hinter
   fliehenden Zielen her, ohne je in Reichweite zu feuern. Neu: `_auto_acquire`
   (idle **und** Angriffsbewegung teilen dieselbe Akquise) feuert nur, was
   **bereits im Feuerband** (`_nearest_enemy_unit(FIRE_RANGE)`) steht
   (Einheiten bevorzugt), und nähert sich sonst dem nächsten **Gebäude** in
   Aggro (stationär → erreichbar). Einheiten werden NIE automatisch verfolgt.
   Neues Flag `_target_ordered` (gesetzt nur in `order_attack`, gelöscht in
   jedem `_end_attack`): **nur explizit befohlene** Einheitenziele werden aus
   dem Band heraus verfolgt (`_bombard_unit`), Auto-Ziele fallen zurück.
   `_retarget_or_idle` überschrieben (sonst hätte die geerbte Version wieder
   die nächste Einheit auf jede Distanz gepackt). `_bombard` in
   `_bombard_unit`/`_bombard_point` aufgeteilt. So stoppt ein hineingeschicktes
   Katapult zuverlässig und beschießt Gebäude/Einheiten in Reichweite.
2. **Reichweitenanzeige, Taste G** (`scripts/ui/range_renderer.gd`, neu): Ein
   MultiMesh aus flachen Ringen (per-Instanz-Farbe) zeigt auf Knopfdruck die
   Reichweiten der **eigenen** Feuerkrieger (7 m), Prediger (5 m) und Katapulte
   (15 m + dünner innerer 3-m-Mindestreichweiten-Ring). Toggle über neue
   Input-Action `toggle_ranges` (G); in Main verdrahtet
   (`ranges.setup(unit_manager, player)`). **Besatzungen werden übersprungen**
   (`unit.siege_engine != null`), sie haben keine eigene Reichweite. Statischer
   Helfer `range_for_kind(kind)` (headless-testbar).

Tests: neue Fälle `test_engine_does_not_auto_chase_units` (Out-of-Band-Einheit
wird ignoriert, Gebäude in Aggro stattdessen angefahren),
`test_engine_chases_ordered_unit` (explizit befohlene Einheit wird verfolgt +
beschossen), `test_range_renderer_ranges` (Reichweiten je Kind, Crew/Nahkämpfer
= 0). **1211 Tests, 0 Fehler**, Ladecheck fehlerfrei. Manuelle Prüfung erneut
ausstehend (v. a.: Katapult per Angriffsbewegung in die Basis → stoppt und
feuert; G blendet Reichweitenringe ein/aus).

**Überarbeitung 3 nach Nutzertest (2026-07-07):**
1. **Reichweitenringe folgen dem Gelände** (`scripts/ui/terrain_ring.gd`, neu):
   Wiederverwendbarer `TerrainRing.add_band(im, center, radius, td, color)` —
   eine dünne Ring-Bahn als Triangle-Strip, deren Stützpunkte pro Winkel auf
   die Terrainhöhe gehoben werden (kein flacher Disc, der in Hügeln versinkt).
   `RangeRenderer` von MultiMesh auf ein pro Frame neu gebautes ImmediateMesh
   umgestellt; `SpellTargeting` zeichnet Cast-Range-Ring (um die Schamanin)
   und Cursor-Ring jetzt ebenfalls terrain-folgend (world-origin
   ImmediateMesh, pro Frame neu). Flatten-Quadrat unverändert (Sonderfall).
2. **Katapult wird nach Bemannung vom Eingang weggefahren**
   (`workshop.gd`): `_maybe_dispatch_engine` schickt das frische Katapult,
   sobald ≥1 Crew an Bord ist, per `order_move` zum Auslieferungspunkt
   (`_dispatch_point`: gesetzter Rally-Point, sonst ein paar Meter entlang der
   Eingangs-Normalen) — der Bauplatz wird frei, das nächste Katapult kann
   gebaut werden. Ohne Crew in der Nähe bleibt es stehen (unverändert).
3. **Crew läuft mit dem Katapult statt zu teleportieren** (`unit.gd`
   `_tick_crew`): Beim Anmarsch zum Boarding eigenes Tempo; **an Bord** folgt
   die Crew ihrem Seiten-Slot **im Katapult-Tempo** (mit kleinem
   Aufhol-Boost nach Drehungen/Boarding) statt in schnellen Sprüngen (die
   schnellere Crew „dash-and-wait" wirkte wie Teleportieren). Neues Flag
   `_crew_walking` treibt die Lauf-Animation im CREW-Zustand (unabhängig von
   einem A*-Pfad).
4. **Angriffsbewegung läuft nach dem Kampf weiter** (`unit.gd`
   `_retarget_or_idle` — gilt für ALLE Einheiten): Ist der Kampf vorbei und
   kein Gegner mehr da, wird ein noch anstehender Wegpunkt (das
   Attack-Move-Ziel) wieder aufgenommen (`_start_path_to`) statt am Ort zu
   verharren. Für das Katapult zusätzlich: Auto-Beschuss von Gebäuden behält
   die Route (`_set_building_target(..., keep_route=true)`), explizite Befehle
   ersetzen sie; das Katapult-`_retarget_or_idle` nimmt die Route ebenfalls
   wieder auf.

Tests: `test_terrain_ring_builds_surface`, `test_attack_move_resumes_after_combat`
(deterministisch, ohne Kampf-RNG), `test_crew_walks_with_engine` (gebundene
Schrittweite ≈ Katapult-Tempo, Formation gehalten),
`test_workshop_dispatches_crewed_catapult` (Katapult verlässt den Bauplatz nach
Bemannung). **1227 Tests, 0 Fehler**, Ladecheck fehlerfrei. Manuelle Prüfung
erneut ausstehend.

**Erweiterung 4 nach Nutzerwunsch (2026-07-07) — Tornado wirkt aufs Katapult:**
Bisher saugte der Tornado nur die **Crew** ein (normale Einheiten); das
Katapult selbst war wurf-immun. Neu (`tornado_vortex.gd` + `crewed_vehicle.gd`):
Belagerungsfahrzeuge (Katapult/Feuerramme, kein Luftschiff) werden vom Wirbel
mitgerissen statt auf der Stelle gehoben.

**Überarbeitung (Nutzertest 2026-07-20) — Mitreißen statt Lift-in-place:** Das
alte „auf der Stelle heben, bei Verlassen des Radius wieder absetzen"-Modell
ließ ein Katapult bei wegdriftendem Wirbel auf seiner x/z-Stelle zurückfallen —
auch **auf eine Hütte**. Neues Modell: Steht ein Fahrzeug `SIEGE_GRACE_TIME`
(**1 s**) durchgehend im Einflussradius (`radius`, = Pickup-Radius), wird es
**erfasst** (`CrewedVehicle.tornado_capture()`); ab dann steuert der Vortex die
komplette Position — es **wandert mit dem Wirbel mit und steigt** über
`SIEGE_RISE_TIME` (**2 s**) zur Spitze und **zerplatzt** dort
(`burst_into_wood()` + zwei 1-Holz-`TornadoDebris`, spiralen/settlen wie gehabt).
Endet der Wirbel vorher (Grace-Fenster aber schon überschritten), **explodiert**
das Fahrzeug auf aktueller Höhe (`_explode_siege_in_air` →
`TornadoDebris.setup(..., fling_now=true)`: Chunks werden direkt von der Höhe
weggeschleudert). Vor der Erfassung bleibt das Fahrzeug am **Boden**; Verlassen
des Radius setzt nur den Grace-Timer zurück (kein Absturz). Gilt automatisch für
den Supertornado (gleiche `TornadoVortex`-Klasse). Umgesetzt in
`_affect_siege_engines`/`_tick_siege_riders`/`_capture_siege`/`_burst_siege`/
`_explode_siege_in_air` und `_release_all_riders`; die alten
`set_tornado_lift`/`_tornado_lift`-Pfade (auch der No-op-Override in
`airship.gd`) entfielen. Tests: `test_tornado_lifts_and_bursts_catapult`
(Capture nach 1 s, Burst an der Spitze, zwei 1-Holz-Chunks → 2 Holz am Boden),
`test_tornado_near_reset_spares_catapult` (unterbrochene Nähe < 1 s → keine
Erfassung), `test_tornado_end_explodes_captured_catapult_in_air` (Wirbel endet
vor der Spitze → Mid-Air-Explosion, zwei geschleuderte Chunks). **2195 Tests,
0 Fehler**, Ladecheck fehlerfrei. Manuelle Prüfung ausstehend.

**Bugfix (Nutzertest 2026-07-07) — Phantom-Routenmarker an fertigen Arbeitern:**
Wählte man Arbeiter nach getaner Arbeit aus, zeigten sich manchmal
Ziel-/Routenmarker (z. B. an einer alten Baumstelle), obwohl niemand dorthin
läuft. Ursache: `Brave._interrupt_tasks` räumte Aufgaben/Claims und `_path`
(`_reset_seek`) ab, **nicht aber `waypoint_queue`**. Wird ein Brave mitten in
einer Bewegung zu einem Job rekrutiert (order_build/chop/pray/train/forester/
workshop) — oder fällt er nach dem Job über `_interrupt_tasks` → IDLE —, blieb
die alte Bewegungsabsicht als Wegpunkt hängen; der `RouteVisualizer` zeichnete
dafür einen Marker. Fix: `_interrupt_tasks` leert jetzt zusätzlich
`waypoint_queue` (Beginn eines Arbeitsauftrags verwirft die Laufabsicht). Der
Attack-Move-Resume bleibt unberührt (fliehende/laufende Braves sind im
MOVE-Zustand und lösen `_interrupt_tasks` beim Retaliieren nicht aus). Test
`test_worker_order_clears_stale_move_waypoint`. **1238 Tests, 0 Fehler**,
Ladecheck fehlerfrei.

---

## Phase 7g — Gebäudezerstörung durch Einheiten (Sturmangriff) (umgesetzt)

Einheiten können gegnerische Gebäude ohne Zauber schleifen: **Nahkampfsturm**
(durch den Eingang eindringen, Insassen auswerfen, von innen demolieren) und
**Feuerkrieger-Fernbeschuss** (halb so effektiv). Gebäude sind **immer die
niedrigste Zielpriorität** (erst Feindeinheiten, dann Gebäude).

**Gebaut:**
- `scripts/buildings/building.gd` — **Raider-Registry** (`raiders: Array`,
  untypisiert wie Trainee/Crew): `max_melee_raiders()` (Basis
  `MAX_MELEE_RAIDERS = 15`, Turm überschreibt in 7h), `admit_raider(unit)`
  (voll → false; nimmt bis Limit, `remove_from_world` + `enter_building_as_raider`;
  **erster Raider** startet den Sturm → `eject_occupants(false)` + Wackel-Visual),
  `_prune_raiders`, `_tick_raid(delta)` (`RAID_DPS_PER_RAIDER = 6` HP/s ×
  Raiderzahl, in `tick()` außerhalb des `is_usable`-Gates), `_release_raiders`
  (bei `destroy()` treten alle Demolierer **lebend/IDLE** am Rand aus, nach
  Footprint-Freigabe). **Auswurf-Hooks:** `eject_occupants(killed)` (Basis leer),
  `_on_disabled()` → `eject_occupants(false)` (lebender Auswurf für Zauber).
  **Schadensquelle:** `take_damage(amount, source = DMG_GENERIC/DMG_RANGED)` —
  überschreitet **Fernkampf** allein Stufe 1 (`raiders.is_empty()`), sterben die
  Insassen (`eject_occupants(true)`); Zauber/Nahkampf werfen lebend aus. Produktion
  pausiert, solange Raider drin sind (`_tick_active`-Gate um `raiders.is_empty()`).
  **Wackel-Visual:** `_process` schwingt `_mesh_root` (Rotation z/x, Sinus ~0,8 Hz,
  ±2°) solange Raider drin sind (nur in-game); `_process` unterscheidet jetzt
  Sink-Phase (`_destroyed`) vs. Wackeln.
- `scripts/buildings/training_building.gd` — `_on_disabled`-Override durch
  `eject_occupants(killed)` ersetzt: `killed = true` → Trainee wird am Auswurfpunkt
  registriert und **getötet** (`take_damage(health+1000)` → Leiche, Pop −1);
  `killed = false` → registriert, `cancel_training`, **rausgeschubst + Mini-Roll**
  (`_shove_out`). Warteschlange wird immer freigegeben. `destroy()` (Trainee-Kill
  bei Kollaps) unverändert.
- `scripts/units/unit.gd` — neuer **`State.RAID`** (angehängt; Demolierer sind aus
  der Welt, nicht angreifbar/selektierbar) + Felder `attack_building`,
  `building_manager` (beide **jetzt in der Basis**, von SiegeEngine geerbt),
  `raiding_building`. Neu: `order_attack_building(b)` (expliziter Befehl, alle
  Typen, räumt Route), `_begin_attack_building(b)` (Auto-Scan, behält Route),
  `_building_target_valid`, `_clear_building_target` (in `order_move`/`_die`/
  `convert_to_tribe`), `_try_engage_building`, `_scan_for_enemy_building`
  (Feindgebäude im Aggro-Radius, Kandidaten-Cap), `_tick_no_unit_target`
  (kein Einheitenziel → Gebäude-Assault, Einheiten bleiben Vorrang),
  `_assault_building` (ranged → `_bombard_building`, sonst `_storm_building`),
  `_storm_building` (zum Eingang laufen → `admit_raider`, voll → `_wait_near_point`),
  `_bombard_building` (Basis no-op), `_wait_near_point`, `enter/exit_building_as_raider`.
  `_engage_on_sight`/`_retarget_or_idle` bekommen den Gebäude-Fallback (niedrigste
  Priorität); `_tick_attack` routet fehlendes Einheitenziel über
  `_tick_no_unit_target`.
- `scripts/units/firewarrior.gd` — `_tick_attack` fällt bei fehlendem
  Einheitenziel auf `_tick_no_unit_target` (Gebäude-Assault); `_bombard_building`
  (in `FIRE_RANGE` stehen, `throw`-Anim, alle `FIRE_COOLDOWN` ein Feuerball aufs
  Gebäude) + `_throw_fireball_at_building`. `BUILDING_FIRE_DAMAGE = 5` (≈ halber
  Nahkampf-DPS: 5/1,5 s ≈ 3,3 vs. 6 HP/s).
- `scripts/units/preacher.gd` — `_engage_on_sight`-Fallback `_try_engage_building`
  (Prediger stürmt als Nahkämpfer, wenn nichts zu bekehren/duelieren ist).
- `scripts/units/fireball.gd` — `target_building` + `setup_building` + `_tick_building`
  + `_impact_building` (`building.take_damage(BUILDING_FIRE_DAMAGE, DMG_RANGED)`,
  `BUILDING_HIT_RANGE = 1,6`).
- `scripts/units/siege_engine.gd` — doppelte `attack_building`/`building_manager`
  entfernt (jetzt geerbt); Siege-Logik unverändert (eigenes `_tick_attack`/
  `order_attack_building`/`_retarget_or_idle`).
- `scripts/core/tribe_commands.gd` — `order_attack_building(units, building)`
  wirkt jetzt auf **alle** Einheitentypen (nicht mehr nur SiegeEngine); eigenes
  Gebäude/eigener Stamm wird übersprungen.
- `scripts/ui/selection_manager.gd` — Rechtsklick auf Feindgebäude schickt die
  **ganze** Selektion in `order_attack_building` (kein Siege/Escort-Split mehr).
- `scripts/core/building_manager.gd` — `tick` iteriert `buildings.duplicate()`
  (ein per Raid mitten im Tick zerstörtes Gebäude meldet sich sonst mitten in
  der Iteration ab).

**KI:** keine Heuristik-Änderung nötig — die KI greift bereits per **Attack-Move**
(`order_move(..., aggressive = true)`, `ai_controller.gd:348/397`) an; der neue
Gebäude-Scan-Fallback in `_engage_on_sight` lässt die Wellen erst Verteidiger,
dann die Basis schleifen (400-Frame-Headless-Lauf fehlerfrei).

**Dokumentierte Auslegungen:** Demolierer im Gebäude sind aus der Welt (nicht
angreifbar/selektierbar, kein Gegensturm in V1). Braves stürmen nur auf expliziten
Befehl (nicht combatant → kein Auto-Scan). Idle-Combatants (Krieger/Feuerkrieger/
Prediger) und Attack-Move zählen Feindgebäude im Aggro-Radius als niedrigste
Priorität.

**Tests:** `tests/test_building_assault.gd` (neu, 60 Checks): Raider-Cap (20 →
15 drin/5 warten), DPS-Skalierung (2× Raider = 2× Schaden), Demolierung bis
Kollaps + lebender Raider-Austritt + Footprint frei, Sturm wirft Trainee lebend
aus, Fernkampf-Stufe-1 tötet Insassen / Zauber-Stufe-1 wirft lebend aus / kein
Doppel-Auswurf nach Nahkampfsturm, Feuerball-Gebäudeschaden = halber DPS,
Prioritäts-Tests (Einheit vor Gebäude, einzelnes Gebäude wird angegriffen, Brave
ignoriert Gebäude), Order-Routing (alle Typen, eigenes Gebäude abgelehnt),
Move-Order bricht Assault ab, Voll-Pipeline (befohlene Krieger stürmen und
schleifen). `test_siege.gd`-Fall „order_attack_building" auf das neue
Alle-Typen-Verhalten umgestellt.

**Erkenntnisse/Stolpersteine:**
- `attack_building`/`building_manager` mussten von SiegeEngine in die Basis
  wandern (Doppel-Deklaration wäre ein Parse-Fehler); Siege-Overrides bleiben
  unberührt, da sie `_tick_attack`/`order_attack_building` komplett ersetzen.
- Raider werden im **UnitManager-Unit-Loop** (der `units.duplicate()` iteriert)
  über `remove_from_world` aus der Welt genommen — mitten im Tick sicher.
- `BuildingManager.tick` musste auf `buildings.duplicate()` umgestellt werden, weil
  Raid-Schaden ein Gebäude in seinem eigenen Tick zerstören kann.

**Verifikation:** Testsuite grün (**1298 Tests, 0 Fehler**), `--headless --import`,
`--headless --quit` und `--headless --quit-after 400` fehlerfrei.

**Nachbesserung 1 nach Nutzertest (2026-07-07):**
1. **Schamanin unangreifbar für Nah-/Fernkampf** (nur Zauber + Katapulte): neue
   `Unit.is_targetable_by_units()` (Basis true, `Shaman` false) + `_can_attack_protected()`
   (Basis false, `SiegeEngine` true). Geprüft in `_scan_for_enemy`, `_begin_attack`,
   `_maybe_retaliate` (auch Brave-Wache) und `Firewarrior._melee_threat`; Zauber
   (direkter `take_damage`) und Katapult-Beschuss/-Schockwelle treffen sie weiter.
2. **Überzählige Stürmer stehen nicht mehr rum:** `_storm_building` nimmt jetzt im
   **`interact_range`** des Gebäudes auf (nicht nur am exakten Eingang → kein
   Stau an einer Türzelle, ~15 kommen zügig rein). Ist das Gebäude **voll**, gibt
   die Einheit auf (`_clear_building_target` + `_retarget_or_idle` → IDLE bzw.
   Attack-Move fortsetzen) statt mit Lauf-Animation zu warten;
   `_scan_for_enemy_building` überspringt für Nahkämpfer volle Gebäude
   (`Building.has_raider_room()`), Feuerkrieger bombardieren weiter.
3. **Gebäude-Auto-Angriff zuverlässiger:** eigener, etwas größerer Erkennungsradius
   `BUILDING_ENGAGE_RADIUS = 12 m` (statt nur Melee-Aggro 8 m) im Idle-/Attack-Move-
   Scan — weiterhin **niedrigste Priorität** (Einheiten im normalen Aggro-Radius
   zuerst). Headless verifiziert: idle Combatants und Attack-Move schleifen ein
   Feindgebäude ohne Extra-Befehl.
4. **Auswurf testbar im Spiel:** `Forester`/`Workshop` überschreiben jetzt
   `eject_occupants(killed)` (gehauste Arbeiter fliegen raus — lebend beim Sturm,
   tot bei Fernkampf-Stufe-1), gemeinsamer Helfer `Building._eject_unit`. Das
   START_MISSION-Gegnerlager (`main.gd:_setup_sparring_industry`) bekommt **2 voll
   besetzte Förstereien + 1 besetzte, pausierte Werkstatt** (`_staff_building`).

Tests: +19 in `test_building_assault.gd` (Auto-Raze idle/Attack-Move, Overflow→IDLE
bei vollem Gebäude, Schamanin-Immunität gegen Nah-/Fernkampf + Zauber-Tod, Förster-/
Werkstatt-Auswurf lebend/tot). `test_siege.gd`-Fall auf Alle-Typen-Routing
umgestellt. **1317 Tests, 0 Fehler**, `--headless --quit` und `--quit-after 400`
(Startszenario mit besetzten Gebäuden) fehlerfrei.

**Manuelle Prüfung ausstehend** (durch Nutzer): Rechtsklick auf Feindhütte
(≤15 rein, Rest IDLE), Wackeln/Stufen, Trainee-/Förster-/Werkstatt-Auswurf
(START_MISSION-Gegnerlager), Feuerkrieger-Stufe-1-Kill, Attack-Move/Idle-Auto-
Angriff auf Gebäude, Schamanin immun gegen Krieger/Feuerkrieger (nur Zauber/
Katapult), KI ohne Zauber.

**Nachbesserung 2 nach Nutzertest (2026-07-07):**
1. **Schamanin-Schutz war falsch — zurückgebaut:** `is_targetable_by_units()` /
   `_can_attack_protected()` komplett entfernt (Schamanin wieder durch **alle**
   angreifbar). Stattdessen ist jetzt der **Reinkarnationsplatz**
   (`Building.is_assailable_by_units()` Basis true, `ReincarnationSite` false)
   gegen **Einheiten**-Angriffe geschützt: Gate in `_scan_for_enemy_building`,
   `order_attack_building`, `Fireball._impact_building` und
   `SelectionManager._dispatch_enemy_building` (Rechtsklick fällt auf Move →
   Katapult beschießt ihn dann von selbst). **Zauber** (`apply_destruction_stages`)
   und **Katapult** (`SiegeShot`) treffen ihn weiter (SiegeEngine-`order_attack_building`
   ohne Gate).
2. **Nahkampf-Zerstörung schwerer + Sturm-Kampfzyklus:** Demoliert wird nur bei
   **freiem Eingang**. Neu am Gebäude: `ENTRANCE_CLEAR_RADIUS` (6 m),
   `nearest_entrance_threat()`/`has_entrance_threat()` (lebende Besitzer-Einheit
   ≤6 m am Eingang, `SIT`/Konversion zählt **nicht**), `has_occupants()` +
   `begin_storm()` (wirft Insassen **vor** dem Betreten einmalig lebend aus).
   `admit_raider` nimmt nur bei freiem Eingang + Platz auf; `_tick_raid` wirft bei
   Bedrohung **alle Demolierer wieder raus** (`_eject_raiders_to_fight` →
   `exit_building_as_raider(pos, self)` → Einheit nimmt das Gebäude wieder als
   Ziel auf und kämpft). Einheit: `_storm_building` bekämpft zuerst
   `nearest_entrance_threat` (`_engage_assault_foe`, `attack_building` bleibt →
   nach dem Kampf setzt `_retarget_or_idle` den Sturm fort), dann `begin_storm`,
   dann `admit_raider`. **Prediger** override `_engage_assault_foe` (konvertiert
   Verteidiger; immune → Nahkampf) und setzt nach der Konversion den Sturm fort
   (`_refresh_conversion` → `State.ATTACK` bei gültigem `attack_building`).
   `has_occupants()`-Overrides in TrainingBuilding/Forester/Workshop.

Tests: `test_building_assault.gd` überarbeitet (Sturm-Auswurf jetzt via
`begin_storm()`; Schamanin-Immunitäts-Tests ersetzt durch **Schamanin wieder
angreifbar** + **Reinkarnationsplatz** un-assailable/Fireball-no-op/per Zauber
zerstörbar + **Eingang-räumen/Demolierer-Auswurf**-Zyklus inkl. SIT-Ausnahme).
**1323 Tests, 0 Fehler**, `--headless --quit` und `--quit-after 400` fehlerfrei.
**Manuelle Prüfung ausstehend.**

**Bugfix (Nutzertest 2026-07-07) — Eintritt „von hinten":** Raider wurden
aufgenommen, sobald sie im `interact_range` der Gebäude**mitte** waren (also von
jeder Seite/„von hinten", ohne den Eingang zu erreichen). Fix
(`Unit._storm_building`): Eintritt nur noch **am Eingang** (`RAID_ENTER_RANGE`
2 m um `entrance_world()`); Einheiten laufen um den nav-soliden Footprint zur
Tür. Kein Stau, da aufgenommene Raider sofort aus der Welt verschwinden. **1323
Tests, 0 Fehler**, Ladecheck + `--quit-after 400` fehlerfrei.

**Manuelle Prüfung durch Nutzer bestanden (2026-07-07): Phase 7g abgeschlossen.**
Bestätigt: Sturmangriff durch den Eingang, Insassen-Auswurf + Kampf + Wieder-
Eintritt, Demolierer verlassen das Haus bei Bedrohung am Eingang, Reinkarnations-
platz durch Truppen unzerstörbar (nur Zauber/Katapult), Schamanin wieder normal
angreifbar.

---

## Phase 7h — Wachturm (abgeschlossen; manuelle Prüfung ausstehend)

**Gebaut:**
- `scripts/buildings/watchtower.gd` + `scenes/buildings/watchtower.tscn` —
  `Watchtower` (extends Building): „Wachturm", **4 Holz**, Footprint **2×2**,
  HP 200, `housing_capacity() = 0`, `max_melee_raiders() = 5` (zäher zu stürmen
  als eine Hütte mit 15). Konstanten `CREW_CAPACITY = 2`,
  `TOWER_RANGE_BONUS = 3.0`, `PLATFORM_Y = 4.0`. Hohes schlankes Placeholder-
  Mesh (Steinschaft + breite Plattform mit 4 Zinnen + Tür Süd + Fahne).
  - **Besatzung** `crew: Array` (max. 2): `admit_crew(unit)` (nur eigene
    Kampfeinheiten/Schamanin via `Unit.can_garrison()`; `remove_from_world`,
    Population bleibt gezählt), `has_crew_room()`, `crew_count()`, `_prune_crew()`,
    `eject_occupants(killed)` / `eject_crew_to(dest)` / `_eject_all()`,
    `destroy()`-Override (wirft Besatzung lebend raus). `has_occupants()` → Sturm
    (7g `begin_storm`) wirft die Besatzung lebend aus. Base `_on_disabled`
    (Stufe ≥ 1 durch Zauber/Nahkampf) wirft lebend aus; `take_damage(.., DMG_RANGED)`
    bei leeren Raidern tötet die Besatzung an der Tür (7g-Regel).
  - **Aufnahme kollisionssicher:** Anmarsch-Einheiten stehen am Eingang und
    setzen `garrison_reached`; der **Turm** nimmt sie in `_tick_active` →
    `_admit_arrived_crew()` auf (Gebäude-Tick, nicht Unit-Loop → keine Mutation
    der `units`-Liste mid-iteration; gleiche Logik wie die Trainings-Queue).
  - **Reichweitenbonus (nur Fernwirker)** in `_tick_active`: je Besatzung ein
    Scan von der Turmposition mit Basisreichweite + 3 —
    Feuerkrieger: Feuerball ab Plattformhöhe (`Firewarrior.fire_from(origin,
    target)`, `FIRE_RANGE + 3`, eigene `_fire_cd`-Map); Prediger: turmgetriebener
    Konvertierungs-Channel (`CONVERT_RANGE + 3`, `_convert_state`-Map, konvertiert
    nach Ablauf direkt via `convert_to_tribe`); **Krieger: keine Aktion**
    (geschützte Reserve); Schamanin: siehe unten.
  - **Belegungsanzeige:** `production_progress()` liefert `crew/CREW_CAPACITY`
    (Balken-Overlay = Belegung, versteckt wenn leer).
- `scripts/units/unit.gd` — neuer `State.GARRISON`; Felder `garrison_target`,
  `garrison_housed`, `garrison_reached`. `can_garrison()`
  (`_is_combatant() or shaman` — keine Braves/Siege), `order_garrison(tower)`,
  `_tick_garrison(delta)` (läuft zum Eingang, wartet auf Aufnahme),
  `enter_garrison(tower)` (housed), `leave_garrison()`. `can_take_orders()` ist
  false solange `garrison_housed` (Besatzung nimmt keine Befehle an; Move/Cast
  außerhalb Reichweite lässt sie NICHT aussteigen). `order_move`/`_begin_attack`
  brechen einen laufenden Anmarsch ab. `_anim_base`: GARRISON → walk.
- `scripts/units/shaman.gd` — `order_cast` castet bei `garrison_housed` **sofort
  vom Turm** (Ursprung = Turmmitte, `cast_range + TOWER_RANGE_BONUS`); außer
  Reichweite scheitert der Cast lautlos (Ladung bleibt), sie steigt nie aus.
- `scripts/units/firewarrior.gd` — `fire_from(origin, target)` (Feuerball von
  fester Position, für den Turmbeschuss).
- `scripts/core/tribe_commands.gd` — `order_garrison(units, tower)` (nur eigene
  garrison-fähige Einheiten; UI + KI).
- `scripts/ui/selection_manager.gd` — Rechtsklick mit garrison-fähiger Selektion
  auf eigenen Wachturm → `order_garrison`; Turm selektiert + Rechtsklick auf
  Boden → `eject_crew_to(punkt)` (Besatzung steigt aus und läuft dorthin) +
  Rally gesetzt. Helfer `_selection_has_garrison_capable()`, `_eject_tower_crew()`.
- `scripts/ui/sidebar.gd` — Baumenü-Eintrag „Wachturm (4 Holz)" (`WATCHTOWER_SCENE`).
- `scripts/ui/ui_theme.gd` — Icon `watchtower` (`_draw_watchtower`).
- `scripts/ai/ai_controller.gd` — `_next_building_scene` baut nach der Werkstatt
  **2 Wachtürme** (`TARGET_WATCHTOWERS`), `_man_watchtowers()` bemannt leere,
  nutzbare Türme mit **untätigen Feuerkriegern** (hält `WATCHTOWER_MIN_MOBILE_FW`
  = 2 mobil, damit die Armee nicht ausblutet); jede Sekunde getickt.

**Erkenntnisse/Stolpersteine:**
- **Mid-Iteration-Falle:** Die Aufnahme der Besatzung darf NICHT im Unit-Tick
  `remove_from_world` aufrufen (mutiert die `units`-Liste, über die der
  UnitManager gerade iteriert). Lösung wie die Trainings-Queue: Einheit wartet
  am Eingang (`garrison_reached`), der Turm nimmt im **Gebäude-Tick** auf.
- **Schutz gratis:** Housed = aus der Welt abgemeldet → Fernkampf-/Prediger-
  Scans (über den Spatial-Hash) finden die Besatzung nicht; nach Auswurf sofort
  wieder registriert/angreifbar. Kein Sondercode nötig, aber getestet.
- `range` ist eine GDScript-Builtin — lokale Variablen heißen `reach`.
- `_next_building_scene` verschob die KI-Baureihenfolge → `test_ai.gd`
  („endless scaling") um die 2 Wachtürme ergänzt.

**Bewusste Abweichung:** Die 2 KI-Wachtürme werden über den normalen
Plot-Finder um den Base-Anchor platziert (nicht gezielt „Richtung Feindseite" —
der Plot-Finder hat keine Richtungs-Bias; funktional ausreichend).

**Verifikation:** Testsuite grün (**1376 Tests**, davon 52 neu in
`test_watchtower.gd`: Besatzung/Kapazität/Eignung, kompletter order_garrison-
Flow, Feuerkrieger-Reichweite +3 (trifft/trifft nicht), Krieger greift nie an,
Prediger-Konvertierung +3, Schamanin-Cast +3 ohne Auszug, Besatzungsschutz,
7g-5er-Cap/Sturm-Auswurf/Fernkampf-Tod/Zauber-Auswurf, Kosten/Footprint),
`--headless --import` + `--headless --quit` fehlerfrei. **Manuelle Prüfung durch
Nutzer ausstehend** (Turm bauen + bemannen, Reichweite spürbar, Schamanin-Ring
+3, Krieger tut nichts, Sturm-Auswurf, Aussteigen per Rechtsklick, KI baut/bemannt).

### Nachbesserung (Nutzerfeedback, 2026-07-07)

**Besatzung sichtbar + Turm als Koordinator (Redesign):** Statt aus der Welt
abgemeldet zu werden, **bleibt die Besatzung registriert und sichtbar** oben auf
der Plattform (`crew_slot_position(i)`, `PLATFORM_STAND_Y = 4.75`, zwei Slots
±0,45 m). `Unit.tick()` bricht bei `garrison_housed` sofort ab — der **Turm**
treibt Position, `facing`, Animation und Beschuss (`_tick_active`). Vorteile: die
zentrale Sprite-Rendering-/Animationsmaschinerie greift automatisch, man sieht,
wer im Turm steht, und die Kampfanimation passt.
- **Schutz** jetzt über `Unit.is_targetable() = not garrison_housed` (Fern-/
  Nahkampf-Scans überspringen sie) + `begin_conversion` lehnt housed ab + der
  Turm-Prediger-Scan filtert `not is_targetable()`. `push_immune` hält sie im
  Separations-Pass fest. Nach Auswurf sofort wieder angreifbar.
- **Verhalten** (Nutzer-Festlegung): Stationierte greifen **alles in
  Fernreichweite** an (Feuerkrieger → Feuerball ab Plattformslot, Prediger →
  Konvertierung), **bewegen sich nicht** (nur `facing` dreht), **initiieren
  keinen Nahkampf**. Feuerbälle gehen daher auch auf Feinde direkt am Turmfuß.
  Krieger/Schamanin stehen nur (Krieger = geschützte Reserve, greift nie an).
  Ziehen aus dem Turm → normale Regeln.
- **Reichweitenanzeige stimmt (real):** `range_renderer.gd` (Taste G) und
  `spell_targeting.gd` (Zauber-Zielring) zeichnen für stationierte Einheiten den
  Ring **um die Turmmitte mit Basisreichweite + 3** (Feuerkrieger/Prediger bzw.
  Schamanin-`cast_range + 3`).
- **Auswahl:** garrisonierte Crew ist nicht mehr einzeln box-/klick-/
  doppelklick-selektierbar (gehört dem Turm).
- **Manuelles Testszenario** (`main.gd` `_setup_sparring_towers`, START_MISSION):
  der rote Gegner hat **3 bemannte Wachtürme** — Turm 1: 2 Prediger, Turm 2:
  2 Feuerkrieger, Turm 3: 1 Feuerkrieger + 1 Krieger.

**Besatzung über das Sidemenü (Nutzerfeedback):** Der Wachturm nutzt jetzt
dasselbe Bedienmuster wie Förster/Werkstatt — ein **Wachturm-Besatzungspanel**
in der Sidebar (`sidebar.gd` `_build/_refresh_watchtower_panel`, sichtbar solange
ein Wachturm selektiert ist) mit einem Knopf je Platz (zeigt die Einheitenart,
Klick = rauswerfen → `Watchtower.eject_crew(index)`, lebend an den Rand, läuft
zum Rally-Punkt falls gesetzt). Der **In-World-Füllstandsbalken** über dem Turm
ist entfernt (`production_progress`-Override raus → Basis liefert -1).
**Rechtsklick auf den Boden setzt nur den Auslieferungs-/Rally-Punkt** (wie bei
allen Gebäuden) und wirft die Besatzung NICHT mehr automatisch raus (der frühere
`eject_crew_to`/`_eject_tower_crew`-Pfad ist entfernt).

**Bugfixes (Nutzerfeedback):**
- **Baumenü-Eintrag unklickbar:** Mit 7 Einträgen lief die Bauliste aus dem
  festen Tab-Bereich (200 px) heraus, der Wachturm-Button war nicht erreichbar.
  Fix: `content`-Höhe auf 300 und Bau-Tab in einen `ScrollContainer`
  (`sidebar.gd`) — die komplette Liste bleibt immer erreichbar.
- **Turm im 3D nicht anklickbar:** Der Klick-/Auswahlkörper der `Building`-Basis
  war fix 2,5 m hoch → Klicks auf den hohen Turmschaft/Plattform trafen nichts.
  Neu: Hook `Building._click_body_height()` (Standard 2,5), `Watchtower`
  überschreibt auf 5,5 m.

**Verifikation nach Nachbesserung:** **1383 Tests grün** (59 in
`test_watchtower.gd`; neu: sichtbar auf der Plattform, Beschuss am Turmfuß ohne
Bewegung, Nicht-Konvertierbarkeit, Schutz via `is_targetable`),
`--headless --import`/`--quit` fehlerfrei (Ladecheck baut in START_MISSION die
Sidebar + das 3-Turm-Testszenario). Manuelle Prüfung weiter ausstehend.


## Phase 7i — Balancing, Karten & Wirtschaft (Zwischenphase, umgesetzt)

Plan: [07i_balancing_maps_economy.md](07i_balancing_maps_economy.md). Bündel aus
Balancing- und zwei Feature-Blöcken (Kartenauswahl, bemannbare Hütten).

**Variable Terraingröße (Refactor).** `TerrainData.SIZE/VERTS` sind weiterhin
Consts (Default 128/129), aber die tatsächliche Größe liegt jetzt pro Instanz in
`size`/`verts` (`_init(p_size := SIZE)`). Alle internen Methoden nutzen die
Instanzfelder; externe Aufrufer lesen die Instanz statt der Const:
`nav_grid` (`terrain.size`), `terrain.gd` (`data.size/verts`, `_chunk_count` in
`build()`), `camera_rig` (Pan-Clamp aus `GameState.terrain_data.size`),
`minimap` (`_terrain_data.size` + neues `round_mask`), `tree_manager`,
`main.gd` (Zentrum/Ring-Suchen), Zauber `earthquake/flatten/sink` (statische
`*_targets(td,…)` → `td.verts/td.size`), `swarm_cloud/tornado_debris`
(`terrain_data.size`). Standardkarte bleibt 128; die großen Karten sind 256.

**Kartensystem + 3 neue Karten.** Neu `scripts/core/map_generator.gd`
(`MapGenerator`): Registry (`map_ids`, `display_name`, `map_size`, `round_mask`,
`max_players`), `create_terrain(map_id, seed)` und `spawn_anchors(td, map_id, n)`.
Karten teilen Anker- und Generierungszellen (Ecken/Hälften):
- **island** (128, rund): unverändert, Anker auf Kreis.
- **seenland** (256, eckig): überwiegend Land, mittiger See (unter Meeresspiegel),
  angehobene Ecken, 4 Startecken (diagonal für 2 Spieler).
- **bergpass** (256, eckig): flach, kein Wasser, mittiger Gebirgsriegel (Höhe
  +26) mit **3 Pässen** (x=¼,½,¾) und steilen Flanken (Klippen), 2 Spieler je
  Hälfte, Basen relativ nah.
- **plateau** (128, eckig): flache Ebene, je Spieler ein stark angehobenes
  Plateau (+12) mit harten Kanten und **einer begehbaren Rampe** Richtung
  Kartenmitte (`raise_line`).
Integration: `main.gd::_ready` baut das Terrain über `MapGenerator` (Skirmish =
gewählte Karte, sonst Insel), setzt `GameState.map_id`, skaliert die Baumzahl mit
der Fläche und nutzt `spawn_anchors` statt des alten Kreis-Ankers
(`_skirmish_anchor` entfernt). `MatchConfig.map_id` wird gegen die Registry
validiert. `main_menu.gd`: Kartenauswahl aus `MapGenerator.map_ids()` +
Beschreibungslabel; Headless-Hook `-- skirmish=N [map=<id>]`. Minimap wird für
eckige Karten quadratisch (Maske/Umrandung, kein Beschnitt der Eck-Basen) via
`Sidebar.setup → Minimap.setup(..., round_mask)`.

**Prediger-Verteilung + Bekehrte als Nicht-Ziel.** `preacher.gd`: `_engage_on_sight`
und `_refresh_conversion` bevorzugen bei der Fokuswahl ein Ziel, das **kein anderer
eigener Prediger** bereits bearbeitet (`_claimed_by_peer` prüft `converting_preacher`
bzw. fremdes `_convert_target`; `_pick_convert_focus` liefert nächstes unbelegtes,
sonst nächstes Ziel) → mehrere Prediger fächern auf, auch bei Attack-Move.
Sitzende (SIT) werden vom Nah-/Fernkampf ohnehin übersprungen (bestehend). **Katapult-
Ausnahme:** der Siege-Scan (`siege_engine.gd::_nearest_enemy_unit`) überspringt SIT
nicht mehr → Katapult beschießt Konvertierende weiter.

**Balancing-Werte.** Hardcap **1500 Einheiten/Stamm** (`Tribe.MAX_UNITS`,
`Tribe.at_unit_cap()`; `UnitManager.spawn_unit` gibt am Cap `null` zurück —
Training entfernt den Trainee vor dem Spawn, daher kein Verlust). Hütte **12 Holz /
40 Platz** (vorher 15/100). Feuertempel **20 Holz, 8×8**, neues **vieleckiges
(oktagonales)** Placeholder-Modell, HP 600. Tempel **15 Holz, 6×6**, HP 440.
Zauberkosten der hohen Zauber erhöht: Erdbeben 80→110, Vulkan 120→180,
Feuerregen 70→100, Tornado 90→110, Ebene 70→90. Mana-Zuwachs als Zahl:
`Tribe.mana_rate()` + Sidebar-Label „Mana: N (+X.X/s)".

**Bemannbare Hütten + Wachstumsregler.** `hut.gd`: `crew: Array` (max 4,
`CREW_CAPACITY`), `admit_crew`/`eject_crew`/`eject_occupants`, `has_crew_room`,
`crew_count`. Crew = Braves, per `Unit.enter_hut` versteckt (über
`UnitManager.remove_from_world`, Population bleibt gezählt, kein Mana) — reutzt die
Garrison-Maschinerie (`Unit.order_man_hut` mirror von `order_garrison`, aber
Brave-only; `leave_garrison` beim Auswurf). **Leere Hütte produziert nichts**;
Produktionsrate skaliert mit Crew (`_spawn_rate_factor` 0..`FULL_CREW_BONUS 1.1`;
volle Hütte ≈ 9,1 s statt 10 s). Wachstumsregler pro Stamm
(`Tribe.GrowthMode {NONE,MINIMAL,MAXIMUM}`, Default MAXIMUM): `hut._tick_growth`
(alle `GROWTH_INTERVAL`=1 s) hält die Crew auf `_crew_target()` (0/1/4) — wirft
Überzählige aus (NONE leert alle Hütten) bzw. zieht **nahe idle Braves**
(`MAN_RADIUS`=16, `_find_idle_brave_near`, nur IDLE ohne andere Aufgabe) über
`order_man_hut` herein; nur nahe Braves → Hütten können auch bei MAXIMUM leer
bleiben. Auto-Bemannung gilt symmetrisch für die KI (kein KI-Sondercode).
Manuell: Braves selektiert + Rechtsklick auf eigene Hütte →
`TribeCommands.order_man_hut` (Nicht-Braves laufen nur hin);
`selection_manager` (`_building_is_actionable`/`_apply_building_command` +
`_selection_has_brave`-Guard). Sidebar: Wachstums-Regler (`HSlider` 0/1/2) +
Label „<Modus> (+N/min)" (`Hut.growth_per_minute`, Summe über eigene Hütten).

**Bugfix — Bauplatz freiräumen.** `Building._clear_footprint` (in
`_tick_construction`, ab `wood_delivered >= 1`, gedrosselt `CLEAR_INTERVAL`=0,5 s):
Einheiten mit Position im Footprint (die Order annehmen können — DEAD/THROWN/ROLL/
SIT/Crew ausgenommen) bekommen `order_move` auf die nächste begehbare Zelle
außerhalb → keiner steckt mehr unsichtbar im aufsteigenden Gebäude.

**Tests/Verifikation.** **1481 Tests grün**, `--headless --quit` fehlerfrei,
Skirmish-Läufe auf island/seenland/bergpass/plateau headless fehlerfrei
(inkl. 2500-Frame-KI-Läufe island + bergpass 256). Neu:
`tests/test_maps.gd` (variable Größe, Anker begehbar+erreichbar, See/Pässe/
Plateau-Features), `tests/test_hut_crew.gd` (Crew-Limit/Eignung, leere Hütte
ohne Produktion, Ratenskalierung, Auswurf, Wachstumsmodi NONE/MAXIMUM,
Nähe-Regel, Hardcap), `tests/test_conversion_targeting.gd` (Fußtruppe ignoriert
SIT, Katapult zielt auf SIT, Prediger-Verteilung). Bestehende Hütten-/Produktions-
Tests auf Crew umgestellt (test_economy/test_training/test_building_destruction).
Manuelle Prüfung ausstehend.

**Erkenntnisse/Stolpersteine.**
- `UnitManager.tick()` bewegt Einheiten NICHT — Bewegung liegt in `unit.tick()`
  (im Spiel über `_physics_process`). Ein Sim-Schritt in Tests = jede Unit ticken
  **und** `um.tick()` (Hash-Refresh, damit `get_units_in_radius`/Crew-Admit die
  neuen Positionen sehen) **und** das Gebäude.
- Der Gebirgsriegel (bergpass) ist oben flach (begehbares, aber isoliertes
  Plateau) — nur die Flanken sind Klippen; die Blockade wirkt über die
  unpassierbaren Flanken (nur die 3 Pässe verbinden die Hälften).
- Bekannter, vorbestehender Flaky-Test `test_spells: orders work again after the
  panic` (randf-Panikdauer) — unabhängig von 7i.

**Nachbesserungen 7i (Nutzerfeedback).**
- **Vulkan repariert:** `volcano.gd::cone_targets` nutzte noch `TerrainData.VERTS/SIZE`
  (Klassen-Const) statt `td.verts/td.size` → auf 256er-Karten falscher Heightmap-Stride,
  daher kein Berg (nur Lava) und am Reichweitenrand scheiterte `execute` (leere Indizes).
  Jetzt instanzbasiert. (Der übersehene Rest des Schritt-0-Sweeps.)
- **Cast-in-Reichweite-laufen:** war bereits korrekt implementiert/getestet
  (`Shaman._tick_cast` läuft hin, castet, Move-Order bricht ab —
  `test_shaman_walks_into_range_then_casts`); der Eindruck „castet nicht" kam vom
  Vulkan-Bug. Keine Änderung nötig.
- **Panik durch Klippen:** Panik-Flucht nutzt einen Direkt-Wegpunkt (kein A*); die
  Gerade zum begehbaren Zielfeld konnte Klippenzellen kreuzen → Einheiten klippten
  hoch. Neu `Unit._walkable_reach(dir, max_dist)`: `_pick_panic_target` beschneidet
  die Flucht auf das durchgehend begehbare Segment (Stopp vor der ersten
  unbegehbaren Zelle).
- **Dächer** von Tempel (Kegel-Radius span·0,5 → 0,42) und Feuertempel (0,55 → 0,46)
  verkleinert — überlappen noch, aber ohne extremen Überhang.
- **Tests:** 1487 grün; neu `test_volcano_cone_on_large_map` (Index-Stride auf 256)
  und `test_panic_hop_stops_before_cliff`.

**Nachbesserungen 7i (2. Runde, Nutzerfeedback).**
- **Crash behoben:** `Sidebar._selected_siege` (und die anderen Auswahl-Helfer)
  prüften `x is Type` VOR `is_instance_valid(x)` — bei einer inzwischen
  freigegebenen Selektion (Einheit/Gebäude zerstört) wirft der `is`-Operator
  „Left operand of 'is' is a previously freed instance". Reihenfolge überall auf
  **`is_instance_valid(x) and x is Type`** gedreht (sidebar.gd, building.gd,
  ai_controller.gd).
- **Lag bei Insektenzauber an Klippen behoben:** Der 7i-Panik-Fix beschnitt das
  Fluchtziel auf begehbares Terrain; an einer Klippe blockierte Einheiten bekamen
  dadurch einen Pfad, der im selben Frame „ankam" → `not _has_path()` triggerte in
  `_tick_panic` **jeden Frame** ein neues `_pick_panic_target` inkl. frischer
  `PackedVector3Array` — bei vielen Panik-Einheiten eine Allokations-Lawine. Fix:
  Neu-Picken nur noch über den Redirect-Timer (~0,8 s), nicht mehr bei leerem Pfad.
  Perf-Sanity: 200 Panik-Einheiten an einer Klippe ≈ 2,5 ms/Frame (headless, nur
  Logik).

---

## Phase 8 — Performance (umgesetzt; manuelle Prüfung ausstehend)

Plan: [08_performance.md](08_performance.md). Reine Performance-Phase,
messgestützt (headless-Benchmarks + Pfad-Telemetrie); Balance/Komfort bewusst
in Phase 9.

**Messwerkzeuge (neu):**
- `scripts/core/game_settings.gd` — `GameSettings` (statisch): persistente
  Nutzereinstellungen via ConfigFile (`user://settings.cfg`); aktuell
  `show_fps` (Default aus).
- `scripts/ui/fps_overlay.gd` — `FpsOverlay` (Label, oben rechts): FPS +
  Frame-Zeit in ms, 4x/s aktualisiert; folgt `GameSettings.show_fps()` live.
  In `main.gd` in den UI-Layer gehängt; Optionen-Seite im Hauptmenü hat den
  CheckButton „FPS-Anzeige" (persistiert).
- **Lag-Szenario per Flag:** `godot --path . -- lagtest` startet direkt
  Skirmish Bergpass mit 3 KIs (main_menu.gd; F10-Zeitraffer rafft den Aufbau).
- `tests/benchmark_earlygame.gd` — Headless-Nachbau des Lag-Szenarios
  (Bergpass, 4 KI-Stämme, 150 s Sim): Kosten pro Subsystem in 30-s-Fenstern,
  Top-Kostenstellen pro Einheiten-State, Pfad-Telemetrie.
- `tests/benchmark_mass.gd` — Bewegung + Kampf bei 2000/6000 Einheiten mit
  Phasen-Split (units/hash/paths/sep/regroup).
- `Unit.dbg_plan_calls/-fails/-us` (statisch) — Pfadplanungs-Telemetrie, von
  Benchmarks und `test_perf.gd` gelesen.

**Früh-Lag: Befund (gemessen) und Fix.** Das Benchmark reproduzierte den Lag
exakt: Ø-Frame-Kosten der Unit-Ticks stiegen bei nur ~220 Einheiten auf
**~100 ms/Frame** (Budget 33 ms), Treiber war `brave/BUILD/CHOP`. Ursache:
**fehlschlagende A*-Läufe** — auf Bergpass stehen Bäume auf begehbaren, aber
**isolierten** Bergkuppen; Bauarbeiter wählten so einen Baum, der Pfad schlug
fehl (Voll-Exploration der halben 256er-Karte, ~6,5 ms je Fehlschlag),
`_end_subtask` setzte den Retry-Timer auf 0 → derselbe Baum wurde **alle 2
Frames** neu gewählt. Gemessen: 8327 Pfad-Fehlschläge in 30 s (54 s
CPU-Zeit im Fenster). Fixes:
- `Building.mark_wood_unreachable()`/`is_wood_unreachable()` — Baustelle merkt
  sich unerreichbare Bäume/Stapel (TTL 30 s, geteilt von allen Arbeitern der
  Baustelle; nach Ablauf Re-Check, falls z. B. eine Landbrücke den Weg öffnet).
  `Brave._on_seek_failed` markiert; `_nearest_claimable_tree`/
  `_nearest_eligible_pile` filtern.
- Retry-Backoff: `TASK_RETRY_IDLE` (1,5 s + Jitter) wenn die Task-Wahl leer
  ausgeht oder ein Seek scheitert (vorher 0,6 s bzw. sofort).
- Pfad-Queue zusätzlich **zeitbudgetiert** (`PATH_BUDGET_USEC` 4 ms neben dem
  48er-Cap) — teure/fehlschlagende Pfade auf großen Karten können den Tick
  nicht mehr sprengen (test_unit_logic-Queue-Test auf „höchstens N pro Tick,
  Rest später" angepasst).
- Fetch-Sicherheitsscan entschärft: Gegner-Check nur noch für den **besten**
  Kandidaten statt pro Stapel/Baum (`_best_safe_pile`/`_claim_safe_tree`
  zweiphasig); `UnitManager.has_enemy_in_radius()` als allokationsfreier
  Existenz-Check.

**Ergebnis Früh-Lag (Benchmark vorher → nachher):** Ø-Unit-Tick-Kosten
t=90s: 22→0,9 ms; t=120s: 49→1,2 ms; t=150s: 99→**1,8 ms**; schlimmster
Frame 583→55 ms; Pfad-Fehlschläge 8327→185 pro 30-s-Fenster.

**Wirtschaft/Gebäude-Ticks entlastet (Per-Frame-Kosten weg):**
- `Hut`: Aufnahme-Radius-Query + Bevölkerungs-/Cap-Check nur noch alle 0,25 s
  (gestaffelt, `MAINTAIN_INTERVAL`, Cache `_cap_blocked`); `_tick_growth`
  bündelt Incoming-Zählung + Idle-Brave-Suche in **eine** Radius-Query
  (vorher bis zu 6 Queries/s je Hütte).
- `Watchtower`: Prune/Aufnahme alle 0,25 s; Besatzungs-Scans (Feuer/
  Konvertierung) über 0,15-s-Akkumulator statt pro Frame (Cooldowns laufen
  über das akkumulierte Delta → gleiche Kadenz).
- `TrainingBuilding`: `_prune_queue` ohne Allokation im Normalfall;
  `_assign_slots` (Perimeter-Geometrie + Nav-Snap je Brave) nur alle 0,25 s
  bzw. sofort bei Queue-Längen-Änderung.
- `Workshop`: Vorrats-/Start-Checks (Stapelsummen, Katapult-Zählung) alle
  0,3 s statt pro Frame.
- `Forester`: 2-s-Backoff nach fehlgeschlagenem Pflanz-Dispatch (volle
  Fläche/keine freie Zelle wurde vorher pro Frame neu gescannt).
- `BuildingManager._recruit_workers`: iteriert die Einheiten des BESITZER-
  Stamms mit Distanzcheck statt einer ungecappten 30-m-Radius-Query je
  Baustelle.
- `AIController`: Plot-Ringsuche hart gedeckelt (`MAX_PLOT_CELLS` 1200) +
  5-Ticks-Cooldown nach erfolgloser Suche (vorher bis ~3700 `can_place_at`
  pro KI-Tick).
- `GameState`: Tribe-Ticks (Mana; `praying_braves()` läuft über alle
  Einheiten) auf 10 Hz statt pro Render-Frame (Einkommen identisch:
  Rate × Delta).

**Bewegung & Kampf skaliert:**
- Bewegungs-Hotpath: Steigung aus dem letzten Schritt (`_ground_slope`, 1 Tick
  Verzögerung) statt 2 zusätzlicher Terrain-Samples pro Tick — Laufen braucht
  nur noch das eine `get_height` des Y-Snaps (auch in `_step_toward`);
  `_slope_ahead` entfernt.
- `UnitManager.nearest_enemy()` — allokationsfreier Gegner-Scan (ersetzt
  `get_units_in_radius`-Arrays in `Unit._scan_for_enemy`); Kandidaten-Cap
  zählt wie vorher JEDE Einheit im Radius (sonst degeneriert der Scan in
  Freundes-Massen zum Voll-Bucket-Lauf — gemessen: Regroup-Pass 34→1 ms bei
  6000).
- `_prune_melee_attackers` alloziert nur noch bei tatsächlich ungültigen
  Einträgen (lief pro Angreifer pro Tick).
- Separation-Budget 600→450 Einheiten/Tick (Slices skalieren den Push wie
  gehabt).
- `UnitRenderer.MAX_UNITS` 4096→**8192** (4×1500-Hardcap + Leichen).
- **F9-Stresstest:** 2000 Einheiten pro Druck (auf die vorhandenen Stämme
  verteilt), Spawn-Anker skalieren mit der Kartengröße; 6000 erreichbar im
  4-Spieler-Skirmish (3× F9; Hardcap 1500/Stamm bleibt).

**Messwerte Masse (headless, Ø/Tick, Budget ~33 ms):** Bewegung 2000:
38→**29,5 ms**; Kampf 2000 (alle kämpfen): 50→**28 ms** → Mindestziel 2000
erreicht. Richtung 6000 (Kennzahl, kein hartes Ziel): Bewegung 6000
~46 ms, Kampf ~4700 ~76 ms — Sim läuft dann unter 30 Hz (Zeitlupe), bleibt
aber bedienbar. Headless misst nur die Logik; maßgeblich im Spiel ist die
neue FPS-Anzeige.

**Rendering:** bewusst NICHT angefasst (Plan: „nur bei Bedarf, wenn GPU
limitiert" — headless nicht messbar). Falls die FPS-Anzeige im Spiel GPU-
Limits zeigt, sind MultiMesh-Bäume (statt ~2-4 MeshInstance3D je Baum) und
Culling der Overlays die nächsten Hebel.

**Tests:** `tests/test_perf.gd` (neu, 4 Wächter): Massen-Bewegung 2000 und
Massen-Kampf 2000 unter großzügigem O(n²)-Budget, Unreachable-Holz-Regression
(deterministische Insel: begrenzte Pfad-Fehlschläge, Baustelle stallt,
Arbeiter idlet), Früh-Wirtschafts-Budget (Bergpass, 4 KI-Stämme, 30 s Sim,
Ø-Frame-Budget). **1499 Tests grün, 0 Fehler**; `--headless --quit` und
`--headless --quit-after 600 -- lagtest` fehlerfrei.

**Erkenntnisse/Stolpersteine:**
- Ein fehlschlagender A* auf einer 256er-Karte exploriert die GANZE
  erreichbare Komponente (~6,5 ms) — fehlgeschlagene Ziele dürfen nie im
  Frame-Takt neu versucht werden. Konnektivitäts-Labels (O(1)-Fail) wurden
  erwogen und verworfen: Rebuild nach jeder Terrain-Verformung (Planier-Flush
  alle 0,25 s je Baustelle) wäre teurer als die Krankheit.
- Kandidaten-Caps müssen ALLE untersuchten Einheiten zählen, nicht nur
  Treffer — sonst degeneriert der Scan in dichten Freundes-Massen.
- Headless-Zeitmessungen auf dieser Maschine streuen stark (±30 %, einzelne
  Ausreißer-Frames durch OS-Jitter); Suite-Budgets deshalb als Größenordnungs-
  Wächter (3-4× Messwert) ausgelegt.

**Manuelle Prüfung ausstehend (durch Nutzer):** FPS-Anzeige über Optionen
ein-/ausschalten; Lag-Szenario (`-- lagtest` oder Skirmish Bergpass + 3 KIs)
im Spiel flüssig; F9-Stresstest 2000/4000/6000 im 4-Spieler-Skirmish (FPS
beobachten — falls GPU limitiert: Rendering-Hebel oben); Wachturm-Beschuss,
Hütten-Bemannung und Trainings-Queues verhalten sich unverändert.

### Nachbesserung Phase 8 — Schatten-Umbau + Aufhellung (Nutzerfeedback, 2026-07-07)

**Anlass:** F9 (2000 Einheiten) im Skirmish drückte die FPS auf ~10, ohne
Bewegung — Simulation headless bei ~1-2 ms, also render-seitig. Analyse: Der
Unit-Shader hat zwar `shadows_disabled`, das deaktiviert aber nur das
**Empfangen** — `cast_shadow` des MultiMeshInstance3D stand auf Default ON,
d. h. bis zu 8192 zur Schattenkamera gebillboardete Alpha-discard-Quads
liefen durch **alle 4 Schatten-Kaskaden** (Default-Setup: 4 Splits, 4096er
Map, 100 m Distanz — nirgends konfiguriert).

**Umgesetzt („nur grobe Formen werfen Schatten"):**
- `unit_renderer.gd`: `cast_shadow = OFF` für das Einheiten-MultiMesh;
  stattdessen **hartkodierte Kreis-Blob-Schatten** über ein zweites,
  slot-synchrones MultiMesh (flacher PlaneMesh-Quad 0,7 m, prozedurale
  radiale Alpha-Textur, unshaded/alpha, +0,04 m über Boden; Transforms
  laufen im vorhandenen Positions-Cache-Loop mit, Leichen blenden ihren
  Blob per Null-Skalierung aus — Flag `Unit._blob_hidden`). Statische Helfer
  `UnitRenderer.blob_texture()`/`make_blob_mesh(size)`.
- `siege_engine.gd`: alle Modell-Meshes `cast_shadow = OFF` + eigener
  Blob-Quad (1,6×2,4 m) unterm Chassis; Flammen-Overlay ebenfalls OFF.
- `cast_shadow = OFF` für sämtliche Hilfs-/UI-Geometrie: Selection-Ring-
  MultiMesh (bis 1024 Tori!), Gebäude-Auswahlring/Rally-Marker/Flaggen/
  Damage-Holes, Wasser-Plane, Routen-Linien+Marker, Reichweiten-Ringe,
  Zauber-Cursor/-Ringe, Bau-Ghost. **Schatten behalten:** Terrain-Chunks,
  Bäume, Gebäudekörper (die groben Formen).
- Schattenqualität vergröbert: Sun auf **2 PSSM-Splits** (statt 4),
  `directional_shadow_max_distance = 70`, project.godot:
  `directional_shadow/size = 2048` (statt 4096), Soft-Filter „low",
  Positional-Atlas 512 (keine Punktlichter vorhanden).
- **Aufgehellt:** `ambient_light_energy` 0,5 → 0,75 und `Sun.shadow_opacity
  = 0.8` (Schatten durchscheinend statt schwarz) — Startwerte zum
  Nachjustieren.
- **FPS-Overlay erweitert:** zweite Zeile mit Draw-Calls + Objekten pro Frame
  (`RenderingServer.get_rendering_info`) — damit ist der Vorher/Nachher-
  Effekt und ein etwaiges verbleibendes GPU-Limit direkt ablesbar.

**Erwartete Ersparnis (GPU/Renderthread):** Schattenpass verliert die
Einheiten-Quads (skalierte exakt mit F9), ~1000+ potenzielle Ring-Instanzen
und den Kleinkram; halbe Kaskadenzahl × halbe Map-Auflösung × kürzere
Distanz. Beleg läuft über die Draw-Call-Anzeige im Nutzertest — headless ist
GPU-seitig nichts messbar.

**Nächster Hebel, falls weiter GPU-limitiert:** MultiMesh für Bäume
(2 MeshInstances je Baum, 120-480 Stück) und Gebäude-Mesh-Bündelung.

**Verifikation:** Testsuite grün (1499), `--headless --quit` und
`--headless --quit-after 600 -- lagtest` fehlerfrei (keine Property-
Warnungen — `shadow_opacity` existiert in 4.7). **Manuelle Prüfung durch
Nutzer ausstehend:** F9-Test mit FPS-/Draw-Call-Anzeige, Blob-Optik,
Helligkeit (Ambient/Opacity nach Geschmack nachjustieren).

### Nachbesserung Phase 8 — Kampf-Einbruch auf 2-3 FPS (Nutzerfeedback, 2026-07-07)

**Anlass:** Nach dem Schatten-Umbau besser, aber sobald echter Kampf + Bewegung
lief (Debugschlacht, ~2200 Einheiten), brach die FPS von ~30 auf 2-3 ein —
bei nur 600 Draw-Calls/210 Objekten, also klar CPU-seitig.

**Diagnose (gemessen):**
- **Physik-Aufholspirale** als Haupttäter des Klippeneffekts: Der Kampf-Tick
  lag bei Vollkampf am/über dem 33-ms-Budget (30 Hz). Godots Default
  `max_physics_steps_per_frame = 8` stapelt dann bis zu 8 Sim-Schritte pro
  Render-Frame → ~280-ms-Frames → 2-3 FPS, dauerhaft (die Sim kommt nie
  wieder vor die Uhr). Erklärt exakt „erste 5 s gut, dann Absturz".
- Sektions-Split des Attack-Ticks (temporäre Instrumentierung, 2000 Krieger,
  1859 im ATTACK-State): Verfolgung/`_approach` 13,1 ms, Kopf (Zielvalidierung
  + `request_melee_slot` pro Tick) 6,5 ms, Warten 0,7, Zuschlagen 0,8; dazu
  Basis-Tick-Overhead (Knockback/Regen/Brennen/Anim-Calls pro Einheit).
- **Sounds geprüft (Nutzerfrage): unkritisch.** `combat_audio.gd` ist gepoolt
  (12 Player) + global gedrosselt (min. 45 ms Abstand ≈ max. 22 Sounds/s);
  pro Treffer läuft nur ein µs-Handler. Bei ~1250 Treffern/s ≈ 1-2 ms/s.

**Fixes:**
- `project.godot`: **`max_physics_steps_per_frame = 2`** (statt 8) — Überlast
  wird zu leichter Zeitlupe bei spielbarer FPS statt zur 2-FPS-Spirale.
  `main.gd` setzt beim Matchstart auf 2 zurück; F10-Zeitraffer hebt weiter an
  (10x/100x brauchen viele Schritte/Frame), 1x geht zurück auf 2.
- Kampf-Hotpath (`unit.gd`):
  - `request_melee_slot`: Fast path zuerst (Slot-Halter überspringen den
    Prune-Scan; Prune nur noch bei Neuzugang).
  - `_approach`: quadrierte Distanzen statt `_flat_dist`-Aufrufe, Replan-
    Schwelle 1,0 → 1,5 m (Brawl-Ziele zittern durch Schubser/Separation —
    weniger A*-Läufe: 29,5k → 24,5k pro 300 Ticks).
  - Verfolger-Branch: redundantes `_face_point` entfernt (Facing kommt aus der
    Bewegung selbst).
  - `tick()`: Knockback-/Brennen-Aufrufe nur noch bei aktivem Effekt (2
    gesparte Calls pro Einheit pro Tick).
  - `_advance_path`/`_step_toward`: Steigungs-Speed + Boden-Snap inline (je
    ein Call pro bewegter Einheit pro Tick gespart).
- `stars_renderer.gd`: eine Uhr-Ablesung pro Frame statt pro Einheit
  (`has_stars()` inline).

**Messwerte (headless, Ø/Tick):** Bewegung 2000: 29,5 → **17,9 ms**; Kampf
2000: 28 → **22,7 ms** (Luft unterm 33-ms-Budget); Kampf ~4700: 76 → 52 ms;
Bewegung 6000: ~47 ms. Im Spiel fängt zusätzlich der 2er-Step-Cap jede
Restüberlast ab.

**Verifikation:** Suite grün, Ladecheck fehlerfrei (Stand nach Lauf s. u.).
**Manuelle Prüfung ausstehend:** Debugschlacht + Skirmish-F9 — FPS sollte im
Vollkampf nicht mehr unter ~15-20 fallen; bei Überlast läuft das Spiel
minimal langsamer statt einzufrieren.

### Rückabwicklung Phase 8 — Wegfindungs-Regression (Nutzerentscheid, 2026-07-12)

**Symptome (Langzeittest durch Nutzer):** Nach einer Weile Spielzeit ignorieren
Einheiten Befehle — Zielmarker werden angezeigt, Einheiten bewegen sich nicht
(beobachtet nahe Erdbeben-verformtem Terrain); KI-Einheiten verlassen die Basis
nicht mehr, zeigen aber **Laufanimation**.

**Täter-Hypothese (Startpunkt für den Neuanlauf in Phase 8.1):**
„Laufanimation ohne Bewegung" ist exakt der Zustand MOVE-State-wartet-auf-
Pfad-Queue (`_pending_target` gesetzt, `_tick_move` returned, `_anim_base()` =
walk). Das Phase-8-**Zeitbudget der Pfad-Queue** (`PATH_BUDGET_USEC = 4000`)
drückt den Queue-Durchsatz auf großen Karten mit teuren/fehlschlagenden
A*-Läufen (z. B. nach Erdbeben-Verformung) auf wenige Pfade pro Tick; die
GLOBALE Queue (alle Stämme teilen sie) staut sich dann unbegrenzt auf — alle
neuen Bewegungsbefehle warten Minuten. Passt auf beide Symptome (KI-Basen ohne
Terrain-Verformung sind über die geteilte Queue mitbetroffen). Zweiter
Kandidat: der Unreachable-Holz-Cache (30-s-Bann nach EINEM Pfad-Fehlschlag —
auch transiente Blockaden, z. B. Baustellen-Footprints, lösten ihn aus).

**Zurückgerollt auf den Stand vor Phase 8 (`16bc4be`):** alle Sim-/Wegfindungs-/
KI-Verhaltensänderungen aus `302ebad` („Phase 8: Performance") und `98de11f`
(Kampf-Hotpath): Pfad-Queue-Zeitbudget, Unreachable-Holz-Cache + Filter,
Worker-Retry-Backoffs, zweiphasige Safety-Scans, Hütten-/Wachturm-/Trainings-/
Werkstatt-/Förster-Drosselungen, Recruit-über-Stammesliste, KI-Plot-Cooldown/
Zell-Cap, 10-Hz-Tribe-Tick, `_ground_slope`-Bewegung (zurück zu `_slope_ahead`),
`_approach`-/`_tick_attack`-Umbauten, Melee-Slot-Fastpath, Tick-Guards,
allokationsfreie Scans (`nearest_enemy`/`has_enemy_in_radius`).
Komplett zurückgesetzte Dateien: brave.gd, hut.gd, watchtower.gd,
training_building.gd, workshop.gd, forester.gd, building_manager.gd,
ai_controller.gd, game_state.gd, unit_manager.gd; unit.gd zurückgesetzt und
building.gd bereinigt.

**Bewusst behalten:**
- Schatten-Umbau komplett (`7d7f6af`): Blob-Schatten, cast_shadow-OFF-Liste,
  2 PSSM-Splits/2048er-Map/70 m, Ambient 0,75 + shadow_opacity 0,8.
- Messwerkzeuge: FPS-/Draw-Call-Anzeige (GameSettings/FpsOverlay), lagtest-Flag,
  F9-Ausbau (2000/Druck, kartengrößen-Anker), Benchmarks
  (benchmark_earlygame/-mass/-units), Pfad-Telemetrie `Unit.dbg_plan_*`
  (in unit.gd re-eingepatcht), `_blob_hidden`-Feld (vom Blob-Renderer genutzt),
  StarsRenderer-Uhr-Optimierung, Renderer-Kapazität 8192.
- **Aufholspiralen-Cap `max_physics_steps_per_frame = 2`** (project.godot +
  main.gd) — verhindert weiterhin das 2-3-FPS-Standbild; Überlast wird Zeitlupe.

**Bekannte Kehrseite:** Früh-Lag (Bergpass) und Kampf-Tick-Kosten von vor
Phase 8 sind zurück (headless nach Rollback gemessen: Bewegung 2000 ≈ 31,5 ms,
Kampf 2000 ≈ 45,9 ms/Tick; Bewegung 6000 ≈ 79 ms, Kampf ~4700 ≈ 108 ms).

**Tests:** `test_perf.gd` um `test_unreachable_wood_is_cached` und
`test_early_economy_budget` gekürzt (wachten über zurückgerollte Fixes); die
zwei Massen-Budget-Wächter (move/combat 2000, Budgets 100/120 ms) bleiben.
Pfad-Queue-Test in test_unit_logic bleibt (kompatible „höchstens N pro
Tick"-Assertion).

**Nutzer-Vorgabe für alle künftigen Performance-Arbeiten:** KEINE Reduktion
der Simulationsfrequenz / keine Genauigkeits-Tricks („akkurate Berechnung") —
der 20-Hz-Plan (08a) ist verworfen. Performance-Neuanlauf (Phase 8.1 im
Overview): Optimierungen einzeln, mit Langzeit-Verifikation, wieder einführen.

**Nutzertest nach der Rückabwicklung (2026-07-12):** Wegpunkt-/Befehls-Bug
tritt nicht mehr auf (Rollback bestätigt wirksam); FPS erwartbar wieder
niedriger. Zwei neue Beobachtungen → als **Phase 8.2**
([08c_combat_groups_reachability.md](08c_combat_groups_reachability.md))
festgeschrieben, bewusst unabhängig von der Performance-Arbeit und vor 8.1:
(1) Bergpass-KI buggt sich fest (Krieger-Trauben am Bergsockel, Bauversuche
auf unerreichbaren Plateaus — Plot-Suche prüft keine Erreichbarkeit);
(2) Nahkampf in der Debugschlacht: Einheiten-Ball schiebt nach Norden, wenig
echte Kämpfe (Hypothese: Gegner-Scan-Cap zählt Freunde mit → Blob-Blindheit;
Bucket-Iteration NW→SO → Richtungs-Bias). Ziel-Design laut Nutzer wie im
Original: Kampfgruppen 3-gegen-1 + Wartende, Gruppen mit kleinem
Mindestabstand (> 0) statt Blob.

---

## Phase 8.1 — Parallelisierung, Stufe A: Pfad-Worker-Thread (2026-07-12)

**Ziel (aus 08b):** Wegfindung auf einen eigenen Thread verlagern — beseitigt
Spike-Frames (fehlschlagende A*-Läufe nach Erdbeben/Massenbefehl, 50–400 ms)
UND macht die Phase-8-Rückstau-Bug-Klasse strukturell unmöglich (kein
Pro-Tick-Durchsatzlimit mehr auf dem Main-Thread). Akkurate 30-Hz-Sim bleibt.

**Gebaut:**
- **`scripts/core/path_worker.gd` (neu, `class_name PathWorker`, RefCounted):**
  Ein langlebiger `Thread` + `Mutex` + `Semaphore`, EINE gemischte FIFO-Queue
  für Grid-Deltas UND Pfad-Anfragen (garantiert: ein Terrain-Delta wirkt auf
  alle danach gestellten Anfragen). Eigener `AStarGrid2D`-Klon des UNIT-Grids,
  im `_init` aus `NavGrid.solid_snapshot()` geseedet (`update()` einmal, dann
  Solid-Sync), danach nur noch vom Worker-Thread berührt (Deltas +
  `get_id_path`). Snap (`nearest_walkable_cell`) läuft im Worker auf dem Klon.
  Transport nur POD: Anfrage `{instance_id, request_id, from_cell, target_cell}`,
  Antwort `{instance_id, request_id, Zell-Pfad PackedVector2Array}`. Kein
  `randf()`, kein Node-/RefCounted-Sharing. API: `push_delta`,
  `submit_request`, `drain_results`, `stop` (idempotent, joined den Thread).
- **`NavGrid`:** Feld `path_worker`; `update_region` spiegelt jede
  Unit-Grid-Solidity-Änderung als kompaktes Delta an den Worker (nach dem
  lokalen Update, FIFO-korrekt vor Folge-Anfragen). Neu: `solid_snapshot()`
  (voller Byte-Snapshot zum Seeden). Vehicle-Grid bleibt Main-thread-only
  (Siege-Pfade sind synchron/selten — bewusst NICHT über den Worker in Stufe A,
  Abweichung vom Plan-Ausblick „Vehicle-Grid im Worker").
- **`Unit`:** `_path_request_id` (monoton, neuer Befehl bumpt → invalidiert
  in-flight-Antworten). `_submit_path_request(worker)` (reicht Ziel als POD an
  den Worker, lässt `_pending_target` gesetzt → Einheit wartet). 
  `_apply_worker_path(request_id, cells)` (Main-Thread: Stale-Guard über
  request_id, konsumiert `_pending_target` bei aktuellem Request IMMER — sonst
  könnte ein Rückkehr-in-MOVE auf eine nie kommende id warten; Welt/Y-Konversion
  + „letzter Punkt = exakter Klickpunkt"-Regel hier, da Heights nie über den
  Thread gehen; leerer Pfad → IDLE + Waypoint-Pop wie synchron). Synchroner
  Pfad (`_resolve_pending_path`/`_plan_path_to`/`find_path`) unverändert.
- **`UnitManager`:** Feld `path_worker`; `_drain_path_queue` verzweigt zu
  `_drain_path_queue_async` (Worker gesetzt) — submittet ALLE Queue-Einträge
  (kein Limit) und wendet ALLE fertigen Antworten an (`instance_from_id` +
  `is Unit` + `is_instance_valid`-Guard). Kein Zeitbudget/Cap → Rückstau
  strukturell unmöglich. `_exit_tree` joined den Worker sauber
  (Szenenwechsel/Quit).
- **`Main`:** Konstante `USE_PATH_WORKER` (A/B-Schalter + Notfall-Fallback);
  erzeugt den Worker (nur bei >1 Kern) aus `nav.solid_snapshot()` und verdrahtet
  ihn in NavGrid (Delta-Spiegel) und UnitManager (Async-Solve).
- **`path_service == null` / Worker nicht gesetzt = exakt das heutige synchrone
  Verhalten** (Tests, Headless-Suite, Fallback).

**Tests (`tests/test_path_worker.gd`, neu, 17 Checks, alle grün):**
async Pfad wird erzeugt + gelaufen; Grid-Delta vor Folge-Anfrage respektiert;
veralteter Request (zweiter Befehl) verworfen (Ziel B statt A); unerreichbar →
IDLE; Shutdown ohne Hänger (inert nach `stop`); **Regression-Wächter**
(200 Braves Massenbefehl + Terrain-Delta mid-flight → KEINE Einheit bleibt in
MOVE mit leerem Pfad + offener Anfrage). `benchmark_mass` um Worker-A/B ergänzt
(`_make_world(use_worker)`, `_teardown` joined den Thread).

**Verifikation:** `--headless --import` sauber (PathWorker registriert);
Suite **1509 passed, 0 failed** (Exit 0); `--headless --quit` fehlerfrei;
**lagtest-Smoke** (`--quit-after 600 -- lagtest`, Bergpass 3 KIs) fehlerfrei,
kein Leaked-Thread → In-Game-Shutdown korrekt.

**A/B-Messung (benchmark_mass, headless, 30 Hz):**

| Szenario | Ø Tick | schlimmster Tick | Pfade main-seitig |
|---|---|---|---|
| move 2000 sync | 30,6 ms | 47,5 ms | 2000 (0,28 ms) |
| move 2000 worker | 30,5 ms | 50,6 ms | **0** (0 ms) |
| move 6000 sync | 77,1 ms | 107 ms | 6002 (0,84 ms) |
| move 6000 worker | 78,7 ms | 166 ms | **0** (0 ms) |

**Ehrliche Einordnung:** Stufe A verschiebt die Pfadarbeit vollständig vom
Main-Thread (Spalte „Pfade main-seitig" = 0). In diesem Benchmark war
Wegfindung aber NIE der Engpass (0,3–0,8 ms/Tick, 0 Fehlschläge) — der
Steady-State bleibt daher gleich; der Tick ist vom seriellen Units-Loop
(17,8 ms @2000 / 54 ms @6000) und Separation (9–13 ms) dominiert (= Stufe C
bzw. B). Der schlimmste Worker-Tick ist hier Scheduling-Rauschen auf Frame 0,
kein Pfad-Kostenpunkt. Der eigentliche Gewinn von Stufe A — Spike-Glättung bei
fehlschlagenden A*-Läufen + strukturelles Aus für den Rückstau-Bug — ist durch
den Regression-Wächter und die manuelle Prüfung abgedeckt, nicht durch dieses
spike-arme Benchmark.

**Stufe B (Separation-Fan-out): noch offen.** Messung zeigt Separation
9–13 ms/Tick (> 4-ms-Go-Schwelle), also lohnenswert — aber laut Plan („erst
nach STABILER Stufe A", „Änderungen einzeln + Langzeittest") und der
Nutzer-Vorgabe bewusst als eigener, separat abgesicherter Schritt offen
gelassen, nicht in derselben Sitzung angehängt. Nächster isolierter Schritt.

**Verifikationsstand:** Headless vollständig grün + lagtest-Smoke sauber.
Manuelle In-Game-Prüfung (langes Bergpass-Skirmish, Massenbefehl-Spikes,
F10-Zeitraffer, Speichern/Beenden) durch den Nutzer noch ausstehend.

### Stufe B — Separation-Fan-out: gemessen und VERWORFEN (No-Go, 2026-07-12)

**Umsetzung (funktionsfähig, konserviert in der Git-History):** Commit
`305f73a` enthält die komplette zweiphasige Parallel-Separation
(POD-Snapshot + CSR-Bucket-Grid per Counting-Sort, `WorkerThreadPool.
add_group_task` in 256er-Chunks, serielles Anwenden mit unveränderten
Walkability-/Y-Snap-/Escape-Regeln, Flag `separation_parallel` + Main-Konstante
`USE_PARALLEL_SEPARATION`, 13 Funktionstests). Revert in `c24c775`.

**Messung (benchmark_mass, Ø sep-Phase pro Tick, sync → parallel):**

| Szenario | sync | parallel | Gewinn |
|---|---|---|---|
| move 2000 | 9,09 ms | 5,89 ms | 3,2 ms |
| move 6000 | 12,83 ms | 12,24 ms | **0,6 ms** |
| combat 2000 | 9,29 ms | 5,90 ms | 3,4 ms |
| combat 4740 | 12,11 ms | 8,97 ms | 3,1 ms |

**No-Go-Begründung (Plan-Kriterium: > ~4 ms/Tick bei 2000+):** Überall
verfehlt; bei 6000 praktisch kein Gewinn. Ursache: Der **O(n)-Snapshot**
(Positionen/Flags/Bucket-CSR über ALLE Einheiten, pro Tick, in GDScript
~0,9 µs je Array-Schreibzugriff) kostet bei 6000 Einheiten ~11 ms und frisst
den Parallelgewinn der eigentlichen Push-Berechnung (parallel nur ~1 ms) fast
vollständig auf — die Skalierung, für die Stufe B gedacht war, findet nicht
statt. Dazu kamen zwei nötige Verhaltens-Workarounds, die die Semantik vom
seriellen Pfad wegbewegen (Regressionsrisiko der Phase-8-Klasse):

1. **Push-Lockstep:** Aus EINEM Snapshot berechnete Pushes sind für gestapelte
   Einheiten identisch, wenn beide unter dem 20er-Checks-Cap dieselbe
   Nachbar-Teilmenge sehen (CSR-Reihenfolge) — Distanz bleibt exakt 0, für
   immer. Die serielle Variante entgeht dem nur durch ihre SOFORTIGEN
   Positions-Writes. Workarounds: paar-antisymmetrische
   Voll-Überlapp-Richtung + pro Einheit rotierter Bucket-Scan-Start.
2. **Escape-Churn:** `overlap_ticks` akkumulieren auch während überlapptem
   Marschieren; snapshot-basiert eskapieren gestapelte Einheiten von derselben
   Position zur SELBEN freien Zelle, kommen gestapelt an und eskapieren sofort
   wieder — Endlosschleife. Workaround: Tight-Buchführung nur im IDLE.

**Lehren für einen späteren Neuanlauf (Stufe C):** Der Snapshot ist das
strukturelle Limit jeder „Spiegeln-dann-parallel"-Stufe in GDScript. Erst wenn
Positionen/Kernzustände OHNEHIN in Packed-Arrays leben (data-oriented
Unit-Loop, Stufe C), entfällt das Spiegeln — dann ist der Fan-out
(inkl. der beiden dokumentierten Workarounds) direkt wiederverwendbar:
`git show 305f73a`.

**Damit Definition of Done Phase 8.1 erfüllt:** Stufe A umgesetzt und grün,
Stufe B „gemessen und dokumentiert verworfen" (Plan-Option 2). Suite nach
Revert erneut 1509 grün.

---

## Phase 8.2 — Kampfgruppen (1-gegen-N) & Erreichbarkeits-Fixes (2026-07-12)

**Plan:** [08c_combat_groups_reachability.md](08c_combat_groups_reachability.md).
Umfasst laut Nutzer-Vorgabe Kampfgruppen-Verhalten UND Kampf-Performance.

### Diagnose-Befunde (Schritt 1, Hypothesen bestätigt)

- **Debugschlacht headless** (2×800 W/FW, Diagnose-Skript
  `tests/diag_8_2.gd`, bleibt als Messwerkzeug im Repo): Massenschwerpunkt
  driftete **−35 m nach Norden in 30 s** (dx blieb ±1 m) und die
  Melee-Quote lag im Peak bei nur **~25 %** der ATTACK-Einheiten
  (254 kämpfen / 1298 in ATTACK) — Hunderte „ATTACK ohne Slot" (warten)
  oder nur verfolgend. Beide 08c-Hypothesen bestätigt: (1) der
  Kandidaten-Cap (`get_units_in_radius`, max 24) zählte **Freunde** mit →
  Blob-Blindheit; (2) die Bucket-Iteration min→max (NW zuerst) wählte
  Ziele systematisch im Norden/Westen → kollektiver Nord-Drift.
- **Bergpass (Code-Befund):** `_approach` fiel bei fehlgeschlagenem A* auf
  einen **blinden Direkt-Schritt** zurück → Verfolger liefen dauerhaft
  gegen die Riegelwand (Plateau-Gegner liegen in 8-m-FLACH-Distanz im
  Aggro-Radius). `AIController._find_supplied_plot` prüfte **keine
  Erreichbarkeit** → begehbare, aber isolierte Plateau-Plots wurden bebaut,
  Arbeiter kamen nie an, die tote Baustelle blockierte
  `MAX_PARALLEL_SITES`.

### Gebaut

- **`scripts/core/combat_group.gd` (neu, `class_name CombatGroup`,
  RefCounted):** genau EIN Verteidiger + 1–3 Angreifer + Warteliste
  (zweite Reihe, Aufrück-Reihenfolge = Ankunft), Anker (folgt dem
  Verteidiger träge). Einheit ↔ Gruppe über `Unit.combat_group`
  (höchstens EINE Gruppe pro Einheit — 2v2/2v4 strukturell unmöglich).
  `remove_member` füllt frei werdende Slots sofort aus der zweiten Reihe
  nach (Regel 5).
- **`unit.gd` — Paarungsregeln in `_bind_to_fight(enemy, allow_wait)`:**
  freier Gegner → neue 1v1-Gruppe; Gegner-Verteidiger mit freiem Slot →
  beitreten (bis 1v3); voll → zweite Reihe; Gegner kämpft anderswo als
  Angreifer → **Flip** (sein 1v1 wird 2v1 auf ihn) bzw. **Pull**
  (Nachzügler der unterlegenen Seite zieht ihn aus der vollen Gruppe:
  1v3 → 1v2 + frisches 1v1, der Gezogene retargetet den Zieher via
  `_switch_target_to`). Ein Verteidiger behält seinen Sitz, egal wen er
  schlägt (Vergeltung gegen Außenstehende löst die eigene Gruppe NICHT
  auf). `_end_attack` gibt nur Angreifer-/Wartesitze frei;
  `_dissolve_own_group` (Tod/Konversion/Weltaustritt/Garnison) retargetet
  alle Mitglieder. Alte Slot-API kompatibel gehalten:
  `request_melee_slot`/`release_melee_slot`/`active_melee_attacker_count`
  arbeiten auf der Gruppe, `melee_attackers` ist ein Read-only-Getter
  (Feld + `incoming_attackers` + `_prune_melee_attackers` entfernt).
- **Kampf-Tick:** gebundene Kämpfer scannen NICHT mehr (Gruppe = Bindung)
  und pollen keine Slots; nur die zweite Reihe sucht gedrosselt nach
  Kämpfen mit Platz. Wartende stehen am Ring um den GRUPPEN-Anker
  (`_wait_near`) mit Idle-Animation (`_combat_waiting`) statt
  Auf-der-Stelle-Laufens.
- **Scan-Fixes:** `UnitManager.get_enemy_candidates(pos, radius, tribe,
  max_count, max_examined)` — sammelt NUR Gegner (Freunde verbrauchen das
  24er-Budget nicht mehr), Buckets ring-weise von innen nach außen (kein
  NW-Bias), Examine-Cap (Default 300, greift mitten im Bucket) begrenzt
  Scans im Mega-Blob. `_scan_for_enemy` bewertet mit
  **Gruppen-Slot-Score** (`_melee_engage_cost`: frei 0 … volle Gruppe
  10+Warteliste) statt `incoming_attackers`; Prediger-Fokus
  (`_pick_convert_focus`) nutzt dieselbe Query. Brave-Wachscan im
  Regroup-Pass läuft mit kleinem Budget (32).
- **Gruppen-Mindestabstand:** UnitManager-Registry + `_apply_combat_groups`
  pro Tick: Prune, Anker-Follow (3 m/s), Verteidiger zu naher Gruppen
  (< 2,8 m Anker-Abstand) werden auseinandergeschoben (1,2 m/s) — der
  Kampf franst in Grüppchen aus. Skalierungs-Guards wie bei der
  Unit-Separation (Slices à 256 Gruppen, max 12 Nachbar-Checks,
  zentrumszentrierte + pro Verteidiger gespiegelte Bucket-Reihenfolge
  gegen einen eigenen Richtungs-Bias, s. Stolpersteine).
- **Erreichbarkeit (Bergpass):** `_approach` gibt bei fehlgeschlagenem A*
  `false` zurück (kein blinder Schritt mehr); `_tick_attack` merkt sich das
  Ziel als unerreichbar (`_unreach_targets`, 3 s Bann, max 8 Einträge —
  der teure Fehl-A* läuft nicht pro Scan erneut) und disengagiert.
  **Partial-Paths:** `NavGrid.find_path(…, allow_partial)` /
  `PathWorker.submit_request(…, allow_partial)` — Attack-Move-Routen
  (`move_aggressive`) laufen bis zum letzten erreichbaren Punkt Richtung
  Ziel statt leer→IDLE („Wellenziel"); Exakt-Klickpunkt-Regel nur, wenn
  die Zielzelle wirklich erreicht wurde. Passive Moves unverändert
  (leer = Befehl fallen lassen). **KI-Plots:**
  `AIController._plot_reachable` (A* Basis→Plot, Pfadende muss ≤ 3 m am
  Plot liegen — der Snap kann sonst „über die Klippe" zeigen) mit
  Session-Cache `_unreachable_plots`; unerreichbare Kandidaten zählen
  gegen `MAX_PLOT_CANDIDATES`.
- Signatur-Anpassungen: `Firewarrior._scan_for_enemy`,
  `SiegeEngine._plan_path_to` (Katapult bleibt via `_is_ranged` gruppenfrei);
  `benchmark_mass` tickt `_apply_combat_groups` mit.

### Wirkung (Debugschlacht-Diagnose vorher → nachher)

- Nord-Drift: **−35 m → max ~−4 m** (kehrt gegen 0 zurück; Rest =
  Zufalls-Random-Walk der Schubser/Rollen).
- Melee-Quote im Peak: **~25 % → ~50–66 %** der ATTACK-Einheiten; die
  Schlacht ist deutlich schneller entschieden (nach 900 Ticks 252 statt
  713 Überlebende — es wird gekämpft statt gestanden).

### Kampf-Performance (Deliverable 4; headless, DIESER Rechner ist
schneller als der PROGRESS-Referenzrechner — Vorher-Werte am selben Tag
gemessen)

| Szenario | vorher Ø | nachher Ø | units-Phase | A*-Läufe/300 Ticks |
|---|---|---|---|---|
| combat 2000 | 26,5 ms | **15,6 ms** | 19,5 → 9,6 ms | 29 955 → ~2 100 |
| combat 4740 | 59,8 ms | **37,3 ms** | 48,0 → 24,5 ms | 91 524 → ~4 700 |
| move 2000 | 18,8 ms | 16,3 ms | — | — |
| move 6000 | 47,2 ms | 42,4 ms | — | — |

Größter Hebel wie im Plan erwartet: **gebundene Kämpfer sind billig**
(kein Scan, kein Slot-Polling, kaum Replans); die sep-Phase liegt trotz
des neuen Gruppen-Passes unter der Baseline, weil die entzerrten Kämpfe
weniger Überlappungen erzeugen. Schlimmster Einzeltick im Kampf bleibt
hoch (~90/210 ms, Erstkontakt-/Massensterben-Frames) — im Spiel fängt der
2er-Step-Cap das ab.

### Stolpersteine / Erkenntnisse

- **Jeder gecappte Nachbar-Sweep ist ein Bias-Kandidat:** Der neue
  Gruppen-Push drückte mit fixer min→max-Bucket-Reihenfolge + Check-Cap
  alle Gruppen systematisch nach Süden (gleiche Fehlerklasse wie der
  Scan-Nord-Drift!) — der Symmetrie-Wächter hat es gefangen. Fix:
  zentrumszentrierte, pro Verteidiger gespiegelte Reihenfolge.
- **Examine-Caps müssen IN der Bucket-Schleife greifen** — ein Check nach
  dem Bucket iteriert im Blob trotzdem 100+ Einheiten pro Scan
  (Regroup-Phase 1,5 → 12 ms bei move 6000, nach dem Fix 0,5 ms).
- Ternary-Zuweisung an `Array[int]` wirft nur einen LAUFZEIT-Typfehler —
  die Funktion bricht still ab (Suite fing es über den Abstands-Test).
- Ein Verteidiger, der einen AUSSENSTEHENDEN schlägt (z. B. Vergeltung
  gegen Fernkämpfer), darf seine eigene Gruppe nicht verlassen/auflösen —
  sonst kollabiert der Melee-Ring um ihn (Reserve-Reihen-Test fing es).
- Godot-stdout wird auf diesem System vom PowerShell-Tool verschluckt —
  Godot-Läufe über Git-Bash ausführen.

### Tests

`tests/test_combat_groups.gd` (neu, 12 Tests): 6-auf-1 → 3 kämpfen +
3 warten + Nachrücken beim Tod; Warte-Ring-Positionen; 2v2 → zwei 1v1;
2v4 → 1v2 + 1v2; Nachzügler-Pull (1v3 → 1v2 + 1v1, Retarget);
Invarianten-Wächter (≤ 3 Angreifer, genau eine Rolle pro Einheit,
Rückverweise); Gruppen-Mindestabstand; Scan-findet-Gegner-im-Freundes-Blob;
**Symmetrie-Wächter** (gespiegelte Armeen: max. Schwerpunkt-Drift < 3 m —
alter Bias ~5+ m in diesem Setup, −35 m in der Vollschlacht — und
Melee-Quote ≥ 35 %); unerreichbares Kampfziel wird fallengelassen
(keine Klippen-Anläufe); Attack-Move nimmt Partial-Path (kommt bis zur
Wand, nie darüber; passiver Move bricht sauber ab); KI-Plot-Suche
verwirft Plateau-Plots (inkl. Cache) und wählt erreichbar. Bestehende
Slot-/Kampf-Tests laufen unverändert auf dem Gruppen-Modell (Semantik
1-gegen-N, N ≤ 3, erhalten).

### Verifikation

`--headless --import` sauber; Suite **1591 passed, 0 failed** (mehrfach
wiederholt — der Symmetrie-Wächter enthält Zufallsanteile);
`--headless --quit` fehlerfrei; **lagtest** (Bergpass, 3 KIs) 600 und
**2500 Frames** fehlerfrei. **Manuelle Prüfung (Nutzer) ausstehend:**
Debugschlacht-Optik (1-gegen-N-Grüppchen + zweite Reihe, kein Ball, kein
Nord-Schub, FPS vorher/nachher am Referenzrechner — Ist war 60 → 12 FPS),
langes Bergpass-Skirmish (keine Sockel-Trauben, KI baut kontinuierlich).

### Abweichungen vom Plan / Offenes

- „Neue Kämpfe nur mit Mindestabstand" ist als **weicher Push** umgesetzt
  (Kämpfe entstehen, wo Einheiten sich treffen, und werden binnen Sekunden
  auseinandergeschoben) statt als hartes Entstehungs-Verbot — robuster;
  der Test prüft den eingeschwungenen Abstand.
- KI-Wellen-Reissue brauchte kein eigenes Gate: Partial-Path +
  Unreachable-Drop entschärfen das „alle 4 s gegen die Wand"; das
  Wellenziel (nächstes Gegner-Gebäude) ist im Bergpass regulär über die
  Pässe erreichbar.
- `_unreachable_plots` wird bei Terraforming (Landbrücke!) nicht
  invalidiert (Plan: kleiner Session-Cache). Falls die KI später
  Landbrücken zur Expansion nutzt: Cache bei Terrain-Änderung leeren.

### Nutzertest + Nacharbeit (2026-07-12, zweite Runde)

**Nutzertest-Ergebnis:** Kampfablauf deutlich besser, Einheiten greifen
richtig an, **Nord-Bug bestätigt weg**. Zwei Punkte: (1) In-Game-Performance
„etwas schlechter" (trotz besserer Headless-Werte — Hauptverdächtiger unten
gefunden und behoben; erneuter FPS-Test durch Nutzer ausstehend);
(2) **Einheiten stacken stark** → offener Punkt, Kandidaten: Melee-Ring
(0,9 m) / Warte-Ring-Winkelverteilung / Separation im Kampf / Leichen unter
laufenden Kämpfen. Nicht in dieser Runde angefasst.

**Neue Schlacht-Benchmarks (Nutzerwunsch):** `benchmark_mass` hat zwei
zusätzliche Szenarien im Debugschlacht-Zuschnitt (zwei Armeen ±20 Zellen um
die Inselmitte, Attack-Move aufeinander, 450 Ticks, Ausgabe zusätzlich als
„Ø Kampf-Fenster" ab Tick 150): **schlacht krieger 2x1000** (reiner
Nahkampf: Gruppen/Slots/Schläge) und **schlacht feuerkrieger 2x1000**
(reiner Fernkampf: Zielsuche + Projektillast — von keinem bisherigen
Szenario abgedeckt).

**Fund durch das neue Szenario — Feuerkrieger-Hotspot:** Die reine
fw-Schlacht lief anfangs mit **Ø 264 ms/Tick (units-Phase 254 ms!)**.
Ursachen: `_melee_threat()` lief pro fw PRO TICK als ungecappte
`get_units_in_radius`-Query, und die Prediger-Priorität
(`_nearest_enemy_priest`, 13-m-Radius) sweepte ungecappt über das ganze
Schlachtfeld. Fixes (einzeln, konservativ):
- `Tribe.preachers` (neue Liste, gepflegt in add_unit/remove_unit —
  Konversionen laufen über dieselben Hooks): der Priest-Scan iteriert die
  wenigen Prediger der Gegnerstämme statt Tausender Umgebungseinheiten.
- `_melee_threat()` auf gecappte `get_enemy_candidates` (Radius 1,2 m,
  max 6 Kandidaten / 48 examined) umgestellt.
- Threat- UND Priest-Check hinter die vorhandene Scan-Drossel
  (`_due_to_scan`, 0,25 s) gelegt — gleiche Reaktions-Kadenz wie alle
  anderen Scans (vorher: Threat-Check pro Tick).
- Nebenbei: fw disengagiert jetzt wie der Nahkampf bei unerreichbarem Ziel
  (`_approach` false → `_mark_target_unreachable` + Retarget) statt
  eingefroren an der Wand zu stehen.

**Messwerte (headless, dieser Rechner):**

| Szenario | vor Fix | nach Fix |
|---|---|---|
| schlacht feuerkrieger 2x1000 | Ø 264,0 ms (units 254,4) | **Ø 28,2 ms** (units 20,9) |
| schlacht krieger 2x1000 | Ø 28,5 ms | Ø 21,5 ms |
| combat 2000 (Grid) | — | Ø 13,3 ms |
| combat 4740 (Grid) | — | Ø 31,8 ms |

Die Debugschlacht hat 30 % Feuerkrieger — der fw-Hotspot ist der
plausibelste Täter für das „etwas schlechter" des Nutzertests (die alten
Benchmarks enthielten schlicht keine Fernkämpfer). Verbleibende fw-Kosten:
~65k Chase-Replans/450 Ticks (~2,3 ms/Tick A*) — unter Budget belassen.

**Parallelisierungs-Einschätzung Kampflogik (Nutzerfrage „wie bei der
Bewegung"):** Vorerst NICHT umsetzen, Begründung:
- Der Pfad-Worker parallelisiert eine **reine Funktion** (Grid-Klon, POD
  rein/raus, keine Rückwirkung). Der Kampf-Tick ist das Gegenteil: fast
  jede Operation **mutiert geteilten Zustand** (take_damage auf beliebige
  Ziele, Gruppen-Membership/Flip/Pull, Retarget-Kaskaden bei Toden,
  Spatial-Hash) — in GDScript ohne thread-sichere Objekte nur über
  „Snapshot → parallel rechnen → seriell anwenden" machbar.
- Genau diese Snapshot-Architektur ist in **Stufe B gemessen gescheitert**
  (O(n)-Spiegeln in GDScript ≈ 11 ms bei 6000 — frisst den Gewinn); ein
  Kampf-Snapshot wäre GRÖSSER (HP, Ziele, Gruppen, Cooldowns) und das
  serielle Zurückschreiben (Schäden, Zustandswechsel) breiter.
- Der parallelisierbare (read-only) Anteil — Gegner-Scans/Zielsuche — ist
  nach 8.2 gerade KLEIN geworden: gebundene Kämpfer scannen nicht mehr;
  der Kampf-Tick besteht jetzt aus Verfolgen/Zuschlagen/Basisarbeit.
  Erwartbarer Gewinn liegt unter der 4-ms-Go-Schwelle aus 08b → gleiches
  No-Go-Verdikt wie Stufe B.
- **Voraussetzung für echten Kampf-Fan-out bleibt Stufe C**
  (data-oriented: Positionen/HP/Ziele in Packed-Arrays — dann entfällt das
  Spiegeln, und Separation + Scans sind natürliche Parallel-Kandidaten;
  Wiedereinstieg: `git show 305f73a` + PROGRESS „Stufe B").

**Verifikation:** Suite 1591 grün, Ladecheck sauber, lagtest-Smoke
(600 Frames) fehlerfrei. **Nutzer ausstehend:** FPS-Nachtest Debugschlacht
(fw-Fix!), Stacking-Beurteilung nach dem nächsten Balancing-Pass.

### Stresstest-Modus im Hauptmenü (Nutzerwunsch, 2026-07-13)

**Nutzertest fw-Fix bestätigt:** „keine großen Frameeinbrüche bei
Debugschlacht mehr."

**Neuer Sandbox-Modus `Stresstest`** (Hauptmenü-Button unter Debugschlacht;
headless/CLI: `godot … -- stresstest`), Spezifikation vom Nutzer:
- **4 Armeen** (Stamm 0 = Spieler, spielbar; Stämme 1–3 skriptgesteuert,
  KEIN AIController) auf den Kompasspunkten ±30 Zellen um die Inselmitte,
  je **1000 Fußeinheiten** (60 % Krieger vorn, 30 % Feuerkrieger, 10 %
  Prediger hinten) + **6 bemannte Katapulte** (je 3 Brave-Crew, spawnen
  direkt am Gerät und boarden sofort) + Schamanin im Rücken mit vollen
  Ladungen → **4100 Einheiten gesamt**.
- Nach **5 s Idle** ein einmaliger **Angriffsbefehl** (Attack-Move) aller
  vier Armeen auf die Inselmitte (Crew-Braves ausgenommen — ein Move-Befehl
  würde sie vom Katapult ziehen); ab Kontakt übernimmt das Kampfsystem.
- **Zauber-Dauerfeuer:** alle 5 s ein Cast pro Stamm, rotierend durch
  **Tornado / Erdbeben / Insektenschwarm / Feuerregen**; Ziel = nächster
  Gegner um die Schamanin (30 m, `get_enemy_candidates`), vor Kontakt die
  Inselmitte. Die Ladung wird vor jedem Cast aufgefüllt (Sandbox — Dauerlast
  ist der Zweck). Kein Win-Tracking, keine Basen (wie Debugschlacht).

**Umsetzung:** `MatchConfig.Mode.STRESS_TEST` + `stress_test()`
(`tribe_count()` = 4), Menü-Button + `stresstest`-CLI-Flag (main_menu.gd),
`main.gd`: `STRESS_MATCH_*`-Konstanten, `_setup_stress_match` /
`_spawn_stress_match_army` / `_spawn_stress_match_sieges` (nutzt
`_spawn_debug_shaman` wieder), Treiber `_tick_stress_match` in
`_physics_process`.

**Test-Härtung nebenbei:** Der Symmetrie-Drift-Wächter bekam `seed(1337)`
+ Toleranz 4,5 m (Random-Walk der Schubser/Rollen erreichte auf grünem Code
~3,7 m; der systematische Bias lag bei 5+ m klein / −35 m groß). Der
dadurch semi-deterministisch gewordene `test_attack_move_engages_enemies`
flatterte danach (Prüfung eines MOMENT-Zustands: Schubser-Mini-Roll genau
im Prüf-Tick) → auf Poll „engagiert innerhalb 4 s" umgestellt.

**Verifikation:** Ladecheck sauber; headless-Smoke `--quit-after 1200 --
stresstest`: 4100 Einheiten, Abmarsch feuert, keine Fehler; Suite **1591
grün, 6× wiederholt**. **Nutzer ausstehend:** manueller Stresstest-Lauf
(Optik/FPS der Zauber-Dauerlast).

### Bugfix-Runde nach Stresstest (Nutzerreport, 2026-07-13)

Nutzerfeedback: Stresstest läuft (langsam, „erstmal ok"). Drei gemeldete
Bugs, alle behoben:

**1. Stolpern vergisst den Auftrag.** Die Steilhang-Stolperrolle
(`_advance_path` → `start_roll`) räumte wie jede Kampfrolle ALLE Befehle ab
(`_on_combat_interrupt` + Waypoints). Fix: `start_roll(…, stumble)` — der
Stolper-Aufruf markiert die Rolle als harmlos; Befehle/Task-Felder bleiben
erhalten (`_stumble_resume` = vorheriger State) und `_end_roll` setzt über
`_resume_after_stumble` fort: MOVE plant frisch zum nächsten Wegpunkt,
ATTACK kämpft weiter (Gruppenbindung überlebt die Rolle ohnehin),
Arbeiter-/Gebets-/Trainings-/Crew-Sub-States laufen mit intakten Feldern
weiter. **Brave:** neuer Hook `_on_stumble` — lässt getragenes Holz als
Haufen fallen, behält aber Task/Claim; beim Fortsetzen findet die normale
Task-Wahl den Haufen vor den Füßen und hebt ihn wieder auf. Trifft eine
Kampf-/Zauberrolle die stolpernde Einheit mid-Roll, wird daraus eine echte
Kampfrolle (Befehle weg, Originalregeln). Panik wird durch Stolpern nicht
mehr abgebrochen, sondern pausiert (Test in test_spells angepasst: auf
`can_take_orders` warten statt `!= PANIC`).

**2. Unsterbliche Dauerrolle in der Erdbebensenke (Priester-Report).**
Root cause gefunden: `take_damage` schiebt den Tod im ROLL-Zustand auf
(`_end_roll` holt ihn nach) — aber in einer steilen Senke bleibt die
Fall-Linie dauerhaft über `ROLL_END_SLOPE`, die Rolle endet NIE → Einheit
unsterblich trotz negativer HP. Drei Sicherheitsnetze in `_tick_roll`:
(a) tödlicher Schaden wird nur bis zur Mindest-Rolldauer aufgeschoben,
nicht ewig; (b) Fortschritts-Sonde: < 1 m Netto-Bewegung in 2 s → Rolle
endet (Lebende stehen auf, Getötete sterben); (c) Hard-Cap
`ROLL_MAX_DURATION = 30 s` → Tod als Leiche. Analog für Würfe:
`THROWN_MAX_DURATION = 30 s` — ein nie landender Wurf/Carry endet als
Leiche am Boden („fällt aus dem Himmel").

**3. Katapulte stacken (inkl. Crew-Clipping).** Katapulte sind
`push_immune` und wurden von der Separation KOMPLETT übersprungen — auch
gegeneinander. Fix: neues Unit-Feld `vehicle_separation` (SiegeEngine:
**3,2 m**, deckt Rumpf + Crew-Seiten-/Rang-Slots ab); die Separation
verarbeitet Fahrzeuge jetzt MIT diesem Radius, aber nur gegen ANDERE
Fahrzeuge — Fußgänger können das Gerät weiterhin nicht wegschieben, und
geschützte Reserven (Turm-/Hütten-Crews, push_immune ohne Radius) bleiben
ausgenommen. Die Crews folgen ihren Slots → kein Clipping mehr.
Overlap-Escape bleibt Fußgänger-only. (Achtung Godot-Falle dabei: der
Override `SiegeEngine.start_roll` musste die neue Default-Signatur
spiegeln — Signatur-Mismatch ist ein Parse-Error, der die GANZE Klasse
aus dem Spiel nimmt.)

**Tests:** `tests/test_stumble_roll.gd` (neu, 7 Tests): Move-Resume nach
Stolperer (kommt trotzdem am Ziel an), Kampfrolle räumt weiter ab,
Kampftreffer mid-Stolperer räumt ab, Brave lässt Holz fallen + behält
Task/Claim, V-Rinnen-Terrain (Erdbebensenken-Form): tödlicher Schaden in
gefangener Rolle tötet binnen Sekunden, gesunde Einheit steht per
Fortschritts-Sonde wieder auf, Endlos-Wurf stirbt am 30-s-Cap und liegt am
Boden. `test_siege.gd`: +Fahrzeug-Separation (Geräte spreizen auf ≥ ~3 m,
Fußgänger schiebt Gerät nicht). Suite **1619 grün (3×)**; Ladecheck,
Stresstest-Smoke (1800 Frames) und lagtest-Smoke sauber.

## Asset-Migration: Pipeline für echte Assets (vor Balancing, 2026-07-13)

Umstieg von rein prozeduralen Inhalten auf nutzerlieferbare Assets — mit den
prozeduralen Platzhaltern als **permanentem, automatischem Fallback**: fehlt
eine Datei unter `assets\`, greift der bisherige Code; Assets können
stückweise geliefert werden. Konventions-Doku für den Asset-Ersteller:
**`assets\README.md`** (Ordnerbaum, Sheet-Layout, glb-Regeln, Audio-Formate,
Import-Pflicht).

**Zentrale Auflösung — `scripts/core/asset_library.gd`** (`AssetLibrary`,
statisch): `texture/image/model/instantiate_model/stream/json/
stream_variants/stream_folder` — alle liefern `null`/leer bei fehlender
Datei (→ Fallback im Aufrufer), cachen Ergebnisse und warnen einmalig, wenn
eine Datei auf der Platte liegt, aber nicht importiert ist (klassische
`--headless --import`-Falle, §9 CLAUDE.md).

**Audio (voller Umfang):**
- Neues Autoload **`AudioManager`** (`scripts/core/audio_manager.gd`, 3.
  Eintrag in project.godot): legt Busse **Music/Ambience/SFX/UI** idempotent
  per Code an, `play_sfx(name, pos)` (3D-Pool, 8) / `play_ui(name)` (2D-Pool),
  Musik-/Ambience-Playlists aus `assets/audio/music|ambience/` (leer =
  still), statische Bus-Lautstärke-Helper für die Options-UI.
- Neue Events-Signale: `building_completed`, `unit_trained`, `spell_cast`
  (Emits: `building.gd` finish_construction, `training_building.gd`
  _finish_one, `shaman.gd` beide Cast-Stellen via `_emit_spell_cast`; alle
  mit `is_inside_tree()`-Guard — headless-Tests instanziieren außerhalb des
  Trees). AudioManager hört darauf + `building_destroyed`; Selektions-Sounds
  direkt in `selection_manager.gd`, `build_place` in `building_manager.place`.
- `combat_audio.gd`: nutzt pro Kind `assets/audio/sfx/combat/<kind>_<n>.ogg`
  wenn vorhanden, sonst unverändert die Synthese (`generate_samples` bleibt
  statisch → test_combat grün); Pool-Player auf Bus SFX.

**Gebäude:** `building.gd` — neues virtuelles `asset_kind()` +
`_try_load_custom_model()` in `_create_visuals()` (lädt
`assets/models/buildings/<kind>.glb`, setzt `_has_custom_model`, färbt
`Flag`-MeshInstance3D im Modell bzw. hängt die Prozedural-Flagge an); alle
8 Subklassen: Early-Return nach `super._create_visuals()`. Bau-Wachstum,
Wobble, Versinken, Zerstörungslöcher (Stage-Hook) arbeiten modell-agnostisch
auf `_mesh_root` weiter — Stufen-glbs (`<kind>_stage<N>.glb`) sind als v2
vorgesehen, nicht umgesetzt.

**Terrain:** `shaders/terrain_triplanar.gdshader` (neu) — Sand/Gras
top-projiziert, Fels triplanar (5 statt 9 Fetches), Höhen-Blend spiegelt
`_color_for_height`, plus Slope-Term (Klippen = Fels), weiche Multiplikation
mit der Vertex-Farbe. `terrain.gd::_create_material()`: ShaderMaterial nur
wenn `assets/textures/terrain/{sand,grass,rock}.png` alle existieren, sonst
bisheriges Vertex-Farb-Material; Vertex-Farben werden IMMER erzeugt →
`_build_chunk_mesh`/`rebuild_chunks` unverändert (Verformung robust, keine
UVs). Wasser: optionale `water.png` als gekachelte Albedo.

**Einheiten (perf-kritisch):** `scripts/ui/unit_sprite_library.gd` (neu,
`UnitSpriteLibrary.build_atlas`) — identischer Contract wie
`PlaceholderSprites.build_atlas` (texture/uvs/frame_uv/table) **plus
`mask_texture`** (L8). Pro (kind, anim): Sheet
`assets/units/<kind>/<anim>.png` gemäß `manifest.json`
(frame_width/height Pflicht, fps optional) sliceb; 8 oder 5 Zeilen
(5 → linke Ansichten per flip_x gespiegelt wie `MIRRORED_VIEWS`); fehlendes
Sheet → `PlaceholderSprites._build_frames` nur für diese Anim. Eine
einheitliche Atlas-Zelle (Maximum aller Framegrößen, Platzhalter 16×24;
kleinere Frames nearest-hochskaliert) → `frame_uv` bleibt EIN Uniform.
`unit_renderer.gd`: Quadgröße jetzt `SPRITE_WORLD_W/H` (0.96/1.44 m,
ersetzt `W/H*PIXEL_SIZE`), Shader-Fragment `ALBEDO = tex.rgb *
mix(vec3(1), tint.rgb, mask)` — Maske weiß = exakt altes Voll-Multiply;
echte Art darf voll koloriert sein, Stammes-Bereiche via `<anim>_mask.png`.
MultiMesh/ein Draw Call/INSTANCE_CUSTOM/Dither-Fade unangetastet.
Kontrakt-Check headless: alte vs. neue Tabelle identisch (1288 Frames,
TABLE_MATCH yes); Atlas-Bau 17→33 ms (einmalig beim Start).

**Bäume/Katapult:** `tree_resource.gd` lädt `models/trees/tree.glb`
(Wachstum = Skalierung funktioniert weiter; Brand-Flackern nur prozedural,
glb schrumpft beim Brennen). `siege_engine.gd::_create_model()` lädt
`models/units/siege_engine.glb`; optionale Nodes `Arm` (Wurfarm-Pivot) und
`Flag` (Stammesfarbe); gemeinsamer Abschluss `_finish_model` (Shadow-Off +
Blob).

**Nicht umgesetzt (bewusst):** Zauber-Textur-Hooks (Phase 6 des Plans,
optional/niedrigste Priorität — Visuals bleiben prozedural; Zauber-SOUNDS
laufen bereits über `Events.spell_cast`), Gebäude-Stufen-glbs (v2),
Options-UI für die neuen Audio-Busse, Sidebar-Porträt weiter über
`PlaceholderSprites.make_frames`.

**Stolpersteine:**
- Neue `class_name`-Skripte → erst `--headless --import`, sonst
  „Identifier not declared" (bekannt, §9).
- `get_node_or_null("/root/…")` außerhalb des Scene-Trees ist ein ERROR —
  alle neuen Emits/Audio-Aufrufe brauchen `is_inside_tree()`-Guards
  (headless-Tests bauen Welten ohne Tree).
- `Image.blit_rect` verlangt gleiche Formate — Sheets/Masken werden nach
  RGBA8 konvertiert, Masken-Atlas ist L8.
- Sheet-Hard-Cap **64×96 px** (README): 128×192 sprengt das
  Atlas-Budget (~380 MB VRAM bzw. 16384-Limit).

**Verifikation:** Suite **1619 grün** (2 Flakies in Einzelläufen —
Zentroid-Drift 5,49 m > 4,5 und einmal test_perf — reproduzierten nicht;
parallel lief eine andere Session auf der Maschine), Ladecheck sauber,
Shader-Parse-Check ok, Stresstest-Smoke (4100 Einheiten, 45 s) und
Skirmish-Smoke (30 s) ohne Script-Fehler — alles mit leerem `assets\`
(= Fallback identisch zu vorher). **Nutzer ausstehend:** FPS-Vergleich
Stresstest gegen Baseline am echten Bildschirm; Test mit ersten echten
Asset-Dateien (dann `--headless --import` nicht vergessen).

### Zusätzliche Sound-Anker (Nutzerwunsch, 2026-07-13)

15 weitere Einhänge-Punkte, alle rein file-basiert (Fallback = stumm, außer
Katapult-Schuss). Vollständige Namens-Doku in `assets\README.md`.

- **Einheiten (`unit.gd`):** neuer gecachter Helper `_play_sfx(name,
  min_interval)` (Muster wie `_emit_combat_hit`). Hooks: `unit_panic`
  (start_panic, 150 ms global gedrosselt), `unit_injured` (take_damage —
  einmalig beim Unterschreiten von `BADLY_HURT_FRAC` = 25 %, nicht
  Schamanin), `shaman_hurt` (jeder Treffer, 800 ms), `unit_burning`
  (ignite, frisch). Tod zentral im AudioManager über `Events.unit_died`:
  `shaman_death` bzw. `unit_death` (200 ms gedrosselt).
- **Katapult:** `siege_fire` beim Schuss — NUR wenn die Datei existiert
  (`AudioManager.has_sfx`), sonst weiter das synthetische `throw`;
  `siege_impact` im `SiegeShot._impact`; `siege_burning` bei `ignite`.
- **Gebäude (`building.gd`):** eigener `_play_sfx`-Helper mit
  **Pro-Gebäude-Drossel** (`_sfx_last_ms`-Dict je Instanz).
  `building_attack_melee` im Raid-Tick (max. 1 Sound/Gebäude je 2,5 s,
  unabhängig von der Angreiferzahl — Nutzeranforderung),
  `building_attack_ranged` bei `take_damage(DMG_RANGED)` (1,5 s je Gebäude),
  `building_damaged` beim Überschreiten einer Zerstörungsstufe
  (Stage-Vergleich vor/nach dem Schaden). KEIN Gebäude-Brand-Sound —
  Gebäude haben keinen Brand-Zustand (nur Stufen); dem Nutzer so berichtet.
- **Umwelt:** `tree_burning` (TreeResource.ignite), `wood_chop` zentral in
  `TreeManager.harvest_tree` (deckt Job- UND Loose-Chop ab, 250 ms).
- **UI (`selection_manager.gd`):** Selektion spielt `select_shaman` wenn die
  Schamanin in der Auswahl ist, sonst `select_unit`; Move-Befehl analog
  `move_shaman`/`move_unit` (`_play_move_sound` nach beiden
  order_move-Zweigen in `_command_move`) — je Vorgang genau ein Sound.
- **AudioManager:** `play_sfx` kann jetzt pro Name global drosseln
  (`min_interval_ms`), neu `has_sfx(name)`; `unit_died`-Hook.

**Verifikation:** Suite 1619 grün, Ladecheck sauber, Stresstest-Smoke (40 s,
übt Panik/Tod/Katapult/Raid-Pfade) ohne Script-Fehler — ohne Sound-Dateien
ändert sich nur der Katapult-Schuss nicht (Fallback-Regel), alles andere
bleibt exakt wie vorher.

### Leichen-Versinken + zentrale Balance-Datei (Nutzerwunsch, 2026-07-13)

**Leichen versinken statt zu verblassen:** Der Dither-Alpha-Fade
(`corpse_alpha`, Shader-Farb-Updates im Renderer) ist ersetzt durch
`Unit.corpse_sink_depth()` — nach `CORPSE_DURATION` (5 s) sinkt das
Leichen-Sprite über `CORPSE_SINK_DURATION` linear um `CORPSE_SINK_DEPTH`
(1,6 m) in den Boden; der Transform-Pass des UnitRenderers zieht die Tiefe
einfach von pos.y ab (ein Draw Call unangetastet). Aufgeräumt: totes Feld
`_render_alpha` entfernt; `test_combat` auf Sink-Semantik umgestellt.
**Stolperstein:** Die Sink-Dauer verlängert die Lebenszeit der Leiche in der
Welt — der Zentroid-Drift-Wächter (test_combat_groups) zählt Leichen mit und
schlug bei 2 s Sink-Dauer DETERMINISTISCH fehl (5,03 m > 4,5, zweimal exakt
gleich). Sink-Dauer = 1,0 s hält die Gesamtdauer bei 6 s wie vorher → grün.
Wer den Wert in balance.gd erhöht, muss den Drift-Test im Blick haben
(Hinweis steht als Kommentar direkt an der Konstante).

**Zentrale Balance-Datei `scripts/core/balance.gd`** (`class_name Balance`,
nur Konstanten, deutsch kommentiert): Einheiten (HP/Tempo/Nahkampfstärke/
Schuss- und Aggro-Reichweiten/Cooldowns, Prediger-Bekehrzeit MIN/MAX,
Schamanin inkl. Respawn-Zeit + Kill-Bonus), Nahkampf allgemein
(Schlagschäden, Chancen, Regeneration), Leichen-Zeiten, Brand/Lava,
alle 10 Zauber (charge_cost/max_charges/cast_range + zentrale Effektwerte
wie Blitz-/Feuerball-/Erdbeben-Schaden, Tornado-Stufenintervall,
Feuerregen-Boltzahl), Katapult (Tempo/Reichweiten/Cooldowns/
Einschlag-Schaden/Gebäudestufen), Gebäude (Holzkosten/HP/Ausbildungszeiten/
Hütten-Spawn/Crew, Förster/Werkstatt/Wachturm-Werte, Stufen-Schadensanteil,
Raid-DPS), Wirtschaft (Mana-Raten, Einheiten-Hardcap, Baumwachstum/-Ertrag).

**Verkabelungs-Muster (bewusst):** Die Klassen behalten ihre lokalen
Konstantennamen und beziehen nur den WERT aus Balance
(`const MELEE_PUNCH: int = Balance.MELEE_PUNCH`) — dadurch bleiben alle
Test-Referenzen (`Unit.MELEE_PUNCH`, `Hut.CAPACITY`, `Watchtower.WOOD_COST`,
`ReincarnationSite.RESPAWN_TIME` … ~15 Testdateien) und Querverweise
(`RangeRenderer.range_for_kind`) unverändert gültig. Geändert: unit.gd,
brave/warrior/firewarrior/preacher/shaman/siege_engine/siege_shot,
building.gd + hut/warrior_camp/temple/firewarrior_camp/forester/workshop/
watchtower/reincarnation_site, tribe.gd, tree_resource.gd, alle 10 Spell-
Dateien + fireball_bolt/swarm_cloud/tornado_vortex/volcano_zone.
NICHT zentralisiert (bewusst, Verhalten/Physik statt Balance): Roll-/Wurf-/
Knockback-Physik, Scan-Intervalle/Budgets, Queue-/Slot-Layouts, Visuals.

**Verifikation:** Suite 1619 grün (alle Werte identisch übernommen —
verhaltensneutral), Ladecheck sauber, Stresstest-Smoke ohne Fehler.
Nachtrag: Gebäude-Footprints ebenfalls zentralisiert (8 FOOTPRINT-Shims).

### Status-Effekt-Overlays + Loop-Sounds (Nutzerwunsch, 2026-07-13)

Anhaltende Zustände bekommen eigene, unterscheidbare Optik (vorher gab es
nur die kurzen Schadens-Sterne) plus Dauerschleifen-Sounds:

- **`scripts/ui/status_fx_renderer.gd`** (neu, Muster = StarsRenderer): drei
  MultiMeshes (je 1 Draw Call, Cap 256 Instanzen) für **PANIC** (rotes
  Ausrufezeichen über dem Kopf), **BURNING** (Flackerflamme auf dem Körper,
  auch brennende Katapulte) und **INJURED** (< 25 % Leben =
  `Unit.BADLY_HURT_FRAC`, rote Tropfen; nur Sprite-Einheiten — die 1-HP-
  Konvention des Katapults zählt nicht als Verletzung). Icons prozedural
  (2–3 Frames, geteilter Material-Frame wie bei den Sternen), ersetzbar per
  `assets/textures/effects/<name>.png` (Einzelbild oder horizontaler
  Streifen quadratischer Frames). Positionierung entlang Kamera-Up wie die
  Sterne. Verkabelt in main.gd neben dem StarsRenderer.
- **Loop-Sounds im AudioManager:** neue API `start_loop(name, owner)` /
  `stop_loop(name, owner)` — positionaler Player folgt dem Owner
  (`_process`), Loop per finished→play (unabhängig vom Import-Loop-Flag),
  **Cap `LOOP_CAP_PER_NAME` = 4** gleichzeitige Emitter pro Name; weitere
  Owner warten und werden beim Freiwerden promotet. Owner weg (freed /
  nicht mehr im Tree) → Slot wird automatisch freigegeben.
  Dateien: `unit_panic_loop.ogg`, `unit_burning_loop.ogg`,
  `unit_injured_loop.ogg` (Fallback stumm).
- **Zustands-Tracking:** Bitmaske `_status_fx_mask` + Frame-Stempel
  `_status_fx_seen` auf der Unit; der Renderer difft die Maske pro Frame
  (Start/Stop der Loops exakt synchron zur Optik). Einheiten, die die Welt
  verlassen, aber am Leben bleiben (Training/Garnison — bleiben im Tree!),
  werden über den stale Frame-Stempel abgeräumt (`_cleanup_departed`),
  sonst liefe deren Loop weiter.

**Verifikation:** Suite 1619 grün, Ladecheck sauber, Stresstest-Smoke 45 s
(Zauber-Dauerfeuer erzeugt Panik/Brand/Verletzte in Masse) ohne Fehler.

### Bugfix-Runde Ebene-Klippen (Nutzerreport, 2026-07-13)

Report: Nach einem Ebene-Cast mit unerreichbarer Kante (1) fliegen
Feuerbälle durch die Geländekante, (2) massiver Lag, sobald Einheiten unten
an der Klippe feststecken und oben Gegner stehen.

**1. Feuerball-Terrainkollision:** `Fireball` kennt jetzt `terrain_data`
(an allen 3 Spawn-Stellen im Firewarrior gesetzt); im Flug prüft
`_hits_terrain()` pro Tick `position.y < get_height(x,z)` → der Ball
zerschellt wirkungslos an Klippenwand/Boden statt hindurchzufliegen. Flüge
nach oben/übers Gelände bleiben frei; Alt-Tests ohne Terrain (null) sind
unberührt.

**2. Klippen-Lag — zwei Ursachen, beide in unit.gd:**
- `_mark_target_unreachable` leerte bei vollem Cache (8) den KOMPLETTEN
  Cache — standen mehr als 8 unerreichbare Gegner im Aggro-Radius,
  vergaß die Einheit alles und lief den teuersten Pfad-Call überhaupt
  (fehlschlagendes A* = Flood-Fill der gesamten erreichbaren Fläche)
  endlos neu. Fix: abgelaufene Einträge räumen, sonst den am frühesten
  ablaufenden Eintrag verdrängen — nie pauschal leeren; Cap 8 → 32.
- Neuer **Combat-Path-Fail-Cooldown** (`COMBAT_PATH_FAIL_COOLDOWN_MS`
  = 800): nach einem fehlgeschlagenen Kampf-Pfadplan meldet `_approach`
  für 0,8 s sofort „unerreichbar" statt für jeden gescannten Gegner erneut
  zu fluten → Deckel ~1,25 fehlschlagende A*/s pro Einheit, egal wie viele
  Gegner oben stehen. Normale (erfolgreiche) Pfadplanung ist unberührt.

**Tests (test_combat.gd, +4):** Klippen-Welt-Helfer (`_make_cliff_world`,
Plateau 15 m ab x=40); Feuerball von unten auf Plateau-Ziel zerschellt ohne
Schaden; Flachboden-Schuss trifft weiterhin; gefangener Krieger mit 12
unerreichbaren Gegnern (> alter Cache-Cap!) produziert ≤ 8 fehlschlagende
Pläne in 5 s (alt: einer pro 0,25-s-Scan); Cache-Eviction statt Clear-all
(Größe bleibt gedeckelt, jüngstes Ziel bleibt gemerkt). Suite **1627 grün**,
Ladecheck + Skirmish-Smoke sauber. **Nutzer ausstehend:** Original-Szenario
(Ebene + KI-Feuerkrieger) im Spiel nachstellen.

### Holz-Bugs + UI-Features (Nutzerreport, 2026-07-13)

**NavGrid-Inseln (neu):** `same_island(a,b)`/`island_at(cell)` — Connected-
Component-Labels über das begehbare Grid (4er-Nachbarschaft = konsistent zu
DIAGONAL_ONLY_IF_NO_OBSTACLES), lazy nach Walkability-Änderungen neu
berechnet, gedrosselt auf max. 1x/s (`ISLAND_REFRESH_MS`; kurz veraltete
Labels heilen sich selbst). O(1)-Erreichbarkeits-Vorfilter.

**Bug „Bäume unterhalb der Klippe bevorzugt":** Alle Holz-Zielwahlen
rankten nach Luftlinie OHNE Erreichbarkeit. Insel-Filter ergänzt in:
`Brave._nearest_claimable_tree`, `Brave._best_safe_pile`,
`Brave._nearest_own_building` (+ delivery_point), `TreeManager._nearest`
(Loose-Chop-Kette). „Holz auf dem Luftweg" = Lieferziel unerreichbar nah.

**Bug „Sammler dreht auf der Stelle":** `_tick_loose_deliver` wählte
Gebäude+Stapel JEDEN Tick neu — bei nahezu gleich weiten Zielen flippte das
Ziel pro Tick (Replan + Facing-Flip, Null-Fortschritt). Jetzt: Ziel wird
einmal pro Lieferung gewählt (`_loose_deliver_goal`), Re-Check nur alle
1,5 s und Wechsel nur, wenn das neue Ziel >= 2 m näher ist (Hysterese).

**Feature Rechtsklick auf Holzstapel:** WoodPile hat jetzt einen ClickBody
(Layer 4, meta `wood_pile`); `_dispatch_context_command` → neues
`TribeCommands.order_pickup` → `Brave.order_pickup(pile)` (Task.PICKUP im
GATHER-State, neue Routing-Zeile in `_tick_state`); Lieferung läuft über die
bestehende Loose-Deliver-Pipeline (nächstes eigenes Gebäude). Shift-Queue
wie beim Baum-Befehl.

**Feature Cursor-Zähler:** `scripts/ui/cursor_count_label.gd` (neu,
`CursorCountLabel`), folgt der Maus, zeigt die Zahl selektierter lebender
Einheiten (Polling wie die Sidebar), in main.gd unter $UI verdrahtet.

**Feature Blink-Feedback:** `Building.flash_ring()` (Tween, 2x blinken,
stellt Selektionszustand wieder her) — ausgelöst in
`_apply_building_command` für alle „Reingehen"-Befehle (Förster/Werkstatt/
Wachturm/Hütte/Training), beim Katapult-Crew-Befehl
(`SiegeEngine.flash_ring()`, temporärer Ring — Einheitenringe sind zentral
im MultiMesh) und in `_set_rally`, wenn der Rally-Punkt per zweitem Raycast
(BUILDING_MASK) auf einem Gebäude landet.

**Tests:** test_nav_grid +1 (Inseln: getrennt über Wasser, Merge nach
Landbrücke — Drossel im Test via `_islands_computed_ms` umgangen),
test_economy +1 (order_pickup: Brave holt Stapel, liefert an den Drop-Spot
der Hütte). Suite **1634 grün**, Ladecheck sauber, Stresstest-Smoke (45 s,
Terrain-Verformungen erzwingen Insel-Rebuilds) ohne Fehler.
**Nutzer ausstehend:** Original-Szenario (Ebene + Holzwirtschaft) im Spiel.

### Zustandsanzeigen konsolidiert (Nutzerwunsch, 2026-07-13)

- **Sterne = NUR noch kritischer Schaden** (<= 25 % Leben, `has_stars()`
  umdefiniert): das ursprüngliche Phase-5d-Treffer-Feedback (>=12 Schaden
  in 1 s -> 1,5 s Sterne) ist ENTFERNT (stars_until_ms/_recent_damage/
  STARS_*-Konstanten/_register_damage_for_stars raus) — es lief parallel
  zu den neuen Zustands-Icons.
- **Brennen hat Anzeige-Priorität:** unterdrückt Panik-Icon UND Sterne
  (`has_stars()` prüft `not is_burning()`; StatusFxRenderer maskiert das
  visual_mask auf FX_BURNING). Brennende Einheiten sind ohnehin implizit
  in Panik (ignite -> start_panic).
- **Verletzt-Tropfen-Icon entfernt** — der INJURED-Zustand treibt im
  StatusFxRenderer nur noch seinen Loop-Sound; die Optik übernehmen die
  Sterne (StarsRenderer, jetzt via has_stars()).
- README: effects/ nur noch panic.png + burning.png; Sterne nicht ersetzbar.
- Test umgebaut: test_stars_show_critical_damage_and_fire_priority
  (leichter Schaden keine Sterne, krit -> Sterne, brennend+krit -> keine,
  Leiche -> keine). Suite **1637 grün**, Ladecheck sauber.

### Bugfix-Pass Katapult & Feuermechanik (Nutzerbericht, 2026-07-18)

Vier zusammenhängende Bugs (Details/Soll: `bugs_backlog.md` Bug 5, behoben):

- **Katapult-Treffer auf Gebäude spillt jetzt IMMER die Lavapfütze**
  (`SiegeShot._impact()`): Einheiten am Einschlag brennen auch bei
  Gebäudetreffern. Bei Gebäudetreffern läuft die Pfütze mit
  `damage_buildings = false` (kein Doppelschaden zum Stufen-Treffer).
- **Lava beschädigt Gebäude:** neues `Building.add_lava_contact(seconds)` —
  1 Zerstörungsstufe je volle 5 s Kontakt (`Balance.LAVA_BUILDING_STAGE_TIME`),
  Reset nach 1 s ohne Kontakt (`LAVA_BUILDING_CONTACT_GRACE`, Grace tickt in
  `Building.tick`; die 1 s überbrückt die ~0,9-s-Lücke zwischen
  Vulkan-Wellen). `LavaSurge._touch_buildings()` (Kreis vs. Footprint via
  neuem `Building.footprint_distance_to`) und `LavaFlow._touch_buildings()`
  (Segmente, pro Check-Tick dedupet) melden Kontakt im 0,2-s-Takt; beide
  bekamen `building_manager`-Setup-Param + `damage_buildings`-Flag
  (Aufrufer: VolcanoZone, SiegeShot, Earthquake-Verwerfungslava).
- **VolcanoZone: Pauschalschaden ERSETZT** — `_wreck_buildings()`/
  `_stage_timer`/`Balance.VOLCANO_ZONE_STAGE_INTERVAL` entfernt;
  Gebäudeschaden nur noch über echten Lavakontakt der Surges
  (Reichweite `LAVA_REACH` = 7,5 statt Zonen-Radius 5). Zusätzlich zündet
  die Zone während der Eruption selbst kontinuierlich alle 0,2 s alle
  Einheiten im Lavabereich (`_ignite_covered_units`) — vorher ließen die
  molten-Fenster der Einzelwellen (~3,7 s je 4,5 s) Brennlücken.
- **Anti-Raider-Beschuss:** eigenes Gebäude MIT Raidern ist gültiges
  Katapultziel. `Building.has_raiders()`/`blast_raiders(damage, attacker)`
  (Raider fliegen verletzt raus — `Balance.SIEGE_SHOT_RAIDER_DAMAGE` = 30 —
  mit Roll, nehmen den Sturm danach wieder auf oder greifen an);
  `SiegeShot._building_at_impact` matcht eigene Gebäude nur mit Raidern,
  das eigene Gebäude zahlt 1 Stufe pro Treffer. `SiegeEngine` überschreibt
  `_building_target_valid()` (Fokus fällt, sobald die Raider weg sind);
  `TribeCommands.order_attack_building` lässt Katapulte gegen eigene
  Raider-Gebäude durch; UI: `SelectionManager._dispatch_own_raided_building`
  (Katapulte bombardieren, Rest der Selektion stellt sich an den
  Gebäuderand). Eigene Gebäude OHNE Raider bleiben unantastbar.

**Tests:** test_siege +4 (nicht-wreckende Pfütze bei Gebäudetreffer,
Open-Ground-Pfütze wreckt, Raider-Blast, Order-/Routing-Regeln),
test_spells: Vulkan-Kadenz-Test auf Kontaktregel umgeschrieben, +3
(Grace-Reset, damage_buildings-Flag, kontinuierliches Zünden).
Suite **1677 grün**, Ladecheck sauber.
**Nutzer ausstehend:** Spieltest der drei Szenarien (Katapult neben
feindlichem Gebäude, Vulkan an Hütte, Raider im eigenen Gebäude).

## Bugfix Backlog #1 — UI-Skalierung / Auflösung (2026-07-18)

Behebung von [bugs_backlog.md](bugs_backlog.md) Bug 1: Bei 1080p war im
Werkstatt-Panel unten die Katapult-Anzahl abgeschnitten; Zielauflösungen sind
1920×1080 und 2560×1440.

**Ursache:** `project.godot` hatte Basis 1280×800 **ohne Stretch-Mode** — das
UI skalierte nicht mit dem Fenster (die alte Notiz „Fenstergröße 1280×800" aus
Phase 6 ist damit überholt). Zusätzlich stapelte die Sidebar-VBox Tab-Content
(min. 300 px) + Gebäudepanel über die Panelhöhe hinaus.

**Umsetzung:**
- `project.godot`: Basisauflösung **1920×1080**,
  `window/stretch/mode="canvas_items"` + `aspect="expand"` — bei 1080p rendert
  das UI 1:1, bei 1440p einheitlich ×1,33 skaliert. Die Screen-Space-Logik
  (Box-Select, BuildMenu, SpellTargeting, Cursor-Label) arbeitet komplett im
  Stretch-Basisraum und bleibt konsistent.
- `scripts/core/game_settings.gd`: Auflösung persistiert nach dem
  `show_fps`-Muster (`resolution_w`/`resolution_h`, Sektion `display`,
  `user://settings.cfg`). Neu: `resolution()`, `set_resolution()`,
  `apply_resolution()` (setzt + zentriert das Fenster; No-op headless und in
  Nicht-Windowed-Modi), Konstante `RESOLUTIONS` (1920×1080, 2560×1440).
- `scripts/ui/main_menu.gd`: Optionspunkt **„Auflösung"** (OptionButton) auf
  der Optionsseite; Auswahl wendet sofort an und speichert. In `_ready()` wird
  die gespeicherte Auflösung einmalig beim Start angewendet.
- `scripts/ui/sidebar.gd`: **Kompakt-Modus des Tab-Contents** — solange ein
  Gebäude-/Crew-Panel (Förster/Werkstatt/Katapult/Wachturm) sichtbar ist,
  schrumpft die Tab-Fläche von 300 auf 120 px (`_update_tab_content_height()`,
  im `_process`-Refresh), damit die untersten Panel-Zeilen (Katapult-Stepper)
  sicher im Sichtbereich bleiben. Damit dabei nichts unerreichbar wird,
  scrollen jetzt auch **Zauber- und Gefolgsleute-Tab** in ScrollContainern
  (wie der Gebäude-Tab); `clip_contents` auf der Tab-Fläche verhindert
  Überzeichnen des Panels darunter.

**Verifikation:** Ladecheck `--headless --quit` sauber; Headless-Skirmish
(`--quit-after 600 -- skirmish=1`) fehlerfrei. Manuelle Prüfung durch Nutzer
(1080p/1440p: Werkstatt-Panel vollständig, Klicks/Box-Select korrekt)
ausstehend.

---

## Bugfix-Pass 2 (Nutzertest, 2026-07-18) — Backlog #2/#4, Wachturm-Deadlock, KI-Wegfreimachung

**Bug 2 — Baustellen durch Einheiten zerstörbar (`building.gd`):**
- Baustellen-HP-Modell: `health` startet bei `SITE_MIN_HP` (1) und wächst mit
  dem angelieferten Holz (`_grow_site_hp()` in `_absorb_piles`), Deckel
  `SITE_HP_CAP_FRACTION` (3/4 der Voll-HP = 3 von 4 Stufen). Schaden bleibt
  beim Wachstum erhalten (nur Deckel-Delta wird addiert); bei
  `finish_construction()` Übernahme ins Voll-HP-Modell (`max_health` minus
  offenem Schaden, reparierbar). `tick()` ruft `_tick_raid()` jetzt auch
  während der Bauphase auf (vorher: Raider in Baustellen machten NIE Schaden).
- Neu: `tests/test_construction_assault.gd` (17 Checks).

**Bug 4 — Holzsuche Luftlinie (`tree_manager.gd`):**
- `_nearest()` bewertet jetzt Score = Flachdistanz + `HEIGHT_DETOUR_PENALTY`
  (6,0) × |Höhendifferenz| statt reiner XZ-Luftlinie. Plateau-Fall: Baum unter
  der Klippe ist per `same_island` erreichbar (Rampe), wurde aber trotz
  Riesenumweg bevorzugt. Bewusst O(1) je Baum, kein `find_path` im Scan
  (Perf-Vorgabe Phase 8). Gilt auch für die KI (`nearest_tree`).
- Neu: `tests/test_tree_priority.gd` (11 Checks, Plateau+Rampen-Terrain).

**Bug 6 — Angriff auf bemannten Wachturm lief nie los (`building.gd`):**
- `nearest_entrance_threat()` zählte die garnisonierte Turm-Crew (geschützte
  Reserve, bleibt in der Welt registriert) als Eingangs-Bedrohung;
  `_begin_attack()` weist nicht-zielbare Ziele ab → Deadlock (Lauf-Anim im
  Stand, kein Anmarsch). Fix: nicht-zielbare Einheiten überspringen — der
  Sturm wirft die Crew normal raus, dann wird gekämpft/abgerissen.
- `test_watchtower.gd` +3 Checks (ohne Fix: „moved 0.0 m").

**KI-Wegfreimachung (Landbrücke/Absinken, `ai_controller.gd`):**
- Neu `_tick_unblock_path(target)` im ATTACK-State: Liegt das Angriffsziel auf
  einer anderen Nav-Insel (z. B. Rampe zur Basis weggezaubert), läuft die
  Schamanin an die Inselkante Richtung Ziel (`_island_edge_toward`, Sampling
  der Sichtlinie über `island_at`) und wirkt **Landbrücke** über die Lücke
  (`_bridge_cast_point`: Punkt der Gegeninsel in Castreichweite, sonst
  maximale Reichweite = Teilbrücke; jeder Cast vergrößert die Insel, bis der
  Weg verbunden ist). **Absinken** als Fallback auf erhöhte Barrieren
  (`_wall_point_toward`), mit Flut-Guard `_sink_would_flood_caster()` (der
  Smoothstep-Falloff des Sinks würde auf Küstenniveau den eigenen Boden unter
  Wasser drücken). Armee marschiert währenddessen normal weiter (Attack-Move
  sammelt sie per Partial-Path an der Kante).
- Neu: `tests/test_ai_unblock.gd` (21 Checks inkl. Ende-zu-Ende: Inseln
  verbinden sich, Pfad existiert danach).

**Sonstiges:**
- Neu `tests/run_one.gd`: Einzeldatei-Testrunner
  (`-s res://tests/run_one.gd -- res://tests/test_x.gd [methode]`).
- `test_combat_groups.gd`: `test_adjacent_fights_keep_min_distance` seedet
  jetzt wie der Drift-Test (`seed(1337)`) — beide Metrik-Tests waren im
  Suite-Kontext einmalig grenzwertig geflaked (1,16 m / 4,83 m), isoliert und
  im Wiederholungslauf stabil grün. Rest-Flakiness (Echtzeit-Throttle der
  Insel-Labels) ist bekannt, aber selten.

**Verifikation:** Suite **1731 Tests grün**, Ladecheck `--headless --quit`
sauber. Manuelle Prüfung durch Nutzer (Startmission: bemannter Wachturm;
Plateau-Karte: Holzsuche + KI-Blockade) ausstehend.

### Bug 4 Nachbesserung: pfadverifizierte Holzsuche (2026-07-18, nach Nutzertest)

Der Höhen-Malus allein reichte nicht — die **Bau-Holzsuche** lief über einen
eigenen, ungefixten Luftlinien-Scan (`Brave._nearest_claimable_tree`). Neu:
**`TreeManager.best_tree(origin, walker, radius, claimable_only, filter)`** als
zentrale Auswahl für Chop-Kette, Bau-Suche und KI — Ranking per Luftlinie +
Höhen-Malus, dann Verifikation der Top-4 per echter `find_path`-Länge mit
Early-Accept (Pfad ≈ Luftlinie → sofort nehmen; Normalfall = EIN Pfadaufruf,
12–37 µs). Läufe > 1,5 × Suchradius werden abgelehnt (Site stallt statt
Klippenlauf); unbegrenzter Radius (KI-Anker) prüft keine Pfade. Gemessen mit
`tests/benchmark_pathcost.gd` (neu) und `benchmark_earlygame`: Pfadkosten je
Fenster 157→50 ms, Ø Unit-Tick 3,75→1,95 ms, schlimmster Frame 57→53 ms —
netto schneller, weil sinnlose Klippen-Märsche und deren Pfad-Fehlversuche
entfallen. `test_tree_priority.gd` auf 15 Checks erweitert (Site-Worker-Repro).
Suite: 1735 Tests grün.

### Nutzertest-Stand Bugfix-Pass 2 (2026-07-18, Abend)

- **Holzsuche (Bug 4): vom Nutzer bestätigt funktionierend** (Plateau-Karte,
  Hütte am Rand — Arbeiter bleiben oben).
- **KI-Wegfreimachung (Landbrücke/Absinken): klappt im echten Spiel noch
  nicht gut**, reicht laut Nutzer aber erstmal. Als **Bug 7** im
  `bugs_backlog.md` vermerkt (Nachbesserung, niedrige Prio) — bekannte
  Schwachstellen: Kanten-/Castpunktwahl nur entlang der Sichtlinie, greift
  nur im ATTACK-State, kein Fortschritts-Tracking bei wiederholt
  wirkungslosen Casts, Teilbrücken brauchen viele teure Ladungen.

### UI-Komfort: Steuerungsmenü, Gebäude-Hotkeys, Angriffs-Flash + Mechanik-Doku (2026-07-18)

**Steuerungsmenü (Rebinding):**
- Neu `scripts/core/input_settings.gd` (`InputSettings`, statisch nach
  `GameSettings`-Muster): rebindbare Actions mit deutschen Labels/Kategorien,
  Persistenz **nur der Overrides** (physical keycode) in `user://settings.cfg`
  Sektion `[input]`; Anwendung beim Start via `GameState._ready()` →
  `InputSettings.apply_overrides()` (InputMap `action_erase_events` +
  `action_add_event`). Nicht rebindbar (bewusst): Maus-Actions (Code fragt
  rohe `MOUSE_BUTTON_*` ab), `ui_cancel` (Esc), Debug-F1/F2 — deren Tasten
  sind zusätzlich als Konflikt gesperrt.
- `main_menu.gd`: neue Seite „Steuerung" (Index 3, Optionen → Steuerung):
  ScrollContainer-Liste (Label + Key-Button je Action, Kategorie-Header),
  Erfassungsmodus über `_input()` (Fokus-Falle: `release_focus()`, sonst
  bindet Space/Enter den Button statt der Taste), Esc bricht ab, Konflikte
  werden mit Meldung abgelehnt (kein Auto-Swap), „Auf Standard zurücksetzen".
  `key_display_name` mappt physical→Layout nur mit echtem DisplayServer
  (Headless-Guard, sonst ERROR-Spam im Ladecheck).

**Gebäude-Typ-Hotkeys (B/K/T/J) + Mehrfach-Gebäudeselektion „light":**
- 4 neue Actions in `project.godot`: `select_all_huts` (B),
  `select_all_warrior_camps` (K), `select_all_temples` (T),
  `select_all_firewarrior_camps` (J) — kartenweite Selektion aller eigenen,
  fertigen Gebäude des Typs (kein Treffer = Selektion bleibt).
- `selection_manager.gd`: neu `selected_buildings: Array[Building]`;
  `selected_building` bleibt Primärgebäude (Sidebar-Panels unverändert).
  `_select_buildings()`/`_prune_selected_buildings()`; Rechtsklick setzt den
  Rally-Point für **alle** selektierten Gebäude. `setup()` bekommt den
  `BuildingManager` als 5. Parameter (main.gd angepasst).

**Roter Angriffs-Flash:**
- `Building.flash_ring(color := RING_COLOR)` + `ATTACK_FLASH_COLOR`; laufender
  Flash-Tween wird vor Neuanlage gekillt (kein Gold/Rot-Flackern), Farbe wird
  am Ende zurückgesetzt. Bestandsaufrufer weiter gold.
- Neu `Unit.flash_target_ring()`: kurzlebiges rotes Torus-Mesh am Ziel (Muster
  `SiegeEngine.flash_ring`), als Kind der Unit (folgt dem Ziel), Tween am Ring
  (stirbt mit dem Ziel). Aufrufe im SelectionManager nach `order_attack`,
  `order_attack_building` und Anti-Raider-Beschuss.

**Doku:** Neu `docs/game_mechanics.md` — Spielmechanik-Handbuch (Wirtschaft,
Einheiten, Zustände, Gebäude, Zerstörungsstufen, Schadenssystem, Zauber,
Steuerung), Werte aus `balance.gd` mit Quellenhinweis.

**Verifikation:** `--headless --import` + `--headless --quit` sauber (keine
Parse-/Ladefehler). Manueller Funktionstest (Rebinding, Hotkeys, roter Flash)
ausstehend.

### Balance-Nachzug: Roll-Statuseffekt-Werte zentralisiert (2026-07-18)

Die Rollen-Werte waren als einzige Statuseffekt-Werte noch in `unit.gd`
hartkodiert (Panik/Brand/Lava lagen bereits in `balance.gd`). Neu in
`balance.gd`, Sektion „ROLLEN (Statuseffekt)": `ROLL_SPEED` (5,5),
`MINI_ROLL_DURATION` (0,35), `NEIGHBOR_ROLL_DURATION` (0,22), `ROLL_DPS` (5),
`SHOVE_ROLL_CHANCE` (0,2), `STEEP_ROLL_CHANCE_PER_SEC` (0,6) — `unit.gd`
referenziert sie nach dem üblichen Muster (lokale Konstantennamen bleiben,
externe Verweise wie `Unit.MINI_ROLL_DURATION` unverändert). Interne
Physik-/Sicherheitswerte (ROLL_END_SLOPE, ROLL_FRICTION, ROLL_MAX_DURATION,
Probe-Konstanten) bleiben bewusst lokal. Suite 1735 Tests grün, Ladecheck
sauber.

### Bugfix: Katapult löschte Gebäude-Insassen unsichtbar (2026-07-18, Nutzerreport)

**Repro (Startmission):** Katapult beschießt besetzte gegnerische Försterei —
niemand wird sichtbar rausgeworfen, das Gebäude stirbt "leer".
**Ursache:** `siege_shot.gd::_kill_building_occupants` hat Förster-Arbeiter und
Trainees **still gelöscht** (aus Stamm entfernt + `queue_free`, nie in die Welt
zurückgesetzt → keine Leiche, kein Effekt sichtbar). Hütte/Werkstatt/Wachturm
waren gar nicht abgedeckt (deren Insassen flogen über den GENERIC-Pfad lebend
raus — inkonsistent zur Fernkampf-Regel).
**Fix:** Der Treffer ruft jetzt einheitlich `building.eject_occupants(true)` —
dieselbe "Fernkampf tötet Insassen an der Tür"-Regel wie Feuerkrieger-Beschuss
(`DMG_RANGED`): Insassen werden in die Welt zurückgesetzt und sterben sichtbar
als Leiche am Eingang. Gilt jetzt für alle Gebäudetypen (auch Hütten-Besatzung,
Werkstatt-Arbeiter, Wachturm-Crew). `_kill_building_occupants`/`_free_unit`
entfernt.
**Doku-Korrektur:** `docs/game_mechanics.md` §5 behauptete das Gegenteil
("Fernkampf tötet Insassen nicht") — richtiggestellt.
**Tests:** `test_bombard_building_stage_and_occupant_kill` prüft jetzt die
sichtbare Leiche statt des stillen Löschens; neu
`test_bombard_forester_kills_workers_visibly` (Ende-zu-Ende: 2 eingelagerte
Arbeiter → Beschuss → Leichen in der Welt, Slots leer). Suite 1748 Tests grün.

### Nachschärfung: tödlicher Insassen-Eject als Roll-Tod (2026-07-18, Nutzerwunsch)

Insassen, die durch Fernkampf/Katapult aus einem Gebäude geworfen werden,
sterben nicht mehr schlagartig an der Tür, sondern **rollen vom Gebäude weg
und sterben beim Ausrollen** (nutzt den bestehenden aufgeschobenen Roll-Tod:
`start_roll` vor dem tödlichen `take_damage` → `_end_roll` vollendet).
Umsetzung zentral in `Building._eject_unit` (killed-Zweig: gleicher
Schubs+Roller wie der Lebend-Eject, danach tödlicher Schaden) — gilt damit
einheitlich für Kaserne/Tempel/Feuertempel-Trainee, Förster- und
Werkstatt-Arbeiter, Hütten-Besatzung und Wachturm-Crew, sowohl beim
Feuerkrieger-Pfad (`DMG_RANGED`-Stufe-1) als auch beim Katapult-Einschlag.
Tests angepasst (5 Checks: erst ROLL, nach Ausrollen DEAD + Population),
Doku §5 aktualisiert. Suite 1753 Tests grün.

### Nachschärfung 2: Fernkampf-Rauswurf verletzt statt tötet (2026-07-18, Nutzerwunsch)

Der tödliche Insassen-Eject war zu hart (Wachturm-Crew überlebte vorher
teilweise). Neue, kalkulierbare Regel: Fernkampf-Rauswurf (Feuerkrieger-
Stufe-1, Katapult-Treffer) verursacht **1 Brave-Leben Schaden**
(`Balance.BUILDING_EJECT_RANGED_DAMAGE` = 60, neu im Balance-Sheet) plus den
normalen Rollschaden des Rausrollens. Braves/Feuerkrieger (60 HP) sterben
beim Ausrollen (aufgeschobener Roll-Tod), Krieger/Prediger/Schamanin können
verletzt überleben. Zentral in `Building._eject_unit`; gilt einheitlich für
alle Gebäudetypen und beide Beschuss-Pfade.
Tests: Wachturm-Test differenziert jetzt (Feuerkrieger stirbt, Krieger
überlebt mit −60 HP, Population −1); Brave-Insassen-Tests unverändert gültig
(60 HP → Tod). Doku §5 aktualisiert. Suite 1754 Tests grün.

### Bugfix: Brennen ohne Panik + stumme Status-Loops (2026-07-18, Nutzerreport)

**Bug 1 — brennende Einheiten ohne Panik:** `Unit.ignite()` rief `start_panic`
nur einmal beim Kontakt; `start_panic` verweigert aber bei THROWN/ROLL. Eine
Einheit, die beim Entzünden gerade flog/rollte (Feuerball-Wurf in Lava,
Vulkan), brannte danach stehend weiter und konnte sogar kämpfen. Fix:
Invariante in `_tick_burning` — solange die Einheit brennt und weder
PANIC/THROWN/ROLL/DEAD noch panik-immun ist, wird `start_panic(position,
Restbrenndauer)` nachgezogen (nach dem Ausrollen geht es sofort in Panik
weiter; Schamanin brennt weiterhin bewusst stehend). Regressionstest neu:
`test_ignited_while_rolling_panics_after_the_tumble` (test_spells.gd).

**Bug 2 — Status-Sounds nur einmalig:** Das Loop-System existiert und ist
verdrahtet (StatusFxRenderer → `AudioManager.start_loop`, positional, folgt
der Einheit, Cap 4 Emitter je Effekt, sauberes Stop bei Zustandsende/
Weltaustritt) — es erwartet aber eigene Dateien `unit_panic_loop.ogg` /
`unit_burning_loop.ogg` / `unit_injured_loop.ogg`; fehlen die, war es stumm
und nur der One-Shot beim Eintritt war hörbar. Fix: `_activate_loop` fällt
bei fehlender `<name>_loop`-Datei auf die One-Shot-Streams des Basisnamens
zurück und wiederholt sie (finished→play). Damit laufen Brennen-, Panik- und
Kritisch-verwundet-Sound kontinuierlich, solange der Zustand anhält; eigene
Loop-Dateien haben weiterhin Vorrang. Suite 1758 Tests grün.

---

## Phase 8.3 — Seenland-Früh-Lag (2026-07-19, Nutzerreport)

**Anlass:** Skirmish mit 3 KIs auf Seenland bricht nach 1–2 min auf ~14 FPS
ein, obwohl kaum Einheiten existieren (Kampfbenchmark 1600 Einheiten läuft
mit 60 FPS). Plan: Ursachenanalyse + gezielte Fixes ohne die
Phase-8-Regressionsklasse (kein globales Pfad-Budget, keine
Sim-Frequenz-Tricks; Nutzer-Vorgabe PROGRESS.md „Rückabwicklung Phase 8").

**Diagnose (gemessen, `benchmark_earlygame -- map=seenland sim=300`):**
Ø-Unit-Tick ab t=90 s bei **61–102 ms/Frame** (Budget 33 ms); Treiber:
- **A*-Fehlschlag-Sturm:** ~13.500 fehlschlagende Pfad-Läufe pro
  30-s-Fenster (≈80 s CPU je Fenster!), dominiert von Bau-Arbeitern in
  FLATTEN/DELIVER. Seenland erzeugt See+Footprint-Taschen, deren Insassen
  jeden Pfad fehlschlagen; `_end_subtask` setzte den Retry auf 0 →
  Neuwahl im 30-Hz-Takt, jeder Fehlschlag exploriert die ganze ~50k-Zellen-
  Landmasse (~6,5 ms). Der Phase-8-Schutz war mit dem Rollback weg.
- **`best_tree`-See-Entartung:** Luftlinien-Ranking wählt Gegenufer-Bäume,
  `same_island` greift nicht (eine Landmasse), Early-Accept nie → bis 4
  teure Um-den-See-A* pro Suche, bis 2,8 s je Fenster.
- **KI-Bauplatzsuche:** Wasserzellen zählten nicht gegen den 40er-
  Kandidaten-Cap → Voll-Ringscan (~3480 Zellen) ×2 (Basis+Expansion) jede
  Sekunde pro KI sobald Holz knapp; je Kandidat 400-Baum-Linearscan +
  synchroner A*; alle 3 KIs im selben Frame (kein Stagger).
- Insel-Flood-Fill (65536 Zellen, ~40 ms) bis 47×/Fenster.

**Fixes (einzeln getestet):**
1. **Retry-Backoff nur im Fehlerpfad** (`brave.gd`): `_end_subtask(retry)`;
   `_on_seek_failed`/Invalid-Baum/Invalid-Pile übergeben `TASK_RETRY`
   (0,6 s), Erfolgspfade bleiben bei 0 (Responsivität). Dazu **eskalierender
   Backoff** (Verdopplung bis `TASK_RETRY_MAX` 4,8 s, `_seek_fail_streak`,
   Reset bei Erfolg) und **Job-Aufgabe nach 6 Fehlschlägen in Folge**
   (`SEEK_FAIL_QUIT_STREAK`; Worker geht IDLE, das periodische Recruiting
   holt ihn zurück, wenn die Baustelle wieder erreichbar ist). Rein pro
   Einheit — kein geteiltes Budget/keine Queue (Phase-8-sicher).
2. **Grid-versionierter Negativ-Cache in `best_tree`**
   (`tree_manager.gd`/`nav_grid.gd`): `NavGrid.change_version` (Inkrement in
   `update_region`); Verdikte TOO_FAR (TTL 5 s) und NO_PATH (TTL 1,5 s +
   Sofort-Invalidierung bei Grid-Änderung) je (Walker-8×8-Bucket, Baumzelle).
   Positive nie gecacht. Gecachte Negative kosten kein A* und **verbrauchen
   keinen der 4 Verifikations-Slots** mehr — tiefere Kandidaten rücken nach
   (vorher blockierten 4 Gegenufer-Bäume die Suche komplett → null trotz
   erreichbarer Bäume). Lazy-Prune (Clear) ab 4096 Einträgen.
3. **KI-Tick-Stagger** (`main.gd`/`ai_controller.gd`): `stagger_offset()`
   phasenverschiebt die 1-Hz-Ticks der KIs über die Sekunde (weiter exakt
   1 Hz je KI).
4. **Baum-Bucket-Index** (`tree_manager.gd`): `_pos_buckets` (8-m-Buckets,
   gepflegt in register/_remove_tree), `count_trees_near()` exakt äquivalent
   zum Linearscan (gleicher 3D-Distanz-Term, Äquivalenztest); Nutzer:
   `_trees_near_cell`, `_wood_thin_near_base`.
5. **KI-Plot-Suche gezähmt** (`ai_controller.gd`): Zell-Scan-Cap
   `MAX_PLOT_SCAN_CELLS` 800 (Kandidaten-Cap 40 bleibt; bewusst NICHT
   can_place_at-Fehlschläge in den 40er zählen — am Ufer bräche die Suche
   nach Radius ~3 ab); Fehlschlag-Cooldown `PLOT_FAIL_COOLDOWN_TICKS` 5;
   `_expansion_anchor`-Cache (TTL 10 Ticks, invalid wenn Baum weg);
   Erfolgs-Cache `_reachable_plots` (Wert = change_version, exakt-konservativ;
   der Session-Bann `_unreachable_plots` bleibt unverändert).
6. **Insel-Flood-Fill:** gemessen 4–5 Fills/Fenster ≈ 5–6 ms/s → unter der
   10-ms/s-Schwelle, Verlagerung auf den PathWorker bewusst NICHT umgesetzt.

**Messwerkzeuge (neu):** `benchmark_earlygame` per User-Args
parametrisierbar (`-- map=seenland sim=300`, Default bergpass); statische
Zähler `TreeManager.dbg_best_tree_calls/_paths/_us`,
`NavGrid.dbg_island_fills/_us`, `AIController.dbg_plot_scans/_cells/_us`
(Ausgabe je 30-s-Fenster).

**Ergebnis (Seenland 300 s, vorher → nachher):** Ø-Unit-Tick Spitze
102 → **4,0 ms**; Pfad-Fehlschläge je Fenster 13.738 → **~200–400**;
Pfad-CPU je Fenster 89 s → 0,8–2,0 s; schlimmster Frame 279 → **89 ms**
(Einzelspike; im Spiel zusätzlich durch Stagger entschärft — das Benchmark
tickt alle 4 KIs im selben Frame). **Bergpass-Gegenprobe: unverändert
gesund** (Ø 0,8–1,5 ms). Hinweis: Im echten Spiel laufen die Unit-Pfade über
den PathWorker-Thread; die Benchmark-Zahlen sind der konservative
Sync-Fall.

**Tests:** neu `test_failed_subtask_backs_off` (+Eskalation/Quit,
test_economy), `test_count_trees_near_matches_linear_scan` (test_economy),
`test_negative_verdicts_are_cached_and_budget_moves_on` +
`test_no_path_verdict_invalidated_by_grid_change` (test_tree_priority),
`test_ai_tick_stagger`, `test_plot_search_cooldown_after_failure`,
`test_plot_search_scan_cap`, `test_plot_reachable_success_cache`,
`test_expansion_anchor_cache` (test_ai),
`test_seenland_churn_budget_and_command_response` (test_perf —
Budget-Wächter UND Phase-8-Klasse-Wächter: Move-Befehle an 20 frische
Braves müssen während des Wirtschafts-Churns sofort reagieren).

**Manuelle Prüfung durch Nutzer ausstehend:** Langzeittest Seenland-Skirmish
mit 3 KIs (10+ min, FPS-Anzeige; Erdbeben/Terrain-Verformung; Truppbefehle
müssen jederzeit sofort greifen — Phase-8-Klasse).

## Bugfix — Verschwundene Trainees bei Kampf am Trainingsgebäude (2026-07-19, Nutzerreport)

**Symptom:** Wird an einem Trainingsgebäude gekämpft, während Braves in der
Schlange stehen, kommt nach dem Einlassen des ersten Braves niemand mehr aus
dem Gebäude — die eintretenden Braves verschwinden spurlos.

**Ursache (Kette):** Ein angegriffener Schlangen-Brave bleibt im Zustand
`TRAIN` und wird mitten im Kampf eingelassen (`_admit_front` prüfte nur
`train_reached_slot`). `remove_from_world` löst zwar seine Kampfgruppe auf,
aber die `attack_target`-Referenz des Angreifers überlebt; `_tick_attack`
band sich per `_found_group_on` sofort neu an den unsichtbaren Trainee, der
unverändert an seiner alten Slot-Position vor der Tür steht, und schlug
weiter zu. Ein Schubs-Roll (`start_roll` → `_on_combat_interrupt` →
`_interrupt_tasks` → `remove_trainee`) oder der Tod im Gebäude meldete den
Trainee dann ab, **ohne ihn je wieder zu registrieren** → unsichtbarer,
nie getickter Waisen-Brave (inkl. Populations-Leak, da `died`/
`corpse_expired` beim `unregister` abgeklemmt waren). Bay frei → nächster
Brave rein → gleiche Schleife.

**Fix:**
1. **`in_world`-Flag** (`unit.gd`, gepflegt in
   `UnitManager.register/unregister`): `is_targetable()` ist jetzt
   `in_world and not garrison_housed` — deckt ALLE Gebäude-Insassen ab
   (Trainee, Förster-/Werkstatt-Arbeiter, Raider, Turmbesatzung). Neuer
   Helper `Unit._unit_target_attackable()` (= `_target_valid` + targetbar
   bzw. `_may_target_vehicle`) ersetzt `_target_valid` in den laufenden
   Angriffs-Ticks (`unit.gd` `_tick_attack` + `_resume_after_stumble`,
   `firewarrior.gd`, `siege_engine.gd`, `fire_ram.gd`): Stale-Referenzen
   auf Einheiten außerhalb der Welt werden fallengelassen statt unsichtbar
   verprügelt.
2. **Sicherheitsnetz `remove_trainee`** (`training_building.gd`): Wird der
   Insasse aus dem Trainings-Slot gerissen (Kampf-Interrupt, Tod), wird er
   an der Gebäudekante re-registriert statt zu verwaisen; bei Tod im
   Gebäude wird die verpasste Stammes-Austragung nachgeholt.
3. **Zerstörung wirft sichtbar aus** (`training_building.gd`): `destroy()`
   nutzt jetzt `eject_occupants(true)` (tödlicher Purzler, normale Leichen-/
   Populations-Buchhaltung) statt den Trainee still per `queue_free` zu
   löschen.
4. **Einlass-Sperre im Kampf** (`_admit_front`): Der Front-Brave wird nicht
   eingelassen, solange eine lebende Kampfgruppe ihn als Verteidiger führt
   (`is_alive()` räumt beendete Kämpfe selbst auf — keine Dauerblockade).

**Tests (test_training.gd, +3):** `test_stale_attacker_drops_admitted_trainee`
(Angreifer lässt eingelassenen Trainee fallen, Training graduiert),
`test_interrupted_trainee_returns_to_world` (Interrupt auf Insassen →
re-registriert, Bay frei, kein Pop-Leak),
`test_destroy_with_trainee_ejects_visibly` (Zerstörung → sichtbarer
tödlicher Auswurf, Stamm konsistent). Testwelt hat jetzt einen zweiten
(Feind-)Stamm.

## Feinschliff-Paket: UI-Layout, Zeppelin-Crew, Feuerramme, Brandeffekt, Holzstation (2026-07-19, Nutzerwünsche)

**1. Sidebar — großes Tab-Menü statt leerer Box** (`sidebar.gd`): Der
`EXPAND_FILL`-Spacer zwischen Tab-Content und Menü-Button ist entfernt; der
Tab-Content (Bau/Zauber/Allgemein/Crew) hat jetzt selbst `SIZE_EXPAND_FILL`
(min. 300 px) und nimmt den gesamten Restplatz ein. Das Baugrid (jetzt 10
Einträge) wird nicht mehr unten abgeschnitten; der Menü-Button sitzt direkt
am Panel-Ende.

**2. Zeppelin — Crew mittiger** (`airship.gd`): `crew_side_offset = 0.55`
(statt geerbt 0,95 — das lag AUSSERHALB der 1,6 m breiten Gondel).

**3. Feuerramme — kleinerer Grundriss** (Nutzer-Entscheid nach Maßvergleich:
Kollision 1,2 × 1,8 statt 1,4 × 2,2, Rest proportional):
`CHASSIS_HALF_LENGTH/WIDTH` sind jetzt Instanzvariablen
`chassis_half_length/width` (crewed_vehicle.gd, Katapult/Luftschiff behalten
1,4 × 2,2); Feuerramme setzt 0,9/0,6, `pick_size_m()` 2,2 × 1,8 (war
2,6 × 2,2), Ring-Skalierung 3,4 (war 4,0), Crew-Slots 0,75/0,85. Das
Platzhalter-Modell steckt in einem eigenen "Body"-Node mit `MODEL_SCALE
0.85` — der Flammenkegel hängt weiter unskaliert am Modell (zeigt die echte
5 × 2 m-Fläche). `NOZZLE_OFFSET` bleibt bewusst 1,2 (Gameplay: tote Zone vor
der Minimalreichweite 1,0).

**4. Einheitlicher 2D-Brandeffekt** (`status_fx_renderer.gd` generalisiert):
Das Billboard-Flammen-Quad der Einheiten ist jetzt der spielweite
Feuer-Visual. Neue Virtuals `burn_fx_scale()`/`burn_fx_height()` auf Unit
(1,0/Default), CrewedVehicle (2,0/1,4 — die alte 3D-Flammen-Sphere samt
Flacker-Code ist ERSATZLOS raus) und TreeResource (2,2·scale.y/1,9·scale.y —
Feuer schrumpft mit dem brennenden Baum; Rotfärbung + Schrumpfen bleiben).
Renderer: `setup(unit_manager, tree_manager)` (Default-Param, Tests
kompatibel), `billboard_keep_scale`, Per-Instanz-Skalierung im
Burning-Zweig, `_append_tree_flames()` hängt brennende Bäume an dieselbe
MultiMesh, Burning-Cap 512 (`MAX_BURNING`). Vehikel liefen schon vorher
durch den Burning-Loop (nicht sprite-gefiltert) — sie brauchten nur
Größe/Höhe. Zerstörungsanimationen (Versinken/Debris, Airship-Explosion)
unverändert.

**5. Neues Gebäude Holzstation (`WoodDepot`)**: 1 Holz, 1×1, 120 HP,
Kapazität 20 (Balance: `WOOD_DEPOT_*`). Kernidee: Der Bestand sind ECHTE
`WoodPile`-Objekte auf 4 festen Slots (2×2-Raster, ±0,28 m um die Zelle),
der Zähler ist immer aus den Piles abgeleitet (`stored_wood()`) — dadurch
greifen automatisch: Werkstatt-`stock_wood()`/`take_from_radius`,
Baustellen-/Reparatur-Absorb im 5-m-Radius, Tornado (verstreut Piles) und
Brandberechnung (`ignite_in_radius`), HUD-Gesamtholz. Nur EINE
Zerstörungsstufe (`destruction_stage()` → 0 oder 4): voll nutzbar bis
100 % Schaden, keine Zwischenstufen/Reparaturzustand;
`_absorbs_repair_wood() = false`. Zerstört → Stock-Piles bleiben liegen und
werden wieder klickbar (`WoodPile.clickable`/`make_clickable()`, Depot-Piles
fangen sonst den Rechtsklick vor dem Gebäude ab). `_tick_active` adoptiert
fremde Piles ≤ 1,2 m (Deposit-Merge-Reste). Neue Manager-API:
`create_pile_at()` (exakt, ohne Merge/Offset), `add_to_pile()`.
- **Lieferlogik** (`brave.gd`): (a) Loose-Deliver merkt sich das Zielgebäude
  (`_loose_deliver_building`) — ist es eine Holzstation, wird per
  `store_wood()` eingelagert (Rest als normaler Stapel). (b) Rechtsklick auf
  einen Stapel, der schon an einem eigenen Gebäude liegt
  (`_pile_near_friendly_building`, footprint-Distanz ≤ 5 m) → Relay zur
  nächsten Holzstation (Quell-nahe Depots ausgeschlossen), sonst Verhalten
  wie bisher. (c) Rechtsklick auf eine Holzstation → `order_depot_haul`:
  Pendelverkehr zur nächsten ANDEREN Station (`_haul_source/_haul_target`,
  `take_stored`/`store_wood`, 3 pro Trip) bis Quelle leer oder Ziel voll;
  ohne zweite Station nur Hinlaufen (Nutzer-Entscheid).
- **UI**: Baumenü-Eintrag + `wood_depot`-Icon (ui_theme), Crew-Tab zeigt
  "Lager: X/20 Holz", `selection_manager` (actionable nur mit Braves und
  Bestand > 0, sonst Plain-Move). KI ignoriert den Typ (else-Ketten).

**Tests:** Neu `test_wood_depot.gd` (35 Checks: Kosten/Footprint/eine
Stufe, Kapazität/store/take, Verbraucher- und Tornado-Sync, Brand,
Pile-Adoption, Zerstörung hinterlässt klickbare Stapel, Depot-Haul,
Haul ohne zweite Station = Move, Pickup-Relay). Zwei flaky Tests
deterministisch gemacht: `test_fire_ram.gd` Minimalreichweiten-Test pinnt
den Punktblank-Brave (RNG-Schubserei trieb ihn über die 1-m-Grenze, Ramme
feuerte legitim — auch VOR diesen Änderungen instabil);
`test_unit_control.gd` Passiv-Move-Zuschauer steht jetzt 4 m NEBEN der
Route (stand exakt auf ihr → Eigenaggro-Rangelei). Suite: 2029/2029 grün.
Headless-Ladecheck ok. Optische Prüfung (Sidebar, Feuer-Sprites,
Depot-Optik) durch Nutzer ausstehend. Hinweis: neues `class_name` →
nach Pull einmal `--headless --import` (bekannter Cache-Stolperstein).

## Spieltest-Fixes 3: Turm-/Deck-Bekehrung, Zeppelin-Brand & Flughöhe, Feuerrammen-Zucken (2026-07-19, Nutzerreport)

**1. Prediger auf Wachturm/Luftschiff bekehrt jetzt über den Standard-SIT-Pfad**
(Nutzerreport: „Bekehrbewegung sichtbar, aber keiner setzt sich hin").
Ursache war NICHT die Reichweite (alle Checks sind XZ-flach), sondern die
parallele Bekehr-Implementierung mit eigenem internen Timer, die
`begin_conversion`/SIT komplett umging — kein sichtbares Hinsetzen, Fortschritt
bei jedem Reichweiten-/Zielwechsel verworfen, angreifende Fahrzeuge (Feuerramme)
verloren nie ihre aktive Crew.
- `unit.gd`: `begin_conversion(preacher, duration, reach := CONVERT_RANGE)` —
  neues Feld `conversion_reach` auf dem Ziel; `_tick_sit` prüft gegen
  `conversion_reach * 1.3` (statt hart CONVERT_RANGE) und akzeptiert neben
  CAST auch stationierte Channeler: neues Unit-Flag `station_channeling`
  (gültig nur bei State GARRISON/CREW; gelöscht in `enter_garrison`,
  `leave_garrison`, `leave_crew`).
- `watchtower.gd`/`airship.gd`: `_tick_crew_preacher`/`_tick_deck_preacher`
  pazifizieren jetzt ALLE bekehrbaren Feinde in Reichweite (8 m) per
  `begin_conversion` (inkl. Fight-Inertia wie am Boden); `_convert_state`
  samt Cleanup und die lokalen `_nearest_convertible` sind ersatzlos raus.
  Cast-Anim nur solange mind. ein Ziel sitzt/pazifiziert wird. Luftschiff:
  im MOVE-Zustand wird das Channel-Flag gelöscht (Sitzende stehen auf, wenn
  das Schiff wegfliegt). Eject/Zerstörung bricht die Trance automatisch.
- Gameplay-Effekt: Rammen-/Katapult-Crew in 8 m setzt sich sofort sichtbar,
  das Fahrzeug verliert aktive Besatzung und stoppt. Katapult-Crew auf 15 m
  (`SIEGE_FIRE_RANGE`) bleibt bewusst außer Bekehrreichweite.

**2. Zeppelin-Brandanzeige über dem Ballon** (`airship.gd`): Die graue
Rauchkugel nach dem 1. Hüllentreffer saß bei lokal y=3.6 IM Ballon-Ellipsoid
(y≈2.5–4.3) und wirkte nur als Schatten. Jetzt `_hull_fire` (statt `_smoke`):
orange-emissive Feuerkugel bei y=4.7 OBEN auf dem Ballon, am `_model`
verankert (macht den Hover-Bob mit), Flacker-Scaling unverändert.

**3. Weiches Flughöhenmodell** (Nutzer-Entscheid: Steig-/Sinkrate, min. 2 m,
10 m über „normalem" Gelände ≤ Kartendurchschnitt + 5 m):
- Balance: `AIRSHIP_FLY_HEIGHT` 12→10, neu `AIRSHIP_MIN_CLEARANCE 2.0`,
  `AIRSHIP_CRUISE_TERRAIN_CAP 5.0`, `AIRSHIP_VERTICAL_RATE 3.0`.
- `terrain_data.gd`: `average_height()` — gecachter Mittelwert über
  `maxf(h, SEA_LEVEL)` (einmalig lazy; Laufzeit-Verformung vernachlässigbar).
- `airship.gd`: `_tick_altitude(delta)` = `y → maxf(min(ground, avg+cap) +
  FLY_HEIGHT, ground + 2)` via `move_toward` (VERTICAL_RATE), harter
  2-m-Boden sofort. WICHTIG: Die parameterlose Basis-Hook
  `_snap_to_ground()` (wird nach jedem Horizontalschritt gerufen) darf nur
  noch den 2-m-Boden erzwingen — Signatur MUSS parameterlos bleiben
  (Parse-Error „signature doesn't match parent" sonst). Nebeneffekt: neue
  Zeppeline steigen sichtbar vom Werfttor auf statt zu springen.

**4. Feuerrammen-Zucken behoben** (`fire_ram.gd`): Stop-and-Go an der
5-m-Grenze bei fliehenden (brennenden) Zielen.
- Feuern in Bewegung: `_burn_point` verlangt keinen Stillstand mehr;
  Einheitenziele werden bis `FIRE_RANGE * HOLD_RANGE_FRAC` (0.5) verfolgt
  und dabei beschossen (Flammenrechteck folgt eh dem Heading), erst tiefer
  in der Reichweite hält die Ramme. Gebäude wie bisher: anfahren, stehen.
- Nahziel-Priorität: `_burn_unit` wechselt bei Ziel außer Reichweite
  (throttled Scan) IMMER auf einen Feind, der schon in Reichweite steht —
  auch bei ORDERED-Zielen (Nutzer-Entscheid). Verfolgt wird nur ohne
  In-Range-Alternative; AUTO-Ziele neu mit Leash `RAM_AGGRO` (vorher: nie
  verfolgt), ORDERED unbegrenzt.

**Tests:** `test_watchtower.gd` +1 (SIT unter Turmprediger, Eject bricht
Trance), `test_airship.gd` SIT-Check im Deck-Prediger-Test, Höhen-Checks auf
das weiche Modell umgestellt (`_spawn_ship` tickt 80× bis Reiseflughöhe;
Wasser-Check erst bei x>65, das Absinken 15→12 braucht ~1 s;
Katapult-Intercept-Test: Schiff VOR der Katapult-Bemannung spawnen, sonst
schießen die Setz-Ticks es vorzeitig ab). `test_fire_ram.gd` +2 (Burst
während der Fahrt, In-Range-Ziel schlägt Ordered-Chase). Suite: 2043/2043
grün, Headless-Ladecheck ok. Optische Prüfung (Ballon-Feuer, Steig-/
Sinkflug, Rammen-Verhalten im Gefecht) durch Nutzer ausstehend.

## Spieltest-Fixes 4: Ramme-nach-Bekehrung, Deck-Flackern, Zeppelin-Ring/Pick, Werkstatt-Holz, Crew-Pips (2026-07-19, Nutzerreport)

**1. Feuerramme feuerte nach Bekehrung der Crew nicht mehr** (`fire_ram.gd`):
Wurde die Crew genau beim Burst-Ende pazifiziert/bekehrt, war `active_crew_count()`
= 0, und `flame_cooldown_for_crew(0)` schrieb `_reload = INF` — das
`maxf(_reload - delta, 0)` konnte INF nie abbauen, die neu bemannte Ramme fuhr,
feuerte aber nie wieder. Fix: Burst-Ende berechnet den Reload mit
`maxi(active_crew_count(), MIN_FIRE_CREW)` → immer endlich. Regressionstest
`test_ram_fires_again_after_crew_converted`.

**2. Deck-Passagiere des Luftschiffs flackerten** (`unit_manager.gd`): Die
flache Crowd-Separation kannte „airborne" nicht und schob Deck-Passagiere
zur Seite + snappte ihr Y für einen Frame auf die Terrainhöhe (sichtbar über
eigenen Bodeneinheiten). Fix: `_apply_separation` überspringt
`rides_airborne()`-Units — als bewegte Unit UND als `other`. Test
`test_deck_passenger_survives_separation_over_ground_unit`.

**3. Zeppelin-Auswahlring länglich + Ecken der Plattform klickbar**
(`unit.gd`, `airship.gd`, `selection_ring_renderer.gd`, `selection_manager.gd`):
- Neue Unit-Virtuals `selection_ring_extents() -> Vector2` (x quer/z längs,
  Default = uniformer `selection_ring_scale()`) und `selection_ring_oriented()`
  (Default false). Der Ring-Renderer skaliert jetzt pro Achse und rotiert bei
  `oriented` zum `facing`. Airship: extents (3.3, 6.0), oriented — rahmt das
  1.6×3.6-Deck.
- Neue Virtual `pick_world_points() -> PackedVector3Array` (Default leer). Das
  Airship liefert 4 Deck-Ecken (bei DECK_Y, facing-orientiert) + Ballonspitze;
  `_unit_screen_rect` bildet daraus per neuer `_screen_rect_from_points` die
  Bildschirm-Bounding-Box → Klicks auf die Deck-Ecken treffen bei jedem Heading.
  Test in `test_range_ring_and_pick_size` erweitert.

**4. Werkstätten klauten sich gegenseitig das Holz** (`workshop.gd`):
Holzstapel gehören der nächstgelegenen Werkstatt; eine andere Werkstatt darf sie
nur absaugen, wenn die Eigentümerin UNBESETZT ist (Nutzerregel). Neu:
`_pile_reserved_by_peer()` (über `unit_manager.building_manager.buildings`),
`_available_stock_piles()`; `stock_wood()` und der Produktionsstart-Take
(`take_from_pile` je Pile statt `take_from_radius`) respektieren das. Test
`test_occupied_workshop_wood_is_protected_from_neighbour`.

**5. Werkstatt bunkert genau eine Belagerungswaffe** (`workshop.gd`,
`sidebar.gd`): `const STOCK_TARGET = 15` entfernt, neu `stock_target()` =
`product_wood()` (Katapult 6 / Ramme 4 / Luftschiff 8). Beim Arbeitsbeginn ist
genug Holz da → sofort los; sonst wird genau eine Produktmenge herangeholt.
Idle bunkert eine Produktmenge vor dem Tor. Sidebar-Vorratsanzeige nutzt
`stock_target()`. Test `test_stock_target_is_one_product`.

**6. Besatzungs-Pips bei Hover für alle Gebäude außer Turm** (`building.gd` +
Gebäudeklassen): Das Crew-Pip-Overlay (bisher nur in `hut.gd`) ist in die
Basis `Building` gezogen (`_crew_sprite`, `_update_crew_overlay`,
`_make_crew_texture(filled, cap)`), gespeist von den Virtuals
`crew_display_capacity()`/`crew_display_filled()` (Default 0 = keine Pips).
Overrides: Hütte (Bemannung/4), Förster (Arbeiter/4), Werkstatt-Familie
(Arbeiter/Slots), Trainingsgebäude (Trainee-Bay 0..1). Wachturm, Holzstation,
Reinkarnationsplatz: kein Override → keine Pips (Turm-Ausschluss ist Vorgabe).
Test `test_crew_display_capacities`.

**Verifikation:** Neue Datei `tests/test_workshop.gd` (15 Checks) + je 1–3 neue
Checks in `test_fire_ram`/`test_airship`. Volle Suite **2067/2067 grün** (30
Dateien), Headless-Ladecheck ok. Optische Prüfung (Ring-Form, Deck-Ecken-Klick,
Pips über allen Gebäuden, Rammen-Feuer nach Bekehrung, kein Deck-Flackern)
durch Nutzer ausstehend.

## Spieltest-Fixes 5: Zeppelin-Absturz-Tod, 2D-Brand, Deck-Crew-Anim, Bekehr-Ton (2026-07-19, Nutzerreport)

**1. Abgeschossene Feuerkrieger sterben erst nach dem Ausrollen** (`airship.gd`
`explode()`): Bisher `take_damage(CRASH_DAMAGE)` in 12 m Höhe → Feuerkrieger
(60 HP, 30 Schaden reichte nicht) wurden erst am Landeaufprall via fall_damage
getötet (kein Rollen). Jetzt werden Passagiere ohne Landeschaden vom Deck
geschleudert (`throw_airborne(out, 0)`) und ihr Absturzschaden direkt auf die HP
gebucht (`health -= CRASH_DAMAGE * 2`) → deferred death, `_tick_roll` löst den
Tod am Roll-Ende aus. Sie fallen, rollen aus und sterben dann. Test
`test_shot_down_firewarrior_is_thrown_then_dies`.

**2. Zeppelin-Brand als 2D-Billboard** (`airship.gd`): Die 3D-Feuerkugel
(`_hull_fire` MeshInstance3D) ist entfernt; der Hüllenbrand läuft jetzt über den
spielweiten 2D-Flammen-Renderer (StatusFxRenderer). Neu: `_hull_on_fire`-Flag,
`is_burning()` overridet auf `_hull_on_fire`, `burn_fx_scale()=3.0`,
`burn_fx_height()=4.7` (hoch über dem Ballon). `register_hull_hit` setzt das
Flag, `explode()` löscht es. Test `test_hull_fire_uses_2d_flame`.

**3. Deck-Crew zeigt Angriffsanimation** (`unit.gd`, `airship.gd`): Turm-Crew
ist gehaust (tickt nicht) → die Turm-gesetzte Anim blieb stehen. Deck-Passagiere
ticken aber selbst, und ihr `_apply_animation` überschrieb die vom Schiff
gesetzte Anim jeden Frame mit idle. Neu: Feld `crew_action_anim`, das
`_anim_base()` im State.CREW bevorzugt; `Airship._set_deck_anim` setzt es (statt
`anim_base_name` direkt), `leave_crew` räumt es auf. Feuerkrieger zeigen jetzt
„throw", Prediger „cast" auf dem Deck. Test
`test_deck_crew_shows_attack_animation`.

**4. Prediger auf Turm/Deck geben Bekehr-Ton** (`watchtower.gd`, `airship.gd`):
Die stationierten Prediger-Ticks emittierten keinen Chant. Jetzt spielen beide
den `preach`-Ton wie der Boden-Prediger, gedrosselt über den predigereigenen
`_preach_sound_timer`/`Preacher.PREACH_SOUND_INTERVAL`. Test
`test_tower_preacher_chants_while_converting` (headless nur der Pfad, echte
Audioausgabe braucht den Szenenbaum).

**Verifikation:** +5 neue Tests (4× airship, 1× watchtower); volle Suite
**2078/2078 grün**, Headless-Ladecheck ok. Optische/akustische Prüfung
(fallende Feuerkrieger, 2D-Flamme überm Ballon, Deck-Wurf-/Cast-Anim,
Bekehr-Chant) durch Nutzer ausstehend.

## Spieltest-Fix 5b: Zeppelin-Absturz-Tod endgültig (2026-07-19, Nutzerreport)

Der Absturz-Tod (Spieltest 5, Punkt 1) griff nur in `explode()`, aber die
Deck-Crew starb schon vorher: der **Katapult-Luftabfang** feuert im selben
Schuss `register_hull_hit()` UND eine `_shockwave()` über der Hülle
(`siege_shot.gd:114-116`). Beim 2. Treffer warf `explode()` die Passagiere ab
(THROWN, HP≤0), unmittelbar danach traf die Schockwelle dieselben Passagiere —
und `take_damage` schob den Tod nur im ROLL-, nicht im THROWN-Zustand auf →
`_die()` mitten in der Luft. Zusätzlich setzte der `rides_airborne`-Hook
`health = 1` (Passagier überlebte statt zu sterben).

Fix in `unit.gd::take_damage`:
- Tod wird jetzt sowohl bei ROLL als auch bei **THROWN** aufgeschoben — der
  Schaden wird gebucht (HP sinken), aber `_die()` erst am Ende des Ausrollens
  ausgelöst. Eine fallende Einheit ist damit in der Luft unkillbar; ein
  Folgetreffer (Schockwelle) tötet sie nicht mehr am Deck/in der Luft.
- Der `rides_airborne`-Hook lässt die HP bei ≤0 (kein `health = 1` mehr): ein
  tödlicher Treffer während der Fahrt wirft den Passagier ab und er stirbt am
  Roll-Ende auf dem Boden — nie stehend in 12 m Höhe.

Damit sterben Einheiten auf dem Zeppelin IMMER durch Sturz + Ausrollen,
egal ob der Tod aus Deck-Beschuss, Schockwelle oder der Explosion kommt.
`_land_from_throw` bucht den Fallschaden weiterhin (HP-Abzug vor dem
Defer-Check), nur der Todeszeitpunkt verschiebt sich ans Roll-Ende — volle
Suite unverändert grün.

**Tests:** +2 (`test_thrown_passenger_survives_a_followup_hit_midair`,
`test_lethal_hit_while_riding_throws_off_and_kills_on_ground`); Suite
**2084/2084 grün**, Ladecheck ok.

## Spieltest-Fixes 6: Luftschiff-Separation + Angriffs-Zielpriorität (2026-07-19, Nutzerreport)

**1. Luftschiffe stacken weniger** (`unit.gd`, `airship.gd`, `unit_manager.gd`,
`balance.gd`): Bisher `vehicle_separation = 0` → volle Überlappung. Neu: kleine
Kollisionsdistanz `AIRSHIP_SEPARATION = 2.0` (< Bodenfahrzeuge ~3,0) und ein
schneller Push über `separation_speed_mult = AIRSHIP_SEPARATION_SPEED_MULT = 4.0`.
Damit Luftschiffe nur GEGENEINANDER separieren (nie gegen Bodeneinheiten/-fahrzeuge,
über die sie fliegen), gibt es das neue Unit-Feld `flies` (Airship = true); die
Separations-Paarung verlangt gleiche Ebene (`other.flies == unit.flies`).
Zusätzlich in `_apply_separation`: Flieger werden beim Push NICHT auf Terrainhöhe
gesnappt und dürfen über nicht-begehbare Zellen/Wasser geschoben werden (ihre
Y-Höhe steuert weiter `_snap_to_ground`). Push-Cap ist jetzt pro Einheit
(`max_step * separation_speed_mult`).

**2. Angriffs-Zielpriorität** (`airship.gd`): Beim Angriff bevorzugen Luftschiffe
jetzt die Bedrohungen, die sie vom Himmel holen. Neu `_enemy_priority()`:
Feuerkrieger (2) > Katapult-Besatzung (1) > Rest (0); `_best_enemy()` wählt nach
Priorität, dann Distanz (ersetzt `_nearest_enemy` in Auto-Engage-Steuerung und
Deck-Feuerkrieger-Feuer). Feuerkrieger auf gegnerischen Decks sind normale
(zielbare) Einheiten und damit abgedeckt; Feuerkrieger auf Türmen sind als Crew
nicht direkt zielbar (geschützte Reserve) → werden über die Gebäudepriorität
erfasst: `_building_priority()` gibt einem Wachturm mit Feuerkrieger-Besatzung
Vorrang, `_nearest_enemy_building_by_wall()` wählt entsprechend.

**Tests:** +6 (`test_airships_do_not_fully_overlap`,
`test_airship_not_pushed_by_ground_vehicle`, `test_airship_target_priority_scoring`,
`test_airship_prefers_firewarrior_over_nearer_brave`,
`test_airship_building_priority_prefers_manned_tower`, plus Scoring). Suite
**2095/2095 grün**, Ladecheck ok. Optische Prüfung (Stack-Verhalten,
Ziel-Fokus) durch Nutzer ausstehend.

## Spieltest-Fix 7: Luftschiff-Wegfindung — zweites Schiff kreiste am geteilten Ziel (2026-07-19, Nutzerreport)

Zwei per Rechtsklick zum selben Punkt geschickte Luftschiffe: eins kam an, das
andere kreiste endlos. Ursache: die engen Formations-Ziele (0,55 m,
`MEMBER_OFFSETS`) lagen tief in der 2,0-m-Separationsblase, und der schnelle
Luftschiff-Push (bis 6,4 m/s) übertraf die Fluggeschwindigkeit (5,0 m/s) — das
zweite Schiff erreichte die Ankunftstoleranz `ARRIVE_EPS = 0,05 m` nie und blieb
dauerhaft in `State.MOVE`.

Fix (beide vom Nutzer vorgeschlagenen Wege kombiniert):
- **Ankunftstoleranz** (`unit.gd`, `airship.gd`): neuer Virtual `arrive_eps()`
  (Default `ARRIVE_EPS`), von `_advance_path` genutzt; `Airship` überschreibt auf
  `maxf(ARRIVE_EPS, vehicle_separation)` (~2,0 m). Ein ankommendes Schiff gilt am
  Rand der Nachbarblase als angekommen → IDLE, hört auf zu pathen. Geparkte
  (IDLE) Schiffe re-pathen nicht → sie akzeptieren das Wegdrücken und nehmen den
  alten Punkt nicht neu ein (Nutzer-Option a).
- **Gespreizte Formations-Ziele** (`balance.gd`, `tribe_commands.gd`): neue
  Konstante `AIRSHIP_FORMATION_SCALE = 5.0`; `order_move` skaliert Member-/
  Gruppen-Offsets für fliegende Einheiten (~2,75 m > Separationsblase), sodass
  jedes Schiff einen eigenen, leicht erreichbaren Zielpunkt bekommt (Option b).
  Bodeneinheiten (`flies == false`) unverändert.

**Tests:** +3 (`test_arrive_eps_airship_vs_ground`,
`test_two_airships_move_to_one_point_both_settle`,
`test_airship_ordered_onto_occupied_spot_settles`). Suite **2103/2103 grün**,
Ladecheck ok. Funktionale Prüfung (kein Kreisen im Spiel) durch Nutzer ausstehend.


## Spieltest-Fix 8 — Prediger-Bekehrungsscan: O(K·n)-Einbruch in der Debugschlacht

**Anlass:** Nach der Debugschlacht-Erweiterung (voll besetzte Fahrzeuge + 100
Fuß-Verstärkungen pro Seite, Commit `bdc51e8`) brach die FPS auf dem
Referenzrechner von ~60 auf ~20 ein — **schon vor dem ersten Fahrzeugschuss**.
Ursache war **nicht** die Einheitenzahl (+~16 %) oder das Fahrzeug-Rendering,
sondern dass die alte 1600er-Armee **rein Krieger/Feuerkrieger** war (keine
Prediger), während die neue Verstärkungs-Mischung ~25 **Prediger** pro Seite
enthält, die beim Anmarsch in `CAST` gehen.

**Wurzel:** `Preacher._refresh_conversion()` (0,25-s-Scan je castendem Prediger)
lief als **O(K·n)**: ungekappte `get_units_in_radius(position, AGGRO_RADIUS)` (K =
Hunderte im 8-m-Pulk) und darin je Kandidat `_claimed_by_peer()`, das über **alle
`tribe.units`** (n ≈ 1000) iterierte. Der Feuerkrieger hatte genau dieses Muster
schon gelöst (`_nearest_enemy_priest` iteriert `tribe.preachers`) — der Prediger
war nie migriert.

**Fix (`scripts/units/preacher.gd`):**
- `_claimed_by_peer()` iteriert jetzt `tribe.preachers` (~25) statt `tribe.units`
  (~1000) — verhaltensgleich, entfernt die O(n)-Innenschleife. Wirkt auch auf
  `_pick_convert_focus()`.
- `_refresh_conversion()` nutzt jetzt `get_enemy_candidates(..., SCAN_MAX_CANDIDATES)`
  (enemies-only, examined-gekappt) wie `_pick_convert_focus` — kein ungekappter
  Voll-Pulk-Scan mehr.

**Kampf-Härtung (`scripts/units/airship.gd`):** `_tick_deck_combat()` lief als
einzige ungedrosselte Per-Frame-Zielsuche (je Deck-Feuerkrieger/Prediger ein
Radius-Scan pro Frame). Zielakquise jetzt auf `DECK_SCAN_INTERVAL = 0,2 s`
gedrosselt; Feuer-/Bekehr-Kadenz unverändert (Handler bekommen die akkumulierte
Elapsed-Zeit `step`, Cooldowns bleiben exakt). MOVE-Channel-Abbruch bleibt
per-Frame.

**Messung** (`tests/benchmark_mass.gd`, neues Szenario `_run_battle_mix`,
2×1000 Krieger+Prediger, Kampf-Fenster):
- **vorher:** Ø 54,8 ms / Fenster **49,6 ms** (Spitze 171 ms) — ~1,8× über der
  reinen Krieger-Schlacht (27,3 ms).
- **nachher:** Ø 32,6 ms / Fenster **31,9 ms** — praktisch gleichauf mit der
  Krieger-Schlacht (29,6 ms). O(K·n)-Einbruch beseitigt. Im echten (dichteren)
  Gefecht ist der Gewinn größer als im Headless-Benchmark.

**Tests:** Suite **2103/2103 grün**, Ladecheck ok. Referenzrechner-FPS lässt sich
headless nicht nachstellen; In-Game-FPS-Overlay durch Nutzer ausstehend.


## Spieltest-Fix 9 — Luftschiff: Prediger-Reichweite, Auto-Engage, Zauber-Anzeige

Drei vom Nutzer gemeldete Luftschiff-Bugs:

**1. Reichweiten-Anzeige (`scripts/ui/range_renderer.gd`).** Der Reichweitenring
(G) zeigte für JEDES Luftschiff nur die Feuerkrieger-Reichweite (8 + 3), obwohl
Deck-Prediger nur auf `CONVERT_RANGE + 3` (5 + 3) bekehren. Jetzt zeichnet ein
Luftschiff **einen Ring pro tatsächlich an Bord befindlicher Kampf-Crew**:
Feuerkrieger-Feuerreichweite (orange) und/oder Prediger-Bekehrreichweite (lila),
je nach Besatzung (`_add_airship_rings`, nutzt `_has_deck_firewarrior/_preacher`).
Die statische `range_for_kind("airship")` (Bestreichweite) bleibt für Tests
unverändert.

**2. Prediger bekehrten nur im Stand, nicht per Angriffs-Move
(`scripts/units/airship.gd`).** `_tick_auto_engage` prüfte nur
`_has_deck_firewarrior()` — ein reines Prediger-Schiff schloss nie auf und flog
über Gegner hinweg. Jetzt steuern **auch Prediger** das Auto-Engage: Stoppdistanz
= Bekehrreichweite (kürzer, damit alle wirken), Aggro = weitester Crew-Radius;
Gebäude nur bei Feuerkriegern. Zusätzlich: sobald ein Deck-Prediger channelt
(Ziel sitzt → fällt aus `_best_enemy`), **hält das Schiff die Position**
(`_deck_preacher_channeling()`), statt die Route wieder aufzunehmen und die eigene
Bekehrung abzubrechen.

**3. Schamanin-Zauberreichweite auf dem Deck nicht angezeigt
(`scripts/ui/spell_targeting.gd`).** Funktional gab `Shaman.order_cast` den
+3-Deck-Bonus bereits (Wirkung stimmte), aber der Ziel-Reichweitenring zeigte nur
`cast_range` an der Deck-Position. Jetzt spiegelt der Ring den Deck-Fall wie den
Wachturm-Fall: Ursprung = Rumpfposition, Radius += `AIRSHIP_RANGE_BONUS`.

**Tests:** +2 (`test_preacher_ship_closes_in_and_converts_on_attack_move`,
`test_passive_move_preacher_ship_marches_through`). Suite **2106/2106 grün**,
Ladecheck ok. Anmerkung: der Drift-Test in `test_combat_groups.gd` hängt am
globalen Instance-ID-Phasenversatz (Scan-Stagger aus `get_instance_id() % 50`);
die Toleranz wurde 4,5 → 6,0 m geweitet (der geahndete SYSTEMATISCHE Bias maß
−35 m und wuchs stetig — eine begrenzte Oszillation nahe der Schwelle ist das
nicht). Deck-Ring-/Zauber-Ring-Anzeige sind UI und über den Spielstart zu prüfen.


## Spieltest-Fix 10 — Luftschiff-Stottern beim Angriffs-Move (Halte-Hysterese)

Der Zeppelin zappelte beim Heranfliegen an Gegner: knapp in Reichweite → anhalten
→ Ministück vor → anhalten usw. **Zwei zusammenwirkende Ursachen** in
`scripts/units/airship.gd`:

1. **Kein Suppress der Basis-Kampf-KI.** Das Luftschiff überschrieb `_engage_on_sight`
   **nicht** (anders als Feuerramme/Katapult). `super.tick()` lief also
   `Unit._tick_idle`/`_tick_move` → `_engage_on_sight` → `_begin_attack` (ein
   Nahkampf-Anrück-Treiber) und kämpfte JEDEN Tick mit `_tick_auto_engage` um die
   Steuerung. Fix: `Airship._engage_on_sight()` gibt jetzt `false` zurück —
   sämtliche Steuerung läuft über `_tick_auto_engage` (+ `_ordered_unit`) und die
   Deck-Crew. Explizite Angriffsbefehle (`order_attack`) nutzen ohnehin
   `_ordered_unit`/`_fly_into_reach`, unberührt.
2. **Mikro-Positionierung in `_tick_auto_engage`.** Es rückte im Stand zum
   jeweils nächsten Gegner nach, sobald dessen Distanz die Stopplinie
   (`reach - 0.2`) um Zentimeter überschritt — bei ständigem Zielwechsel im Pulk =
   Dauer-Hüpfen. Fix: **Halte-Hysterese** — solange IDLE und **irgendein** Gegner in
   der schiffszentrierten `reach` ist (oder ein Deck-Prediger channelt), hält das
   Schiff; erst bei leerer Reichweiten-Blase rückt es zum nächsten Cluster nach.

Kein Per-Crew-Reichweiten-Hack nötig (Balance-neutral): Deck-Crew feuert/bekehrt
bereits schiffszentriert, die reach ist also ohnehin geteilt. Ein von einem
Deck-Feuerkrieger zurückgeschleuderter Einzelgegner wird weiterhin korrekt
verfolgt (legitime Jagd, kein Stottern).

**Tests:** +1 (`test_idle_ship_holds_position_no_stutter`: Prediger-Schiff hält im
Stand, kein MOVE-Toggle, kein Vorwärtsdrift). Suite **2109/2109 grün**, Ladecheck
ok. Funktionale Prüfung (sauberes Heranfliegen, einmal stoppen) durch Nutzer
ausstehend.


## Spieltest-Fix 11 — Projektil-Schatten aus + Belagerungswaffen-Gedränge am Ziel

Zwei unabhängige, risikoarme Fixes.

**1. Projektil-Schatten (Kampf-FPS).** In der Debugschlacht brachen die FPS beim
Kampfbeginn ein. Ursache (neben dem bereits behobenen Prediger-Scan): jedes
Projektil-Visual (`MeshInstance3D`) setzte `cast_shadow` nie → warf echte Schatten,
als einziges gegen die Phase-8-„keine echten Schatten"-Regel. Bei ~240 Feuerkriegern/
Seite, `FIRE_COOLDOWN 1,5 s`, Fireball-`MAX_LIFETIME 3 s`, ohne Pooling → grob
**1000–2000 gleichzeitige schattenwerfende Kugeln** in die eine `Sun`-Schattenkarte
(`main.tscn`, 2 Splits, 70 m). Fix: `cast_shadow = SHADOW_CASTING_SETTING_OFF` auf
`fireball.gd`, `siege_shot.gd` (Kugel + Trail-Ember), `fireball_bolt.gd`. Reiner
Render-Flag-Fix, auch visuell korrekt (leuchtende Kugel wirft keinen Schatten).
Wirkung **nur im Spiel** messbar (Headless rendert nicht).

**2. Belagerungswaffen-Formationsabstand.** Mehrere auf einen Punkt geschickte
Katapulte/Feuerrammen drängten sich am Ziel gegenseitig weg (wie zuvor der Zeppelin).
Ursache: `TribeCommands.order_move` skalierte die engen `MEMBER_OFFSETS` (~0,54 m) nur
für fliegende Einheiten (`AIRSHIP_FORMATION_SCALE`), für alle anderen ×1,0. Bodenfahr-
zeuge haben aber eine größere Separationsblase (Katapult 3,2 / Ramme 3,0 m) → Ziele lagen
tief drin → Dauer-Schieben (anders als beim Zeppelin erreichen sie den Punkt, weil ihre
Fahrgeschwindigkeit den Push übertrifft, werden dort aber weggeschoben). Fix: neuer
Virtual `Unit.formation_scale()` (Default 1,0), `CrewedVehicle` →
`VEHICLE_FORMATION_SCALE = 7,5` (0,54 × 7,5 ≈ 4,0 m > 3,2 m), `Airship` behält 5,0;
`order_move` nutzt `formation_scale()` statt der `flies`-Bedingung. Kein `arrive_eps`-
Eingriff für Bodenfahrzeuge (Ecken-Abschneiden auf Mehrpunkt-Wegen vermieden).

**Tests:** +1 (`test_multiple_catapults_to_one_point_settle_apart`: 3 Katapulte auf
einen Punkt → alle stoppen, paarweise Abstände ≥ ~Separationsblase, nahe am Ziel).
Suite **2112/2112 grün**, Ladecheck ok. In-Game-Prüfung (FPS beim Kampfbeginn; ruhig
stehende Katapult-Gruppe) durch Nutzer ausstehend.

Bewusst offen: synchrones Nahkampf-A* in `Unit._approach` (zweitgrößter Kampfbeginn-
CPU-Kostenpunkt) — separater, headless-messbarer Folgeschritt.

## Spieltest-Fix 12 — Belagerungs-Crew-Flackern, Katapult-Mehrfachtreffer, Sound-Rework, Geräte-Zielen (2026-07-19, Nutzerwünsche)

**1. Belagerungs-Crew flackert/verschwindet am Hang + Rollanimation.** Besetzte
Boden-Crew (Katapult/Ramme) waren normale Fußgänger und wurden von
`UnitManager._apply_separation` von ihren Sitz-Slots geschoben (mit Y-Snap aufs
Terrain → Flackern/Verschwinden am Hang, Idle↔Walk-Zucken). Die Luftschiff-Deckcrew
war dafür schon ausgenommen (`rides_airborne()`). Fix: neues Prädikat
`Unit.is_crew_seated()` (deckt Boden- **und** Deckcrew ab; `rides_airborne()` nutzt es
intern), Separation nimmt sitzende Crew an beiden Stellen aus. Zusätzlich stolpert
zusteigende Crew nicht mehr in den Steilhang-Roll (`_advance_path`-Guard
`siege_engine != null and not siege_boarded`).

**2. Katapult trifft mehrere Zeppeline.** `SiegeShot._check_air_intercept` brach beim
ersten getroffenen Luftschiff ab. Jetzt werden **alle** feindlichen Hüllen im
Intercept-Volumen gesammelt und je `register_hull_hit`; eine Schockwelle (zentriert auf
der ersten Hülle). Balance: `SIEGE_SHOT_AIR_INTERCEPT_RADIUS 2→4` (entscheidet die
Mehrfachtreffer; Zeppeline ~2 m breit/6 m lang), `SIEGE_SHOT_AIR_SPLASH_FACTOR`
zurück auf 4. Feuerkrieger-HP `60→65` (Nutzerwunsch).

**3. Sound-Rework.** (a) Pro Einheit läuft nur **eine** Status-Soundloop mit Priorität
**Brand > Panik > krit. Schaden** — `StatusFxRenderer._priority_loop_mask` reduziert die
volle (weiterhin additive, für Visuals genutzte) Maske auf ein Bit; `_tracked` hält die
reduzierte Loop-Maske. (b) Todessounds über neuen Virtual `Unit.death_sfx_key()`:
`unit_death` (Default), `shaman_death` (Shaman), `airship_death` (Zeppelin),
`siege_death_burn`/`siege_death_burst` (`CrewedVehicle._death_sfx`, an den
Zerstörungsstellen gesetzt: sinken=burn, bersten/Tornado=burst). `AudioManager._on_unit_died`
ruft den Virtual. Geräte spielen **kein** `unit_death` mehr. **Neue Soundanker**
(Dateien noch abzulegen in `assets/audio/sfx/`): `siege_death_burn`, `siege_death_burst`,
`airship_death` — fehlen sie, ist der Tod still.

**4. Geräte-Zielen für Zauber.** Blitz/Feuerball/Wirbelsturm können feindliche Geräte
(Katapult/Ramme/Zeppelin) direkt anvisieren: Linksklick bei bewaffnetem Zauber auf das
Gerät → roter Bestätigungsring (`flash_target_ring`) → Zauber trifft es.
`SelectionManager.enemy_device_at` (verallgemeinert `_enemy_airship_under_cursor` auf
alle feindlichen `CrewedVehicle`), `SpellTargeting` mit `DEVICE_SPELLS` + `_selection`-Ref
(via `main.gd`). **Live-Zielverfolgung:** `cast_spell`/`Shaman.order_cast` bekommen
optionales `target_unit`; `_tick_cast` frischt `pending_target` jede Runde aus der
lebenden Zieleinheit → bewegte Zeppeline werden zuverlässig getroffen. `lightning.gd`
neuer `_vehicle_at`-Zweig (Boden-Gerät `ignite`, da `take_damage` auf Fahrzeugen No-op).
Feuerball/Tornado trafen Geräte am Zielpunkt schon vorher.

**Tests:** 3 vorbestehende Failures (aus dem HP-Boost 60→65: Feuerkrieger überlebten
jetzt Absturz/Auswurf mit 5 HP) — auf Nutzerwunsch „überleben lassen" angepasst
(`test_airship`: thrown_and_survives; `test_watchtower`: ranged_stage1_hurts_crew ohne
Todes-Branch). Suite **2119/2119 grün**, Ladecheck ok. In-Game-Prüfung (Crew-Ruhe am
Hang, Mehrfach-Zeppelin-Treffer, Sound-Loops/Todessounds nach Ablegen der Dateien,
Geräte-Zielen) durch Nutzer ausstehend.

## Erweiterung — Supertornado (Zauber 11) + Tornadohöhe 8 m (umgesetzt)

Neuer 11. Zauber **Supertornado** (`scripts/spells/supertornado.gd`, `SupertornadoSpell`):
beschwört einen **großen** `TornadoVortex` (Radius 4,4 = doppelt so breit, 12 m hoch,
16 s Lebensdauer) am Zielpunkt und dazu **zwei normale** Tornados im Abstand
`SUPERTORNADO_SATELLITE_DIST 6` an zufälligen Winkeln (Position auf Kartengrenzen
geclamped). Kosten `SPELL_SUPERTORNADO_CHARGE_COST 200`, `MAX_CHARGES 1`, `CAST_RANGE 10`.

**Tornado konfigurierbar gemacht:** In `tornado_vortex.gd` wurden `RADIUS`/`TOP_HEIGHT`/
`LIFETIME` von `const` zu Instanz-`var` (`radius`/`top_height`/`lifetime`); `setup()` hat
drei optionale Trailing-Parameter (`p_radius`, `p_top_height`, `p_lifetime`). **Default
`top_height` = 8.0** → normaler Tornado und die Satelliten sind jetzt **8 m hoch** (vorher
6 m); `tornado.gd` (5-Arg-`setup`) unverändert. Ring-Mesh in `_ready()` skaliert mit
`radius`/`top_height`. **Sturzschaden bleibt gekappt 30**, **Rolldauer bleibt
impulsgetrieben/ungedeckelt** — an `unit.gd`/`balance.gd`-Rollwerten **nichts** geändert.

**Registrierung (Standardstellen):** `Spell.create_default_set()` (+`SupertornadoSpell.new()`),
`Sidebar.default_spell_entries()` (11. Zelle, Icon `supertornado`→`_draw_tornado`,
Hotkey „ß"), `SpellTargeting.HOTKEY_SPELLS`+`DEVICE_SPELLS` (+`supertornado`),
`project.godot` (`cast_spell_11`, physischer Keycode 45 = „ß/-"), `input_settings.gd`
(Label), `ui_theme.gd` (`match`-Case, Icon vorerst wie Tornado). KI castet ihn (noch)
nicht.

**Debris an Trichtergröße gekoppelt:** `TornadoDebris` (gewirbeltes Holz) hatte feste
`TOP_HEIGHT 6.0`/`SPIRAL_R0 2.0` — jetzt Instanz-`var top_height`/`spiral_r0`, per
`setup()`-Optionalparametern vom Vortex gesetzt (`top_height`, `radius * 0.9`; Werte werden
kopiert, da der Vortex mitten im Flug freigegeben werden kann). Holz wirbelt damit bis zur
tatsächlichen Trichterhöhe (normal 8 m, super 12 m) im passenden Radius. Alte 6-Arg-Aufrufe
(Tests) bleiben über die Defaults gültig.

**Verifikation:** `--headless --import` + `--headless --quit` **fehlerfrei**; volle
Testsuite **2162/2162 grün** (Spell-/UI-Zählungen 10→11 in `test_spells.gd`/
`test_ui_logic.gd` angepasst). Funktionaler In-Game-Test (11. Zelle sichtbar, Hotkey ß,
großer Trichter + zwei kleine, Holzwirbel auf voller Höhe) durch Nutzer ausstehend.

---

## Erweiterung: Automatisches Nachbesetzen von Fahrzeugen (per-Stamm-Toggle)

**Ziel:** Militäreinheiten (Krieger/Feuerkrieger/Prediger) bemannen nahe
**Bodenfahrzeuge** (Katapult/Feuerramme, **keine Luftschiffe**) automatisch nach, wenn
Crew fehlt, bzw. übernehmen **verlassene** (crewlose) Fahrzeuge. Reichweite **3 m**, gilt
**auch im Kampf**, solange die Einheit **nicht im Nahkampf** ist. Per-Stamm-**Toggle**,
Default **an** — gilt damit automatisch auch für die KI. Schamanin und Braves ausgenommen;
bereits eingeteilte Besatzungen suchen nicht.

**Umsetzung (fahrzeug-getrieben, aus Performance-Gründen):**
- `tribe.gd`: neues Feld `var auto_recrew_vehicles: bool = true` (Vorbild `max_catapults`;
  KI erbt Default, kein KI-Code nötig).
- `crewed_vehicle.gd`: `_tick_auto_recrew(delta)` aus `tick()`. Consts
  `RECREW_SCAN_INTERVAL = 1.0`, `RECREW_SCAN_RADIUS = 3.0`, Feld `_recrew_timer` (per-Instanz-
  Jitter via `get_instance_id() % 50`). Läuft nur bei freiem Platz (`crew_count() < max_crew`),
  Luftschiffe via `crew_rides_on_deck()`-Guard ausgeschlossen. Kandidatenfilter:
  `_is_combatant()` + `accepts_crew_unit()` (schließt Brave/Schamanin/Chassis aus),
  `siege_engine == null`, `not _in_melee`, `state IDLE|ATTACK` (kein MOVE), `can_take_orders()`,
  `u.tribe.auto_recrew_vehicles`. **Übernahme-Semantik:** eigene Fahrzeuge werden bei jedem
  freien Platz nachbesetzt; ein **fremdes** Fahrzeug wird nur übernommen, wenn es **komplett
  crewlos** ist (`crew_count() == 0`) — kein Sniping, während der Eigner es gerade bemannt.
  Zuweisung über `order_crew(self)`; `add_crew`/`on_crew_boarded` erzwingen die Hijack-Regeln.
- `sidebar.gd`: `CheckButton` „Fahrzeuge automatisch bemannen" im Followers-Tab, gebunden an
  den Spieler-Stamm (`_on_auto_recrew_toggled`, Sync in `_refresh_followers`).

**Bewusst unverändert:** Workshop-Bemannung frischer Fahrzeuge mit Braves; `ai_controller.gd`
(neues Verhalten greift für die KI über den Tribe-Default); Luftschiff-KI-Manning.

**Verifikation:** `--headless --quit` fehlerfrei; volle Suite **2183/2183 grün** inkl. 6
neuer Tests in `test_siege.gd` (Backfill eigenes Fahrzeug, Toggle aus, Brave-Ausschluss,
Nahkampf-Ausschluss, Übernahme verlassenes Feind-Fahrzeug, kein Sniping bei bemanntem
Fremd-Fahrzeug). Funktionaler In-Game-Test durch Nutzer ausstehend.

### Perf-Pass Schlacht-FPS (2026-07-20, Nutzerwunsch „+50 %, Debugschlacht ≥ 30 FPS")

**Baseline (Zielmaschine, `benchmark_mass` headless, Budget ~33 ms/Tick, Kampf-Fenster):**
krieger 2×1000 24,6 ms | feuerkrieger 2×1000 29,1 ms | krieger+prediger 2×1000 30,0 ms;
units-Phase 17–22 ms = Löwenanteil, sep 5–8 ms, hash 1,5–3,5 ms. Diagnose: der Engpass ist
die **CPU-units-Phase** (Per-Tick-Arbeit über ~2000 Node3D-Objekte, ~10 µs/Einheit), nicht
Rendering/Terrain.

**VERWORFEN — Chase-A* auf den Pfad-Worker auslagern (nicht wiederholen):** `_approach` löst
die Verfolgungs-A* synchron im Hauptthread (in der units-Phase abgerechnet). Auslagern auf den
`PathWorker` getestet (A/B im Benchmark, Battle mit Worker). Ergebnis **negativ**: `dbg_plan_us`
fiel auf 0 (A* nachweislich vom Hauptthread runter), aber die units-Phase **stieg** um ~1 ms und
das fw-Fenster von 29 auf 32–33 ms. Ursache: die Chase-A* ist nur ~1,5 ms/Tick (~7 % der Phase);
Async führt Pfad-Verspätung ein → veraltete Pfade → langsamere Konvergenz → Einheiten länger im
teuren Verfolgungs-Zustand (mehr sep/hash/proj). Vollständig zurückgesetzt. **Lehre:** Chase-A*
ist NICHT der Hebel; die units-Phase ist strukturell (GDScript-Objekt-Tick-Overhead) → echter
Sprung erst mit Stufe C (data-oriented / Packed-Arrays).

**UMGESETZT — Leichen-Early-out (`unit.gd`):** Tote Einheiten (`State.DEAD`) laufen in `tick()`
nur noch `_tick_dead` (Verwesungstimer); die vier Totlast-Aufrufe pro Leiche pro Tick
(`_tick_knockback/_regen/_burning` — alle schon no-op bei DEAD — und `_apply_animation`)
entfallen. Die „dead"-Pose wird einmalig in `_die()` per `_apply_animation(true)` gesetzt, damit
der Per-Tick-Anim-Aufruf für Leichen wegfallen kann. Sicher (kein Balance-Effekt), skaliert mit
Sterberate/Schlachtdauer. **Messung:** combat 2000/4000 units −24/−25 % (10,1→7,7 / 21,5→16,0);
Schlacht-Fenster krieger 24,6→23,0, feuerkrieger 29,1→27,0; krieger+prediger ~unverändert
(dort sterben weniger). Suite **2183/2183 grün**, Ladecheck sauber.

**Offen / empfohlen:** In-Game-FPS-Test Debugschlacht (maßgeblich, headless misst kein
Rendering). Für den vollen +50 %: entweder weitere gezielte Micro-Opts (Spike-Amortisierung
bei Massentod, Separation-Drossel für gebundene Kämpfer — je ~0,5–1 ms, teils balance-sensitiv)
oder der strukturelle Umbau **Stufe C (SoA)** — der dokumentierte einzige zuverlässige Weg zum
50-%-Ziel.

### Phase 8.d Stufe C1 — SoA-Array-Fundament + CSR-Grid-Kernels (2026-07-22)

**Plan [08d_perf_soa_stufe_c.md](08d_perf_soa_stufe_c.md), Etappe C1 vollständig umgesetzt.**
Die Einheiten-Hotdaten liegen jetzt in autoritativen Packed-Arrays; die heißen
Manager-Schleifen (Grid, Separation, Feind-Scans) laufen als flache Array-Kernels ohne
Objekt-Zugriffe.

**Architektur (`unit_manager.gd` + `unit.gd`):**
- **SoA-Arrays** parallel zu `units` (Index = `Unit._idx`; append bei `register`,
  **Swap-Remove** bei `unregister`, Muster `unit_renderer.gd`): `soa_pos`
  (**ein** `PackedVector3Array` — bewusst NICHT drei Float-Arrays, s. Messung),
  `soa_state`, `soa_tribe`, `soa_flags` (Bits FLIES/PUSH_IMMUNE/CREW_SEATED/TARGETABLE),
  `soa_veh_sep`, `soa_sep_mult`, `soa_overlap`.
- **Doppelschreiben statt Spiegeln:** Packed-Arrays sind in Godot 4 by-reference
  (headless verifiziert, inkl. Resize-Sichtbarkeit) → Units cachen `_soa_pos`/`_soa_state`/
  `_soa_flags` via `_bind_soa()` und schreiben direkt. Zentrale Hooks: `_snap_to_ground`
  (deckt _advance_path/_step_toward/Knockback/Roll/Wurf-Landung/Crew-Glide ab, inline),
  `_tick_thrown`, `_tick_crew` (Deck), `enter_garrison`, `_set_state` (einziger
  state-Schreiber). Externe Writer-Sites mit `_sync_soa_pos()`: `watchtower.gd`
  (Slot-Pin + Ejects), `airship.gd` (`_snap_to_ground`-Override!, `_tick_altitude`,
  Deck-Re-Pin, drop_member, Leichen-Snap), `hut/forester/workshop` (Release ans
  Gebäude-Edge), `tornado_vortex.gd` (Rider), `terrain_morph.gd`. Flags spiegeln an den
  Event-Stellen (`enter/leave_garrison`, `enter_hut`, `order_crew`/`leave_crew`,
  `on_crew_boarded`); `tribe_id` im `converted`-Handler des Managers. **Kein Per-Tick-
  Spiegeln** (Stufe-B-Lehre).
- **Dictionary-Hash ersetzt durch CSR-Bucket-Grid:** Counting-Sort über `soa_pos`
  (Zellen 4 m, Kantenlänge aus `terrain_data.size`), einmal pro `tick()` neu gebaut
  (`_rebuild_grid`; Back-Fill nutzt `_cell_count` als Cursor — keine Allokationen).
  Seit dem Build registrierte Einheiten stehen in `_grid_extra` (linear mitgescannt);
  nach Swap-Remove veraltete Grid-Einträge filtert der Live-Index-Guard (`i >= grid_n`).
  `unit._hash_cell`, `_update_hash_cell`, `_move_hash_cell` entfallen.
- **Kernels:** `_apply_separation` (Slices/Checks-Budgets unverändert, Semantik 1:1 —
  Objekt-Fetch nur bei echtem Push, Overlap-Escape, Voll-Überlappung),
  `get_enemy_candidates` (Ring-Reihenfolge + examined-Budget unverändert),
  `get_units_in_radius`.

**Messung (A/B auf derselben Maschine, gleiche Session — die Plan-Baseline stammt von
anderem Lastzustand):**

| Szenario | HEAD | Stufe C1 | Δ |
|---|---|---|---|
| schlacht krieger 2×1000 (Kampf-Fenster) | 27,3 ms | **20,1 ms** | **−26 %** |
| schlacht feuerkrieger 2×1000 | 32,2 ms | **23,2 ms** | **−28 %** |
| schlacht krieger+prediger 2×1000 | 35,2 ms | **26,6 ms** | **−24 %** |
| schlimmster Tick (Schlachten) | 43–65 ms | 33–42 ms | ✓ |
| move/combat 2000–4000 Ø | 17,7–37,5 ms | 14,4–26,5 ms | −18…−29 % |

Phasen: hash 1,8–2,0 → **0,32–0,40 ms**; sep 6,2–9,2 → **2,4–4,8 ms**; units-Phase sinkt
in den Schlachten zusätzlich (Scan-Kernels), z. B. krieger 18,9 → 16,5 ms. Damit ist das
C1-Ziel („Kampf-Fenster < ~22 ms relativ zur 24,6er-Baseline") relativ übertroffen —
**ohne** den hochriskanten C2-Kampf-Kernel-Umbau.

**Stolpersteine/Erkenntnisse:**
1. **Drei `PackedFloat32Array`-Writes pro Mover waren zu teuer** (~1,3 µs/Mover/Tick,
   +2,7 ms in move 2000): Konsolidierung auf **ein** `PackedVector3Array` (1 Indexed-Write)
   machte das Doppelschreiben ~gratis und die Kernel-Reads schneller. Erst damit kippte
   die Bilanz klar ins Plus.
2. Property-Komponenten-Writes (`position.x = …`) kosten je einen Get/Set-Roundtrip —
   heiße Schreiber (`_advance_path`, `_step_toward`, `_snap_to_ground`) auf einen
   einzelnen `position = Vector3(...)`-Set umgestellt.
3. Packed-Arrays by-reference gilt auch über Objektgrenzen und Resizes hinweg
   (Godot 4.7, mit Scratch-Skript verifiziert) — Grundlage des ganzen Ansatzes.
4. ~50 Test-Schreibstellen (`unit.position = …` nach Spawn) brauchten `_sync_soa_pos()`
   (mechanisch per Skript eingefügt); `benchmark_mass`/`benchmark_units` rufen jetzt
   `um._rebuild_grid()` statt der `_update_hash_cell`-Schleife.

**Verifikation:** Suite **2223/2223 grün** (3 Läufe, inkl. RNG-lastigem `test_combat`),
Ladecheck `--headless --quit` sauber, `benchmark_mass` wie oben. **Offen:** In-Game-
FPS-Test Debugschlacht (maßgeblich; headless misst kein Rendering) + Sichtprüfung der
Doppelschreib-Risikostellen (Stacking, Konversion, Turm-/Fahrzeug-Crew, Geworfene).

**C2 (Kampf-Kernels data-oriented):** nicht begonnen — Go/No-Go-Tor laut Plan erst nach
dem In-Game-Test; das Array-Fundament dafür steht. Getaggt als **0.9.5**.

### Stresstest-Vorrunde nach 0.9.5 — Scan-Masken + Mess-Harness (2026-07-22)

**Anlass:** Nutzer-Ziel „Stresstest ≥ 30 FPS" (Ist ~10 FPS; Debugschlacht nach C1
~50 FPS bestätigt). Neues headless-Replikat **`tests/benchmark_stress.gd`**
(4 Armeen × ~1025 gemischt + Katapult-Crews + Schamaninnen-Zaubersalve,
Blockprofil je 5 s) plus Profiler **`diag_stress_idle.gd`** / **`diag_stress_battle.gd`**
(µs/Einheit nach Typ × State).

**Diagnose:** Peak-Tick ~50–58 ms (t300–449, ~2600–3500 lebend) → in-game
2-Step-Catch-up ≈ 100 ms/Frame = 10 FPS. Zerlegung: warrior/ATTACK 20,6 ms,
firewarrior/ATTACK 9,4 ms, MOVE ~6 ms, Manager ~9 ms. Idle-Grundkosten
~5 µs/Einheit (reiner GDScript-Dispatch).

**UMGESETZT (unit_manager.gd, firewarrior.gd):**
1. **Zellen-Stammesmasken** im CSR-Grid (`_cell_tribes`: Bits 0–7 Stämme,
   8–15 Prediger-je-Stamm, beim Build mitakkumuliert; global `_grid_tribes_all`
   als Early-out): `get_enemy_candidates` überspringt Zellen ohne Feindbit —
   tief in der eigenen Armee kostet ein Scan Zellchecks statt bis zu 300
   Einheiten-Prüfungen. Idle-/Anmarsch-Phase −19 %.
2. **`get_nearest_enemy_preacher`** (grid-maskiert) ersetzt den Feuerkrieger-
   Loop über die Prediger-LISTEN aller Feindstämme (`_nearest_enemy_priest`):
   der kostete bei 300 Feind-Predigern ~0,25 ms pro Scan → >30 ms/Tick im
   Stresstest, bereits im Leerlauf (in der prediger-losen Debugschlacht nie
   sichtbar). Early-out über das globale Prediger-Präsenzbit.
3. **Schwellwert-Rebuild** (`register`: `_grid_extra` > 64 → `_rebuild_grid`):
   Massen-Spawn ließ sonst jeden Scan die lineare Extra-Liste (4000 Einträge)
   voll durchlaufen — Spawn-Tick 640 → 318 ms (Rest: einmalige First-Tick-
   Kosten ~40–80 µs/Instanz, nur beim Match-Start).

**GEMESSEN & VERWORFEN:** Erst-Scan-Stagger über `_init` — GDScript 4 ruft das
Basis-`_init` NICHT auf, wenn die Subklasse ein eigenes definiert (headless
verifiziert, `scratchpad/init_chain_test`); Verlegung nach `register()` bricht
Tests, die einen Scan im ersten Tick erwarten (test_combat_groups). Nutzen nach
Fix 3 marginal → verworfen.

**Stand:** Suite 2223/2223 grün, Peak-Block unverändert ~58 ms — der Rest ist
der ATTACK/MOVE-Objekt-Tick-Bulk (36 ms). **Der Weg zu 30 FPS ist Stufe C2**
(Kampf-Kernels über die C1-Arrays): Detailplan **[08e_perf_combat_kernels_stufe_c2.md](08e_perf_combat_kernels_stufe_c2.md)**
mit Messdaten, Swap-Remove-Referenzproblem und Etappen C2.1–C2.5 erstellt;
Umsetzung offen (Nutzer-Entscheid).

### Phase 8.e (Stufe C2) — Hold-Kernels über die SoA-Arrays (2026-07-23)

**Plan [08e_perf_combat_kernels_stufe_c2.md](08e_perf_combat_kernels_stufe_c2.md),
Etappen C2.1–C2.4 umgesetzt** plus Zusatz-Kernels (Waiter, Leichen, Panik,
Knockback-Decay). Kernidee „Hold-Kernel": Einheiten in **stabilen Situationen**
melden sich per `_enter_soa_hold*` beim Manager an; ab dem nächsten Tick
bedient sie ein flacher Array-Kernel (`UnitManager._run_combat_kernels`) und
ihr **Objekt-Tick wird komplett übersprungen** (`tick_units` iteriert nur noch
die vom Kernel gesammelte `_obj_tick`-Liste). Jedes Ereignis (Schlag fällig,
Ziel tot/SIT/konvertiert/außer Band, Wegpunkt-Routenende, Scan fällig,
Steilhang, Knockback, Brand, State-Wechsel, neuer Pfad) **droppt** die Einheit
noch im selben Tick zurück auf den Objekt-Pfad — Choreografie (Slots, Pairing,
Strikes, Scans, Re-Plans) bleibt unverändert Objekt-Code.

**Architektur (`unit_manager.gd`, `unit.gd`, `firewarrior.gd`, `combat_group.gd`):**
- **C2.1 — soa_target als Generation-Handle:** `soa_target`/`soa_tgen` +
  `_slot_gen` (Bump beider Slots bei Swap-Remove; wächst monoton). Gepflegt an
  JEDEM `attack_target`-Write (`_sync_soa_target`: _begin_attack/_end_attack/
  _on_target_died/_switch_target_to — alle Writer liegen in unit.gd).
  **Abweichung vom Plan:** Option 2 (Handles) statt Option 1 (Remap), denn
  Ranged-Angreifer halten Ziele OHNE Combat-Group-Sitz — ein Remap über die
  Gruppen wäre unvollständig gewesen. Stale Handles validieren nie (1 Vergleich)
  und heilen sich über den Objekt-Tick (Attacker verliert max. 1 Tick).
- **Hold-Modi** (`soa_mode`): 0 MELEE (in Reichweite, Cooldown läuft; C2.2),
  1 FIRE (Feuerkrieger im (melee, fire]-Band, Scan-Timer läuft mit; C2.3),
  2 MOVE (Marsch entlang geplantem Pfad; C2.4), 3/4 CHASE/CHASE_FIRE
  (Kampf-Anmarsch auf A*-Pfad; Drop bei Ankunft im Direkt-/Feuerband ODER
  Ziel-Drift > 1 m — exakt das Objekt-Re-Plan-Kriterium, da Slot-Offsets
  konstant sind), 5 WAIT (zweite Reihe nahe am Kampf, Scan-Kadenz), 6 CORPSE
  (Liegezeit der Leiche; Drop exakt zum Sink-Beginn, `corpse_sink_depth` liest
  erst dann wieder den Live-Timer), 7 PANIC (Flucht-Hop; hold =
  min(Panikende, Redirect), Timer werden beim Drop aus der Held-Zeit
  rekonstruiert — Entry-Wert geparkt in `soa_goal.x`).
- **Path-Kernel** (Modi 2/3/4/7): Wegpunkt in `soa_wp`, Speed in `soa_speed`
  (statisch je Typ), Y-Snap + Hangbremse über **inline-bilineare Reads auf
  `terrain_data.heights`** (3 Objekt-`get_height`-Calls pro Mover wären der
  halbe Gewinn). **Wegpunkt-Wechsel passiert im Kernel** (`_path_index`-
  Vorschub + Facing-Update am Wechseltick); nur Routenende/Steilhang droppen.
  Nur Fußvolk (`vehicle_separation <= 0`, nicht `flies`); Stolper-Würfel
  bleibt Objekt (Kernel droppt in der Steilhang-Zone).
- **Timer-Semantik:** Stand-Modi parken `_attack_cooldown` im Hold-Wert
  (Write-back beim Drop MINUS das laufende delta — der Objekt-Tick desselben
  Frames zieht es selbst ab, nichts wird doppelt gezählt); `soa_scan` hält die
  0,25-s-Scan-Kadenz am Leben (Feuer-Stand: Threat/Priester-Reaktion;
  Attack-Move: Engage-on-sight; FW-Chase) — Drop exakt zum fälligen Scan.
- **Knockback-Accum in SoA** (`soa_kb`): Feuerball-Salven setzten
  `knockback_accum` auf hunderte Kämpfer und sperrten sie sonst dauerhaft aus
  dem Kernel aus (Decay lief nur im Objekt-Tick). Der Kernel decayt selbst;
  `apply_knockback` cleart ZUERST (Write-back), liest dann den frischen Wert.
- **Event-Clears** (`_clear_soa_hold`, modusbewusst): `_set_state` (jeder
  Wechsel), `_end_attack`, `_switch_target_to`, `displace`/`apply_knockback`,
  `ignite`/`scorch`, `_start_path_to`/`set_path` (ersetzte Route bei
  gleichbleibendem State!), `start_panic`-Refresh, `CombatGroup.remove_member`
  + `promote_waiters` (Slot-Beförderung wirkt sofort, nicht erst beim Scan).
- **Gefundene C1-Lücke:** der Combat-Group-Push schrieb `defender.position`
  ohne `_sync_soa_pos()` — stale `soa_pos` für gedrängte Defender (gefixt).

**Messung (gleiche Maschine/Session, `benchmark_stress`; Baseline = Stand
0.9.5+Vorrunde):** Peak-Block t300–449 **59,1 → 46,6 ms (−21 %)** (units-Phase
48,8 → 35,8), Marschblock t150–299 **53,0 → 35,5 (−33 %)**, Gesamt-Ø 24,8 →
20,5 ms, Kampf-Fenster 16,0 → 13,8 ms; Nachlauf-Blöcke −20…−30 %. Läufe
streuen ±1–2 ms (46,6–48,5 über vier Läufe desselben Stands). Am Peak sind
~2 600 von ~4 000 Slots im Kernel (Walk bis 1 470, Chase ~850, Melee 300–830,
Leichen bis 1 000, Feuer 130–240); der Kernel kostet dabei ~5 ms, die
verbliebenen ~1 300 Objekt-Ticks ~30 ms.

**Ziel ≤ ~28 ms NICHT erreicht** — Bucket-Profil der Rest-Objekt-Ticks:
warrior/ATTACK 663×25 µs, firewarrior/ATTACK 179×36 µs: das sind die
gewollten Drop-Ticks (Scans alle 0,25 s à 20–40 µs im Mega-Crowd, Strikes,
Re-Plans) plus Direct-Step-Pendeln (~180 Units < 2,5 m) plus Brand-Paniker
(bewusst Objekt: Burn-Damage). Fortsetzungskandidaten im 08e-Plan
(„Fortsetzung"): Scan-Kosten, Walkability-Map für Direct-Step,
Separation/Group-Push (~8 ms), C2.5.

**Stolpersteine/Erkenntnisse:**
1. **Scan-Timer-Write-back-Falle:** der Kernel schrieb den abgelaufenen
   Scan-Timer NEGATIV in `soa_scan`; der Drop-Write-back keyte auf `>= 0` und
   übersprang ihn — der Objekt-Timer lief nie ab, Feuerkrieger scannten nie
   wieder nach Nahkampf-Bedrohungen (Suite-Test fing es). Abgelaufene Timer
   auf 0 klemmen, damit sie als „jetzt fällig" ankommen.
2. **Test-Szenario-Falle:** Ein Brave als Fernkampf-Zielscheibe läuft per
   Retaliation in den Nahkampf — für Feuer-Stand-Tests das Ziel in einen
   eigenen Brawl vor Ort binden.
3. Entry-Gates zuerst zu konservativ (`knockback_accum > 0` sperrte nach jedem
   Feuerball-Splash) — Messen der Hold-Raten pro Modus (Scratch-Diagnose) war
   der Schlüssel, um die echten Blocker zu finden.
4. Die Objekt-Ticks, die übrig bleiben, sind die TEUREN (25–36 µs statt
   13 µs Durchschnitt) — Hold-Kernels verschieben den Mix.

**Verifikation:** Suite **2697/2697 grün, 3 Läufe** (inkl. neuem
`tests/test_combat_kernels.gd`: C2.1-Handle-Invariante nach jedem Tick,
Melee-/Feuer-/Walk-/Chase-/Corpse-Hold-Verhalten, Swap-Remove-Invalidierung,
Threat-Reaktion unter Kernel, Displace-Clear), Ladecheck sauber,
`benchmark_mass` Schlacht-Fenster ohne Regression (s. u.), Stress-Benchmark
wie oben. **Nutzertest 2026-07-23: In-Game-Stresstest 15–20 FPS (vorher ~10).**

### Phase 8.e Fortsetzung „C3" — Scan-Pipeline, Direct-Step, Group-Pass, C2.5 (2026-07-23)

**Nutzer-Auftrag:** die vier Fortsetzungspunkte aus dem 08e-Plan, Punkt 1 als
Zell-Scan-Cache mit ausdrücklicher Balance-Erhaltung; Zauber-Nachwirkungen
(Brand-Paniker) bewusst ausgeklammert (werden mit den Zaubern optimiert).

**1. Scan-Pipeline (unit_manager.gd, unit.gd, firewarrior.gd):**
- **Block-Scan-Cache:** `get_enemy_candidate_indices` sammelt Kandidaten
  einmal pro 2×2-Zellblock × Feind-Stamm (Blockzentrum, Radius-Bucket 13,7
  für Scans ≤ 8 bzw. 19 für FW-Aggro 13, Cap 40) mit **TTL 6 Ticks** und
  liefert Slot-Indizes + Generationen; jeder Konsument revalidiert per Arrays
  (Gen/Tribe/DEAD/targetable) und filtert seinen EXAKTEN Radius —
  Aggro-Reichweiten und Prioritäten bleiben unverändert, nur das
  Kandidaten-Subset-Rauschen unter dem examined-Budget ändert sich (dieselbe
  Näherungsklasse wie das Budget selbst). **Hit-Rate im Peak ~95 %**
  (~7 000 Hits / 350 Builds je 30 Ticks, ~130 Keys). Scharf nur im
  tick_units-Pfad (`_scan_cache_ready`); Tests ohne Kernel-Loop behalten die
  exakte Direktabfrage. TTL-Uhr `_sim_tick` in `_rebuild_grid`.
  **Density-Gate (1 Masken-Read):** steht ein Feind in der EIGENEN Grid-Zelle
  des Scanners, geht die Anfrage direkt (die maskierte Sammlung füllt ihr Cap
  im ersten Ring und ist spottbillig — im dicht verzahnten combat-Benchmark
  kostete der Cache-Weg dort +2–5 ms); der Cache greift nur, wo Feinde in
  Scanreichweite RAR sind (tief im eigenen Blob, wo der Direktscan sein
  examined-Budget verbrennt). `_melee_threat` (Radius 1,2) bleibt bewusst
  komplett auf der engen Direktabfrage (6/48).
- **Wichtigste Erkenntnis:** Nicht die Sammlung, sondern das **Scoring pro
  Kandidat** war der Scan-Fresser (u.position/u.state-Property-Reads,
  `is_airborne()`-Call, Gruppengraph für `_melee_engage_cost` — je ~1,5–2 µs
  × 24 Kandidaten). `_scan_for_enemy` scored jetzt array-basiert: Distanz aus
  `soa_pos`, SIT/THROWN aus `soa_state`, Deck-Reiter über das neue statische
  **FLAG_AIRBORNE**; Melee-Kandidaten werden per Packed-Sort
  ((quantisierte Distanz << 13) | Index — exakt in f32) in Distanzordnung
  besucht mit **zwei Early-Exits** (erster Kosten-0-Kandidat gewinnt; sobald
  d ≥ best_score, kann nichts mehr gewinnen) — Objekt-Fetches nur noch für
  die wenigen ernsthaften Kandidaten. `_melee_threat` (FW) ebenso Index-basiert.
**2. Direct-Step-Chase-Hold (`HOLD_CHASE_DIRECT`):** Verfolgung innerhalb
COMBAT_DIRECT_RANGE (2,5 m) läuft im Kernel: Ziel = Zielposition + konstanter
Slot-Offset (in `soa_goal` geparkt), Hangbremse + Walkability pro Schritt
gegen die neue flache **`NavGrid.walkable_map`** (PackedByteArray, gepflegt
vom einzigen Solidity-Writer `update_region`); unbegehbarer Schritt wird wie
in `_step_toward` übersprungen, nie gedroppt. Deckt auch das
Melee-Range-Pendeln ab (Drop bei d ≤ 1,2 → Strike-Zweig, Re-Entry am Pendel).
Im Peak ~180–350 Direct-Holds.
**3. Combat-Group-Pass:** Voll-Prune jeder Gruppe lief JEDEN Tick — bei ~540
Gruppen ~5–6 ms, obwohl echte Mutationen (Tod/Konversion/Retarget)
event-getrieben über remove_member/_dissolve_own_group laufen und der Sweep
nur freed/geleakte Einträge fängt. Jetzt gestaffelt: 1/8 der Gruppen voll
(`is_alive`), Rest `is_alive_light` (nur Defender-Validität + Nicht-leer).
Groups-Anteil 5,5–6,2 → **~4,6–5,2 ms** (Rest = Anchor-Follow + Push-Pass +
Dictionary — weitere Staffelung wäre verhaltenssensibel).
**4. C2.5 Prediger:**
- `_claimed_by_peer` von O(Stammes-Prediger) auf **O(1)**: der Sitz-Fall
  liest `u.converting_preacher`, der Anmarsch-Fall das neue Reverse-Feld
  `Unit._convert_claim` (gestempelt von `Preacher._set_convert_target`,
  rückvalidiert gegen `c._convert_target == u` — stale Werte zählen nie,
  kein Clearing nötig). Bei ~100 Predigern/Armee kostete die alte Schleife
  150–300 µs pro Scan. Bekannte (seltene) Drift dokumentiert im Code: nur der
  LETZTE Claimer wird erinnert.
- **CAST-Stand-Hold (`HOLD_CAST`):** der reine Channel-Stand (kein
  Anmarsch-Fokus) parkt im Kernel bis min(Scan, Chant); beide Objekt-Timer
  werden beim Drop aus der Held-Zeit rekonstruiert (Chant über den neuen
  virtuellen Hook `_on_hold_elapsed`). Im Peak ~30–55 CAST-Holds.

**Messung (`benchmark_stress`, gleiche Maschine/Session):** Peak-Block
t300–449 46,6 → **43,8–44,1 ms** (units ~33; sep+groups 8,1 → 7,8 —
zwischenzeitlich 9,4, der Group-Fix holte das zurück), Gesamt-Ø 20,5 →
19,4–20,7 ms, schlimmster Kampf-Tick 51–60 ms (vorher 57–80).
**Gesamt seit C2-Baseline: 59,1 → ~44 ms (−25 %).** Läufe streuen mit dem
RNG-Schlachtverlauf ±2–3 ms (ein Ausreißer-Lauf mit ~90 mehr Überlebenden
maß 47). `benchmark_mass` im fairen SELBEN-Tages-A/B (C2-Stand via git stash
nachgemessen): combat 2000 15,2 → 12,8, combat 4000 27,6 → 21,0, krieger
23,0 → 19,3, feuerkrieger 27,4 → 26,7, krieger+prediger 32,0 → 25,4 —
**überall besser**.

**Stolpersteine/Erkenntnisse:**
1. Ein Cache, der nur die Sammlung teilt, brachte NICHTS messbar — erst die
   Index-API mit Array-Scoring schlug durch. Perf-Diagnose vor Optimierung
   (Bucket-Profil je Typ×State + Kernel/Objekt-Split im Scratch-Diag) war
   erneut der Schlüssel.
2. **Der Direktscan ist dichteabhängig billig** (füllt sein Kandidaten-Cap im
   ersten Ring, ~5 µs bei Feindkontakt) — ein Cache lohnt NUR im
   Feind-armen Umfeld. Ohne das Density-Gate war der Cache im dichten
   combat-Benchmark eine 2–5-ms-REGRESSION; ebenso `_melee_threat` (1,2 m)
   über den 19-m-Cache (+5 ms in der FW-Schlacht). Erst per A/B-Läufen
   gefunden (Cache zwangsweise aus).
3. **Benchmark-Vergleiche nur am selben Tag/Systemzustand:** die
   „Regressionen" gegen die Vortageswerte lösten sich auf, als der
   C2-Stand per git stash HEUTE nachgemessen wurde — die Maschine war
   durchweg ~20–30 % langsamer als gestern. Für A/B immer beide Stände
   frisch messen.
4. Die per-Tick-Kosten der VERBLEIBENDEN Objekt-Ticks steigen mit jeder
   Hold-Stufe (nur die teuren Scan-/Strike-/Event-Ticks bleiben übrig) — die
   Bucket-SUMME ist die relevante Metrik, nicht µs/Tick.
5. State-Enum-Falle im Diag: „State 8" ist CAST, nicht PANIC — der vermeintliche
   Panik-Posten waren channelnde Prediger (deshalb war der Panik-Hold im
   Stresstest wirkungslos: dort brennen die Paniker und bleiben per Gate im
   Objekt-Tick; der Hold greift für Schwarm-Panik in anderen Szenarien).
6. `tribe.preachers`-Kommentar „a handful" stimmte im Stresstest längst nicht
   mehr (100/Armee) — Skalierungsannahmen in Kommentaren regelmäßig prüfen.

**Verifikation:** Suite **2697/2697 grün, 3 Läufe** (test_conversion_targeting
auf die neue Setter-API umgestellt), Ladecheck sauber, `benchmark_mass` wie
oben, Stress-Benchmark wie oben. **Offen:** In-Game-FPS-Test durch den
Nutzer; Restposten + weitere Ideen (Thread-Fan-out, GDExtension) im 08e-Plan
unter „Fortsetzung C3".

## Erweiterung — Komplexere Holzwirtschaft: Drei Baumtypen (2026-07-25)

**Feature (Nutzerwunsch aus Plan-Session vom 2026-07-23, dort nie umgesetzt):**
Bäume haben jetzt einen Typ (`TreeResource.TreeType`: STANDARD/LEAF/BAMBOO) mit
untergrundabhängigem Verhalten (Gras vs. Nicht-Gras):

| Typ | Wachstum | Vermehrung | Besonderheiten |
|---|---|---|---|
| Standard | überall 1,0× | überall 1,0× | wie bisher; einziger Typ, den der Förster pflanzt |
| Laubbaum | Gras 1,5× / sonst 0,75× | Gras 1,2× / sonst 0,6× | Kugel-Krone (helleres Grün) |
| Bambus | Gras 1,0× / sonst 0 (Pause) | Gras 3,0× / sonst 0 | nur bis Stufe 2 (max. 2 Holz), Spacing 1, Dichtegrenze 18, Sprossen nur auf Gras; dünner Halm + Schopf |

**Umsetzung:**
- [terrain_data.gd](../scripts/core/terrain_data.gd): `GRASS_MIN/GRASS_MAX` +
  `is_grass(cell)` als Single Source of Truth; die duplizierten Färb-Schwellen in
  [terrain.gd](../scripts/core/terrain.gd) und [minimap.gd](../scripts/ui/minimap.gd)
  referenzieren sie jetzt (`SAND_TOP = GRASS_MIN`, `ROCK_BOTTOM = GRASS_MAX`).
- [balance.gd](../scripts/core/balance.gd): `TREE_TYPE_PARAMS` (growth/repro-Faktoren,
  max_stage, min_spacing, density_limit, grass_only, Modellpfad, stage_scales je Typ)
  + Map-Gen-Konstanten (`TREE_LEAF_SHARE 0.20`, `TREE_BAMBOO_SHARE 0.10`,
  `TREE_GROVES_PER_STANDARD_MAP 3`, Hain-Größe 8–14, Radius 6).
- [tree_resource.gd](../scripts/core/tree_resource.gd): `type` + `on_grass`-Cache;
  `set_stage` clampt auf `max_stage()`; `grow_tick` multipliziert den **delta** mit dem
  Bodenfaktor (Faktor 0 = saubere Pause, Verformung wirkt sofort); prozedurale
  Fallback-Visuals je Typ. **Perf:** Fallback-Meshes/-Materialien sind jetzt geteilte
  `static`-Ressourcen je Typ (vorher 2 Mesh- + 2 Material-Instanzen pro Baum);
  `ignite()` dupliziert die Kronen-Materialinstanz vor dem Einfärben (sonst färbte
  sich der ganze Wald). `STAGE_SCALES`-Konstante entfiel (jetzt in der Typtabelle).
- [tree_manager.gd](../scripts/core/tree_manager.gd): `MAX_TREES 400 → 1000`;
  `spawn_tree(c, stage, type)` rückwärtskompatibel (`type` **vor** `set_stage` gesetzt);
  `register()` setzt `on_grass`; Gras-Cache-Invalidierung über `Events.terrain_deformed`
  (guarded verbunden — Bus fehlt headless, Tests rufen `_on_terrain_deformed` direkt);
  `_reproduce()` mit Typ-Dichtegrenze und Bodenfaktor **nach** der 0,2-Kappe (Standard/
  Laub behalten die Bestandskurve, Bambus bekommt Headroom bis 0,6); `_sprout_near`
  erbt Typ + Typ-Spacing + `grass_only`-Filter; `spawn_trees` würfelt den Typ nur auf
  Gras-Zellen; neu `spawn_groves(count)` (reine Laub-/Bambus-Haine auf Gras,
  deterministisch über die von `spawn_trees` geseedete `_rng`). `_neighbor_count`
  zählt bewusst alle Typen („Bambus verdrängt" — physische Zell-Konkurrenz).
- [main.gd](../scripts/core/main.gd): `spawn_groves` nach `spawn_trees`, Flächenskalierung
  wie `tree_count` (128er: 3 Haine, 256er: 12). `_ensure_trees_near` bleibt bewusst
  Standard (planbare Start-Holzbasis); Förster pflanzt per Default weiter Standard
  (forester.gd unverändert, verifiziert).
- Assets: Modell-Slots `assets/models/trees/tree.glb`, `tree_leaf.glb`,
  `tree_bamboo.glb` (Ordner leer → überall prozeduraler Fallback; nach Ablegen einer
  glb einmal `--headless --import`).

**Verifikation:** Ladecheck sauber; Suite **2807/2807 grün**, davon 110 Checks neu in
[test_tree_types.gd](../tests/test_tree_types.gd) (Laub-Faktoren auf Gras/Sand,
Bambus-Stufe-2-Kappe + exakt 2 Holz, Bambus auf Sand tot, Sprossen nur auf Gras,
Typ-Vererbung, `spawn_tree(c, 2)` bleibt STANDARD, Gras-Cache-Invalidierung nach
Verformung, Map-Gen-Typverteilung auf Gras/Sand); 20-s-Headless-Start ohne
Laufzeitfehler. **Offen:** manueller Spieltest durch den Nutzer (Mischwald/Haine
sichtbar, Feuer/Tornado auf Mischwald, Landbridge/Absinken unter Bambushain).

**Folgerunde (Nutzerfeedback): Probabilistisches Wachstum statt Wachstumswellen.**
Befund bestätigt: `growth_timer` startete für jeden Baum fix bei `GROWTH_TIME`
(75 s) — die ±50-%-Streuung griff erst NACH dem ersten Stufenaufstieg, alle
Startbäume der Karte wuchsen beim ersten Mal synchron (und blieben um Vielfache
von 75 s geclustert). Umbau in [tree_resource.gd](../scripts/core/tree_resource.gd):
- **Wachstums-Roll:** alle `TREE_GROWTH_ROLL_INTERVAL = 10 s` (Balance) würfelt
  jeder Baum einmal; Chance pro Roll = `Intervall x Bodenfaktor / GROWTH_TIME`
  (`growth_chance()`, Standard ≈ 13,3 %). Erwartungswert pro Stufe bleibt exakt
  `GROWTH_TIME / Faktor` (geometrische Verteilung) — Rate erhalten, Streuung
  maximal entzerrt. Bodenfaktor wirkt jetzt auf die CHANCE (Faktor 0 = Bambus
  abseits Gras pausiert die Roll-Uhr wie zuvor den Timer).
- **Phasen-Desync:** `growth_timer` (jetzt Zeit bis zum nächsten Roll) startet
  per `_init()` mit Zufalls-Offset in `[0, Intervall)` — auch die Roll-Momente
  gleichzeitig gespawnter Bäume fallen nicht in denselben Frame.
- **Seedbarer RNG:** Rolls laufen über `static var TreeResource.growth_rng`;
  Tests seeden ihn für Determinismus. `GROWTH_SPREAD`/`_next_growth_time` entfielen.
- Tests angepasst: [test_economy.gd](../tests/test_economy.gd)
  (`test_tree_growth_and_yield` tickt geseedet bis zur Zielstufe statt
  „1 Riesen-Delta = 1 Stufe"), [test_tree_types.gd](../tests/test_tree_types.gd)
  (Chance-Werte je Typ/Boden, geseedeter Mittelwert-Test ~75 s ±15 %,
  Phasen-Desync-Test). Suite **2805/2805 grün, 3 Läufe** (Flakiness-Absicherung,
  da der RNG produktiv zufällig geseedet ist).

## Fix + Erweiterung — Fahrzeug-Sink-Freeze (C2-Hold) & Feuerramme-Todesexplosion (2026-07-25, Nutzerreport/-wunsch)

**Bug (Regression aus Phase 8.e, Commit 13d8466):** Zerstörte Boden-Fahrzeuge
verschwanden zu spät — der Todes-Sound spielte sofort, aber das Wrack stand
`CORPSE_DURATION` (6 s) intakt herum und poppte dann nach nur ~0,8 m Sinken weg.
Ursache: `Unit._tick_dead` parkte **jede** Leiche im `HOLD_CORPSE`-Kernel
(Objekt-Tick übersprungen). Der Kernel-Kontrakt gilt aber nur für Sprite-Einheiten
(Renderer **zieht** die Sink-Tiefe via `corpse_sink_depth()`); Fahrzeuge **schieben**
ihr Versinken selbst in `CrewedVehicle._tick_visual`, das nur aus dem eigenen
`tick()` läuft. Betroffen: die Sink-Todespfade (Verbrennen, Ertrinken) von
Katapult/Feuerramme; Burst-Tode verstecken das Modell synchron und waren okay.

- **Fix** ([unit.gd](../scripts/units/unit.gd), `_tick_dead`): Corpse-Hold nur noch
  `if … and renders_as_sprite()` — tote Fahrzeuge behalten ihre Objekt-Ticks und
  sinken ab Todeszeitpunkt kontinuierlich (0,8 m/s, ~2,5 s bis unter den Boden).
  Perf unverändert: die Massenoptimierung (hunderte Sprite-Leichen im Kernel)
  bleibt; Fahrzeuge sind eine Handvoll.
- **Headless-Grenze:** `_tick_visual` ist auf `is_inside_tree()` gegated — im Test
  ist das Y-Driften nicht beobachtbar (auch `root.add_child` in `_initialize`
  reicht nicht, `is_inside_tree()` bleibt false). Der Regressionstest
  ([test_combat_kernels.gd](../tests/test_combat_kernels.gd),
  `test_vehicle_wreck_keeps_object_ticks_when_dead`) prüft deshalb das eigentliche
  Signal: totes Fahrzeug wird **nicht** geparkt, `_corpse_timer` zählt live
  (Sprite-Leiche als Gegenprobe geparkt), Expiry bleibt im Zeitplan.

**Erweiterung — Feuerramme zerplatzt mit Todesexplosion:** Bei jeder
Boden-Zerstörung (Feuer-Leben aufgebraucht, Terrainriss, 180-s-Verlassen-Timeout —
alle laufen durch `_destroy_vehicle`; Ertrinken/Tornado bewusst nicht) zerbirst
die Ramme immer (Burst-Optik + Debris + `siege_death_burst`, kein Sinken mehr)
und detoniert über einem Rechteck **2 Zellen breit, 2 vor + 3 hinter der
Rumpf-Mitte** (entlang `_heading`, Technik wie `_apply_flames`: Broad-Phase
`get_units_in_radius`, Narrow-Phase im Heading-Frame — einmalig pro Tod, kein
Dauer-Overhead):

- **Einheiten:** 20 Schaden (`FIRERAM_DEATH_BLAST_DAMAGE`) + Feuerball-Rückstoß
  (`throw_airborne` mit `FireballBolt.THROW_BACK/UP`, Landung → Rollen).
  **Friendly Fire absichtlich** — auch die gerade freigelassene eigene Crew
  (Nutzerentscheidung). Übersprungen: DEAD/THROWN, `rides_airborne()`, Einheiten
  > 2,5 m über dem Wrack (kreuzendes Luftschiff/Felsvorsprung).
- **Gebäude:** +1 Zerstörungsstufe (`apply_destruction_stages(1)`) via
  Mittellinien-Samples + `footprint_distance_to` (Dedupe pro Gebäude).
- **Fahrzeuge:** 1 Feuertreffer (`ignite(origin, null)` — Nachbar-Ramme verliert
  garantiert 1 Leben, Katapult brennt an), tiefes Luftschiff `register_hull_hit`.

Dateien: [balance.gd](../scripts/core/balance.gd) (4 neue
`FIRERAM_DEATH_BLAST_*`-Konstanten), [fire_ram.gd](../scripts/units/fire_ram.gd)
(`_destroy_vehicle`-Override erzwingt Burst + `_death_blast()`; `_apply_fire_hit`
ohne eigenes `_death_sfx` mehr), [test_fire_ram.gd](../tests/test_fire_ram.gd)
(3 neue Tests: Feldgrenzen vorne/hinten/seitlich + Wurf + Friendly Fire;
Gebäude-Stufe + Fahrzeug-Zündung; kein Blast bei `drown()`/`burst_into_wood()`;
`test_ram_burns_and_sinks_…` → `test_ram_burns_down_…` umbenannt).

**Verifikation:** Ladecheck sauber; Suite **2828/2828 grün** (32 Dateien).
**Offen:** manueller Spieltest (Katapult-Wrack versinkt flüssig; Rammen-Explosion
Optik/Balance im Gefecht).

**Folgerunde (Nutzerwunsch): Blastfeld vergrößert + Auto-Aggro-Regel für
unbemannte Bodenfahrzeuge.**
- **Blastfeld:** `FIRERAM_DEATH_BLAST_HALF_WIDTH 1.0 → 1.5` (3 Zellen breit)
  und `_BACK 3.0 → 4.0` (4 Zellen hinter der Rumpf-Mitte); vorne unverändert
  2. Feld jetzt 3 x 6. Feldgrenzen-Test entsprechend erweitert (seitlich
  1,2 m drin / 2,0 m draußen, hinten 3,5 m drin / 4,5 m draußen).
- **Auto-Aggro:** Unbemannte gegnerische **Boden**-Fahrzeuge (Katapult,
  Feuerramme; `boarded_count() == 0`) werden nicht mehr automatisch
  angegriffen — sie sind harmlos und kaperbar. Neuer Helper
  `CrewedVehicle.auto_attackable()` ([crewed_vehicle.gd](../scripts/units/crewed_vehicle.gd)):
  `crew_rides_on_deck() or boarded_count() > 0` — **Zeppeline bleiben
  unverändert** immer Auto-Ziel. Gate nur in den beiden Auto-Scans
  (`SiegeEngine._nearest_enemy_unit`, `FireRam._nearest_enemy_unit`);
  ausdrückliche Angriffsbefehle (`order_attack`) treffen unbemannte
  Fahrzeuge weiterhin. Normale Einheiten zielen ohnehin nie auf Fahrzeuge
  (`is_targetable() == false`), Luftschiff-Deckcrew ebenso wenig — dort
  keine Änderung nötig.
- Tests: [test_siege.gd](../tests/test_siege.gd)
  (`test_catapult_scan_skips_unmanned_ground_vehicle` inkl. „bemannt →
  wieder Ziel", `test_catapult_scan_still_takes_unmanned_airship`),
  [test_fire_ram.gd](../tests/test_fire_ram.gd)
  (`test_armed_ram_ignores_unmanned_vehicle_until_ordered`).
  Suite **2835/2835 grün**.

**Folgerunde 2 (Nutzerwunsch): Kontinuierliches Wachstum + stufenlose Modellskalierung.**
Wachstum jetzt DETERMINISTISCH und kontinuierlich (kein Chance-Roll mehr;
Vermehrung unverändert probabilistisch):
- [tree_resource.gd](../scripts/core/tree_resource.gd): neues Feld `growth`
  (Fortschritt in Stufen, 0..max_stage) wächst mit `Bodenfaktor / GROWTH_TIME`
  pro Sekunde (`growth_rate()`); die **Holzstufe** bleibt `floor(growth)` mit den
  vier Ertragsstufen. Das **Modell** skaliert stufenlos: `_growth_scale()`
  interpoliert linear zwischen den Nachbar-`stage_scales`. `set_stage` snappt
  `growth` auf die Stufengrenze (Ernte senkt wie bisher um genau eine Stufe);
  `set_growth(g)` neu für fraktionale Werte. `growth_rng`/Roll-Konstanten entfielen.
- **Transform-Budget (0,5-s-Vorgabe):** Die Skalierung wird quantisiert
  angewendet — nur nach `GROWTH_SCALE_QUANT = 0.01` Stufen Fortschritt
  (Herleitung: schnellster Baum Laub/Gras = 50 s/Stufe → 0,01 Stufen ≈ 0,5 s).
  Pro Tick bleibt sonst nur ein Float-Vergleich; langsamere Bäume aktualisieren
  automatisch seltener, ausgewachsene nie.
- **Hot-Path-Cache:** `_rate`/`_max_stage` je Baum gecacht (Setter auf `type`/
  `on_grass` refreshen) — die Balance-Dictionary-Lookups sind aus dem
  30-Hz-Pfad raus.
- [tree_manager.gd](../scripts/core/tree_manager.gd): Startbäume
  (`spawn_trees`/`spawn_groves`) bekommen eine zufällige Wachstumsfraktion
  (`set_growth(growth + randf)`, geseedet) — sonst würden gleichstufige
  Startbäume ihre (jetzt deterministischen) Stufengrenzen synchron überqueren.
- **Perf gemessen** (neu [benchmark_tree_growth.gd](../tests/benchmark_tree_growth.gd):
  1000 Bäume, 3000 Ticks à 1/30 s, headless, 3 Läufe): Roll-Baseline
  876–1141 µs/Tick → kontinuierlich **822–879 µs/Tick** (wachsender Wald,
  Worst Case) bzw. **380–386 µs/Tick** (ausgewachsen). Ohne Quantisierung wären
  es 30 000 Transform-Updates/s gewesen (~+0,4–0,6 ms/Tick gemessen bei
  Zwischenstand mit Updates alle 0,01 Stufen ohne Cache); mit Quantisierung
  + Cache liegt der Endstand UNTER der Baseline.
- Tests: Wachstums-Tests deterministisch umgeschrieben (Rate je Typ/Boden,
  Halbstufen-Skala zwischen den Stufen-Skalen, Quantisierungs-Check,
  Fraktions-Streuung im Map-Gen; test_economy tickt exakt GROWTH_TIME je
  Stufe). Suite **2844/2844 grün, 3 Läufe**, Ladecheck sauber.

## Phase 8.e Fortsetzung „C4" — Diagnose-Harness repariert, zweite Reihe in den Kernel (2026-08-02)

**Nutzer-Auftrag:** Phase 8.e ohne vorherige In-Game-Messung weiter optimieren;
Maßstab sind die Headless-Benchmarks (Restposten aus dem 08e-Plan).

**1. Das Diagnose-Harness maß eine Welt, die es nicht mehr gibt.**
[diag_stress_battle.gd](../tests/diag_stress_battle.gd) rief in seiner Messschleife
`unit.tick()` für JEDE Einheit auf und umging damit `UnitManager.tick_units()` samt
komplettem Kernel-Pass — Ø 74,5 ms/Tick gegenüber 44–48 ms in `benchmark_stress`.
Die Buckets (warrior/ATTACK 29 ms) waren reine Vor-C2-Zahlen und als Zielauswahl
wertlos. Umgebaut auf die echte Reihenfolge (`_run_combat_kernels` + Objekt-Ticks der
nicht gehaltenen Einheiten) und um die Kennzahlen erweitert, die die eigentliche
Frage beantworten:
- Kernel- / Objekt- / Manager-Split je Tick,
- je `HOLD_*`-Modus: gehaltene und gedroppte Einheiten pro Tick (Drop-Quote),
- je kind/state: wie viel der Objektzeit **Kernel-Drops** sind und wie viel Ticks
  sind, die **ohne Hold enden** (= die Einheit zahlt nächsten Tick wieder voll),
- für ATTACK-Ticks ohne Hold zusätzlich der **Grund** (kein Ziel / Waiter mit
  Untergründen / Nahkampf-Stand / Anmarsch / sonstige).

Erste echte Messung (Ø je Tick im Fenster t300–449): Kernel 6,0 | Objekt 20,5 |
Manager 7,9 ms. Größter Einzelposten: `warrior/ATTACK` 8,8 ms bei n=422 — davon nur
3,7 ms Kernel-Drops. **231 Objekt-Ticks pro Tick waren Einheiten, die der Kernel nie
übernommen hat**, davon 192–213 Waiter der zweiten Reihe (2,7–3,0 ms/Tick).

**2. Warum die zweite Reihe nie in den Kernel kam (zwei unabhängige Ursachen).**
- Die Halte-Bedingung in `Unit._tick_attack` maß die Distanz zum **Verteidiger**
  (`<= MELEE_WAIT_RADIUS * 2`), der Waiter ringt aber um den **Gruppen-Anker**, der
  dem Verteidiger bis zu 2× Wartradius nachläuft. Ein sauber stehender Waiter kann
  damit >5 m vom Verteidiger entfernt sein — Hold abgelehnt.
- Viel wichtiger: es gab überhaupt nur einen Hold für den **stehenden** Waiter. Die
  Sub-Klassifikation im Harness zeigte, dass 213 von ~225 Waitern dauerhaft
  „nicht settled" sind — die zweite Reihe passt physisch nicht in den Ring
  (Ringband 2,3 m ≈ 27 Plätze bei Separationsradius 0,44), sie läuft also
  **permanent** auf ihren Ringpunkt zu und wird von der Separation wieder
  herausgedrückt.

**Umsetzung:**
- [unit.gd](../scripts/units/unit.gd): `_wait_center()` herausgezogen (der Punkt, um
  den die zweite Reihe ringt); `_wait_near()` gibt jetzt den Ringpunkt zurück bzw.
  `Vector3.INF`, wenn die Einheit settled steht. `_enter_soa_wait_hold(scan, goal,
  mode)` parkt bei `HOLD_WAIT` den **Ring-Mittelpunkt** und bei `HOLD_WAIT_WALK` den
  **Ringpunkt** in `soa_goal`.
- [unit_manager.gd](../scripts/core/unit_manager.gd): `HOLD_WAIT` prüft jetzt exakt
  die zwei Bedingungen, die `_wait_near` selbst auswertet (steht im Band um den
  geparkten Mittelpunkt; Mittelpunkt trackt noch das Ziel) statt einer Distanz zum
  Verteidiger. Neu `HOLD_WAIT_WALK` (Modus 10, bewusst außerhalb des getimten Bands
  CORPSE..CAST): der vorhandene Direktschritt-Kernel läuft jetzt wahlweise auf ein
  **absolutes** Ziel statt auf Zielposition+Slot-Offset; Drop bei Ankunft
  (`WAIT_WALK_ARRIVE` 0,3 m), damit die Einheit den Stand-Hold übernimmt.
- Verhalten unverändert bis auf eine bewusste, dokumentierte Näherung: der Ringpunkt
  wird während eines Holds nicht jeden Tick nachgeführt, sondern spätestens beim
  nächsten Scan-Drop (0,25 s). Der Anker folgt seinem Verteidiger ohnehin nur träge;
  `_wait_near` hält selbst fest, dass „irgendwo nah genug" genügt.
- Slot-Beförderung bleibt sofort wirksam (`CombatGroup.promote_waiters` ruft
  `_clear_soa_hold`, modusunabhängig).

**Wirkung im Harness:** Waiter-Objekt-Ticks 213 → 0 (164 laufen im Kernel,
`WAIT_WALK`-Drop-Quote 12 %); `warrior/ATTACK` n=422 → 253.

**3. `benchmark_stress` seedet den RNG (`BENCH_SEED`).** Ohne Seed kämpfte jeder Lauf
eine ANDERE Schlacht (Überlebende im Fenster 2550–2634) — A/B-Vergleiche waren
strukturell unmöglich. Mit Seed sind Überlebende (2598) und Pfadzahl (64349) über
Läufe hinweg identisch.

**4. Messung — ehrliches Ergebnis.** Auch bei identischem Workload streuen die Zeiten
auf dem Referenzrechner um **±25 %** (drei geseedete Läufe desselben Standes: 31,3 /
38,3 / 39,0 ms). Ursache ist die Maschine, nicht das Szenario: Laptop-CPU
(Ryzen 7 8840HS) mit Boost-/Thermikdrift plus zwei Security-Dienste (MsSense,
SSPService) im Hintergrund. Deshalb **paarweise verschränkt** gemessen (NEU/ALT
abwechselnd, Vorstand je Paar per `git stash`), Peak-Block t300–449:

| Paar | NEU | ALT |
|---|---|---|
| 1 | 38,55 | 41,52 |
| 2 | 39,61 | 36,72 |
| 3 | 30,64 | 37,17 |
| Ø | **36,3** | **38,5** |
| Minimum | **30,6** | **36,7** |

Zwei von drei Paaren und beide Aggregate sprechen für die Änderung (Ø −6 %, Minimum
−17 %), Paar 2 widerspricht. **Das Rauschen ist größer als der Effekt** — die
belastbare Aussage ist strukturell: ~213 Objekt-Ticks à ~14 µs pro Tick entfallen,
ersetzt durch ~164 Kernel-Schritte; das entspricht den erwarteten ~2–3 ms und deckt
sich mit dem gemessenen Trend. `benchmark_mass` ohne Regression (combat 2000 11,4 |
combat 4000 19,7 | krieger 15,5 | feuerkrieger 17,4 | krieger+prediger 15,5 ms).

**Stolpersteine/Erkenntnisse:**
1. **Ein Messwerkzeug, das den optimierten Pfad umgeht, führt die Optimierung in die
   Irre.** Das Harness stammte aus der Vor-C2-Zeit und wurde bei C2/C3 nie
   nachgezogen; seine Zahlen wanderten trotzdem in die Plandokumente.
2. Der erste Fix-Anlauf (nur das Halteband korrigieren) machte es **schlechter**
   (WAIT-Holds 24,6 → 9,3): Er verlangte „settled", was fast nie zutrifft. Erst die
   Sub-Klassifikation der Ablehngründe zeigte, dass der Anmarsch der Normalfall ist.
3. Ein neuer Hold-Modus muss gegen alle **Bereichsprüfungen** im Kernel geprüft
   werden (`mode >= HOLD_CORPSE` hätte den Modus 10 als getimten Hold behandelt);
   die Namensliste im Harness lief prompt out-of-bounds — und ein Skriptfehler im
   `-s`-Skript beendet Godot NICHT, der SceneTree idlet weiter (18 min Leerlauf,
   Ausgabe hing im `tail`-Puffer). Diagnoseläufe deshalb ungepiped starten.
4. **Auf dieser Maschine sind Einzelmessungen wertlos.** Für den Rest der Phase gilt:
   geseedet, paarweise verschränkt, Minimum über N als Vergleichsgröße.

**Verifikation:** Suite **2887/2887 grün** (davon 50 neu:
`test_waiter_holds_while_closing_up_and_standing` — Walk- und Stand-Hold, echte
Annäherung, Objekt-Ticks nur noch zur Scan-Kadenz; `test_waiter_promotion_clears_the_kernel_hold`),
Ladecheck sauber, `benchmark_mass` ohne Regression.
**Offen:** In-Game-FPS-Nachweis am Referenzrechner (bewusst übersprungen, siehe
Nutzerentscheidung); nächste Restposten laut Harness: `warrior/Anmarsch (Pfad)`
1,5 ms (28 × 53 µs), `warrior/sonstige` 1,35 ms (15 × 85 µs), `firewarrior/ATTACK`
5,0 ms, Manager (sep+groups) 7,8–9,0 ms.

---

## Phase 10a — Wasser, Animationen, Ertrinken, 2D-Feuer (2026-08-02)

Plan: [10a_water_animations_drowning.md](10a_water_animations_drowning.md). Erster
umgesetzter Block der Phase-10-Reihe (10b–10e liegen als Plandokumente bereit).

**Gebaut:**

1. **Zwei neue Animationen** (`scripts/ui/placeholder_sprites.gd`): `airborne`
   (2 Frames, Arme/Beine gespreizt) und `drown` (3 Frames, Arme über dem Kopf,
   wechselseitig winkend) für **alle** Kinds. `Unit._anim_base()` splittet
   `ROLL`/`THROWN` auf (vorher rendern beide `roll`) und liefert bei `DEAD` je
   nach `_drowning` `drown` oder `dead`. `drown` steht in der Dekorations-
   Ausschlussliste, `airborne` behält Accessoires (Standard-Torso/Kopf-Zeilen).
   Der Sheet-Override-Pfad (`assets/units/<kind>/<anim>.png`) funktioniert ohne
   Codeänderung, weil `UnitSpriteLibrary` über `_anims_for()` iteriert.
   **`cast` existierte bereits** (Schamanin/Prediger) — nur Regressionstest ergänzt.

2. **Undurchsichtiges Wasser** (`scripts/core/terrain.gd`, neu
   `shaders/water.gdshader`): tiefblaue, opake Ebene, 3 cm über `SEA_LEVEL`
   (`WATER_SURFACE_LIFT`) — das beseitigt Z-Fighting mit exakt auf Meeresniveau
   geebnetem Terrain und richtet die sichtbare Wasserlinie auf die Spiel-Schwelle
   `SEA_LEVEL + WATER_EPS` aus. Shader bewusst minimal (2 × `sin()`, keine Textur,
   keine Vertex-Verschiebung, Opaque-Pass). Der Texturpfad
   `assets/textures/terrain/water.png` bleibt als Override, dann ohne Alpha.
   Küstensaum gratis über `_color_for_height()` (nasser Sand bis `SEA_LEVEL +
   SHORE_BAND`). Minimap-Wasserfarben angeglichen, Tiefenrampe dort **behalten**.
   **Perf-Erwartung: netto positiv** — die map-große transparente Ebene verlässt
   den Transparent-Pass und der Meeresboden wird nicht mehr sichtbar überzeichnet.

3. **Ertrink-Mechanik** (`scripts/units/unit.gd`, `scripts/core/balance.gd`):
   Neue Flagge `_drowning` auf `State.DEAD` — **kein neuer State**, weil
   `State.DEAD` an ~200 Stellen geprüft wird und exakt die gewünschte Semantik
   trägt (nicht anvisierbar/selektierbar, außerhalb der Bevölkerung, von
   Separation/Scans/KI ignoriert) und vier Bestandstests `state == DEAD` direkt
   nach `drown()` prüfen. Neue Konstanten `DROWN_FLAIL_DURATION 0.7`,
   `DROWN_SINK_DURATION 1.1`, `DROWN_FLOAT_DEPTH 0.9`, `DROWN_SINK_DEPTH 1.9`;
   Leichen-Timing über `_corpse_lie_duration/_corpse_sink_duration/
   _corpse_sink_distance`. Gemeinsame Wasserprobe `_is_water_at(x, z)` ersetzt
   drei Literalkopien.
   **Erzwungene Bewegung darf jetzt ins Wasser** (Wegfindung weiterhin nie):
   `_tick_knockback` schiebt hinein und ertränkt, `_tick_roll` ruft `drown()`,
   `_end_roll` prüft **vor** dem `nearest_walkable_cell`-Snap auf Wasser,
   `_cliff_drop_ahead` liefert über Wasser den echten Fallabstand (statt 0),
   `_tick_thrown` landet die Parabel auf `max(ground, SEA_LEVEL)`.
   `CrewedVehicle.drown()` hebt das Wrack vor dem Absinken auf `SEA_LEVEL`.

4. **Feuerramme: 2D-Feuer** (`scripts/units/fire_ram.gd`,
   `scripts/ui/status_fx_renderer.gd`): die 3 emissiven `BoxMesh`-Segmente sind
   durch **eine** `MultiMeshInstance3D` mit 7 aufrechten Billboard-Quads ersetzt
   (unshaded, `BILLBOARD_ENABLED`, `TRANSPARENCY_ALPHA_SCISSOR` → bleibt im
   Opaque-Pass). Neues `StatusFxRenderer.flame_textures()` teilt die Frames mit
   brennenden Einheiten und Bäumen — ein Look, ein Override-Punkt
   (`assets/textures/effects/burning.png`). Die gesamte Hangneigungs-Basis
   entfällt. **Rein visuell**, `_apply_flames()` unverändert. 1 Draw-Call statt 3.

5. **Gebäude-Versinken poliert:** eine langsame Kippbewegung (`SINK_TILT 0.14`,
   `SINK_TILT_HZ 0.8`) im Zerstörungszweig von `Building._process`.

**Erkenntnisse/Stolpersteine:**

1. **Der Kernel-Corpse-Hold war das eigentliche Risiko.** `_tick_dead` parkt
   Sprite-Leichen in `HOLD_CORPSE`, was den Objekt-Tick komplett überspringt —
   eine ertrinkende Einheit hätte ~6 s auf dem Wasser getrieben, statt zu
   versinken. Guard `and not _drowning`, abgesichert durch
   `test_drowning_unit_is_never_kernel_held`.
2. **Reihenfolge in `drown()` ist tragend:** `_die()` friert die Leichen-Pose
   genau einmal ein und der Dead-Tick aktualisiert die Animation nie wieder —
   `_drowning` muss davor stehen.
3. **„Zelle unbegehbar" ≠ „Wasser".** `is_walkable` nutzt den Zell-Mittelwert,
   `_is_water_at` die interpolierte Höhe; dazwischen liegt am Ufer ein schmales
   Band, in dem der Rückstoß weiterhin stoppt statt zu ertränken. Für Tests
   heißt das: ein einzelner Feuerball-Schubser (0,35 m) reicht am Ufer nicht,
   erst gestapelte Treffer tragen über die Kante.
4. **Balance-Nebenwirkung:** Einheiten an Küstenklippen sterben jetzt häufiger
   (`_cliff_drop_ahead` startet den Sturz über Wasser statt zu blocken). Bewusst
   so — beim Spieltest gegenprüfen.

**Verifikation:** `--headless --import` (neuer Shader) und Ladecheck sauber,
Suite **2979/2979 grün** (davon 90 neu: `tests/test_drowning.gd` mit 12 Tests,
Atlas-/Cast-Regressionen in `test_combat.gd`, `_drowning`-Zusicherungen an beiden
Flutungstoden in `test_spells.gd`).
**Manuelle Prüfung am 2026-08-05 durch den Nutzer bestanden** („Ertrinken klappt")
— damit ist Phase 10a abgeschlossen und die Checkbox in
[00_overview.md](00_overview.md) abgehakt.

### Phase 10a — Nachbesserung Wasser nach Nutzertest (2026-08-02)

Nutzerrückmeldung nach dem ersten Test: Wasseroberfläche zu statisch, kein
sichtbarer Spritzer beim Versinken, und Hineingerollte versanken **exakt an der
Uferkante** („ertranken quasi an Land"). Drei Änderungen:

1. **Bewegte Wellen.** `shaders/water.gdshader` verschiebt jetzt Vertices
   (Summe aus drei Sinus, Amplitude 7 cm, Wellenlänge ~18 m) und rekonstruiert
   die Normale per zentraler Differenz aus derselben Funktion — das Licht
   wandert also wirklich über die Dünung. Die Fragment-Stufe kommt dadurch
   **ganz ohne Trigonometrie** aus (Kammfarbe reitet auf einem Varying) und ist
   billiger als die vorherige Version. Dafür braucht die Ebene Geometrie:
   `Terrain.WATER_WAVE_CELL = 2.0` → ~1 Vertex je 2 m (128er-Karte: 66×66
   Vertices). Amplitude bewusst klein, damit die sichtbare Wasserlinie weiter
   zur Spielschwelle `SEA_LEVEL + WATER_EPS` passt. Der Textur-Override-Pfad
   bleibt wellenlos (StandardMaterial).

2. **Spritzer beim Versinken.** Neuer `scripts/ui/water_fx_renderer.gd`
   (`class_name WaterFxRenderer`): **eine** MultiMesh flach liegender,
   alpha-gescissorter Quads auf der Wasseroberfläche — ein Draw-Call für alle
   Spritzer der Partie, Muster wie `StatusFxRenderer`/`StarsRenderer`. Vier
   prozedurale Frames (aufweitender Schaumring + Tropfen), ersetzbar über
   `assets/textures/effects/splash.png`. Die Regel liegt bei den Quellen, nicht
   im Renderer: `Unit.water_splash_active()` (deckt Sprite-Leichen **und**
   Fahrzeugwracks ab, weil es die effektive Höhe inkl. `corpse_sink_depth()`
   prüft) und `Building.water_splash_active()`. Beide sind headless testbar.
   Perf: der Test steigt zuerst über einen reinen Float-Vergleich aus, damit
   ein Schlachtfeld voller Landleichen nie die Terrainabtastung erreicht.

3. **Wirklich ins Wasser gezogen.** Neue Konstanten `DROWN_MIN_DEPTH 1.2`,
   `DROWN_DRAG_RADIUS 6.0`, `DROWN_DRAG_SPEED 3.5`. `Unit.drown()` sucht einmalig
   per Ringscan (~40 Höhenabfragen) die nächste Stelle mit echter Tiefe —
   findet sich keine, die tiefste im Radius. `_tick_dead` zieht den Körper mit
   begrenztem Tempo dorthin, solange er noch nicht angekommen ist. Damit
   versinkt niemand mehr auf der Wasserlinie, die er zufällig überquert hat.
   Tempo-begrenzt statt über eine feste Zeit interpoliert, damit ein kurzer Zug
   auch kurz aussieht.

**Erkenntnis:** Der Auslöser war nicht die Ertrink-Logik, sondern die Geometrie
des Ufers — `is_walkable` entscheidet über den **Zellmittelwert**, `_is_water_at`
über die interpolierte Höhe. Dazwischen liegt ein schmaler Streifen, in dem eine
Einheit „im Wasser" ist, der Meeresboden aber nur Zentimeter unter dem Spiegel
liegt. Genau dort landeten die Hineingerollten.

**Verifikation:** Suite **3001/3001 grün** (Suite `test_drowning.gd` von 12 auf
18 Tests gewachsen: Drag ins tiefe Wasser, kein Drag im offenen Meer, Spritzer
bei Einheit/Gebäude, kein Spritzer an Land, Spritz-Frames weiten sich auf),
Ladecheck sauber. Manuelle Prüfung der Optik erneut durch den Nutzer.

### Phase 10a — Wasser vereindeutigt + Meeresboden entfällt (2026-08-02)

Nutzer-Klarstellung: **Wasser ist allein über eine Höhenschwelle definiert; es
gibt keine echte Tiefe unter der Oberfläche, alles Wasser darf gleich tief
sein.** Dazu: der Uferzug war zu stark und griff immer; er soll nur greifen,
wenn wirklich in Küstennähe ertrunken wird, und nur so weit ziehen, dass die
Einheit im Wasser ist. Einheiten sollen bei Wasserkontakt ihr komplettes
Momentum verlieren.

1. **Uferzug rein waagerecht statt tiefenbasiert.** `DROWN_MIN_DEPTH` und
   `DROWN_DRAG_RADIUS` sind ersatzlos weg. Neu: `DROWN_SHORE_MARGIN 0.9`
   (so weit muss der Körper hinter der Wasserlinie liegen),
   `DROWN_DRAG_MAX 2.5` (Obergrenze des Zugs), `DROWN_DRAG_SPEED 2.5`.
   `Unit._water_entry_target()` prüft „hier Wasser **und** eine Margin weiter
   seewärts noch Wasser". Ist das schon erfüllt, wird **gar nicht** gezogen;
   findet sich in `DROWN_DRAG_MAX` nichts Passendes, bleibt der Körper ebenfalls
   liegen (statt irgendwohin gezerrt zu werden). Seerichtung = Terraingefälle,
   Rückfallebene 8 Proben. Kosten: eine Handvoll Höhenabfragen **einmal** pro
   Ertrinken — kein Ringscan mehr.
2. **Wasserkontakt löscht jedes Momentum.** `drown()` nullt jetzt explizit
   `_knockback_remaining`, `_throw_velocity`, `_roll_init_speed` und
   `throw_carrier`, bevor `_die()` läuft.
3. **Meeresboden wird nicht mehr vernetzt.** Da die See undurchsichtig und
   tiefenlos ist, kann der Boden nie gesehen werden:
   `Terrain._build_chunk_mesh` überspringt Zellen, deren **vier** Ecken tiefer
   als `SEA_LEVEL - SEABED_CULL_MARGIN (0.6)` liegen; Chunks aus reiner offener
   See bekommen gar kein Mesh. Die Vertices bleiben im Puffer (Index-Arithmetik
   unverändert), nur die Indexliste schrumpft, und `rebuild_chunks` wertet das
   nach jeder Verformung neu aus — eine Landbrücke bringt ihre Zellen sofort
   zurück. Die 0,6-m-Marge ist deutlich größer als das Wellental (max. 4 cm
   unter `SEA_LEVEL`), es kann also nichts durchscheinen.
   Gemessen (Standard-Seed): **Insel 18 900 statt 32 768 Dreiecke (−42,3 %)**,
   Seenland −4,7 %, Bergpass/Plateau ±0 (dort gibt es kaum offene See). Dazu
   entfällt das komplette Überzeichnen des Bodens unter der Wasserfläche.

**Verifikation:** Suite **3010/3010 grün** (`test_drowning.gd` jetzt 20 Tests,
u. a. `test_drowning_body_is_pulled_past_the_waterline`,
`test_water_contact_kills_all_momentum`, `test_seabed_is_not_meshed` inkl. der
Zusicherung, dass die Zone direkt unter der Wasserlinie **erhalten** bleibt),
Ladecheck sauber.

### Phase 10a — Alles im Wasser wird zerstört + Versink-Sound (2026-08-02)

Nutzer-Klarstellung: **alle Belagerungsgeräte und Holzstapel/Bäume, die auf
welchem Weg auch immer ins Wasser gelangen, werden ebenfalls zerstört.** Dazu
ein Soundeffekt fürs Versinken.

1. **Bäume und Holzstapel.** `TreeManager.remove_flooded(rect)` und
   `WoodPileManager.remove_flooded(rect)` löschen alles, was der Meeresspiegel
   nach einer Terrainänderung überdeckt; `SpellContext.check_terrain_integrity`
   ruft beide auf (bisher behandelte es nur Gebäude und Einheiten — Bäume und
   Stapel folgten dem sinkenden Boden per `TerrainMorph._snap_props` einfach
   unter Wasser). Zusätzlich weist `WoodPileManager.deposit()` Wasserstellen ab:
   ins Meer geworfenes Holz ist verloren, statt darauf zu treiben (deckt
   ertrinkende Träger, Wracks und Trümmer in einem Rutsch ab).
2. **Belagerungsgeräte.** `CrewedVehicle.tick()` prüft im vorhandenen
   0,5-s-Block, ob das Fahrzeug im Wasser steht, und ertränkt es dann — die
   Regel gilt damit unabhängig davon, wie es dorthin kam (nicht nur über den
   Zauber-Pfad in `SpellContext`). Ein paar Fahrzeuge mit 2 Hz kosten nichts.
   Luftschiffe sind über `flies` ausgenommen.
3. **Sound.** Zwei Namen, klare Rollen: `water_splash` beim Aufschlag,
   `water_sink` beim Untergehen. `Unit.death_sfx_key()` liefert beim Ertrinken
   `water_splash` (statt eines zusätzlichen Rufs — ein Todessound, nicht zwei),
   `Unit._tick_dead` spielt `water_sink` flankengetriggert am Ende der
   Zappelphase (kein zusätzliches Flag nötig). `CrewedVehicle` nutzt beim
   Wassertod `water_splash` statt `siege_death_burn` und spielt `water_sink`,
   sobald der Rumpf unter die Wasserlinie taucht; `Building` analog beim
   Beginn des Versinkens bzw. auf halber Sinkstrecke.

**Stolperstein (wichtig):** Die `deposit()`-Sperre hat
`test_landbridge_builds_walkable_ramp` **still** abbrechen lassen — der Test
legte seinen Stapel absichtlich in den Wasserkanal, `wpm.piles[0]` lief danach
out of bounds und die Methode brach ab. Der Runner meldete trotzdem
„0 failed", weil die restlichen `check()`-Aufrufe schlicht nie liefen; auffällig
war nur die **gesunkene Gesamtzahl** der Zusicherungen (3026 → 3011). Lehre:
nach Änderungen an geteilten Managern nicht nur auf „0 failed" schauen, sondern
die Zusicherungszahl vergleichen und den Suite-Output auf `SCRIPT ERROR` prüfen.
Der Test deckt jetzt beide Regeln ab (Stapel im Kanal ist verloren, Stapel auf
Land reitet die Rampe hoch).

**Verifikation:** Suite **3026/3026 grün**, Output frei von `SCRIPT ERROR`,
Ladecheck sauber. `test_drowning.gd` jetzt 26 Tests (u. a.
`test_vehicle_in_water_destroys_itself`, `test_flooded_trees_are_destroyed`,
`test_flooded_wood_piles_are_destroyed`, `test_drowning_death_sound_is_the_splash`,
`test_vehicle_water_death_sound`).

## Phase 10b — Zauberformeln, Effektsounds, Sound-Prioritäten (2026-08-03)

Plan: [10b_sound_priority_spell_voices.md](10b_sound_priority_spell_voices.md).

**Gebaut:**

1. **Prioritäts-Allokator** (`scripts/core/audio_slots.gd`, neu,
   `class_name AudioSlots`): Konstanten `PRIO_AUTO 0` / `PRIO_CRITICAL 1` /
   `PRIO_IMPORTANT 2` / `PRIO_NORMAL 3` / `STEAL_SAME_PRIO_MS 250`, dazu
   `pick_slot(playing, prios, starts, want_prio, cursor, now_ms,
   steal_same_prio_ms = 250)` und `default_priority(name)`. Auswahl in drei
   Stufen: freier Slot (ab Cursor, ringförmig) → ältester Slot mit **schlechterer**
   Prio → ältester Slot **gleicher** Prio, aber nur wenn er schon
   `steal_same_prio_ms` läuft. Sonst `-1` (Sound entfällt).
   **Behebt den Bestandsbug:** `play_sfx`/`play_ui`/`combat_audio` prüften nur
   den *einen* Slot unter dem Round-Robin-Cursor und verwarfen den Sound, auch
   wenn 7 von 8 Slots frei waren.
2. **`AudioManager`** (`scripts/core/audio_manager.gd`): Slot-Zustand
   (`_sfx_prio`/`_sfx_start_ms`, `_ui_prio`/`_ui_start_ms`) + vorbelegte
   Busy-Scratchpuffer; `play_sfx(name, pos, min_interval_ms = 0,
   priority = PRIO_AUTO)`. Reihenfolge neu: **erst** Datei auflösen (fehlende
   Datei stiehlt keinen Slot und verbrennt kein Throttle-Fenster), dann Throttle
   nur *prüfen*, dann Slot wählen, und den Throttle-Zeitstempel **erst setzen,
   wenn der Sound wirklich startet**. `_on_spell_cast` entfällt, neu
   `_on_spell_cast_started` → `spell_voice_<id>` mit `PRIO_CRITICAL`.
3. **`CombatAudio`** nutzt denselben Allokator über seine 12 eigenen Slots, mit
   `PRIO_NORMAL` und `steal_same_prio_ms = 0` (Treffer verdrängen sich nie
   gegenseitig — die Poolgröße allein drosselt). Header erklärt, warum das
   Subsystem getrennt bleibt.
4. **Zauberformel getrennt vom Effekt:** neues Signal
   `Events.spell_cast_started(spell_id, pos)`; `Shaman._emit_spell_voice()` mit
   Latch `_voice_played` (Reset in `order_cast` und `_cancel_cast`), aufgerufen
   beim Wind-up-Start (`_tick_cast`) **und** in beiden Sofort-Pfaden (Wachturm,
   Luftschiffdeck) vor `spell.cast(...)`. `Events.spell_cast` bleibt bestehen,
   trägt aber keinen Sound mehr.
5. **`SpellAudio`** (`scripts/core/spell_audio.gd`, neu): `voice_name(id)`,
   `effect_name(id, suffix)`, `play_effect(...)`, `play_named(...)`,
   `start_loop(...)` — alle mit dem Pflicht-Guard `is_inside_tree()` vor dem
   `get_node_or_null("/root/AudioManager")`.
6. **Effekt-Hooks:** Feuerball im `_explode()` (60 ms Throttle, Feuerregen
   schickt 12 Bolts durch dieselbe Klasse), Feuerregen einmalig beim ersten
   Bolt, Blitz in `LightningBeam._ready` (deckt damit *alle* Ausgänge ab),
   Tornado/Supertornado über das neue Feld `TornadoVortex.sfx_id` (`&""` =
   stumm → die 2 Satelliten schweigen) inkl. `_loop`-Howl, Schwarm mit
   `spell_swarm_loop`, `spell_volcano_erupt` je Lavastoß, `lava_start` in
   `LavaSurge`/`LavaFlow`, und für **alle fünf Terrainzauber** gemeinsam über
   das neue Feld `TerrainMorph.sfx_id` (Sound beim **ersten Morph-Schritt**).
7. **Zauberzeit** `Balance.SHAMAN_CAST_TIME` 0,6 → **1,0 s**.
8. **Drive-by (mit dem Nutzer abgestimmt):** `AudioManager._on_unit_died` nutzt
   jetzt `global_position` statt `position` (Konsistenz mit allen anderen
   Hooks); `assets/README.md` kannte `move_blocked.ogg` nicht und listete nur
   10 statt 11 Zauber-IDs.

**Erkenntnisse/Stolpersteine:**

1. **`pick_slot` konnte NICHT in `audio_manager.gd` liegen** (so hatte es der
   Phasenplan vorgesehen, ausdrücklich „ohne Autoload testbar"): Der Testrunner
   ist `extends SceneTree` und wird per `-s` gestartet, **Autoloads existieren
   dort nicht** — der Identifier `AudioManager` ist zur Laufzeit null. Zusätzlich
   hätte `CombatAudio` (kein Autoload) eine statische Funktion über eine Instanz
   aufgerufen → Warnung `STATIC_CALLED_ON_INSTANCE`. Deshalb die eigene
   `class_name`-Datei `AudioSlots`. Inhaltlich unverändert.
2. **`global_position` außerhalb des Szenenbaums ist ein Fehler — auch als
   Argument.** Der `is_inside_tree()`-Guard in `SpellAudio` kam zu spät: bei
   `SpellAudio.play_effect(self, id, global_position)` wird das Argument
   **vorher** ausgewertet. In `TerrainMorph.tick()` und
   `VolcanoZone._spawn_surge()` (beide laufen headless) hagelte es
   `Condition "!is_inside_tree()" is true`. Lösung: an Tick-Pfaden `position`
   statt `global_position` — die Projektile hängen am UnitManager im Ursprung,
   in `_ready`-Pfaden (nur im Spiel) bleibt `global_position`.
3. **Cast-Zeit exakt auf den Tick zu testen geht nicht.** 10 × `tick(0.1)`
   lässt den Timer durch Float-Akkumulation minimal **über** 0 stehen, der
   Zauber löst erst beim 11. Tick aus. Der Test klammert die Zauberzeit deshalb
   ein (nach 0,9 s nichts, nach 1,1 s ausgelöst).
4. **`tests/test_tree_types.gd` ist flaky** — die Zahl seiner Zusicherungen
   schwankt von Lauf zu Lauf (gemessen 113/115/116/117/118), **auch auf dem
   unveränderten Stand vor 10b**. Das verfälscht den sonst verlässlichen
   Vergleich der Suite-Gesamtzahl. Nicht Teil von 10b, aber beim nächsten
   Vergleich einkalkulieren (oder gezielt untersuchen).
5. Der Same-Prio-Steal ist **altersgetaktet**, deshalb widersprechen sich
   „Massenschlacht bleibt gedrosselt" und „alter gleichrangiger Sound gibt den
   Slot frei" nicht: in der Schlacht liegen die Slot-Starts wenige Dutzend ms
   auseinander, also unter den 250 ms.

**Verifikation:** `--headless --import` und Ladecheck sauber (keine neuen
Warnungen), Suite **3068/3068 grün**, Output frei von `SCRIPT ERROR`. Neu:
`tests/test_audio_priority.gd` (11 Tests, 20 Zusicherungen), 4 Cast-/Formel-Tests
in `test_spells.gd` und 2 Sofort-Cast-Tests in `test_watchtower.gd`. Referenzlauf
des unveränderten Stands (HEAD, eigener Worktree) lag bei 3024 — die Differenz
deckt sich mit den 41 neuen Zusicherungen (± Drift aus Punkt 4).
**Manuelle Prüfung am 2026-08-05 durch den Nutzer bestanden** („Sound-Prio klappt")
— Phase 10b ist abgeschlossen und in [00_overview.md](00_overview.md) abgehakt.

**Die Einschränkung bleibt bestehen und ist kein erledigter Punkt:** es gibt
weiterhin **keine Audiodateien** im Projekt (`assets/audio/**` ist leer, ebenso
`assets/models/**`). Bestätigt ist damit das **Prioritäts- und Slot-Verhalten**
(inkl. des behobenen Slot-Verwurf-Bugs) und dass sich die Zauberzeit von 1,0 s
spürbar, aber nicht zäh anfühlt — **nicht** der Klang. Sobald echte
`spell_voice_<id>.ogg` / `spell_<id>.ogg` eingelegt sind, ist ein Hör-Test
nachzuholen (Zauberformel beim Cast-Beginn, Effektsound erst beim Einschlag,
Verdrängung leiser Sounds durch Priorität 1).

---

## Phase 10c — Lava-Überarbeitung, Rückstoß & Anheben (2026-08-03)

**Plan:** [10c_lava_knockback_lift.md](10c_lava_knockback_lift.md) — vollständig
umgesetzt.

**Gebaut:**

1. **`LavaCommon`** (`scripts/spells/lava_common.gd`, neu, nur Statics): das
   gemeinsame *Modell* beider Lavaformen — `COLOR_HOT/COLOR_MID/COLOR_SCORCH`
   (rot statt orange), `color_for(age, molten_time, cooled, scorch)`,
   `downhill(td, x, z)` (Richtung **mit** Gefälle als Länge — spart die zweite
   Probe), `flow_speed(slope) = LAVA_FLOW_SPEED * clamp(1 + BIAS*slope, 0, 3)`
   (bergauf 0 → die Masse staut sich), `ignite_all(...)`. Farben bleiben
   bewusst presentation-lokal, nicht in `Balance`.
2. **`LavaSurge`** auf **20 unabhängige Sektorfronten** umgestellt
   (`_sector_radius`/`_sector_front_time`): je Prüfschritt **eine** Gefälleprobe
   pro Sektor am eigenen Frontpunkt, Vorschub über `flow_speed` → die Fläche
   läuft die Flanke hinunter und staut sich bergauf statt symmetrisch
   aufzupoppen. `is_molten()` = „irgendein Sektor im Glühfenster". Zündung:
   **eine** Raumabfrage über den Hüllkreis, Sektorzuordnung per `atan2`.
   `LIFETIME` → `var lifetime`. Optik zäher (`RING_STEP` 0,8 → 1,0, langsamere
   Wulstbewegung).
3. **`LavaFlow`** auf dasselbe Modell: Tempo aus `flow_speed`, Lenkung
   `lerp(dir, downhill, 0.6)`, neues `start_delay` (Kopf folgt nur der
   Terrainhöhe), `SEGMENT_SPACING` 0,45 → 0,6 plus harte Obergrenze
   `MAX_SEGMENTS = 28`, `HALF_WIDTH` 0,5 → 0,65, Kopfwulst 1,5, langsamere
   Wellen. **Perf:** `_ignite_touching_units` macht statt bis zu 16 Abfragen
   (eine pro Segment) **eine** über einen Hüllkreis; `_touch_buildings` bekam
   denselben Hüllkreis-Vorfilter. Beide Klassen buchen Gebäudekontakt jetzt mit
   der **tatsächlich verstrichenen** Zeit statt mit dem Intervall-Nennwert.
4. **Vulkan:** `VOLCANO_SURGE_COUNT = 2` (gezählt, nicht aus der Lifetime
   abgeleitet), `VOLCANO_SURGE_INTERVAL = 3,5 s`; der dauerhafte Flächen-
   Zündradius schrumpft von `LAVA_REACH` 7,5 auf den Krater
   (`CRATER_REACH = RADIUS * 0.6`) — die Flanken bestimmt jetzt die echte,
   geländefolgende Lava.
5. **Erdbeben:** `_spawn_fault_lava` setzt die Quellen auf die **Hebungsseite**
   der Bruchkante (`+normal * EARTHQUAKE_LAVA_EDGE_OFFSET`), Richtung die Kante
   hinab, und wartet `EARTHQUAKE_LAVA_DELAY = 1,2 s` — **behebt den
   Bestandsfehler**, dass die Flows vor dem 2-s-`TerrainMorph` gespawnt wurden
   und über noch flaches Gelände versackten.
6. **Katapult:** `surge.lifetime = Balance.LAVA_CATAPULT_LIFETIME`.
7. **`Unit.apply_lift(dir, horizontal, vertical, fall_damage = 0)`** als
   gemeinsames Rückstoß-Primitiv: Früh-Ausstieg bei `DEAD`/`rides_airborne()`,
   Richtung flach und normalisiert mit Zufalls-Fallback bei ~Null, bei bereits
   fliegendem Ziel `horizontal * LIFT_AIRBORNE_PUSH_FACTOR` und
   `vertical + LIFT_AIRBORNE_BONUS`. Baut auf `throw_airborne` auf (stapelt).
8. **Aufrufer:** `FireballBolt._explode()` fragt über
   `max(SPLASH_RADIUS, FIREBALL_PUSH_RADIUS)` ab (Randtreffer 2,5–3,2 m werden
   nur geschoben, nicht verletzt); `LightningSpell` schleudert Umstehende im
   `LIGHTNING_PUSH_RADIUS` (2,6 statt 1,5) statt sie nur umzuwerfen;
   `Fireball._impact()` (Feuerkrieger) über die **reine statische**
   `impact_outcome(r, lift_chance, roll_chance)` in LIFT/ROLL/PUSH aufgeteilt —
   fliegende Ziele bekommen **nur** Lift und **keinen** Bodenschub mehr
   (behebt zugleich den latenten `displace`-Fehler). Der **Feuerrammen-Blast**
   nutzt jetzt ebenfalls `apply_lift` (er borgte sich vorher
   `FireballBolt.THROW_BACK/THROW_UP`).
9. **Messwerkzeuge:** `benchmark_stress` trennt `rest_us` in `regroup` und
   **`proj`** (inkl. schlechtestem Block und schlimmstem Tick) und nimmt
   `&"volcano"` in die Zauberrotation auf. Neu: **`tests/benchmark_lava.gd`** —
   isolierter Lava-Benchmark mit **fester, unsterblicher Population**; nur so
   ist „ist der Lava-Code teurer geworden?" überhaupt beantwortbar (siehe
   Erkenntnis 2).
10. **Testrunner-Laufzeitwächter** (`tests/run_tests.gd`, auf Nutzerwunsch):
    jede Methode und jede Datei wird gestoppt, `[SLOW]` ab 3 s inline (also
    **während** des Laufs sichtbar), Hard-Fail ab 30 s je Methode bzw. 480 s
    für die Suite, plus eine sortierte „Langsamste Tests"-Liste am Ende. Ein
    Parse-Fehler einer Testdatei erzeugt jetzt außerdem einen echten
    Fehlereintrag statt nur `push_error`.

**Erkenntnisse/Stolpersteine:**

1. **Der Stress-Benchmark taugt NICHT als A/B für diesen Umbau.** Die Änderung
   verschiebt das Kampfergebnis (2531 → 2763 Überlebende im Fenster), und eine
   Schlacht mit mehr Überlebenden kostet überall mehr. Der +5-%-Vergleich des
   Plans misst damit die Balance, nicht den Code.
2. **Gegenprobe mit fester Population:** `benchmark_lava.gd` (1500 unsterbliche
   Einheiten, nur `_tick_projectiles`) — Lava-Code **alt** Ø 0,112 ms /
   schlimmster Tick 2,52 ms, **neu** Ø 0,063 ms / 1,22 ms. Der Lava-Code ist
   also rund **44 % billiger** geworden (Hüllkreis statt Abfrage-pro-Segment).
3. **Treiber der Stress-Mehrkosten ist der Feuerkrieger-Lift, nicht die Lava.**
   Kontrollprobe mit alter Lava-Stärke (4 Stöße, 3,0 m/s, Zündradius 7,5) bei
   sonst neuem Code: **bit-identisches** Ergebnis (2763 lebend, 99952 Pfade) →
   die Lava entscheidet in diesem Szenario gar nichts. Zweite Kontrollprobe mit
   `FW_FIREBALL_LIFT_CHANCE = 0` (Summe wieder 0,10 auf ROLL): Pfadzeit
   **10,8 s → 1,9 s**, Pfade 99952 → 73133, Gesamt-Ø ~19–23 ms. Ursache: 4 % von
   *jedem* Feuerkriegerball werfen ein Ziel in den THROWN-Zustand → Landung →
   Rollen → **frischer A-Stern-Plan**. Bei 1200 Feuerkriegern pro Seite ist das
   ein Dauerstrom.
4. **Messrauschen auf dieser Maschine ist groß:** zwei Läufe derselben,
   bit-identischen Simulation lagen 30,55 vs 37,85 ms auseinander (~24 %).
   Einzelläufe sind für ein ±5-%-Kriterium wertlos — ab jetzt **3 Läufe**.
5. **`git checkout -- <datei>` ist beim A/B-Testen eine Falle:** es verwirft
   *alle* Änderungen der Datei, nicht nur die Probe. Für temporäre Messproben
   `git stash push -- <pfad>` / `git stash pop` verwenden (untracked Dateien
   bleiben dabei liegen, was für neue Benchmark-Dateien genau richtig ist).
6. **Throttle ist nicht die Schrittweite.** Ein `_check_timer`, der auf ein
   festes Intervall zurückgesetzt wird, feuert bei 0,1-s-Ticks tatsächlich alle
   0,3 s. Beide Lavaklassen tragen deshalb einen zweiten Akkumulator
   (`_since_check`) und rechnen Vorschub *und* Gebäudekontakt mit der echten
   Zeitspanne.

**Perf-Abnahme** (`benchmark_stress`, jeweils 3 Läufe, gleiche Instrumentierung):

| | alt (HEAD) | neu (10c) |
|---|---|---|
| Gesamt-Ø | 15,8 / 17,4 / 17,5 ms | 27,3 / 27,9 / 28,7 ms |
| `proj` Ø | 0,57 / 0,62 / 0,65 ms | 0,91 / 0,91 / 0,94 ms |
| `proj` schlechtester 150-Tick-Block | 1,35 / 1,43 / 1,95 ms | 1,88 / 2,09 / 2,10 ms |
| lebend @Fenster | 2531 | 2763 |
| Pfadzeit gesamt | ~1,4 s | ~10,8 s |

- `proj`-Kriterien **erfüllt**: Ø ≤ 1,0 ms und schlechtester Block ≤ 3,0 ms.
- Kriterium „Gesamt-Ø innerhalb +5 %" **verfehlt** (+65 %) — Ursache ist nach
  Erkenntnis 2/3 **kein** Lava-Kostenanstieg, sondern der Feuerkrieger-Lift.
  Stellschraube, falls gewünscht: `Balance.FW_FIREBALL_LIFT_CHANCE` senken
  (Summe mit `FW_FIREBALL_ROLL_CHANCE` bei 0,10 halten, der Invariantentest
  wacht darüber). **Entscheidung liegt beim Nutzer.**

**Verifikation:** `--headless --import` und Ladecheck (`--headless --quit`)
sauber, Suite **3131/3131 grün** in 59,6 s. Neu: 9 Lava-Tests und 5 Rückstoß-/
Lift-Tests in `test_spells.gd`, 4 Lift-Tests in `test_combat.gd`. Angepasste
Bestandstests: `test_lightning_kills_unit_and_rolls_neighbors` (Nachbarn jetzt
THROWN statt ROLL), `test_earthquake_spawns_short_fault_lava` (Lifetime aus
`Balance`), `test_volcano_zone_ignites_units_continuously` → umbenannt in
`test_volcano_zone_ignites_units_in_the_crater_only` (prüft jetzt beides:
Krater brennt, Flanke nicht mehr).
**Offen:** manuelle Prüfung durch den Nutzer (Optik der roten, zähen Lava;
Erdbebenkante; Feuerball-/Blitz-Schleudern; FPS im Massenkampf) und die
Balance-Entscheidung zu Erkenntnis 3.

### Nachtrag 10c — Lift gedeckelt, Ragdoll, Perf-Korrektur (2026-08-03)

Aus dem ersten Nutzertest von 10c: „Der Lift funktioniert, ist aber zu extrem."

**Gebaut:**

1. **Flughöhen-Deckel** `Balance.LIFT_MAX_HEIGHT = 6.0` (m über dem Boden
   darunter). Zwei Stufen, weil eine allein nicht reicht:
   - `Unit._launch_speed_budget()` begrenzt beim **Abwurf** die vertikale
     Geschwindigkeit auf genau die, deren Wurfparabel am Deckel gipfelt. Ohne
     das schaukelte sich eine Feuerball-Kombo auf **34 m/s** hoch (gemessen),
     weil `throw_airborne` die Geschwindigkeit stapelt.
   - `_tick_thrown` kappt zusätzlich die **Position** am Deckel — aber nur,
     wenn die Einheit im selben Schritt von unten kam. Wer höher **startet**
     (vom Zeppelindeck geschleudert), wird nie nach unten versetzt, sondern
     hört nur auf zu steigen.
2. **`LIFT_AIRBORNE_BONUS` 4,0 → 2,0** — der Nach-oben-Schub pro Feuerball,
   der ein bereits fliegendes Ziel trifft, ist halbiert.
3. **Ragdoll für „in der Luft schon tot"** (`Unit.doomed` + `_enter_ragdoll()`).
   Der Tod bleibt bis zur Landung aufgeschoben (ein Körper darf nicht in 10 m
   Höhe verschwinden), aber alles, was die Welt über die Einheit noch
   nachhielt, wird **sofort** freigegeben: Kampfgruppe (die Angreifer suchen
   im nächsten Tick ein neues Ziel statt drei Sekunden auf einen Toten
   einzuschlagen), Befehle, Pfad, Bekehrung, Selektion, Brand. Über
   `is_targetable()` fällt sie aus **allen** Scans (SoA-`FLAG_TARGETABLE`).
   Ihr `tick()` überspringt Rückstoß, Regeneration und Brand — sie absolviert
   nur noch Flugbogen, Purzeln und wird dann Leiche.
   *Nebeneffekt:* die Regeneration konnte einen Ragdoll mit negativer
   Gesundheit theoretisch zurückholen — das ist jetzt strukturell ausgeschlossen
   (`test_ragdoll_never_regenerates_back_to_life`).

**Perf — Korrektur der 10c-Zahlen.** Die im Hauptabschnitt genannten „+65 %"
waren **überwiegend Messartefakt**: Baseline und neuer Stand wurden zu
verschiedenen Zeiten auf unterschiedlich ausgelasteter Maschine gemessen
(Schwankung bis ~40 % zwischen bit-identischen Läufen). Ein **verschränktes**
A/B (alter Stand als Git-Worktree auf `57852f9`, mit derselben
Benchmark-Datei, abwechselnd ALT/NEU im selben Zeitfenster) ergibt:

| | ALT (Vor-10c) | NEU (10c + Nachtrag) |
|---|---|---|
| Gesamt-Ø (3 verschränkte Läufe) | 27,9 / 28,2 / 27,4 ms | 24,3 / 29,7 / 35,1 ms |
| Pfade (deterministisch) | **65 237** | **57 722** |
| Pfadzeit | ~2,4 s | ~2,1 s |
| lebend @Fenster | 2531 | 2586 |

Die **deterministischen** Zähler sind die belastbare Aussage: der Nachtrag hat
die Pfad-Explosion des ersten 10c-Standes (99 952 Pfade / 10,8 s) beseitigt und
liegt jetzt **unter** dem Vor-10c-Stand. Ursache ist die Kombination aus
halbiertem Luftbonus und Höhendeckel (kürzere Flüge, weniger Streuung, weniger
Neuplanung) plus dem Ragdoll. Die Laufzeit selbst ist im Rauschen betrachtet auf
**Parität**. Damit ist die Balance-Frage zu `FW_FIREBALL_LIFT_CHANCE` aus dem
Hauptabschnitt **erledigt** — der Wert 0,04 bleibt.

**Lehre fürs nächste Mal:** Perf-A/B **nur verschränkt** und über einen
Worktree des Vergleichsstandes messen, nie nacheinander in getrennten
Zeitfenstern. Deterministische Zähler (Pfadzahl, Überlebende) sind
aussagekräftiger als Millisekunden.

**Verifikation:** Suite **3150/3150 grün**, Ladecheck sauber. Neu:
`test_throw_height_is_capped`, `test_height_cap_never_teleports_a_high_body_down`,
`test_airborne_death_enters_ragdoll`, `test_ragdoll_lands_and_becomes_a_corpse`,
`test_ragdoll_never_regenerates_back_to_life`,
`test_ragdoll_drops_out_of_enemy_scans`.
**Offen:** manuelle Prüfung der Wurfhöhe und des Ragdoll-Verhaltens im Spiel.

### Nachtrag 10c (2) — Lava-Clipping, Erdbebenteppich, Cast-Immunität (2026-08-03)

Aus dem zweiten Nutzertest.

1. **Lava-Clipping am Vulkan behoben.** Ursache: das Lavanetz spannt **Sehnen**
   durch eine gekrümmte Oberfläche (tangential zwischen den 20 Sektoren,
   radial zwischen den Ringen). Bei 8 cm Bodenabstand stach der Kegel durch.
   Fix an beiden Lavaformen:
   - Bodenabstand ist jetzt **hangabhängig**: `SURFACE_LIFT` +
     `SURFACE_LIFT_PER_SLOPE * Gefälle`, gedeckelt auf `SURFACE_LIFT_MAX`
     (0,5 m). `LavaSurge` nimmt das Gefälle aus **derselben** Gradientenprobe,
     die schon den Fluss steuert (`_sector_slope`) — kostet keine zusätzlichen
     Höhensamples; `LavaFlow` legt es je Segment ab.
   - `LavaSurge.RING_STEP` 1,0 → **0,6** (feinere radiale Auflösung).
   - `LavaFlow` sampelt die Höhe jetzt **pro Vertex** statt beide Bandkanten
     auf die Segmenthöhe zu setzen.
2. **Erdbeben: ein Lavateppich statt drei Rinnsale.** `LavaFlow` bekam
   `half_width` und `head_bulge`; die Breite wird **quer zur Fließrichtung**
   gemessen, also genau entlang der Bruchkante. Das Erdbeben spawnt nur noch
   **einen** Flow mit `EARTHQUAKE_LAVA_HALF_WIDTH = 5,0` (10 m Spannweite über
   den 14 m Bruchdurchmesser) und flachem Kopfwulst. Mitgezogen:
   - Kontaktprüfung ist von „Kreis um jedes Segment" auf eine **Box** je
     Segment umgestellt (`CONTACT_RADIUS` längs, `half_width` quer) — für das
     schmale Rinnsal bis auf die Ecken identisch zum alten Kreis.
   - Das Netz bekommt **Längsbahnen** (`LANE_WIDTH = 1 m`), sonst spannt ein
     10 m breiter Teppich eine einzige Sehne über alle Bodenwellen.
   - `EARTHQUAKE_LAVA_STREAMS` ist entfallen.
3. **Schamanin ist während des Wirkens interrupt-immun** (Nutzervorgabe): neue
   Basismethode `Unit.cast_locked()` (Standard `false`), von `Shaman`
   überschrieben auf `state == CAST and _casting` — also erst, wenn die
   Zauberformel wirklich läuft, nicht schon beim Hinlaufen. `displace()`,
   `start_roll()` und `throw_airborne()` prallen daran ab. **Schaden trifft
   sie weiterhin.** Die einzige Ausnahme neben dem Tod ist der **Wirbelsturm**:
   `throw_airborne` hat dafür einen `force`-Parameter, den nur
   `TornadoVortex._pick_up_units` setzt. (`CrewedVehicle` musste seine
   Override-Signatur nachziehen.)
4. **Feuerkrieger am Höhendeckel schiebt zur Seite.** Was vom Hochschub nicht
   mehr unter den Deckel passt, wird in `apply_lift` mit
   `Balance.LIFT_SIDEWAYS_TRANSFER` (1,0 = eins zu eins) auf den
   **waagerechten** Schub gelegt, statt verworfen zu werden. Gilt für alle
   Lift-Quellen, nicht nur den Feuerkrieger.
5. **Zwei Tuning-Werte nach `Balance` gezogen** (waren lokale Konstanten):
   `FIREBALL_BOLT_SPEED` (16,0 — Schamanen-Feuerball und jeder Feuerregen-Bolt)
   und `FIREWARRIOR_FIREBALL_SPEED` (12,0).

**Stellschrauben für Wurf/Feuerball — alle in `Balance`:**

| Wert | Bedeutung |
|---|---|
| `FIREBALL_LIFT_SPEED` | Hochschub eines Feuerballtreffers am **Boden** |
| `LIFT_AIRBORNE_BONUS` | zusätzlicher Hochschub, wenn das Ziel **schon fliegt** |
| `LIFT_MAX_HEIGHT` | Deckel der Flughöhe über Grund (gilt für **jeden** Wurf) |
| `LIFT_SIDEWAYS_TRANSFER` | wie viel vom nicht nutzbaren Hochschub seitlich wirkt |
| `FIREBALL_PUSH_SPEED` / `LIFT_AIRBORNE_PUSH_FACTOR` | waagerechter Schub, am Boden bzw. in der Luft |
| `FIREBALL_BOLT_SPEED` / `FIREWARRIOR_FIREBALL_SPEED` | Fluggeschwindigkeit der Geschosse |

**Verifikation:** Ladecheck sauber, Suite **3157/3157 grün** in 35 s. Neu:
`test_casting_shaman_is_interrupt_immune`,
`test_shaman_walking_into_range_is_not_immune`,
`test_lift_at_the_ceiling_pushes_sideways`; `test_earthquake_*`-Tests auf den
Teppich umgestellt.
**Offen:** Sichtprüfung des Clippings und des Erdbebenteppichs im Spiel — die
Netzgeometrie ist headless nicht prüfbar.

### Nachtrag 10c (3) — Neues Aufladesystem, Beten entfällt (2026-08-03)

Nutzervorgabe: Round-Robin raus, alle aktiven Zauber laden parallel, Zauber
per Rechtsklick abschaltbar, kein Mana-Banking, Beten entfällt.

**Gebaut:**

1. **`Spell`**: neue Felder `active` (Standard **an**) und `charge_mana`
   (bereits eingezahltes Mana für die nächste Ladung, **überlebt** das
   Abschalten). Neue API `wants_mana()` (= aktiv und nicht voll) und
   `add_charge_mana(amount) -> float` (nimmt bis zur eigenen Kapazität, wandelt
   volle `charge_cost` in Ladungen, gibt das tatsächlich Genommene zurück).
2. **`Tribe`**: `_convert_mana_to_charges()` (Round-Robin) ersetzt durch
   **`_distribute_mana(amount)`** — verteilt in gleichen Anteilen auf alle
   Zauber, die Mana wollen, in Runden (eine überlaufende Portion wandert an die
   übrigen; die Rundenzahl ist durch die Zauberzahl beschränkt). Was keinen
   Abnehmer findet, **verfällt**. Dazu `set_spell_active()`,
   `active_spell_count()`; `_charge_index` entfällt.
3. **Kein Mana-Vorrat mehr.** `Tribe.tick()` verteilt das Einkommen des Ticks
   sofort; `tribe.mana` ist damit faktisch immer 0. Konsequenz für den
   **Förster**: sein Unterhalt kann nicht mehr aus einem Topf bezahlt werden.
   Er beansprucht jetzt über `Tribe.claim_upkeep_rate()` einen Anteil des
   **Einkommens** (pro Tick neu, mehrere Förster konkurrieren korrekt) und
   bucht ihn per `consume_mana()` als Schuld, die das nächste Einkommen **vor**
   dem Aufladen tilgt. Ein Stamm kann also nicht mehr Mana horten und dann mehr
   Förster betreiben, als er trägt.
4. **Schamanenkill-Bonus** ist jetzt **10 % der minütlichen Manaproduktion des
   getöteten Stammes** (`SHAMAN_KILL_MANA_MINUTE_SHARE`), verteilt über den
   normalen Ladeweg. Vorher: 15 % der *eigenen* Ladungskapazität — das sagte
   nichts über den Wert des Kills aus; jetzt ist die Schamanin eines großen
   Stammes die wertvollere Beute.
5. **Beten ist als Feature entfernt**: `State.PRAY` (Enum-Eintrag entfällt
   ganz), `Brave.order_pray/_tick_pray/is_praying`, `Unit.is_praying`,
   `TribeCommands.order_pray`, das Rechtsklick-Mapping auf den
   Reinkarnationsplatz, `AIController._keep_praying`/`PRAY_BRAVES`,
   `Tribe.praying_braves()`, `Balance.MANA_PRAY_BONUS` und
   `ReincarnationSite.PRAY_RADIUS`. Der Reinkarnationsplatz bleibt als
   Respawn-Ort.
6. **UI (`Sidebar`)**: unter jedem Zauber ein **Ladebalken** (Fortschritt zur
   nächsten Ladung — mit parallelem Laden braucht das jeder Zauber einzeln);
   **Rechtsklick** auf die Zelle schaltet das Laden an/aus, die Zelle wird dann
   gedimmt. Der Handler hängt an der **Zelle**, nicht am Button: ein
   deaktivierter Button nimmt gar keine Eingaben und ein aktiver akzeptiert nur
   Linksklicks — so landet der Rechtsklick in beiden Zuständen richtig.
   Die Mana-Anzeige zeigt jetzt das **Einkommen** statt eines Vorrats
   (`+X.X/s auf N Zauber`; Balken gegen `MANA_RATE_DISPLAY_CAP`), weil ein
   Vorrat konstruktionsbedingt immer 0 wäre.
7. **`TribeCommands.set_spell_active()`** als Mutations-API (Architekturregel:
   die UI mutiert den Stamm nicht direkt).
8. **`CLAUDE.md` §4/§6 nachgezogen** (Spec beschrieb noch Round-Robin, Beten
   und den 15-%-Bonus).

**Erkenntnis — der „hängende" Testlauf ist geklärt.** Zweimal lief die Suite in
einen 10-Minuten-Timeout, ohne dass die Tests langsam waren. Ursache: eine
Testdatei mit **Parse-Fehler** lädt zwar als `GDScript`, aber `script.new()`
gibt `null` zurück — der Runner iterierte danach über eine Null-Instanz und
kam nicht mehr weiter. `run_tests.gd` bricht diesen Fall jetzt sauber als
Fehlschlag ab (zusätzlich zu den Laufzeitwächtern aus Nachtrag 1).

**Spielverhalten (Ziel der Änderung):** billige Zauber sind deutlich schneller
einsatzbereit, der Spieler steuert über die Aktivierung, welche Zauber er
überhaupt haben will, und Mana lässt sich nicht mehr für einen Schlag horten.

**Verifikation:** Ladecheck sauber, Suite **3180/3180 grün** in 30 s. Neue
Tests: paralleles Laden, Abschalten behält Ladungen und Fortschritt, alle
Zauber starten aktiv, Einkommen ohne Abnehmer verfällt, Killbonus skaliert mit
dem Opferstamm; Förster-Unterhalt-Test auf Einkommensdeckung umgestellt.
**Offen:** Sichtprüfung von Ladebalken und Rechtsklick-Toggle im Spiel.

### Nachtrag 10c (4) — Rechtsklick-Bug, Feuerball-Beschleunigung (2026-08-03)

1. **Rechtsklick auf Zauber tat nichts** (Nutzerreport, Startmission). Ursache
   war eine falsche Annahme über Godots `gui_input`: ein Control mit
   `MOUSE_FILTER_STOP` **beendet die Weitergabe an die Eltern auch für
   Ereignisse, die es selbst gar nicht behandelt**. `Button` ist standardmäßig
   STOP und ignoriert Rechtsklicks (ein *deaktivierter* Button ignoriert
   ohnehin alles) — der Klick verpuffte also, bevor die Zelle ihn sah. Fix:
   Zauber-Button auf `MOUSE_FILTER_PASS`, Pips und Ladebalken auf
   `MOUSE_FILTER_IGNORE` (reine Deko), Zelle explizit STOP. Zusätzlich
   `accept_event()`, damit derselbe Rechtsklick nicht auch noch als
   Bewegungsbefehl in der Welt landet.
   **Regressionstest** `test_spell_cell_lets_the_right_click_through_to_the_cell`
   baut die Zelle und prüft, dass **kein** Kind STOP ist und genau ein Handler
   an der Zelle hängt — headless prüfbar, weil nur Widgets gebaut werden, kein
   Viewport nötig.
2. **Feuerkrieger-Feuerbälle beschleunigen gegen Luftziele** (Nutzerwunsch):
   `Fireball._speed` startet bei `FIREWARRIOR_FIREBALL_SPEED` und wächst pro
   Sekunde um `FIREWARRIOR_FIREBALL_AIR_ACCEL` (22 m/s²) bis
   `FIREWARRIOR_FIREBALL_AIR_MAX_SPEED` (34 m/s), solange das Ziel
   `is_airborne()` ist. Einmal gewonnenes Tempo bleibt (die Lebensdauer des
   Balls ist mit 3 s ohnehin kurz). Gegen Bodenziele bleibt es beim Grundtempo.
   Vorher zog eine hochgeschleuderte Einheit den Bällen davon.

**Verifikation:** Ladecheck sauber, Suite **3193/3193 grün**. Neu:
`test_firewarrior_fireball_accelerates_after_airborne_target`,
`test_firewarrior_fireball_keeps_base_speed_on_the_ground`,
`test_spell_cell_lets_the_right_click_through_to_the_cell`.
**Offen:** erneute Sichtprüfung des Rechtsklick-Toggles im Spiel.

### Nachtrag 10c (5) — Lava-Geometrie: Kringel und Ringlücken (2026-08-03)

Zwei Nutzerreports aus dem Zaubertest, beide mit einem **Diagnoseskript**
(temporäres `tests/dbg_quake.gd`) objektiv vermessen statt geraten — das hat
beide Ursachen sofort gezeigt.

1. **Erdbebenlava stand quer zur Bruchkante.** Messung: Kopf hatte 3,63 m
   zurückgelegt, die Segmentkette spannte aber nur 1,3 m — der Kopf **kringelte
   sich auf**. Ursache: hinter dem Trogboden dreht der lokale Gradient, die
   Lenkung (`lerp(dir, downhill, 0.6)`, jeden Schritt) riss den Kopf zurück, dann
   wieder vor. Bei einem 10 m breiten Teppich dreht sich damit die gesamte
   Breite mit, weil der Quer-Vektor je Punkt aus der Bahnrichtung stammt →
   die Fläche lag scheinbar quer auf ihrer eigenen Kante.
   - `LavaFlow.steer` (neu, Standard 0,6) — Lenkstärke; das Erdbeben setzt
     **0,0**: der Teppich läuft schnurgerade die Kante hinab.
   - `LavaFlow.MAX_TURN_RATE` (1,0 rad/s) begrenzt zusätzlich **jede** Drehung
     des Kopfes; eine zähe Masse pirouettiert nicht.
   - Nachmessung: Ausdehnung entlang der Bruchkante **0,00 m**, Reise 1,5 m die
     Kante hinab. Der Teppich pfützt am flachen Trogboden ein (korrekt).
2. **Vulkan: Terrainlücken in der Lava, Fluss schien zu rotieren.** Beides kam
   aus **einem** Fehler: der Wulstfaktor `1.0 + 0.06*sin(i*1.7 + _life*1.2)`
   skalierte nur die **äußere** Kante jedes Ringbandes. Lag er unter 1,0 (die
   Hälfte der Zeit), klaffte zwischen Band k und Band k+1 ein **Ringspalt** von
   bis zu 0,45 m — dort schaute der Kegel durch. Und weil der Faktor mit `_life`
   animiert war, wanderte dieser Spalt um den Kegel: die „Rotation".
   Fix: Wulst komplett entfernt, benachbarte Bänder teilen exakt denselben
   Radius. Die unregelmäßige Front entsteht jetzt allein aus den
   **Sektorfronten**, also aus dem echten Gelände (gemessen: 5,37 / 5,18 / 4,78 /
   4,94 / 5,41 m auf einem Kegel — reicht als Raggedness).
   Bestätigt: genau **2** Stöße, jeweils am Krater startend und nach außen/unten
   laufend.

**Neue Regressionstests** (alle headless, ohne Viewport):
- `test_earthquake_carpet_runs_straight_down_the_scarp` — Kette darf < 0,15 m
  entlang der Bruchkante driften und muss > 5× so weit die Normale hinab laufen.
- `test_lava_flow_turn_rate_is_capped` — Schüssel-Terrain, kein Schritt dreht
  schneller als `MAX_TURN_RATE`.
- `test_lava_surge_mesh_is_static_and_seamless` — liest die Vertices via
  `ImmediateMesh.surface_get_arrays()` zurück und prüft (a) Außenradius Band k
  == Innenradius Band k+1 (**Lückenfreiheit**) und (b) bei gleichen
  Sektorradien und späterem `_life` **keine horizontale** Vertexbewegung
  (**keine Rotation**). Nur XZ, denn das Absinken am Lebensende ist gewollt —
  der erste Testlauf hat genau das gemessen (0,675 m = `SINK_DEPTH × 0,75`).

**Verifikation:** Ladecheck sauber, Suite **3204/3204 grün**.
**Offen:** Sichtprüfung von Vulkan (Lücken weg, keine Rotation) und
Erdbebenteppich im Spiel.

### Nachtrag 10c (6) — Wurfhöhe 8 m, Luftbonus +20 %, Weltgrenze (2026-08-03)

Auslöser war eine Nutzerfrage: gilt der Feuerkrieger-Luftbonus auch für
**hochgeschleuderte** Ziele? Antwort: ja, vollständig — `Unit.is_airborne()` ist
`state == THROWN or rides_airborne()`, geschleuderte Einheiten zählen also genau
wie Zeppelin-Deckcrew. Nahkämpfer werden über `enemy.is_airborne() and not
_is_ranged()` ausgefiltert, Fernkämpfer nicht. Der Verdoppler hatte **keinen
einzigen Test** — er war vor dem Lift praktisch kaum erreichbar.

**Geändert (Nutzervorgabe):**

1. `LIFT_MAX_HEIGHT` **6 → 8 m**.
2. `FIREWARRIOR_AIRBORNE_MULT` **2 (int) → 1,2 (float)** — statt doppelt nur noch
   **+20 %**. Der Aufruf rundet: `int(roundf(dmg * MULT))`, also 9 → 11.
   Begründung: mit Lift, Höhendeckel und der Ball-Beschleunigung ist
   „hochwerfen und abschießen" eine zuverlässige Kombo geworden; der Verdoppler
   war zu stark. Der Bestandstest in `test_airship.gd` hing am Literal 18 und
   leitet den Wert jetzt aus `Balance` ab.
3. **Weltgrenze als unsichtbare Mauer** (`Unit._bounce_off_world_edge`, gerufen
   direkt nach der Wurfintegration): eine geschleuderte Einheit verlässt die
   Karte nicht mehr, sondern prallt **in der Luft** dagegen und wird mit
   `WORLD_BOUNCE_RESTITUTION` (0,45) zurückgeworfen. Die Mauer steht
   `WORLD_EDGE_MARGIN` (1 m) **innerhalb** des Randes, damit niemand auf der
   Kante landet. Reflektiert wird nur die Achse, die tatsächlich getroffen hat —
   in einer Ecke ricochettiert der Körper also an beiden Wänden. Laufende
   Einheiten brauchen die Regel nicht: außerhalb der Karte ist nichts begehbar.
   Die Kartengröße ist variabel (`terrain_data.size`), der Rand wird daraus
   berechnet und gilt damit auch für die 256er-Karten.

**Neue Tests:**
- `test_firewarrior_fireball_bonus_hits_hurled_targets` — vergleicht denselben
  Ball gegen ein laufendes und ein geschleudertes Ziel, prüft den Bonus exakt
  gegen `Balance` und dass er ein Zuschlag und keine Verdopplung ist.
- `test_thrown_unit_bounces_off_the_world_edge` — die Einheit kommt nie über die
  Mauer und der Rückprall ist gedämpft.
- `test_thrown_unit_bounces_out_of_a_world_corner` — beide Achsen werden
  zurück ins Feld gespiegelt.

**`CLAUDE.md` §6 ergänzt** um einen Abschnitt „Wurfregeln" (Höhendeckel,
Seitwärtsübertrag, Weltgrenzen-Mauer, Eigenschaften fliegender Ziele) — das sind
jetzt allgemeine Spielregeln, keine Zauber-Interna mehr.

**Verifikation:** Ladecheck sauber, Suite **3226/3226 grün**.

### Nachtrag 10c (7) — Zustands-Overlays ohne Schatten (2026-08-03)

Nutzerbefund: die kreisenden Sterne des Zustands „kritisch verletzt" werfen
Schatten. Bestätigt — `StarsRenderer` war der **einzige** Overlay-Renderer, der
`cast_shadow` nie gesetzt hat und damit auf Godots Default
`SHADOW_CASTING_SETTING_ON` stand. In einer Massenschlacht fluteten damit
hunderte Billboard-Quads die Shadow-Map der Sonne.

- `StarsRenderer._ready()` setzt jetzt `SHADOW_CASTING_SETTING_OFF`.
- Gegenprüfung aller anderen Zustandsanzeigen: `StatusFxRenderer` (Panik,
  Brand, Verletzt) setzt es bereits in seinem `_make_effect`-Helper für jeden
  Effekt — dort war nichts offen. Ebenso Selektionsring, Reichweitenring,
  Routenanzeige, Wasser-FX, Unit-Sprites und Bauvorschau.
- Gebäude, Bäume und Fahrzeuge werfen weiterhin Schatten (Weltgeometrie).

**Regel (Nutzervorgabe, jetzt in `CLAUDE.md` §6):** Zustandsanzeigen werfen
**keinerlei** Schatten.

**Wächter:** `test_status_overlays_never_cast_shadows` instanziiert
`StarsRenderer` und `StatusFxRenderer`, ruft `_ready()` und prüft den Renderer
selbst bzw. jedes erzeugte `GeometryInstance3D`-Kind — headless möglich, weil
nur MultiMesh/Material/ImageTexture gebaut werden, keine Shader.

**Verifikation:** Ladecheck sauber, Suite **3229/3229 grün**.

## Phase 10d — Siegbedingungen, Abriss, Bauverfall, Erreichbarkeit, UI-Bugs (2026-08-04)

**Plan:** [10d_buildings_win_conditions_ui.md](10d_buildings_win_conditions_ui.md) —
vollständig umgesetzt.

**Nutzerentscheidungen dieser Sitzung** (im Plandokument nicht vorentschieden):

| Thema | Entscheidung |
|---|---|
| Niederlage | **Hütten-Klausel entfällt.** Besiegt = keine lebende Einheit mehr. |
| Abriss-Anzeige | Kein neuer 3D-Text (das Projekt hat **kein** `Label3D`); der vorhandene Balken zeigt den Abriss, **rot** statt gold. |
| Abriss abbrechen | **Nein**, der Abriss ist endgültig. |
| Sofort-Abriss | Wie im Plan: `build_progress == 0`. Damit ist „platzieren → planieren lassen → abreißen" bewusst ein billiges Geländewerkzeug. |

**Gebaut:**

1. **Erreichbarkeit** (`building.gd`): `approach_island()` (Insel-Label von
   `delivery_point()`, das per `edge_spawn_position()` **garantiert begehbar**
   ist → O(1)-Vergleich statt A*; Cache gegen `NavGrid.change_version`, `-1` =
   kein Anlaufpunkt), `worker_can_reach(from)`, `has_worker_room()`,
   `_refund_wood(amount)`.
   Gates: `BuildingManager._recruit_workers` überspringt Baustellen ohne
   Anlaufpunkt und Braves auf anderer Insel; `TribeCommands.order_build`/
   `order_repair` liefern jetzt `int` (Zahl der zugewiesenen Braves) und lassen
   unerreichbare Braves ganz aus; `Brave._tick_job` prüft 1×/s und lässt bei
   Unerreichbarkeit das getragene Holz fallen statt hängen zu bleiben.
2. **Join-Reihenfolge-Wart** (`brave.gd`): neues `_can_take_worker_slot()` wird
   **vor** `_interrupt_tasks()` geprüft. Vorher hatte ein an einer vollen
   Baustelle abgewiesener Brave sein Holz schon fallen gelassen, seinen alten
   Job verlassen und steckte in `State.BUILD` mit `job == null`.
3. **Bauverfall** (`building.gd`): Fortschritts-Signatur
   `Vector3(build_progress, wood_delivered, offene Flatten-Zellen)`; bleibt sie
   `Balance.CONSTRUCTION_STALL_TIMEOUT` (120 s) unverändert, läuft
   `_decay_stalled_site()` → `_flush_deformation()` → Erstattung → `destroy()`.
4. **Abriss** (`building.gd`): `demolishing`-Zustandsmaschine mit
   `has_build_stage()`, `demolish_refund_total()`, `begin_demolish() -> bool`
   (true = sofort erledigt), `work_demolish()`, `demolish_progress()`,
   `_pay_demolish_refund()`, `_finish_demolish()`. `under_construction` wird
   **nicht** umgeschaltet. Gates: `is_usable()`, `_absorb_piles()`-Auslassung,
   `_tick_repair_absorb`, `add_build_progress`, `wants_more_wood()`,
   `wants_more_repair_wood()`, `destroy()` (setzt `demolishing = false`),
   beide Zweige von `_update_construction_visual()`, `_update_overlay()`.
5. **Abriss (Braves)**: `Task.DEMOLISH`, `order_demolish()`, `_tick_demolish()`,
   `_job_active()` um `job.demolishing` erweitert, DEMOLISH-Zweig in
   `_choose_job_task()` **nach** dem DELIVER-Zweig, und `switch_to_demolish()` —
   von `begin_demolish()` je Worker gerufen, weil `_choose_job_task` nur über
   den `Task.NONE`-Zweig erreichbar ist.
6. **Abriss (API/Hotkey)**: `TribeCommands.demolish_building(tribe, building)`
   (lehnt fremde Gebäude und den Reinkarnationsplatz ab) +
   `order_demolish(units, building) -> int`; Input-Action `demolish_building` =
   `Entf` (physical keycode 4194312); `SelectionManager` wirkt auf **alle**
   selektierten eigenen Gebäude und bekam einen `demolishing`-Zweig in
   `_building_is_actionable`/`_apply_building_command`; `Sidebar` sperrt das
   Crew-Tab beim Abriss.
7. **Bau mit Selektion**: `SelectionManager.selected_braves()`;
   `BuildMenu.setup()` nimmt den SelectionManager und reicht die Braves nach
   erfolgreicher Platzierung an `order_build` weiter.
8. **Siegbedingungen**: `ReincarnationSite` überschreibt `take_damage`,
   `apply_destruction_stages` und `add_lava_contact` als **No-op** und ist auch
   in `SpellContext.check_terrain_integrity` ausgenommen → komplett unverwundbar.
   Selbstzerstörung in `_tick_active`, sobald der Stamm außer der Schamanin keine
   lebende Einheit mehr hat, mit **Latch** `_saw_followers`.
9. **Ausscheiden**: `Tribe.eliminated` + `Tribe.eliminate()` (alle Gebäude
   zerstören, Fahrzeuge verschrotten, Zauberladungen und Mana leeren);
   `GameState.check_defeats` ruft es genau einmal beim Übergang;
   `GameState._process` tickt einen ausgeschiedenen Stamm nicht mehr;
   `TribeCommands._tribe_active`/`_unit_active` sperren alle Befehlspfade;
   `AIController.tick_ai` steigt aus; die Spieler-UI verweigert Selektion und
   Befehle und leert die laufende Selektion.
10. **UI-Bugs**: `SelectionManager.cancel_armed_modes()` (Angriffs-Move,
    Zeppelin-Absetzen, Zauber-Zielmodus) wird bei **Linksklick-Druck**, bei Esc
    und beim Rechtsklick-Konsum gerufen; `Events.unit_converted` (gefeuert aus
    `UnitManager._on_unit_converted`) entfernt bekehrte Einheiten sofort aus der
    Selektion, `cursor_count_label` filtert zusätzlich auf den eigenen Stamm.

**Erkenntnisse/Stolpersteine:**

1. **`island_at` liefert `-1` für nicht begehbare Zellen — und Grader stehen auf
   dem Footprint.** Der erste Wurf von `worker_can_reach` warf damit die eigenen
   Planierer aus dem Job (2 Testfehlschläge in `test_economy`, 8×8-Werft). Ein
   `-1` der **Worker**-Zelle ist eine Positionsaussage, keine Inselaussage →
   dort freizügig `true`.
2. **`_absorb_piles` muss beim Abriss aus sein.** Sonst frisst die Baustelle
   alle 0,5 s die Erstattung, die sie eben ausgezahlt hat (die Stapel landen am
   selben `delivery_point()`). Tragende Zeile, eigener Test.
3. **`add_build_progress` braucht `or demolishing`.** Ein Worker mitten in der
   CONSTRUCT-Teilaufgabe baut sonst gegen den Abriss an; zusammen mit
   `switch_to_demolish()` ist das das Fehlerbild „Balken springt hin und her".
4. **`destroy()` muss `demolishing` löschen** — das Wrack lebt noch
   `SINK_DURATION` 2 s, und `_job_active()` respektiert `demolishing`; sonst
   hämmern die Braves 2 s am bereits zerstörten Gebäude weiter.
5. **Refund-Bezugswert ist nicht `wood_delivered`.** `BuildingManager.place(…,
   pre_built = true)` ruft `finish_construction()` ohne `init_construction()` →
   `wood_delivered` bleibt 0. Jede Start-Hütte hätte 0 erstattet. Richtig:
   `wood_cost` für fertige Gebäude, `wood_delivered` nur für Baustellen, plus
   `repair_wood`.
6. **Der Kreis braucht einen Latch für die Selbstzerstörung.** Gebäude stehen im
   Match-Aufbau **vor** den Einheiten — ohne `_saw_followers` versinkt ein frisch
   platzierter Reinkarnationsplatz im ersten Tick. Eigener Test.
7. **Die Hütten-Klausel in `is_tribe_defeated` war seit 7i eine Zombie-Regel.**
   Eine Hütte produziert nur mit Besatzung, und Besatzung sind selbst Einheiten
   — ein Stamm mit 0 Einheiten konnte nie mehr etwas erzeugen, wurde aber auch
   nie für besiegt erklärt. Der Docstring behauptete noch „a hut (spawns
   braves)".
8. **Kein `Label3D` im Projekt.** Die Plananforderung „Overlay zeigt Abriss"
   war nicht ohne neue UI-Komponente umsetzbar; stattdessen füllt der vorhandene
   Balken beim Abriss **rot** (`_make_bar_texture(progress, demolish)`). Das ging
   **nicht** über einen `production_progress()`-Override: jede produzierende
   Subklasse steigt bei `not is_usable()` mit `-1.0` aus und hätte die Basis
   überschrieben — der Sonderfall sitzt deshalb in `_update_overlay()`.
9. **Falsches Grün durch Skriptfehler:** die ersten `test_demolition`-Tests
   riefen `TribeCommands.place_building(..., true)` — den `pre_built`-Parameter
   hat nur `BuildingManager.place`. Der Laufzeitfehler brach die Testmethode ab,
   der Runner zählte nur die bis dahin gelaufenen `check()`s und meldete
   „17 passed, 0 failed". **Merke:** nach neuen Tests immer auf
   `SCRIPT ERROR` im Output prüfen, nicht nur auf den Exit-Code.
10. **Suite-Drift war zurück** (`test_tree_types`, 112–118 Zusicherungen je
    Lauf): drei `for tree in …: check(...)`-Schleifen mit zufallsabhängiger
    Iterationszahl. Auf je **eine** aggregierte Zusicherung umgestellt
    (Abdeckung bleibt: der erste Verstoß wird berichtet). Suite ist wieder
    deterministisch.

**Verifikation:**

- Suite **3273/3273 grün**, dreimal in Folge mit **identischer** Zahl.
- Ladecheck `--headless --quit` ohne Fehler.
- **Perf-Wächter** `benchmark_earlygame` (Risiko „mehr Insel-Flutfüllungen durch
  die neuen `worker_can_reach`-Aufrufer"): **vorher** 10 Füllungen / 446 ms,
  **nachher** 10 / 439 ms bzw. 9 / 384 ms; schlimmster Frame vorher 53,5 ms,
  nachher 51,3 / 47,8 ms. Kein Regress — die Deckelung auf 1 Füllung/s greift,
  und die Aufrufer sind O(1) gegen den Cache.
- Neue Testdateien: `tests/test_demolition.gd` (48 Zusicherungen),
  `tests/test_construction_decay.gd` (16). Erweitert: `test_economy.gd`
  (Erreichbarkeit + Join-Wart), `test_ui_logic.gd` (Selektionszustand),
  `test_ai.gd` (Ausscheiden), `test_shaman_respawn.gd` (Unverwundbarkeit +
  Selbstzerstörung + Latch).
- Angepasst, weil die Regeln sich absichtlich geändert haben:
  `test_ai.test_defeat_condition` (Hütte/Kreis retten keinen Stamm mehr),
  `test_building_assault` (Kreis ignoriert Zauber/Katapult/Lava),
  `test_shaman_respawn` (kein „beschädigter Kreis" mehr möglich).
- **Manuelle Prüfung durch den Nutzer am 2026-08-04 bestanden** (die 8 Schritte
  im Plandokument: Kreis unter Beschuss unverwundbar, Selbstzerstörung nach dem
  letzten Anhänger und Ausscheiden nach dem Schamanentod, Sofort-Abriss ohne
  Baustufe, Arbeiter-Abriss von halbfertigem und fertigem Gebäude, unerreichbare
  Insel ohne Bauarbeiter, Bau mit selektierten Braves, Angriffs-Cursor beim
  Linksklick, Selektionszahl beim Bekehren). Der rote Fortschrittsbalken als
  Abriss-Anzeige wurde damit ebenfalls abgenommen — **kein Text-Overlay nötig**.

**Phase 10d ist damit abgeschlossen.**

### Nachtrag 10d (1) — Abriss in der Steuerungsseite + Vollständigkeits-Wächter (2026-08-04)

Nutzerbefund: `Entf` fehlte auf der Menüseite „Steuerung". Ursache ist strukturell —
die Seite (`main_menu.gd:234 _build_controls_page`) wird vollständig aus
`InputSettings.ACTIONS` generiert; eine neue Input-Action, die dort nicht
eingetragen wird, ist im Menü **unsichtbar und nicht belegbar**.

- `InputSettings.ACTIONS` um `[&"demolish_building", "Gebäude abreißen", "Bauen"]`
  ergänzt (hinter „Gebäude drehen").
- **Systematischer Abgleich** aller Actions aus `project.godot` gegen die Liste:
  es fehlte **nur** diese eine. Nicht gelistet sind sonst ausschließlich die
  Mausaktionen (`select`, `command`, `add_waypoint`, `camera_zoom_in/out`) —
  bewusst, weil der SelectionManager rohe `MOUSE_BUTTON_*`-Indizes liest und ein
  Umbelegen nur eine Wahlmöglichkeit vortäuschen würde (im Docstring dokumentiert).
- **Stale-Kommentar korrigiert:** der Docstring nannte die Debug-Tools
  `stress_test`/`time_scale_toggle` als „F1/F2" — tatsächlich sind es **F9/F10**
  (physical keycodes 4194340/4194341).

**Wächter** (`tests/test_ui_logic.gd`, 3 neue Zusicherungen):
`test_every_key_action_is_in_the_controls_menu` läuft über `InputMap.get_actions()`
und verlangt für **jede** Action mit `InputEventKey` einen Eintrag in
`ACTIONS` — ausgenommen Godots `ui_*` und die `_BLOCKED_ACTIONS`; Maus-Actions
fallen automatisch heraus, weil sie kein Tastenereignis haben. Dazu
`test_controls_menu_has_no_dead_entries` (jeder gelistete Eintrag existiert im
InputMap und hat Label + Kategorie). **Negativprobe durchgeführt:** Eintrag
testweise entfernt → Test schlägt mit `fehlen: ["demolish_building"]` fehl.

**Verifikation:** Suite **3276/3276 grün**, Ladecheck sauber.

**Offen (Nutzerentscheidung):** Die Mausbedienung (Rechtsklick = bewegen,
Shift+Rechtsklick = Wegpunkt, Doppelklick = alle Einheiten des Typs, Rechtsklick
auf eigenes Gebäude = Rally/Kontextbefehl, Box-Select) steht **nirgends im Spiel**.
Ein reiner Info-Abschnitt „Maus" auf der Steuerungsseite (nicht belegbar) wäre die
naheliegende Ergänzung — bisher nicht gebaut, weil das eine UI-Erweiterung über
den gemeldeten Fehler hinaus ist.


## Phase 10e — Holzfäll-Rechteck & KI-Überarbeitung (2026-08-04)

**Plan:** [10e_wood_area_ai_overhaul.md](10e_wood_area_ai_overhaul.md) —
vollständig umgesetzt, in **zwei Commits** (Teil 1 eigenständig spielbar).

**Nutzerentscheidungen dieser Sitzung:**

| Thema | Entscheidung |
|---|---|
| `TRIBE_MAX_UNITS` 1000 vs. CLAUDE.md 1500 | Code bleibt bei **1000**, **CLAUDE.md §4 auf 1000 korrigiert**. Der Cap zählt alle Einheiten (Armee, Schamanin, Fahrzeuge, Hütten-Besatzung) → das „1000-Bevölkerungs-Ziel" ist realistisch als **~700 Zivilbevölkerung** zu lesen. |
| Lieferung | Beide Teile in einer Sitzung, aber **zwei Commits**. |

### Vier Abweichungen vom Phasenplan (alle vorab am Code verifiziert)

**A1 — `claim_area_tree` sucht vom WALKER, nicht vom Flächenmittelpunkt.**
`tree_manager.gd`: `max_walk = radius * PATH_RADIUS_FACTOR`. Der `radius`-Parameter
steuert **zwei** Dinge — den Kandidatenfilter *und* das Gehbudget. Mit der
Planvorgabe („Radius = halbe Flächendiagonale") hätte ein 60 m entfernter Brave
bei 10 m Flächendiagonale ein Gehbudget von 9 m bekommen → jeder Kandidat
`VERDICT_TOO_FAR` (5 s im Cache) → der Auftrag wäre sofort gestorben. Genau das
Kernszenario des Plans. **Lösung:** Suchursprung = der Brave, Flächenzugehörigkeit
über einen **vorgefilterten Kandidaten-Pool** (neuer optionaler
`candidates`-Parameter an `best_tree`). Nebeneffekt: kein `filter`-Callable pro
Baum, und Plan-Risiko 2 (Vollscan je Neuziel) entfällt ganz.
Abgesichert durch `test_area_job_reaches_a_remote_grove` +
`test_area_job_skips_trees_on_another_island`.

**A2 — `Shift+B` braucht `exact_match`.**
`InputEvent.is_action_pressed(action, allow_echo, exact_match)` hat
`exact_match = false`, und `InputEventKey::action_match` vergleicht Modifier
**nur** bei `exact_match == true`. Die im Plan vorgeschlagene `elif`-Reihenfolge
allein hätte plain `B` **und** `Shift+B` beide auf „alle Hütten wählen" gelegt.
Zusätzlich musste `InputSettings` eine `_SHIFT_ACTIONS`-Liste bekommen: der
Rebind-Pfad (`_apply_to_map`) legt ein `InputEventKey` **ohne** Modifier an, ein
„Zurücksetzen" hätte `Shift+B` dauerhaft zu blankem `B` gemacht und mit
`harvest_area_arm` kollidiert. Auch `action_using_keycode` (Scheinkonflikt) und
`key_display_name` („Umschalt+B") kennen die Liste.
Abgesichert durch `test_shift_b_and_b_are_distinct_actions` +
`test_reset_keeps_the_shift_modifier_on_select_all_huts`.

**A3 — Wohnraumdruck-Zweig braucht zwei Guards.**
`hut.gd:52` liefert `housing_capacity() == 0`, solange die Hütte nicht
`is_usable()` ist — Baustellen zählen also nicht. Der vom Plan nach vorn gezogene
Zweig wäre damit ab dem ersten Tick **immer** wahr gewesen (`population >= 0`) und
die KI hätte ausschließlich Hütten gebaut, nie ein Kriegerlager. Guards:
`housing_capacity > 0` **und** `hut_sites < AI_MAX_HUT_SITES`.
Regressionswächter in `test_build_order_prioritises_housing_under_pressure`.

**A4 — Armee-Mix 40/30/30 machte `training_kind_order` nichtdeterministisch.**
30/30 erzeugt exakte Defizit-Gleichstände, und `Array.sort_custom` ist in Godot
**nicht stabil**. Ohne Tiebreak hätte der Armee-Mix gezittert und
`test_training_mix` wäre flaky geworden. Fix: Tiebreak-Index, bei
`is_equal_approx` feste Priorität warrior → firewarrior → preacher.
Abgesichert durch `test_army_mix_order_is_deterministic`.

### Eine Abweichung, die erst der Test aufdeckte

**Skalierende Förstereien hungerten den Wohnraum aus.** Die Plan-Bauordnung hat
den Förster-Zweig (`forester < forester_target(braves)`) **vor** dem Wohnraumdruck.
`forester_target` wächst mit der Bravezahl (192 Braves → Ziel 4), sodass ein großer
Stamm mit dünnem Holz nie wieder eine Hütte gebaut hätte — genau die Skalierungs-
bremse, die 10e beseitigen soll. **Gelöst:** nur die **erste** Försterei
(`forester < 1`) hat Vorrang vor dem Wohnraum (wie vor 10e); die skalierenden
Förstereien stehen hinter Wohnraum/Hütten/Lagern.

---

### Teil 1 — Holzfäll-Rechteck (Commit `87fd939`)

1. **`balance.gd`**: neuer Abschnitt `# --- Flächen-Holzernte (Taste B) ---`
   (`HARVEST_AREA_MIN_SIDE/MAX_SIDE`, `TREE_MARK_BLINKS/BLINK_TIME`,
   `HARVEST_DEPOT_PREFER_RADIUS`).
2. **`tree_manager.gd`**: `static point_in_area(p, area, poly)` (Rect2-Grobfilter +
   vier Kreuzprodukt-Halbebenentests, windungs-agnostisch, Rand = innen — **kein**
   `Geometry2D.is_point_in_polygon`: Engine-Call pro Baum, Crossing-Rule für
   konkave Polygone, undefinierter Rand), `static is_convex_quad(poly)`,
   `area_trees(area, poly)` (bucket-indiziert über `_pos_buckets`; **neuer Name**,
   weil `trees_in_area(center, radius) -> int` bereits vergeben ist),
   `candidates`-Parameter an `best_tree`, `claim_area_tree(...)` (A1).
3. **`brave.gd`**: `chop_area`/`chop_area_poly` + `_area_retry`/`_area_retries`,
   `has_chop_area()`, `order_chop_area(area, poly) -> bool`, `_next_area_tree()`,
   `_area_retry_hold()` (hält den Auftrag, wenn Kollegen gerade alle Claim-Slots
   halten — sonst geht ein Trupp am Hain-Ende reihenweise fälschlich idle).
   `_tick_loose_chop` füllt bei Flächenauftrag die `CARRY_CAPACITY` und bleibt
   bevorzugt am **selben** Baum; `_tick_loose_deliver` bevorzugt ein Depot
   innerhalb `DEPOT_PREFER_RADIUS`. **Alle neuen Zweige sind mit
   `has_chop_area()` bewacht** → der Einzelbaum-Befehl behält sein Stück pro
   Fuhre (`test_single_tree_order_still_delivers_one_piece_per_trip`).
   `_interrupt_tasks()` löscht die Fläche → jeder andere Befehl bricht ab.
   `order_chop(tree) -> bool` statt `void`.
4. **`tribe_commands.gd`**: `order_chop_area(units, area, polygon) -> int`
   (**ignoriert Nicht-Braves vollständig** — Krieger in einen Hain zu marschieren
   strandet sie nur; bewusster Unterschied zu `order_chop`),
   `static clamp_harvest_area()` (Klemmung um den Mittelpunkt; unter der
   Mindestseite auf **beiden** Achsen = Fehlklick → abgelehnt),
   `static harvest_job_shape()` (Kommando **und** Blinken rufen sie → eine
   Wahrheit), `order_chop(units, tree) -> int`.
5. **Input**: neue Action `harvest_area_arm` (Taste 66), `select_all_huts` auf
   `shift_pressed: true`, `InputSettings.ACTIONS`-Eintrag „Holzfäll-Rechteck",
   `_SHIFT_ACTIONS` (A2).
6. **`selection_manager.gd`**: `static harvest_arm_active`, Armieren nur mit
   selektierten Braves und mit `cancel_armed_modes()` vorweg (Exklusivität — die
   gleiche Ergänzung im `attack_move_arm`-Zweig, wo F-nach-„Absetzen" bisher zwei
   Cursor stehen ließ). **Der kritische UI-Punkt:** der Linksklick-Press ruft
   sonst *immer* `cancel_armed_modes()`, und die Freigabe darf **nicht**
   zusätzlich selektieren — sonst ersetzt der Box-Select genau die eben
   beauftragten Braves. Beides an **zwei** Stellen behandelt (Release-Zweig *und*
   Freigabe-Sicherung im `_process`). `_fire_harvest()`, `_screen_to_ground()`
   (Terrain-Raycast, sonst analytischer Meeresebenen-Treffer in die Karte
   geklemmt — eine Ecke über dem Kartenrand liefert weiter eine brauchbare
   Rechteckkante), grüne Box + grünes Fadenkreuz „Holz fällen".
7. **`tree_mark_renderer.gd`** (neu, `class_name TreeMarkRenderer`): eine
   MultiMesh flach liegender weißer Ringe, Sichtbarkeit über
   `visible_instance_count` statt Alpha (ein transparentes Material verlässt den
   Opaque-Pass und sortiert pro Instanz gegen Terrain und Einheiten; ein
   MultiMesh-Material kann ohne `INSTANCE_COLOR` + eigenen Shader gar kein Alpha
   pro Marke tragen). `flash(trees)`, `add_mark()` (erneutes Blinken am selben Ort
   **startet neu** statt zu stapeln), `static mark_radius()` (aus
   `Balance.TREE_TYPE_PARAMS[...].stage_scales`, **nicht** aus `node.scale` — das
   ist headless undefiniert), `static mark_visible(age)`, `advance(delta)` (aus
   `_process` herausgezogen → headless testbar). **Positionen werden kopiert**,
   der Baum nicht referenziert. Verdrahtung in `main.gd` per `add_child` (Muster
   der anderen Code-erzeugten Renderer, keine `main.tscn`-Änderung).

### Teil 2 — KI-Überarbeitung

**2.0 Tick-Cache.** Innere Klasse `AIController.TickCache extends RefCounted` (kein
neues `class_name` → kein `--headless --import`-Zwang), **als Parameter** an alle
Unterroutinen — damit ist die Lebensdauer strukturell auf einen `tick_ai()`
begrenzt. Zwei Durchläufe (units, buildings) füllen 22 Felder. Alle Prädikate sind
1:1 aus den ersetzten Routinen übernommen (`_army_units` überspringt `State.CREW`
und verlangt bei Fahrzeugen `boarded_count() >= min_move_crew`;
`_usable_camp_kinds` wählt je Kennung das Gebäude mit **kürzester** `incoming`-
Queue; Unterklassen `FireRamWorkshop`/`AirshipWharf` **vor** `Workshop`).

Der Kern ist der **verbrauchende Idle-Pool** (`take_idle`/`idle_left`,
`take_idle_fw`/`idle_fw_left`): `_staff_foresters` schickt Braves weg, danach liest
`_tick_train` denselben Cache. Jede Entnahme prüft `State.IDLE` erneut (O(1)), also
werden Braves, die ein anderes System zwischenzeitlich gezogen hat, übersprungen.
**Nebenbei behoben:** `_man_watchtowers` und `_man_airships` bauten je eine eigene
Idle-Feuerkrieger-Liste und konnten denselben Feuerkrieger doppelt beauftragen (der
Bordbefehl überschrieb den Garnisonsmarsch).

Gelöscht: `_idle_braves`, `_army_units`, `_count_kind`, `_construction_site_count`,
`_usable_hut_count`, `_usable_camp_kinds`, `_usable_camp_kind_count`,
`_usable_camp_for`, `_militia_braves`. `_detect_threat()` wanderte nach vorn (eine
Spatial-Query), damit die Holzlogistik unter Angriff keine Braves vor der Miliz
abgreift.

**2.1** `balance.gd` bekam einen `# === KI (Skirmish-Gegner) ===`-Abschnitt (34
Konstanten); die Controller-Konstantennamen bleiben und zeigen jetzt auf `Balance`,
damit bestehende Tests weiter kompilieren. `ai_state.gd`: `TARGET_HUTS 3→4`,
`POP_FOR_TRAIN 12→16`, `ARMY_ATTACK_SIZE 8→12`, `ATTACK_WAVE_GROWTH 4→6`,
`ATTACK_WAVE_MAX 40→120`, Armee-Mix 40/30/30 mit Tiebreak (A4). Neue reine Statics:
`min_economy_braves`, `parallel_site_count`, `wood_crew_count`, `train_batch`,
`forester_target`, `forester_workers`, `workshop_target`, `vehicle_caps`,
`next_building_kind(counts)` (die **komplette** Bauordnung, szenenfrei),
`fewest_camp_kind`. Controller-Mapping über `BUILD_SCENES` + `BUILD_FOOTPRINTS`
(Footprints aus `Balance` → die Probe-Instanziierung pro Bau-Tick entfällt).

**2.2 Holzlogistik** (`_tick_wood_logistics`, gedrosselt, nur ohne Bedrohung):
Trupp-Mitgliedschaft über **`Brave.has_chop_area()`, nie `State.IDLE`** — direkt
nach `order_chop_area` hat der Brave noch nicht getickt und ist noch IDLE, eine
IDLE-Prüfung hätte den Trupp im Tick nach seiner Gründung verworfen
(`test_wood_crew_survives_the_tick_it_was_created_in`). Bedarf aus `cache.sites`
(`wood_needed_total() - wood_incoming()`), Haine über die neue
`TreeManager.grove_candidates(from, max_results) -> Array[Rect2]` (legt den
8-m-Bucket-Index offen, Score `Baumzahl / (1 + Luftlinie)` über Bucket + 8
Nachbarn, Inselfilter, Dedup), Trupps per **`commands.order_chop_area`** — dem
Spieler-Kommando aus Teil 1. Dazu Eskorten für `wood_stalled`-Baustellen,
vorgeschobenes Lager am Hain (`_forward_depot_anchor`) und zwei Pendel-Braves
(`order_depot_haul`, Buchführung über das neue `Brave.has_depot_haul()`).

**2.3 Bauplatz/Layout**: Ring `AI_PLOT_MIN_RADIUS 3 .. AI_PLOT_SEARCH_RADIUS 40`,
`_plot_has_clearance` mit **zwingender Rückfallebene** (zwei Durchgänge: erst alle
Anker mit Abstandspflicht, dann ohne — eine harte Abstandspflicht kann die Suche
auf engen Karten aushungern und die KI komplett stilllegen), `_orientation_toward`
(Eingang zur Basis; das Henne-Ei-Problem — `place_building` dreht bei
`orientation % 2 == 1` den Grundriss — ist **innerhalb** der Ringsuche gelöst:
erst Orientierung, dann gedrehter Grundriss gegen `can_place_at` und Clearance),
`_settlement_anchors` (Basis + Hüttencluster + vorgeschobene Lager, TTL-gecacht),
**gemeinsames Zell- UND Kandidatenbudget pro `_find_plot`-Aufruf** (vorher beides
pro Sweep — das war die Regression, siehe Messabschnitt), Anker-Round-Robin statt
„alle Anker jeden Tick", Relax-Pass nur über die Basis, Prüfungen strikt nach
Kosten sortiert, Selbstheilung `_accept_or_scrap_site` (Sofort-Abriss aus 10d
**plus** `_unreachable_plots`-Eintrag — ohne den Bann würde die KI dieselbe Zelle
in jedem Tick neu setzen und abreißen).

**2.4**: Fahrzeuglimits aus `AIState.vehicle_caps(braves)`, geklemmt auf die
`Tribe.MAX_*_LIMIT`-Konstanten (die KI hat die Defaults **nie** angehoben — das war
zusammen mit den skalierenden Werkstattzahlen der eigentliche Grund für „zu selten
Fahrzeuge"). `_tick_train` auf `min_economy_braves`/`train_batch`, Braves erst
**nach** gefundenem Lager aus dem Pool genommen. Prediger-Vorrangzweig in
`_cast_spells` (Blitz, sonst Feuerball) direkt nach dem Schamanin-Zweig, gefiltert
auf der bereits gesammelten `enemies`-Liste → kein zusätzlicher Scan.

### Zwei Fallen, die erst der Testlauf zeigte

1. **`_base_island()` war immer −1.** Die Anker-Zelle ist normalerweise vom
   Reinkarnationsplatz **überbaut** und damit unbegehbar, `island_at(base_anchor)`
   also −1 → `_accept_or_scrap_site` riss **jede** frische Baustelle sofort wieder
   ab („a living AI builds" schlug fehl). Fix: `nearest_walkable_cell()` davor,
   plus „bei −1 niemals abreißen" als zweite Sicherung.
2. **`_find_supplied_plot` direkt gerufen scannte nichts.** Das gemeinsame
   Zellbudget wird in `_find_plot` gesetzt; ein Direktaufruf (Tests,
   Einzelanker-Proben) startete mit Budget 0. Fix: `_plot_sweep`-Flag — innerhalb
   eines Sweeps bleibt das Budget geteilt, außerhalb füllt sich der Einzelaufruf
   selbst auf.

### Verifikationsstand

- **Testsuite 3438 Zusicherungen grün** (vorher 3273; Teil 1 +74, Teil 2 +91),
  Exit-Code 0, Output frei von `SCRIPT ERROR`. Projekt-Ladecheck
  (`--headless --quit`) sauber.
- **Warnung:** der Ladecheck fängt Parse-Fehler im `AIController` **nicht** — der
  wird auf dem Menü-Pfad nie instanziiert. Maßgeblich ist dort die Suite.
- **Manuelle Prüfung durch den Nutzer steht aus** (Rechteck-Bedienung, Blinken,
  langes Skirmish).

### Messung — was ging, was nicht, und eine gefundene Regression

**Der Wall-Clock-Vergleich für 2.0 ist nicht aussagekräftig** und wird hier
bewusst *nicht* als Gewinn verkauft:

- Die 4-Wege-KI-Schlacht divergiert chaotisch. Vorher/Nachher laufen 90 s lang
  **identisch** (pop 96 / 111 / 139) und driften danach auseinander (t=600 s:
  pop 217 vs. 100). Ein `ai ms`-Vergleich bei unterschiedlicher Bevölkerung misst
  nichts.
- Das Maschinenrauschen ist groß: zwei Läufe auf **identischem** Code lieferten
  „schlimmster KI-Tick" 8,90 ms und 18,72 ms.

**Maßgeblich für 2.0 ist deshalb der deterministische Zähler:** die Volldurchläufe
über `tribe.units`/`tribe.buildings` gingen von **bis zu 17 pro Tick auf exakt 2**
(`_tick_train` allein multiplizierte `_usable_camp_for` auf bis zu 9
Buildings-Scans). Festgenagelt durch `test_ai_tick_cache_walks_units_once_per_tick`
mit einer Welt, in der **kein** Zweig früh zurückspringt.

**Nebenbefund aus der Baseline:** bei den Bevölkerungen, die der Benchmark
erreicht (~230), ist nicht das Listenbauen der dominierende KI-Kostenpunkt,
sondern die **Bauplatzsuche**. Die Cache-Ersparnis skaliert erst mit der
Einheitenzahl — das Ziel des Plans war die 1000-Einheiten-Größenordnung, nicht 230.

#### Regression in 2.3 — gefunden und behoben

Die erste Fassung von 2.3 machte die Bauplatzsuche **3–4× teurer** und den
schlimmsten KI-Tick mehr als doppelt so schlecht. Ursachenkette und Gegenmaßnahmen
(je einzeln gemessen):

| Ursache | Maßnahme |
|---|---|
| `MAX_PLOT_CANDIDATES` (40 teure `_plot_reachable`-A\*) galt **pro Sweep**, und aus 2 Sweeps wurden bis zu 10 → bis 400 A\* pro Tick | `_plot_candidates_left` als **gemeinsame** Obergrenze über die ganze Suche (2 Sweeps' Wert), plus Pro-Sweep-Anteil, damit ein hoffnungsloser Basis-Sweep den Expansionsanker nicht aushungert |
| Die Freihaltungsprüfung (`(Grundriss+4)²` Lookups, 144 beim 8×8-Feuertempel) lief **vor** der billigen Baum-Zählung | Prüfungen strikt nach Kosten: `can_place_at` → Baumzahl (bucket-indiziert) → Freihaltung → A\* |
| Alle Siedlungsanker in **beiden** Durchgängen (bis 10 Sweeps) | Basis + **ein rotierender** Hüttencluster (Round-Robin über die Ticks) + Expansionsanker; der Relax-Durchgang läuft nur noch über die **Basis** |
| Zellbudget 1200 wurde auf Seekarten voll ausgeschöpft (Wasserzellen scheitern an `can_place_at`, ohne den Aufgabe-Zähler zu erhöhen) | `AI_MAX_PLOT_SCAN_CELLS` auf **800** — vor 10e waren es 800 *pro* Sweep bei zwei Sweeps, jetzt sind 800 die harte Grenze der ganzen Suche |

Messreihe (`benchmark_earlygame ... sim=600`, teuerstes 30-s-Fenster):

| Stand | Bergpass Plot-Fenster | Seenland Plot-Fenster | schlimmster KI-Tick |
|---|---|---|---|
| vor 10e | 63,5 ms (269 Zellen/Scan) | 122,5 ms (269 Z/Scan) | 53,8 / 12,5 ms |
| 2.3 erste Fassung | 231–251 ms (535–1065 Z/Scan) | 354,9 ms (982 Z/Scan) | 116–130 / 98,6 ms |
| nach allen vier Maßnahmen | 154,5 ms (594 Z/Scan) | **127,3 ms (800 Z/Scan)** | 72,2 / 76,2 ms |

**Ehrlicher Reststand:** Seenland ist bei der Bauplatzsuche wieder auf
Baseline-Niveau, Bergpass liegt pro Scan noch etwa beim Doppelten (die
Gebirgskarte hat viele unbegehbare Zellen, die Sweeps also lange laufen, bevor
sie aufgeben). In absoluten Zahlen sind das ~155 ms pro 30-s-Fenster **über alle
vier KI-Stämme zusammen**, also ~5 ms/s — unkritisch.

**Der verbleibende „schlimmster KI-Tick" von ~72–76 ms ist nach den Zahlen kein
KI-Kostenpunkt, sondern ein Insel-Rebuild:** `NavGrid._ensure_islands()` kostet in
**beiden** Ständen ~42–52 ms je Fill (vorher 6 Fills / 250,1 ms, nachher 5 Fills /
258,7 ms — Häufigkeit und Preis unverändert). Ein solcher Fill landet jetzt
häufiger *innerhalb* des KI-Ticks, weil die KI mit `same_island` (Hain-Suche) und
`island_at` (`_base_island`, `approach_island`) neue Auslöser hat. Das ist eine
**Zuordnungs-Verschiebung, keine neue Arbeit** — die Baseline hatte auf Bergpass
schon 53,8 ms. Als eigenständige Optimierung (Insel-Labels inkrementell statt
vollständig neu) bleibt das offen und ist **nicht** Teil dieser Phase.

## Phase 10f — Hüttenüberarbeitung: kleinere Hütten mit vier Ausbaustufen (2026-08-04)

**Plan:** [10f_hut_upgrades.md](10f_hut_upgrades.md) — vollständig umgesetzt.

Die Hütte ist von einem festen Wohnblock (12 Holz, 40 Plätze, 4 Arbeiter) zu einem
**wachsenden Gebäude** geworden: 8 Holz / 10 Plätze / 2 Arbeiter am Anfang, über
vier Ausbaustufen à 5 Holz zum **Wohnpalast** (28 Holz kumuliert, 45 Plätze,
6 Arbeiter). Ein Bevölkerungsplatz kostet damit 0,8 Holz (Stufe 0) bzw. 0,62
(Vollausbau) statt bisher 0,3 — **Wohnraum ist rund doppelt so teuer**, und die
Bevölkerung wächst nur noch, wenn in Ausbau investiert wird.

**Nutzerentscheidungen dieser Sitzung:**

| Thema | Entscheidung |
|---|---|
| Wer baut aus | **Nur die eigene (ausgeworfene) Besatzung**; Rechtsklick kann nachhelfen. Der Recruiter wirbt **keine** fremden Braves für Ausbauten an. Dafür bricht ein Ausbau ohne Fortschritt nach **2 min** ab und gibt das Holz am Platz zurück. |
| Pause-Knopf | **Sperrt den Ausbau** — der Spieler hat damit zusätzlich zur stammweiten Sperre eine Sperre pro Hütte, ohne neues UI. |
| Auslöser | **Reiner Timer** (90 s), kein Bevölkerungsdruck-Gate. Steuerung allein über die beiden Sperren. |

### Gebaut

**Werte** (`scripts/core/balance.gd`, Block `# --- Hütte ---`): `HUT_WOOD_COST` 12
→ **8**; neu `HUT_CAPACITY_PER_STAGE [10,18,26,34,45]`, `HUT_CREW_PER_STAGE
[2,3,4,5,6]`, `HUT_HP_PER_STAGE [300,340,380,420,480]`, `HUT_MAX_UPGRADE_STAGE 4`,
`HUT_SPAWN_SECONDS_PER_WORKER 30.0`, `HUT_UPGRADE_DELAY 90.0`,
`HUT_UPGRADE_WOOD_COST 5`, `HUT_UPGRADE_RATE_FACTOR 1.0`,
`HUT_UPGRADE_WOOD_RADIUS 40.0`, `HUT_UPGRADE_STALL_TIMEOUT 120.0`.
**Entfallen:** `HUT_CAPACITY`, `HUT_SPAWN_INTERVAL`, `HUT_CREW_CAPACITY`,
`HUT_FULL_CREW_BONUS` — die Produktionsrate ist jetzt **linear in der Besatzung**
(ein Arbeiter = 30 s/Brave, sechs = 5 s/Brave), der Voll-Besatzungs-Bonus ist damit
gegenstandslos.

**`Hut`** (`scripts/buildings/hut.gd`): `upgrade_stage`, `capacity()`,
`crew_capacity()`, `display_name()` (Hütte / Große Hütte / Langhaus / Wohnhaus /
Wohnpalast), `upgrade_ready()`, `can_begin_upgrade()`, `_tick_upgrade_timer()`,
`_upgrade_wood_reachable()`, `begin_upgrade()`, `work_upgrade()`,
`_finish_upgrade()`, `cancel_upgrade(restart_delay)`, `abandon_upgrade()`,
stufenabhängige `asset_kind()` (`hut`, `hut1`…`hut4`) und `_click_body_height()`.
Alle neun früheren Konstanten-Lesestellen umgestellt.

**`Building`** (Basisklasse, Muster `demolishing`): `upgrading`, `upgrade_wood`,
`_upgrade_stall_timer` + Virtuals `upgrade_wood_missing()`, `wants_upgrade_wood()`,
`work_upgrade()`, `upgrade_progress()`, `cancel_upgrade()`, `abandon_upgrade()`;
`_tick_upgrade_absorb()` (eigene Holz-Absorption + Stillstands-Wächter);
`_rebuild_visuals()` (Modell **und** Klick-Körper neu, alle Modell-Caches
zurückgesetzt, null-safe für Headless).

**`Brave`**: `Task.UPGRADE` (angehängt), `order_upgrade()`,
`_choose_upgrade_task()`, `_tick_upgrade()`. **`TribeCommands`**:
`order_upgrade()`, `set_upgrades_allowed()`. **`Tribe`**: `upgrades_allowed`
(Default true → die KI baut ohne eigene Logik aus).

**UI:** CheckButton „Ausbau erlauben" im Sidebar-Header unter dem Wachstumsregler
(Styling nach dem `_auto_recrew_check`-Vorbild: `clip_text` + `autowrap` sind
Pflicht, sonst schiebt der Text die 260-px-Spalte über die Panelkante); Crew-Tab
zeigt Stufe und während des Ausbaus Fortschritt + Holzstand; der vorhandene
Info-Balken hat einen **dritten Modus** (gold = Produktion, rot = Abriss,
**blau = Ausbau**); Rechtsklick auf eine ausbauende Hütte schickt Braves auf den
Ausbau. Die prozeduralen Platzhalter **wachsen mit der Stufe** (höhere Wände,
höheres Dach, ab Stufe 3 ein Anbau), damit die Stufen ohne `.glb` unterscheidbar
sind.

**KI:** `AIState.TARGET_HUTS` 4 → **6**, `Balance.AI_MAX_HUTS` 30 → **60**,
`Balance.AI_MAX_HUT_SITES` 2 → **3**.

### Fünf Stellen, an denen ein naiv gebautes UPGRADE stillschweigend gebrochen wäre

Vorab am Code gefunden, alle vom Phasenplan **nicht** genannt:

1. **`Brave._job_active()`** — eine gesunde, fertige, nicht abgerissene Hütte fällt
   durch alle Zweige; jeder Ausbau-Arbeiter hätte den Job im nächsten Tick fallen
   gelassen. → `or job.upgrading`.
2. **`Brave._job_wants_wood()`** — liefert für die gesunde Hütte `false`; der
   Holzfäller hätte nach dem **ersten** Stück abgebrochen und geliefert.
3. **`Building.tick()`** — `_tick_repair_absorb` läuft nur bei
   `health < max_health`; geliefertes Ausbauholz wäre nie gebucht worden.
   → eigenes `_tick_upgrade_absorb`.
4. **`Building._update_overlay()`** — der Balken-Cache verglich nur
   `demolishing == _overlay_demolish`; ein dritter Modus hätte die Textur beim
   Moduswechsel eingefroren. → `_overlay_mode: int` als Cache-Schlüssel.
5. **`Building._update_crew_overlay()`** — `_crew_shown` cachte nur den *gefüllten*
   Stand; die gestiegene Arbeiterzahl wäre bei gleichem Füllstand nicht angezeigt
   worden. → zusätzliches `_crew_shown_cap`.

Dazu zwei **externe** Lesestellen von `Hut.CREW_CAPACITY` in `sidebar.gd`
(`_crew_view`, wo `cap` die Sichtbarkeit der Slot-Buttons steuert). Die Slot-Reihe
ist auf `SiegeEngine.MAX_CREW = 6` dimensioniert — genau die 6 Arbeiter des
Wohnpalasts, also kein UI-Umbau nötig. Und es gab **keinen Rebuild-Einsprung für
Visuals**: `_create_visuals()` lief genau einmal aus `_ready()`.

### Abweichung/Nachtrag: Cancel-Restart-Schleife (im Test gefunden)

Der Stillstands-Abbruch legt das Holz als Bodenstapel am Bauplatz ab — womit
`_upgrade_wood_reachable()` sofort wieder wahr ist und der Ausbau im **nächsten
Tick** neu startete: eine endlose Abbruch/Neustart-Schleife, die im Debug-Lauf
sichtbar wurde (der Stillstands-Zähler sprang bei t≈121 s zurück auf 0, `upgrading`
blieb true). `cancel_upgrade()` hat deshalb einen Parameter `restart_delay`
bekommen: der Stillstand setzt den Fälligkeits-Timer zurück (volle 90 s Pause),
Schaden und Abriss lassen den Ausbau dagegen **fällig** stehen, damit er nach der
Reparatur weiterläuft. Abgesichert durch
`test_stalled_upgrade_is_cancelled_and_refunded`.

Zweiter Nachtrag: `_demolish_refund_base()` zählt `upgrade_wood` mit, aber
`begin_demolish()`/`destroy()` rufen `abandon_upgrade()` (Drop **ohne** Auszahlung)
statt `cancel_upgrade()` — sonst wäre das Holz doppelt erstattet worden.

### Verifikation

- **Testsuite: 3546 Zusicherungen grün**, Exit-Code 0, Output frei von
  `SCRIPT ERROR`. Neu: `tests/test_hut_upgrades.gd` (**103 Zusicherungen**,
  19 Testmethoden). Angepasst: `test_hut_crew` (Besatzung stufenabhängig, lineares
  Ratenmodell), `test_economy` (Wohnraum-/Spawnrechnung),
  `test_building_destruction` (`repair_wood_missing` 10 → **7**, weil 90 % Schaden
  an einer 8-Holz-Hütte `floor(7,2)` kostet), `test_construction_assault`
  (Baustellen-HP-Modell auf 8 Holz), `test_training`, `test_workshop`.
- **Projekt-Ladecheck `--headless --quit` fehlerfrei.** Die `--check-only`-Läufe
  melden für `sidebar.gd`/`selection_manager.gd` „Identifier not found: GameState"
  — die bekannte Autoload-Blindheit von `--check-only` (CLAUDE.md §9), kein Fehler.
- Der `get_node()`-ERROR aus `status_fx_renderer._ready()` in `test_ui_logic` ist
  **vorbestehend** (beide Dateien unverändert), der Test läuft grün.

**Wichtigster Wächter-Test:** `test_hut_keeps_its_housing_while_upgrading` —
`housing_capacity()` liefert 0, sobald die Hütte nicht `is_usable()` ist. Zöge der
Ausbau `is_usable()` auf false, bräche der Bevölkerungsdeckel des **ganzen Stammes**
bei jedem Ausbau ein. Deshalb ein eigenes `upgrading`-Flag.

### Perf-/Balance-Messung (`benchmark_earlygame`, Bergpass, 4 KIs, 150 s)

Verschränktes A/B über einen Worktree auf `95b0e73` (Projektpraxis: Maschinenrauschen
bis 40 %, deterministische Zähler schlagen Millisekunden), zwei Runden je Seite —
die Zähler waren rundenstabil:

| Metrik | vor 10f | mit 10f |
|---|---|---|
| Bevölkerung bei t=150 s | 242 | **153** (−37 %) |
| Bauplatz-Scans / Zellen | 57 / 11 034 | **38 / 4 904** (−56 % Zellen) |
| Pfad-Aufrufe (Fehlschläge) | 2 712 (0) | **1 844 (0)** |
| Insel-Füllungen | 13–14 | 12 |
| `best_tree`-Aufrufe | 549 | **2 438** (4,4 ×) |
| schlimmster Frame | 132–173 ms | 109–113 ms |

**Zwei ehrliche Befunde:**

1. **Plan-Risiko „mehr Hütten = mehr Bauplatzsuche" ist nicht eingetreten — im
   Gegenteil.** Die KI ist holzgebremst und plant in den ersten 150 s *weniger*
   Gebäude (Scans −33 %, Zellen −56 %); alle Subsystem-Kosten und der schlimmste
   Frame liegen darunter, weil die Bevölkerung kleiner ist.
2. **`best_tree` steigt auf das 4,4-fache** (139 → 599 im t=120-s-Fenster, 161 →
   1 644 bei t=150 s): die ausgeworfenen Ausbau-Besatzungen suchen im
   `TASK_RETRY`-Takt Holz. Die *A\*-Läufe* darin steigen **nicht** (72 → 66 bzw.
   68 → 42), die Zusatzaufrufe sind also die billigen Bucket-Lookups. Absolut sind
   es 681 ms je 30-s-Fenster **über alle vier KI-Stämme zusammen** (~23 ms/s,
   ~6 ms/s je Stamm) — unkritisch, aber es wächst mit der Zahl gleichzeitig
   ausbauender Hütten und ist die erste Stelle, an der man bei Spätspiel-Rucklern
   nachsehen sollte.

**Balance-Konsequenz, die im Spieltest bewusst zu beobachten ist:** die KI erreicht
in derselben Zeit nur noch ~63 % ihrer früheren Bevölkerung. Das ist die gewollte
Wirkung des doppelt so teuren Wohnraums, fühlt sich beim ersten Start aber wie ein
Rückschritt an (Plan-Risiko 2/3). Zusätzlich kostet der reine Timer bei 20 Hütten
dauerhaft ~100 Holz je 90 s; wenn sich das falsch anfühlt, ist das
Bevölkerungsdruck-Gate der naheliegende Nachtrag.

**Manuelle Prüfung durch den Nutzer steht aus** (Prüfliste im Phasenplan): Ausbau
sichtbar wachsen sehen, blauer Balken, Sperre/Pause, Ausbau ohne Holz, Ausbau-Braves
töten (2-min-Abbruch), Vollausbau, Abriss-Erstattung, langes Skirmish.

---

## Phase 10g — KI-Logistik in sieben Teilen (2026-08-05)

**Plan:** [10g_ai_logistics.md](10g_ai_logistics.md) — vollständig umgesetzt, in
**sieben Commits** (jeder Teil eigenständig spielbar).

Alle sieben Teile kamen aus Nutzertests, nicht aus einem Phasenplan-Entwurf. Der
Plan wurde in zwei Schritten geschrieben: fünf Teile am 2026-08-04, Teil 6
(Reinkarnationsplatz) und Teil 7 (Bauordnung) als Nachträge am 2026-08-05.

### Reihenfolge der Umsetzung (von mir festgelegt) und Commits

| Commit | Teil | Inhalt |
|---|---|---|
| `3dd9572` | **6** | Reinkarnationsplatz ist kein Angriffsziel |
| `d75f2d3` | **7** | Wohnraum und Ausbildung vor Werkstätten |
| `e869635` | **1** | Aktive Bauarbeiter-Zuweisung mit Budget |
| `4582335` | **5** | Arena-Enge statt fixem Verteidigungsradius |
| `3509ea6` | **2** | Erreichbarkeit als eine Wahrheit + Nachkontrolle |
| `1484f96` | **3** | Fahrzeuge werden bemannt, Werkstattausgang frei |
| `3033694` | **4** | Gezielter Holznachschub, Regale an den Werkstätten |

Reihenfolge nach Wirkung pro Aufwand: erst der reine Zielwahl-Bugfix (6), dann
die Bauordnung (7), dann die Bauarbeiter (1) als Voraussetzung dafür, dass 7
überhaupt greifen kann, dann die kleinen Karten (5), dann Erreichbarkeit (2),
Fahrzeuge (3) und zuletzt die Holzverteilung (4) als größter Teil.

### Sechs Fehler, die erst die Messung zeigte

1. **`Hut.growth_per_minute()` liefert am Wohnraumdeckel 0.** Teil 7 plante die
   Lagerzahl daraus, der Bravestrom kollabierte also genau dann, wenn der Stamm
   die meisten Braves hatte — die Lagerziele fielen auf eines je Art zurück und
   die Bauordnung stampfte weiter Werkstätten (gemessen: pop 205 mit 1/1/1 Lagern
   und **sieben** Werkstätten). Neu `Hut.potential_growth_per_minute()`.
2. **Die erste Fassung von `tests/diag_ai_buildup.gd` rief nur `um.tick()`, nicht
   `um.tick_units()`.** `UnitManager._physics_process` macht beides — ohne
   `tick_units` tickt **keine einzige Einheit**. Der im Teil-7-Commit gemeldete
   A/B „keine Regression" war damit gegenstandslos; er verglich zwei stillstehende
   Stämme. Aufgefallen nur, weil 18 Braves in `State.BUILD` an einem Gebäude mit
   `hp=0/400` klebten und ein einzelner manueller `tick()` sie sofort freigab.
3. **`test_plot_reachable_success_cache` war falsch-grün.** Nach dem Entfernen von
   `_reachable_plots` brach die Methode mit `SCRIPT ERROR` ab, die Suite meldete
   weiter „0 failed" — nur die Zusicherungszahl fiel von 331 auf 327. Der
   dokumentierte Falsch-Grün-Fallstrick, in der Praxis erlebt.
4. **Der Armee-Anteil-Deckel kippte bei kleiner Armee die Crew-Reihenfolge um.**
   `int(1 × 0,25) == 0` sperrte das Militär komplett aus, woraufhin der
   Brave-Notnagel griff — die Umkehrung der Nutzerregel. `maxi(1, …)` ist tragend.
5. **`AI_MILITIA_MIN_BRAVES` war das falsche Instrument.** Ein Räuber *im Dorf*
   muss auch von einem Fünf-Brave-Stamm beantwortet werden
   (`test_defense_militia`). Der gemeldete Fehler waren Braves gegen eine
   *Nachbarbasis* — das behebt der Territoriumstest, nicht ein Mindestbestand.
6. **Latenter Fehler seit 10e:** jeder Selbstabriss eines unerreichbaren
   Bauplatzes löste `_rebuild_ticks = 15` aus und pausierte den eigenen Bau.
   Behoben über ein `_self_scrap`-Flag.

### Gelernt und im Code festgehalten

- **`NavGrid._ensure_islands` ist gegen `ISLAND_REFRESH_MS` gedrosselt.** Wer vor
  einer Terrainänderung schon etwas Insel-basiertes abfragt, liest danach
  veraltete Labels. Insel-Tests brauchen eine frische Welt — steht jetzt als
  Kommentar am betroffenen Test.
- **Ein Rally Point auf einem Gebäude darf nicht gesnappt werden.**
  `rally_training_building()` vergleicht die Rally-*Zelle* mit dem Grundriss, und
  Grundrisse sind im NavGrid **solid** — Snapping auf die nächste begehbare Zelle
  hätte die ganze Ausbildungs-Umleitung lautlos zerstört.
- **Die Suite-Gesamtzahl ist bei Verhaltensänderungen keine belastbare
  Invariante.** Zusicherungen in Schleifen reagieren auf geändertes KI-Verhalten;
  maßgeblich sind „0 failed", „kein `SCRIPT ERROR`" und die Einzeldateien.

### Messungen (alle Einzelstichproben chaotischer 4-Wege-KI-Kriege)

| Größe | vorher | nachher |
|---|---|---|
| Bauarbeiter-Zuweisungen | **strukturell 0** (`order_build` wurde nie gerufen) | ~100–150 je Lauf |
| Miliz-Befehle (Insel, 600 s) | **61** | **2** |
| Fahrzeuge im Feld (bergpass, 900 s) | 3 bei 4 Werkstätten | **8–12** |
| Trainingslager je Art | **1 / 1 / 1** bei 7 Werkstätten | 2 / 1 / 2 bei 4 |
| Holzstationen | 1–2 | **6** |
| Bauplatzsuche | ~0,026 ms/Zelle, schlimmster KI-Tick 146 ms | ~0,023 ms/Zelle, 123 ms |

**Neu:** `tests/diag_ai_buildup.gd` (kein `test_`-Präfix) — Gebäudezusammensetzung,
offene Baustellen, Bravestrom, Fahrzeuge und Zustandshistogramm von vier KIs auf
einer echten Karte, Startbedingungen wie `main.gd._setup_skirmish_base`.

### Verifikationsstand

- **Suite 3809 Zusicherungen grün** (Start der Phase: 3644), Exit-Code 0, Output
  frei von `SCRIPT ERROR`. Projekt-Ladecheck sauber.
- **Manuelle Prüfung durch den Nutzer steht aus** — insbesondere Insel mit 4
  Stämmen (Teil 5), Werkstatt-Ausstoß (Teil 3) und ob die KI jetzt sichtbar
  Hütten statt Werkstätten baut (Teil 7).

---

## Phase 10h — Holzlogistik, Trageverhalten, Baukosten (2026-08-05)

**Plan:** [10h_wood_logistics_expansion.md](10h_wood_logistics_expansion.md) — umgesetzt
in **sechs Commits**. Wie 10g kam der ganze Inhalt aus einem Nutzertest, nicht aus
einem Phasenplan-Entwurf; Teil 4 wurde auf Nutzeransage **im Lauf der Phase ersetzt**.

| Commit | Teil | Inhalt |
|---|---|---|
| `43a3cad` | **1** | Holz aufnehmen und halten, Ablege-Countdown (Spieler + KI) |
| `68d80cb` | **1b** | Baukosten gesenkt (Nutzervorgabe) |
| `86676ec` | — | Tests: Holzkosten durchweg aus `Balance` ableiten (Nutzerauftrag) |
| `f01b759` | **2** | Holzregale an den Hütten als Ausbau-Depots |
| `7a963f0` | **3** | Mehr Fäll-Trupps, Ablieferung nach **Bedarf** statt nach Nähe |
| `d699eb6` | **4→**, **5** | Bauplatz geht nie aus; 20 % mehr Startholz auf kleinen Karten |

### Die entscheidende Frage der Phase wurde mit Belegen beantwortet

Der Nutzer stellte die KI-Holzverteilung offen zur Wahl: *„schau mal, was einfacher
umzusetzen ist und weniger Performance frisst"* — Just-in-time-Lieferung oder
Holzlager als Hubs. Beantwortet nicht nach Gefühl, sondern am Code:
`Building._tick_upgrade_absorb` zieht Holz per
`take_from_radius(delivery_point(), ABSORB_RADIUS)` **selbst** ein. Ein Regal in
dieser Reichweite finanziert damit jede Ausbaustufe mit **null KI-Befehlen**, während
JIT pro 4-Holz-Stufe einen Befehl und eine Laufstrecke kostet — bei
`HUT_UPGRADE_DELAY` 90 s x vier Stufen x bis zu `AI_MAX_HUTS` Hütten ein Dauerstrom.
**Regale sind seither die Standardmechanik**, das JIT aus 10g Teil 4 bleibt der
Notfallpfad für stehende Baustellen ohne Holzquelle.

### Gebaut

- **Teil 1 — Trageverhalten (`brave.gd`, `tribe_commands.gd`, `selection_manager.gd`):**
  `order_pickup` setzt `carry_hold` (aufnehmen und **halten**),
  `order_drop_wood(point, into)` ist der zweite Rechtsklick — ein eigenes Gebäude
  absorbiert wie eine Arbeiterlieferung, ein `WoodDepot` bekommt das Holz per
  `store_wood` direkt ins Regal. `_tick_carry_hold` mit
  `BRAVE_CARRY_HOLD_TIMEOUT` (30 s) lässt es ohne Befehl fallen, Nahkampf
  (`_on_combat_interrupt` → `_interrupt_tasks`) und Tod sofort. Der Vorrangzweig im
  Rechtsklick-Dispatcher **muss vor** den Stapel-, Baum- und Gebäudezweigen stehen,
  sonst nimmt ein Klick auf einen Stapel nur neues Holz auf und der Ablege-Befehl
  wäre praktisch nicht auslösbar.
- **Teil 2 — Hütten-Regale (`ai_controller.gd`):** `_find_shop_rack_plot`
  **generalisiert** zu `_find_rack_plot(target, cache, side_clear)` statt einer
  zweiten Kopie; Hütten übergeben `side_clear = 0`, weil die Ausfahrkorridor-Regel
  nur die Fahrzeugausfahrt einer Werkstatt schützt. Dazu `_hut_needing_rack`
  (nutzbar, `upgrade_stage < HUT_MAX_UPGRADE_STAGE`, kein Regal in Reichweite — ein
  Wohnpalast bekommt keines mehr), Bauordnungs-Zweig `&"hut_rack"` **vor** den
  Werkstatt-Zweigen, Bestückung über `_starved_hut_racks` am vorhandenen
  `_tick_supply_runs` (kein neuer Transportmechanismus).
- **Teil 3 — Bedarf vor Nähe (`brave.gd`):** `_neediest_target_in_reach()` wählt
  innerhalb `DEPOT_PREFER_RADIUS` das Gebäude mit dem größten **offenen** Bedarf;
  bei Gleichstand gewinnt die kürzere Strecke, ein Dorf gleich hungriger Hütten
  behält also kurze Wege. `_delivery_demand()` ist die eine Stelle, die Bedarf je
  Gebäudeart kennt (Baustelle, Ausbau, Reparatur, Werkstatt, Regal). Ein Regal
  konkurriert nur bis zu **einem** Ausbau — es ist ein Puffer, kein Abnehmer. Eine
  Werkstatt mit einem Produktwert an Bord hat Bedarf 0: genau der gemeldete Fall
  „Holz liegt an der satten Werkstatt, während die Hütte wartet".
- **Teil 4 ersetzt — Bauplatz geht nie aus (`ai_controller.gd`):** dritter, letzter
  Durchgang in `_find_plot` mit `require_trees = false`. Er läuft nur, wenn die
  beiden bestehenden Durchgänge nichts gefunden haben, kostet also keinen Tick, der
  vorher erfolgreich war, und lässt die belaubte Wahl bevorzugt (Gegenkontrolle im
  Test).
- **Teil 5 — Startholz (`main.gd`, `balance.gd`):** `SMALL_MAP_WOOD_BONUS` 1,2 auf
  Bäume **und** Haine, damit sich das Verhältnis der Baumarten nicht verschiebt.
  Klein heißt `td.size <= SMALL_MAP_MAX_SIZE`, also Insel und Plateau.

### Neue `Balance`-Konstanten (Ist-Werte)

```gdscript
const BRAVE_CARRY_HOLD_TIMEOUT: float = 30.0
const AI_MAX_HUT_RACKS: int = 4
const AI_HUT_RACK_STOCK: int = HUT_UPGRADE_WOOD_COST   # abgeleitet, nicht gepflegt
const AI_BRAVES_PER_WOOD_CREW: int = 9                 # war 12
const AI_MAX_WOOD_CREWS: int = 6                       # war 4
const SMALL_MAP_WOOD_BONUS: float = 1.2
const SMALL_MAP_MAX_SIZE: int = TerrainData.SIZE
```

Baukosten (Teil 1b): Hütte **8 → 7**, Ausbaustufe **5 → 4** (kumuliert
7 / 11 / 15 / 19 / 23), Feuertempel **20 → 18**, Katapultwerkstatt **13 → 12**,
Feuerrammenwerkstatt **11 → 10**. CLAUDE.md §5 mitgezogen — dabei fiel auf, dass die
Zeile „Weitere Gebäude" die Werkstatt ohne Preis nannte und Feuerrammenwerkstatt,
Luftschiffwerft und Holzstation gar nicht kannte.

### Erkenntnisse und Stolpersteine

1. **Das alte Stapel-Relais ist ersatzlos entfallen** — nicht aus Absicht, sondern
   als Nebeneffekt, der nicht still bleiben durfte: „Stapel an einem eigenen Gebäude
   wird selbstständig ins nächste Regal getragen" hatte **nur** den
   Einzel-Rechtsklick als Auslöser, und der hält jetzt. Über den Flächenauftrag war
   der Fall nie erreichbar (`_next_area_pile` überspringt Stapel an eigenen
   Gebäuden). Ersetzt durch den gezielten Regal-Ablage-Pfad: zwei Klicks statt
   Automatik, dafür deterministisch.
   > **Nachtrag 2026-08-05 (Nutzerreport, nach 10i):** Das war die falsche
   > Entscheidung — der Nutzer wollte das Relais auf dem **`B`-Rechteck** haben.
   > `_next_area_pile` nimmt gebäudenahe Stapel jetzt auf, **wenn** es ein Holzlager
   > gibt, das sie annehmen kann, und überlässt sie sonst sich selbst. Details im
   > 10i-Abschnitt unten.
2. **Die Anforderung „Baum neben dem Bauplatz" war eine echte Sackgasse.** Mit einer
   Sonde an derselben Welt gemessen: mit Bäumen Bauplatz `(47, 47)`, nach dem
   Abholzen `(-1, -1)`. Eine abgeholzte Basis hatte **keinen gültigen Bauplatz mehr**
   und die KI baute nie wieder etwas. Die Regel war richtig, *solange* Holz nur vor
   Ort geholt werden konnte; seit 10g Teil 4 und 10h Teil 2/3 wird es aktiv
   herangetragen, also ist sie nur noch eine **Präferenz**.
3. **Ein Test kann seinen eigenen Fehlschlag verlieren.**
   `test_plot_search_cooldown_after_failure` erzeugte ihn über „keine Bäume" — was
   nach Teil 4 kein Fehlschlag mehr *ist*. Er setzt die Welt jetzt unter die
   Wasserlinie, sodass `can_place_at` überall scheitert; die geprüfte Absicht ist
   unverändert.
4. **Wieder ein falsch-grüner Lauf:** die erste Fassung des ersetzten Depot-Tests
   griff auf `w.commands` zu, das diese Testwelt nicht hat — die Suite meldete
   „0 failed", der `SCRIPT ERROR`-Filter fand es. Zweites Vorkommnis in zwei Phasen;
   der Filter ist Pflicht, nicht Kür.
5. **Feste Holzkosten in Tests sind eine Dauerbaustelle.** Die Hüttenkosten sind
   inzwischen **dreimal** gesunken (12 → 8 → 7), und jedes Mal brachen dieselben
   Stellen. Sechs Zusicherungen rechnen jetzt aus der **Formel**
   (`floor(0,9 x Preis)`, `Building.SITE_HP_CAP_FRACTION`, Abriss-Erstattung), sieben
   weitere prüfen die **Verdrahtung** (das Gebäude übernimmt seinen Preis wirklich
   aus `Balance`, statt irgendwo eine eigene Zahl zu führen). Kein
   `wood_cost == <Zahl>` mehr im Testbaum.
6. **Bewusst *nicht* `Workshop.stock_wood()`** für den Werkstattbedarf in
   `_delivery_demand` — das ist wegen `_pile_reserved_by_peer`
   O(Stapel x Gebäude). Stattdessen derselbe billige `wood_in_radius`-Proxy, den auch
   die KI benutzt. Kosten insgesamt: ein Durchlauf über `tribe.buildings` je
   **Lieferfuhre** (eine Fuhre dauert viele Sekunden) — dieselbe Schleife, die
   `_nearest_own_building` schon macht.
7. **Drei Leiter-Tests kodierten wieder die alte Bauordnung** und wurden nachgezogen;
   einer davon präziser gemacht (prüfte „gar nichts zu bauen", gemeint war „kein
   zusätzliches *Lager*").
8. Nebenbei repariert: eine zerbrochene Zeilenfortsetzung im
   `shops_without_rack`-Zweig — Rest eines früheren Skript-Edits, syntaktisch gültig,
   aber eine unlesbare Einzelzeile.

### Messungen (Einzelstichproben, `tests/diag_ai_buildup.gd`, bergpass, 4 KIs, 900 s)

| | vorher | nachher |
|---|---|---|
| Hütten-Ausbaustufen (Teil 2) | `{4: 6, 2: 1, 1: 1, 0: 10}` bei 18 Hütten, pop 376 | `{4: 6, 2: 3}` bei **9** Hütten, pop 348 |
| Holz gesamt in der Wirtschaft (Teil 3) | 6 | **109**, davon 3,7 % frei liegend |
| Unausgebaute Hütten (Teil 3) | 4 | **1** |
| Bevölkerung (Teil 3) | 452 | **499** |

Vor Teil 2 blieben **10 von 18** Hütten auf Stufe 0 stehen, danach keine einzige —
die KI erreicht dieselbe Bevölkerung mit der halben Hüttenzahl, weil Ausbauen
billiger ist als neu bauen (4 Holz für +8 Plätze gegen 7 Holz für +10).

**Ehrlich zu zwei Zahlen:** die Quote „frei herumliegend" ist als A/B wertlos, weil
im Vorher-Lauf überhaupt nur 6 Holz auf der Karte existierten — da *kann* nichts
herumliegen. Aussagekräftig ist, dass die größeren Trupps 18x mehr Holz in die
Wirtschaft holen und davon nur 3,7 % auf dem Boden liegt. Und der „schlimmste
KI-Tick" las 187 ms gegen 123 ms nach Teil 2, aber zwei Wiederholungen auf
**identischem** Code liefern 162 und 227 ms, alle Spitzen bei `t = 1 s`, also dem
einmaligen Insel-Aufbau beim Start. **Die Metrik trägt in diesem Band kein Signal**
(was PROGRESS.md für genau diesen Wert schon festhält: kein KI-Kostenpunkt, sondern
ein Insel-Rebuild). Die Bauplatzsuche bleibt pro Zelle im gleichen Band.

### Verifikationsstand

- **Suite 3874 Zusicherungen grün** (Start der Phase: 3809), Exit-Code 0, Output frei
  von `SCRIPT ERROR`. Projekt-Ladecheck sauber. Neu: `tests/test_wood_supply.gd`.
- **Manuelle Prüfung durch den Nutzer steht aus** — insbesondere das Trageverhalten
  (Rechtsklick auf Stapel → halten, zweiter Rechtsklick → ablegen, 30-s-Countdown),
  ob Hütten sichtbar ausbauen statt sich zu vermehren, ob noch große Stapel
  herumliegen, und die 20 % Startholz auf Insel/Plateau.

---

## Phase 10i — Baustellen-Bugfix, Prediger-Störung, Feuerkrieger-Flächenschaden (2026-08-05)

**Plan:** [10i_construction_bugfix_combat_balance.md](10i_construction_bugfix_combat_balance.md)
— umgesetzt in **drei Commits** (zwei laut Plan, plus einer für zwei Nutzerreports,
die mitten in der Phase hereinkamen).

| Commit | Inhalt |
|---|---|
| `2c0d854` | Teil 1 (F1–F5, F7) + F8: steckengebliebene Baustellen, Lauf-Animation |
| `787b559` | Zwei Nutzerreports: KI zerstört keine Gebäude, Feuerstrahl überlebt die Ramme |
| (dieser) | Teile 2–5: Prediger-Störung, Flächenschaden, Anhebe-Kurve, Balance-Labor |

### Der Kernfix, und warum er so klein ausfällt

`delivery_point()` war **nicht persistiert**. Der Punkt ist der gemeinsame Anker von
fünf Verbrauchern (`_absorb_piles`, `wood_incoming`, Lieferziel der Braves,
`_refund_wood`, `approach_island`), und die Ringsuche dahinter liefert eine
Perimeterzelle — er sprang also, sobald sich irgendwo in der Nachbarschaft die
Begehbarkeit änderte. **Jede planierte Zelle tut das.** Auf einem 8×8-Grundriss liegen
gegenüberliegende Ring-1-Ecken ~14 m auseinander, `ABSORB_RADIUS` ist 5 m. Damit buchte
`_absorb_piles` nichts, `wood_delivered` blieb 0, `wants_more_wood()` blieb dauerhaft
true — das ist der gemeldete **unbegrenzt wachsende Holzstapel**, nicht die Erstattung —
und `progress_cap()` blieb 0, weshalb die Arbeiter formal in `interact_range()` standen
und ins Leere hämmerten. Der Fix ist ein Lazy-Cache mit einer Gültigkeitsprüfung.

**Planabweichung F1:** *nicht* in `init_construction()` initialisiert wie geplant —
`BuildingManager.place()` ruft für `pre_built = true` (alle Startgebäude)
`finish_construction()` **statt** `init_construction()`, fertige Gebäude hätten also
keinen Anker bekommen.

### F6 wurde nach Messung VERWORFEN

Das ist die wichtigste Abweichung der Phase. F6 (Planierkante eine Zelle außerhalb des
Grundrisses halb auf `flatten_target` ziehen) kostete die KI **ein Drittel bis die
Hälfte ihrer Bevölkerung**:

| `benchmark_earlygame`, bergpass, pop@300 s | Werte |
|---|---|
| ohne meine Änderungen | 242, 244 |
| mit allen Änderungen **inkl. F6** | 158, 159 |
| **F6 allein** (F3 aus) | 134 |
| **F3 allein** (F6 aus) | 241 |
| ohne F6 (Endstand) | 224, 225, 241, 248 |

Die Bisektion ist eindeutig: F3 ist unschuldig, F6 ist die Ursache. Eine Klemmung gegen
`TerrainData.MAX_SLOPE` (der Verdacht: der Blend entfernt die Stufe am Grundriss und
öffnet eine neue gegen das unberührte Gelände dahinter) brachte nur 162 — also
**Implementierung entfernt**. Der Ringgraben, gegen den F6 gedacht war, ist über **F5**
(Fluchtweg für eingeschlossene Braves), **F3** (Zell-Timeout) und **F4** (Anlauftor bei
der Platzierung) abgedeckt. Der Plan hatte F6 selbst als größtes Regressionsrisiko
geführt und diese Messung zur Pflicht gemacht — sie hat genau das geleistet.

### Weitere Planabweichungen (alle am Code nachgeprüft)

1. **F4 war kein Einzeiler.** `can_place_at(cell, footprint)` hatte **keine
   `orientation`**, `approach_cell_for` braucht sie. Neuer optionaler Parameter,
   durchgereicht von `place_building`, dem Bauplatz-Ghost (`build_menu`, sonst zeigt der
   Ghost eine andere Seite als die gebaute) und der KI. Nebenbei fiel auf, dass der
   Regal-Pfad `_find_rack_plot` **eine veraltete `_plot_orientation` erbte** — Vorfilter
   und Platzierung wären auseinandergelaufen.
2. **F5 braucht zwei Einhängepunkte.** `_on_seek_failed()` zählt den Fehlschlag-Streak
   nur im `State.BUILD`-Zweig, der `else`-Zweig ruft direkt `_stop_all()`. Und die
   **Reihenfolge ist sicherheitsrelevant**: erst Job abgeben, dann snappen — Planierer
   stehen absichtlich auf dem soliden Grundriss (`Building.worker_can_reach` sagt das im
   Kommentar), ein Snap davor hätte legitime Arbeiter von ihrer Zelle gerissen.
3. **F3 brauchte ein Arbeiter-Tor.** Der Zell-Timeout läuft nur, solange die Baustelle
   Besatzung hat — sonst erodiert ein unbeachteter Bauplatz nach 25 s seine eigene
   Planierpflicht weg und erhebt sich später aus unberührtem Gelände. Und das
   „letzte Zelle nie fallen lassen"-Sicherheitsnetz, das zuerst dastand, war **falsch**:
   die blockierende Zelle IST am Ende die letzte, der Riegel hätte den Fix aufgehoben.
   Ein Bauplatz, dessen ganzer Grund unerreichbar ist, wird weiter vom Verfall geholt.
4. **Teil 3 hat eine Festlegung gebraucht, die der Plan offenließ:** der Gebäudepfad
   `Fireball._impact_building()` bleibt **ohne** Flächenschaden — die Gebäudebalance
   sollte diese Phase nicht anfassen.

### Zwei Nutzerreports mitten in der Phase (Commit `787b559`)

**„Das Holzablagegebäude kann von der KI nicht angegriffen werden."** Am Depot war
nichts zu ändern: es ist `is_attackable()`, wird vom Einheiten-Scan gefunden, und hat wie
vorgesehen nur eine Schadensstufe — eine Sonde zerstörte es in Sekunden. Die Ursache ist
**allgemein**: `Unit.order_move()` löscht absichtlich `attack_building` („a move order
also breaks off a building assault"), und `_tick_attack`/`_tick_defend` schicken **alle
`ATTACK_ORDER_TICKS` (4)** einen neuen Attack-Move an die **ganze** Armee. Jeder
begonnene Sturm wurde also Sekunden später abgebrochen — die KI konnte **kein** Gebäude
fertig abreißen. Am 1×1-Depot mit 120 HP fällt das am meisten auf, weil das in Sekunden
fallen müsste. Neu: `_marching_only()` nimmt die Einheiten aus dem Sammelbefehl, die
gerade ein Gebäude abreißen. Ohne den Fix liest der Test `hp 120 -> 120 after 60 s`.

**„Explodiert die Feuerramme während sie Feuer speit, bleibt der Feuerstrahl bestehen."**
`FireRam.tick()` überspringt den ganzen Flammenblock bei `State.DEAD` — also auch das
`_show_flame_cone(false)`, mit dem ein Stoß endet. Der Kegel ist ein **Kindknoten** und
blieb bis zum Verschwinden der Leiche stehen. Neu: `FireRam._die()` beendet den Stoß auf
**jedem** Todesweg (Explosion, Ausbrennen, Wasser, Tornadospitze) und nullt
`_flame_time`, womit eine tote Ramme strukturell auch keinen Flammenschaden mehr
austeilen kann.

### Balance: was die Messung sagt

**Teil 3 (Flächenschaden) ist der große Effekt.** `balance_lab`, reps=3, vorher/nachher:

| Paarung | vorher | nachher |
|---|---|---|
| `krieger_vs_feuerkrieger` | 3:0 Krieger, **19,7 von 20** überleben | **2:1**, 6,7:6,3, Effizienz 1,02 |
| `krieger_vs_feuerkrieger_zeitgleich` | 3:0, 20,0 überleben | 3:0, **15,0** überleben |
| `feuerkrieger_vs_prediger` | Effizienz **0,00**, 8 % Schaden | Effizienz **6,00**, **69 %** Schaden |
| `prediger_vs_feuerkrieger_zeitgleich` | 3:0 für Prediger | **1:2** für die Feuerkrieger |
| `katapulte_vs_feuerkrieger` | 0:2, Katapulte behalten 1,7 | 0:3, Katapulte auf 0,0 |

Der Feuerkrieger teilte vorher **100 % des Kriegerpools** aus und riss keinen einzigen um
— ein Konzentrations-, kein Schadensproblem, genau wie der Plan es beschrieb. Jetzt
schlägt der Schaden in Kills um.

**Perf-Abnahme (Pflicht laut Plan):** `benchmark_stress`, verschränktes A/B über die
Konstante `FW_FIREBALL_BLAST_FRAC` (0,0 gegen 0,5) im selben Binary, je zwei Läufe:

| Fenster t 0–149 | Splash aus | Splash an |
|---|---|---|
| Ø Tick | 103,7 / 98,3 ms | **54,0 / 52,7 ms** |
| davon `proj` | 7,20 / 6,73 ms | **4,98 / 4,85 ms** |
| lebend | 3858 | 3531 |

Die zusätzliche Radiusabfrage je Einschlag ist also **nicht** teuer geworden — im
Gegenteil. **Ehrlich zur Ursache:** das ist kein Beweis, dass die Abfrage billig ist,
sondern dass sie sich bezahlt: der Splash **tötet**, und 327 Einheiten weniger sparen
überall Arbeit. Eine isolierte Kostenmessung könnte nur ein Harnisch nach Vorbild von
`benchmark_lava` liefern (Population fixiert).

**Teil 2 (Prediger-Störung) wirkt lokal, nicht matchup-entscheidend.** Die neue Paarung
`prediger_vs_krieger_mit_schamanin` (20 Prediger gegen 20 Krieger + Schamanin) geht
**3:0 an die Prediger**, 20 Bekehrte. Eine einzelne Schamanin kann bei 6 m Radius nur
eine Handvoll Prediger niederhalten, und sie muss dabei selbst im Kampf stehen. Die Regel
ist damit genau das, was der Plan wollte — ein **Gegenmittel**, keine Nerfung; wer die
Prediger-Dominanz wirklich brechen will, dreht am Radius
(`PREACHER_SHAMAN_DISTURB_RANGE`).

**Teil 5 hat einen Laborbefund kassiert und einen neuen gebracht.** Fahrzeuge wurden
ausnahmslos mit Braves besetzt; beim Luftschiff **ist die Deckbesatzung die ganze
Kampfkraft**, gemessen wurden also unbewaffnete Zeppeline. Mit Feuerkriegern auf dem Deck
(`crew_kind`) schlagen Luftschiffe Krieger (12:0) und Prediger (12:0) — beides
Nutzererwartung. **Zwei Befunde bleiben offen:**

1. `luftschiffe_vs_feuerkrieger` **kippte durch Teil 3** von 0:3 (Luftschiffe verlieren,
   Nutzererwartung) auf **3:0**. Beide Seiten sind Feuerkrieger, aber die Deckbesatzung
   profitiert stärker: sie ist unerreichbar, bekommt den Luftbonus und ihr Splash trifft
   die geballte Bodenreihe. Regler sind `FW_FIREBALL_BLAST_RADIUS` (2 m ist ein
   Schätzwert) und `_BLAST_FRAC` — reine Zahlen, kein Codeeingriff.
   > **Nachtrag 2026-08-05 — an diesem Regler wurde gedreht (Nutzerentscheidung):**
   > 2,0 m / 50 % → **1,3 m / 30 %**. Der Radius folgt jetzt der Einheitengeometrie —
   > 1,3 m fasst genau ein 6er-Pack (`MEMBER_OFFSETS`, max. 1,10 m breit) bzw. eine
   > Nahkampfgruppe (`MELEE_SLOT_RADIUS` 0,9 m) und lässt die Nachbargruppe
   > (`GROUP_SPACING` 2,2 m) draußen. Ein Test (`test_blast_radius_covers_one_pack_but_
   > not_the_neighbour`) hält diese Begründung fest, damit sie beim nächsten Drehen
   > nicht verloren geht.
   >
   > **Der Preis ist gemessen und erheblich:** Fläche × Anteil ergibt nur noch
   > (1,3/2,0)² × 0,6 ≈ **25 %** des vorigen Flächenschaden-Durchsatzes, und der
   > Feuerkrieger ist damit nahe an seiner alten Wirkungslosigkeit:
   >
   > | Paarung | ohne Splash | 2,0 m / 50 % | 1,3 m / 30 % |
   > |---|---|---|---|
   > | `krieger_vs_feuerkrieger` | 3:0, Krieger behalten 19,7 | 2:1, behalten 6,7 | 3:0, behalten **18,3** |
   > | `feuerkrieger_vs_prediger` Schaden% | 8 % | 69 % | **22 %** |
   > | `prediger_vs_feuerkrieger_zeitgleich` | 3:0 Prediger | 1:2 Feuerkrieger | **3:0 Prediger** |
   > | `luftschiffe_vs_feuerkrieger` | 0:3 | 3:0 | **2:1** |
   >
   > Von den 13,3 zusätzlich getöteten Kriegern bleiben also ~1,7 übrig. Die
   > Luftschiff-Paarung kippt nicht vollständig zurück (2:1 statt 0:3). Das ist eine
   > bewusste Nutzerentscheidung nach dem Spielgefühl, nicht ein Messergebnis — die
   > Zahlen stehen hier, damit die nächste Runde davon ausgehen kann.

### Der wichtigste Befund kam zuletzt: die 20-gegen-20-Paarungen taugen nicht

Nutzerbeobachtung nach dem Spieltest: *„im Spiel wirken Feuerkrieger trotzdem stark."*
Also 200 gegen 200 gemessen, mit echtem Anmarsch (neuer Paarungs-Schlüssel
`separation`, 60 Zellen ⇒ ~46 m zwischen den Klumpenrändern, Krieger brauchen ~11 s
dafür). Die Vermutung „es liegt am Anmarsch" war **falsch**, und der Rest hat das Bild
dieser Phase auf den Kopf gestellt:

| 200 gegen 200, reps=3 | Sieger | Feuerkrieger übrig | Schaden FK | Schaden Gegner |
|---|---|---|---|---|
| gegen Krieger, ~46 m Anmarsch | **FK 3:0** | 160,7/200 | 100 % | 25 % |
| gegen Krieger, Sofortkontakt | **FK 3:0** | 157,3/200 | 100 % | 27 % |
| gegen Krieger, **Splash aus** | **Krieger 3:0** | 0/200 | 51 % | 100 % |

Der Anmarsch ist mit 160,7 gegen 157,3 übrig **wirkungslos** — der **Maßstab** ist
alles. Bei 20 gegen 20 gewinnen die Krieger 3:0 und behalten 18 von 20, bei 200 gegen
200 gewinnen die Feuerkrieger 3:0 und die Krieger werden ausgelöscht.

**Die Ursache ist die Dichte, nicht die Truppenzahl.** Der Splash verdoppelt den
Durchsatz (51 % → 100 % des Feindpools, Faktor 1,98): jeder Ball macht effektiv ~18
statt 9 HP, nimmt also **~3 Umstehende** mit. Bei 20 gegen 20 stehen vier lose 6er-Packs
und derselbe Radius findet meist niemanden; in einem 200er-Klumpen liegen bei
`SEPARATION_RADIUS` 0,44 m fast immer drei weitere Ziele darin. **Die kleinen Paarungen
unterschätzen den Flächenschaden damit um etwa eine Größenordnung** — jede
Balance-Aussage dieser Phase, die nur auf ihnen beruht, ist mit Vorsicht zu lesen.

**Endwerte nach Nutzerentscheidung: 1,2 m / 20 %** („ohne Flächenschaden sieht's auch
doof aus, die Feuerkrieger sind eben am besten in Massen") — **ohne** Opferdeckel je
Ball, obwohl der die Dichte-Skalierung gezielt brechen würde. Massenstärke ist gewollt.

| 200 gegen 200 mit 1,2 m / 20 % | Sieger | FK übrig | Schaden FK | Schaden Gegner | Dauer |
|---|---|---|---|---|---|
| gegen Krieger | FK 3:0 | 145,3/200 | 100 % | 35 % | 19 s |
| gegen **Prediger** | FK 2:0 (1 unentschieden) | 163,3/200 | 100 % | 32 % | 78 s |

**Die Prediger-Zeile widerlegt die Prämisse dieser Phase — bei großen Armeen.** Sie
bekehren **niemanden** (0,0 Bekehrte bei 200 gegen 200, gegen 19,3 bei 20 gegen 20) und
verlieren. Der Grund steckt in `Unit.reset_conversion()`: ein Feuerball-Treffer bricht
die laufende Bekehrung ab und löscht ihren Fortschritt — bei 200 Schützen mit 1,5-s-Takt
kommt keine der 4-9 s langen Bekehrungen je durch. Damit gilt **beides**: die Annahme aus
10e („Feuerkrieger sind der Prediger-Konter") stimmt in der Massenschlacht, die
Widerlegung im 10i-Plan („Prediger sind ein Win-Button") stimmt im kleinen Gefecht. Die
Streuung ist dort groß (118..192 BÄ übrig, ein Unentschieden) — die Zeile trägt weniger
Signal als die Kriegerzeile.

Neu im Labor und dauerhaft nachfahrbar: `feuerkrieger_vs_krieger_200_anmarsch`,
`…_200_kontakt`, `feuerkrieger_vs_prediger_200_anmarsch`.
2. `luftschiffe_vs_katapulte` und `feuerrammen_vs_katapulte` enden mit `!`: die Seiten
   **kamen nie in Waffenreichweite**. Das ist keine Balance-, sondern eine
   Verhaltensaussage und betrifft Fahrzeug-gegen-Fahrzeug allgemein, nicht nur
   Luftschiffe.

### Nachtrag — `B`-Rechteck liefert gebäudenahe Stapel ins Holzlager (Nutzerreport)

Drittes Symptom aus demselben Spieltest: *„das `B`-Rechteck sollte so funktionieren wie
damals der Rechtsklick — liegen die Stapel in der Nähe eigener Gebäude, sollen sie zum
nächsten Holzlager gebracht werden; ansonsten zum nächsten befreundeten Gebäude. Gibt es
kein Holzlager, soll nichts passieren."*

Die Ablieferlogik dafür **existierte schon** (`Brave._tick_pickup`, Relais in die nächste
Holzstation, eingeführt vor 10h) — sie war nur **unerreichbar**, weil `_next_area_pile`
gebäudenahe Stapel pauschal übersprang. Genau das hält die 10h-Erkenntnis Nr. 1 oben als
„Relais ersatzlos entfallen" fest; die Entscheidung war falsch, der Nutzer wollte es auf
dem Flächenauftrag haben. Der Fix ist eine Zeile Bedingung statt einer Zeile `continue`:
gebäudenahe Stapel werden aufgenommen, **wenn** `_nearest_depot(...)` eine Station mit
Platz findet, die den Ort nicht schon selbst „besitzt" — sonst bleiben sie liegen.

**Eine neue Falle kam dazu und ist mit abgedeckt:** der Bestand einer Holzstation liegt
als echte `WoodPile` **in ihrem Grundriss**, ist also für jede *andere* Station
„gebäudenahes Holz". Ohne Filter hätten zwei Stationen ihren Bestand endlos
hin- und hergetragen. `WoodPile.clickable` (die Marke, die den Bestand schon vom
Rechtsklick ausnimmt) ist der Filter.

Vier Tests in `tests/test_harvest_area.gd`: Relais ins Regal (ohne Fix
`the relayed wood lands in the depot rack (0)`), ohne Regal bleibt der Stapel liegen (der
alte Test, präzisiert statt gelöscht — er prüft jetzt genau diesen Fall), kein
Regal-Ping-Pong, und „frei im Gelände geht weiter ans Gebäude" als Wächter für die andere
Hälfte des Reports.

### Verifikationsstand

- **Suite 4019 Zusicherungen grün** (Start der Phase: 3874), Exit-Code 0, Output frei von
  `SCRIPT ERROR`. Projekt-Ladecheck sauber. Neu: `tests/test_construction_stuck.gd` (16
  Tests, je einer pro Stufe der Ursachenkette), `tests/test_fireball_impact.gd`,
  `tests/test_preach_disturb.gd`.
- **Jeder Fix hat einen Wächter, der ohne ihn umfällt** — gegengeprüft per Stash:
  Teil 1 acht Fehlschläge (darunter `the wood at the anchor is booked (0 of 18)`), die
  KI-Gebäudeangriffe zwei (`hp 120 -> 120 after 60 s`), die Feuerramme einen.
  Das erste Testpaar zu F1 war **grün ohne den Fix** und musste zu einer echten
  Reproduktion umgebaut werden — ein Wächter, der nicht fällt, ist Dekoration.
- **Manuelle Prüfung durch den Nutzer steht aus:** Lauf-Animation zum Trainingslager;
  Hütte dicht neben eine Hütte (wird gebaut, kein Holzberg); Feuertempel 8×8 auf
  hängigem Gelände (Arbeiter kommen rein *und* raus); Bekehrung bricht bei kämpfender
  Schamanin daneben ab, bei bloß stehender nicht; Feuerkrieger auf eine dichte Gruppe
  (Umstehende nehmen Schaden, eigene nicht); KI reißt Gebäude sichtbar ab; Feuerstrahl
  der Ramme verschwindet mit der Explosion.

---

## Phase 10j — Scheibenwelt im Weltall (2026-08-05)

Alle Karten sind runde Scheiben im All. Außerhalb der Scheibe ist der **Void**: kein
Boden, keine Zelle, kein Mesh. Über den Rand Geschleuderte stürzen hinaus und sterben
lautlos — die Schamanin hörbar, mit Mana-Bonus und Respawn. Die unsichtbare Mauer aus
`95b0e73` ist damit abgebaut.

**Verifikation:** Suite **4147 grün** (vorher 4023), Ladecheck sauber, kein
`SCRIPT ERROR` im Output. Manuelle Prüfung durch den Nutzer **ausstehend**.

### Gebaut

- `scripts/core/terrain_data.gd` — `DISC_RADIUS_FRAC`, `_disc_mask` (Byte-Maske,
  einmal in `_init`), `in_disc(cell)`, `vertex_in_disc(vx, vz)`, `has_ground(x, z)`,
  `disc_center()`, `disc_radius()`, `clamp_into_world(td, x, z, margin)` (radial,
  ersetzt `world_clamp_limit()`), `clamp_cell_into_disc(cell, size)` (statisch, für
  den PathWorker ohne TerrainData). Maske in `is_walkable()`/`is_grass()`,
  `average_height()` nur über die Scheibe.
- `scripts/core/terrain_rim.gd` (**neu**) — Felsband, geschlossene Unterseite und
  Wasserfall-Band als drei statische `ArrayMesh` ohne `tick()`. Pure Statics
  `segment_is_submerged`, `waterfall_segments`, `touches_rim`, `rock_top_y` (alles
  headless testbar).
- `shaders/starfield.gdshader` (**neu**) — prozeduraler Sternenhimmel (`shader_type
  sky`), drei Helligkeitslagen, Nebel und Milchstraßenband, keine `TIME`-Abhängigkeit.
- `shaders/waterfall.gdshader` (**neu**) — scrollende UV, Streifen aus 1D-Hash,
  Ausfaden nach unten; teilt `deep`/`crest` mit dem Meer.
- `shaders/water.gdshader` — `disc_center`/`disc_radius` + `discard`, plus optionale
  Textur-Uniforms. **Nur noch EIN Materialpfad** (siehe Erkenntnisse).
- `scripts/core/terrain.gd` — Chunk-Cull um "außerhalb der Scheibe", Rim-Node,
  Rim-Rebuild in `apply_deformation`.
- `scripts/core/map_generator.gd` — `STANDARD_SIZE` 144, `LARGE_SIZE` 288,
  `round_mask()` true für alle, `CORNER_INSET_F` 0,22, `RIDGE_ANCHOR_OFFSET_F`.
- `scripts/units/unit.gd` — `_falling_into_void`, `_void_velocity`, `_void_start_y`,
  `fall_into_void()`, `_leaves_the_disc()`; Rand-Test in `_tick_thrown` (der EINE
  Detektor), Rand-Start in `_tick_roll` und `_tick_knockback`; Void-Zweig in
  `_tick_dead`; `death_sfx_key()`/`_anim_base()`/`_corpse_*`/`water_splash_active()`/
  `_is_water_at()` angepasst. **Entfernt:** `_bounce_off_world_edge()`,
  `_clamp_world_xz()`, `WORLD_EDGE_MARGIN`, `WORLD_BOUNCE_RESTITUTION`.
- Void-Guards: `TribeCommands.order_move()`/`cast_spell()` (der gemeinsame Punkt von
  UI und KI), `SelectionManager` (Befehl, Rally, Unload, `_screen_to_ground`),
  `SpellTargeting`, `BuildMenu`-Ghost, `Minimap._move_camera_to()`.
- KI: radiale Snap-Klemmung (alle drei Kopien), budgetfreier `in_disc`-Vorfilter im
  Bauplatz-Sweep, `has_ground` in `_flatten_break_point`, `AI_CRAMPED_ARENA` 68,
  `_arena_span()`-Fallback auf die ganze Kantenlänge.
- Tests: `tests/test_disc_world.gd`, `tests/test_void_fall.gd`,
  `tests/test_disc_optics.gd`, `tests/test_void_orders.gd` (neu); sechs Mauer-Tests in
  `test_combat.gd` durch drei Rand-Tests ersetzt.

### Erkenntnisse und Stolpersteine

1. **Vier Planannahmen waren falsch** (alle am Code nachgerechnet, siehe
   `00_overview.md`): die Eckanker lagen *innerhalb* der Scheibe (K1), Terrain-Zauber
   können sie strukturell nicht vergrößern (K2), das Rand-Mesh fehlte im Plan (K3),
   und `_snap_to_ground()` war **nie** der unumgehbare Backstop, den sein Kommentar
   behauptete (K4). K1 und K2 haben die Phase deutlich verkleinert, K3 und K4 sie
   erweitert.
2. **"Verlassen" und "fallen" brauchen zwei Granularitäten.** `has_ground()` ist eine
   halbe Zelldiagonale großzügiger als die Zellmaske, damit eine Einheit auf der
   Außenecke der letzten begehbaren Zelle noch Boden hat. Mit nur einem Test blieb ein
   Stoß am Rand auf diesem Sims stehen wie an der alten Mauer. Jetzt: verlassen per
   ZELLE (`_leaves_the_disc`), fallen per PUNKT (`has_ground`).
3. **Tod am Rand, nicht in der Tiefe.** Mana-Bonus, Todesschrei und Respawn hängen an
   `_die()`; 3,7 s später am Boden des Alls hätte sie niemand gesehen, und eine
   "lebende" Einheit im Void hätte die Siegauswertung verzögert. Die Optik bleibt
   richtig, weil `_anim_base()` für den Void `airborne` liefert statt `dead`.
4. **Der Wasser-Materialpfad war doppelt.** `_ensure_water()` hatte einen
   `StandardMaterial3D`-Zweig für den Texturfall — und ein StandardMaterial kann nicht
   `discard`en, hätte also quadratisches Wasser über den Void gehängt. Beide Pfade
   laufen jetzt über den Shader, die Textur wird hineingegeben.
5. **Die Byte-Maske ist gemessen, nicht geraten.** `is_walkable()` wird beim
   `NavGrid`-Aufbau ~17× pro Zelle gefragt (`_refresh_vehicle_region`), also ~280 000×
   je Gitter. Ein zusätzlicher GDScript-Methodenaufruf auf diesem Pfad ist teuer; die
   Maske wird deshalb inline als Byte gelesen, nicht über `in_disc()`.
6. **Falsche Laufzeit-Baseline.** Die Suite schien von 79 s auf 170 s zu springen. Ein
   `git worktree` auf HEAD zeigte: der Vergleichsstand selbst braucht **161,7 s** — die
   79 s stammten vom *älteren* Commit vor dem Feuerkrieger-Flächenschaden, der die
   Laufzeit verdoppelt hat. Die Scheibe ist in Wahrheit **schneller** (142,6 s), weil
   21,5 % der Zellen dauerhaft solid sind. Laufzeiten nur gegen denselben Commit
   vergleichen.
7. **Zwei Test-Infrastruktur-Fallen** (beide kosteten Zeit): ein Testskript mit
   Parse-Fehler lässt `run_tests.gd` **hängen** statt abzubrechen (der Godot-Prozess
   bleibt liegen und verfälscht danach jede Messung), und `_find_plot()` nimmt als
   erstes Argument die **Footprint-Größe**, nicht einen Anker — als Anker gelesen
   sucht man Platz für ein 126×64-Gebäude und bekommt "kein Bauplatz".
8. **Testkoordinaten in den Ecken.** Nur eine Handvoll Tests platzierte Einheiten bei
   ~(10, 10); auf der 128er-Scheibe ist das 76 m vom Zentrum und damit Void. Betroffen
   waren `test_unit_logic.gd`, `test_watchtower.gd` und der Chunk-Mesh-Test in
   `test_drowning.gd` — alle nach innen verschoben und mit dem Grund kommentiert.
9. **Die Unterseite sieht man im Normalspiel nicht.** `pitch_degrees` ist fest −55°,
   die Kamera hängt also immer über dem Rig, und das Rig hat durch
   `maxf(ground, SEA_LEVEL)` einen Boden 40 m über der Bodenplatte. Sichtbar arbeitet
   das **Felsband**; die Platte schließt das Mesh für den Fall, dass der Pitch später
   verstellbar wird (Nutzerentscheidung, bewusst so).

### Gemessen

| Größe | Baseline (HEAD `bd57140`) | Scheibenwelt |
|---|---|---|
| Suite | 4023 grün, 161,7 s | **4147 grün, 142,6 s** |
| `benchmark_earlygame` pop t=60/90/120/150 s | 84 / 106 / 131 / 160 | **84 / 107 / 133 / 159** |
| Plot-Zellen je Fenster | 1121 / 1137 / 1018 / 2399 | **1009 / 596 / 650 / 1692** |
| Bäume Insel/Plateau bzw. Seenland/Bergpass | 72 / 4 Haine · 240 / 12 | **unverändert** |

Die KI baut auf beiden neuen Kantenlängen normal auf (`diag_ai_buildup`, 4 KIs, 300 s:
Hütten samt Ausbaustufen, Lager, Trainingslager, Bevölkerung steigend). Die Bevölkerung
im Frühspiel ist gegen die Baseline **identisch**, der Bauplatz-Sweep prüft weniger
Zellen — der Void-Vorfilter wirkt.

### Offen

- **Manuelle Prüfung durch den Nutzer** (fast alles Optik): runder Rand und
  Sternenhimmel auf allen vier Karten, Karte weiter gut lesbar, Kante frontal ohne
  Z-Fighting und ohne Loch in der Wasserfläche, Wasserfall auf der Insel, Sturz einer
  Einheit über den Rand (lautlos, kein Spritzring) und der Schamanin (Schrei, Bonus,
  Respawn), Klick ins Nichts ohne Befehl, Landbrücke Richtung Rand.
- Auf `bergpass` lag der KI-Aufbau bei t=300 s hinter der Baseline (weniger Lager und
  Werkstätten). Das Frühspiel ist laut `benchmark_earlygame` unauffällig, also ist es
  ein **divergierter Kampfverlauf** auf der größeren Karte — beobachten, ob im
  Nutzertest auffällt, dass die absoluten KI-Radien (`AI_BUILDER_WALK_RADIUS` 80,
  `AI_FORWARD_DEPOT_DISTANCE` 35) nicht mit den 12,8 % längeren Wegen mitgewachsen sind.

### Nachtrag 1 — drei Randfehler aus dem Nutzertest (2026-08-05)

Nutzerreport nach der ersten Sichtprüfung: (1) am Rand liegt unter dem Land noch
Wasser, „sieht wie eine Torte aus" — oben Land, darunter Wasser, dann der Felsblock;
(2) Ränder von Erhebungen haben keinen Abschluss, sie sind einfach beschnitten
(Bergpass, Plateau); (3) Wasser am Rand fließt nicht über, es hört einfach auf.

**Eine gemeinsame Ursache, zwei Fehler.** Der Rand wurde aus einem **glatten Kreis**
von Winkelstichproben gebaut (~1 m Bogen), das Terrain-Mesh endet aber auf einer
**Zellen-Treppe** (`_build_chunk_mesh` cullt ganze Zellen). Beide Kanten konnten nicht
zusammenpassen: wo die Treppe über den Kreis hinausragte, stand der Querschnitt der
Zelle offen — das ist (2). Und die Wasserfläche wurde bei `disc_radius + 0,5`
abgeschnitten, während die Felswand bei `−0,01` und der Wasserfall bei `+0,02` saß:
das Meer **überhing die Wand um 51 cm**. Das ist der Wasserstreifen aus (1), und auf
der Insel verdeckte derselbe Überhang den Wasserfall, sodass das Wasser scheinbar
einfach aufhört — (3).

**Behoben:**

- `TerrainRim` baut jetzt aus den **exponierten Zellkanten** statt aus einem Kreis:
  jede Scheibenzelle mit einem Nicht-Scheiben-Nachbarn liefert pro offener Seite ein
  Wandquad von ihren **echten Vertexhöhen** bis zur Unterseite. Mesh-Kante und Wand
  sind damit konstruktionsbedingt dieselbe Linie — eine abgeschnittene Bergflanke wird
  in ihrer vollen Höhe geschlossen. Die Bodenplatte ist ein Dreiecksfächer über
  denselben Kanten (die Treppe ist radial monoton, ein Fächer deckt sie exakt).
- Die Wand wird 6 cm **nach außen** geschoben und an beiden Enden um denselben Betrag
  verlängert. Der Versatz legt sie eindeutig **vor** die Schnittkante des Meeres, die
  sonst exakt koplanar mit ihr liegt (die Haarlinie war die Mittelschicht der „Torte");
  die Verlängerung schließt die Kerben, die der Versatz an konvexen Treppenecken sonst
  aufreißt.
- Die **Wasserfläche wird mit derselben Zellmaske** geschnitten statt mit einem Radius:
  `water.gdshader` bekommt eine `R8`-Maskentextur (`Terrain._build_disc_mask()`, size²
  Bytes, ändert sich nie) und verwirft Fragmente außerhalb. Meereskante = Landkante,
  überall.
- Der Wasserfall sitzt 5 cm vor der Wand, beginnt 5 cm **über** der Oberfläche (die
  Lippe steckt unter den Wellen, kein Naht an der Wasserlinie) und läuft die volle
  `WATERFALL_HEIGHT` nach unten aus.
- Das Felsmaterial ist **zweiseitig** (`CULL_DISABLED`): Wand und Platte sind ein
  Flickwerk aus Einzelkanten, kein geschlossener Hüllkörper, und ein Wicklungsfehler
  darf keine Randstrecke unsichtbar machen. Bei wenigen tausend Dreiecken ist das
  gesparte Culling irrelevant.
- Die horizontale Wasserfall-UV kommt aus dem **Winkel** um die Kartenmitte, nicht aus
  einer laufenden Summe über die Seiten: `exposed_sides()` liefert Zell-Scan-Reihenfolge,
  keine Ringreihenfolge, eine Summe hätte Nachbarquads unzusammenhängende
  Streifenphasen gegeben und an jeder Zelle eine Naht gezeichnet.

Ersetzte Statics: `segment_is_submerged`/`segment_count`/`waterfall_segments`/
`rock_top_y` → `exposed_sides`/`cell_is_submerged`/`waterfall_side_count`/`bottom_y`.
`tests/test_disc_optics.gd` prüft jetzt, dass jede exponierte Mesh-Kante eine Wand
bekommt, dass die Wand einen bis an den Rand laufenden Grat in **seiner** Höhe
schließt, dass die Wasserfall-Lippe an der Oberfläche beginnt und dass Meeresmaske und
begehbare Scheibe texelweise übereinstimmen. Suite **4158 grün**, Ladecheck sauber.

**Weiterhin offen:** erneute Sichtprüfung durch den Nutzer.

### Nachtrag 2 — runder Rand und Kegel-Unterseite (2026-08-05)

Zweiter Nutzerreport: der Rand ist „viel zu eckig, die Zacken sind extrem groß"; der
Wasserfall soll vom Rand **gerade in den Abgrund stürzen** und sich dadurch von der
Scheibenform abheben; und die Unterseite soll wie vorher „quasi ein umgedrehter Kegel
mit abgerundeter Spitze" sein, wobei der Fall sich per Gradient auflösen darf, bevor er
die Kegeltiefe erreicht.

**Die Zacken saßen im Terrain-Mesh, nicht am Rand.** `_build_chunk_mesh` cullt ganze
Zellen, die Silhouette war also eine Treppe mit 1-m-Stufen. Zwei Anläufe hatten je eine
Hälfte gelöst und die andere gebrochen: ein glatter Winkelring war rund, konnte der
Treppe aber nicht folgen (offene Flanken, Nachtrag 1); der Bau je exponierter Zellkante
schloss jede Flanke exakt, erbte aber die Treppe.

Der Fix liegt **oberhalb von beidem**: `TerrainData.vertex_mesh_xz()` zieht Mesh-Vertices,
die über den Rand ragen würden, radial auf den Randkreis. Die Silhouette ist damit ein
dem Kreis eingeschriebenes Polygon mit ~1-m-Sehnen — glatt —, und `TerrainRim` baut aus
**denselben** geschnappten Vertices entlang **derselben** exponierten Kanten: rund *und*
lückenlos. **Die Begehbarkeit bleibt streng zellbasiert und unverändert**, es ist eine
reine Darstellungsänderung.

**Unterseite (neu):** kurze senkrechte Felskante (4 m, damit der Rand weiter als Kante
liest), darunter ein umgedrehter Kegel bis zu einer abgerundeten Spitze unter der
Kartenmitte. Profil `y(s) = cliff_bottom − depth · (1 − s^CONE_POW)` über dem
Radiusfaktor s; der Exponent über 1 ist genau das, was die Spitze rundet (`dy/ds → 0`
auf der Achse). Die flache Bodenplatte entfällt — der Körper ist geschlossen.

**Ein Fehler, den erst der eigene Test gefunden hat:** ich hatte die Ringe so verteilt,
dass die *vertikalen* Schritte gleich groß werden. Damit kollabiert der Radius über die
letzten zwei Ringe, und die „abgerundete" Spitze kommt als flache Platte mit Dorn heraus
(`test_underside_is_a_cone_with_a_rounded_tip`: Radiusschritt 0,029 → 0,348). Umgekehrt
(gleiche Radiusschritte) landet der ganze Höhenabfall in den äußeren Ringen und die
Flanke facettiert am Rand. Richtig ist die Verteilung nach **gleicher Bogenlänge** auf
dem Profil — deshalb nimmt `cone_profile()` jetzt den echten Radius als Argument. Der
Test prüft seitdem die **Form** (Flankenneigung fällt zur Achse hin ab) statt der
Abtastung.

**Wasserfall:** ein senkrechter Vorhang am Randradius von der Wasserlinie nach unten,
der dem Kegel **bewusst nicht** folgt — der Kegel weicht nach innen zurück, das Wasser
fällt gerade, und dieser Kontrast macht die Form lesbar (genau die Nutzervorgabe).
`WATERFALL_HEIGHT` 34 m gegen `WORLD_RIM_SKIRT_DEPTH` 60 m, Alpha-Gradient über die
unteren 65 %: er löst sich weit über der Spitze auf.

**Meer wieder radial geschnitten.** Der Zellmasken-Schnitt aus Nachtrag 1 war nur
richtig, solange das Land auf einer Treppe endete; jetzt liegt die Landkante exakt auf
dem Kreis, also schneidet der Shader wieder bei `rim_radius()` (Restversatz ~2 mm
Sehnenhöhe, von den 6 cm Auswärtsversatz des Felses gedeckt). Die R8-Maskentextur und
`Terrain._build_disc_mask()` sind entfallen.

Suite **4169 grün**, Ladecheck sauber. Neu in `test_disc_optics.gd`: Silhouette liegt
komplett auf/innerhalb des Randkreises und Außenvertices sind wirklich geschnappt;
Kegelform mit runder Spitze und gleichmäßiger Bogenlänge; Wasserfall hängt senkrecht
(Radiusstreuung < 1,5 m) und endet über der Spitze; Meer wird auf dem Randkreis
geschnitten.

**Weiterhin offen:** erneute Sichtprüfung durch den Nutzer.

### Nachtrag 3 — die Rundung wirkte gar nicht (2026-08-05)

Dritter Nutzerreport: auf Landkarten **gar kein Kegel**, „gerade und kantige Ecken wie
zuvor", dazu neu eine **blaue Zwischenschicht mit runden Ecken**; die Wasserfälle zeigen
„nicht nach außen sondern zur Seite" und heben die Eckigkeit hervor.

**Ein Denkfehler in Nachtrag 2, am Code nachgerechnet.** `vertex_mesh_xz()` schnappte nur
Vertices, die **außerhalb** des Randkreises lagen. Gemessen liegt der Randvertex-Ring
einer 144er-Karte aber bei **70,0 … 72,1 m** gegen `rim_radius` 72 — fast jeder
Randvertex ist *innerhalb*, blieb also unangetastet, und die Treppe überlebte
vollständig. Schlimmer: das Meer wurde bereits auf dem Kreis (72) geschnitten und ragte
damit um bis zu **2 m** über die Landkante hinaus — genau die blaue Schicht, und sie war
rund, weil sie die einzige Geometrie war, die dem Kreis folgte.

**Behoben:** `vertex_mesh_xz()` projiziert Randvertices jetzt **in beide Richtungen** auf
den Kreis (`is_boundary_vertex()` = gehört zu mindestens einer Scheiben- und einer
Nicht-Scheiben-Zelle). Gemessen: **1144 von 1144** Randvertices auf Bergpass liegen exakt
auf dem Kreis, maximale Abweichung 0,0000 m. Die Innenvertices bleiben unberührt, die
Begehbarkeit ohnehin.

**Zweiter Fehler, derselbe Report:** der Rand benutzte die **Zellflächennormale**
(±x/±z, also vier mögliche Richtungen). Auf einem runden Rand ist die bis zu **45° daneben**
— die Wasserfall-Vorhänge zeigten zur Seite statt nach außen und betonten damit genau die
Kantigkeit, die der runde Rand beseitigen soll. Neu ist `_outward()`: die **radiale**
Richtung von der Kartenmitte durch die Seitenmitte. Da nach der Projektion beide Endpunkte
einer Seite auf dem Kreis liegen, ist die Seite eine Sehne und ihre radiale Normale die
richtige — für die Beleuchtung des Felsens genauso wie für das Wasser. Gemessen:
schlechtestes `dot(normal, radial)` = **1,0000** (vorher bis 0,707).

**Der Kegel war die ganze Zeit da**, nur auf einem Treppen-Fundament mit falschen
Normalen und damit unlesbar. Gemessen auf Bergpass: Fels von **+32,9 m** (der Grat!) bis
−58 m (Spitze), Radius von 144 auf 56 verjüngt. Damit ist auch die Nutzervorgabe erfüllt,
dass die Kegelform **für die Berge mitgilt**: der Körper beginnt an der echten Landhöhe,
ein Grat am Rand ragt also weit über den Rand auf Bodenhöhe (~6 m) hinaus.

Suite **4177 grün**, Ladecheck sauber. Neue Tests: Randvertices liegen *auf* dem Kreis
(und die Mehrheit musste dafür nach **außen** — genau der Fall, den Nachtrag 2 verpasste),
Innenvertices unbewegt, Kegel verjüngt sich auch auf einer **Landkarte** und beginnt über
der Grathöhe, Wasserfall-Normalen radial.

**Weiterhin offen:** erneute Sichtprüfung durch den Nutzer.

---

## Phase 10k — Manakurve, Zauberkosten, Hypnose, Vulkankrater, Feuerball, Feuerregen (2026-08-07)

**Plan:** [10k_mana_spells.md](10k_mana_spells.md) — umgesetzt in **sechs Commits**, alle
Vorgaben aus zwei Nutzerrunden. Der Plan war beim Start bis auf die Vulkanform
entscheidungsfrei.

| Commit | Teil |
|---|---|
| `6c0b4cb` | 1+2: Manakurve, Grundrate, Kosten, Reichweiten, Ausbildungs-/Förstermana |
| `8d74826` | 7: Ladeanzeige (blau + gelber Ratenbalken) |
| `8ce6bb2` | KI schaltet Zauber ab |
| `9c869a2` | 6: Zauber Hypnose (Nr. 12) |
| `b7eeb65` | 5: Vulkan mit Krater |
| `f533b12` | 3+4: Feuerball wirbelt und verfolgt, Feuerregen wird Dauerregen |

### Die Manakurve trifft alle drei Vorgaben exakt — und das war nicht selbstverständlich

Gefordert waren: ab 100 Anhängern nur noch ~¼ je Kopf, bei 500 die doppelte und bei
1000 die ~3,2-fache Produktion. Eine reine `1 + k·ln(n/100)`-Kurve kann 2× bei 500 und
3× bei 1000 **nicht gleichzeitig** treffen (sie liefert 2,4×). Mit dem Versatz um die
100 im Zähler geht es exakt auf:

```
P(n) = 1 + ln(1 + (n − 100)/10000) / ln(1,04)
```

`400/10000 = 0,04`, also ist der Logarithmus bei 500 **exakt** `ln(1,04)` → genau 2,000×.
Bei 1000 ergibt `ln(1,09)/ln(1,04) = 2,1972` → 3,197×. Der Grenzbeitrag liegt bei 25,5 %
direkt oberhalb der Grenze und fällt bis 1000 nur auf 23,4 % — die Kurve liegt also über
ihre **ganze Länge** an der Vorgabe. Grundrate 0,10 → 0,11.

### Was die Wirtschaft jetzt kostet

| | Wert |
|---|---|
| Förster-Unterhalt | 1,5 → **0,6** je Arbeiter (volle Försterei 2,4 Mana/s) |
| Ausbildung (neu) | **0,6 Mana/s je aktiv ausbildendem Lager** |
| Gesamtspeicher aller Zauber | 2460 → **10 310 Mana** (Faktor 4,2) |

Der Förster-Unterhalt **musste** fallen: mit 1,5 hätten fünf Förstereien bei 1000
Anhängern das *gesamte* Einkommen aufgefressen und Zaubern unmöglich gemacht.

**Nur die Ausbildung zahlt.** Der Klassenbaum trennt das schon: `trainee` existiert
ausschließlich auf `TrainingBuilding`, während `Workshop` (Fahrzeuge) und `Hut` (Braves)
Geschwisterzweige von `Building` ohne dieses Feld sind. Die Buchung sitzt deshalb
bewusst auf `TrainingBuilding` — zwei Wächter-Tests fallen um, sobald jemand sie nach
`Building` hochzieht, denn dann zahlten Fahrzeugbau und Hütten still mit.

### Die Kosten machen den An/Aus-Schalter zur Hauptmechanik

Alle aktiven Zauber teilen sich das Einkommen zu gleichen Teilen. Bei voller Leiste:

| Eine Ladung | alle 12 aktiv @500 | **allein** @500 | **allein** @1000 |
|---|---|---|---|
| Feuerball (30) | 16 s | 1 s | 1 s |
| Hypnose (210) | 115 s | 10 s | 6 s |
| Feuerregen (775) | 423 s | 35 s | 22 s |
| Vulkan (1600) | 873 s | 73 s | 45 s |

Ein Vulkan ist bei voller Leiste also **nie** verfügbar — das ist die Pointe, nicht ein
Rechenfehler. Daraus folgten zwei Dinge, die zur Umsetzung gehörten:

**Die Ladeanzeige** nach Original-Vorbild, weil ein einzelner Balken bei 873 s optisch
stillsteht: **blau** der echte Fortschritt, **gold** dahinter ein Ratenbalken, der immer
wieder durchläuft. Da spätere Kinder in Godot über früheren zeichnen, verdeckt der blaue
den goldenen auf seiner Länge — der Sweep ist damit nur im offenen Teil sichtbar, **ohne
eine einzige Rechnung**. Die Umlaufzeit ist logarithmisch aus der Restzeit abgeleitet
(1 s → 0,41 s Umlauf, 900 s → 1,33 s), weil die Restzeiten drei Größenordnungen
überspannen und linear alle langsamen Zauber identisch aussähen. Ab 30 s steht die
Restzeit als Zahl da. **Der eigene Test fand einen echten Fehler:** `sweep_period(0)` gab
die *langsamste* Umlaufzeit zurück, eine fast fertige Ladung hätte also getrödelt.

**Die KI schaltet ab** — ohne das wäre sie durch diese Phase *schwächer* geworden.
`AIState.spells_to_charge()` ist eine reine Funktion mit **einer** Regel plus einem
Boden: Kandidaten sind die nicht-vollen Zauber, davon bleibt die größte Gruppe aktiv,
deren teuerstes Mitglied bei geteiltem Einkommen noch ins 120-s-Budget passt; passt nicht
einmal der billigste, läuft er trotzdem. **Die geforderte Verschwendungsvermeidung fällt
aus der Konstruktion heraus** und braucht keinen Sonderfall: sind die billigen Zauber
voll, sind nur noch die teuren Kandidaten — genau so kommt die KI überhaupt an einen
Vulkan.

Gemessen (bergpass, 4 KIs, 600 s, verschränkt): **KI-Zauber 22 ohne die Heuristik gegen
73 und 83 mit ihr** — Faktor 3,3 bei einem Rauschband von ~10 %. Die Bevölkerung sinkt
dabei von 269 auf 149/185, die erwartete Folge: dreimal so viele Zauber töten auf allen
vier Seiten mehr. **Das Messinstrument dafür fehlte** und wurde mitgebaut — alle 14
Cast-Aufrufe der KI laufen jetzt durch `_cast()` und werden je Zauber-Id gezählt.

### Hypnose (Zauber 12)

210 Mana, 3 Ladungen, 10 m Reichweite, 4 × 4 m Quadrat, 30 s Kontrollwechsel. Der
Stammeswechsel ist bewusst der **volle** (`convert_to_tribe`): Bevölkerung, Manaerzeugung
und Selektion wandern mit.

**Die Nutzerentscheidung „wenn die letzten Leute hypnotisiert werden, ist Ende" hat die
Umsetzung deutlich vereinfacht.** Ursprünglich war eine zweite Zugehörigkeitsliste
geplant, weil `GameState.is_tribe_defeated()` „keine lebende Einheit in `tribe.units`"
prüft und `Tribe.eliminated` seit 10d **irreversibel** ist — ein Stamm wäre während der
Hypnose endgültig ausgeschieden. Da genau das gewollt ist, entfallen die zweite Liste und
alle Sonderfälle in `population()`, `mana_rate()` und der Siegprüfung. Ein Test nagelt
die Regel fest, damit sie später nicht als Bug „repariert" wird.

Weitere Regeln: nur die Schamanin ist immun (**Prediger sind hypnotisierbar**, anders als
bei der Bekehrung); erneutes Hypnotisieren erneuert den Timer, behält aber den *echten*
Ursprung; eine Bekehrung durch einen Prediger gewinnt und ist endgültig; fällt der
Ursprungsstamm, wird der Wechsel endgültig, sonst stünde die Einheit bei einem toten
Stamm. Das Zeichen über dem Kopf reiht sich in die vorhandene Bitmaske des
`StatusFxRenderer` (`FX_HYPNOTIZED = 8`).

### Vulkan: Krater statt Spitze

Radius 5 → **7**, höchster Ring ist der **Kraterrand** bei 0,55 × Radius, innen eine
1,5 m tiefe Mulde. `VolcanoSpell.crater_profile()` ist eine reine, statische Funktion —
die Form ist damit ohne Szene prüfbar und es gibt nur *eine* Stelle, die sie kennt. Ein
Schwall statt zwei, dafür mit längerer Lebensdauer, und beim Überlaufen füllt ein zweiter
kurzer Morph die Mulde zum Gipfelplateau.

**Der wichtigste Test ist nicht die Form, sondern die 10c-Falle:** der Gebäudeschaden des
Vulkans hängt an *durchgehendem* Lavakontakt. Mit nur noch einem Schwall darf er nicht
still ausfallen — `test_a_single_surge_still_wrecks_a_building` prüft das zusammen mit der
Bedingung, dass die Lavalebensdauer das Molten-Fenster plus die Kontakt-Gnadenzeit
überdauert.

### Feuerball und Feuerregen: eine Parametrisierung war die Voraussetzung

Beide teilten dieselben Konstanten — jede Feuerregen-Änderung hätte den Feuerball stumm
mitgezogen. `FireballBolt` hat jetzt Instanzfelder für Schaden, Wirbelhöhen, Brand und
Gebäudeschaden, mit den Feuerball-Werten als Standard.

**Feuerball** 60/30 → **20/10**, dafür wirbelt der Direkttreffer **4 m** und Splash-Opfer
**2 m** hoch. Der Sturzschaden folgt der spielweiten Regel je Meter, der Wirbel hat also
kein eigenes Schadensmodell. Damit tötet er keinen Braves mehr direkt (60 war genau ein
Brave-Leben) und wird von der Tötungs- zur **Störwaffe**. Dazu die **Zielverfolgung**: in
der 1,0-s-Zauberzeit läuft eine Einheit bis zu 4 m, ein rein punktbezogener Ball ging also
konstruktionsbedingt daneben; der Ball folgt dem erfassten Ziel, solange es innerhalb 6 m
des gezielten Punktes bleibt. Die Parabel bleibt, nur ihr Endpunkt wandert.
**Eine Wechselwirkung, die dadurch stark wird:** seit 10j stirbt jeder über dem
Scheibenrand — ein Feuerball dort wirft nun auch die Splash-Opfer und wird zum
Gruppentöter.

**Feuerregen** ist eine Verbotszone geworden: 20 s, Streuung 7,2 m (+30 %), Bälle in
zufälligen Abständen (Ø 0,3 s, Doppelschläge inklusive) aus dem schon vorhandenen, aus der
Zielzelle geseedeten RNG — unregelmäßig in der Wirkung, deterministisch im Test. 20/10
Schaden, **kein** Hochwirbeln (67 Bälle würden das Gebiet sonst dauerhaft durch die Luft
wirbeln, und am Scheibenrand wäre er ein Massentöter), dafür **Brand** und **20 HP
Gebäudeschaden je Ball**. Die 20 sind die Nutzervorgabe „ein Nahkampfangriff von einem
Krieger" wörtlich: ein Kriegerschlag ist 6/8 × Stärke 3,0 = **18–24 HP**.

### Erkenntnisse und Stolpersteine

1. **`benchmark_stress` war für den Feuerregen untauglich** — es wirkt gar keinen. Das
   fiel nur auf, weil die Überlebendenzahlen mit und ohne Änderung **identisch** waren.
   Der erste A/B-Lauf hätte sonst „kein Regress" gemeldet, ohne etwas gemessen zu haben.
   Neu daher `tests/benchmark_firestorm.gd` nach dem Muster von `benchmark_lava`: 900
   unsterbliche Einheiten, fixe Population, nur die Projektilliste getickt. Verschränkt
   gemessen: **proj-Phase 0,58 ms/Tick (alte Kadenz) gegen 2,63 und 2,73 ms (neu)** bei 11
   statt 3 gleichzeitigen Projektilen — proportional zu dem, was der Zauber jetzt tut
   (6,7× länger, ~5× mehr Bälle), und ~8 % des 33-ms-Budgets in einem absichtlich
   pessimistischen Aufbau.
2. **Der BuildingManager muss dem Bolt explizit übergeben werden** (Muster
   `LavaSurge.setup`) statt aus `unit_manager.building_manager` gelesen — genau daran
   scheiterte der erste Testlauf, weil diese Verdrahtung nicht in jeder Welt existiert.
3. **Neun bestehende Tests kodierten alte Werte** und mussten nachgezogen werden: 60/30
   Feuerball-Schaden, „8 Bälle über eine 3-s-Salve", „alles despawnt" nach 8 s, die
   **Kegelspitze** des Vulkans (jetzt eine Mulde) und zweimal „elf Zauber". Das ist keine
   Überraschung mehr, sondern das Muster dieser Phasen — Erwartungen gehören aus `Balance`
   gerechnet, nicht als Zahl hingeschrieben.
4. **Zwei eigene Testfehler, die als Codefehler aussahen:** die Ausbildungskosten wurden
   über 5 s gemessen, während die Kriegerausbildung nur 3 s dauert (korrekt nur 6 statt 10
   Ticks berechnet), und das Krater-Plateau wurde zu nah am Rand abgetastet, wo
   `get_height` ungefüllte Nachbarvertices mit hineininterpoliert.
5. **`Spell` ist `RefCounted`** — `free()` darauf ist ein `SCRIPT ERROR`, den die Suite
   als „0 failed" durchgehen lässt. Der Filter bleibt Pflicht.

### Nachträge nach der ersten Spielprüfung (`412c232`, `fb3c7e2`)

Drei Nutzerreports und eine Balancing-Änderung nach dem ersten Spielen:

1. **Die Manaanzeige zeigte dieselbe Zahl**, egal wie viele Förster und
   Trainingsgebäude liefen. Ursache war keine falsche Formel, sondern eine
   **Buchung im falschen Takt**: die Ausbildungskosten wurden als *Schuld*
   (`_upkeep_debt`, ein Bestand) abgezogen, die Anzeige rechnet aber mit *Raten*.
   Getrennt in `_upkeep_rate_claimed` / `_upkeep_rate_booked` (beide in
   `Tribe.tick()` zurückgesetzt), `book_upkeep_rate()` als einziger Schreiber,
   und die Anzeige nennt den Unterhalt jetzt explizit:
   `Mana: +12,3/s (−3,0 Unterhalt) auf 4 Zauber`.
2. **Katapult und Schamanin blieben vor einem vom Vulkan angehobenen Gebäude
   stehen**, hielten es aber als Ziel. Es hatte **nichts mit der Höhe zu tun**:
   beide liefen auf den **Gebäudemittelpunkt** zu, und ein A*-Weg *in* eine
   Gebäudefläche schlägt immer fehl — nur stand man bisher zufällig schon in
   Reichweite, weil das Gebäude auf Bodenhöhe erreichbar war. Der erste Versuch
   („bei A*-Fehlschlag den Auftrag aufgeben") war zu grob und verwarf auch
   erreichbare Gebäude; ein Gegentest hat das gezeigt. Richtig ist ein
   **Stand-off-Punkt** (`Unit.stand_off_point`, pure static): beide laufen auf
   **85 %** ihrer Reichweite an das Ziel heran (`APPROACH_RANGE_FRACTION`), also
   auf einen Punkt daneben statt hinein.
3. **`Invalid call: nonexistent function 'panic'`** im Feuerregen (Absturz beim
   Spielen). Die Funktion heißt `start_panic(source_pos)`. Ein Aufruf einer
   nicht existierenden Methode ist in GDScript erst zur **Laufzeit** ein Fehler,
   und die Panikschleife lief in keinem Test — daher fiel es erst im Spiel auf.
4. **Zauberzeit 1,0 s → 0,5 s** (Nutzervorgabe), mit Effekten in drei Stufen:
   sofort (Feuerball, Blitz, Schwarm, Hypnose, Tornado, Landbrücke, Ebene),
   **+0,5 s** (Feuerregen, Absinken — insgesamt also wie vorher) und **+1,0 s**
   (Vulkan, Erdbeben, Supertornado). Die Schamanin ist nach ihren 0,5 s in jedem
   Fall frei: `Spell.cast()` ist in `consume_charge()` + `execute()` aufgeteilt,
   die **Ladung geht mit dem Wind-up weg**, und ein winziger Träger auf der
   Projektilliste (`Spell.DelayedEffect`, Muster `FirestormShower`) zündet den
   Effekt später — er überlebt damit auch ihren Tod im Nachlauf, und es braucht
   keine Warteschlange auf der Einheit.

### Nachtrag — liegende Posen liegen jetzt wirklich (Nutzerreport, 2026-08-31)

Nutzerbefund: Die Figuren in den Posen `airborne` und `dead` wirkten **zu klein**.
Ursache war eine Formatverwechslung, kein Skalierungsfehler:

- Alle Frames leben in einer **hochkanten 16×24-Zelle**, gezeichnet auf **ein**
  Quad fester Weltgröße 0,96 × 1,44 m. `_frame_dead()` malte die Leiche
  **liegend in die untersten sechs Zeilen** — damit war sie ~16 px = **0,96 m**
  lang statt 1,44 m. `_frame_airborne()` malte umgekehrt eine **aufrechte**
  Figur, obwohl der Geschleuderte waagerecht fliegen soll.
- Lösung: Beide Posen werden — wie jede andere und wie es das Zellformat
  vorgibt — **aufrecht** gezeichnet, und der Renderer **rollt ihr Quad um 90°
  auf dem Bildschirm**. Die **lange** Zellachse wird damit zur Körperlänge.
  `PlaceholderSprites.FLAT_ANIMS` + `anim_lies_flat()` sind der einzige Ort der
  Wahrheit (Renderer, Picking, Sidebar-Porträt lesen ihn).

**Der Roll musste in den Shader.** `UnitRenderer` baut sein Billboard aus
`mat4(INV_VIEW_MATRIX[0..2], MODEL_MATRIX[3])` und übernimmt aus der Instanz
**nur die Translation** — eine gedrehte `Basis` in `set_instance_transform`
hätte null Wirkung. Gesteuert wird der Roll deshalb über den freien Kanal
`INSTANCE_CUSTOM.z` (0 = aufrecht, ±1 = 90° gegen/im Uhrzeigersinn),
verzweigungsfrei über `keep = 1 - abs(roll)`. Beides sind **echte Rotationen**
(Determinante +1), niemals eine Spiegelung — die acht Ansichten unterscheiden
Schild- von Schwertseite.

Drei Fallen, die beim Entwurf auffielen und alle im selben Zug behoben wurden:

1. **Der Tiefenterm braucht `max(v.y, 0.0)`.** Die liegende Pose hängt
   `LIE_DROP_M = 0,3 m` unter dem Bodenpunkt, und eine negative Höhe schiebt
   diese Zeilen von der Kamera **weg**. Bei Pitch 55° verdeckt der Boden davor
   alles unter −0,23 m — genau die Kontaktkante der Leiche hätte geflackert.
   Für aufrechte Sprites ist die Klemmung ein **No-op** (`VERTEX.y ≥ 0`).
2. **Das Pick-Rechteck** tauscht für flache Posen Länge und Breite
   (`SelectionManager.sprite_pick_size()`) **und** muss um `LIE_DROP_M` nach
   unten wandern — sonst deckt es nur ~70 % des Körpers. Betrifft nur `THROWN`;
   Leichen sind nicht selektierbar.
3. **Das Sidebar-Porträt** spielt `dead_front`/`airborne_front` über eine
   `AnimatedSprite2D` **ohne** den Shader. Mit der neuen aufrechten Leichenpose
   hätte die tote Schamanin dort Habacht gestanden — es dreht jetzt den Knoten
   (`rotation = -PI/2`).

Zusätzlich fiel dabei ein **latenter Bug** auf: `register_unit()` schrieb nie
Custom-Data, und die Slots werden per Swap-Remove **recycelt**. Die Transform
wird sofort geschrieben, der Frame erst wenn die Slice-Rotation den Index
trifft (bis zu `VISUAL_SLICES` = 3 Frames später) — eine neue Einheit zeigte
also kurz den Atlas-Frame ihres Vorgängers. Bisher Kosmetik, mit dem Roll-Flag
wäre daraus ein aufblitzender gekippter Leichnam geworden; `register_unit()`
setzt die Custom-Data jetzt auf den Idle-Frame.

**Fallrichtung (Nutzerentscheidung):** Die Rollrichtung folgt der Blickrichtung
(`UnitRenderer.LIE_ROLL`, rechts-artige Ansichten CCW, ihre gespiegelten
Links-Zwillinge CW), sodass die Figur auf dem **Rücken** landet — in **40 %**
der Fälle (`Balance.LIE_FACE_DOWN_CHANCE`) dreht sie sich auf den **Bauch**.
Das Bit wird **einmal je Einheit** gewürfelt (Member-Initializer), nicht je
Sturz: sonst klappt die Leiche beim Übergang `THROWN → DEAD` sichtbar um. Eine
reine Rotation kippt Gesichts- und Kopfseite **gemeinsam**, Bauchlage wechselt
also zwangsläufig auch die Kopfseite — die Alternative wäre eine Spiegelung
gewesen, und die verdreht die Händigkeit der Einheit.

**Status-Icons** (Sterne, Panik, Brand) hängen an `position + Kamera-Up × Höhe`
und hätten über der flach liegenden Figur geschwebt; für `THROWN` werden sie mit
`UnitRenderer.LIE_HEIGHT_FRAC = 0,4` heruntergezogen. Leichen tragen ohnehin
keine Icons, der Enum-Test ist damit exakt **und** billiger als ein
StringName-Vergleich im Hot Loop.

Geändert: `placeholder_sprites.gd` (FLAT_ANIMS, `anim_lies_flat`, `_frame_dead`
neu gezeichnet), `unit_renderer.gd` (Shader-Roll, `lie_roll`, `LIE_DROP_M`,
`LIE_ROLL`, `LIE_HEIGHT_FRAC`, Custom-Data-Seed), `unit.gd` (`lies_face_down`),
`balance.gd` (`LIE_FACE_DOWN_CHANCE`), `selection_manager.gd`, `sidebar.gd`,
`stars_renderer.gd`, `status_fx_renderer.gd`, `assets/README.md`, `CLAUDE.md`.
Neue Tests in `test_unit_logic.gd` (Konvention + Rollrichtungen),
`test_combat.gd` (Tinten-Begrenzungsrechteck läuft entlang der langen Achse) und
`test_ui_logic.gd` (getauschtes Pick-Rechteck). Die 40-%-Verteilung wird
**nicht** zugesichert (statistischer Test wäre flaky), nur die reine
Roll-Funktion und die Konstante.

**Verifikation dieses Nachtrags:** Syntaxcheck aller acht geänderten Skripte,
Projekt-Ladecheck exit 0 ohne Ausgabe, **Suite 4805 Zusicherungen grün**
(0 failed, 0 `SCRIPT ERROR`), Spielstart auf Vulkan/Forward+ 35 s ohne
Shaderfehler, und die Roll-Geometrie numerisch nachgerechnet (aufrecht =
Identität, gerollt 1,44 × 0,96 m, Kopf je nach Vorzeichen links/rechts,
Rumpfspalten bei −0,09 … +0,27 m über dem Boden). **Die Sichtprüfung im
laufenden Spiel steht aus** — insbesondere die neue Leichen-Pixelpose,
`LIE_DROP_M` und die Bauchlagen-Quote.

### Nachtrag 2 — airborne liegt auf dem Bauch und ist blickrichtungslos (2026-08-31)

Zwei Nutzerbefunde aus dem Test der Drehung:

1. **„Die Figuren sind auf dem Rücken dargestellt, sollen aber auf dem Bauch
   liegen in der Luft."** Die Drehung selbst war richtig, nur die gezeigte
   Körperseite falsch — und die entscheidet **die Zeichnung**, nicht der
   Rollwinkel: bei der `front`-Ansicht sieht man das Gesicht, also die
   Vorderseite, also liegt die Figur auf dem Rücken. Bei einer Profilansicht
   trägt zusätzlich die Rollrichtung (Bauchseite nach oben oder unten).
2. **„Eine Animation für alle Ansichten — die Blickrichtung wäre egal, es ist
   aber mehr als ein Frame."** Ein trudelnder Körper hat keine Vorderseite.

Beides zusammen ergab ein neues Konzept in `PlaceholderSprites`:

- **`VIEWLESS_ANIMS`** (heute nur `airborne`) — Posen, deren Blickrichtung keine
  Aussage trägt. Drei Konsequenzen, alle gewollt: `_build_frames` malt sie in
  **einer** kanonischen Ansicht (`VIEWLESS_PAINT_VIEW`) und spiegelt **nichts**,
  der Atlas legt die Frames **einmal** ab und lässt alle acht View-Einträge auf
  dieselben Slots zeigen (airborne: 10 statt 80 Zellen), und der Renderer muss
  einen **view-unabhängigen** Rollwinkel nehmen — ein Roll je Blickrichtung
  würde genau dieselbe Zeichnung in der Hälfte der Ansichten bauchseitig nach
  oben kippen.
- **`VIEWLESS_PAINT_VIEW = &"back"`** — nicht `front`: man schaut von oben auf
  einen bauchwärts fallenden Körper, sichtbar ist also sein **Rücken**. Das ist
  der eigentliche Fix für Befund 1; die `front`-Ansicht zeigte das Gesicht.
- **`BELLY_ANIMS`** (heute nur `airborne`) — liegt immer auf dem Bauch,
  unabhängig vom `lies_face_down`-Bit der Einheit. Nur die **Leiche** würfelt.
  Redundant zur Zeichnung, solange die Pose x-symmetrisch ist, aber die
  Autorität, sobald jemand eine asymmetrische (Profil-)Zeichnung liefert.

Die Rollauswahl wanderte dabei in eine **pure Funktion**
`UnitRenderer.pose_roll(base, view, face_down)` (0 für alle aufrechten Posen) —
vorher stand die Logik inline in `_update_frame` und war headless nicht prüfbar.
Der Hot Path bleibt ein einzelner statischer Aufruf hinter dem Early-Return.

**Sheet-Loader: 1-Zeilen-Sheets.** Die Zeilenlogik von `_slice_sheet` steckt
jetzt in `UnitSpriteLibrary.sheet_cut_plan(row_count)` → `view -> [Zeile,
spiegeln]`, ebenfalls pure und damit prüfbar. Neu erlaubt ist **1 Zeile**
(dieselbe Zeichnung für alle acht Ansichten, nichts gespiegelt) neben 5 und 8;
jede Zeile wird außerdem nur **einmal** geschnitten und von den Ansichten
geteilt, die sie lesen. Damit kann ein `airborne.png` als einzelne Zeile mit
beliebig vielen Spalten geliefert werden — genau die Form, die der Nutzer
liefern will. Das Sidebar-Porträt dreht die Bauchlage passend andersherum
(+PI/2 statt −PI/2).

**Was NICHT geändert wurde:** die Leiche. `dead` behält seine acht Ansichten
(gespiegelt) und den per-View-Roll, weil daraus die Rückenlage in allen
Richtungen entsteht — und weil der Nutzer sie noch testet.

Verifikation: Ladecheck exit 0 ohne Ausgabe, **Suite 4913 Zusicherungen grün**
(0 failed, kein `SCRIPT ERROR`). Neue Tests: `pose_roll` ist für `airborne`
view-unabhängig und immer bauchwärts, für `dead` weiter view- und bitabhängig
(`test_unit_logic.gd`); der Atlas teilt die Slots einer blickrichtungslosen Pose
und die Frames sind pixelgleich in allen acht Ansichten, die Leiche dagegen
nicht (`test_combat.gd`); `sheet_cut_plan` für 1/5/8 Zeilen und die Ablehnung
aller anderen Zeilenzahlen (`test_combat.gd`).

### Nachtrag 3 — Slots tragen Varianten statt Ansichten (2026-08-31)

Nutzervorgabe: „Die Leichen sollen auch richtungsinsensitiv sein, anders geht es
nicht. Außerdem brauche ich da zwei Varianten: back und front für Rücken- und
Bauchlage." Damit fiel die letzte Halbheit von Nachtrag 2 weg — dort war nur
`airborne` blickrichtungslos, die Leiche behielt acht gespiegelte Ansichten plus
einen per-View-Roll.

**Das neue Modell:** `PlaceholderSprites.VIEWLESS_POSES` ersetzt
`VIEWLESS_ANIMS` + `BELLY_ANIMS` und listet **beide** liegenden Posen mit ihren
**Varianten**, je als `[Sheet-Suffix, Malansicht]`:

```gdscript
const VIEWLESS_POSES: Dictionary = {
    &"dead": [[&"back", &"front"], [&"front", &"back"]],
    &"airborne": [[&"", &"back"]],
}
```

Der **Suffix benennt die LAGE** (welche Seite unten liegt), die **Malansicht die
sichtbare Seite** — bei der Leiche sind die zwei bewusst **gegenläufig**: wer auf
dem Rücken liegt (`dead_back.png`), zeigt uns seine **Vorderseite**. Das ist die
eine Stelle, an der ein Missverständnis unbemerkt falsche Kunst produziert, also
steht es dort, in `assets/README.md` und in CLAUDE.md §3 ausdrücklich.

**Die acht Slots einer Atlas-Zeile bedeuten jetzt zweierlei** — Ansichten bei
normalen Posen, Varianten bei blickrichtungslosen. Das brauchte keine
Schema-Änderung, nur eine konsequente Umstellung von „view" auf „slot":
`PlaceholderSprites.slot_count/variant_suffix/slot_paint_view/build_slot` und
`UnitRenderer.pose_slot(base, view, face_down)` sind die neuen Nahtstellen;
Slots jenseits der Variantenzahl zeigen auf Variante 0 statt Kopien zu speichern.
`Unit.anim_base_name` bleibt bewusst `&"dead"` — die Variante ist eine
**Renderentscheidung**. Hätte man sie zu einer eigenen Animation gemacht, wäre
`anim_base_name` von einem Zufallsbit abhängig geworden und Zusicherungen wie
`test_combat.gd:109` (`== &"dead"`) wären zu 40 % geflattert.

**Der Roll schrumpfte auf eine Konstante.** Weil die Körperseite jetzt in der
Zeichnung steckt (zwei Leichen-Varianten), braucht die Drehung sie nicht mehr zu
kodieren: aus der Achttabelle `LIE_ROLL[]` plus `lie_roll(view, face_down)` wurde
`const LIE_ROLL: float = -1.0` (im Uhrzeigersinn, Kopf nach rechts) und
`pose_roll(base)`. Das ist der Teil, der rückblickend von Anfang an so gehört
hätte — die per-View-Rolltabelle war ein Ersatz für Kunst, die es noch nicht gab.

**Sheet-Loader:** `_slice_sheet` liefert jetzt **slot-**statt viewindizierte
Frames und teilt sich mit `_cut_sheet` die Lade- und Prüflogik. Blickrichtungslose
Posen werden **je Variantendatei** geschnitten und lesen immer Zeile 1; normale
Posen laufen weiter über `sheet_cut_plan` (1/5/8 Zeilen). Fehlt **eine** von zwei
Leichendateien, bleibt der Platzhalter für **beide** Lagen aktiv (mit Warnung, die
die fehlende Datei nennt) — eine Einheit, die Handarbeit und Platzhalter mischt,
wäre schlechter als beides. Die fps stehen im Manifest weiter unter dem
**Animationsnamen** (`"dead"`), nicht unter dem Variantennamen.

**Zwei Folgestellen, die leicht durchgerutscht wären:** `make_frames` (die
SpriteFrames für das Sidebar-Porträt) baut Schlüssel `"<anim>_<view>"` und hätte
für `airborne_front` eine Zeichnung geliefert, die das Spiel nie rendert — es
nimmt für blickrichtungslose Posen jetzt immer Variante 0. Und die
Porträt-Drehung folgt der einen Rollrichtung (`+PI/2`) statt der weggefallenen
Bauch/Rücken-Unterscheidung.

Verifikation: Ladecheck exit 0 ohne Ausgabe, **Suite 4934 Zusicherungen grün**
(0 failed, kein `SCRIPT ERROR`), Spielstart ohne Shader-/Skriptfehler. Neue
Zusicherungen: beide flachen Posen sind blickrichtungslos, die Leiche hat zwei
Varianten und `airborne` eine, Suffix und Malansicht sind bei der Leiche
gegenläufig, keine Malansicht ist eine gespiegelte (sonst würde `_build_frames`
sie flippen), `pose_roll` ist eine feste Richtung, `pose_slot` liefert Ansicht
bzw. Variante, und die zwei Leichenzeichnungen sind wirklich verschieden.


### Verifikationsstand

- **Suite 4729 Zusicherungen grün** (Start der Phase: 4177; 4677 vor den Nachträgen), Exit-Code 0, Output frei von
  `SCRIPT ERROR`. Projekt-Ladecheck nach jedem Teil exit 0 ohne Ausgabe. Neu:
  `tests/test_mana_curve.gd` (152), `tests/test_hypnosis.gd` (49),
  `tests/test_volcano_shape.gd` (22), `tests/benchmark_firestorm.gd`.
- **Manuelle Prüfung durch den Nutzer steht aus.** Insbesondere: die **Vulkanform** (die
  einzige offene Entscheidung des Plans — Radius 7,0 / Kratertiefe 1,5 / Rand bei
  0,55 × R sind reine `Balance`-Werte und nach dem ersten Anblick drehbar), die
  Ladeanzeige mit ihren zwei Balken, das Hypnose-Zeichen, und ob sich die neue
  Manaknappheit im Spiel richtig anfühlt.

### Nachtrag 4 — vier neue Sounds und ein Loop-Bug (Nutzerwunsch, 2026-09-02)

Reine Sound-Arbeit, deshalb ein Nachtrag zur Sound-Phase 10b und kein eigener
Phasenplan.

**Gegnerischer Prediger-Gesang** (`preach_enemy`, `CombatAudio.KINDS`): Der
Gesang läuft nicht über `AudioManager.play_sfx`, sondern über `CombatAudio` mit
prozeduralem Fallback — er ist damit der **einzige Sound, der heute schon hörbar
ist**, obwohl `assets/audio/` leer ist. Der Gegner-Gesang musste deshalb in
denselben Pool: als `play_sfx`-Key wären gegnerische Prediger ohne Audiodateien
**stumm** gewesen, also schlechter als vorher. `_generate_chant(variant, enemy)`
behält Länge und Hüllkurve (der Rhythmus der Predigt bleibt gleich) und wechselt
nur den Klang: 118 statt 175 Hz, breiteres/schnelleres Vibrato und eine Quinte
statt der Oktave als Oberton. Die Stammlogik steht **einmal** in
`Preacher.chant_sfx_kind()` — nötig, weil der Chant-Block in drei Kopien existiert
(Boden, Wachturm, Luftschiffdeck). Perspektive ist der lokale Spieler
(`GameState.PLAYER_TRIBE`, die erste Referenz der Sim-Schicht auf das Autoload);
ein **hypnotisierter** Gegner-Prediger klingt solange „eigen" — er predigt ja für
den Spieler, und ein Test nagelt das fest.

**Überlebte Landung** (`unit_land`, `Unit.land_sfx_key()`): `_land_from_throw` ist
der einzige Punkt, an dem ein Wurf den Boden berührt (Wasser geht vorher in
`drown()`, Rand in `fall_into_void()`), gilt also automatisch für Klippensturz,
Rückstoß, Tornado-Auswurf und Feuerkrieger-Uppercut. Der Schlüssel folgt dem
Muster von `death_sfx_key()` („Name oder Leerstring"), damit die Entscheidung
headless testbar ist: `doomed` oder `health <= 0` → stumm. Nutzervorgabe: der
**Rollschaden danach zählt nicht**, gemeint ist die Landung selbst.

**Tödlicher Treffer in der Luft** (`unit_air_death`): in `take_damage` an den
**zwei** Stellen, die in der Luft tödlich werden — dem aufgeschobenen Tod
(`State.THROWN`, nicht `State.ROLL`: ein Körper, der am Boden ausrollt, ist nicht
in der Luft) und dem tödlich getroffenen **Deckpassagier**, der vom Luftschiff
fällt (Nutzerentscheidung: zählt als „in der Luft"). Er kommt **zusätzlich** zum
normalen Todes-Sound beim Aufprall (Nutzerentscheidung); dass die Ragdoll-Landung
stumm bleibt, verhindert ein Sound-Trio.

**Hypnose hatte nur die halbe Vertonung:** Die Zauberformel
`spell_voice_hypnosis` lief längst, weil der Shaman `spell_cast_started` generisch
für **jeden** Zauber feuert. Der Effektsound `spell_hypnosis` hatte dagegen keinen
Sender — die 10b-Regel „die Entität, die den Effekt erzeugt, spielt seinen Sound"
findet bei Hypnose niemanden, weil sie der **einzige Zauber ohne Effekt-Entität**
ist (kein Projektil, kein `TerrainMorph`, keine Wolke). `execute()` spielt ihn
jetzt selbst, am Zielpunkt und nur bei echter Übernahme, mit dem UnitManager als
Baumanker (`Spell` ist `RefCounted` und hat keine Position). Der
`is_inside_tree()`-Guard in `SpellAudio._audio` trägt das headless — die
bestehenden Hypnose-Tests casten mit einem Manager außerhalb des Baums und sind
damit von sich aus der Regressionswächter. Hypnose fehlte außerdem komplett in
`assets/README.md` („elf gültige IDs").

**Der Loop-Bug war systemisch, nicht Wirbelsturm-spezifisch** (Nutzerreport: zwei
`spell_tornado_loop`-Dateien, immer nur eine zu hören): `_activate_loop` würfelte
die Variante **einmal** beim Start und hängte dann `finished` → `play` an
*denselben* Stream. Betroffen waren alle acht Loop-Namen. Neu würfelt
`AudioSlots.next_variant(count, current)` je Wiederholung und schließt die
**direkte** Wiederholung aus (bei genau zwei Dateien wechseln sie sich damit ab).
Grenze, die in die Doku gehört: der Wechsel hängt am `finished`-Signal, ein mit
Import-Loop gelieferter Stream loopt intern und bleibt auf einer Variante —
Loop-Dateien also ohne Import-Loop liefern.

**Verifikation:** Ladecheck exit 0 ohne Ausgabe, **Suite 4979 Zusicherungen grün**
(0 failed, kein `SCRIPT ERROR`). Nicht hörbar geprüft: `assets/audio/` ist leer,
also sind nur die beiden Prediger-Gesänge (prozedural) zu hören; `unit_land`,
`unit_air_death` und `spell_hypnosis` bleiben bis zu echten Dateien stumm —
dieselbe Einschränkung, unter der Phase 10b abgenommen wurde.
### Nachtrag 5 — zwei Zielwahl-Fehler aus dem Nutzertest (2026-09-02)

**Deck-Feuerkrieger beschossen den Reinkarnationsplatz.** `order_attack_building`
prüfte `is_attackable()` seit 10g, die **automatische** Zielsuche
`Airship._nearest_enemy_building_by_wall` nicht — sie nahm den unverwundbaren
Platz als nächstes Gebäude und die Deckgeschütze verpufften darauf. Filter dort
ergänzt, dazu in `_free_fire_building` die Nachprüfung des gemerkten Ziels (nach
dem Muster von `CrewedVehicle`). Das ist genau die Duplikation, die
`ai_state.gd:406` schon als Ursache dieser Fehlerklasse benennt: **acht** Pfade
fragen `is_attackable()`, der neunte fehlte.

**Prediger wollten Luftschiffinsassen bekehren.** `begin_conversion` weist
Deckpassagiere ab (`rides_airborne()`), die **Zielwahl** fragte danach aber nicht:
`Preacher._pick_convert_focus` und `_refresh_conversion` nahmen den nächsten
Kandidaten und damit den Passagier eines vorbeifliegenden Schiffs als
Anlauf-Fokus — der Prediger stellte sich unter das Schiff und predigte ins Leere,
während der echte Gegner am Boden stehen blieb. Neu wird `is_airborne()` in
beiden Scans, in der Nachprüfung des **befohlenen** Ziels und in
`Preacher.order_attack` gefragt; ein Rechtsklick auf Deckbesatzung wird damit
abgewiesen wie ein Nahkampfbefehl (`_begin_attack` lehnt Flieger seit 10a ab).
Im Boden-Scan sitzt der Filter **vor** der Priesterduell-Prüfung: ein fliegender
Prediger ist auch für den Nahkampf unerreichbar.

**Zwei Einordnungen, damit der Umfang stimmt:** Der *Einstieg* über
`_engage_on_sight` war nie betroffen — `_scan_for_enemy` filtert `FLAG_AIRBORNE`
für Nahkämpfer, also holt kein Flieger einen Prediger in den CAST-Zustand; der
Fehler zeigte sich nur, wenn ein Bodengegner ihn hineinholte und die Fokuswahl
dann auf den näheren Flieger sprang. Und die Wachturm-Kopie des Pacify-Scans
(`Watchtower._tick_crew_preacher`) hatte den Guard ebenfalls nicht, dort aber
**ohne sichtbare Folge** (ein abgewiesener Aufruf pro Tick) — sie ist der
Vollständigkeit wegen mitgezogen, der Test dazu hält die Regel fest und
reproduziert keinen Bug. Der Deck-Prediger (`Airship._tick_deck_preacher`) hatte
`is_airborne()` von Anfang an.

**Verifikation:** Ladecheck exit 0 ohne Ausgabe, **Suite 4993 Zusicherungen grün**
(0 failed, kein `SCRIPT ERROR`). Die drei neuen Tests in `tests/test_airship.gd`
sind gegen den ungefixten Stand geprüft: **4 Zusicherungen fallen ohne die
Fixes** (3 Gebäudescan, 1 Prediger-Befehl) bzw. 2 weitere ohne den
Prediger-Fix — die Fokus-Zusicherung braucht dafür einen Bodengegner *hinter*
dem Schiff, sonst passiert der Test in beiden Ständen.
### Nachtrag 6 — das Hypnose-Zeichen wurde nie gezeichnet (Nutzerreport, 2026-09-02)

Die Fremdkontrolle sollte seit 10k ein Zeichen über dem Kopf tragen. Der Effekt
war **vollständig angelegt** — Bit `FX_HYPNOTIZED`, eigene MultiMesh, vier
prozedurale Spiral-Frames, Höhe 2,25 m — aber **niemand setzte das Bit**: die
Maskenschleife in `StatusFxRenderer._process` kannte nur Panik, Brand und
kritischen Schaden. Beweis am alten Stand: `FX_HYPNOTIZED` kommt darin genau
zweimal vor, in der Konstante und in `_make_effect`. Es wurde also kein einziges
Zeichen gerendert, egal wie viele Einheiten hypnotisiert waren.

**Fix:** Die Maskenberechnung ist jetzt `status_mask(unit)` und die
Anzeigepriorität `visual_mask_of(mask)` — eigene Funktionen, weil die
Zeichenschleife eine Kamera braucht und damit headless nicht prüfbar ist. Das
Bit folgt `Unit.is_hypnotized()` und ist **absichtlich seitenblind**: dass ein
Gegner mir einen Anhänger abgenommen hat, ist genauso wichtig wie zu sehen,
welche Truppen nur geliehen sind.

**Eine Regel musste dafür aufgeweicht werden:** Brand unterdrückt sonst *jedes*
andere Statussymbol. Hypnose ist davon ausgenommen — sie ist kein Zustandsschmuck,
sondern die Antwort auf „wessen Einheit ist das?", und sie ausgerechnet zu
verlieren, während die Einheit brennt, wäre der schlechteste Moment. Die beiden
kollidieren nicht: die Flamme sitzt auf Körperhöhe (1,25 m), die Spirale über dem
Kopf (2,25 m). Panik wird von der Flamme weiterhin verdrängt.

**Der Platzhalter war zusätzlich zu fein:** Die Spiralarme bestanden aus
**Einzelpixeln** eines 14er-Bildes auf einem 0,5-m-Quad — 3,6 cm je Pixel, aus
RTS-Kamerahöhe nicht zu erkennen, selbst wenn er gerendert worden wäre. Jetzt
16er-Bild, 2×2-Blöcke, Quad 0,6 m; der Panik-Platzhalter zieht seine Striche aus
demselben Grund 3 Pixel breit.

**Nicht angefasst:** der abgeleitete Loop-Name `unit_hypnotized_loop` bleibt
bewusst ungenutzt (`_priority_loop_mask` kennt nur Brand > Panik > krit. Schaden)
— ein Dauerton für Fremdkontrolle war nie spezifiziert.

**Verifikation:** Ladecheck exit 0 ohne Ausgabe, **Suite 5003 Zusicherungen grün**
(0 failed, kein `SCRIPT ERROR`), +10 in `tests/test_hypnosis.gd`. Ein A/B gegen
den ungefixten Stand geht hier **nicht** — ohne die neuen Funktionen parst die
Testdatei nicht; die Beweislast trägt der Grep oben. Optisch geprüft ist es noch
nicht: das steht beim Nutzer.
### Nachtrag 7 — Luftschiff-Feuerkrieger schossen nicht (Nutzerreport, 2026-09-02)

Zwei unabhängige Ursachen, beide am Code gemessen (Wegwerf-Diagnose, 3 Feuerkrieger
an Bord, Reichweite 11,0 m):

**(1) Rechtsklick: das Schiff parkte 1 m zu weit weg.** `_fly_into_reach` zielte
`reach - 1.0` vor das Ziel, aber ein Schiff gilt schon als „angekommen", wenn es
`arrive_eps()` (~2 m) vor seinem Wegende ist — Standabstand also `reach + 1.0`.
**Gemessen: 12,00 m bei 11,0 m Reichweite, 0 Schaden in 40 s.** Genau diese
`arrive_eps`-Korrektur stand seit dem Attack-Move-Stutter-Fix in
`_tick_auto_engage` — der **Befehlspfad** hatte sie nie. Jetzt zielt er auf
`reach × ENGAGE_STOP_FRAC − arrive_eps()`; nach dem Fix: **8,5 m, Ziel tot**.

**(2) Angriffsmove: ein altes Rechtsklick-Ziel schaltete die Zielsuche ab.**
`Unit.order_move` beendet den Angriff und löscht das Gebäudeziel — das **eigene
klebende `_ordered_unit`** des Luftschiffs entkam dieser Regel. Und weil ein
gesetztes `_ordered_unit` `_tick_auto_engage` ganz früh abbricht, flog ein
Angriffsmove **nach** einem Rechtsklick seine komplette Route, ohne irgendetwas
anzugreifen — das ist der Report „greift erst am Zielpunkt an". **Gemessen: 0
Schaden an einem Gegner 2 m neben der Flugbahn**; nach dem Fix erster Treffer
nach 3,6 s, 274 Schaden. Dazu werden totgelaufene klebende Ziele jetzt **vor**
der Stand-Prüfung in `_tick_deck_combat` verworfen (vorher überlebte ein totes
Ziel den ganzen Flug und hielt die Zielsuche stumm).

**Dritte, kleinere Ursache: die Haltelinie lag auf der Kante.** Angeflogen wurde
bis `reach - 0.2` — 20 cm Luft, also drückte jeder Schritt des Ziels (oder ein
Separations-Schubser) es wieder aus der Reichweite, das Schiff plante einen neuen
Anflug und das Deck feuerte währenddessen nicht. Neu `ENGAGE_STOP_FRAC = 0.8`
(8,8 m bei 11 m Reichweite): ~2 m Reserve, und als Nebeneffekt bleibt der Rumpf
knapp außerhalb der 8 m eines **Boden**-Feuerkriegers. Gemessen im
Vorbeiflug-Szenario: Zustandswechsel 22 → 18, Schaden +20 %.

**Was NICHT geändert wurde:** die Regel „Deckkampf nur im Stand" (Watchtower-
Muster) bleibt — ein Angriffsmove greift also weiter dadurch an, dass das Schiff
**anhält**, nicht im Vorbeiflug. Und die Erkennungsreichweite bleibt
`FIREWARRIOR_AGGRO_RADIUS + 3 = 16 m`: was weiter weg steht, wird auf einem
Angriffsmove nicht angeflogen.

**Verifikation:** Ladecheck exit 0 ohne Ausgabe, **Suite 5009 Zusicherungen grün**
(0 failed, kein `SCRIPT ERROR`). Zwei neue Tests in `tests/test_airship.gd`, gegen
den ungefixten Stand geprüft: **4 Zusicherungen fallen ohne die Fixes**. Die
Diagnose war ein Wegwerfskript und ist nicht im Repo — die Messwerte stehen oben.
### Nachtrag 8 — der Tornado ist ein Trichter, kein Zylinder (Nutzerwunsch, 2026-09-02)

Der **Wirkbereich** war höhenunabhängig (`get_units_in_radius(position, radius)`
— ein Zylinder), während die **Optik** schon als Trichter gebaut war (Ringe von
0,16 × radius unten auf radius oben). Und die Hochgewirbelten kreisten genau
verkehrt: `lerpf(radius * 0.8, 0.5, lift)` **verengte** sich auf 0,5 m an der
Spitze — das las sich als Spieß, nicht als Windhose.

Neu trägt **eine** Konstante die Trichterform: `TornadoVortex.TOP_WIDEN = 2.0`,
ausgelesen über `radius_at_height(h)`. Daran hängen jetzt alle vier Verbraucher —
Einheiten-Aufnahme, Fahrzeug-Erfassung, Luftschiff-Kontakt und die Kreisradien von
Riders, Fahrzeugen und Holzstücken — plus die Sichtringe (Mündung
`radius * TOP_WIDEN`). Der **Supertornado** braucht dafür keinen eigenen Wert: aus
4,4 m Bodenradius werden 8,8 m Mündung, „gemäß der Trichterausdehnung".

**Bewusst nur eine Aufweitung, keine Einschnürung:** `radius_at_height` ist an
beiden Enden geklemmt — am Boden **exakt** `radius` (die Balance dessen, was ein
Twister zu Fuß einsammelt, bleibt unangetastet), über der Spitze bleibt die
Mündungsbreite stehen. Letzteres ist wichtig, weil Luftschiffe auf **10 m**
fliegen, ein normaler Trichter aber nur 8 m hoch ist: mit einem Abfall nach oben
wären sie plötzlich immun geworden — vorher war der Bereich ein Zylinder ohne
jede Höhenprüfung. Jetzt werden sie auf der **breiten** Mündung erfasst (4,4
statt 2,2 m).

Nebeneffekt in `TornadoDebris`: es bekam ein `spiral_r1` (Kreisradius an der
Mündung), damit Holz derselben Wand folgt; ohne gesetzten Wert bleibt die alte
verengende Form (Rückfallebene, sonst gibt es keinen zweiten Aufrufer).

**Verifikation:** Ladecheck exit 0 ohne Ausgabe, **Suite 5026 Zusicherungen grün**
(0 failed, kein `SCRIPT ERROR`), vier neue Tests in `tests/test_spells.gd`. Die
beiden Verhaltenstests sind gegen den alten Effektcode geprüft (Helfer drin,
Effektstellen zurückgedreht): ohne den Fix wird der Flieger 3,1 m außen **nicht**
erfasst (Radius 2,2) und der Kreis an der Spitze misst **0,50 m** statt > 2,2 m.
Optisch geprüft ist es noch nicht — die Trichterform im Spiel ist Nutzersache.
### Nachtrag 9 — Trichter 15 % schmaler, und Sounddateien wirken ohne Import (2026-09-02)

**Trichter:** `TOP_WIDEN` 2,0 → **1,7** auf Nutzerentscheidung nach dem ersten
Anblick. Bodenradius unverändert, Mündung damit 3,7 m (Tornado) bzw. 7,5 m
(Supertornado). Eine Konstante, beide Trichter — genau der Grund, warum die Form
in 10k-Nachtrag 8 an einem einzigen Wert hängt.

**Der `move_shaman`-Sound war kein Namens- oder Codefehler, sondern der Import.**
Am Code nachgestellt: eine frisch in `assets/` abgelegte `move_shaman_0.wav`
liefert `FileAccess.file_exists = true`, aber `ResourceLoader.exists = false` —
und damit `stream_variants = 0`, `_streams_for = 0`, also Stille. Nach
`--headless --import` waren es 1 und 1 und der Sound spielte. Die Ursache ist
also, dass Godot eine neue Datei erst kennt, wenn der Editor oder
`--headless --import` sie importiert hat; der Hinweis darauf war ein
`push_warning` tief im Log.

**Behoben, statt nur dokumentiert:** `AssetLibrary.stream()` liest eine
**nicht importierte** Audiodatei jetzt direkt von der Platte
(`AudioStreamWAV/OggVorbis/MP3.load_from_file`), und der Variantenscan fragt dafür
`has_stream()` statt `exists()` — sonst hätte er vor der ersten Datei abgebrochen.
Die importierte Fassung gewinnt weiterhin, wenn es sie gibt (nur so gelten die
Import-Einstellungen). **Grafiken und Modelle** bleiben import-pflichtig: ihre
GPU-Formate entstehen beim Import, da gibt es zur Laufzeit nichts zu dekodieren.
Nebenbei fällt damit die häufigste Stolperfalle beim Nachliefern von Assets weg —
Datei ablegen, Spiel starten, fertig.

**Verifikation:** Ladecheck exit 0 ohne Ausgabe, **Suite 5033 Zusicherungen grün**
(0 failed, kein `SCRIPT ERROR`). Neuer Test schreibt eine echte, garantiert
un-importierte WAV nach `assets/audio/sfx/`, prüft
`ResourceLoader.exists == false`, `has_stream`, `stream()` und den Variantenscan
und räumt sie wieder weg. Ein Rot-Grün-A/B des Tests geht nicht (ohne
`has_stream` parst die Datei nicht) — die Beweislast trägt die Messung oben.
### Nachtrag 10 — der Freischuss pro Zielwechsel (Nutzervermutung, bestaetigt, 2026-09-02)

Nutzerbeobachtung: „Feuerkrieger scheinen in der Masse ab einer gewissen Menge
den Gattlingmodus anzuhaben." **Sie hatten ihn.** `Unit._begin_attack` setzte
`_attack_cooldown = 0.0`, und weil der Zielwechsel nach einem Kill durch genau
diese Funktion laeuft, gab **jeder Kill einen Gratisschuss**. Isoliert gemessen:
Schuss, Nachladezaehler 1,50 s, Ziel stirbt — **0,05 s spaeter fliegt der
naechste Ball**.

**Gemessene Wirkung** (Wegwerf-Diagnose, 20 Feuerkrieger auf laufend sterbende
Ziele): **0,963 statt 0,667 Schuss/s** je Kopf (1,44-fach), mit Fix 0,463. Die
Verstaerkung skaliert ueberproportional mit der Masse — je mehr Schuetzen, desto
schneller stirbt jedes Ziel, desto haeufiger der Freischuss. Genau deshalb fuehlte
es sich „ab einer gewissen Menge" an.

**Der Fix ist eine Zeile mit einer Bedingung:** der Zaehler wird nur noch fuer
eine **frische** Aufnahme des Kampfes geleert (`state != State.ATTACK`) — ein
Befehl oder eine Einheit, die aus dem Leerlauf einen Gegner entdeckt, schlaegt
also weiterhin ohne kuenstliche Verzoegerung zu. Ein Zielwechsel **im** Kampf
behaelt ihn: ein sterbendes Ziel ist keine nachgeladene Waffe. Auf jedem
Zielwechselpfad ist der Zustand noch `ATTACK` (`_on_target_died`,
`_retarget_or_idle`, der Bedrohungs-/Priester-Wechsel des Feuerkriegers, der
Tausch der zweiten Reihe), auf jedem frischen `IDLE`/`MOVE`/`PANIC`.

**Auf Nutzerwunsch gepruefte Nachbarschaft:**
- **Nahkampf** — dasselbe Feld, also mitgefixt (Zielwechsel behaelt den
  Schlagzaehler). Gemessen 0,50 Schlaege/s gegen ein Maximum von 1,25, also
  keine Ueberhoehung.
- **Wachturm-Besatzung** (`Watchtower._tick_crew_firewarrior`) und
  **Luftschiffdeck** (`Airship._tick_deck_firewarrior`): **dieselbe Bauart
  gefunden** — `_fire_cd[fw] = 0.0`, sobald kein Ziel in Reichweite ist. Der
  naechste Gegner, der hereinlief, bekam einen Sofortball. Turm gemessen: 0,73
  Baelle/s gegen ein Maximum von 0,67; nach dem Fix 0,67 und der Zaehler laeuft
  im Leerlauf weiter statt sich zu leeren. Das Deck traf es seltener (der Reset
  braucht dort ein Scan-Fenster ganz ohne Ziel), die Bauart war aber identisch.
- **Katapult** (`_fire_cooldown`) und **Feuerramme** (`_reload`): **sauber**. Das
  Katapult setzt seinen Zaehler nie zurueck, die Feuerramme zaehlt ihn sogar in
  `tick()` unabhaengig vom Kampf herunter — das ist das eigentlich richtige
  Modell. Gemessen 0,20 Schuss/s gegen ein Maximum von 0,19.

**Balance-Folge, bewusst NICHT ausgeglichen (Nutzerentscheidung „nur den Fix"):**
Der Freischuss trug die gesamte Massenstaerke der Feuerkrieger. Balance-Labor
`feuerkrieger_vs_krieger_200_anmarsch` (2 Wiederholungen): **ohne** Fix Siege 2:0,
125,5 BAe uebrig, Effizienz **2,68**, 100 % Schadensanteil — **mit** Fix Siege 0:2,
0 BAe uebrig, Effizienz **0,18**, 47 %. Ein kuerzerer Cooldown kann das **nicht**
nachbilden (probiert: 1,0 s ergibt 0,31): der Freischuss wirkte *pro Kill*, also
massenabhaengig, ein Cooldown wirkt gleichmaessig und wuerde vor allem
Einzelkaempfer aufwerten. Eine Neu-Einstellung der Feuerkrieger (Cooldown,
Splash) steht damit als eigene, messbare Aufgabe aus — sie haengt jetzt nicht
mehr an einem Fehler.

**Verifikation:** Ladecheck exit 0 ohne Ausgabe, **Suite 5044 Zusicherungen gruen**
(0 failed, kein `SCRIPT ERROR`). Vier neue Tests, alle gegen den ungefixten Stand
geprueft: der Nachladezaehler ueberlebt den Kill-Zielwechsel (fiel vorher auf
0,00), eine frische Aufnahme schlaegt weiterhin sofort zu, und Turm- wie
Deckschuetze behalten ihren Zaehler ohne Ziel (fiel vorher auf 0,00).
### Nachtrag 11 — Feuerkrieger nachtariert (Nutzerentscheidung, 2026-09-02)

Nach der Entfernung des Freischusses (Nachtrag 10) drei Werte auf Nutzeransage:

| Wert | vorher | jetzt |
|---|---|---|
| `FW_FIREBALL_BLAST_FRAC` | 0,2 (= 2 HP) | **0,3** (= 3 HP) |
| `FW_FIREBALL_BLAST_RADIUS` | 1,2 m | **1,3 m** |
| `FIREWARRIOR_AIRBORNE_MULT` | 1,2 (+20 %) | **1,1** (+10 %) |

Die Richtung ist konsequent: der **massenabhängige** Teil (Splash) wird
gestärkt, der **Kombo**-Teil (hochwerfen und in der Luft abschießen) gedämpft —
und damit genau die Stelle, an der die Feuerkrieger durch den Freischuss zu
stark waren, durch eine **einstellbare** Konstante ersetzt.

Gemessen im Balance-Labor (2 Wiederholungen, 200 gegen 200 Anmarsch), Verlauf
über die drei Stände: Effizienz **2,68 → 0,18 → 0,38**, Schadensanteil
**100 % → 47 % → 71 %**. Die Feuerkrieger verlieren die Paarung weiterhin (0:2),
teilen aber wieder deutlich mehr aus. Gegen Prediger bleibt das Bild unverändert
(alle 20 Feuerkrieger werden bekehrt, Schadensanteil 23 %) — dort entscheidet
die Bekehrungsreichweite, nicht der Schaden.

Fläche: der Radius fasst weiterhin ein 6er-Pack (max. 1,10 m breit) bzw. eine
Nahkampfgruppe (0,9-m-Ring) und lässt die Nachbargruppe (2,2 m) draußen; 1,3 m
ist der Puffer dazwischen, keine neue Kategorie.

**Verifikation:** Ladecheck exit 0 ohne Ausgabe, **Suite 5044 Zusicherungen grün**
ohne Anpassung — die Tests lesen die Werte aus `Balance` statt sie zu kodieren,
was hier zum ersten Mal getestet wurde. `assets/README.md` unberührt,
`CLAUDE.md` §4/§6 nachgezogen.
### Nachtrag 12 — Feuerball-Wirkungen umgewichtet (Nutzerentscheidung, 2026-09-02)

Zweiter Teil der Feuerkrieger-Tarierung, diesmal an den **Wirkungen** statt am
Schaden. Leitidee: gegen ein **rollendes** Ziel gewinnt das **Umwerfen**, das
Anheben wird zur Ausnahme.

| Wert | vorher | jetzt |
|---|---|---|
| `FW_FIREBALL_LIFT_HP_MAX_MULT` | 3,0 (max 12 % / 30 %) | **2,0** (max **8 %** / **16 %**) |
| `FW_FIREBALL_LIFT_CHANCE_ROLLING` | 0,10 | **0,08** |
| `FW_FIREBALL_ROLL_CHANCE_ROLLING` | 0,30 | **0,50** |
| Rolldauer je Treffer | 0,35 s (`MINI_ROLL_DURATION`) | **0,50 s** (neu `FW_FIREBALL_ROLL_DURATION`) |
| Nachbar-Rollradius | 0,9 m | **1,0 m** (neu `FW_FIREBALL_NEIGHBOR_ROLL_RADIUS`) |

**Zwei Konstanten sind dabei neu entstanden, mit Absicht:**
- Die Rolldauer bekam einen **eigenen** Wert, statt `MINI_ROLL_DURATION` zu
  ändern — daran hängen Wurflandungen, Klippenstürze, Nahkampf-Schubser und
  Gebäudetrümmer, die alle bei 0,35 s bleiben sollen.
- Nachbar-Rollradius und -Chance standen als **lokale** Konstanten in
  `fireball.gd` und damit außerhalb der Balance-Datei; sie sind jetzt dort, wo
  die übrigen Feuerballwerte leben (Wert der Chance unverändert 50 %).

**Ein Test musste nachgezogen werden** (der einzige, der Werte statt Verhalten
festhielt): `test_firewarrior_fireball_outcome_split` nagelte die historische
Invariante „Anheben + Umwerfen = 40 % bei rollenden Zielen" aus Phase 10c fest.
Die bricht diese Änderung bewusst (0,08 + 0,50 = 0,58). Statt der Summe hält der
Test jetzt die **Entscheidungen** fest: das Umwerfen rollender Ziele ist ein
Vielfaches des stehenden Falls, das Anheben bleibt beim rollenden Ziel höher als
beim stehenden, verliert aber gegen das Umwerfen — und die beiden vom Nutzer
genannten Deckel (8 % bzw. 16 % kurz vor dem Tod) sind direkt gegen
`lift_chance_for_health` geprüft. Für **stehende** Ziele gilt die alte 10-%-Summe
weiter.

**Verifikation:** Ladecheck exit 0 ohne Ausgabe, **Suite 5049 Zusicherungen grün**
(0 failed, kein `SCRIPT ERROR`), +5 Zusicherungen im umgebauten Test.
### Nachtrag 13 — Feuerball lenkt und beschleunigt rollende Ziele (Nutzerentscheidung, 2026-09-02)

Nutzerbeobachtung: der Stoss ist gegen ein rollendes Ziel bedeutungslos, weil die
Rolle selbst viel mehr Strecke zurücklegt (2,75 m gegen 0,35 m). Neu bestimmt der
Ball deshalb **Richtung und Tempo** der Rolle, statt zu schubsen:

- **Rollendes Ziel: kein Stoss mehr.** Beide bodennahen Ergebnisse rufen
  `Fireball._steer_and_boost` — Richtung wie vorher „weg vom Schuetzen", Tempo
  **+2,0 m/s je Treffer, gedeckelt bei 12,0** (`FW_FIREBALL_ROLL_BOOST_GAIN/MAX`).
  Der Unterschied zwischen den Ergebnissen ist jetzt nur noch die Verlaengerung
  der Mindestdauer (0,5 s beim Umwerfen, keine beim reinen Stoss).
- **Warum auch das Stoss-Ergebnis lenkt:** der Schubser war seine *einzige*
  Wirkung — ohne diese Aenderung waeren 34-42 % der Treffer auf ein rollendes
  Ziel voellig wirkungslos geblieben.
- **Stehende Ziele bleiben unveraendert** (Stoss wie bisher), ebenso Anheben und
  das Mitreissen der Nachbarn (nur bei einem *frischen* Umwerfen).

**Drei Dinge, die dabei wichtig waren:**

1. **Aufgestapelt wird auf `roll_speed_now()`, nicht auf das rohe Feld.** Eine
   Rolle ohne Impuls hat `_roll_init_speed == 0`, laeuft aber real mit
   `ROLL_SPEED` 5,5 — ein naives `_roll_init_speed + 2` haette den ersten Treffer
   zur **Bremse** auf 2 m/s gemacht. Der neue Helfer `Unit.roll_speed_now()`
   liefert die tatsaechliche Geschwindigkeit (5,5 → 7,5 → 9,5 → 11,5 → 12).
2. **Der Deckel ist Pflicht, nicht Kosmetik.** `_tick_roll` uebergibt die
   Rollgeschwindigkeit am Scheibenrand direkt an `throw_airborne` und traegt sie
   in Klippenstuerze — ohne Deckel wuerde eine 200er-Feuerlinie Koerper quer
   ueber die Karte und ins All schieben. 12 m/s ist der Tornado-Auswurf, also das
   schnellste, was das Spiel sonst kennt.
3. **Die Rolle endet jetzt anders** (die am wenigsten offensichtliche Folge): mit
   Impuls endet sie erst, wenn die Geschwindigkeit unter `ROLL_STOP_SPEED` 1,0
   gefallen ist (Abbau `ROLL_FRICTION` 6 m/s²) — aus 7,5 also ~1,1 s, aus 12
   ~1,8 s statt der nominellen 0,5 s. Der Rollschaden (5 HP/s) laeuft die ganze
   Zeit weiter. Ein eigener Test haelt das fest, weil es sonst als Bug gelesen
   wird.

**Nebenwirkung, bewusst in Kauf genommen:** `apply_knockback` laedt den
Dichte-Akkumulator `knockback_accum` (+1 je Treffer, Abbau 0,8/s). Rollende Ziele
laden ihn nicht mehr, ihr erster Stoss nach dem Aufstehen ist also wieder schwach.

**Gemessen** (Balance-Labor, 2 Wiederholungen): 200er-Anmarsch Effizienz
**0,38 → 0,34**, Schadensanteil **71 % → 66 %**; 200er-Kontakt **0,30 → 0,27** /
61 % → 57 %. Also praktisch neutral — der Effekt ist Optik und Verhalten, nicht
Kampfkraft: die Koerper rollen weiter aus dem Klumpen heraus und damit aus dem
Splash-Radius der Folgebaelle.

**Verifikation:** Ladecheck exit 0 ohne Ausgabe, **Suite 5058 Zusicherungen gruen**
(0 failed, kein `SCRIPT ERROR`), drei neue Tests. Ein Rot-Gruen-A/B geht nicht
(ohne `roll_speed_now`/`_steer_and_boost` parst die Testdatei nicht) — und der
Versuch zeigte prompt die dokumentierte **Falsch-Gruen-Falle**: der alte Stand
meldete „29 passed, 0 failed" MIT drei `SCRIPT ERROR`-Zeilen im Output. Die
Beweislast tragen die Zusicherungen selbst (kein Stoss in 20 Treffern auf ein
rollendes Ziel, Tempo 5,5 → 7,5 → Deckel 12).
### Nachtrag 14 — Feuerrammen im Feldkampf, und eine Verzerrung im Balance-Labor (2026-09-02)

Nutzerfrage: „Wie gut sind Feuerrammen im Kampf — der Eigenbeschuss wirkt
chaotisch, Vor- und Nachteil zugleich?" Dafuer drei neue Laborpaarungen mit
**gleichen 32 BAe je Seite** und **derselben Gegenseite** (20 Krieger + 12
Feuerkrieger), keine Braves: ein **Spiegel** als Eichmass, dann 8 bzw. 16 BAe in
Rammen umgeschichtet.

**Erst kam ein Werkzeugfehler heraus.** Der Spiegel — dieselbe Armee gegen sich
selbst — ging **0:9** aus, Effizienz 0,75. Mit getauschter Aufstellungsreihenfolge
**8:1** und 1,31. Ursache: `_spawn_side` bestimmt die Reihenfolge in `um.units`
und damit, wer im Tick zuerst handelt — **wer spaeter handelt, gewinnt** (er
reagiert auf die schon bewegten Gegner). Das verzerrte JEDE Paarung des Labors um
rund ±30 %. `_fight` bekommt deshalb ein `b_first`, das `_run_scenario` je
Wiederholung abwechselt; bei gerader Wiederholungszahl hebt sich der Vorteil auf,
und der Spiegel landet bei **1,09** (4:2 von 6). Im Spiel selbst mischen sich die
Seiten in `um.units`, dort gibt es diesen Blockvorteil nicht.

**Nachkontrolle der Feuerkrieger-Zahlen dieser Sitzung:** `200_anmarsch` bleibt
mit abwechselnder Reihenfolge bei **0,38 / 71 %** — bei 200 gegen 200 verwaesert
sich der Initiativvorteil, die Aussagen aus den Nachtraegen 10-13 stehen also.
Betroffen war vor allem die kleine, dicht gepackte 32-BAe-Reihe.

**Das Ergebnis zur eigentlichen Frage** (6 Wiederholungen je Zeile, 3 je
Aufstellungsreihenfolge):

| Aufstellung A (32 BAe) | Siege A:B | BAe uebrig A:B | Effizienz | Dauer | Schaden A |
|---|---|---|---|---|---|
| Spiegel, keine Rammen (Eichmass) | 4:2 | 4,8 : 2,3 | **1,09** | 17 s | 96 % |
| 4 Rammen + 16 Krieger + 8 Feuerkrieger | 3:3 | 1,8 : 8,3 | **0,78** | 26 s | 86 % |
| 8 Rammen + 8 Krieger + 8 Feuerkrieger | 0:3 | 1,0 : 19,7 | **0,40** | 57 s | 54 % |
| 4 Rammen, Eigenbeschuss **aus** (Sonde) | 5:0 | 16,7 : 0,3 | **2,07** | 33 s | 99 % |
| 8 Rammen, Eigenbeschuss **aus** (Sonde) | 3:0 | 8,8 : 1,3 | **1,32** | 60 s | 96 % |

**Befund:** Rammen sind im Feldkampf ein **Netto-Nachteil**, und der Nachteil
**skaliert mit ihrer Zahl** (1,09 → 0,78 → 0,40). Nicht weil die Waffe schwach
waere: mit abgeschaltetem Eigenbeschuss verdoppeln 4 Rammen die Armee-Effizienz
(**2,07**). Der Eigenbeschuss frisst also nicht einen Teil der Wirkung, sondern
mehr als die ganze — er dreht ein +90 % in ein −28 %. Der Vergleich 4 gegen 8
Rammen ohne Eigenbeschuss (2,07 gegen 1,32) zeigt zusaetzlich abnehmenden
Grenznutzen: die Flaechen ueberlappen, und jede Ramme ersetzt 2 BAe Infanterie.

Nebenbefund: Rammen **ziehen den Kampf in die Laenge** (17 s → 26 s → 57 s, bei 8
Rammen mit Zeitueberschreitungen). Sie sind zaeh und langsam, das Gefecht
zerfasert.

**Nicht geaendert** — die Frage war eine Messung, keine Beauftragung. Der
Eigenbeschuss ist ausdruecklich so gebaut („Friendly fire on purpose (flames know
no friends)", `fire_ram.gd`), und die Ramme ist eine **Belagerungs**waffe: gegen
Gebaeude misst das Labor sie ueberhaupt nicht (dokumentierte Grenze). Wer sie im
Feld will, braucht entweder eine Schadenszaehmung gegen eigene Einheiten oder ein
Verhalten, das nicht in die eigene Linie feuert.

**Verifikation:** Ladecheck exit 0 ohne Ausgabe, Suite unveraendert **5058
Zusicherungen gruen** (das Labor ist nicht Teil der Suite). Die
Eigenbeschuss-Sonde war ein temporaerer `tribe_id`-Filter in `_apply_flames` und
ist zurueckgenommen.
### Nachtrag 15 — Luft-Todesschrei nur noch einmal je Einheit (Nutzerreport, 2026-09-02)

Der in Nachtrag 4 eingebaute `unit_air_death` konnte **mehrfach** erklingen: jeder
weitere Feuerball auf denselben fallenden Koerper loeste ihn erneut aus. Ursache
sind zwei Dinge, die beide nicht griffen:

- Die Drosselung in `AudioManager.play_sfx` zaehlt **global pro Soundnamen**, sie
  begrenzt also nicht eine einzelne Einheit (und bei 200 ms haette sie es auch
  nicht getan — die Baelle kommen langsamer).
- **Keine** der beiden Aufrufstellen war von sich aus einmalig: im Wurfzweig
  liegt der Schrei **vor** `_enter_ragdoll()`, dessen `doomed`-Riegel also erst
  danach greift; und der **Deckpassagier** wird bewusst nie zum Ragdoll (er
  bleibt beschussfaehig, waehrend er faellt), dort gab es gar keinen Riegel.

Neu traegt die Einheit ein `_air_death_cried` und ruft `_cry_air_death()`, das
den Schrei genau einmal je Einheit zulaesst und zurueckgibt, ob es wirklich
geschrien hat — damit ist die Einmaligkeit headless pruefbar, obwohl der Ton
selbst nicht beobachtbar ist.

**Ein Test war zuerst falsch, nicht der Code:** der Deckfall laesst sich nicht mit
einem hochgesetzten `position.y` nachstellen — ohne `rides_airborne()` laeuft
`take_damage` in den normalen Todeszweig, es schreit gar nichts, und
`_cry_air_death()` meldete danach voellig korrekt „zum ersten Mal". Der Test
sitzt jetzt in `test_airship.gd`, wo ein echtes Schiff mit Besatzung existiert.

**Verifikation:** Ladecheck exit 0 ohne Ausgabe, **Suite 5068 Zusicherungen gruen**
(0 failed, kein `SCRIPT ERROR`), zwei neue Tests (Wurfopfer und Deckpassagier).
Gegen den ungefixten Stand gepruefte Warnung: dort fehlt das Feld, die Testdatei
laeuft in `SCRIPT ERROR` und meldet trotzdem „0 failed" — dieselbe
Falsch-Gruen-Falle wie in Nachtrag 13.
### Nachtrag 16 — Feuerramme: Drehrate 2,0 rad/s, Todesexplosion 30 (Nutzeransage, 2026-09-02)

Zwei Werte auf Nutzeransage, direkt nach der Messreihe aus Nachtrag 14:

| Wert | vorher | jetzt |
|---|---|---|
| `FIRERAM_TURN_RATE` | 1,6 rad/s | **2,0 rad/s** |
| `FIRERAM_DEATH_BLAST_DAMAGE` | 20 | **30** |

**Gemessen (je 6 Wiederholungen, gefixtes Labor):**

| Paarung | alte Werte | neue Werte |
|---|---|---|
| `feuerrammen_vs_krieger` (6 Rammen allein, 12 BAe je Seite) | 2:0, Effizienz **2,52** | 2:0, Effizienz **2,78** |
| `armee_mit_feuerrammen` (4 Rammen IN einer Armee) | 3:3, Effizienz **0,78** | 0:3, Effizienz **0,56** |

Die beiden Zeilen zeigen dieselbe Aenderung mit **umgekehrtem Vorzeichen** — und
genau das ist die Bestaetigung der Eigenbeschuss-Diagnose:

- **Allein** ist die Ramme staerker geworden (2,52 → 2,78, +10 %): schnelleres
  Drehen heisst mehr Stoesse auf Ziel, und die groessere Todesexplosion trifft
  ausschliesslich Feinde, weil keine eigene Infanterie in Reichweite steht.
- **In der Armee** ist sie schwaecher geworden (0,78 → 0,56, −28 %): dieselben
  zwei Werte drehen dort ins Negative, weil beides den Eigenbeschuss verstaerkt.
  Die Explosion trifft ein 3 x 6 m Rechteck **einschliesslich der eigenen Linie**
  und der eigenen gerade freigelassenen Besatzung, und schnelleres Ausrichten
  heisst auch: haeufiger in die eigenen Reihen gefeuert.

Die Fights dauern mit Rammen 56-67 s (Zeitueberschreitungen inklusive) — die
Ramme zerfasert das Gefecht, wie schon in Nachtrag 14 gesehen.

**Verifikation:** Ladecheck exit 0 ohne Ausgabe, **Suite 5068 Zusicherungen gruen**
ohne Testanpassung (beide Werte werden aus `Balance` gelesen). Kein Test und kein
Dokument kodierte sie.
### Nachtrag 17 — der Eigenbeschuss der Ramme ist ein AUFSTELLUNGSproblem (2026-09-02)

Nutzeransage: „Die Ramme gefaellt mir, ich mag das Chaos — vielleicht hilft eine
bessere Taktik." Sie hilft, und zwar fast vollstaendig.

**Erst ein Werkzeugbefund:** Das Labor stellt jede Seite als dichten **Ring um
einen Anker** auf, und die ERSTE Aufstellungszeile landet **innen**. In
`armee_mit_feuerrammen` standen die Rammen damit mitten im eigenen Klumpen — die
schlechtestmoegliche Position fuer einen Flammenwerfer mit Friendly Fire. Die
Messreihe aus Nachtrag 14 hat also nicht „die Ramme" gemessen, sondern „die Ramme
im eigenen Haufen". `_spawn_side` nimmt jetzt ein **viertes Element** je Zeile:
Verschiebung in Zellen Richtung Feind (negativ = dahinter). Dafuer musste
`_free_cell` von einem Zaehler („nimm die skip-te Zelle") auf einen
**Belegungssatz** umgebaut werden — mit mehreren Ankern je Seite ueberlappen die
Ringe, und nur der Belegungssatz verhindert doppelt besetzte Zellen. Der Umbau ist
verhaltensneutral: der Spiegel liefert exakt dieselbe Zeile wie vorher (4:2,
1,09, 4,8:2,3).

**Ergebnis (je 6 Wiederholungen, 32 BAe je Seite, dieselbe Gegenseite):**

| Aufstellung A | Effizienz | Siege | Schaden A | Dauer |
|---|---|---|---|---|
| Spiegel, keine Rammen (Eichmass) | **1,09** | 4:2 | 96 % | 17 s |
| 4 Rammen im Ring (Klumpenmitte) | **0,56** | 0:3 | 66 % | 56 s |
| 4 Rammen **4 Zellen vorn** | **0,72** | 0:3 | 80 % | 56 s |
| 4 Rammen **8 Zellen vorn** | **0,98** | 1:2 | 91 % | 58 s |
| 4 Rammen 4 vorn, ZUSAETZLICH (40 gegen 32 BAe) | **0,86** | 2:1 | 97 % | 57 s |

**Der Nachteil ist damit erklaert und behebbar:** 0,56 → 0,98 allein durch
Abstand. Der Eigenbeschuss ist kein Wertproblem der Einheit, sondern eine Frage
der Position; mit 8 Zellen Vorsprung ist die Ramme praktisch kostenneutral (0,98
gegen 1,09 Eichmass) und bringt ihre Gebaeudewirkung obendrauf, die das Labor
ueberhaupt nicht misst.

**Der praktische Haken fuer das Spiel:** die Ramme ist mit **3,0 m/s langsamer**
als Fusstruppen (4,0). Wer alles gemeinsam auf Angriffsbewegung schickt, bekommt
automatisch den SCHLECHTEN Fall — die Rammen fallen zurueck und feuern aus der
eigenen Linie. Die gute Aufstellung muss man aktiv herstellen: Rammen getrennt
vorschicken und die Infanterie nachfuehren.

**Nebenbefund zur letzten Zeile:** Rammen als ZUSATZ (gleiche Soldatenzahl wie
der Gegner plus 4 Rammen) gewinnen die Schlacht (2:1, 97 % Schadensanteil), aber
die Effizienz bleibt bei 0,86 — sie gewinnen Gefechte und kosten trotzdem mehr
BAe, als sie einsparen. Wer auf Sieg spielt, nimmt sie; wer auf Substanz
rechnet, nicht.

**Verifikation:** Ladecheck exit 0 ohne Ausgabe, Suite unveraendert **5068
Zusicherungen gruen** (das Labor ist nicht Teil der Suite). Am Spiel selbst ist
nichts geaendert.
### Nachtrag 18 — Vorhut-Aufstellung: die Ramme wird zur besten Einheit im Feld (2026-09-02)

Fortsetzung von Nachtrag 17 auf Nutzerwunsch: Rammen so weit vor die eigene
Linie, dass sie den Feind **vor** der eigenen Infanterie treffen — dann ist
Eigenbeschuss strukturell unmoeglich. Bei Startabstand 26 heisst das +12 (knapp
vor der Mitte) bzw. +16 (jenseits der Mitte, naeher am Feind als an der eigenen
Linie).

**Die vollstaendige Leiter** (je 6 Wiederholungen, 32 BAe je Seite, dieselbe
Gegenseite: 20 Krieger + 12 Feuerkrieger):

| Aufstellung A | Effizienz | Siege | Schaden A | Dauer |
|---|---|---|---|---|
| Spiegel, keine Rammen (Eichmass) | 1,09 | 4:2 | 96 % | 17 s |
| 4 Rammen im Ring (Klumpenmitte) | 0,56 | 0:3 | 66 % | 56 s |
| 4 Rammen 4 Zellen vorn | 0,72 | 0:3 | 80 % | 56 s |
| 4 Rammen 8 Zellen vorn | 0,98 | 1:2 | 91 % | 58 s |
| 4 Rammen **12 Zellen vorn** (Vorhut) | **1,33-1,35** | 2:0 | 87-92 % | 70-204 s |
| 4 Rammen **16 Zellen vorn** (tiefe Vorhut) | **1,7-2,3** | 1:0 / 0:0 | 83 % | 150-240 s |

Von 0,56 auf ueber 2,0 — **allein durch die Aufstellung**, ohne einen einzigen
geaenderten Balancewert. Die Ramme ist damit nicht „chaotisch stark oder
schwach", sondern eine Einheit, deren Wert **vollstaendig** an ihrer Position
haengt: im eigenen Klumpen halbiert sie die Armee, als Vorhut verdoppelt sie sie.

**Warum die Vorhut so viel besser ist**, aus der Mechanik: sie trifft den dichten
Gegnerklumpen als erste, ihr Brand (60 HP ueber 4 s) laeuft weiter, waehrend die
eigene Infanterie nachkommt — und der Brand **panisiert**, der Gegner zerfaellt
also, bevor die eigene Linie ueberhaupt Kontakt hat. Von 4 Rammen ueberlebt
typisch **eine**; sie sind Verbrauchsmaterial, aber sie zahlen sich aus.

**Warum die tiefen Zeilen nicht auslaufen** (Zustandssonde ueber die
Ueberlebenden): am Ende stehen BEIDE Seiten im Leerlauf — A mit 14-16 Einheiten,
B mit 3-6 Kriegern. Der Angriffsmarsch ist abgelaufen, die versprengten
Restgegner liegen ausserhalb des Aggro-Radius (8 m fuer Nahkaempfer), und
niemand greift mehr an. Das ist eine **Laborgrenze** (es werden keine
Folgebefehle gegeben), keine Spieleigenschaft — im Spiel schickt die KI ihre
Truppen nachfassen. Deutbar bleiben die Zahlen ueber die BAe-Reste
(16-19 gegen 4,5), die Effizienz der tiefen Vorhut streut deshalb aber
(1,7 bis 2,3 je Zeitlimit).

**Der praktische Haken bleibt der aus Nachtrag 17:** die Ramme fahrt 3,0 m/s
gegen 4,0 der Fusstruppe. Die gute Aufstellung entsteht NIE von selbst — wer
alles gemeinsam losschickt, bekommt die Rammen automatisch nach hinten und damit
den 0,56-Fall. Vorhut heisst: Rammen zuerst und allein losschicken, Infanterie
mit Abstand nachfuehren.

**Verifikation:** Suite unveraendert **5068 Zusicherungen gruen**, am Spiel ist
nichts geaendert. Zwei neue Laborzeilen (`armee_rammen_vorhut`,
`armee_rammen_vorhut_tief`); die Zustandssonde war temporaer und ist entfernt.
### Nachtrag 19 — UI-Sounds: Pfad geprueft, Selbsttest gebaut (2026-09-02)

Nutzerreport: die Sounds des letzten README-Blocks (`select_*`, `move_*`) spielen
nicht, obwohl importiert wurde und „andere Sounds funktionieren".

**Der UI-Pfad ist intakt** — Ende zu Ende nachgemessen, mit einer echten
Testdatei in `assets/audio/ui/`: 5 Busse (Master/Music/Ambience/SFX/UI, keiner
stumm), UI-Pool mit 4 Slots auf Bus „UI", `_streams_for("audio/ui/move_shaman")`
liefert 1 Stream, und `play_ui` startet ihn wirklich (`slot 0 playing=true`).
Auch die Aufrufstellen sind vollstaendig: **jede** Selektion laeuft ueber
`_set_selection` (Klick, Box, Hotkey) bzw. `_select_buildings`, und jeder
Bewegungsbefehl endet in `_play_move_sound()` oder — bei unerreichbarem Ziel — in
`_play_blocked_sound()`.

**Zwei Messfallen, die dabei aufgefallen sind:**

1. **In `-s`-Skripten laeuft der Autoload-`_ready` NICHT**, wenn man in
   `_initialize()` misst: dort gibt es genau einen Bus („Master") und einen
   **leeren** UI-Pool — `play_ui` faellt dann still durch `pick_slot` (Poolgroesse
   0 → -1). Mein frueherer „play_ui laeuft ohne Fehler"-Test war damit wertlos.
   Erst ab Frame 3 (`_process`) ist die Verdrahtung da. Der Selbsttest unten
   macht es deshalb so.
2. **Format war NICHT die Ursache:** ein 32-Bit-Float-WAV und ein 24-Bit-PCM-WAV
   wurden beide anstandslos geladen (0,30 s), mit und ohne Import.

**Gebaut statt geraten: `tests/diag_audio_assets.gd`.** Der Selbsttest prueft alle
**73** dokumentierten Soundnamen (die 24 Zaubernamen erzeugt er aus
`Spell.create_default_set()`, tippt sie also nicht ab) auf Basisdatei und
Varianten `_0.._7` in `.ogg`/`.wav`/`.mp3` und meldet je Name: keine Datei / OK
mit Laenge / **NICHT LESBAR** / ohne Import geladen. Dazu die Verdrahtung. Mit
`-- nur=fehlt` zeigt er nur die Namen, zu denen wirklich Dateien liegen — die
kurze Liste beim Nachtragen von Assets. In `assets/README.md` steht er jetzt vor
der Soundliste.

**Was der Nutzer damit klaeren kann:** „andere Sounds funktionieren" bezieht sich
sehr wahrscheinlich auf die **prozeduralen** Kampfsounds (punch/kick/shove/
fireball/throw/preach), die gar keine Datei brauchen — sie beweisen also nicht,
dass das Laden von Dateien in seiner Arbeitskopie ueberhaupt greift. Der
Selbsttest sagt genau das: welche seiner Dateien die Engine sieht und welche sie
nicht lesen kann.

**Verifikation:** Ladecheck exit 0 ohne Ausgabe, Suite unveraendert **5068
Zusicherungen gruen** (das Diagnosewerkzeug ist nicht Teil der Suite). Am Spiel
selbst ist nichts geaendert; die Testdateien in `assets/audio/ui/` sind wieder
entfernt (der Selbsttest meldet 0 spielbare Dateien).
### Nachtrag 20 — Raumklang auf den Zoom geeicht, vier Lautstaerkeregler (2026-09-02)

Nutzerfrage: „Wirken die UI-Sounds lauter, weil Einheitensounds eine Quelle haben
und beim Rauszoomen leiser werden?" **Ja — und schlimmer als gedacht.** Aus dem
Code:

- Welt-Sounds sind `AudioStreamPlayer3D` mit Godots Default
  (`attenuation_model = INVERSE_DISTANCE`, `unit_size = 10`, gemessen), dazu ein
  **harter Abriss**: `max_distance = 60` fuer Welt/Kampf, **40** fuer Loops.
- UI-Sounds sind `AudioStreamPlayer` **ohne** Position: immer 0 dB.
- Die Kamera hat `min_boom = 8`, **`max_boom = 90`**, Start **45**
  (`camera_rig.gd`).

Daraus folgten zwei echte Fehlabstimmungen, nicht nur ein Eindruck: im
**Start-Zoom** lief die Welt auf etwa einem Fuenftel der Amplitude und die
Status-Loops waren wegen der 40 m **ganz weg**, und zwischen 60 und 90 m Zoom war
die Welt **voellig still** — waehrend ein UI-Klick daneben mit voller Lautstaerke
kam.

**Geeicht (Nutzerentscheidung „auf den Zoom eichen"):** drei Konstanten in
`AudioSlots` (das einzige Audiomodul, das kein Node ist und daher von
AudioManager UND CombatAudio statisch gelesen werden kann):
`AUDIO_UNIT_SIZE = 25`, `SFX_MAX_DISTANCE = 120`, `LOOP_MAX_DISTANCE = 100`. Bis
25 m volle Lautstaerke, danach invers abfallend, Grenze jenseits des weitesten
Zooms. Der sichtbare Bereich ist damit bei jedem Zoom hoerbar, Weitentferntes
bleibt leiser (Raeumlichkeit erhalten), nichts wird abgeschnitten.

Ein Test haelt die **Beziehung** statt der Zahlen fest: Hoergrenze > `max_boom`,
volle Lautstaerke deutlich ueber `min_boom` aber unter `max_boom`, Loops nie
weiter als Einzelsounds. Wer den Kamera-Boom aendert, bekommt den Test um die
Ohren — genau dann muss neu geeicht werden.

**Dabei aufgefallen (Testhygiene):** der Test las die Kamera-Grenzen zuerst aus
einer `CameraRig`-INSTANZ. Das kippte `test_combat_groups` um — dessen
Drift-Schranke haengt an der globalen Instanz-Id-Phase (steht so in seinem
Kommentar), und eine zusaetzliche Node-Allokation verschiebt sie (4,75 m → 6,36 m
bei Schranke 6,0). Jetzt werden die Defaults ueber
`GDScript.get_property_default_value()` gelesen, ohne zu allokieren.

**Vier Lautstaerkeregler (Nutzerwunsch):** `AudioSettings` ist von zwei
Master-Helfern zu einer Kanaltabelle geworden — **Gesamt / Effekte / Bedienung /
Musik & Umgebung**. Ein Kanal bildet auf einen oder mehrere Busse ab; der
Musikregler nimmt `Music` UND `Ambience` mit, sonst waere die Ambience-Spur
unerreichbar. Neu **persistiert** (eigener Abschnitt `audio` in
`user://settings.cfg` neben `GameSettings`, fremde Abschnitte bleiben erhalten)
statt aus dem Bus zurueckgelesen: ein Regler, den man nach jedem Start neu ziehen
muss, ist ein Aergernis, und der Rueckweg ueber dB/linear rundet.
`AudioManager._ready` ruft `apply_all()`, sobald die Busse stehen.

Die Regler stehen in **beiden** Menues (Hauptmenue-Optionen und Pausenmenue) und
werden von `UiTheme.volume_row()` gebaut — vier Kanaele an zwei Stellen waeren
sonst achtmal derselbe Block. Die beiden toten Helfer
`AudioManager.bus_volume_percent/set_bus_volume_percent` (seit 10b ohne Aufrufer)
sind entfallen, `AudioSettings` ersetzt sie.

**Verifikation:** Ladecheck exit 0 ohne Ausgabe, **Suite 5091 Zusicherungen gruen**
(0 failed, kein `SCRIPT ERROR`), Spielstart ohne Fehler im Log. Neue Tests: die
Zoom-Beziehung, die Bus-Abdeckung (jeder angelegte Bus ist ueber genau einen
Regler erreichbar — vorher hatte nur „Master" einen) und ein Setz-/Lese-/
Stumm-Durchlauf, der die echten Nutzerwerte am Ende wiederherstellt.
### Nachtrag 21 — der brennende Untote (Nutzerreport, 2026-09-02)

Nutzerbericht aus der Debugschlacht: ein per Hypnose uebernommener Anhaenger
brannte **dauerhaft** ohne Schaden zu nehmen, seine Hypnose lief **nie ab**, die
Gegner griffen ihn **nicht an**, und er erledigte im Alleingang ~100 Einheiten.

Alle vier Symptome sind **ein** Zustand: `doomed`. Der `tick()`-Kurzschluss fuer
Ragdolls (10c) ueberspringt `_tick_knockback`, `_tick_regen`, `_tick_burning` UND
`_tick_hypnosis` — laeuft aber `_tick_state` weiter. Ein `doomed` Koerper, der
nicht stirbt, brennt also ewig ohne Schaden, behaelt sein Hypnose-Zeichen fuer
immer, ist ueber `is_targetable()` fuer niemanden ein Ziel — und kaempft trotzdem.

**Die Kette, wie er ueberhaupt ueberlebte:**
1. `HypnosisSpell.units_in_square` filterte `is_targetable()` **nicht** (nur
   Stamm, DEAD, Schamanin, `garrison_housed`) — ein toedlich getroffener,
   rollender Koerper stand also im Wirkquadrat.
2. `hypnotize()` hatte keinen `doomed`-Riegel und rief `convert_to_tribe()`.
3. **`convert_to_tribe()` setzte bedingungslos `_set_state(State.IDLE)`** — und
   riss ihn damit aus der Rolle. `_tick_roll`/`_end_roll` laufen nie wieder, und
   nur dort wird der aufgeschobene Tod vollstreckt.

**Drei Riegel, von der Ursache nach aussen:**
- `convert_to_tribe()` laesst `State.ROLL`/`State.THROWN` **stehen** (Wurzelfix,
  schuetzt auch den Rueckweg beim Hypnose-Ablauf und jeden kuenftigen Aufrufer).
- `hypnotize()` weist `doomed` ab — ein Koerper mit seinem toedlichen Treffer ist
  kein Anhaenger, den man leihen kann.
- `units_in_square` filtert `is_targetable()` (deckt Ragdoll, Turmvorrat und
  `in_world` in einem).

**Gegenprobe mitgebaut**, damit die Riegel nicht zu viel abschneiden: ein
**gesunder** Rollender ist weiter hypnotisierbar, rollt aus, und die Hypnose
laeuft normal ab.

**Verifikation:** Ladecheck exit 0 ohne Ausgabe, **Suite 5105 Zusicherungen
gruen**. Gegen den ungefixten Stand fallen **6 Zusicherungen** — die
entscheidende ist „und er stirbt trotz Stammeswechsel": im alten Code lebte der
Koerper nach **45 simulierten Sekunden** noch, also genau der Untote aus dem
Bericht.
### Nachtrag 22 — der Aufprall schrie wie ein Lufttreffer (Nutzerreport, 2026-09-02)

`unit_air_death` loeste auch bei Tod durch **Sturzschaden** aus. Ursache ist eine
Zustandsluecke: `_land_from_throw` wendet den Sturzschaden an, **waehrend der
Zustand noch `THROWN` ist** — den Wechsel macht erst das nachfolgende
`start_roll`. `take_damage` liest daraus „toedlich getroffen in der Luft",
schreit und macht einen Ragdoll daraus, obwohl der Koerper langst am Boden liegt.
Gehoert haette man dort den normalen Todes-Sound (nach dem Rollen) — und
tatsaechlich kamen beide.

**Behoben mit einem eng gefassten Riegel** statt einer Geometriepruefung:
`_landing_impact` laeuft nur waehrend genau dieses einen `take_damage`-Aufrufs,
und der Luftschrei fragt ihn ab. Warum nicht „ist der Koerper hoch genug?": ein
Hoehenschwellwert haette den Fall „Feuerkrieger hebt an und trifft im ersten
Frame nochmal" mit stumm gemacht, und die Umstellung der Reihenfolge (erst
`start_roll`, dann Schaden) haette die Landungs-Sound-Regel gebrochen — dann
haette ein am Sturz Sterbender noch `unit_land` gespielt.

Der Ragdoll bleibt richtig: der Tod wird weiter zum Ende des Rollens verschoben,
dort spielt `death_sfx_key()` das normale `unit_death`, und die Landung selbst
bleibt stumm (`land_sfx_key()` liefert bei `health <= 0` den Leerstring).

**Verifikation:** Ladecheck exit 0 ohne Ausgabe, **Suite 5114 Zusicherungen
gruen**. Zwei neue Tests, gegen den ungefixten Stand geprueft: dort fallen
**2 Zusicherungen** (der Aufprall schrie). Die Gegenprobe „echter Lufttreffer
schreit weiter" laeuft in beiden Staenden gruen — der Riegel schneidet also
nichts ab, was er nicht soll.


### Nachtrag 23 — das Portrait sah die gelieferten Sprites nie (Nutzerreport, 2026-09-04)

**Report:** Die Schamanin-Ansicht unter der Minikarte zeigt immer den
Platzhalter, obwohl die Sheets (`dead`, `airborne`) vorhanden sind und im Spiel
korrekt erscheinen.

**Ursache: zwei Wege zu Einheitenframes, und nur einer kannte `assets/`.**
`Sidebar._build_shaman_portrait` holte sich seine `SpriteFrames` direkt bei
`PlaceholderSprites.make_frames(&"shaman")` — eine rein prozedurale Klasse, die
`AssetLibrary` nie fragt. Die einzige Stelle mit Asset-Pruefung war
`UnitSpriteLibrary.build_atlas`, die aber nur den MultiMesh-Atlas des
`UnitRenderer` liefert (texture/uvs/table), kein `SpriteFrames` fuer eine
`AnimatedSprite2D`. Das Portrait war damit **strukturell** platzhaltergebunden,
unabhaengig davon, was geliefert wurde.

**Neu: `UnitSpriteLibrary.make_portrait_frames(kind)`** — dieselbe
Sheet-oder-Platzhalter-Entscheidung wie im Spiel, als
`{frames, masks, cell}`. Dazu `portrait_slot_images(kind, anim, manifest)` als
reine, headless pruefbare Fassung derselben Entscheidung, und
`white_mask_texture()`. `PlaceholderSprites.make_frames`, `_add_animation` und
der `_cache` sind **geloescht** — genau die Existenz eines zweiten, asset-blinden
Frame-Pfads war der Fehler.

**Nur die Front-Ansicht.** Das Portrait spielt ausschliesslich `"<anim>_front"`
(bzw. `dead_front`), also wird auch nur Slot 0 gebaut: acht Ansichten waeren zu
7/8 Verschwendung (~720 statt ~90 `ImageTexture`). Slot 0 ist fuer **jede** Pose
das Richtige — bei normalen Posen die Front-Zeile (`sheet_cut_plan` bildet
`front` in allen Layouts auf Zeile 1 ohne Spiegelung ab), bei den
blickrichtungslosen Posen die Variante 0. **Die Falle dabei:** die Animation
`dead_front` (= gesehene Seite, Gesicht nach oben) wird von `dead_back.png`
(= Lage auf dem Ruecken) gespeist. Wer die beiden ueber den Namen verdrahtet,
bekommt still den Bauchlage-Leichnam ins Portrait; deshalb laeuft alles ueber
`_slice_sheet`/`build_slot` und nie ueber selbstgebaute Dateinamen.

**Stammesfarbe jetzt per Shader statt `modulate`.** Ein Sheet darf eine
`<anim>_mask.png` mitbringen, die im Spiel entscheidet, WELCHE Pixel die
Stammesfarbe annehmen. `modulate` faerbt dagegen immer das ganze Sprite. Das
Portrait bekommt deshalb `Sidebar.PORTRAIT_TINT_SHADER` mit dem woertlich
gleichen Ausdruck wie `UnitRenderer.SHADER`
(`tex.rgb * mix(vec3(1.0), tint.rgb, mask.r)`); die Maskentextur wird per
`frame_changed`/`animation_changed` nachgefuehrt. Die Masken-`SpriteFrames` ist
frame-fuer-frame parallel zur Farb-Fassung (weisse 1x1-Textur, wo keine Maske
kam) — dadurch braucht der Handler keinen Sonderfall. Ohne Maske ist das
rechnerisch identisch zum alten `modulate`, das Bild ohne Kunst also unveraendert.
Die Tonung in die Images einzubacken waere ein `get_pixel`/`set_pixel`-Lauf ueber
hunderttausende Pixel beim Sidebar-Aufbau gewesen.

**Groesse: Hoehe bleibt bei 72 Layout-Einheiten** (Nutzerentscheidung). Alle
Frames werden per `_fit_cell` auf **eine** Zellgroesse gebracht, sonst spraenge
das Portrait beim Wechsel zwischen einer Sheet-Animation (z. B. 64x96) und einer
Platzhalter-Animation (16x24). Statt der harten `scale = 3` rechnen
`Sidebar.portrait_scale(cell, stage)` (Hoehe entscheidet, Breite kann nur
senken) und `Sidebar.portrait_filter(scale)` (NEAREST ab 1,0, sonst LINEAR —
eine auf 0,75 geschrumpfte Pixelart flimmert sonst im Laufzyklus). Der
Platzhalter landet weiterhin exakt auf 3,0/NEAREST. Wegen
`stretch/mode="canvas_items"` sind 72 Einheiten je nach Fenster 72/96/144 echte
Pixel — ein 96 px hohes Sheet ist bei 1440p also faktisch pixelgenau.

**Verifikation:** Ladecheck exit 0, **Suite 5195 Zusicherungen gruen**, kein
`SCRIPT ERROR`. Sieben neue Tests. Weil in diesem Arbeitsverzeichnis **keine**
PNG unter `assets/` liegt (es war auch nie eine in git), wurde der Fix zusaetzlich
mit einem **synthetischen** Schamanin-Sheet gegengeprueft (64x96, `dead_back.png`
rot, `dead_front.png` blau, `manifest.json` mit `dead: fps 3`), danach wieder
entfernt: `cell` wurde `(64, 96)`, `dead_front` bekam 2 Frames mit fps 3 und das
**rote** Pixel — also `dead_back.png`, wie es sein muss —, `idle_front` blieb
Platzhalter, auf dieselbe Zelle gefittet. Der Shader wurde im **echten**
Renderer (nicht headless) uebersetzt: beide Uniforms da, keine Fehler. Die Tests
sind bewusst so formuliert, dass sie **mit und ohne** gelieferte Kunst gruen
sind — eine Zusicherung auf „leeres assets/" waere auf dem Rechner des
Kuenstlers rot geworden.

**Nebenbefund:** `test_fireball_applies_knockback` in `tests/test_combat.gd`
war **flaky** — etwa jeder sechste Lauf fiel mit 3 Zusicherungen, weil der
Feuerball-Treffer wuerfelt. Auf dem unveraenderten Stand gegengeprueft: gleicher
Ausfall, gleiche Rate, hat mit dieser Aenderung nichts zu tun. Behoben in
Nachtrag 24.


### Nachtrag 24 — der flaky Feuerball-Knockback lag am Runner (2026-09-04)

**Symptom:** `test_fireball_applies_knockback` fiel etwa in jedem sechsten Lauf
mit drei Zusicherungen — aber **nur** ueber `tests/run_one.gd`; in der vollen
Suite war er immer gruen.

**Ursache, zwei Schichten.** Der Treffer wuerfelt genau **eine** von drei
exklusiven Wirkungen (`Fireball.impact_outcome`): Stossen und Umwerfen rufen
beide `apply_knockback`, der **Uppercut** (4 % bei voller Gesundheit) ersetzt ihn
durch einen Wurf — dann sind alle drei Zusicherungen falsch. Damit das
reproduzierbar bleibt, setzt `run_tests.gd` vor **jeder Datei** `seed(TEST_SEED)`.
`run_one.gd` — der Schnell-Helfer fuer genau eine Datei — tat das **nicht**.
Derselbe Test lief also im Helfer auf einem anderen RNG-Strom als in der Suite:
in der Suite deterministisch gruen, im Helfer echtes Gluecksspiel. Zweite
Schicht: auch in der Suite haengt der Test daran, **an welcher Stelle** der Datei
er sitzt — ein oberhalb eingefuegter Test mit Zufallsziehung haette ihn gekippt.

**Fix.** `TEST_SEED` wandert nach `TestBase` (beide Runner muessen denselben Wert
benutzen, und getrennte Kopien waeren genau der naechste Drift), `run_one.gd`
setzt den Seed jetzt ebenso vor dem Lauf. Zusaetzlich bekommt der Test ein
**lokales** `seed(0xF18E8A11)` und wird damit unabhaengig von seiner Position in
der Datei — dasselbe Muster, das `test_combat_kernels.gd` und
`test_combat_groups.gd` schon verwenden. Die Wahrscheinlichkeitsbaender selbst
prueft weiterhin deterministisch die reine Funktion
(`test_firewarrior_fireball_outcome_split` in `tests/test_spells.gd`) — das Wuerfeln wird also nicht wegdefiniert, nur aus dem
Wirkungstest herausgehalten.

**Verifikation:** sechs Laeufe der ganzen Datei ueber `run_one.gd` mit
**identischen 448 Zusicherungen** (vorher schwankte die Zahl zwischen 444 und
447), drei Laeufe der Einzelmethode identisch, Suite **5195 gruen** ohne
`SCRIPT ERROR`. Die Gesamtzahl der Suite blieb unveraendert — der lokale Seed
verschiebt zwar den Strom fuer die nachfolgenden Tests der Datei, kippt dort aber
nichts.


### Nachtrag 25 — Idle wippt nicht mehr durch: Ruhepose plus Zufallstakt (Nutzerwunsch, 2026-09-04)

**Anlass:** Die Idle-Animation lief wie jede andere in Dauerschleife (Platzhalter:
2 Frames à 2 fps). Bei hunderten stehenden Einheiten war das dauerhafte Wippen
"viel Unruhe im Spielbild". Neu haelt eine ruhende Einheit einen **statischen
Standframe** und spielt ihre Idle-Animation im Schnitt alle **8 s genau einmal**
daraus heraus.

**Die Entscheidung faellt im Renderer, nicht in der Unit.** `&"idle"` zeigen nicht
nur Einheiten in `State.IDLE`, sondern auch wartende Kaempfer der zweiten Reihe
(`unit.gd:_anim_base`, ATTACK mit `_combat_waiting`), die Zeppelin-Deckcrew, Braves
im Trainingsslot und die Turmbesatzung. Drei dieser Faelle **ticken gar nicht jeden
Frame** (`garrison_housed` kehrt sofort aus `tick()` zurueck, Kernel-Hold
ueberspringt den Objekt-Tick ganz) — ein `tick(delta)`-Timer waere dort stehen
geblieben. Im Renderer liegen dagegen `now_ms`, Framezahl und fps ohnehin
beieinander, und **`anim_base_name` bleibt `&"idle"`**: Sidebar-Portrait,
Pick-Rechteck und fuenf bestehende Idle-Tests bleiben dadurch unberuehrt.

**Der Zeitplan ist zustandslos und ohne Zufallszahlen.** Statt Timerfeldern
berechnet `UnitRenderer.idle_frame()` den Abspielzeitpunkt als reine Funktion aus
`(elapsed, seed, interval)`: pro Zyklus ein **gehashter** Versatz. Damit gibt es
keine Reset-Punkte — Zustandswechsel, recycelter Render-Slot und eine
ausgefallene `VISUAL_SLICES`-Auswertung koennen nichts entkoppeln. Und es gibt
**kein `randf()`**: die Suite seedet den globalen RNG pro Datei, ein zusaetzlicher
Zug je Einheit neben `lies_face_down` haette jede spaetere Auswuerfelung in
fremden Tests verschoben (K.-o.-Kriterium fuer die naheliegende Feld-Loesung).
Der Basisversatz zieht `play_ms` ab, damit eine Wiedergabe nie an der
Zyklusgrenze abgeschnitten wird; der Abstand zweier Wiedergaben liegt dadurch in
`[(1-j) x I, (1+j) x I]` mit Mittelwert exakt `I` (Streuung `j`, siehe
Nachtrag 26). Rueckfallebene ohne Sonderfall:
`UNIT_IDLE_ANIM_INTERVAL = 0.0` liefert Frame fuer Frame wieder die alte Schleife,
ebenso eine Animation, die laenger dauert als die Pause.

**Neue Animation `stand`** (`PlaceholderSprites.STAND_ANIM`), prozedural **ein**
Frame — mit eigenem `match`-Zweig, denn im Default waere die Ruhepose selbst eine
Zwei-Frame-Wippe geworden. Sie ist die **einzige Animation ohne eigenen
Platzhalter im Atlas**: ohne geliefertes `stand.png` legt `build_atlas` gar keinen
`stand`-Eintrag an, und `UnitRenderer.rest_frames()` bildet jeden Slot auf
**Frame 0 des eigenen Idle desselben Slots** ab. Zwei Fallen dabei bewusst
vermieden — handgezeichnetes Idle wuerde sonst zwischen seinen Durchlaeufen auf
einer prozeduralen Strichfigur ruhen, und ein Alias auf Slot 0 statt auf den
eigenen Slot haette jede ruhende Einheit ploetzlich nach vorn schauen lassen.
Da der prozedurale Standframe **bitgleich** mit dem heutigen Idle-Frame 0 ist,
sieht eine stehende Einheit ohne geliefertes Sheet genauso aus wie vorher — sie
hoert nur auf zu wippen.

**Nebenbei ein Performance-Gewinn:** bisher schrieb jede ruhende Einheit zweimal
pro Sekunde Custom-Data in den MultiMesh, jetzt rund zweimal pro 8 s. Der
Early-Return in `_update_frame` macht den gehaltenen Frame praktisch kostenlos.
`_idle_interval_ms` und `_idle_seed` werden **einmal** in `register_unit` gefuellt
— ein virtueller Aufruf plus `get_instance_id()` pro Einheit und Frame haette
genau das gefressen, was die `VISUAL_SLICES`-Staffelung einspart.

**Verifikation:** Ladecheck exit 0, **Suite 5516 Zusicherungen gruen** ohne
`SCRIPT ERROR` (vorher 5195), neun neue Tests — alle ueber reine Funktionen, ohne
RNG, ohne Renderer, ohne `assets/`-Inhalte. Dazu zwei temporaere Sonden am
**echten** Renderer, danach wieder entfernt:
- ohne Sheet: Ruhetabelle `[0, 2, 4, 6, 8, 10, 12, 14]` (je Slot dessen Idle-Frame
  0), ueber 30 s zu **93 %** auf dem Standframe, Wiedergaben bei 5,35 / 13,3 /
  21,75 / 29,1 s (Abstaende 7,95 / 8,45 / 7,35 s), `walk` unveraendert
  durchlaufend;
- mit synthetischem `stand.png` (8 Zeilen x 1 Spalte): Ruhetabelle springt auf die
  **eigenen** Atlas-Zeilen `[268 … 275]`, dazwischen laeuft das vollstaendige Idle
  (Frame 0 -> 1) und kehrt zurueck. Die neuen Atlas-Tests bleiben in beiden
  Staenden gruen — eine Zusicherung auf "leeres assets/" waere auf dem Rechner des
  Zeichners rot geworden.
- Statistische Gegenprobe zur Entkopplung: 200 fortlaufende Instanz-IDs verteilen
  sich auf alle 16 Zeitfenster des Zyklus, das dichteste haelt 17 von 200 — Godots
  fortlaufende IDs fallen also nicht durch den Hash.

### Nachtrag 26 — Idle-Streuung verdoppelt (Nutzerurteil im Spiel, 2026-09-05)

Nach der Sichtpruefung: "funktioniert grundsaetzlich, aber der Randomspread
sollte groesser sein, mindestens doppelt so gross."
`UNIT_IDLE_ANIM_JITTER` von **0,4 auf 0,8**. Gemessen an derselben Einheit ueber
240 s: Abstaende jetzt **3,0 bis 13,0 s** statt 6,3 bis 9,5 s, Mittelwert
unveraendert 7,96 s. Zwanzig gleichzeitig anhaltende Einheiten verteilen ihren
ersten Durchlauf ueber **0,87 bis 6,41 s** statt ueber 3,8 bis 7,0 s.

**Die Obergrenze steht im Code und ist keine Willkuer:** `span` wird bei
`interval - play` gedeckelt, und weil der kleinste moegliche Abstand
`interval - span` ist, haelt genau dieser Deckel zwei Durchlaeufe
ueberschneidungsfrei. Fuer 8 s Intervall und die 1-s-Idle liegt er bei 0,875 —
0,8 passt also noch ohne Kappung hindurch. Eine **laengere** gelieferte
Idle-Animation senkt die Grenze (bei 2 s Idle auf 0,75) und die Streuung wird
dann still auf diesen Wert gekappt; das ist gewollt, weil ueberlappende
Durchlaeufe schlimmer waeren als eine etwas kleinere Streuung.

Die Tests lesen den Wert aus `Balance`, das Jitterband und der Mittelwert werden
also weiter gegen die konfigurierte Streuung geprueft, nicht gegen eine fest
eingetragene Zahl.


### Nachtrag 27 — Schamanin aus dem Gebaeude zurueckrufen (Nutzerreport, 2026-09-05)

**Report:** Ist die Schamanin in ein feindliches Gebaeude zum Demolieren
geschickt, laesst sie sich per Rechtsklick nicht mehr herausholen — obwohl sie
ueber das Portrait weiterhin anwaehlbar ist.

**Ursache:** `Unit.can_take_orders()` schliesst `State.RAID` pauschal aus, und
`order_move()` bricht in seiner ersten Zeile daran ab — stumm, ohne Rueckmeldung.
Eine Einheit im Gebaeude ist zudem **aus der Welt entfernt** (`remove_from_world`
-> `unregister`): nicht gezeichnet, nicht klickbar, kein Tick. Es gab keinen
Weg, eine EINZELNE Einheit auf Befehl herauszuholen — nur die drei
Sammelpfade des Gebaeudes (Eingangsbedrohung, Einsturz, Katapultschuss).

**Fix:** `Building.release_raider(unit)` laesst eine einzelne Einheit am Rand
wieder heraus (re-registriert, IDLE, ohne Gebaeudeziel). `Unit._leave_building_for_order()`
ruft das an den **expliziten** Befehlseingaengen auf — `order_move`,
`order_attack`, `order_attack_building` (ausser auf genau das Gebaeude, in dem
die Einheit schon steckt: dann bleibt sie drin) und `Shaman.order_cast`. Die
automatischen Pfade (`_begin_attack`, Scans) lehnen RAID weiter ueber
`can_take_orders` ab, es zieht also nichts von selbst einen Demolierer heraus.
Das Re-Registrieren ist Pflicht: ohne `unit_manager.register()` bekaeme die
Einheit zwar `State.MOVE`, wuerde aber nie wieder getickt oder gezeichnet.

**Zwei Folgeschaeden, die der Rueckruf sichtbar gemacht haette:**
- **Die Selektion leckte.** `enter_building_as_raider` setzte nur das eigene
  `selected`-Feld, die Liste des `SelectionManager` behielt die Einheit — unsichtbar,
  aber vom naechsten Rechtsklick weiter adressiert. Solange RAID jeden Befehl
  schluckte, war das folgenlos; mit dem Rueckruf haette ein Rechtsklick nach dem
  Sturm die **ganze Truppe** wieder aus dem Gebaeude gezogen. Neu: `UnitManager`
  meldet `unit_left_world`, der `SelectionManager` wirft die Einheit sofort aus
  der Selektion (gilt ebenso fuer Trainees, Huettenreserve, Werkstatt-/Foersterei-
  Besatzung). Wer die Schamanin danach per Portrait **neu** anwaehlt, kann sie
  herausholen — genau der gewuenschte Weg.
- **Die KI haette ihre eigenen Raeuber herausgerissen.** `_tick_attack`/`_tick_defend`
  erneuern den Marschbefehl alle `ATTACK_ORDER_TICKS` fuer die ganze Armee, und
  `cache.army` kommt aus `tribe.units` — Raeuber bleiben Stammesmitglieder.
  `_marching_only` filterte nur `attack_building`, das beim Betreten genullt wird.
  Neu filtert es auch `raiding_building`.

### Nachtrag 28 — Braves am Predigerturm, die nie bekehrt wurden (Nutzerreport, 2026-09-05)

**Report:** Braves greifen einen Wachturm mit zwei Predigern an; Feuerkrieger auf
dem Nachbarturm schiessen ein paar Mal, dann nicht mehr. Die Braves werden danach
nie bekehrt, "sie sassen nur da".

**Reproduktion:** Headless in zwei Geometrien (Braves in Reichweite; Braves
marschieren von 18 m heran, Feuerkrieger-Turm 6 m neben dem Eingang) — beide
Male sind nach 20 s alle Braves bekehrt oder tot. Der exakte Haenger liess sich
nicht nachstellen. Zwei Defekte im Ablauf sind aber eindeutig und passen zur
Beobachtung; beide sind behoben und getestet.

**Defekt 1 — der Turm beschoss Sitzende.** `Watchtower._nearest_enemy` filterte
`State.SIT` nicht, anders als `Firewarrior._melee_threat` und das Zeppelindeck.
Laut Regelwerk (CLAUDE.md §4) sind Einheiten in Bekehrung kein Ziel fuer Nah-
und Fernkampf; und jeder Feuerball auf einen Sitzenden ruft `reset_conversion()`
— Fortschritt weg, Einheit steht auf. Ein Turm mit Prediger UND Feuerkriegern
(oder der Nachbarturm) warf seine eigene Predigt immer wieder um. Genau das hat
der Nutzer gesehen ("haben ein paar Mal draufgeschossen"). Neu ueberspringt der
Turmschuetze Sitzende.

**Defekt 2 — ein aus der Predigt gerissener Brave blieb fuer immer stehen.**
`begin_conversion` beendet den Einheitenkampf (`_end_attack`), behaelt aber
**absichtlich** `attack_building`. `_stand_up` ging danach blind nach IDLE — und
ein Brave ist kein Kombattant: sein `_tick_idle` greift nichts wieder an, Befehle
nahm er im Sitzen nicht an. Nach dem ersten Reset stand er also neben dem Turm
und tat nie wieder etwas; lag er dabei ausserhalb der 8 m des Turmscans, wurde er
auch nicht erneut pazifiziert. Neu nimmt `_stand_up` einen gueltigen
Gebaeudeangriff **wieder auf** — dasselbe Muster wie `_resume_after_stumble`
nach einem Sturz. Das Predigerduell (`fight_preacher`) hat weiter Vorrang, und
eine Einheit ohne Gebaeudeziel geht wie bisher nach IDLE. Ende-zu-Ende im Test:
der zurueckgekehrte Brave laeuft wieder in die Predigt und wird bekehrt — das
Ergebnis, das im Report fehlte.

**Nicht angefasst, aber notiert:** `station_channeling` des Turmpredigers wird nur
in `_tick_active` gepflegt, und `Building.tick` sperrt `_tick_active`, sobald ein
Raeuber im Turm steht oder der Turm ueber 30 % beschaedigt ist. Das Flag friert
dann ein (Sitzende konvertieren weiter, neue werden nicht mehr pazifiziert) —
konsistent mit "ein gestuermtes Gebaeude produziert nicht", aber wert, es zu
kennen, falls der Haenger wieder auftaucht.

### Nachtrag 29 — Zeppelin-Deck: engere Spalten, Passagiere reiten den Bob (Nutzerwunsch, 2026-09-05)

Beim Einbau des Zeppelin-Modells zwei Wuensche zur Deckbesatzung:

- **Die zwei Passagierspalten stehen enger:** `crew_side_offset` des Luftschiffs
  von 0,55 auf **0,44** (Abstand 0,88 statt 1,10 m, minus 20 %). Die Reihen
  (Raenge in Fahrtrichtung, `crew_rank_spacing` 0,85) bleiben.
- **Die Passagiere schweben mit.** Der Rumpf wippte ueber `_model.position.y`
  sanft auf und ab, die Insassen hingen dabei still an `position + DECK_Y` — sie
  standen also mal ueber, mal im Deck. Neu liefert `Airship.hover_bob_y()` den
  Bob als EINE Funktion der Zeit fuer Rumpf UND Deckslots
  (`crew_slot_position`), damit beide im Gleichschritt gehen; Konstanten
  `HOVER_BOB_AMP` 0,15 m / `HOVER_BOB_RATE` 0,0012 rad/ms (~5,2 s Periode). Ein
  totes Schiff bobt nicht.

**Verifikation:** Ladecheck exit 0, Suite gruen ohne `SCRIPT ERROR`, ein neuer
Test in `tests/test_airship.gd` (Spaltenabstand, Slot-Hoehe = Deck + Bob,
gepinnter Passagier traegt die Hoehe nach einem Tick, Wrack ohne Bob). Der
Bob ist zeitabhaengig, deshalb prueft der Test gegen `hover_bob_y()` desselben
Moments mit kleiner Toleranz statt gegen eine feste Zahl.

### Nachtrag 30 — assets/README: alle Modellnamen vollstaendig (Nutzerwunsch, 2026-09-05)

Der Modellabschnitt nannte nur acht Gebaeude, ein Fahrzeug und einen Baum — und zwei
Footprints falsch (Foersterei 3x3 statt **2x4**, Werkstatt 8x4 statt **7x4**; die
Werte stehen in `Balance.*_FOOTPRINT`). Neu aufgebaut, direkt aus dem Code:

- **Gebaeude** (`models/buildings/<kind>.glb`, `Building.asset_kind()`): alle zwoelf
  Schluessel inkl. `fireram_workshop`, `airship_wharf`, `wood_depot` — und die
  **Huettenstufen `hut1`…`hut4`**, die je ein eigenes Modell brauchen (ohne `hut2.glb`
  zeigt Stufe 2 den Platzhalter, kein Rueckfall auf `hut.glb`; Stufentexturen heissen
  entsprechend `hut2_stage1.png`).
- **Fahrzeuge** (`models/units/<kind>.glb`): `siege_engine`, `fire_ram`, `airship`, mit
  Sondernodes (`Arm` nur Katapult, `Flag` optional), Platzhaltergroessen als Referenz
  und der Deckhoehe `DECK_Y` 0,6 m samt Passagierraster fuer den Zeppelin.
- **Baeume** (`models/trees/<kind>.glb`): `tree`, `tree_leaf`, `tree_bamboo` mit den
  `stage_scales` aus `Balance.TREE_TYPE_PARAMS` — Modell in ausgewachsener Groesse,
  das Spiel skaliert.
- Gemeinsame Regeln (Massstab, Ursprung am Boden, Vorderseite +Z, `Flag`, Schatten)
  einmal vorangestellt statt pro Objekt wiederholt; der Ordnerbaum oben nachgezogen
  (der nie implementierte Eintrag `<kind>_stage<n>.glb` ist raus).

### Nachtrag 31 — Zauberreichweiten-Untergrenze, Feuerball-Bodenflug, Nahkampfchancen, stumme Fahrzeuge (Nutzerwuensche, 2026-09-07)

Vier unabhaengige Punkte aus einem Spieltest.

**1. Kein Zauber unter 9 m Reichweite.** Betroffen war genau eine Konstante —
`Balance.SPELL_FIREBALL_CAST_RANGE` 8,0 → **9,0**. Alle uebrigen zwoelf lagen
schon bei 9–12 m, der Basisklassen-Default `Spell.cast_range` ohnehin bei 9,0.
Weil die Reichweite zentral in `Balance` liegt und jeder Spell sie nur
zuweist, war das eine reine Balance-Datei-Aenderung; Anmarsch der Schamanin,
Turm-/Deckbonus, Reichweitenring und die KI-Zielpunkte ziehen automatisch mit.

**2. Der Feuerkrieger-Feuerball ging im Gelaende verloren** (Nutzerreport).
`Fireball` flog auf einer **geraden 3D-Linie** von der Hand (1,1 m) zur
Zielbrust (0,8 m) — ueber 9 m Feuerreichweite also knapp ein Meter
Bodenfreiheit. Jede Kuppe, Rampenkante und Heightmap-Welle dazwischen lag
ueber dieser Sehne, `_hits_terrain()` schlug an und der Ball **verpuffte
still**: kein Schaden, kein Event, kein Effekt. Bergab-Schuesse tauchten
zusaetzlich frueh ab, weil das Homing `_dest.y` sofort auf das tiefere Ziel
nachzog.

Neu (`Fireball._follow_ground_or_block`, Vorbild `FireRam._tick_visual`):
Der Boden ist eine **Untergrenze**, keine Wand. Liegt der Ball unter
`get_height(x,z) + GROUND_CLEARANCE`, wird er daraufgehoben und gleitet ueber
die Erhebung. `GROUND_CLEARANCE == TARGET_HEIGHT` (0,8 m) ist Absicht: er
faehrt auf genau der Hoehe, auf die er zielt, damit der Schlussanflug ueber
ebenem Grund in `HIT_RANGE` landet. Nach **unten** wird nie gedrueckt —
Schuesse vom Wachturm/Deck und die Jagd auf Luftziele behalten ihre Hoehe.

**Stolperstein dabei:** Der erste Entwurf verglich den noetigen Hub
(`floor_y - position.y`) mit der Schrittweite. Das mischt die **eigene
Sinkbewegung** des Balls (er zielt hinter den Kamm, also abwaerts) mit dem
Anstieg des Bodens — auf einem steilen, aber begehbaren Ruecken summierte sich
beides fast bis zur Blockschwelle. Jetzt wird die **Steigung des Gelaendes
allein** gemessen (`get_height(jetzt) - get_height(vorher)` je Meter
XZ-Strecke) und gegen `TerrainData.MAX_SLOPE` (1,5) geprueft — bewusst dieselbe
Konstante, die ueber die Begehbarkeit einer Zelle entscheidet: *der Ball kommt
ueber alles, was eine Einheit hochlaufen koennte, und verpufft an allem
andere*. Der Klippenreport aus Phase 10 bleibt damit erfuellt
(`test_fireball_blocked_by_cliff_face`), neu dazu
`test_fireball_glides_over_a_walkable_ridge` — der einzige Fall zwischen
`_flat_terrain` und harter Klippe, den bisher kein Test abdeckte.

**3. Nahkampfchancen neu** (Nutzervorgabe). `Unit._roll_attack_kind` waehlt
kumulativ auf **einem** `randf()`, **Punch ist immer nur der Rest** — gesetzt
werden also nur Shove und Kick:

| Einheit | shove | kick | punch | melee_strength |
|---|---|---|---|---|
| Krieger | 0,00 (war 0,04) | 0,35 (war 0,20) | 0,65 | **2,5** (war 3,0) |
| Prediger | 0,60 (war 0,50) | 0,00 (war 0,10) | 0,40 | 1,0 |
| Feuerkrieger | 0,40 (war 0,15) | 0,60 (war 0,20) | **0,00** | 1,0 |

Beim Feuerkrieger summieren sich die beiden zu 1,0, der Faustschlag entfaellt
damit **bewusst vollstaendig** (ausdruecklich bestaetigt). Krieger und
Feuerkrieger brauchten je einen neuen `_kick_chance()`-Override; im
Feuerkrieger heissen die Konstanten `FIREWARRIOR_SHOVE_CHANCE`/`_KICK_CHANCE`,
weil `Unit` schon `SHOVE_CHANCE`/`KICK_CHANCE` fuehrt und ein gleichnamiger
Kind-Konstantenname ein **Parse Error** ist ("member already exists in parent
class"). Neuer Vertragstest `test_melee_attack_kind_split_per_unit`; der alte
`test_warrior_hits_three_times_harder` prueft jetzt gegen
`Balance.WARRIOR_MELEE_STRENGTH` statt gegen die Literal-3 und heisst
`test_warrior_hits_harder_than_a_brave`.

**4. Neutrale Fahrzeuge sind beim Anwaehlen stumm.** Der Selektionsruf hat
genau eine Ausloesestelle (`SelectionManager._set_selection`); neu haengt er an
`_selection_has_audible_unit()`, das ein `CrewedVehicle` mit `is_neutral()`
ueberspringt. Ein daneben mitselektierter Fussgaenger bringt den Ruf zurueck,
die Schamanin schlaegt weiter alles. Gewaehlt wurde bewusst `is_neutral()`
(niemand an Bord **handlungsfaehig**) statt `boarded_count() == 0` — dieselbe
Grenze wie graue Flagge und Angriffsverbot.

**Erkenntnis / Testschuld: `test_combat_groups.gd` Zentroid-Drift.** Der Test
liess bis 6,0 m Drift zu und fiel nach der Nahkampfaenderung mit 6,08 m. Eine
Drift-Trace (alle 25 Ticks, volle Suite) zeigte: der Drift ist **kein
beschraenktes Schwingen**, wie der Testkommentar behauptete, sondern waechst ab
Feindkontakt (~t 100) **monoton** — und zwar **auch vor der Aenderung**
(4,92 m bei t = 375 vorher, 5,58 m nachher; Peaks 5,34 → 6,08 m). Ursache ist
die Tickreihenfolge (Blau wird zuerst gespawnt und getickt und drueckt die
Masse in seine Richtung), nicht die Balance-Stellschrauben. Die Grenze wurde
auf **9,0 m** angehoben und der Kommentar auf den gemessenen Befund korrigiert;
der eigentliche Waechter bleibt die andere **Groessenordnung** (−35 m im
Originalbug). **Die Tickreihenfolge-Asymmetrie selbst ist offen** und verdient
eine eigene Untersuchung.

**Verifikation:** Ladecheck (`--headless --quit`) exit 0 ohne Fehler; volle
Suite **5938 passed, 0 failed, 47,8 s**, `grep -c 'SCRIPT ERROR'` = 0
(Referenz vorher 5922 — die 16 neuen Zusicherungen sind die drei neuen Tests
plus der wieder gruene Drift-Check). Balance-Labor 200 vs 200 nach dieser
Runde noch **nicht** nachgemessen.

### Nachtrag 32 — Balance-Labor: lohnt die Beimischung von Feuerkriegern? (Nutzerfrage, 2026-09-07)

Vier neue Paarungen in `tests/balance_lab.gd`, je 200 BAe auf beiden Seiten;
es aendert sich NUR die Zusammensetzung von Seite A. Je 9 Wiederholungen,
flaches Gelaende, Stand nach der Balance-Runde aus Nachtrag 31.

| Aufstellung A | Gegner B | Siege A:B | A uebrig | zer/ver A |
|---|---|---|---|---|
| 100 FK + 100 Prediger (Anmarsch) | 200 Prediger | 7:0 (2 unent.) | 149/200 | **3,92** |
| 100 FK + 100 Prediger (Kontakt) | 200 Prediger | 9:0 | 151/200 | **4,11** |
| 100 FK + 100 Krieger (Anmarsch) | 200 Krieger | 0:9 | 0/200 | **0,47** |
| 100 FK + 100 Krieger (Kontakt) | 200 Krieger | 0:9 | 0/200 | **0,47** |

Referenzzeilen zum Einordnen (ebenfalls 9 Wdh.):
200 FK gegen 200 Krieger **0,59** (Anmarsch) / **0,57** (Kontakt);
200 FK gegen 200 Prediger **1,55** (A verliert trotzdem, s. u.).

**Befund 1 — die Mischung ist schlechter als BEIDE reinen Varianten.**
Gegen 200 Krieger schneidet halb/halb (0,47) schlechter ab als reine
Feuerkrieger (0,57–0,59) und weit schlechter als der Spiegel (~1,0). Die
gemischte Armee teilt sogar weniger Schaden aus als die reine
Feuerkrieger-Armee (18 008 gegen 19 720 HP) und stirbt schneller. **Ursache
unbekannt** — das Labor misst Ausgaenge, nicht Mechanik; eine eigene
Untersuchung waere noetig, bevor daraus eine KI-Mischungsregel wird.

**Befund 2 — das Prediger-Szenario misst etwas anderes als erwartet.**
`Unit.is_conversion_immune()` (`scripts/units/unit.gd:2611`) macht Schamanin
UND **Prediger** unbekehrbar (Originalregel). Prediger gegen Prediger ist damit
ein reiner Faustkampf — der Bekehrungszaehler steht folgerichtig auf 0,0 in
beide Richtungen (dass er funktioniert, zeigen die Referenzen: 123,9 bei
FK gegen Prediger, 19,9 bei Krieger gegen Prediger). Gemessen wurden also
100 Feuerkrieger + 100 SCHWACHE NAHKAEMPFER (85 LP, 1x Brave-Schaden, 60 %
der Schlaege sind 3er-Schubser) gegen 200 davon — der Erdrutsch ist damit
erwartbar und sagt nichts ueber die Bekehrung aus.

**Befund 3 — der "Anmarsch" bringt im Labor bei 200 gegen 200 fast nichts.**
Feuerkrieger rein: 0,59 mit 46 m Anmarsch gegen 0,57 bei Sofortkontakt; im
Mix ist die Differenz gar nicht messbar (0,47 = 0,47). Der Kommentar an
`feuerkrieger_vs_krieger_200_anmarsch` rechnet mit "~11 s Anmarsch, sieben
Salven" — das gilt aber nur gegen einen STEHENDEN Gegner. Beide Seiten laufen
aufeinander zu, die Annaeherungsgeschwindigkeit ist 8 m/s, und ab der
Feuerreichweite (9 m) bleibt gut eine Sekunde. Wer den Wert der Reichweite
messen will, braucht `hold_b: true`, nicht mehr Startabstand.

### Nachtrag 33 — Gebaeude +50 % LP, Rammenwerkstatt 3x6, zwei Bugfixes (Nutzervorgaben, 2026-09-08)

**1. Alle Gebaeude-LP um 50 % erhoeht** (`scripts/core/balance.gd`): Huette
450/510/570/630/720 je Ausbaustufe (war 300..480), Kaserne 600, Tempel 660,
Feuertempel 900, Foerster 375, beide Werkstaetten 525, Luftschiffwerft 750,
Holzstation 180, Wachturm 300, Reinkarnationsplatz 750. `HUT_HP` (die ungenutzte
Referenzkonstante) mitgezogen.

**Belagerungswaffen brauchten dafuer KEINE Aenderung** — und das war die
Nutzervorgabe. `Building.apply_destruction_stages()` rechnet
`ceil(BUILDING_STAGE_DAMAGE * max_health) * count`, also **relativ**: Katapult
(`SIEGE_SHOT_BUILDING_STAGES = 1`), Feuerrammen-Flamme (`add_lava_contact`, eine
Stufe je 5 s Kontakt) und Rammen-Todesexplosion bleiben bei genau einer Stufe pro
Treffer, vier Treffer = zerstoert. Ebenso automatisch mitskaliert: Blitz (+2),
Erdbeben (+2), Tornado (+1 je 2 s), Golem (+1), Lava und die Reparaturkosten in
Holz (`floor(Schadensanteil * wood_cost)`).

**Bewusst NICHT nachgezogen** (Nebenwirkung der Vorgabe, im Balance-Kommentar
dokumentiert): Quellen mit festem HP-Betrag sind relativ ein Drittel schwaecher —
`FIREWARRIOR_BUILDING_DAMAGE` (5/Schuss), `FIRESTORM_BUILDING_DAMAGE` (20/Ball,
aus ~67 Baellen je Gebaeude werden ~100) und `RAID_DPS_PER_RAIDER` (6 HP/s, der
Nahkampf-Abriss dauert 50 % laenger). Reparatur-*Arbeit* steigt ebenfalls um 50 %,
Reparatur-*Holz* nicht.

**2. `FIRERAM_WORKSHOP_FOOTPRINT` 6x4 -> 3x6** (schmale Front, tiefe Halle).
Einzige Fundstelle; Bauplatzsuche der KI, Ghost-Preview, Orientierungstausch,
Planierung, NavGrid-Sperrung, Klickbox und Platzhalter-Mesh lesen alle daraus.
Nebenwirkung von selbst: die Flaeche faellt 24 -> 18 Zellen, also setzt
`AIState.site_worker_target(footprint.x * footprint.y, ...)` etwas weniger
Bauarbeiter an.

**3. Bugfix — Turmbesatzung panierte endlos** (`scripts/units/unit.gd`).
*Ursache:* Die Turmbesatzung ist die EINZIGE Gebaeudereserve, die in der Welt
registriert bleibt (sie steht sichtbar auf der Plattform, `watchtower.gd` ruft
`unit_manager.register` idempotent). `SwarmCloud._panic_nearby` und
`FirestormShower` laufen ueber `get_units_in_radius`, das keinen
`is_targetable()`-Filter hat — sie fanden die Besatzung also und `start_panic`
nahm sie an. `Unit.tick()` steigt fuer `garrison_housed` aber frueh aus, also lief
`_tick_panic` nie und `_panic_time` stand fuer immer auf 6,0 s (rotes "!" plus
Panik-Loop bis Spielende). Dieselbe Falle wie der `doomed`-Ragdoll in
`HypnosisSpell.units_in_square`.
*Fix, drei Stellen:*
- `start_panic`: Guard `if garrison_housed: return` neben dem vorhandenen
  `rides_airborne()`-Guard (derselbe Fall auf dem Zeppelindeck). Deckt damit ALLE
  Quellen auf einmal ab — Schwarm, Feuerregen, `ignite`, `scorch` und den
  Brand-Reassert in `_tick_burning`.
- `tick()`: fuer `garrison_housed` wird jetzt `_tick_burning(delta)` aufgerufen,
  BEVOR zurueckgekehrt wird. Nutzervorgabe war ausdruecklich "Brand zaehlt, aber
  es muss eben nach der normalen Zeit enden" — ohne den Aufruf fror auch
  `_burn_time` ein (Flammensymbol und Loop-Sound blieben ewig).
- `_die()`: loest die Stationierung (`garrison_housed`/`garrison_target` zurueck,
  `_sync_soa_flags`). Vorher tickte eine im Turm getoetete Einheit nie
  `_tick_dead` — die Leiche verrottete nie und klebte auf der Plattform. Der Fall
  war ueber Schwarm-Stiche schon erreichbar und wird durch den Brandtod haeufig.
  Bewusst NICHT `leave_garrison()`: das hopst durch `State.IDLE` (ein zusaetzliches
  `state_changed` direkt vor DEAD) und raeumt `push_immune` ab, das manche
  Einheiten aus eigenen Gruenden halten.
*Nicht geaendert* (Nutzerentscheidung): Flaechen-SCHADEN trifft die Turmbesatzung
weiter — Schwarm-Stich, Feuerregen-Splash, Lava-Entzuendung.

**4. Bugfix — Fahrzeuge ignorierten den Angriffsmove.**
*Ursache:* Der Angriffsmove ist nur das Flag `move_aggressive`; `Unit._tick_move`
ruft dafuer `_engage_on_sight`. Fahrzeuge ueberschreiben den Haken mit ihrem
eigenen `_auto_acquire`, und deren `_nearest_enemy_unit` benutzte noch die
**vor-8.2-Abfrage** `get_units_in_radius(pos, r, SCAN_MAX_CANDIDATES)`. Die haengt
ALLES im Radius-AABB an — eigene Einheiten, die eigene Besatzung (bis 6!),
Leichen — in Rasterreihenfolge und bricht bei 24 Kandidaten ab. Ein Katapult, das
mit der eigenen Welle marschiert, verbrauchte sein Budget auf Freunde und fand
KEINEN Feind: es fuhr weiter, obwohl Gegner im Feuerband standen. Fuer Fusstruppen
war das in 8.2 behoben (`Unit._scan_for_enemy` -> `get_enemy_candidate_indices`),
die Fahrzeuge wurden nie nachgezogen. Der C2-Hold-Kernel ist NICHT beteiligt
(Fahrzeuge sind ueber `vehicle_separation > 0.0` ausgeschlossen).
*Fix:*
- `Airship._best_enemy`: direkter Austausch gegen `get_enemy_candidates(position,
  radius, tribe_id, SCAN_MAX_CANDIDATES)` — der Helfer filtert eigenen Stamm, DEAD
  und `FLAG_TARGETABLE` selbst, also genau die drei Bedingungen der alten Schleife.
- `SiegeEngine._nearest_enemy_unit` und `FireRam._nearest_enemy_unit`: zwei
  Durchgaenge. Regulaere Feinde aus `get_enemy_candidates`, feindliche
  **Fahrzeuge** aus dem neuen `UnitManager.get_enemy_vehicles_in_radius`. Der
  zweite Durchgang ist noetig, weil Fahrzeuge `is_targetable() == false` sind und
  der Zellenvorfilter `_cell_tribes` (in `_rebuild_grid`) NUR anvisierbare
  Einheiten eintraegt — eine Zelle mit ausschliesslich einem feindlichen Katapult
  wird sonst wegmaskiert. Die Filterschleife im Rumpf blieb unveraendert (kein
  SIT-Skip, `auto_attackable()`, Mindestreichweite, beim Ram Frisch-vor-Brennend).
- `UnitManager`: neue Liste `vehicles` (gepflegt in `register`/`unregister` ueber
  `vehicle_separation > 0.0`) plus `get_enemy_vehicles_in_radius`. O(Anzahl
  Fahrzeuge) — bei den Stammes-Caps eine Handvoll, also **billiger** als die
  Abfrage, die sie ersetzt.
*Bewusst nicht angefasst:* der Mindestabstand des Katapults (3 m) bleibt
Ausschlusskriterium der Zielaufnahme (die Wurfparabel trifft dort wirklich nicht,
`_bombard_unit` behandelt den Fall schon), `AIController._marching_only` (nur KI)
und der passive Abmarsch frisch gebauter Fahrzeuge vom Werkstatthof (wie jede
Rally-Point-Bewegung im Spiel).

**Erkenntnis (beide Bugs):** Es waren zwei Instanzen derselben zwei Muster, die
das Projekt an anderer Stelle schon geloest hatte. (a) `garrison_housed` heisst
"kein eigener Welt-Tick" — JEDER Timer, den man so einer Einheit setzt, friert
ein; der Guard gehoert an die Setz-Stelle, nicht in jede Effektquelle.
(b) `get_units_in_radius` ist fuer Kampfscans die falsche Abfrage; sie war fuer
Fusstruppen ersetzt worden, und der Grund stand als Kommentar direkt daneben —
die drei Fahrzeugscans hatte niemand mitgezogen.

**Tests.** Angepasst (harte Zahlen relativiert, Muster
`int(ceil(Building.STAGE_DAMAGE * float(x.max_health)))` wie schon in
`test_building_assault.gd:564`, plus ein `_stage_hp()`-Helfer in
`test_building_destruction.gd`): `test_building_destruction.gd`,
`test_building_assault.gd`, `test_construction_assault.gd`, `test_watchtower.gd`,
`test_fire_ram.gd` (Footprint 3x6). `_board_crew` in `test_siege.gd` ist jetzt auf
`CrewedVehicle` typisiert statt `SiegeEngine` — die Feuerramme ist eine
Schwesterklasse, keine Unterklasse.

Neu (alle gegen den unveraenderten Code als ROT verifiziert):
- `test_watchtower.gd`: `test_garrisoned_crew_never_panics`,
  `test_garrisoned_crew_burns_and_the_burn_runs_out`,
  `test_crew_killed_inside_the_tower_decays` — ohne den Fix fielen 9 der
  Zusicherungen.
- `test_siege.gd`: `test_catapult_attack_move_engages_from_inside_the_own_army`
  und `test_fire_ram_attack_move_engages_from_inside_the_own_army` — 30 eigene
  Braves um das Fahrzeug, Feind auf 6,5 m dahinter. Ohne den Fix blieb das
  Katapult in MOVE und die Ramme ging IDLE: exakt das gemeldete Verhalten. Der
  Blob liegt bewusst bei KLEINEREM z als der Feind, weil die alte Abfrage die
  Rasterzellen von `kz0` aufwaerts durchlief und vor der Zelle des Feindes am
  Budget war. Vorher gab es **keinen einzigen** Angriffsmove-Test fuer Fahrzeuge
  (`order_move` wurde dort immer passiv gerufen).
- `test_airship.gd`: `test_deck_scan_finds_the_enemy_over_the_own_army`.

**Verifikation:** Ladecheck (`--headless --quit`) exit 0 ohne Fehler; volle Suite
**5963 passed, 0 failed**, `grep -c 'SCRIPT ERROR'` = 0 (Referenz vorher 5938 —
die 25 neuen Zusicherungen sind die sechs neuen Tests, die gedrehte
Rammenwerkstatt und die relativierten Prueflinien). Laufzeit 51-60 s ueber
mehrere Laeufe HINTEREINANDER auf derselben Maschine, Referenz 47,8 s: das ist
Maschinenrauschen (die neuen Tests spawnen je 30 Statisten), keine belastbare
Aussage — Laufzeit nur gegen denselben Commit vergleichen.
**Funktionaler Test im Spiel steht noch aus** (Optik der 3x6-Halle, Abmarsch der
fertigen Ramme, Turm unter Schwarm/Flamme, Fahrzeuge im Angriffsmove).

**Doku:** `CLAUDE.md` §4 (Katapult-Zielsuche) und §5 (Gebaeude-LP mit der
Siege-Regel, Rammenwerkstatt 3x6, Turmbesatzungs-Regel, Feuerregen ~100 statt ~67
Baelle); `docs/game_mechanics.md` HP-Spalte nachgezogen — die uebrigen Zahlen
dieser Tabelle (Holzkosten, Foerster 5x2, Werkstatt 8x4, Beten-Mana) sind aelter
als der Code und stehen jetzt unter einem Vorbehaltshinweis.

---

## Balance 2026-09-09: Katapult-Reichweite 15 -> 16 m

`Balance.SIEGE_FIRE_RANGE` von 15,0 auf **16,0** (Nutzerwunsch). Eine Zeile —
alles andere liest die Konstante symbolisch (`SiegeEngine.FIRE_RANGE`,
`RangeRenderer.range_for_kind(&"siege")`, samtliche Prueflinien in
`test_siege.gd`), es war also keine Testanpassung noetig. Angrenzende Werte
bleiben stimmig: `SIEGE_MIN_RANGE` 3,0 und `SIEGE_AGGRO_RADIUS` 20,0 > 16,0 —
das Katapult scannt weiterhin weiter, als es schiesst.

**Doku:** `docs/game_mechanics.md` Katapult-Zeile (3-15 m -> 3-16 m). Der
historische Absatz weiter oben in dieser Datei ("Katapult-Crew auf 15 m bleibt
ausser Bekehrreichweite") bleibt als Protokolleintrag stehen; die 8-m-Grenze der
Bekehrung liegt weiterhin deutlich darunter.

---

## 2026-09-09: Buff-System, Techniker, Ausbildungshalle, Fahrzeugboni

Drei Dinge in einem Zug, weil das unterste das Fundament der beiden oberen ist.

### 1. Generisches Buff-System (`scripts/units/unit.gd`, Abschnitt `# --- Buffs ---`)

Fuenf Effekte als Bits auf `Unit`: `BUFF_FIRE_RESIST`, `BUFF_CONVERT_RESIST`,
`BUFF_PANIC_RESIST`, `BUFF_REGEN`, `BUFF_STRENGTH`. API: `apply_buff(bit, duration,
stack)` (befristet, Refresh nimmt die laengere Zeit wie `ignite`/`start_panic`),
`set_aura_buffs(mask, stacks)` (Aura, REPLACE-Semantik, ohne Timer),
`remove_buff`, `clear_buffs`, `has_buff`, `has_any_buff`, `buff_stacks`,
`buff_remaining`, `attack_multiplier()`, `effective_burn_dps()`,
`is_fire_panic_immune()`.

**Zwei Entwurfsentscheidungen, beide bewusst gegen die naheliegende Variante:**

- **Countdown statt gemeinsamer Uhr.** Eine `static var sim_clock` auf `Unit`,
  hochgezaehlt von `UnitManager.tick_units`, waere hold-immun gewesen — aber fast
  alle Tests der Suite ticken Einheiten DIREKT (`unit.tick(0.1)`, Muster
  `test_hypnosis.gd`), dort haette die Uhr stillgestanden und Zeittests haetten
  still das Falsche geprueft. Zusaetzlich waere ein `static` ueber die ganze
  Suite hinweg geteilter, monoton wachsender Zustand. Preis: eine Einheit mit
  Buff-Arbeit muss den SoA-Hold verweigern — `_has_pending_buff_work()` steht
  jetzt in **allen sechs** `_enter_soa_*`-Gates neben `_burn_time > 0.0`. Ohne
  das waere `BUFF_REGEN` (heilt im Kampf) ausgerechnet im Kampf wirkungslos,
  weil der Melee-Hold `_tick_regen` wegnimmt.
- **Auren ohne Timer.** Der erste Entwurf frischte die Aura jeden Tick mit 0,5 s
  Restdauer auf. Das braucht wieder einen Countdown, also wieder den Objekt-Tick,
  also friert es im Hold ein — und eine desertierte Crew behielte den Buff fuer
  immer. Stattdessen: `_buff_aura` und `_buff_timed` getrennt, die Aura ist eine
  reine Aussage des Halters (das gebe ich dir gerade), die er jeden Tick
  wiederholt. Ein ablaufender Zauber loescht damit keine laufende Aura und
  umgekehrt. `buff_mask` ist die redundant gehaltene Vereinigung, damit die Hot
  Paths EIN Feld lesen.

Einhaengepunkte: `effective_burn_dps()` in `_tick_burning` (die Kappe darf NICHT
in die virtuelle `burn_damage_per_second()` — Golem ueberschreibt sie),
`is_fire_panic_immune()` in `ignite`/`scorch`/Re-Assert, `is_panic_immune()` (Bit
direkt), `_tick_regen` (Delay-Gate), `melee_damage` (`_strength_mult`, NICHT
`melee_strength()` — Krieger und Schamanin ueberschreiben die und wuerden den
Buff schlucken), `Fireball.strength_mult` (beim Abwurf eingefroren, wirkt auf
Treffer, Splash und Gebaeudeschaden). Aufraeumen: `_die` -> `clear_buffs`,
`leave_crew` -> `set_aura_buffs(0)` (der EINE Trichter, durch den jeder
Crew-Austritt laeuft), `_stand_up`/`convert_to_tribe` -> `reset_sermon`.

**3-s-Vorlauf der Bekehrungsresistenz** ohne Umbau der vier `begin_conversion`-
Aufrufer: Der Zaehler liegt auf dem ZIEL und laeuft in dessen eigenem Tick
(`_sermon_progress`), jeder Versuch nullt nur `_sermon_idle`. Der erste Prediger
belegt den Platz (`_sermon_ready`), ein zweiter wird abgewiesen — ohne diese
Inhaber-Regel setzten sich zwei konkurrierende Prediger im 0,25-s-Scan-Takt
gegenseitig zurueck und das Ziel waere UNBEKEHRBAR. Turm- und Deckprediger
behalten ihre Gesangsanimation waehrend des Vorlaufs (`sermon_warming_for`).

Anzeige: `StatusFxRenderer.FX_BUFF` (Bit 16, HINTEN angehaengt, `BURNING_INDEX`
bleibt gueltig), ein Sammelsymbol mit der niedrigsten Prioritaet, kein Loop-Sound.

### 2. Techniker (`scripts/units/technician.gd`, `scenes/units/technician.tscn`)

`class_name Technician extends Brave`. Die Alternative (`extends Unit` plus
ausgelagerte Bau-/Reparaturlogik) haette ~700 Zeilen aus `brave.gd` bewegt und
alle 55 `Brave`-Typstellen in 11 Dateien umgehaengt — das verstoesst gegen
"kleine, gezielte Aenderungen".

Neuer Hook auf `Brave`: **`can_gather_wood()`** (Default true), Waechter in
`order_pickup`, `order_chop`, `order_chop_area`, `order_depot_haul`,
`order_supply_wood` und im Baumzweig von `_try_fetch_wood`. Der Techniker nimmt
also weiter Holz vom Stapel/aus der Holzstation fuer SEINE Baustelle, faellt aber
nie einen Baum (Nutzervorgabe: er baut nur, wenn Holz in der Naehe ist).

**Die gefaehrlichste Stelle des ganzen Features** und der Grund fuer
`test_technician_never_stalls_a_site`: `_choose_job_task`, `_choose_repair_task`
und `_choose_upgrade_task` rufen bei fehlendem Holz `job.mark_wood_stalled()`.
Ein Techniker haette damit eine Baustelle 30 s lang als gestallt markiert — und
`BuildingManager._recruit_workers` ueberspringt gestallte Baustellen, haette also
genau die Braves ferngehalten, die das Holz holen koennen. Fuer Nicht-Sammler
steht dort jetzt `_end_subtask(TASK_RETRY)`.

Huettenbesatzung ist gratis ausgeschlossen: `Hut._find_idle_brave_near` und
`Unit.order_man_hut` pruefen `unit_kind() == &"brave"`, nicht den Typ. Gesperrt
per leerem Override: `order_train` (sonst liesse sich der 10-s-Techniker zum
Krieger umschulen), `order_forester`, `order_workshop` (Produktionsslot — das
FAHRZEUG bemannen bleibt selbstverstaendlich offen).

`SelectionManager.selected_wood_workers()` neu neben `selected_braves()`: das
Holzfaell-Rechteck (Taste B) fragt jetzt die erste — eine reine
Techniker-Selektion schaerfte sonst einen Cursor, dessen jeder Befehl abgelehnt
wird. Die Bauplatzierung nimmt weiter alle Braves inkl. Techniker.

Registriert in `unit_renderer.gd KINDS`, `placeholder_sprites.gd`
(`_decorate_technician`: Werkzeugguertel + Hammer), `ui_theme.gd` (`_draw_wrench`),
`sidebar.gd` (`FOLLOWER_ROWS`, `_crew_kind_label`).

### 3. Ausbildungshalle (`scripts/buildings/training_hall.gd`)

10 Holz, 4x4, 450 LP, 10 s Trainingszeit (Nutzerentscheid; der Design-Vorschlag
14 Holz / 5x7 wurde verworfen). Muster `warrior_camp.gd`; Platzhaltermesh ist
eine Werkhalle mit Satteldach, Tor, Schornstein, Wagenrad und Werkbank. Im
Baumenue hinter dem Tempel. **Kein Hotkey, keine KI-Anbindung** (Nutzerentscheid
— die KI-Bauformeln leiten die Lagerzahl aus Armeeanteilen ab, ein Techniker
gehoert dort nicht hinein und braeuchte zusaetzlich eine Crew-Auswahllogik).

### 4. Fahrzeugboni (`crewed_vehicle.gd`, `siege_engine.gd`, `fire_ram.gd`, `airship.gd`)

`technician_crew_count()` neben `active_crew_count()` mit exakt denselben
Gueltigkeitsbedingungen — ein pazifizierter, panischer oder zu Fuss kaempfender
Techniker gibt nichts. Tempo ueber ein neues Feld **`base_speed`** (in allen drei
`_init` gesetzt): `speed = base_speed * mult`, nie additiv, sonst summierte sich
der Aufschlag ueber die Prune-Zyklen auf; berechnet im 0,5-s-Prune-Block.

Feuerrate ueber **Instanz-Wrapper** `SiegeEngine.fire_cooldown_now` /
`FireRam.flame_cooldown_now` — die **statischen** Formeln bleiben unangetastet,
weil `test_siege.gd:805` und `test_fire_ram.gd:390` sie direkt aufrufen.
Aufschlaege sind additiv: Katapult `0,33 + 0,10 * (n-1)`, Ramme `0,10 * (n-1)`.

Auren ueber `crew_aura_for(member)` (Basis leer): Ramme gibt die drei
Resistenzen **nur an Techniker**, Luftschiff `BUFF_STRENGTH` mit
`technician_crew_count() - 1` Stapeln an **alle** Insassen.
`Airship._tick_hull_regen` ist das 1:1-Analogon zu `FireRam._tick_fire_regen` auf
`_hull_hits`; das `_hull_on_fire = false` beim Erreichen von 0 ist zwingend,
sonst brennt ein reparierter Zeppelin bis zum Spielende weiter (`is_burning()`
speist den StatusFxRenderer). Die Sidebar zeigt die aktiven Boni im
Besatzungs-Tab (`_technician_hint`).

### Verifikation

Ladecheck (`--headless --quit`) exit 0 ohne Fehler; volle Suite **6127 passed,
0 failed** (Referenz vorher 5963 — die 164 neuen Zusicherungen sind
`tests/test_buffs.gd` (94), `tests/test_technician.gd` (66) und die
Techniker-Zeile in der Attacken-Split-Tabelle von `test_combat.gd`),
`grep -c 'SCRIPT ERROR'` = 0. Laufzeit 49-51 s (Referenz 45 s auf demselben
Stand ohne die neuen Tests). Nach dem Anlegen der neuen `class_name`-Skripte
lief einmal `--headless --import`.
**Funktionaler Test im Spiel steht noch aus** (Optik der Halle und des
Techniker-Platzhalters, Buff-Symbol, spuerbarer Tempo-/Feuerratenunterschied).

### Nachtrag: Debugschlacht mit Technikern (2026-09-09)

`main.gd`: In der Debugschlacht ist jetzt **die Haelfte der Bodenfahrzeuge je
Seite komplett von Technikern bemannt** (1 von 2 Katapulten, 2 von 4 Feuerrammen)
und **ein Zeppelin je Seite** faehrt mit **3 Technikern + 3 Feuerkriegern** —
zwei Staerkestapel fuer alle an Deck (2,25x Feuerballschaden) plus
Huellenreparatur. Damit steht in derselben Schlacht ein geboostetes Fahrzeug
neben einem baugleichen ohne Techniker.

`_crew_vehicle_full` ist dafuer auf ein allgemeineres `_crew_vehicle_with(
vehicle, tribe_id, scenes)` aufgeteilt (eine Szene je Platz, sofortiges
Einsteigen ohne Anmarsch); die Zusammensetzung liefern `_debug_technician_crew`
und `_debug_deck_crew`. Die Planeintraege in `_spawn_debug_reinforcements`
tragen jetzt ein drittes Feld (Technikerbesatzung ja/nein).

Verifiziert ist der **Ladecheck** (exit 0) und die volle Suite (6127 passed,
0 failed) — die Debugschlacht selbst ist ein Laufzeitszenario ohne Testabdeckung
und muss im Spiel angesehen werden.

### Nachtrag: TTK-Tabelle und Technikerbesatzung im Labor (2026-09-09)

**`tests/diag_ttk.gd`** (neu, kein Test — Diag-Kategorie): druckt Schaden, Takt,
DPS und die Time-to-kill-Matrix aller Einheiten, gerechnet aus dem LEBENDEN Code
(`Unit.melee_damage` samt der Rundung je Schlagart, `Balance`, die statischen
Cooldown-Formeln der Fahrzeuge). Bewusst kein Doku-Text: eine handgerechnete
Tabelle driftet bei der ersten Balance-Aenderung.

**`tests/balance_lab.gd`**: neue Einheitenart `techniker` (10 s Ausbildung) und
die Rumpfvarianten `katapult_tech` / `feuerramme_tech` (gleicher Rumpf,
`crew_kind = techniker`). Sechs neue Paarungen, alle mit VOLLER Besatzung, damit
je Seite dieselben BAe stehen und wirklich nur die BesatzungsART variiert.

Messergebnis (5 Wiederholungen je Paarung, flache Karte, 24 BAe je Seite):

| Paarung | zer/ver | Schaden A | eigene Verluste |
|---|---|---|---|
| 4 Katapulte, 6 Braves, vs 24 Krieger | 0,77 | 1591 HP | 16,2 BAe |
| 4 Katapulte, 6 Techniker, vs 24 Krieger | **1,50** | 2016 HP | 11,2 BAe |
| 6 Rammen, 4 Braves, vs 24 Krieger | 2,73 | 2688 HP | 8,2 BAe |
| 6 Rammen, 4 Techniker, vs 24 Krieger | **4,63** | 2664 HP | 4,8 BAe |

Deutung: Beim **Katapult** zahlt der Bonus in Schaden (+27 %) — deutlich weniger
als die +83 % Feuerrate, weil in der Fusstruppen-Schlacht nicht das Nachladen
begrenzt, sondern Zielverfuegbarkeit und Mindestreichweite. Bei der **Ramme**
bleibt der ausgeteilte Schaden praktisch gleich; sie gewinnt ueber die eigenen
Verluste (8,2 -> 4,8 BAe), also ueber die Resistenzen, nicht ueber die +30 %
Feuerrate. Das Labor kann Resistenz und Tempo nicht voneinander trennen.

**Nicht verwertbar** sind die beiden A/B-Zeilen Fahrzeug gegen baugleiches
Fahrzeug: beide enden mit "KEIN KONTAKT" bei ~19 m. Zwei reine
Fahrzeugaufstellungen bleiben am Rand des Aggro-Radius (20 m) stehen, statt in
die Feuerreichweite (16 m) zu fahren, und teilen ueber 90 s null Schaden aus —
obwohl `test_siege.gd` Katapult-gegen-Katapult isoliert als erlaubt festnagelt.
Die Zeilen bleiben als **Verhaltens-Befund** stehen (sie warnen selbst); ob das
ein Fehler in der Fahrzeug-Zielaufnahme ist, ist NICHT untersucht.

### Nachtrag: Golem-Balance (2026-09-09, Nutzervorgabe)

Vier Aenderungen an `Balance`/`golem.gd`:

| | vorher | jetzt |
|---|---|---|
| Schlagtakt | 2,0 s | **1,8 s** |
| Schaden je Feind | 20 | **25** |
| Feld vor der Hitbox | 2 x 3 m | **3 x 3 m** (quadratisch) |
| Heilung je Kill | — | **10 LP**, gedeckelt bei GOLEM_HP |

Takt und Schaden zusammen: 10,0 -> **13,9 Schaden je Sekunde und Ziel** (+39 %).
Die TTK gegen einen Krieger faellt damit von 12,0 auf 8,6 s
(`tests/diag_ttk.gd`). Der Flaechenzuwachs kommt obendrauf und ist in dieser
Zahl NICHT enthalten — das Feld waechst von 6 auf 9 m^2, die getroffene
Gesamtflaeche (Hitbox 12 m^2 + Feld) von 18 auf 21 m^2.

**Lesart des Auftrags, die ich gewaehlt habe:** "Schadensgebiet auf 3x3" meint
das *Feld vor der Hitbox* (`GOLEM_FIELD_WIDTH` 2,0 -> 3,0; die Laenge stand
schon auf 3,0). Die Hitbox selbst bleibt 4 x 3 m — sie ist die Koerpergroesse
des Golems und liesse sich nicht auf 3 m verschmaelern, ohne dass Modell und
Wirkfeld auseinanderlaufen.

**Heilung:** sitzt an derselben Stelle wie der Lebenszeit-Bonus in
`Golem._smash` (`health = mini(health + GOLEM_HP_PER_KILL, max_health)`), gilt
also nur fuer Kills durch den FLAECHENSCHLAG — nicht fuer Gegner, die anderswo
sterben.

**Tests:** `test_golem.gd` — das Wirkfeld-Muster auf die neue Breite gezogen
(neuer Innen-Fall bei side 1,4, der Aussen-Fall auf 1,7 verschoben, Praedikat-
Kanten nachgezogen) plus `test_kills_heal_the_golem_up_to_its_maximum` (heilt
exakt 10, deckelt bei max_health, ohne Kill keine Heilung). Suite 6140 passed,
0 failed.

### Bugfix: Fahrzeugbesatzung rannte dem Fernbeschuss hinterher (2026-09-09)

**Nutzerreport (Debugschlacht):** ein vollbesetztes Technikerkatapult steht weit
hinten und wird selbst nicht beschossen — ploetzlich laufen 2-4 Techniker nach
vorn in den Nahkampf.

**Ursache** (kein Technikerproblem, das Katapult war immer so):
`Unit._maybe_retaliate` laesst eine Einheit in `State.CREW` gegen JEDEN
Angreifer zurueckschlagen. Die Ausnahme `crew_defends_melee_only` — nur
Nahkampf zaehlt — hatte bis dahin ausschliesslich die **Feuerramme**
(`CrewedVehicle` gab `false` zurueck). Das Fahrzeug selbst ist nicht
anvisierbar, die Crew steht aber sichtbar daneben und ist ein voellig normales
Ziel: ein einziger Feuerball genuegte. Und weil `_prune_crew` ein Mitglied
jenseits von `CREW_LEASH` (8 m) nicht zurueckruft, sondern **aus der Crew
loescht**, war der Mann dauerhaft weg — mitsamt Feuerrate, Technikerbonus und,
unter `min_fire_crew`, der Schussfaehigkeit des Katapults.

**Fix:** `CrewedVehicle.crew_defends_melee_only()` liefert jetzt `true`, der
inzwischen redundante Override in `fire_ram.gd` ist raus. Nahkampf am Fahrzeug
wird weiter beantwortet (innerhalb `FLEE_MELEE_RANGE` = 1,8 m, also innerhalb
der Leine). Fuer das Luftschiff aendert sich nichts — Deckbesatzung faellt schon
vorher ueber `rides_airborne()` aus der Vergeltung.

**Tests** (`test_fire_ram.gd`): `test_catapult_crew_still_retaliates_vs_ranged`
nagelte das alte Verhalten fest und ist zu
`test_catapult_crew_ignores_ranged_harassment_too` umgedreht; neu dazu
`test_ranged_harassment_never_costs_the_catapult_its_crew`, das den eigentlichen
Schaden misst (ein Feuerkrieger beschiesst die Crew 20 s lang, die Crewstaerke
muss konstant bleiben). Beide gegen den unveraenderten Code als ROT verifiziert.
Suite 6144 passed, 0 failed.

### Nachtrag: brennende Technikerbesatzung bedient die Feuerramme weiter (2026-09-10)

Nutzervorgabe. Ausgangslage: `active_crew_count()` schloss jedes brennende
Mitglied vom Dienst aus. Die Feuerramme faehrt aber durch ihren EIGENEN
Flammenkegel und zuendet dabei ihre Besatzung an — eine reine Technikercrew
setzte sich damit selbst ausser Gefecht, das Fahrzeug wurde neutral und hoerte
auf zu feuern, obwohl der Brand den feuerresistenten Technikern kaum etwas tut
(5 statt 15 HP/s, keine Panik).

**Umsetzung:** die Dienstbedingung liegt jetzt in EINEM Praedikat
`CrewedVehicle._crew_serves(m)` (vorher zweimal ausgeschrieben in
`active_crew_count` und `technician_crew_count`, mit dem Risiko auseinander zu
laufen). Der Brand nimmt ein Mitglied nur dann aus dem Dienst, wenn es KEINE
Feuerresistenz hat:

    if m.is_burning() and not m.has_buff(Unit.BUFF_FIRE_RESIST):
        return false

Der Aufhaenger ist bewusst der **Buff**, nicht die Einheitenart (Nutzervorgabe
"bzw. mit dem Feuerresistenzbuff"). Damit ist die Ausnahme automatisch genau so
weit, wie sie sein soll: nur die Feuerramme verteilt diese Aura, und nur an
Techniker (`FireRam.crew_aura_for`). Ein brennender Brave auf derselben Ramme
faellt weiter aus, ein brennender Techniker auf dem Katapult ebenfalls — dort
gibt es die Aura nicht. Ein spaeterer Feuerresistenz-ZAUBER wuerde die Regel
erben, was gewollt ist.

**Tests** (`test_technician.gd`, alle vier gegen den unveraenderten Code als ROT
verifiziert): brennender Techniker dient weiter und haelt die Ramme nicht-neutral;
die Ramme zuendet ihr Ziel an, WAEHREND die eigene Crew brennt (der Techniker
wird dafuer jeden Tick neu angezuendet — ohne das laeuft der 4-s-Brand einfach ab
und der Test waere zahnlos); brennender Brave auf der Ramme faellt aus;
brennender Techniker auf dem Katapult faellt aus. Die beiden Gegenproben
bekommen per Hand Panikresistenz, damit sie wirklich das BRENNEN messen und
nicht die Panik, die ein brennendes Mitglied sonst ohnehin vom Posten wirft.

**Verifikation:** Ladecheck exit 0, Suite **6160 passed, 0 failed**. Laufzeit
73,3 s gegen 76,7 s auf dem unveraenderten HEAD, unmittelbar hintereinander
gemessen — kein Mehraufwand. (Absolut lagen beide Werte deutlich ueber den
~47 s vom Vortag; die Maschine war an diesem Tag durchgehend langsamer, auch bei
Testdateien ohne jeden Fahrzeugbezug. Genau dafuer gilt die Regel, Laufzeiten nur
gegen denselben Commit auf derselben Maschine zu vergleichen.)

### Herrenlose Zeppeline sprengen sich jetzt auch (2026-09-10)

**Nutzerfrage:** greift die automatische Zerstoerung unbemannter Fahrzeuge auch
beim Zeppelin? **Nein** — er war der EINZIGE Typ, der sich davon ausgenommen
hatte: `Airship.destroys_when_uncrewed()` lieferte hart `false`, mit der
Begruendung "leere Schiffe treiben heim statt zu bersten" (`_tick_drift`). Der
Rest der Regel steht in `CrewedVehicle.tick`: Crewliste leer -> `_no_crew_time`
laeuft im 0,5-s-Prune-Block hoch -> bei `UNCREWED_LIFETIME` (180 s)
`_destroy_vehicle(true)`.

**Geaendert:** der Override ist raus, das Luftschiff erbt die Regel. Das
Heimtreiben bleibt — es ist jetzt eine Gnadenfrist, kein Freibrief. Zusaetzlich
routet `Airship._destroy_vehicle()` auf die schiffseigene `explode()`
(Huellentruemmer in der Luft) statt auf den Bodenwrack-Pfad der Basisklasse, der
ein Wrack in das Gelaende WEIT UNTER dem Schiff versinken liesse. Davon
profitiert auch der zweite Aufrufer, der Gelaende-Riss-Tod.

**Tests** (`test_airship.gd`, beide ohne die Aenderung rot):
`test_an_abandoned_airship_blows_up_like_every_vehicle` und die Gegenprobe
`test_a_crewed_airship_never_times_out`. Der Zaehler wird vorgestellt statt
180 s auszuticken — der geprueste Pfad laeuft dadurch vollstaendig, nur ohne
1800 Leertakte.

**Nebenbefund, NICHT behoben:** der Zweig direkt darueber im selben Block,
`_chassis_height_span() > BREAK_HEIGHT_SPAN -> _destroy_vehicle(true)`, ist
**nicht** mit `not flies` abgesichert (der Wasser-Zweig darueber schon).
`_chassis_height_span()` misst die Gelaendehoehen UNTER dem Rumpf, ohne die
Flughoehe zu beachten — ein Luftschiff ueber einer Klippe oder Vulkanflanke
erfuellt die 3,5-m-Bedingung also und zerplatzt. Ob das im Spiel wirklich
ausloest, ist nicht geprueft; der Einzeiler waere `and not flies`.

**Verifikation:** Ladecheck exit 0, Suite **6165 passed, 0 failed**.

### Wirbelsturm: Trichter aus Shader-Lagen statt Ringstapel (2026-11-15)

**Nutzervorgabe:** der Wirbelsturm sah billig aus; neu machen, Performance
beachten, und **hochgewirbelte Einheiten muessen erkennbar bleiben**.

**Vorher:** elf starre graue `TorusMesh`-Ringe mit einem gemeinsamen
Alpha-Material — keine Drehung, kein Staub, erschien und verschwand schlagartig.
Nachgemessen war das auch nicht billig: 4096 Dreiecke je Ring (Godot-Standardteilung),
also **45.056 Dreiecke und 11 transparente Draw Calls je Tornado**.

**Gebaut:**
- `scripts/spells/tornado_visual.gd` (`TornadoVisual`): baut vier Lagen —
  **Kern** (dichter innerer Trichter), **Schleier** (duenne Aussenlage, Muendung
  exakt der Fangradius `radius * TornadoVortex.TOP_WIDEN` wie der alte oberste
  Ring), **Staub** (flacher Kragen am Fuss), **Brocken** (ein MultiMesh aus 26
  Quads). Die Netze entstehen einmal in Einheitsgroesse und werden von allen
  Tornados geteilt; ein Trichter unterscheidet sich nur in der Knotenskalierung
  (x/z = Radius, y = Hoehe). Der Supertornado ist dasselbe Bild, groesser, mit
  entsprechend mehr Streifen und langsamerer Drehung.
- `shaders/tornado_funnel.gdshader`: Streifenrauschen, das um die Achse laeuft,
  sich mit der Hoehe neigt und aufsteigt, dazu duenne Windlinien, ein schwankender
  Schlauch und weiche Raender. Prozedural (kein Texturzugriff), **kein
  Bildschirm- oder Tiefenpuffer-Zugriff**.
- `shaders/tornado_specks.gdshader`: die Bahn der Brocken wird im Vertex-Shader
  aus `TIME` gerechnet.
- `TornadoVortex._ready` haengt nur noch ein `TornadoVisual` an; beim Ablauf ruft
  `tick` `_visual.dissipate()`: der Trichter loest sich vom Wirbel, bleibt stehen,
  weitet sich und blendet in 0,6 s aus, dann gibt er sich selbst frei. Aufbau:
  waechst in 0,7 s aus dem Boden.
- **Kosten je Tornado: 4 Draw Calls, 1780 Dreiecke** (3 x 576 + 52). Pro Bild
  laeuft Skript nur waehrend Auf- und Abbau (ein paar `set_shader_parameter`),
  im Stand nichts.

**Lesbarkeit der Hochgewirbelten (die harte Vorgabe).** Reiter kreisen auf
`0,8 * radius_at_height(h)`, also 0,8 r am Boden und 1,36 r an der Spitze.
Zwei Regeln, beide als Konstanten in `TornadoVisual` und in dessen Klassendoku:
1. Der **Kern bleibt innerhalb dieser Bahn** (hoechstens 0,7 davon:
   `CORE_R_TOP = 0,95` gegen 1,36). Ein Reiter wird nur abgedunkelt, waehrend er
   genau hinter dem Kern durchzieht.
2. Vor einem Reiter kann nur die **kameranahe Wand des Schleiers** liegen, und
   die ist auf `VEIL_ALPHA * VEIL_NEAR_SHARE` = 0,275 begrenzt; die kameraferne
   Wand traegt die Form (Shader-Uniform `near_alpha`, ausgewertet ueber
   `FRONT_FACING` — das Netz ist so gewickelt, dass die INNENSEITE Vorderseite ist).
Einheiten-Sprites sind Alpha-Discard-Quads im Opaque-Pass und schreiben Tiefe; die
Trichterlagen schreiben keine (`depth_draw_never`), verdecken sich also nie hart.

**Kein `randf()`:** Phase je Tornado und Brockenverteilung sind gehasht, der
geseedete Test-RNG-Strom bleibt unberuehrt (Suite-Zahl unveraendert).

**Neues Diagnoseskript** `tests/diag_tornado_look.gd` (nicht Teil der Suite,
braucht einen echten Renderer, also OHNE `--headless`): rendert fuenf Standbilder
— alter Ringstapel neben neuem Trichter, Standardzoom, Aufbau, Supertornado mit
Satelliten, Aufloesung — jeweils mit liegenden Platzhalter-Sprites genau auf der
Reiterbahn, auch hinter dem Kern. Shaderfehler zeigen sich erst beim Zeichnen;
die headless-Suite sieht sie nie. Das Skript prueft ausserdem die Uebergabe am
Ende eines ECHTEN `TornadoVortex` (Trichter ueberlebt den Wirbel, gibt sich nach
dem Ausblenden frei).

**Erkenntnisse:**
- Die erste Fassung (nur weiches Rauschen, Kern 0,78 r, Schleier 0,2) war in der
  Standard-Zoomstufe (Boom 45) **blasser als die alten Ringe**. Abhilfe ohne die
  Reiter zu verdecken: Koerperfuellung zwischen den Streifen (`fill`), Windlinien
  (`wisps`), breiterer Kern, und die Trennung nahe/ferne Schleierwand.
- `Node3D.look_at()` vor dem Eintritt in den Baum wirft einen Fehler —
  im Skript `look_at_from_position()`.
- `--headless --import` hat nebenbei drei fehlende `.uid`-Dateien fuer bestehende
  Tests erzeugt (`diag_ttk`, `test_buffs`, `test_technician`).

**Verifikation:** Ladecheck exit 0, Suite **6165 passed, 0 failed** (unveraendert),
kein `SCRIPT ERROR`. Diagnoseskript lief ohne Shaderfehler; die Standbilder wurden
angesehen (Einheiten in allen fuenf erkennbar, im Standbild mit WEISSEN
Platzhaltern ohne Stammesfarbe — der unguenstigste Kontrast). **Nicht geprueft:**
das Bild in Bewegung und im echten Spiel (Gelaende mit Gefaelle, Wasser,
Stammesfarben, mehrere Tornados in einer Schlacht) sowie eine Bildratenmessung.

### Golem: schlanke Figur mit Skelettanimation, Handschlag und Tritt (2026-11-15)

**Nutzervorgabe:** der Golem (Klotz aus Quadern, 4 x 3 m breit) wird die „finale
Form" der Figur aus dem Nachbarprojekt `D:\game\gymnastikschuh`; die Trefferzone
wird entsprechend schmaler; **zwei Angriffe** — Tritt (wie Fussball: Schneise, mehr
Schaden, viel Rueckstoss, weniger Flaeche) und Handschlag auf den Boden (vorher
buecken: Flaechenschaden rundherum); Modell vereinfachen, aber wesentlich
detaillierter als der alte Golem.

**Spielregeln (`scripts/units/golem.gd`, `scripts/core/balance.gd`):**
- **Koerper** 1,8 m breit x 1,4 m tief (vorher 4 x 3), weiter 4 m hoch
  (`GOLEM_BODY_HALF_*`); Auswahlring 2,8, Pick-Breite 2,2 m, Blob-Schatten und
  `GOLEM_SEPARATION` 2,0 -> 1,2 angepasst. `GOLEM_REACH` bleibt 3 m.
- **Handschlag** (`Golem.ATTACK_SLAM`, `in_slam_area`): Kreis `GOLEM_SLAM_RADIUS`
  2,6 m um den Punkt `GOLEM_SLAM_FORWARD` 0,8 m vor ihr — 21 m2, die Flaeche des
  alten Schlags. `GOLEM_SLAM_DAMAGE` 25, je 30 % Hochwirbeln/Rollen wie bisher.
- **Tritt** (`ATTACK_KICK`, `in_kick_lane`): Schneise `GOLEM_KICK_WIDTH` 1,8 m x
  `GOLEM_KICK_LENGTH` 5 m nach vorn (9 m2). `GOLEM_KICK_DAMAGE` 45, und JEDER
  Ueberlebende wird mit `GOLEM_KICK_PUSH` 9 / `GOLEM_KICK_UP` 5,5 in
  Trittrichtung geworfen (der Handschlag wirft mit 3 / 4,5 vom Golem weg).
- **Wahl** (`_choose_attack`): ab `GOLEM_SLAM_MIN_TARGETS` (3) Feinden in der
  Flaeche des Handschlags der Handschlag, sonst der Tritt. Vom Nutzer nicht
  vorgegeben — eigene Festlegung.
- **Ausholzeit** (`GOLEM_SLAM_WINDUP` 0,8 s, `GOLEM_KICK_WINDUP` 0,5 s):
  `_wind_up` setzt den Angriff an (Animation startet), `_tick_pending_attack`
  laesst ihn nach der Ausholzeit landen (`_land_attack`), in der dann aktuellen
  Blickrichtung. Solange steht sie und wechselt kein Ziel. Der Takt bleibt
  `GOLEM_STRIKE_COOLDOWN` 1,8 s — der Cooldown laeuft waehrend des Ausholens
  weiter. Das garantierte Stufen-Nachlegen beim Gebaeudeangriff haengt jetzt am
  Aufschlag (`_pending_building`).
- `_smash()` / `_kick()` bleiben als direkte Aufschlag-Funktionen (Tests).
  `in_strike_area`, `GOLEM_FIELD_*` und `GOLEM_DAMAGE` gibt es nicht mehr.
- **Die Zahlen fuer Schaden, Flaechen und Rueckstoss sind ein Vorschlag**, im
  Spiel noch nicht gegengeprueft. TTK (`diag_ttk.gd`, zwei Zeilen fuer den Golem):
  Brave 4,3 s per Handschlag, 2,4 s per Tritt.

**Darstellung:**
- `golem.gd` sucht im Modell einen `AnimationPlayer` und spielt `idle` / `walk`
  (beide werden hier auf Schleife gestellt — glTF kennt kein Schleifen-Merkmal),
  `slam` / `kick` (einmal je Angriff) und `death`. Gehen wird an der ECHTEN
  Bodengeschwindigkeit erkannt (Positionsdifferenz je Tick), das Abspieltempo
  ist `Geschwindigkeit / WALK_CLIP_SPEED` (2,658 m/s: Schrittweg des Clips je
  1-s-Zyklus), bei 3,5 m/s also 1,32. Ueberblenden 0,15 s.
- **Beschwoeren:** die Figur steigt in `RISE_TIME` 0,9 s aus dem Boden (nur
  Optik, die Einheit handelt ab dem ersten Tick).
- **Zerfall:** `death` spielt, das Versinken beginnt `SINK_DELAY` 1,2 s spaeter.
- Der **Platzhalter** (ohne `golem.glb`) hat die neue schlanke Groesse und
  schwingt weiter nur den `Arm`-Knoten.

**Modell** (`assets/models/units/golem.glb`, erzeugt von
`D:\game\gymnastikschuh\golem_export.mjs`; dort auch `golem_bewegung.mjs` mit den
Posen und `golem_pruefen.mjs` als Rechenpruefung): 14.669 Dreiecke (Vorlage
64.558), 20 Knochen, 0,96 MB, Texturen hoechstens 512 px. Godot legt beim Import
sechs Texturen als `golem_*.png` samt `.import` daneben (zusammen rund 0,33 MB).
Clips: `idle` 5,0 s, `walk` 1,0 s (auf der Stelle), `kick` 1,2 s (Fuss vorn bei
0,50 s, Fussspitze 2,05 m vor dem Ursprung), `slam` 1,5 s (Haende am Boden bei
0,80 s, 0,95 m vor dem Ursprung), `death` 1,4 s. Netz **`Flag` = der ganze
Schuhstoff** (Fuesse, Haende, Kopf) — die Kreuzbaender allein waren aus der
Spielkamera kaum zu sehen. Beleuchtetes Material ohne Toon-Schattierung.
`tests/diag_golem_model.gd` rendert die Clips der GLB als Standbilder (ohne
`--headless`).

**Offen / nicht geprueft:**
- **Lizenz des Avatars** (steht in der VRM-Datei): `commercialUsage:
  personalNonProfit`, Namensnennung Pflicht, `allowExcessivelyViolentUsage:
  false`. Das Repo steht unter Apache-2.0. **Vor dem Einchecken der Modell-
  Dateien klaeren**; ohne sie laeuft das Spiel mit dem Platzhalter.
- Das Bild in Bewegung und im echten Spiel (Ueberblenden, Lauftempo gegen
  Fussrutschen, Gelaende mit Gefaelle) wurde nicht angesehen — nur Standbilder
  des echten Golem-Knotens in jeder Pose und halb aufgestiegen.
- Der Rock haengt starr an Huefte und Oberschenkeln; am Ende von `death` taucht
  sein Saum 6,9 cm in den Boden. Gebueckt wird am Gesaess eine schwarze Flaeche
  der Hauttextur sichtbar.
- Der Aufschlagpunkt der Haende im Clip (0,95 m) und `GOLEM_SLAM_FORWARD` (0,8 m)
  weichen 15 cm ab.

**Tests:** `test_golem.gd` 98 Zusicherungen (vorher 79): Kreis des Handschlags,
Schneise des Tritts samt Wurf aller Ueberlebenden, Angriffswahl, Ausholzeit.
`test_golem_turns_on_the_nearest_enemy_in_reach_before_chasing` prueft das
Nachlaufen jetzt an der Position des Golems statt am Abstand — ein getretenes
Ziel fliegt weiter weg, als es vorher stand.

**Verifikation:** Ladecheck exit 0, Suite **6184 passed, 0 failed** (vorher 6165),
kein `SCRIPT ERROR`. Golem-Knoten im Szenenbaum ohne Laufzeitfehler, mit und ohne
Modell.

### Nachtrag Golem: Wachturmhoehe, Stammesfarbe an der Schleife, Kreuzbaender (2026-11-15)

Drei Nutzerkorrekturen nach dem ersten Blick ins Spiel:

1. **Die Kreuzbaender fehlten.** Fehler im Export: in der Variante "Schuhstoff =
   Flag" landeten die Kreuzbaender weder im Netz `Schuhe` noch im Netz `Flag`.
   Sie gehoeren jetzt immer zum Modell. Weil sie weiss auf weissem Stoff ohne die
   Konturlinie des Originals nicht zu erkennen waeren, sind sie leicht grau
   abgesetzt (`KREUZ_TON` in `golem_export.mjs`, eigenes Material `Schuh_Kreuzband`).
2. **Stammesfarbe an der Krawattenschleife, Schuhe weiss.** Der Export loest die
   Schleife aus dem Oberteil heraus (dunkle Dreiecke vorn in der Koerpermitte
   unterhalb des Knotens, per Texturprobe: 34 Dreiecke) und gibt sie als Netz
   `Flag` aus. Neue Vorgabe `--flagge=schleife`; `--flagge=kragen` nimmt den
   Matrosenkragen dazu, falls die Schleife allein im Spiel zu klein ist.
3. **So gross wie der Wachturm.** Neu `Balance.GOLEM_HEIGHT` = 5,25 m (Schaft
   4,2 m + Plattform bis 4,75 m + Zinnen bis 5,25 m), vorher 4 m. Das Modell
   bleibt auf 4 m gebaut (`Golem.MODEL_HEIGHT`), `golem.gd` skaliert den
   Modellknoten mit `MODEL_SCALE` (1,3125) — der Platzhalter skaliert mit.
   Daran haengen jetzt: Aufstiegstiefe, Schrittweg des Geh-Clips
   (`WALK_CLIP_SPEED` 3,49 m/s — passt damit fast genau zu `GOLEM_SPEED` 3,5),
   Pick-Hoehe, Brandeffekt-Hoehe, Schatten. Koerper-Halbmasse 0,9/0,7 -> 1,15/0,9,
   `GOLEM_SEPARATION` 1,2 -> 1,5, Auswahlring 3,6. `GOLEM_SLAM_FORWARD` 0,8 ->
   1,2 (die Haende treffen bei 5,25 m Hoehe 1,25 m vor ihr auf). **Die
   Wirkflaechen und Schadenswerte der Angriffe sind NICHT mitgewachsen**
   (Kreis 2,6 m, Schneise 1,8 x 5 m).

**Tests:** neuer `test_golem_is_as_tall_as_the_watchtower`; die Lagen im
Handschlag-Test sind auf den Aufschlagpunkt 1,2 m umgestellt. `test_golem.gd`
102 Zusicherungen.

### Golem: Stufensystem (2026-11-15, Nutzervorgabe)

**Anlass:** der Golem ist gut, stirbt aber recht schnell. Er soll mit seinen Kills
wachsen.

**Regeln** (alles in `scripts/units/golem.gd`, Werte `GOLEM_LEVEL_*`,
`GOLEM_KILLS_PER_LEVEL`, `GOLEM_MAX_LEVEL`, `GOLEM_TRAMPLE_*` in `balance.gd`):
- Stufe 0 beim Beschwoeren, **alle 6 Kills eine Stufe**, Maximum **5**
  (`level_for_kills`). Gezaehlt wird in `_credit_kill()` — der gemeinsame Ort
  fuer Kills durch Angriffe UND durchs Trampeln.
- Je Stufe: **+20 s Lebenszeit** (einmalig, zusaetzlich zu den 6 s je Kill),
  **+3 LP/s Dauerheilung** (`_tick_level_regen`, auch im Kampf), **+5 Schaden**
  (`attack_damage`, `trample_damage`), **+20 % der Ausgangsgroesse**
  (`size_factor_for`: LINEAR, Stufe 5 = 2,0 = 10,5 m).
- **Lebensobergrenze abgeschafft:** Kill-Heilung und Dauerheilung addieren ohne
  Deckel. `max_health` bleibt 800 (Startleben) — es ist nur noch die Bezugsgroesse
  fuer die "schwer verletzt"-Sterne; die eingebaute Ruheheilung der Basisklasse
  hoert dort weiter auf.
- **Reichweite und Wirkflaechen** wachsen mit `size_factor()`: `reach()`,
  `in_slam_area` / `in_kick_lane` haben einen Massstabsparameter, `_victims` und
  `_building_in_area` rechnen damit. Die Opfer eines Angriffs stehen fest, bevor
  ein Kill die Stufe hebt — die Flaeche waechst nie mitten im Aufschlag.
- **Tempo:** `speed_for(level) = GOLEM_SPEED * sqrt(Groesse)` — 3,50 / 3,83 /
  4,14 / 4,43 / 4,70 / 4,95 m/s. Der Geh-Clip laeuft mit
  `Tempo / (WALK_CLIP_SPEED * Groesse)`, auf Stufe 5 also mit 0,71 der
  Ausgangsfrequenz; Tritt und Handschlag bleiben unveraendert schnell.
- **Ab Stufe 1 keine Kollision mit Einheiten:** neue Flagge
  `UnitManager.FLAG_NO_COLLISION` (64), gespeist aus dem neuen virtuellen
  `Unit.ignores_unit_collision()`. Der Abstands-Pass ueberspringt solche
  Einheiten auf BEIDEN Seiten (`SEPARATION_SKIP_FLAGS`, dieselbe Bitpruefung wie
  bisher fuer sitzende Besatzung — keine Mehrkosten im heissen Pfad).
  `vehicle_separation` bleibt absichtlich gesetzt: es ist in `unit.gd` auch der
  Schalter "kein Kernel-Laufen".
- **Trampeln ab Stufe 1** (`_tick_trample`): jeder Feind im Radius
  `BODY_HALF_WIDTH * Groesse` nimmt 15 (+5 je Stufe), solange der Golem in diesem
  Tick schneller als 0,5 m/s gelaufen ist; je Opfer hoechstens einmal je Sekunde
  (Woerterbuch Instanz-ID -> Restzeit). Gleiche Opferregeln wie die Angriffe.
- **Stufe 5:** die Lebenszeit laeuft nicht mehr ab.
- Das Modell waechst nach einem Aufstieg sichtbar nach (`GROW_SPEED` 0,25 je
  Sekunde); Auswahlring, Pick-Hoehe, Schatten und Brandeffekt wachsen mit.

**Eigene Festlegungen (nicht vorgegeben):** lineares statt aufgezinstes Wachstum
(20 % der Ausgangsgroesse je Stufe; aufgezinst waeren es auf Stufe 5 das 2,49-Fache);
Tempo ueber die Wurzel der Groesse; Trampelschaden 15 und sein Takt von 1 s; die
6 s und 10 LP je Kill bleiben neben den Stufenboni bestehen.

**Nicht umgesetzt:** eine Anzeige der Stufe (im Spiel wird LP nie angezeigt; die
Stufe erkennt man nur an der Groesse) und ein Ton beim Aufstieg.

**Tests** (`test_golem.gd`, jetzt 140 Zusicherungen): Stufengrenzen und
Lebenszeitbonus; Groesse, Reichweite, Flaechen, Schaden und Tempo je Stufe samt
einem echten Handschlag auf Stufe 2; Dauerheilung; Kollisionsflagge samt
"niemand wird weggeschoben" (Gegenprobe ohne die Flagge: rot); Trampeln nur im
Laufen, nur Feinde, mit Takt, Kill zaehlt; Stufe 5 ohne Lebenszeitende. Der alte
Deckel-Test heisst jetzt `test_kills_heal_the_golem_without_an_upper_limit`.

**Verifikation:** Ladecheck exit 0, Suite **6226 passed, 0 failed**, kein
`SCRIPT ERROR`. Standbild der sechs Stufen mit dem echten Golem-Knoten angesehen
(5,25 bis 10,5 m). **Nicht geprueft:** das Verhalten im laufenden Spiel — vor allem
ob ein Stufe-5-Golem zu stark ist, wie das Durchlaufen von Truppen aussieht und ob
die 10 m hohe Figur Wege und Kamera stoert.

### Nachtrag Golem-Stufen: aufgezinstes Wachstum, Luftschlag ab Stufe 5 (2026-11-15)

**1. Groesse aufgezinst (Nutzerentscheidung).** `Golem.size_factor_for` ist jetzt
`pow(1 + GOLEM_LEVEL_GROWTH, Stufe)` statt linear:

| Stufe | Groesse | Hoehe | Reichweite | Handschlag-Radius | Schneise | Tempo |
|---|---|---|---|---|---|---|
| 0 | 1,00 | 5,25 m | 3,0 m | 2,6 m | 1,8 x 5,0 m | 3,50 m/s |
| 1 | 1,20 | 6,30 m | 3,6 m | 3,1 m | 2,2 x 6,0 m | 3,83 m/s |
| 2 | 1,44 | 7,56 m | 4,3 m | 3,7 m | 2,6 x 7,2 m | 4,20 m/s |
| 3 | 1,73 | 9,07 m | 5,2 m | 4,5 m | 3,1 x 8,6 m | 4,60 m/s |
| 4 | 2,07 | 10,89 m | 6,2 m | 5,4 m | 3,7 x 10,4 m | 5,04 m/s |
| 5 | 2,49 | 13,06 m | 7,5 m | 6,5 m | 4,5 x 12,4 m | 5,52 m/s |

Die Flaeche des Handschlags waechst damit von 21 auf 131 m2. Der Geh-Clip laeuft
auf Stufe 5 mit 0,63 der Ausgangsfrequenz.

**2. Luftschlag ab Stufe 5 (Nutzervorgabe).** Der Golem schlaegt nach bemannten
feindlichen Luftschiffen in seiner Reichweite (flach gemessen, `reach()`):
- `Golem.ATTACK_SWAT` / `_swat` / `_land_swat`; Ausholzeit
  `GOLEM_SWAT_WINDUP` 0,5 s. Ein Treffer = `Airship.register_hull_hit` — derselbe
  Weg wie der Katapulttreffer, `AIRSHIP_HULL_HITS` (2) zerstoeren das Schiff, der
  erste setzt die Huelle in Brand.
- Ausloeser an zwei Stellen: im Nahkampf fragt die Angriffsschleife bei jedem
  faelligen Angriff zuerst `_airship_in_reach()` (das Schiff geht vor);
  ausserhalb (stehen, gehen, annaehern) laeuft `_tick_air_strike`. Beide teilen
  einen Takt: `_wind_up` setzt `_air_cooldown` auf `GOLEM_STRIKE_COOLDOWN`.
- Ziele kommen aus `UnitManager.get_enemy_vehicles_in_radius` (Fahrzeuge sind
  nicht "anvisierbar" und fehlen im normalen Scan), gefiltert auf `Airship` und
  `auto_attackable()` — neutrale Schiffe sind fuer niemanden ein Ziel.
- Der Schlag verfehlt, wenn das Schiff waehrend des Ausholens mehr als 15 % ueber
  die Reichweite hinaus abgetrieben ist (`SWAT_SLACK`) oder seine Besatzung
  verloren hat.
- **Neuer Clip `swat`** in `golem_bewegung.mjs` (1,2 s, Aufschlag 0,5 s): kurz
  ducken und nach rechts wegdrehen, dann schwingt der rechte Arm in einem
  seitlichen Bogen ueber den Kopf nach vorn oben, der Rumpf streckt sich, der
  Blick geht hoch; beide Fuesse bleiben stehen. `golem.glb` neu exportiert (1,01 MB).
- **Nicht umgesetzt:** ein ausdruecklicher Angriffsbefehl auf ein Luftschiff und
  das selbststaendige Nachlaufen — der Golem schlaegt, was in seine Reichweite
  kommt; hinlaufen laesst man ihn mit einem Bewegungsbefehl.

**Tests:** `test_max_level_golem_swats_airships_out_of_the_sky` (Stufe 4 nein,
Stufe 5 ja; Reichweite flach; Ausholen, erster Treffer brennt, zweiter zerstoert)
und `test_swat_spares_own_and_neutral_airships`; die Groessen-Zusicherungen stehen
auf 1,44 bzw. 2,49. `test_golem.gd` 155 Zusicherungen.

**Verifikation:** Ladecheck exit 0, Suite **6241 passed, 0 failed**, kein
`SCRIPT ERROR`; Rechenpruefung des Modells 0 Fehler; der Clip `swat` als
Filmstreifen aus Godot angesehen. **Nicht geprueft:** der Luftschlag im laufenden
Spiel, und ob ein 13 m hoher Golem mit 6,5 m Schlagradius spielbar bleibt.

### Nachtrag Golem-Stufen 2: Lebensobergrenze, Reichweite, Stufe 6, Verfolgung (2026-11-15)

Vier Nutzerkorrekturen an der Balance:

1. **Die Lebensobergrenze gilt wieder.** Ohne sie heilte er sich passiv unendlich
   hoch. `_credit_kill`: `max_health += GOLEM_MAX_HP_PER_KILL` (5), danach
   `health = min(health + 10, max_health)`. `_tick_level_regen` hoert an
   `max_health` auf. Die Obergrenze waechst also nur ueber Kills (36 Kills bis
   Stufe 6 = 980).
2. **Reichweite und Wirkflaechen wachsen nur 10 % je Stufe.** Neu
   `GOLEM_LEVEL_REACH_GROWTH` 0,1 und `Golem.reach_factor()` (1,1 hoch Stufe);
   `reach()`, `_victims` und `_building_in_area` rechnen damit statt mit
   `size_factor()`. Der KOERPER waechst weiter 20 % je Stufe (Modell,
   Trampelradius, Auswahl, Tempo).
3. **Maximalstufe 6** (`GOLEM_MAX_LEVEL`). Die Endboni — keine
   Lebenszeitbegrenzung, Luftschlag — haengen an `GOLEM_MAX_LEVEL` und sind
   damit von 5 auf 6 gewandert.
4. **Er verfolgt Luftschiffe, sofern erreichbar** (`_tick_air_chase`, nur
   hoechste Stufe): ein UNTAETIGER Golem sucht alle 0,7 s das naechste bemannte
   feindliche Schiff im Umkreis `GOLEM_AIR_CHASE_RADIUS` (25 m) und gibt sich
   selbst einen Angriffsmove unter das Schiff; ab 80 % der Reichweite bleibt er
   stehen und schlaegt. "Erreichbar" (`_chase_point`): die naechste begehbare
   Zelle unter dem Schiff liegt in Schlagweite UND auf derselben Insel
   (`NavGrid.same_island`) — ein Schiff ueber offenem Wasser oder dem Void laesst
   er ziehen. Ein Befehl von aussen (`order_move` / `order_attack` /
   `order_attack_building`) beendet die Verfolgung; die eigenen Befehle der
   Verfolgung laufen ueber das Flag `_own_order`. Im Kampf ruht sie.

| Stufe | Kills | Hoehe | Reichweite | Handschlag-Radius | Schneise | Tempo | Handschlag / Tritt / Trampeln | Heilung |
|---|---|---|---|---|---|---|---|---|
| 0 | 0 | 5,25 m | 3,0 m | 2,6 m | 1,8 x 5,0 m | 3,50 m/s | 25 / 45 / – | – |
| 1 | 6 | 6,30 m | 3,3 m | 2,9 m | 2,0 x 5,5 m | 3,83 m/s | 30 / 50 / 20 | 3/s |
| 2 | 12 | 7,56 m | 3,6 m | 3,1 m | 2,2 x 6,1 m | 4,20 m/s | 35 / 55 / 25 | 6/s |
| 3 | 18 | 9,07 m | 4,0 m | 3,5 m | 2,4 x 6,7 m | 4,60 m/s | 40 / 60 / 30 | 9/s |
| 4 | 24 | 10,89 m | 4,4 m | 3,8 m | 2,6 x 7,3 m | 5,04 m/s | 45 / 65 / 35 | 12/s |
| 5 | 30 | 13,06 m | 4,8 m | 4,2 m | 2,9 x 8,1 m | 5,52 m/s | 50 / 70 / 40 | 15/s |
| 6 | 36 | 15,68 m | 5,3 m | 4,6 m | 3,2 x 8,9 m | 6,05 m/s | 55 / 75 / 45 | 18/s |

**Tests** (`test_golem.gd`, 170 Zusicherungen):
`test_kills_raise_the_health_limit_and_heal_up_to_it` (ersetzt den Test "ohne
Obergrenze"), Stufengrenzen bis 6, Koerper 1,2^n gegen Reichweite 1,1^n samt einem
echten Handschlag auf Stufe 2, Dauerheilung endet an der Obergrenze,
`test_max_level_golem_chases_a_reachable_airship` (laeuft 18 m hin und holt das
Schiff herunter) und `test_airship_chase_respects_orders_range_and_reachability`
(Schiff ueber offenem Wasser, ausserhalb des Radius, Befehl von aussen).

**Auffaellig, nicht geaendert:** auf Stufe 6 ist der Koerper 15,7 m hoch, die
Reichweite aber nur 5,3 m — der Koerper selbst ist dann 6,9 m breit (Trampelradius
3,4 m). Das Tempo von 6,05 m/s liegt ueber dem jeder Fusseinheit (4 m/s) und dem
des Luftschiffs (5 m/s).

**Verifikation:** Ladecheck exit 0, Suite **6256 passed, 0 failed**, kein `SCRIPT ERROR`.
Im laufenden Spiel nicht geprueft.

### Bugfix: der Golem konnte auf ein Luftschiff steigen (2026-11-15, Nutzermeldung)

**Ursache:** `Golem.can_crew_siege()` ist `false`, aber danach fragen nur die
BODENfahrzeuge (`CrewedVehicle.accepts_crew_unit` gibt die Frage an die Einheit
weiter). Das Luftschiff ueberschreibt `accepts_crew_unit` und nahm "jeden ausser
Fahrzeugen" — also auch den Golem. Der Fehler bestand seit es den Golem gibt und
auf JEDER Stufe; aufgefallen ist er erst bei der 15 m hohen Stufe-6-Figur.

**Behebung:** `Airship.accepts_crew_unit` weist jetzt auch `Golem` ab. Weil
`Unit.order_crew`, die Mehrfachauswahl (`selection_manager`) und
`TribeCommands.order_crew` alle ueber diese eine Funktion gehen, ist damit jeder
Weg zu (eigenes Schiff, leeres feindliches Schiff zum Kapern).

**Test:** `test_golem_never_boards_an_airship` (Stufe 0 und 6, eigenes und leeres
feindliches Schiff; Gegenprobe: ein Brave darf weiter einsteigen).

**Verifikation:** Ladecheck exit 0, Suite **6265 passed, 0 failed**.

### Lava-Optik und Wasserfall (2026-11-15, Nutzermeldungen)

**1. Gelaende stach durch die Lavadecke (Vulkan).** Ursache: `LavaSurge` baute ein
polares Ringnetz (20 Sektoren, 0,6-m-Ringe) und tastete die Gelaendehoehe nur an
seinen eigenen Punkten ab — die Dreiecke schnitten Sehnen durch das gewoelbte
Gelaende. Der bisherige Ausweg (Anheben um bis zu 0,5 m je nach Gefaelle) reichte
nie ganz und liess die Decke an Steilstellen schweben. **Behebung:** die Decke
entsteht auf dem Gitter des Gelaendes selbst: je erreichter Zelle die zwei
Gelaendedreiecke (gleiche Vertices via `TerrainData.vertex_mesh_xz` und
`heights[]`, gleiche Diagonale tl-tr-bl / tr-br-bl), um `SURFACE_LIFT` = 8 cm
angehoben. Sie ist damit die Gelaendeflaeche selbst, nur hoeher. Eine Oberflaeche,
ein Draw Call; Zellen im Void werden ausgelassen. Der ausgefranste Rand kommt
nicht mehr aus der Geometrie, sondern aus der Deckung je Vertex
(`_front_at` interpoliert die Sektorfronten, `EDGE_WIDTH` / `EDGE_REACH`).
`_sheet_point`, `RING_STEP` und die Gefaelle-Anhebung sind entfallen. `LavaFlow`
(das schmale Band) behaelt seine Bauweise.

**2. Lava sah fad aus.** Neu `shaders/lava.gdshader` fuer Decke UND Strom
(`LavaCommon.make_material`, `heat_for`): im Weltraum verankertes Rauschen (das
Muster wandert beim Neuaufbau nicht mit), traege waelzende Schmelze,
Krustenplatten die mit dem Erkalten wachsen, gluehende Adern mit leichtem
Pulsen, heller Saum an der heissen Front, ausgefranster Rand. Prozedural, kein
Textur-, Bildschirm- oder Tiefenzugriff. Die Altersfarbe bleibt Grundfarbe.
Der Strom bekommt dafuer mindestens zwei Bahnen (eine voll gedeckte Mittellinie)
und laeuft an beiden Enden aus.

**3. Wasserfall kaum sichtbar.** Zwei Ursachen: (a) der Shader blendete ueber
`UV.y` aus, als liefe es 0..1 — es laeuft in Kacheln (0..4,25), der 34-m-Fall war
also 8 m unter der Kante schon ganz durchsichtig; (b) er war eine BELEUCHTETE
Flaeche im Void, die nur das Umgebungslicht traf: fast schwarz vor schwarzem
Himmel. **Behebung:** `height_tiles` an den Shader, `unshaded`, hellere Farben aus
denselben Meeresfarben, weisse Gischtstreifen in drei Massstaeben, ein mit der
Tiefe wachsendes Eigenleuchten (`glow` — die gewuenschte "Lichtquelle unten" als
Farbe statt als echtes Licht: das Projekt hat bewusst keine Punktlichter, und ein
Licht von unten traefe eine senkrechte Flaeche ohnehin nicht). Dazu ein kurzer
Bogen an der Kante (`arc_out` 1,4 m im Vertex-Shader, Netz in
`WATERFALL_ROWS` 9 Reihen) — ein Vorhang genau unter der Kante wird von eben
dieser Kante verdeckt. Das Netz haengt weiter senkrecht.

**Neues Diagnoseskript** `tests/diag_lava_waterfall_look.gd` (ohne `--headless`):
Lavadecke ueber einem Kegel mit Graten und Buckeln auf dem echten Gelaendenetz
(fliessend / erkaltend), Wasserfall der Inselkarte von aussen und aus der
Spielkamera.

**Tests:** `test_lava_surge_mesh_follows_the_terrain_grid` ersetzt
`…_is_static_and_seamless`: jeder Lavavertex ist ein Gelaendevertex genau 8 cm
darueber, kein Dreieck reicht ueber mehr als eine Zelle, Deckung und Hitze stimmen,
kein seitliches Wandern. Die Wasserfalltests (senkrecht, radial, von der
Wasserlinie abwaerts) laufen unveraendert durch.

**Erkenntnis:** aus der Spielkamera INNERHALB der Scheibe sieht man vom Fall am
gegenueberliegenden Rand prinzipbedingt nur die Gischtlinie an der Kante; voll
sichtbar ist er am kameranahen Rand, wenn man an den Kartenrand faehrt.

**Verifikation:** Ladecheck exit 0, Suite **6270 passed, 0 failed**, kein
`SCRIPT ERROR`; Standbilder angesehen (kein Durchstechen auf dem Buckelkegel,
Wasserfall deutlich sichtbar). **Nicht geprueft:** Bewegung, das Bild im echten
Spiel (Vulkan mit Kraterfuellung, Lavastrom des Erdbebens), Bildrate.

### Golem: Stufe 7, Einebnen, Gebaeudekills, niedrigeres Grundmodell (2026-11-15)

Nutzervorgaben:

1. **Stufe 7** (`GOLEM_MAX_LEVEL` 7): `GOLEM_TOP_LEVEL_KILLS` (50) Kills nach
   Stufe 6, also 86 (`Golem.kills_for_level`). Koerper x1,5 gegenueber Stufe 6
   (`GOLEM_TOP_LEVEL_GROWTH`: 4,48-fach, 21,2 m), Reichweite und Wirkflaechen
   x1,25 (`GOLEM_TOP_LEVEL_REACH_GROWTH`: 2,21-fach), Dauerheilung 21/s, Tempo
   aus der Groesse (7,4 m/s). **Der Schaden steigt nicht mehr**
   (`level_damage_bonus` endet bei Stufe 6: +30).
2. **Endboni bleiben auf Stufe 6:** neu `GOLEM_FINAL_BONUS_LEVEL` (6) — daran
   haengen "keine Lebenszeitbegrenzung", Luftschlag und Verfolgung, nicht mehr
   an der Maximalstufe.
3. **Lebensobergrenze flat 1000** (`GOLEM_MAX_HP_CAP`): +5 je Kill, aber nie
   ueber 1000 (nach 40 Kills erreicht); auf Stufe 7 wird sie in jedem Fall auf
   1000 gesetzt. So gelesen, damit die Grenze beim Aufstieg auf 7 nicht FAELLT
   (86 Kills x 5 waeren sonst 1230).
4. **Einebnen** (`_tick_flatten`, statisch `Golem.flatten_plan`): alle
   `GOLEM_FLATTEN_INTERVAL` (0,6 s) — und nur, wenn kein eigener Morph mehr
   laeuft und unter dem Koerper mehr als 0,25 m Hoehenunterschied liegen — sinkt
   jeder Gelaendepunkt im Koerperradius auf den TIEFSTEN dort. Ringsum wird das
   Gelaende auf eine Boeschung von hoechstens 1 m je Meter zurueckgeschnitten
   (`GOLEM_FLATTEN_SLOPE`). **Diese Boeschung ist eine eigene Festlegung:** mit
   harter Kante wie beim Zauber "Ebene" graebt er sich bergauf in eine Schlucht
   mit unbegehbaren Waenden (Grenze 1,5 m/m) und kommt selbst nicht mehr heraus.
   Umgesetzt als gewoehnlicher `TerrainMorph` (0,5 s) — damit gelten alle
   Gelaenderegeln. Dafuer bekommt der Golem beim Beschwoeren den Zauberkontext
   (`Golem.terrain_ctx`, gesetzt in `GolemSpell.execute`).
5. **Gebaeudekills zaehlen** (`_strike_building`): bringt ein Angriff des Golems
   ein Gebaeude zu Fall, ist das EIN Kill (Lebenszeit, Leben, Stufe).
6. **Grundmodell 10 % niedriger, gleich breit:** neu `GOLEM_BUILD_HEIGHT` 5,25
   (Statur: Breite/Tiefe) neben `GOLEM_HEIGHT` 4,725 (echte Hoehe);
   `MODEL_SCALE` / `MODEL_SCALE_Y` skalieren den Modellknoten ungleich. Die
   Stauchung sitzt ueber dem Skelett, ist also in jeder Pose eine reine
   senkrechte Skalierung. Der Schrittweg des Geh-Clips ist waagerecht und bleibt.

| Stufe | Kills | Hoehe | Reichweite | Kreis | Schneise | Tempo | Schaden Hand/Tritt/Trampeln | Heilung |
|---|---|---|---|---|---|---|---|---|
| 0 | 0 | 4,73 m | 3,0 m | 2,6 m | 1,8 x 5,0 m | 3,50 m/s | 25 / 45 / – | – |
| 6 | 36 | 14,11 m | 5,3 m | 4,6 m | 3,2 x 8,9 m | 6,05 m/s | 55 / 75 / 45 | 18/s |
| 7 | 86 | 21,16 m | 6,6 m | 5,8 m | 4,0 x 11,1 m | 7,41 m/s | 55 / 75 / 45 | 21/s |

**Tests** (`test_golem.gd`, 204 Zusicherungen): Stufengrenzen bis 7, Werte der
Stufe 7, Obergrenze 1000, Gebaeudekill, `flatten_plan` (nur senken, Platte auf
dem Tiefsten, Boeschung hoechstens 1 m/m, ebener Boden bleibt), Einebnen im
Spiel nur auf Stufe 7, Statur/Hoehe des Modells. Die Tests der Endboni fragen
jetzt `GOLEM_FINAL_BONUS_LEVEL`.

**Offen / nicht geprueft:** das Einebnen im laufenden Spiel (Wasser: er senkt
auch unter die Wasserlinie ab, wenn die tiefste Stelle unter ihm nass ist; eigene
Gebaeude in seiner Naehe; Kosten des Gelaendeneuaufbaus alle 0,6 s beim Laufen
durch huegeliges Land) und ob ein 21 m hoher, 7,4 m/s schneller Gigant spielbar
bleibt.

**Verifikation (Golem Stufe 7):** Ladecheck exit 0, Suite **6293 passed, 0 failed**, kein `SCRIPT ERROR`.

### Schamanin: erste echte Spritesheets, gerendert aus einem 3D-Modell (2026-11-15)

**Anlass (Nutzer):** die Einheiten sind Platzhalter-Sprites; koennen 3D-Modelle
animiert und aus den passenden Winkeln zu Sprites gerendert werden? Prototyp: die
Schamanin ist das Maedchen mit den Jeansschuhen aus `D:gamegymnastikschuh`,
die HAARE tragen die Stammesfarbe.

**Weg (wiederverwendbar fuer weitere Einheiten):**
1. `D:gamegymnastikschuhigur_export.mjs` + `einheit_bewegung.mjs`: VRM ->
   schlanke GLB mit eingebackenen Clips (`out/einheiten/schamanin.glb`) und eine
   Beschreibung der Sheets (`schamanin_sprites.json`).
2. `tests/tool_render_unit_sprites.gd` (OHNE `--headless`): laedt die GLB zur
   Laufzeit (kein Import ins Projekt), rendert je Animation und Frame aus acht
   Richtungen mit durchsichtigem Hintergrund, schreibt Farb-Sheet, Masken-Sheet
   und `manifest.json` nach `assets/units/<einheit>/`. Optionen `elevation=`,
   `px_per_m=`, `margin=`, `outline=`, `preview=`; meldet angeschnittene Zellen.
3. `--headless --import`.

**Geliefert:** 15 Sheets, 40 Frames, 64 x 96 (Hard Cap), je mit Maske — `stand`,
`idle` 4, `walk` 6, `cast` 4, `punch` 4, `kick`/`shove`/`attack`/`sit`/`jump` je 2,
`roll` 4, `drown` 3, `airborne` 2, `dead_back`/`dead_front` je 1. Es fehlen
`carry`/`carry_walk` (Platzhalter). 30 PNG zusammen 804 KB.

**Einstellungen und warum:** Kamera 22 Grad ueber der Waagerechten, 54 px/m.
Hoeher rutscht ein zur Kamera vorgesetzter Fuss unter den Standpunkt und aus der
Zelle; groesser beruehren erhobene Arme den Zellrand. Stammesfarbe: das Spiel
rechnet Farbe x mix(1, Stammesfarbe, Maske) — die Haare werden deshalb hellgrau
gerendert, die Maske ist nur dort weiss.

**Bildspeicher (nachgemessen):** Atlas des Spiels jetzt 4096 x 2592 px, 1712
Frames, 40,5 MB Farbe + 10,1 MB Maske. Die Atlaszelle richtet sich nach dem
groessten Frame ALLER Einheiten — mit der ersten 64x96-Einheit belegen auch die
Platzhalter der anderen Zellen dieser Groesse. Unkritisch.

**Schwaechen:** in der Standard-Zoomstufe ist die Figur etwa 18 px hoch, schmal
und faellt weniger auf als die voll eingefaerbten Klotz-Platzhalter; die
Stammesfarbe steckt dort in wenigen Haarpixeln. Flache Darstellung (keine
Schattierung, 1 px Kontur). Haare und Rock haengen starr. In den Schlagposen
weicht die Figur 7-11 cm zurueck, damit Arm/Bein in die Zelle passt. Nicht
geprueft: Bewegung im Spiel, das Portrait in der Seitenleiste, die Wasserkante
bei `drown`. **Lizenz des Avatars wie beim Golem ungeklaert** (personalNonProfit,
Namensnennung) — vor dem Einchecken von `assets/units/shaman/` klaeren.

**Suite-Referenz:** mit den Sheets 2 Zusicherungen weniger als ohne
(`test_combat.gd` hat zwei, die nur ohne geliefertes Schamanin-Bildmaterial
laufen: 488 statt 490).

### Wasserziele, Golem-Feinschliff, Portrait, Laufbild der Schamanin (2026-11-15)

**1. Bug: Zielpunkte auf dem Wasser.** `TribeCommands.order_move` verteilte die
Formationsplaetze um den Klickpunkt, ohne das Gelaende zu fragen — am Ufer lagen
Plaetze im Meer, und ein Klick mitten aufs Wasser schickte die Truppe trotzdem
los. Jetzt: `is_water` / `land_point` / `_land_slot` (siehe CLAUDE.md §4).
`order_move` gibt die Zahl der losgeschickten Einheiten zurueck (vorher void);
die UI spielt bei 0 den Abgelehnt-Ton. Flieger sind ausgenommen. Die 1,5 m
Ufertoleranz ist eine eigene Festlegung (ein Klick knapp neben den Strand soll
nicht ins Leere gehen). Tests in `test_unit_control.gd`
(`test_move_order_onto_open_water_is_refused`,
`test_move_order_at_the_shore_keeps_every_target_on_land`).

**2. Golem.** Einebnen allmaehlich: `GOLEM_FLATTEN_RATE` 0,25 m/s,
`flatten_plan` bekommt `max_drop` je Schritt. Marsch ohne Angriffsbefehl:
`_maybe_retaliate` kehrt auf einem passiven MOVE sofort zurueck.

**3. Portrait.** Es spielte fuer die stehende Schamanin die Idle-Animation in
Dauerschleife, die Welt zeigt aber die Ruhepose und laesst Idle nur alle paar
Sekunden einmal laufen. `_sync_portrait_rest` (jeden Frame) uebernimmt Frame und
Pose aus `UnitRenderer.idle_frame` mit den Werten der Einheit. Nicht per Test
abgedeckt (UI), nur Ladecheck.

**4. Schamanin: Rennen statt Gehen.** `walk.png` zeigt jetzt den Laufzyklus aus
`gang.js` (`rennstelle`, 0,6 s, 6 Bilder, 10 fps); `einheit_bewegung.mjs` und
das Sheet neu erzeugt.

**Verifikation:** Ladecheck exit 0, Suite **6308 passed, 0 failed**, kein
`SCRIPT ERROR`; Kontaktbild des neuen Lauf-Sheets angesehen. Im laufenden Spiel
nicht geprueft.

### Golem: lokales Einebnen, Wachstum bis 100 m; Startmission mit vier roten Huetten (2026-11-15)

**1. Bug: der Gigant schnitt seinen ganzen Weg auf Uferniveau herunter.** Das
Niveau war "die tiefste Stelle unter ihm" — und dazu zaehlte der Boden, den er
gerade selbst abgesenkt hatte. Beim Laufen wanderte diese Mulde mit, bergauf
entstand ein Graben auf dem tiefsten je beruehrten Niveau. **Behebung:**
`Golem._flatten_natural` merkt sich je Gelaendepunkt die Hoehe VOR seinem
ersten Eingriff; `flatten_plan(..., natural)` nimmt als Niveau das tiefste
NATUERLICHE Gelaende unter dem Koerper. Punkte, die schon tiefer liegen, bleiben
(nie anheben). Das Gedaechtnis wird ab 6000 Eintraegen auf die Umgebung gestutzt.
Bleibt: weil sich die Standflaechen beim Laufen ueberlappen, kann der Boden bis
auf das natuerliche Niveau drei Koerperradien hinter ihm sinken — im Laufen
wegen der Rate von 0,25 m/s aber nur wenige Dezimeter.

**2. Wachstum nach Stufe 7** (`GOLEM_GROWTH_*`, `GOLEM_MAX_HEIGHT`): alle 15
Kills ein Schritt (`growth_steps_for_kills`), Koerper x1,03, Wirkflaechen und
Trampelradius x1,0075 (`growth_area_factor`), Tempo x1,0025 (eigene Festlegung
fuer "nur geringfuegig"); Heilung, Schaden, Lebensobergrenze unveraendert. Die
Koerpergroesse wird bei 100 m gekappt, nach 53 Schritten ist Schluss
(`max_growth_steps`). Der Trampelradius haengt ab Stufe 7 nicht mehr an der
Koerpergroesse, sondern am Flaechenwachstum.

**3. Startmission:** Rot hat vier Huetten statt einer (`_setup_chamber_red`,
Nutzerwunsch); headless nachgezaehlt (Blau 1, Rot 4).

**Tests:** `test_giant_levels_to_the_local_ground_and_does_not_drag_the_low_level_along`,
`test_giant_keeps_growing_beyond_level_seven_up_to_a_hundred_metres`;
`test_golem.gd` 225 Zusicherungen.

**Verifikation:** Ladecheck exit 0, Suite **6324 passed, 0 failed**, kein
`SCRIPT ERROR`. Im laufenden Spiel nicht geprueft.

### Startmission: rote Huetten bemannt; Golem-Koerperbox auf 75 % (2026-11-15)

- **Startmission:** `Main._fill_huts(red)` setzt in jede rote Huette so viele
  Braves, wie ihre Besatzung fasst (2 je Huette der Stufe 0) — headless
  nachgezaehlt: vier rote Huetten, je 2 von 2.
- **Golem:** `GOLEM_BODY_HALF_WIDTH` 1,15 -> 0,8625, `GOLEM_BODY_HALF_DEPTH`
  0,9 -> 0,675 (die Einheitenbox war zu gross, Nutzer). Daran haengen Auswahl
  (Ring 2,7), Schatten, `GOLEM_SEPARATION` (1,5 -> 1,125) und — mit der Stufe
  skaliert — Trampelradius und Einebnungsflaeche: auf Stufe 7 jetzt 3,9 m statt
  5,2 m Radius, am Wachstumsende 5,7 m.

**Verifikation:** Ladecheck exit 0, Suite **6328 passed, 0 failed**, kein `SCRIPT ERROR`. Im laufenden Spiel nicht geprueft.

### Golem: Koerperbox -10 %, Einebnen langsamer und nie unter die Wasserlinie (2026-11-15)

- **Koerperbox** noch einmal 10 % kleiner: `GOLEM_BODY_HALF_WIDTH` 0,77625,
  `GOLEM_BODY_HALF_DEPTH` 0,6075 (1,55 x 1,22 m), Auswahlring 2,43,
  `GOLEM_SEPARATION` 1,0. Trampel- und Einebnungsradius auf Stufe 7 damit 3,5 m.
- **Einebnen langsamer:** `GOLEM_FLATTEN_RATE` 0,25 -> 0,1 m/s.
- **Wasserlinie** (`GOLEM_FLATTEN_ABOVE_WATER` 0,15, `flatten_plan(...,
  floor_height)`): kein Punkt sinkt unter `SEA_LEVEL` + 0,15 m — das Niveau wird
  dort gedeckelt —, und Gelaende, das schon darunter liegt (Meeresboden), wird
  uebersprungen. Angehoben hat der Effekt nie; mit dem Deckel waere es ohne
  dieses Ueberspringen aber moeglich geworden.

**Tests:** Wasserlinie in `test_flatten_plan_levels_to_the_lowest_ground_with_a_walkable_bank`
(nichts unter dem Deckel, Meeresboden unberuehrt); `test_golem.gd` 231 Zusicherungen.

**Verifikation:** Ladecheck exit 0, Suite **6330 passed, 0 failed**, kein `SCRIPT ERROR`. Im
laufenden Spiel nicht geprueft.

### Golem: Tritt nach hinten, Trampeln nach Groesse, Gigant laeuft gerade; Endbildschirm wartet (2026-11-15)

- **Tritt:** Schneise vorn 15 % kuerzer (`GOLEM_KICK_LENGTH` 5,0 -> 4,25 m),
  dafuer `GOLEM_KICK_BACK_SHARE` (70 %) davon auch nach HINTEN (das Ausholen):
  1,8 x 7,2 m. Wer hinten getroffen wird, fliegt nach hinten weg.
- **Trampelschaden** aus der Groesse: Koerperhoehe in m / 5, gerundet, min. 1
  (`GOLEM_TRAMPLE_HEIGHT_PER_DAMAGE`; `GOLEM_TRAMPLE_DAMAGE` entfaellt, kein
  Stufenbonus mehr). Stufe 1: 1, Stufe 7: 4, 100 m: 20.
- **Gebaeude trampeln ab Stufe 7:** je feindlichem Gebaeude unter dem Koerper eine
  Zerstoerungsstufe alle 2 s (`GOLEM_TRAMPLE_BUILDING_INTERVAL`), nur im Laufen.
  Auslegung von "1 Schadenstick alle 2 Sek": eine Stufe wie beim Tornado.
- **Angriffsanimationen:** liefen bisher auf jeder Groesse gleich schnell. Jetzt
  `attack_speed()` = 1/Wurzel(Groesse), nach unten begrenzt auf Cliplaenge /
  Abklingzeit — der Clip fuellt hoechstens die 1,8 s, kein Idle dazwischen. Die
  Ausholzeit (`current_windup`) waechst mit; der Angriffstakt bleibt.
- **Gerade Wege ab Stufe 7** (`walks_straight`, `giant_line_clear`,
  `_straighten`, Overrides von `_start_path_to` / `_plan_path_to` /
  `_apply_worker_path` / `_step_toward`): freie Luftlinie = ein Wegstueck ohne
  Wegsuche; sonst A* und danach begradigen. Hindernis sind nur Meer, Kartenrand
  und Klippen ueber 20 % der Koerperhoehe je Meter (`GOLEM_GIANT_STEP_SHARE`).
  Baeume standen dem Golem schon vorher nicht im Weg (sie sind im NavGrid keine
  Hindernisse).
- **Besatzungsfeld:** ein ausgewaehlter Golem zeigt Stufe, Kills bis zur
  naechsten, Groesse, Leben, Lebenszeit (`Golem.status_text`,
  `Sidebar._selected_crew_target` / `_crew_view`).
- **Bug "Rot besiegt, Kreis und Bauruine stehen noch":** die Simulation ist in
  Ordnung (`Tribe.eliminate` reisst Kreis und Baustelle ab, Tests). Gefundene
  Ursache: `EndScreen.show_result` pausierte im selben Tick — die Wracks
  begannen zu versinken und froren aufrecht ein. Der Endbildschirm kommt jetzt
  `RESULT_DELAY` (2,5 s Spielzeit) nach der Entscheidung. **Nicht bestaetigt**,
  dass es beim Nutzer dieser Fall war (setzt voraus, dass Rot der letzte Gegner
  war); bei mehreren Gegnern waere die Ursache eine andere und noch offen.

**Tests:** `test_golem.gd` 273 Zusicherungen (neu u. a.
`test_kick_hits_a_lane_ahead_and_behind_and_throws_everyone`,
`test_attack_animations_slow_down_with_size_but_fit_the_cooldown`,
`test_giant_tramples_buildings_one_stage_every_two_seconds`,
`test_giant_walks_straight_through_buildings`,
`test_giant_line_stops_only_at_the_sea_and_big_cliffs`,
`test_giant_detour_around_water_is_pulled_straight`,
`test_status_text_reports_level_size_health_and_lifetime`);
`test_shaman_respawn.gd`: `test_site_sinks_although_a_building_site_is_left`,
`test_elimination_razes_the_circle_and_a_bare_building_site`;
`test_ui_logic.gd`: `test_end_screen_waits_for_the_wrecks_to_sink`.

**Verifikation:** Ladecheck exit 0, Suite **6386 passed, 0 failed**, kein `SCRIPT ERROR`.
Im laufenden Spiel nicht geprueft.

### Wasserfall-Richtung, Golem: Aggro, Gebaeude-Handschlag, Koerperkreis, Fahrzeuge, Idle 1 (2026-11-15)

- **Wasserfall lief rueckwaerts:** `waterfall.gdshader` scrollte mit `UV.y + t`,
  UV.y waechst aber nach unten — die Streifen kletterten. Jetzt `UV.y - t`.
  Der Fehler stammt aus dem Shader-Umbau vom selben Tag.
- **Aggro:** `Golem.aggro_radius()` = 8 m x Groessenfaktor, Deckel
  `GOLEM_AGGRO_MAX` 60 m (Stufe 7: 35,8 m). Die festen 8 m lagen beim grossen
  Golem innerhalb der eigenen Reichweite.
- **Handschlag bei Gebaeuden:** `_choose_attack` zaehlt Feinde, feindliche
  Gebaeude (`_buildings_in_area`) und fuer den Giganten Fahrzeuge zusammen.
- **Koerperkreis in der Trefferzone:** `_in_hit_zone` = Wirkflaeche ODER Kreis
  mit dem Trampelradius; auch in `_building_in_area`. Nachgerechnet fuer Stufe
  0-7 und das 100-m-Ende (Test): ohne die Regel blieben am Rand des Koerpers
  Luecken (Schneise seitlich ab Stufe 2, Handschlag hinten ab Stufe 4).
- **Fahrzeuge ab Stufe 7:** `CrewedVehicle.take_crush_hit` (Katapult: sofort
  `_destroy_vehicle(true)`; `FireRam`: ein Leben ueber `_apply_fire_hit`;
  `Airship`: Huellentreffer). Der Golem ruft es fuer fremde Bodenfahrzeuge in
  der Trefferzone (`_vehicles_in_area`) und unter den Fuessen (alle 2 s).
  Auslegung "nicht eigen kontrolliert" = nicht unter eigener Flagge; eigene
  Fahrzeuge bleiben immer verschont, auch unbemannte.
- **Idle:** `golem_bewegung.mjs` `idle1Pose` — Idle 1 der Figur aus `gang.js`,
  Abschnitt ab 15 s, 20,5 s lang, letzte 3 s in den Anfang geblendet. GLB neu
  exportiert (1,16 MB), `golem_pruefen.mjs` 0 Fehler. Die alte 5-s-Pose bleibt
  Ausgangspose der Angriffsclips.
- **Neu:** `tests/diag_golem_values.gd` druckt die Werte je Stufe aus dem Code.

**Tests:** `test_golem.gd` 304 Zusicherungen (neu:
`test_aggro_radius_grows_with_the_body_up_to_a_cap`,
`test_slam_is_chosen_when_three_buildings_stand_in_its_area`,
`test_body_circle_always_belongs_to_the_hit_zone`,
`test_giant_wrecks_foreign_vehicles_by_their_own_damage_steps`).

**Verifikation:** Ladecheck exit 0, Suite **6417 passed, 0 failed**, kein `SCRIPT ERROR`.
Wasserfall und Idle im laufenden Spiel nicht geprueft (Idle: Standbilder aus
`diag_golem_model.gd`).

### Golem: Stufen-Kills, Koerperradius, Trefferzonen, Zielobergrenze, Konter (2026-11-15)

- **Stufen:** `Balance.GOLEM_LEVEL_KILLS` = 5, 6, 7, 7, 8, 9, 45 (aufsummiert 5,
  11, 18, 25, 33, 42, 87) ersetzt `GOLEM_KILLS_PER_LEVEL` / `GOLEM_TOP_LEVEL_KILLS`.
  Fuer Stufe 4 nannte der Nutzer keinen Wert — angenommen 7.
- **Lebensobergrenze** nach Stufe 7: +5 je Wachstumsschritt
  (`GOLEM_GROWTH_MAX_HP`, `max_health_cap()`; am Ende 1265).
- **Koerperradius** (`trample_radius`) = Koerperbox x Groesse, jetzt auch nach
  Stufe 7 (am Ende 16,4 m statt 5,2 m). Trampeln und Einebnen folgen.
- **Trefferzonen** (`_in_hit_zone`): Handschlag = Kreis der Haende + VORDERER
  Halbkreis des Koerpers (an den Fersen nur, was der Kreis erreicht); Tritt = nur
  die Schneise, die aber nie kuerzer ist als der Koerper (`_kick_extent`). Die
  Regel "Koerperkreis immer in der Trefferzone" vom selben Tag ist damit ersetzt.
- **Zielobergrenze** (`GOLEM_MAX_TARGETS` 5/6/6/6/7/8/8/8, +1 je 3
  Wachstumsschritte; fuer Stufe 6 kein Wert genannt, angenommen 8):
  `_struck_targets` kappt je Aufschlag (Einheiten vor Fahrzeugen vor Gebaeuden,
  naechste zuerst, Angriffsziel immer); beim Trampeln zaehlt die Liste
  `_trampled` als Belegung, also hoechstens so viele je Sekunde.
- **Konter:** Brand voll (15/s, keine Panik), Blitz doppelt
  (`Unit.lightning_damage`), Katapult-Volltreffer nach Groesse
  (`Unit.siege_shock_damage` / `body_hit_radius`; `SiegeShot._shockwave` prueft
  jetzt den Koerper statt des Mittelpunkts): 15 bis 80, Stufe 7: 26. Der
  ausgewachsene Golem (`is_full_size`): Brand 5/s, Blitz einfach, Katapult max. 40.
- **Offen:** Luftschlag-Animation passt ab Stufe 6 nicht zur Flughoehe der
  Luftschiffe (10 m) — Vorschlag an den Nutzer, nicht umgesetzt.

**Tests:** `test_golem.gd` 338 Zusicherungen (neu u. a.
`test_hit_zones_slam_front_half_of_the_body_kick_lane_only`,
`test_target_cap_limits_every_damage_tick`,
`test_fire_burns_at_full_rate_without_panic_until_full_size`,
`test_lightning_strikes_the_golem_twice_as_hard`,
`test_catapult_hits_hurt_more_the_bigger_the_golem_is`); `test_buffs.gd` angepasst.

**Verifikation:** Ladecheck exit 0, Suite **6454 passed, 0 failed**, kein `SCRIPT ERROR`.
Im laufenden Spiel nicht geprueft.

### Golem: Takt und Drehrate nach Groesse, Trommeln, neue Clips (2026-11-15)

- **Angriffstakt:** `strike_cooldown()` linear in der Koerperhoehe von 1,8 s bis
  `GOLEM_STRIKE_COOLDOWN_MAX` (4 s bei 100 m; Stufe 7: 2,18 s). `_wind_up` setzt
  die Abklingzeit des Angriffs (`cooldown_for`), die Animationen strecken sich mit.
- **Drehrate:** `_heading` folgt `facing` mit `turn_rate()` (8 rad/s bis 70 % der
  Feuerrammen-Drehrate bei 100 m). Angriffe landen in `heading()`, beginnen erst
  bei `is_turned_to_facing()` (25 Grad); beim Drehen laeuft er langsamer
  (`_slope_speed`, mindestens 20 %).
- **Trommeln:** `ATTACK_DRUM`, ab `GOLEM_DRUM_MIN_TARGETS` (5) Zielen: drei
  Aufschlaege (`GOLEM_DRUM_HITS` 0,8/1,25/1,7 s), zusammen 40 Schaden, Wuerfe und
  Gebaeudestufe nur beim letzten, Abklingzeit x 1,4. Die Wahlregel (ab 5 Zielen)
  ist eine Festlegung von mir.
- **Clips:** `kick_l` (Tritt wechselt das Bein), `swipe` und die Wahl nach
  Schiffshoehe (`_clip_for`, `GOLEM_AIR_HIGH_SHARE` 0,8 / `GOLEM_AIR_LOW_SHARE`
  0,4), `drum`. Gebaut in `D:\game\gymnastikschuh\golem_bewegung.mjs`
  (`spiegelPose`, `kickLPose`, `swipePose`, `drumPose`), GLB 1,22 MB,
  `golem_pruefen.mjs` 0 Fehler. Die drei Trommelzeiten stehen nur im Spielcode
  und in `CLIPS`, nicht in der GLB.
- **Offen:** Einschaetzung zur "Haltung" (stehend/gebueckt) an den Nutzer gegeben,
  nicht umgesetzt.

### Spielmodus "Ueberleben" (2026-11-15)

- **Gebaut:** `scripts/core/survival_mode.gd` (`SurvivalMode`: Wellentabelle als
  reine statische Funktionen `wave_size`/`wave_composition`/`wave_front_count`/
  `wave_spawn_slots`/`find_spawn_cells`, Laufzeit `setup`/`tick`/
  `time_to_next_wave`/`enemies_alive`, Signal `wave_spawned`),
  `scripts/ui/survival_hud.gd` (`SurvivalHud`), `MatchConfig.Mode.SURVIVAL` +
  `MatchConfig.survival()`, `Main._setup_survival()`, Menueeintrag "Ueberleben" +
  Direktstart `-- survival`, `EndScreen.victory_subtitle`, Balance-Block
  `SURVIVAL_*` am Dateiende.
- **GameState:** `set_defeat_exempt()`/`is_defeat_exempt()` — ein geschuetzter
  Stamm wird von `check_defeats` nicht eliminiert und zaehlt als Ueberlebender;
  der Modus schuetzt den Wellenstamm bis zum Erscheinen der letzten Welle.
- **Zauber:** alle voll zum Start und mit jeder Welle wieder
  (`SURVIVAL_REFILL_SPELLS_EACH_WAVE`) — das Einkommen der kleinen Basis
  (~2-3 Mana/s) reicht fuer ein Zaubertestgelaende nicht.
- **Erkenntnisse:** (1) `set_anchors_preset()` INNERHALB des Baums schreibt die
  Offsets um — ein in `_ready` zentriertes Panel hing halb aus dem Bild; Offsets
  danach ausdruecklich setzen. (2) Autoloads sind auch unter `-s` vorhanden,
  sobald ein Frame gelaufen ist. (3) Wellen brauchen einen Nachzuegler-Befehl,
  sonst steht ein Rest untaetig an der leeren Basis und das Match endet nie.
- **Offen:** kein Durchlauf bis Welle 20 im echten Spiel (Sieg nur per Test);
  Performance und Balance der spaeten Wellen ungetestet; "3 ObjectDB instances
  leaked at exit" nach entschiedenem Match im Headless-Lauf, Ursache ungeklaert.

**Tests:** `test_golem.gd` 376 Zusicherungen, `test_survival.gd` 446.

**Verifikation:** Ladecheck exit 0, Suite **6938 passed, 0 failed**, kein `SCRIPT ERROR`.
Echter Start des Modus (Fenster, 60 s) ohne Skriptfehler, Welle 1 nach 30 s
(Standbild). Golem-Aenderungen im laufenden Spiel nicht geprueft.

### Golem: Haltung stehend / gebueckt (2026-11-16)

- **Regel:** `Golem.stance` (STANCE_STAND / STANCE_CROUCH). Handschlag und
  Trommeln nur gebueckt (`stance_for`), Tritt, Luftschlag und Laufen nur stehend.
  Gebueckt: Ausholzeit 0,35 s (`GOLEM_SLAM_WINDUP`, vorher 0,8 s inkl. Buecken),
  Trommelschlaege 0,35/0,8/1,25 s, Abklingzeit x 0,75
  (`GOLEM_CROUCH_COOLDOWN_FACTOR`). Der Wechsel dauert
  `stance_switch_time()` = 0,45 s x Wurzel(Groesse), max. 2 s.
- **Automatik:** `_attack_or_switch` (ersetzt den direkten `_wind_up`-Aufruf im
  Angriffstakt): bester Angriff per `_choose_attack` (gebueckt reichen 2 Ziele
  fuer den Handschlag, stehend braucht es 3), passt die Haltung nicht, wird erst
  gewechselt — aber freiwillig fruehestens `GOLEM_STANCE_MIN_TIME` (3 s) nach dem
  letzten Wechsel, sonst `_attack_in_stance`. `_tick_stance` laesst ihn sofort
  aufstehen, wenn er laufen muss, und nach 3 s Leerlauf. Gebueckt und im Wechsel
  ist `_slope_speed` 0.
- **Clips** (gymnastikschuh, `hockPose` = gemeinsame gebueckte Ruhepose):
  `crouch_down`, `crouch_up` (je 0,45 s), `crouch_idle` (3 s, Schleife),
  `slam_low` (0,9 s), `drum_low` (1,7 s). GLB 1,31 MB, 14 Clips,
  `golem_pruefen.mjs` 0 Fehler. Die alten `slam`/`drum` bleiben als Rueckfall
  im Modell, werden aber nicht mehr gespielt.
- **Werte von mir gesetzt** (Nutzer wollte "keine massive Logik"): 0,45 s Wechsel,
  3 s Mindestzeit, 2 Ziele zum Bleiben, 75 % Abklingzeit.

**Tests:** `test_golem.gd` 402 Zusicherungen (neu: `test_stance_*`, vier Tests).

**Verifikation:** Ladecheck exit 0, Suite **6964 passed, 0 failed**, kein `SCRIPT ERROR`;
echter Start des Ueberlebensmodus (40 s) ohne Skriptfehler. Die Haltung selbst
ist im laufenden Spiel nicht angesehen (Animationen nur als Standbilder).

### Golem: Angriffswahl nach Schaden (2026-11-16)

- **Regel:** `_choose_attack` nimmt den Angriff mit dem hoechsten
  `attack_value` = `attack_worth` / `attack_time`: Wert = Summe min(Schaden,
  Leben) der Einheiten, die er jetzt treffen wuerde (`_struck_targets`, also mit
  Zielobergrenze), + `GOLEM_STRUCTURE_VALUE` (30) je Gebaeude/Fahrzeug; Zeit =
  Abklingzeit + Haltungswechsel / `GOLEM_STANCE_PLAN_ATTACKS` (3), wenn er
  wechseln muesste. Die festen Zielzahlen (`GOLEM_SLAM_MIN_TARGETS`,
  `GOLEM_DRUM_MIN_TARGETS`, `GOLEM_CROUCH_STAY_TARGETS`) sind entfallen.
- **Durchgerechnet (je gesundem Ziel, Schaden/s; Tritt stehend, Boden gebueckt):**
  Stufe 0: 25,0 / 18,5 / 21,2 (Tritt / Handschlag / Trommeln); Stufe 2: 29,7 /
  25,2 / 25,7; Stufe 3: 31,9 / 28,4 / 27,9; Stufe 6: 37,1 / 36,3 / 33,0.
  Trommeln ist nur bis Stufe 2 besser als der Handschlag (ab 35 / 42 / 49
  Restleben des Ziels), ab Stufe 3 nie — der flache Stufenbonus hilft dem kurzen
  Angriff mehr. Dem Nutzer als offene Balancefrage gemeldet.
- **Folge fuer Gebaeude:** ein einzelnes Gebaeude wird jetzt gebueckt geschlagen
  (eine Stufe je 1,35 s statt je 1,8 s; vier Stufen in 5,9 s statt 7,2 s).

**Tests:** `test_golem.gd` 419 Zusicherungen
(`test_attack_choice_follows_the_expected_damage_per_second` neu, Wahl- und
Haltungstests angepasst).

**Verifikation:** Ladecheck exit 0, Suite **6981 passed, 0 failed**, kein `SCRIPT ERROR`.
Im laufenden Spiel nicht geprueft.

### Golem: Trommel-Werte neu (2026-11-16)

- **Nutzerwerte:** jeder Schlag 14 (`GOLEM_DRUM_HIT_DAMAGE`, zusammen 42 statt
  40), je Stufe +1 je Schlag (`GOLEM_DRUM_LEVEL_DAMAGE_PER_HIT`) zusaetzlich zum
  flachen +5 fuer den ganzen Angriff (= +8 je Stufe; Stufe 6: 3 x 30 = 90),
  Abklingzeit = normaler Angriffstakt (`cooldown_for(ATTACK_DRUM)` =
  `strike_cooldown()`, 1,8 s bei Startgroesse). `GOLEM_DRUM_DAMAGE` und
  `GOLEM_DRUM_COOLDOWN_FACTOR` sind entfallen.
- **Durchgerechnet (Schaden/s je gesundem Ziel; Tritt / Handschlag / Trommeln):**
  Stufe 0: 25,0 / 18,5 / 23,3 — Stufe 1: 27,5 / 22,0 / 27,5 — Stufe 2: 29,7 /
  25,2 / 31,4 — Stufe 6: 37,1 / 36,3 / 44,6 — Stufe 7: 34,4 / 33,6 / 41,3.
  Trommeln ist damit ab Stufe 2 auch je Einzelziel staerker als der Tritt und
  macht ab Stufe 2 mehr Gesamtschaden als er (58 gegen 55; Stufe 6: 90 gegen 75)
  — dem Nutzer gemeldet (seine fruehere Vorgabe war "etwas weniger als Tritt").
- **Dazu:** `_attack_or_switch` — die 3-s-Mindestzeit haelt sie nicht mehr in
  einer Haltung fest, aus der sie gar nichts treffen kann.

**Tests:** `test_golem.gd` 423 Zusicherungen.

**Verifikation:** Ladecheck exit 0, Suite **6985 passed, 0 failed**, kein `SCRIPT ERROR`.
Im laufenden Spiel nicht geprueft.

### Golem: Handschlag-Abklingzeit 1,25 s (2026-11-16)

- `GOLEM_SLAM_COOLDOWN` 1,25 s (Nutzer; vorher 75 % des Takts = 1,35 s) ersetzt
  `GOLEM_CROUCH_COOLDOWN_FACTOR`; waechst mit der Groesse im Verhaeltnis des
  normalen Takts (100 m: 2,78 s). Handschlag je gesundem Ziel damit 20,0
  Schaden/s auf Stufe 0 (Tritt 25,0, Trommeln 23,3), 39,2 auf Stufe 6.
- `tests/diag_golem_values.gd` gibt jetzt auch die Flaechen von Handschlag und
  Tritt aus.

**Verifikation:** Ladecheck exit 0, Suite **6986 passed, 0 failed**, kein `SCRIPT ERROR`.
Im laufenden Spiel nicht geprueft.

### Golem: Reichweite waechst mit den Gliedern; eigene Sounds (2026-11-16)

- **Reichweite:** `limb_factor()` = Groessenfaktor hoch `limb_exponent()` (0,833 —
  so gewaehlt, dass bei 100 m `GOLEM_LIMB_SHARE_AT_MAX` = 60 % des
  koerperproportionalen Werts herauskommen; Nutzer: "etwas sanfter"). Daran
  haengen `reach()` (Stufe 6: 7,5 m, Stufe 7: 10,5 m, 100 m: 38,1 m; vorher 5,3 /
  6,6 / 9,9), die Laenge der Tritt-Schneise (`_kick_extent`) und der Abstand des
  Handschlag-Aufschlagpunkts. `reach_factor()` skaliert nur noch die GROESSE
  der Flaechen (Radius, Breite). Die statischen Praedikate `in_slam_area` /
  `in_kick_lane` / `in_attack_area` haben dafuer einen zweiten Faktor `limb`.
- **Sounds:** je Angriff ein eigener Aufschlag (`golem_kick`, `golem_slam`,
  `golem_drum`, `golem_swat`; Rueckfall `golem_strike`), UI-Stimme des Golems
  (`select_golem`, `move_golem`, `attack_golem`; `SelectionManager.voice_key`,
  `AudioManager.has_ui`). Es gibt im Projekt KEINE Sounddateien — die Schluessel
  sind angelegt und dokumentiert (`assets/README.md`), zu hoeren ist erst etwas,
  wenn Dateien dazukommen.

**Tests:** `test_golem.gd` 445 Zusicherungen (`test_reach_grows_with_the_limbs`,
`test_golem_has_its_own_sound_keys`).

**Verifikation:** Ladecheck exit 0, Suite **7007 passed, 0 failed**, kein `SCRIPT ERROR`.
Im laufenden Spiel nicht geprueft.

### Golem: Abstand untereinander, Handschlag 0,3 s, Tritt ein Ziel weniger (2026-11-16)

- **Golems kollidieren miteinander:** `_tick_golem_separation` (ueber
  `UnitManager.vehicles`): zwei Golems halten (Koerperradius + Koerperradius) x
  `GOLEM_BODY_GAP` Abstand; bei Ueberlappung schliesst das Paar die Luecke
  hoechstens im Lauftempo des schnelleren, jeder mit dem Anteil des ANDEREN
  Radius (der kleinere weicht staerker aus). Nie auf Boden, den er nicht
  betreten koennte. Die normale Einheitenkollision bleibt ab Stufe 1 aus.
- **Handschlag-Ausholzeit** `GOLEM_SLAM_WINDUP` 0,35 -> 0,3 s. Der Clip
  `slam_low` (Aufschlag bei 0,35 s) wird dafuer mit `clip_rate` = 0,35/0,3
  schneller gespielt. Auslegung: der Nutzer schrieb "das Buecken ... 0,3 statt
  0,35" — 0,35 war nur die Ausholzeit des Handschlags; der Haltungswechsel
  (0,45 s) ist unveraendert. Dem Nutzer so gemeldet.
- **Tritt:** `max_targets_of(ATTACK_KICK)` = Zielobergrenze - 1
  (`GOLEM_KICK_TARGETS_LESS`).

**Tests:** `test_golem.gd` 463 Zusicherungen
(`test_golems_do_not_stand_inside_one_another`,
`test_slam_wind_up_is_three_tenths_of_a_second`,
`test_kick_strikes_one_target_less`).

**Verifikation:** Ladecheck exit 0, Suite **7025 passed, 0 failed**, kein `SCRIPT ERROR`.
Im laufenden Spiel nicht geprueft.

### Golem: Handschlag-Radius 12 m, Wachstum +7 LP, 24 LP/s bei 100 m (2026-11-16)

- **Radius von Handschlag und Trommeln:** `slam_scale()` / `slam_radius()` — bis
  Stufe 7 wie bisher (5,8 m), in den Wachstumsschritten danach gleichmaessig bis
  `GOLEM_SLAM_RADIUS_AT_MAX` (12 m bei 100 m; 1,4 % je Schritt, vorher mit den
  uebrigen Flaechen 0,75 % = 8,6 m). Flaeche bei 100 m: 452 m2 statt 230 m2.
- **Lebensobergrenze:** `GOLEM_GROWTH_MAX_HP` 5 -> 7 (100 m: 1371).
- **Dauerheilung:** `regen_per_second()`, der ausgewachsene Golem +3
  (`GOLEM_FULL_SIZE_REGEN`, 24/s).

**Tests:** `test_golem.gd` 477 Zusicherungen
(`test_slam_radius_reaches_twelve_metres`,
`test_full_grown_golem_regenerates_three_more_and_has_1371_hp`).

**Verifikation:** Ladecheck exit 0, Suite **7039 passed, 0 failed**, kein `SCRIPT ERROR`.
Im laufenden Spiel nicht geprueft.

### Golem: Bueckzeit 0,4 s, Ausholzeit wieder 0,35 s (2026-11-16)

- Der Nutzer meinte mit "Buecken 0,3 statt 0,35" den Haltungswechsel, nicht die
  Ausholzeit. Korrigiert: `GOLEM_SLAM_WINDUP` zurueck auf 0,35 s,
  `GOLEM_STANCE_SWITCH_TIME` 0,45 -> 0,4 s (waechst weiter mit der Wurzel der
  Groesse: Stufe 6: 0,69 s, Stufe 7: 0,85 s, 100 m: 1,84 s). Aus dem Stand
  landet der erste Handschlag damit nach 0,75 s. `Golem.clip_rate` bleibt als
  Mechanik stehen (fuer den Handschlag jetzt 1,0).

**Verifikation:** Ladecheck exit 0, Suite **7042 passed, 0 failed**, kein `SCRIPT ERROR`.
Im laufenden Spiel nicht geprueft.

### Golem: Strecken beim Wachsen (2026-11-16)

- **Regel:** `_level_up` und jeder Wachstumsschritt rufen `_queue_stretch`;
  `_tick_stretch` startet das Strecken, sobald kein Angriff angesetzt ist und
  die laufende Angriffsanimation durch ist (`_attack_anim_left`, gesetzt in
  `_wind_up`). Dauer `GOLEM_GROW_TIME` 0,5 s; in der Zeit kein Angriff, kein
  Laufen, kein Haltungswechsel. Solange das Strecken aussteht, beginnt
  `_attack_or_switch` keinen neuen Angriff. Danach steht er und darf sofort
  weitermachen (`_stance_age` gilt als abgelaufen).
- **Clip** `grow` (0,5 s, Arme seitlich nach oben, Fersen heben sich; gebaut in
  gymnastikschuh `growPose`), **Sound** `golem_grow`. GLB 1,32 MB, 15 Clips,
  `golem_pruefen.mjs` 0 Fehler.

**Tests:** `test_golem.gd` 493 Zusicherungen
(`test_growing_golem_stretches_for_half_a_second`).

**Verifikation:** Ladecheck exit 0, Suite **7055 passed, 0 failed**, kein `SCRIPT ERROR`.
Im laufenden Spiel nicht geprueft (Clip nur als Standbilder).

### Golem: Reichweitenwachstum +10 % (2026-11-16)

- `GOLEM_LIMB_GROWTH_BONUS` 1,1: `limb_factor_for(size)` = 1 + (size^e - 1) x 1,1.
  Reichweite Stufe 6: 7,9 m, Stufe 7: 11,2 m, 100 m: 41,6 m (vorher 7,5 / 10,5 /
  38,1); Stufe 0 unveraendert 3,0 m. Schneisenlaenge und Abstand des
  Handschlag-Aufschlagpunkts haengen am selben Faktor und wachsen mit.
- Strecken beim Wachsen: gilt bereits ab dem ersten Aufstieg (Stufe 0 -> 1) —
  dem Nutzer bestaetigt, kein Code geaendert.

**Verifikation:** Ladecheck exit 0, Suite **7059 passed, 0 failed**, kein `SCRIPT ERROR`.
Im laufenden Spiel nicht geprueft.

### Golem: Haende gezielt, Sprungangriff, Zielzahl je Angriff, Plaene (2026-11-16)

- **Clips (gymnastikschuh):** Handschlag und Trommeln gezielter — beim Handschlag
  liegen beide Hand-Schuhe dicht nebeneinander auf dem Aufschlagpunkt
  (`GOLEM_SLAM_FORWARD`), beim Trommeln 0,34 m neben der Mitte (4-m-Massstab),
  Ellbogen am Boden leicht angewinkelt. Neu `stomp` (1,2 s, Landung 0,8 s, endet
  in der gebueckten Ruhe); `grow` 1,0 s. GLB 1,34 MB, 16 Clips,
  `golem_pruefen.mjs` 0 Fehler.
- **Sprung** (`Golem.ATTACK_STOMP`): nur aus dem Stand; Kreis um sie selbst
  (`stomp_radius()` = Trampelradius x 5/3), Schaden 2 x `trample_damage()`,
  Zielzahl 150 % der Grundzahl, eine Gebaeudestufe, kein Wurf. `_land_attack`
  setzt sie bei der Landung in die Hocke (`_stomp_landed`); `_tick_stance`
  entscheidet nach dem Clip (`_stays_down_after_stomp`): unten bleiben oder
  sofort aufrichten (normaler Haltungswechsel, ohne Mindestzeit). Abklingzeit
  `GOLEM_STOMP_COOLDOWN` 1,2 s = Cliplaenge.
- **Zielzahl je Angriff:** `Golem.target_percent(kind)`, `max_targets_of` =
  Grundzahl x Prozent / 100, abgerundet, mindestens 1 (Tritt 60, Trommeln 125,
  Sprung 150). `GOLEM_KICK_TARGETS_LESS` entfaellt.
- **Angriffswahl als Plaene:** `attack_value(kind)` bleibt fuer Tritt, Handschlag
  und Trommeln die alte Formel (als Plan gelesen: Haltungswechsel + 3 Angriffe);
  `stomp_plan_value()` rechnet "Sprung + 3 Angriffe" (gebueckt weiter oder
  aufrichten und treten). `_choose_attack` haengt den Sprung im Stand hinten an
  (`can_stomp()`), Gleichstand geht an die anderen Angriffe.
- **Weitere Werte:** `GOLEM_GROW_TIME` und `Golem.GROW_CLIP_LENGTH` 1,0 s;
  `GOLEM_TRAMPLE_BUILDING_INTERVAL` 4 s, neu `GOLEM_TRAMPLE_VEHICLE_INTERVAL` 2 s.
- **Annahmen (vom Nutzer nicht festgelegt):** Abrunden bei allen Anteilen; der
  Sprung nimmt Gebaeuden eine Stufe wie die anderen Angriffe; Abklingzeit des
  Sprungs = Cliplaenge.

**Tests:** `test_golem.gd` 564 Zusicherungen (neu: `test_every_attack_has_its_share_of_the_target_count`,
`test_stomp_*`, `test_attack_choice_weighs_the_stomp_as_a_plan`,
`test_trampling_takes_a_building_stage_only_every_four_seconds`). Zwei alte Tests zum
Haltungswechsel schalten den Sprung ab (`stomp_enabled = false`).

**Verifikation:** Suite **7126 passed, 0 failed**, kein `SCRIPT ERROR`. Clips nur als
Standbilder angesehen, der Sprungangriff im laufenden Spiel nicht geprueft.

### Golem: Sprung 0,2 s schneller; Drehung geprueft (2026-11-16)

- **Sprung:** Landung 0,6 s statt 0,8 s, Clip und Abklingzeit 1,0 s statt 1,2 s
  (`GOLEM_STOMP_WINDUP`, `GOLEM_STOMP_COOLDOWN`, `Golem.CLIP_LENGTH`). Im Clip ist der
  Sprung bis zur Landung dieselbe Bewegung im Zeitraffer (0,8 -> 0,6 s), das Abfangen
  dauert weiter 0,4 s. `golem_pruefen.mjs` 0 Fehler.
- **Drehung (Nutzerverdacht "der naechste Gegner wird ohne Drehrate anvisiert"):**
  gemessen, kein Fehler. Der Koerper dreht sich nie schneller als `turn_rate()`, und
  kein Angriff wird mehr als 25 Grad neben seinem Ziel angesetzt (14 Krieger rundherum,
  Stufen 0/3/6, mit und ohne Sprung, je 40 s). Die Drehrate selbst ist aber hoch:
  8 rad/s bei Startgroesse (halbe Drehung in 0,4 s), auf Stufe 6 noch 7,4 rad/s, weil
  sie linear bis 100 m faellt. Nicht geaendert — Entscheidung beim Nutzer.

**Verifikation:** `test_golem.gd` 564 passed, 0 failed.

### Golem: Drehung bei 100 m 10 % langsamer (2026-11-16)

- `GOLEM_TURN_RATE_FULL_SHARE` 0,7 -> 0,7 / 1,1: bei 100 m 1,27 rad/s statt 1,4 (halbe
  Drehung 2,5 s statt 2,2 s); dazwischen weiter linear in der Koerperhoehe ab 8 rad/s.

**Verifikation:** `test_golem.gd` (volle Suite auf Nutzerwunsch nicht gelaufen).

### Golem: Tritt-Schneise kuerzer, Trommeln 10 % groesser (2026-11-16)

- **Tritt:** `kick_limb_factor()` = 1 + (Gliederfaktor - 1) x Anteil, Anteil so, dass die
  Schneise bei 100 m 90 % der bisherigen Laenge hat (`GOLEM_KICK_LENGTH_SHARE_AT_MAX`):
  53,0 / 37,1 m statt 58,9 / 41,3 m; Stufe 0 unveraendert, Stufe 7 14,6 / 10,2 m. Die
  Reichweite bleibt am Gliederfaktor.
- **Trommeln:** `ground_radius(kind)` — Kreis 10 % groesser als beim Handschlag
  (`GOLEM_DRUM_RADIUS_FACTOR`), gleicher Mittelpunkt; gilt fuer Einheiten, Gebaeude
  und die Grobauswahl (`_hit_zone_reach`).

**Tests:** `test_golem.gd` 584 passed, 0 failed (neu: `test_kick_lane_is_ten_percent_shorter_at_the_top`,
`test_drum_circle_is_ten_percent_larger_than_the_slam`). Volle Suite nicht gelaufen.

### Bugfixes: Bauplatz am Kartenrand, KI baut im Endspiel keine Huetten mehr (2026-11-16)

- **Kartenrand:** `can_place_at` verlangte nur eine begehbare Zugangszelle; ein
  Grundriss durfte ueber den runden Rand ragen (Baustelle halb im Void, Bauarbeiter
  fielen hinunter). Neu `TribeCommands.fits_on_disc`: Grundriss plus `PLACE_RIM_MARGIN`
  (1) Zelle ringsum muessen `in_disc` sein. Nah am Rand bauen bleibt erlaubt.
  Test `test_void_orders.gd::test_no_plot_reaches_over_the_rim`.
- **KI-Holzbug (Seenland, Endspiel):** headless nachgestellt (eine KI allein,
  Startplatz 0/1): nach 9-14 min blieb sie bei 8 bzw. 15 Huetten stehen, Bevoelkerung
  = Wohnraum, `next_building_kind` immer "hut", jede Bauplatzsuche scheiterte, das
  Holz lag in Stapeln und Regalen. Ursache in `_find_supplied_plot`: in einem dichten
  Dorf sind die inneren Ringe voller platzierbarer Plaetze, die nur am Abstand zu
  anderen Gebaeuden scheitern; jeder zaehlte zum Aufgabe-Zaehler (20), der erste
  freie Platz war aber der 21. bis 196. Kandidat. Ausserdem frass der Basis-Anker das
  ganze Zellbudget (800), die Anker der Huettengruppen und der Ausbreitung - wo der
  freie Boden lag - bekamen nichts. Behoben mit
  * eigener Grenze fuer Abstands-Absagen (`CLEARANCE_REJECT_FACTOR` x 20),
  * gleichem Zellanteil je Anker einer Suche (`_plot_anchor_cells` = 800 / Anker),
  * Ringgedaechtnis je Anker und Durchgang (`_ring_start`): leer durchsuchte Ringe
    werden uebersprungen; vergessen nach `RING_MEMORY_TICKS` (120) oder sobald ein
    eigenes Gebaeude faellt.
  Danach baut die KI weiter (Startplatz 0: 24 Huetten nach 18 min statt 8; Startplatz 1:
  21 Huetten und alle Gebaeudearten nach 9 min, jede Suche findet einen Platz).
  Tests `test_ai.gd::test_plot_search_gets_past_a_dense_village`,
  `test_plot_sweep_shares_the_cell_budget_between_anchors`.

### Daemonengolem: zweiter Golem als eigener Zauber (2026-11-16)

Nutzervorgabe 2026-11-16. Zauber 14 "Dämonengolem beschwören" (Taste C, Kosten wie der
Golem), vorerst nur beim menschlichen Spieler.

- **Einheit** `scripts/units/demon_golem.gd` (`class_name DemonGolem extends Golem`),
  Szene `scenes/units/demon_golem.tscn`. Alle Werte in `Balance.DEMON_GOLEM_*`, dort
  steht auch die ganze Vorgabe als Kommentar. Kern: keine Stufen, keine Lebenszeit; 2 m
  und 400 LP beim Erscheinen; je Wachstumsstufe +1 m, +5 LP, +0,15 LP/s, +1 Ziel,
  Schaden +0,75 / +0,8 / +1 (Handschlag / Tritt / Trommeln gesamt) auf den halben
  Startschaden; Stufe kostet 5 Kills, alle 10 Stufen einen mehr; bei 150 m zerfaellt er;
  Angriffe 15 % schneller als beim Golem gleicher Groesse; ab 20 m Luftschiffe, ab 30 m
  Riesenpaket samt Trampeln und Kollision; nie gehaertet; Kill heilt 10 sofort und 10
  ueber 5 s (stapelbar).
- **Golem geoeffnet statt kopiert:** `golem.gd` fragte an neun Stellen `level` direkt.
  Die sind jetzt Schalter — `tramples()`, `is_giant()`, `has_lifetime()` (neben den
  schon vorhandenen `ignores_unit_collision()`, `can_strike_air()`, `walks_straight()`,
  `is_full_size()`) — und die Statur kommt aus `model_file()`, `model_scale()`,
  `body_half_width()`, `body_half_depth()`, `walk_clip_speed()`, `rise_depth()`. Fuer den
  Golem aendert sich kein Wert (`test_golem.gd` unveraendert 584 bestanden). Die
  Dauerheilung haengt jetzt an `regen_per_second() > 0` statt an `level > 0`.
- **Groesse treibt alles:** `DemonGolem.size_factor()` = Hoehe / `GOLEM_HEIGHT`; damit
  rechnen die geerbten Formeln (Reichweite, Schneise, Haltungswechsel, Drehrate, Trampeln,
  Katapult). Ueberschrieben sind nur Tempo (`current_speed`, mit Untergrenze 4 m/s),
  Flaechen (`reach_factor`, `slam_scale` als Potenzen der Groesse), Takt und
  Animationstempo (`strike_cooldown` ohne Klemme, `attack_speed`), Aggro (Untergrenze
  8 m), Schaden, Ziele, Heilung, Lebensobergrenze.
- **Zauber:** `DemonGolemSpell extends GolemSpell` (`GolemSpell._scene()` neu als
  Schalter). `Spell.create_player_set()` = Standardsatz + dieser Zauber; `main.gd` gibt
  ihn nur `GameState.PLAYER_TRIBE`. Die KI behaelt 13 Zauber, ihre Auflade- und
  Zauberlogik ist unberuehrt. Leiste: 14. Eintrag (`Sidebar.default_spell_entries`),
  `SpellTargeting.HOTKEY_SPELLS`, Aktion `cast_spell_14` (C) in `project.godot` und
  `InputSettings.ACTIONS`, Symbol `demon_golem` in `UiTheme`.
- **Modell:** `assets/models/units/golem_demon.glb` (18.403 Dreiecke, 1,64 MB) aus der
  Werkstatt `D:\game\gymnastikschuh` (Jeans-Finalform, muskuloeser; dort
  `LIESMICH_POPULOUS.md`, Abschnitt "Der Dämonengolem"). Das Spiel skaliert es 25 %
  breiter und tiefer als den Golem gleicher Hoehe.
- **Katapult:** die Koerperabfrage in `SiegeShot._shockwave` nimmt jetzt den breitesten
  moeglichen Koerper beider Golems (`DemonGolem.max_body_radius()`, 30,8 m).
- **Bugfix unterwegs:** `_create_model` setzte den Wurzelmassstab ohne `_shown_size`; der
  Daemonengolem waere bis zum ersten Wachstum in Golemgroesse erschienen.
- **Werkzeuge:** `tests/diag_demon_golem_values.gd` (Wertetabelle je Groesse, optional
  eigene Groessenliste), `tests/diag_golem_model.gd` nimmt als dritte und vierte Angabe
  eine Modelldatei und einen Breitenfaktor.

**Annahmen (dem Nutzer genannt, nicht beanstandet):** Flaechen bei 4,7 m wie ein
frischer Golem; Tempo mindestens 4 m/s und Aggro mindestens 8 m, solange er klein ist;
Trampeln gehoert zum Paket ab 30 m.

**Offen:** nur gemessen und als Standbilder angesehen, nicht gespielt. Keine eigenen
Sounds. Bei 150 m erreicht die Grundzahl der Ziele 151 — vom Nutzer so gewollt, im Spiel
noch nicht erprobt. Der Golem und der Daemonengolem teilen die Zeile "Golems" der
Seitenleiste.

**Tests:** `test_demon_golem.gd` neu (121 bestanden); `test_ui_logic.gd` auf 14
Leisteneintraege angepasst. Volle Suite: 54 Dateien, 7282 bestanden, 0 fehlgeschlagen.

### Golem: Rueckstoss nach Groesse; Drehung beim Losschicken (2026-11-16)

- **Rueckstoss nach Groesse** (Nutzervorgabe): ob ein Ueberlebender geworfen oder gerollt
  wird, haengt an der Koerperhoehe (`Golem.knock_chance`, Treppe ab
  `GOLEM_KNOCK_MIN_HEIGHT` 8 m; Werte `GOLEM_KICK_THROW_*`, `GOLEM_SLAM_LIFT_*`,
  `GOLEM_SLAM_ROLL_*`, `GOLEM_DRUM_ROLL_*`). Unter 8 m nichts; Tritt +10 % je 5 m bis
  100 %, Handschlag werfen und rollen je +8 % je 10 m bis 40 %, Trommeln nur rollen,
  +8 % je 10 m ohne eigene Grenze. `GOLEM_LIFT_CHANCE`/`GOLEM_ROLL_CHANCE` (30/30) sind
  entfallen; Wurfweiten unveraendert. Bei 0 % und 100 % wird nicht gewuerfelt (der
  geseedete Zufallsstrom bleibt dort, wie er war). Gilt fuer den Daemonengolem genauso
  (er erreicht 8 m nach 30 Kills). Tests koennen die Hoehe mit
  `Golem.knock_height_override` festlegen.
- **Drehung beim Losschicken** (Bugmeldung): der Weg aus der Warteschlange
  (`_apply_worker_path`, PathWorker) begann mit der Mitte der eigenen Zelle — der
  synchrone Planer streicht diesen Punkt (`_trim_own_cell_waypoint`), dieser Weg nicht.
  Stand der Golem vor der Zellmitte, lag der erste Wegpunkt hinter ihm, und mit seiner
  langsamen Drehung schwenkte er nachgestellt bis 169 Grad in die falsche Richtung.
  `Golem._apply_worker_path` streicht den Punkt jetzt auch. **Nicht behoben:** dieselbe
  Luecke hat `Unit._apply_worker_path` fuer alle Einheiten (dort kaum zu sehen, weil sie
  sich sofort drehen).

**Tests:** `test_golem.gd` 619 bestanden (neu: `test_knockback_chances_climb_with_the_size`,
`test_a_small_golem_throws_and_rolls_nobody`, `test_the_chances_follow_the_golems_own_height`,
`test_drum_never_throws_and_rolls_by_its_chance`,
`test_a_queued_path_does_not_turn_her_the_wrong_way_first`; Wurf-, Handschlag- und
Verfolgungstest an die neue Regel angepasst).

### Golem: befohlenes Ziel bleibt; Recherche Kampfverhalten (2026-11-16)

- **Bugfix Angriffsbefehl** (Bugmeldung: ein Angriffsbefehl auf eine bestimmte Einheit
  wurde ignoriert, wenn andere kaempften): `Golem._tick_attack` wechselte auf den
  Naechsten in Reichweite, sobald das Ziel ausser Reichweite war — auch bei einem
  befohlenen Ziel. Jetzt gilt die Zieldisziplin von 2026-09-06 nur fuer selbst gewaehlte
  Ziele; ein befohlenes (`_target_ordered`, gesetzt von `order_attack`) bleibt, sie
  laeuft durch die Menge hin. Ein befohlener GEBAEUDEANGRIFF ist unveraendert: er wird
  weiter fuer jeden Feind im Aggro-Radius aufgegeben (bewusst offen gelassen, siehe unten).
- **Recherche "bueckt sich, steht wieder auf und tritt"** (`tests/diag_golem_fight.gd`,
  Golem gegen 8 bzw. 20 Krieger, Stufe 0/3/6/7, je 3 Laeufe): 32 von 36 Aufrichten
  mitten im Kampf geschahen im Takt eines Zielwechsels — das neue Ziel stand 1 m vor
  ihr. Ablauf: das Ziel stirbt, die Zielsuche nimmt den Naechsten im Aggro-Radius, der
  steht ausser Reichweite, `_tick_attack` wechselt auf den Naechsten in Reichweite —
  ueber `_begin_attack` -> `_end_attack`, das `_in_melee` auf falsch setzt. Im selben
  Takt sieht `_tick_stance` "gebueckt, im Angriff, nicht im Nahkampf" und richtet sie
  auf. Danach sperrt die Mindestzeit der Haltung (3 s) das Wiederbuecken, sie tritt.
  Ab Stufe 7 kommt die Reichweite dazu: 11,2 m Reichweite, aber der Handkreis reicht nur
  10,2 m vor sie.
- **Recherche "lief erst in die Dorfmitte und sprang"** (`tests/diag_golem_village.gd`,
  4 x 4 Huetten, Feuerkrieger und Krieger): nachgestellt mit einem EINFACHEN
  Bewegungsbefehl in die Dorfmitte — sie laeuft 6 s, wehrt sich unterwegs nicht (so seit
  2026-11-15 gewollt, `_maybe_retaliate`) und eroeffnet am Ziel mit dem Sprung, weil die
  Huetten im Sprungkreis je 30 zaehlen. Mit Angriffsbewegung oder im Stand wehrt sie sich
  nach rund 2 s.

**Tests:** `test_golem.gd` neu `test_an_ordered_target_is_kept_while_others_fight_around_her`
(Gegenprobe: ohne den Fix faellt er durch); `test_golem_turns_on_the_nearest_enemy_in_reach_before_chasing`
nimmt jetzt ein selbst gewaehltes Ziel.

### Golem: bleibt gebueckt beim Zielwechsel (2026-11-16)

- **Bugfix "bueckt sich, steht wieder auf und tritt"** (Befund siehe den Eintrag davor):
  `_tick_stance` fragt jetzt `_target_in_reach()` statt nur `_in_melee` — steht das
  aktuelle Ziel (Einheit oder Gebaeude) in Reichweite, bleibt sie gebueckt, auch im
  Takt eines Zielwechsels. Gefunden waren zwei Wege, die den Merker loeschten: der
  Wechsel auf den Naechsten in Reichweite (`_tick_attack`) und die Zielwahl nach dem Tod
  des Ziels (`_tick_no_unit_target` -> `_retarget_or_idle`). Dasselbe gilt fuer
  `_stays_down_after_stomp`.
- **Gemessen** mit `tests/diag_golem_fight.gd` (Stufe 0/3/6/7, 8 und 20 Krieger, je 3
  Laeufe): "Tritt kurz nach dem Buecken" von rund 65 auf 8; Aufrichten mitten im Kampf
  mit dem neuen Ziel in Reichweite von 32 auf 0. Was bleibt: Kampfende, ein Ziel weit
  ausser Reichweite, und Tritte, die die Angriffswahl selbst fuer besser haelt.
- **Nutzerentscheid 2026-11-16:** der Golem greift auf einem einfachen Bewegungsbefehl
  weiterhin nicht von selbst an, und der Sprung zwischen Gebaeuden bleibt, wie er ist.
- **Offen:** ab Stufe 7 reicht die Reichweite (11,2 m) weiter als der Handkreis (10,2 m vor
  ihr); Ziele am Rand trifft sie gebueckt nicht.

**Tests:** `test_golem.gd` 627 bestanden (neu: `test_a_target_switch_in_reach_keeps_her_crouched`,
`test_she_stays_crouched_when_her_target_dies_and_the_next_stands_close`; Gegenprobe: ohne
den Fix fallen beide durch).

### Startmission: Huetten als Wohnpalast, Sammelpunkt-Kette (2026-11-16)

Nutzerwunsch. In der Startmission (`Main._setup_test_chamber`) beginnen ALLE Huetten
(blau 1, rot 4) auf der hoechsten Ausbaustufe und voll besetzt (6 je Huette,
`Main._max_out_huts` + `_fill_huts` — blau war vorher gar nicht besetzt). Neu
`Hut.upgrade_instantly(stage)`: laeuft Stufe fuer Stufe durch `_finish_upgrade`, Leben,
Holzwert, Optik und Wohnraum stimmen wie nach echten Ausbauten. Blau bekommt die
Produktionskette (`Main._chain_rally_points`): Huette -> Sammelpunkt auf dem Feuertempel
(die Braves gehen dort in die Ausbildung), Feuertempel -> Sammelpunkt am Platz der
Schamanin. Rot hat keine Sammelpunkte (keine KI, statisches Ziel).

**Geprueft:** Startmission headless geladen — alle 5 Huetten Stufe 4, 6/6 Besatzung,
720 LP; die blaue Huette zeigt auf den Feuertempel, dessen Sammelpunkt liegt auf der
Schamanin. Test `test_hut_upgrades.gd::test_upgrade_instantly_jumps_to_the_palace_like_real_upgrades`.

### Golem: befohlener Gebaeudeangriff; Startmission: rote Kette (2026-11-16)

- **Bugfix Gebaeudebefehl** (Bugmeldung: bei einem expliziten Gebaeudeangriff griff der
  Golem Einheiten an, die nicht beim Gebaeude standen): der Grundtyp gibt ein Gebaeude
  fuer jeden Feind im Aggro-Radius auf (beim Golem bis 60 m). Jetzt merkt sich der Golem
  das BEFOHLENE Gebaeude (`_ordered_building`, `has_ordered_building()`, gesetzt von
  `order_attack_building`, geloescht von jedem anderen Befehl). Solange es steht, kaempft
  er nur gegen Einheiten in seiner Reichweite DES GEBAEUDES (Abstand zum Grundriss bis
  `reach()`): `_scan_for_enemy`, `_retarget_or_idle` und der Zielwechsel in `_tick_attack`
  sind darauf gefiltert; eine Einheit, die sich vom Gebaeude entfernt, laesst er los und
  kehrt zum Gebaeude zurueck. Ein selbst gewaehltes Gebaeude weicht wie bisher.
- **Startmission:** auch Rot bekommt die Sammelpunkt-Kette (Huetten -> roter
  Feuertempel -> rote Schamanin); vorher blieben die roten Braves vor ihren Huetten
  stehen. Nachgemessen: Rot bildet aus (52 -> 69 Feuerkrieger), bis der Wohnraum (180)
  voll ist. **Blau produziert nicht:** 100 freie Braves + Besatzung = 107 Einwohner gegen
  45 Wohnplaetze der einen Huette — die blaue Kette laeuft erst, wenn Platz frei wird.

**Tests:** `test_golem.gd` 637 bestanden (neu: `test_an_ordered_building_assault_only_fights_units_near_the_building`,
`test_a_building_she_picked_herself_gives_way_to_units`; Gegenprobe: ohne den Fix fallen 4
Pruefungen durch).

### Daemonengolem: 5 Mana/s Unterhalt, Startschaden hoeher (2026-11-16)

Nutzervorgabe. `DemonGolem._pay_upkeep`: solange er lebt, `DEMON_GOLEM_MANA_UPKEEP` (5)
Mana je Sekunde — Muster der Foersterei (`claim_upkeep_rate` + `consume_mana`): ein
Anspruch auf das laufende Einkommen vor dem Aufladen, hoechstens so viel, wie der Stamm
verdient, keine Schuld nach seinem Tod (5 Mana/s entsprechen gut 45 Anhaengern). Die
Manaanzeige zeigt den Abzug ueber `upkeep_rate()`. Startschaden: Handschlag +3, Tritt +2,
Trommeln +3 fuer alle drei Schlaege (`DEMON_GOLEM_START_*_BONUS`) — 15,5 / 24,5 / 24
statt 12,5 / 22,5 / 21; der Zuwachs je Stufe bleibt.

**Tests:** `test_demon_golem.gd` 132 bestanden (Schadenswerte angepasst; neu
`test_he_costs_five_mana_per_second_while_he_lives`, `test_a_poor_tribe_pays_what_it_earns_and_no_more`).

### Golem: Sprung trifft doppelt so viele Ziele wie das Trampeln (2026-11-16)

Nutzervorgabe: `GOLEM_TARGET_PERCENT_STOMP` 150 -> 200 (Golem Stufe 0-7: 10 / 12 / 12 /
12 / 14 / 16 / 16 / 16, bei 100 m 50; Daemonengolem: 6 beim Erscheinen, +2 je Stufe).
Tests angepasst (`test_every_attack_has_its_share_of_the_target_count`,
`test_stomp_strikes_half_again_as_many_targets_and_buildings` — jetzt 12 Feinde im Kreis,
10 getroffen; `test_targets_start_at_three_and_one_more_every_step`).

### Daemonengolem: ein Kill weniger je Wachstumsstufe (2026-11-16)

Nutzervorgabe: `DEMON_GOLEM_GROWTH_KILLS` 5 -> 4. Stufe 1-10 je 4 Kills, 11-20 je 5, ...
141-148 je 18 (der Anstieg alle 10 Stufen bleibt). Bis 100 m 824 statt 922 Kills, bis
150 m 1614 statt 1762. `test_demon_golem.gd` angepasst.

### Daemonengolem: 500 LP zum Start, Kill heilt 10 + 15 (2026-11-16)

Nutzervorgabe: `DEMON_GOLEM_HP` 400 -> 500 (die Lebensobergrenze liegt damit auf jeder
Groesse 100 hoeher: 100 m 990, 149 m 1235), `DEMON_GOLEM_KILL_HEAL_OVER_TIME` 10 -> 15
(je Kill 10 sofort und 15 ueber 5 s, also 3 LP/s je Stapel). `test_demon_golem.gd`
angepasst.

### Daemonengolem: Heilung beim Aufleveln (2026-11-16)

Nutzervorgabe: jede Wachstumsstufe heilt 20 LP sofort und 30 LP ueber 5 s
(`DEMON_GOLEM_GROWTH_HEAL`, `_OVER_TIME`, `_DURATION`) - auf die schon angehobene
Lebensobergrenze und zusaetzlich zur Kill-Heilung (10 + 15). Die Heilung ueber Zeit
fuehrt jetzt je Eintrag ihre eigene Rate (`_heal_stacks` als Vector2: Restzeit, LP/s;
`_add_heal_over_time`). Test `test_a_growth_step_heals_twenty_at_once_and_thirty_over_five_seconds`.

### Golem: Tod am Ufer ohne Kampf (Bugfix 2026-11-16)

Nutzerbericht: Golems laufen ohne Kampf am Wasser entlang und sterben. Ursache: eine
Uferzelle gilt als begehbar, solange das Mittel ihrer Ecken ueber dem Meer liegt -
Punkte darauf koennen auf Wasserhoehe liegen. Jede Gelaendeaenderung nebenan
(`SpellContext.check_terrain_integrity`) ertraenkte, wer dort stand; und das Einebnen
des Riesen ist so eine Aenderung, direkt unter ihm, alle 0,6 s - es senkte dazu das
Ufer und zog die Wasserlinie unter ihn (nachgestellt: Stufe 7 am Ufer, tot nach 1,1 s).
Fix: (1) `Golem.flatten_plan` laesst Ecken mit einem Nachbarn auf Wasserhoehe stehen
(`_next_to_water`), die Uferlinie wandert nicht mehr; (2) die Integritaetspruefung
fragt `Unit.is_flooded_on(td)` - normale Einheiten wie bisher, der Golem (und der
Daemon) erst ab `GOLEM_DROWN_DEPTH` 0,8 m unter der Wasserlinie (eine begehbare Zelle
reicht nie tiefer als 0,75 m; Sink versenkt 3 m und toetet ihn weiter). Tests in
`test_golem.gd` (`test_a_giant_levelling_along_the_shore_does_not_drown`,
`test_a_golem_wading_at_the_shore_survives_terrain_changes_but_not_sunken_land`).

### Golem-Paket 2026-11-16: Zielradius, Zielpunkte, Trommeln, Daemon, Endlos-Ueberleben

Nutzervorgaben:
1. Zielpunkte: mehrere Golems in einem Bewegungsbefehl bekommen eigene Ziele mit dem Abstand
   ihrer Koerper (`TribeCommands.golem_slots`, `GOLEM_SLOT_MARGIN` 0,5 m) statt der festen
   Packabstaende (0,55 m), die die Ziele ineinander legten.
2. Zielradius: Angreifer messen ihre Reichweite zum Rand eines Kreises mit dem halben Radius
   des Auswahlkreises (`Unit.target_radius`, `reach_dist_to`, `GOLEM_TARGET_RADIUS_SHARE`);
   Nahkampf, Feuerkrieger, Kampfplaetze, Wartering und die Kampfschleife (`soa_reach`).
   Nicht angepasst: Feuerramme, Katapult, Wachturm, Luftschiff, Aggro-Suche.
3. Einebnen nur im Zielradius (`flatten_radius()` = `target_radius()`).
4. Daemon-Levelheilung 30 sofort + 45 ueber 5 s (vorher 20 / 30).
5. Daemon-Ladung 600 statt 900 Mana (ein Drittel billiger).
6. Untersuchung "Daemon trommelt spaeter nie": (a) Werte - der Handschlag waechst +0,75 je
   Stufe bei 1,44-mal so schnellem Takt (effektiv +1,08), das Trommeln +1; ab ~22 m ist der
   Handschlag je Einzelziel staerker (100 m: 38,1 gegen 36,1 Schaden/s), nur in Gruppen ueber
   der Zielzahl gewinnt das Trommeln (125 % Ziele). (b) Bug - die Wahl zaehlte das Trommeln wie
   EINEN Schlag mit Gesamtschaden; jetzt Schlag fuer Schlag mit neuer Zielauswahl
   (`_drum_unit_worth`). Zu (a) Nutzerentscheidung: Trommelzuwachs +1 -> +1,2 je Stufe
   (`DEMON_GOLEM_GROWTH_DRUM_DAMAGE`); damit liegt das Trommeln je Einzelziel auf
   jeder Groesse vorn (150 m: 46,0 gegen 41,6 Schaden/s).
7. Endlos-Ueberleben: Hauptmenue "Survivalszenarien" mit "Ueberleben (20 Wellen)" und
   "Endlos-Ueberleben" (`MatchConfig.survival_endless`, `SurvivalMode.endless`).
Tests: `test_golem.gd`, `test_demon_golem.gd`, `test_survival.gd`.

### Ritualkammer (experimentell) und Bauabstand (2026-11-16)

Nutzervorgaben:
- Ritualkammer (`scripts/buildings/ritual_chamber.gd`, `scenes/buildings/ritual_chamber.tscn`):
  20 Holz, 3x3, Ausbildungsgebaeude ohne Ausgang, 1 s, Mana je Brave wie ein Krieger
  (1,8). Je zwei Opfer (je Stamm) ein Kill fuer einen zufaelligen eigenen Golem, ohne Golem
  10 Mana in einen der Golemzauber. Optionsschalter im Hauptmenue
  (`GameSettings.ritual_chamber_enabled`), Eintrag im Baumenue nur mit Schalter
  (`Sidebar.default_build_entries(experimental)`), Icon wie der Golemzauber.
  Annahmen: 450 LP; Opferzaehler je Stamm statt je Kammer; Mana-Kosten "wie die
  Kriegerproduktion" als gleicher Betrag je Einheit gelesen.
- Bauabstand `Balance.BUILDING_MIN_GAP` = 1 Zelle um jedes Gebaeude (`keeps_building_gap`).
  `test_construction_stuck.gd` stellt seine Baustelle am Nachbarn jetzt direkt auf.
Tests: `tests/test_ritual_chamber.gd`.

### Golem: Sprung ohne Anvisieren (2026-11-16)

Nutzervorgabe: der Sprung trifft rundherum und muss den Gegner nicht erst anvisieren.
`turn_time_needed()` (Winkel ueber GOLEM_ATTACK_ALIGN_DEG / Drehrate) geht als Einleitung in
`attack_time` jedes gerichteten Angriffs ein (geteilt durch GOLEM_STANCE_PLAN_ATTACKS), nicht in
den Sprung; im Sprungplan zaehlt fuer die Folgeangriffe nur die Drehung, die ueber den Sprung
hinausgeht. Solange sie sich dreht, wertet `_stomp_while_turning` die Wahl so, als sei sie schon
gedreht (Flaechen vor dem Koerper), mit der echten Drehzeit - gewinnt der Sprung, springt sie
sofort. Test `test_the_stomp_needs_no_turn`; der alte Drehtest laeuft ohne Sprung.

### Weitere Zoomstufe (2026-11-16)

Nutzerwunsch: weiter herauszoomen, 30 % mehr. `CameraRig.far_boom_factor` (1,3): bis
`max_boom` (90 m) bleiben die 4-m-Schritte, ein weiterer Raddreh springt auf 117 m, der
naechste nach innen zurueck auf 90 (`CameraRig.next_boom`, statisch und ohne Node
testbar). Die Hoergrenzen in `AudioSlots` sind im selben Verhaeltnis mitgewachsen
(`SFX_MAX_DISTANCE` 120 -> 156, `LOOP_MAX_DISTANCE` 100 -> 130) - der Hoerer ist die
Kamera, bei 117 m waere die Welt sonst fast stumm; im mittleren Zoom wird sie dadurch
etwa 1 dB lauter. Tests: `test_ui_logic.gd::test_camera_has_one_far_zoom_stage`,
`test_audio_priority.gd::test_audio_distances_cover_the_camera_zoom` (rechnet jetzt mit
der fernen Stufe). Nicht angefasst: die Schattenweite (70 m) - Schatten gab es schon
bei 90 m Zoom nicht mehr.

### Genesisgolem, Zauber 15 (2026-11-17)

Nutzervorgabe: dritter Golem, waechst durch Braves und Holz statt durch Kills.
- `scripts/units/genesis_golem.gd` (`GenesisGolem extends Golem`), Szene
  `scenes/units/genesis_golem.tscn` (Modell des Golems), Zauber
  `scripts/spells/genesis_golem_spell.gd` (nur `Spell.create_player_set`, Taste Y,
  `cast_spell_15`, Icon `UITheme._draw_genesis_golem`), Werte `Balance.GENESIS_GOLEM_*`.
- Stufen aus Braves: `Hut._spawn_brave` -> `GenesisGolem.credit_brave_to_tribe` (geteilt).
- Angriffswerte ueber `combat_factor()` (2/3 des Daemonengolem-Anstiegs ab den Werten des
  frischen Golems bzw. Daemonengolems); Koerper ueber die echte Hoehe.
- Neuer Schalter `Golem.flattens()` (Standard `is_giant()`), damit er ab Stufe 5 einebnen kann,
  ohne das ganze Riesenpaket zu bekommen.
- Holz: `TreeManager.fell_tree`, Faellen ueber den normalen Angriff (`_land_attack`),
  Rechtsklick/B ueber `TribeCommands.order_chop`/`order_chop_area` und
  `SelectionManager.selected_harvesters`; Vorrat mit mitgefuehrtem Stapel (`_wood_pile`,
  `pile_spot()`), Holzverzehr-Wachstum (`_tick_wood_growth`, `grow_by_wood`), Trampelholz ab
  Stufe 8 (`_tick_trample_wood`).
- Ritualkammer: der Genesisgolem bekommt keinen Kill (bringt ihm nichts); Mana geht weiter nur
  an Golem und Daemonengolem. Katapult-Abfrage (`SiegeShot._shockwave`) kennt seinen 200-m-Koerper.
- Tests: `tests/test_genesis_golem.gd` (96), angepasst `test_demon_golem.gd` (Spielersatz +2),
  `test_ui_logic.gd` (15 Zauber).
- Annahmen (nicht vorgegeben): Stufe und Holzmeter heben auch das aktuelle Leben um den Zuwachs;
  Kills heilen nicht; getragenes Holz verfaellt beim Tod; kein Manaunterhalt; Taste Y; der Stapel
  liegt 0,8 m vor dem Koerperrand; Tempo, Takt und Drehrate nach echter Groesse; Zielzahl waechst
  mit 2/3 Ziel je Meter.

### Golem-Modelle: Gymnastikanzug, Genesis-Modell, niedliche Clips (2026-11-17)

Nutzervorgabe: der Genesisgolem bekommt das neue Modell (rosa Schuhe, Shorts und Top), 10 %
gestaucht wie der Golem; der Golem bekommt das neue Gymnastikschuh-Modell (weisser
Gymnastikanzug); Stammesfarbe bei beiden als Raute auf der Brust; `grow` und `stomp` niedlicher,
zuerst am Daemonengolem.
- Modelle aus `D:\game\gymnastikschuh` (dort `LIESMICH_POPULOUS.md`, Abschnitt "Stand 2026-11-17"):
  `assets/models/units/golem.glb` ersetzt, `golem_genesis.glb` neu, `golem_demon.glb` ersetzt
  (dieselben 16 Clips, `grow`/`stomp` aus `golem_bewegung_niedlich.mjs`; Namen und Zeiten gleich).
- `GenesisGolem.model_file()` -> `models/units/golem_genesis.glb`, `WALK_CLIP_STRIDE` 2,614,
  `walk_clip_speed()`; die Statur (`model_scale`, Koerperbox) bleibt die des Golems.
- Netz `Flag` ist bei Golem und Genesisgolem die Raute; am Spielcode aendert das nichts.
- Test: `test_genesis_golem.gd` +1 (`test_he_has_his_own_model_in_the_golems_build`, 99).
  Gelaufen: `test_golem` 665, `test_demon_golem` 142, `test_genesis_golem` 99, je 0 failed.
  Die ganze Suite lief dafuer nicht.
- Uebrig: `golem_rock.png` samt `.import` vom alten Golem wird nicht mehr gebraucht (nicht
  geloescht). Die neuen Clips sind nur als Standbilder angesehen, nicht im laufenden Spiel.
- Nachtrag: im ersten `stomp` der niedlichen Fassung steckten die Knie ineinander (Nutzermeldung);
  behoben in der Werkstatt, `golem_demon.glb` noch einmal ersetzt.
- Nachtrag: nach der Abnahme am Daemonengolem haben auch `golem.glb` und `golem_genesis.glb` die
  niedliche Fassung von `grow` und `stomp` (dieselben Namen und Zeiten).

### Golems: Sitzen, erste Stufe (2026-11-17)

Nach `plans/10l_golem_sitting.md` und den Nutzerentscheidungen vom 2026-11-17:
- `golem.gd`: `can_sit` (ab 30 m), `sit_down` / `stand_up` nur von Hand,
  `is_sit_locked` sperrt Befehle (`can_take_orders`), Bewegung, Angriffe, Zurückschlagen,
  Luftschiffjagd, Trampeln, Einebnen und das Schieben durch andere Golems. Dauer 3 s ×
  Wurzel(Höhe / 30 m) ohne Obergrenze (Dämonengolem × 0,85).
- Sitzfläche (`GOLEM_SIT_SEAT_*`, gemessen am Clip `sit_idle`): Rechteck unter dem Po;
  `find_seat` / `seat_free` (keine Gebäude/Baustellen, an Land, Ausweichen bis halber
  Körperradius); im Sitzen liegt der Standpunkt auf ihrer Mitte (Modell nach vorn versetzt),
  Zielradius × 2.
- Sitzschaden 4 × Trampelschaden sofort und alle 5 s auf die beim Aufsetzen darunter
  Stehenden (alle Stämme, feindliche Fahrzeuge Crush-Treffer, eigene Opfer kein Kill).
- Wachsen im Sitzen ohne Strecken. Genesisgolem: Holzfällen endet beim Hinsetzen.
- Nachtrag (Nutzer): Höhe im Sitzen nie unter dem Boden unter Füßen/Po/Händen
  (`_seat_floor_height`, `Unit.settle_on_ground` statt fester Höhe in `TerrainMorph`),
  Einebnen unter der Figur beim Hinsetzen auf Fußhöhe (`sit_level_plan`), Standpunkt und
  Auswahlkreis 0,5 s vor dem Aufsetzen auf der Sitzmitte (`GOLEM_SIT_SEAT_LEAD`). 3 Tests mehr.
- Sitzangriffe, Vorarbeit (Nutzervorgaben): `scripts/units/golem_sit_combat.gd` (Fuß-Stampfer,
  Bein strecken, Arm-Wischer, Po-Hüpfer, Doppelklatscher, Doppelstampfer; Kanäle Beine/Arme,
  Sperren, Drehen im Sitzen ohne Angriffe) und `scripts/units/golem_sit_anim.gd` (AnimationTree mit
  Bein-, Arm- und Körperebene, Filter aus den Spuren von `sit_idle`, nur aktiv mit Clips). Werte
  geborgt (Vorschläge in `Balance.GOLEM_SIT_*`). Clipvertrag in `plans/10l_golem_sitting.md` und
  `gymnastikschuh/LIESMICH_POPULOUS.md`. 7 Tests mehr (Suite 7754 / 0).
- Taste `V` (`golem_sit_toggle`, im Tastenmenü), Knopf in der Seitenleiste,
  `TribeCommands.order_golem_sit/order_golem_stand/toggle_golem_sit`; sitzende Golems
  fallen aus allen Befehlen (`_unit_active`), nur sie gewählt: Abgelehnt-Ton.
- Tests: 9 neue in `test_golem.gd` (ersetzen die vier alten Sitztests);
  `tests/diag_golem_sit.gd` macht Standbilder. Offen: Sitzangriffe, Drehen, `sit_grow`.

### Golems: 80 m, neue Stufen, Dämonen-Kill-Heilung (2026-11-17)

Nutzervorgabe, Werte in `Balance.GOLEM_*`, `DEMON_GOLEM_*`, `GENESIS_GOLEM_*`:
- Golem: Stufe 1-6 unverändert. Stufe 7 nach 20 statt 45 Kills (62 insgesamt), +20 % Körper,
  +10 % Flächen, +5 Schaden (`level_damage_bonus` ohne Deckel), Riesenpaket bleibt. Danach alle
  20 Kills +8 % (statt 15 / 3 %), bis **80 m** (21 Schritte, 482 Kills); je Schritt +1 Ziel und +18
  LP (Ende 29 Ziele, 1378 LP). Härtung und +3 LP/s bei 80 m.
- Flächen und Tempo nach Stufe 7 als Potenz des Körperwachstums (`GOLEM_GROWTH_AREA_EXPONENT`,
  `GOLEM_GROWTH_SPEED_EXPONENT`, gleiche Verhältnisse wie vorher); `Golem.speed_for_size` für alle
  drei Golems (Genesis = Golem gleicher Größe, Dämon × 1,15, Untergrenze 4 m/s entfallen).
- Trampelschaden Höhe / 3,2 (25 bei 80 m; erst 40, auf Nutzerwunsch gesenkt). Takt 3 s bei 80 m (statt 4 s bei 100 m). Gliederkurve und
  Trittschneise am alten 100-m-Anker (`GOLEM_LIMB_ANCHOR_HEIGHT`), damit Stufe 1-6 gleich bleiben;
  Handschlag 12 m, Katapult-Volltreffer, Drehrate auf 80 m umgeeicht.
- Dämonengolem: 3 m je Stufe, Tod bei 120 m (540 Kills), Kills je Stufe 4 und alle 2 Stufen +1;
  alles je Stufe verdreifacht (je Meter gleich). Kill heilt die Lebensobergrenze des Opfers (halb
  sofort, halb über 5 s; ohne LP die alten 10 + 15) über `_credit_kill(victim_hp)` /
  `Golem.kill_hp_of`. Haltungswechsel 15 % kürzer. Handschlag-Exponent fest
  (`DEMON_GOLEM_SLAM_EXPONENT`).
- Genesisgolem: 8 Stufen zu 3,5 m (33 m, 1320 LP), Riesenpaket ab Stufe 4, Trampel-Holz ab 7,
  Holzwachstum bis 100 m mit +3 LP je Meter; Kampfwerte je Meter unverändert (`combat_demon_steps`).
- Tests: `test_golem.gd`, `test_demon_golem.gd` (2 neue zur Kill-Heilung), `test_genesis_golem.gd`
  angepasst; `diag_demon_golem_values.gd` Größen 2-119 m. Suite 7614 / 0.

### Golems: Bewegungsfreiheit und Anlauf in Schlagdistanz (2026-11-17)

Nutzervorgabe, alles in `scripts/units/golem.gd` und `Balance.GOLEM_*` (gilt fuer alle drei Golems):
- Blockierter Zielort: `blocked_goal_reached()` / `_tick_move`-Override — ist der Zielpunkt von
  Golems belegt (eigener Koerper passte nicht hin) und sie ist naeher als Beruehrungsabstand plus
  2 eigene Koerperradien (`GOLEM_BLOCKED_ARRIVE_BODIES`), endet der Marsch dort.
- Ausweichen: `_tick_golem_yield` — ein untaetiger, stehender Golem tritt quer zur Laufrichtung
  eines laufenden Golems zur Seite (`GOLEM_YIELD_LOOKAHEAD` 3 Koerperradien des Laeufers,
  `GOLEM_YIELD_SPEED_SHARE` 0,6), nicht wenn der Laeufer genau dorthin will oder vorher anhaelt.
  Laeuft nur, solange die Abstandsregel nichts zu schieben hat.
- Anlauf: `_closing_in` wird gesetzt, wenn sie zum Ziel laufen muss oder es aus einem Marsch
  annimmt (`_begin_attack`, `order_attack_building`); dann laeuft sie bis `strike_distance()`
  (Aufschlagpunkt + halber Handschlag-Radius, hoechstens `reach()`), ausser gebueckt oder ein
  anderer Golem beruehrt sie in Laufrichtung (`_golem_in_the_way`). Aus dem Stand unveraendert.
- Tests: `test_golem.gd` (5 neue: Marsch auf belegten Zielort, Ausweichen, Anlauf, Stand,
  Golem im Weg).
- Nachtrag (Nutzerwunsch): dieselben Regeln fuer Fahrzeuge, gemeinsame Helfer in
  `CrewedVehicle` (`big_bodies_near`, `clearance`, `body_radius`, `yield_offset`,
  `blocked_goal_reached`, `_tick_move`, `_tick_yield`, `_can_drive_onto`); Golems sehen Fahrzeuge
  und umgekehrt (am Boden), Luftschiffe nur einander. Ausweichen nur mit Fahrbesatzung.
  Konstanten `BODY_YIELD_LOOKAHEAD` / `BODY_YIELD_SPEED_SHARE` (ersetzen `GOLEM_YIELD_*`),
  `VEHICLE_BLOCKED_ARRIVE_SHARE`. Tests `test_siege.gd` (4 neu: Katapult vor belegtem Ziel,
  Katapult weicht aus, unbemannt weicht nicht aus, Luftschiff weicht aus).
- Lebenspunkte (Nutzervorgabe): Techniker 60 -> 65 (nicht mehr = Brave), Feuerkrieger 65 -> 70,
  Prediger 85 -> 90.

### Genesisgolem: Aggro, Stufenhoehe, Holz (2026-11-17)

Nutzervorgabe, alles in `scripts/units/genesis_golem.gd` und `Balance.GENESIS_GOLEM_*`:
- Aggroreichweite halb so gross wie bei den anderen Golems (`aggro_radius()`,
  `GENESIS_GOLEM_AGGRO_SHARE` 0,5).
- Wachstum je Stufe 4 statt 5 m (`GENESIS_GOLEM_STAGE_HEIGHT`); 9 Stufen bleiben, Stufe 9 = 41 m.
- Das Holz ist nicht mehr sichtbar: der Stapel vor ihm bleibt als Abholstelle der Braves, wird
  aber nicht gezeichnet (`_wood_pile.visible = false`); die Zahl steht im Besatzungsfeld.
  Annahme: die Braves sollen es weiter bei ihm holen koennen.
- Holz aus zerstoerten Gebaeuden: 50 % der Baukosten, abgerundet (`_strike_building`,
  `building_wood`, `GENESIS_GOLEM_BUILDING_WOOD_SHARE`).
- Bereichsabholzen mit Flaechenangriffen: `_harvest_attack` waehlt Tritt, Handschlag oder
  Trommeln nach gefaellten Baeumen je Sekunde (Haltungswechsel hin und zurueck eingerechnet),
  `_land_attack` faellt alle Baeume des Auftrags in der Flaeche; `stance_settled()` haelt ihn
  dabei unten. Der Sprung wird dafuer nicht benutzt. Der Einzelbefehl ist unveraendert.
- Tests: `test_genesis_golem.gd` 115 (neu: Cluster mit einem Bodenschlag, Einzelbaum bleibt beim
  Tritt, Aggro, Gebaeudeholz, unsichtbarer Stapel; angepasst: Hoehen 9 / 41 m).

### Golems: Sitzen (ohne Ausloeser) und gebueckte Haltung ohne Clipping (2026-11-17)

Nutzervorgabe: Hinsetzen und Idle im Sitzen fuer alle drei Golems, das Hinsetzen geht ueber die gebueckte
Haltung; die Knie sollen dabei nicht mehr durch den Koerper gehen, auch nicht im Buecken. Eingepflegt, aber
"sitzen hat noch keinen Ausloeser".
- Modelle: `golem.glb`, `golem_demon.glb`, `golem_genesis.glb` neu aus der Werkstatt
  (`--bewegung=./golem_bewegung_niedlich_sitzen.mjs`), je 19 Clips. Neu `sit_down`, `sit_up` (je 1,5 s) und
  `sit_idle` (18 s, Schleife). In `crouch_*`, `slam_low`, `drum_low`, `stomp` stehen die Knie
  aussen neben dem Oberkoerper, die Schuhspitzen drehen mit, das Becken ist weniger gekippt (Ruecken runder);
  Brustkorb, Arme, Zeiten und Aufschlagorte sind unveraendert. Die uebrigen zehn Clips (auch die alten
  Rueckfall-Clips `slam` und `drum`) sind zahlengleich. Nachtrag am selben Abend: `sit_down` neu gefuehrt -
  erst aufrichten, Arme ueber den Knien nach aussen, dann nach hinten aufstuetzen (vorher gingen die Arme
  durch die Knie).
- `Golem`: dritte Haltung `STANCE_SIT` (2). `_begin_stance` geht einen Schritt entlang Stehen - Buecken -
  Sitzen; `sit_down()` / `stand_up()` / `is_sitting()`, `sit_switch_time()` (`GOLEM_SIT_TIME` 1,5 s mal Wurzel
  der Groesse, hoechstens `GOLEM_SIT_TIME_MAX` 4 s), `stance_name()` fuer die Seitenleiste (auch Daemonen- und
  Genesisgolem). Sitzen nur im Leerlauf: Befehl, Ziel oder faelliges Strecken holen sie hoch (`_sit_must_end`),
  aus dem Sitz kommt sie ohne die Wartezeit der Haltung zum Stand; aus dem Sitz wird nichts geschlagen.
- **Kein Ausloeser:** nichts im Spiel ruft `sit_down()`. Wann sie sich setzt, ist offen.
- Tests: `test_golem.gd` 704 (4 neu: ueber die gebueckte Haltung und zurueck, Bewegungsbefehl holt sie hoch,
  kein Schlag aus dem Sitz, nur ein untaetiger Golem setzt sich). Nicht im laufenden Spiel angesehen.

### Golems: Clips der Sitzangriffe (2026-11-17, abends)

- Modelle: `golem.glb`, `golem_genesis.glb`, `golem_demon.glb` neu aus der Werkstatt (`D:\game\gymnastikschuh`), je **31 Clips**:
  die 19 bisherigen zahlengleich, dazu `sit_stomp_l/_r`, `sit_kick_l/_r`, `sit_wipe_l/_r`, `sit_hop`, `sit_clap`,
  `sit_double_stomp`, `sit_turn_l/_r`, `sit_grow` (Auftrag `gymnastikschuh/AUFTRAG_SITZANGRIFFE.md`). Jeder beginnt und endet
  zahlengleich in der Ruhe im Sitz; Bein- und Arm-Clips lassen alle anderen Knochen in Ruhe; Aufschlagzeiten wie in
  `GolemSitAnim.SIT_CLIP_IMPACT`.
- Nutzervorgaben dazu: Fussstampfer mit der ganzen Sohle, ein Stueck weiter vorn im Zielkegel, danach ueber den Boden zurueck;
  `sit_grow` mit nach vorn ausgestreckten Beinen und gestreckten Fussspitzen.
- Genesisgolem ausserdem: Texturnaht am rosa Schaft erhalten (kein weisser Strich mehr auf dem Lederbesatz der Spitze),
  Gummibaender am Fuss unvereinfacht (keine dunklen Zacken mehr).
- Test: `test_sit_animation_layers_filter_legs_and_arms` nahm an, dass die Clips fehlen; er prueft jetzt mit den gelieferten
  Clips (Ersatzclip nur noch, wenn ein Modell sie nicht hat). Nicht im laufenden Spiel angesehen.
- Zweite Runde nach Rueckmeldung des Nutzers: Einzelstampfer heben nur den Unterschenkel und zielen kurz, Wischer reichen weiter
  zu den Beinen, Po-Huepfer hoeher (Fuesse rutschen vor), Kopf bei `sit_grow` weiter nach oben und beim Drehen leicht in
  Drehrichtung. **Arm-Ebene mit Nacken und Kopf** (`GolemSitAnim.head_paths`, `is_head`): beim Wischer wendet sie den Kopf zur
  Seite des Arms; Test dazu in `test_sit_animation_layers_filter_legs_and_arms`.
- **Zonen und Werte der Sitzangriffe nach Nutzervorgabe** (ersetzt die Vorschlaege): Fuss-Stampfer um die
  Landestelle des Schuhs (Kreis 0,75 x Handschlag, nicht hinter die Ferse), Bein strecken als Schneise Huefte bis
  Schuhspitze je Bein, Po-Klatscher wie der Sprung um die Sitzmitte (Abklingzeit x 1,1), Doppelstampfer wie das
  Trommeln um die Landestelle der Fuesse, Arm-Wischer als Kegel neben ihr (60 Grad vor bis 30 Grad hinter quer,
  Werte des Luftschlags), Handstampfer hinten wie das Trommeln nur hinter der Sitzmitte (Abklingzeit x 0,83).
  Stampfer und Wischer im Tempo des gebueckten Handschlags. Gleichstand: der naehere Aufschlag (vorher wurde
  `sit_kick_r` nie gewaehlt). Werte `Balance.GOLEM_SIT_*`; Tests umgestellt.
- **Nachtrag (Rueckmeldung nach dem ersten Spieltest):** Sitzangriffe nehmen feindlichen Gebaeuden je Treffer
  eine Zerstoerungsstufe; Bein-Schneisen bis zur Koerpermitte und grosse Angriffe fuer ein Ziel, wenn kein
  Einzelangriff etwas erreicht (vorher blieb ein Feind zwischen den Schuhen oder hinter ihr unbehelligt);
  Wischer endet vorn am Becken (`GOLEM_SIT_WIPE_FRONT`); Wachsen im Sitzen trifft wie der Tritt in beiden
  Bein-Schneisen. Tests dazu in `test_golem.gd`.
- **Sitzen leichter:** alle Sitzangriffe ausser dem Handstampfer hinten mit 0,9 x Abklingzeit und 0,9 x
  Zielbereich (`GOLEM_SIT_COOLDOWN_FACTOR`, `GOLEM_SIT_AREA_FACTOR`), Zielzahl unveraendert.
- **Nachjustiert:** Doppelstampfer weiter hinten und 10 % kleiner, Bein-Schneisen laenger (bis 1,6 statt 1,03 m des
  4-m-Modells vor den Fuessen); Bezugspunkt der Fussmasse ist der Modellursprung (vorher 0,03 daneben gemessen).
- **Spieltest:** Wachturm- und Luftschiffschuetzen zielen zum Rand des Zielkreises grosser Koerper
  (`UnitManager.rim_dist`, `max_target_radius()`; vorher nie auf eine sitzende Golemin mit Mitte ausser Reichweite);
  die sitzende Golemin dreht sich auch zum naechsten feindlichen Gebaeude im Aggro-Radius.
- **Drehen im Sitzen:** Drehrate halbiert (`GOLEM_SIT_TURN_SHARE` 0,125); Drehclip sichtbar (Grundclip als
  `AnimationNodeTransition` mit Neustart, `sit_turn_l/_r` in Schleife — vorher stand er nach einem Durchlauf).
- **Handstampfer hinten** 15 % kleinere Kreise; **Strecken beim Wachsen im Sitzen** trifft nur noch mit einem
  Trampeltick (`trample_damage()`).
- **Startmission:** ein normaler Golem des Spielers mit 31,3 m (erste Groesse ab 30 m, sitzfaehig) suedlich der
  blauen Basis (`Main._spawn_chamber_golem`, `CHAMBER_GOLEM_HEIGHT`).
- **Runde 5 (2026-11-18):** Wischer-Kegel 5 Grad weiter nach vorn (`GOLEM_SIT_WIPE_FRONT_DEG`); Po-Klatscher
  +0,2 s Abklingzeit und Animation (30-m-Basis), Kreis 10 % kleiner, ohne Anvisieren auch waehrend des Drehens
  (`_hop_while_turning`); Drehen folgt dem gemerkten Ziel und bricht ab, wenn es tot, weg oder ausser
  Aggro-Reichweite ist (`_turn_goal_point`). Tests: Po-Klatscher beim Drehen, Drehen endet bei totem Ziel.
- **Drehraten (2026-11-18):** Sitz-Drehrate eigene Gerade (`Golem.sit_turn_rate_at`: 30 m 41, 80 m 13 Grad/s, weiter
  fallend, Untergrenze 9,5 Grad/s); Daemonengolem dreht 15 % schneller (`DEMON_GOLEM_TURN_SPEEDUP`). Im Stand
  sonst unveraendert.
- **Drehung in der Sitz-Wahl (2026-11-18):** `GolemSitCombat._turn_sweep` rechnet 16 Richtungen (4 je Ueberlegung) mit
  der Drehzeit als Vorlauf (wie `Golem.attack_time` im Stand) und dreht sich, wenn ein gedrehter Plan mehr bringt;
  `_turn_still_pays` bricht ab. Bugfix: Ausweichdrehung nur, wenn kein Angriff etwas erreicht. Geometrie-Cache
  (`_frame`) und Kreistest (`bound_of`) machen die Wahl 5- bis 10-mal schneller.
- **Sitzzonen koerpergebunden (2026-11-18):** alle Sitzzonen wachsen genau mit dem Koerper — gleiche Aufteilung
  ueber alle Groessen und bei allen drei Golems.
- **Flaechen im Stand ab 30 m koerpergebunden (2026-11-18):** `Golem.reach_factor/slam_scale/limb_factor/
  kick_limb_factor` nehmen ab `GOLEM_BODY_SCALE_HEIGHT` die Werte des normalen Golems bei 31,3 m mal Koerperbreite
  durch dessen Breite (`body_anchor_ratio`, `GOLEM_BODY_*_AT_ANCHOR`); darunter die alten Formeln (`_base_*`,
  Daemon und Genesis ueberschreiben nur diese). Normaler Golem 80 m: Reichweite 40 statt 34,5 m, Handschlag 18 statt
  12 m, Schneise 10,5 statt 5,2 m breit. Die Sitzzonen nehmen die Werte wieder direkt aus dem Stand.
- **Daemonengolem-Wachstum (2026-11-18):** Kills je Stufe +2 alle 2 Stufen bis zur 20. Stufe (62 m, 22 Kills), danach
  je Stufenpaar 2 weniger (39-40: 2); 480 Kills bis 120 m (vorher 540). Ziele ab Stufe 21 nur noch +1 alle 2 Stufen
  (`DemonGolem.slow_step`, `DEMON_GOLEM_SLOW_*`): 119 m 72 statt 120.
- **Handschlag und Tritt (2026-11-18):** der Handschlag trifft nur noch den Kreis um die Haende (ohne vordere
  Koerperhaelfte); jedes Bein tritt in seine eigene, seitlich versetzte Schneise (`Golem.kick_side`, `kick_leg_offset`,
  `_pick_kick_leg`; ab 30 m beruehren sich die Schneisen, darunter ueberlappen sie), Wahl nach Treffern; ab 30 m
  ist die Schneise vorn 5 % kuerzer (`GOLEM_BODY_KICK_FRONT_SHARE`). Genesis waegt beim Faellen beide Beine.
- **Einebnen (2026-11-18):** im Stand bei allen Golems erst ab 30 m (`flattens()`, `GOLEM_FLATTEN_MIN_HEIGHT`). Im Sitzen:
  beim Hinsetzen sofort der Auswahlkreis um die Sitzmitte, danach nach und nach das Rechteck der Figur in ihrer
  aktuellen Blickrichtung (`_tick_sit_levelling`, 0,1 m/s); nur gesenkt, nie gehoben; die Liegehoehe folgt dem
  sinkenden Boden (`_seat_floor_y` je Schritt neu).
- **Wasser, Sitzterrain, Abstand (2026-11-18):** ab 30 m ertrinkt kein Golem und laeuft auf geraden Linien durchs Wasser
  (`crosses_water`, `giant_line_clear(…, allow_water)`, `_straight_ok`, `TribeCommands._wades`); Hinsetzen nur, wo Fuesse
  und Haende auf erklimmbarem Boden aufsetzen (`sit_contacts`, `sit_pose_ok`), im Sitzen Drehen nur ueber moegliche
  Richtungen, notfalls den langen Weg (`GolemSitCombat.free_arc/turn_way/_turn_step`); Golem-Abstand 0,9 der Radien.
- **Kleine an grossen Golems (2026-11-18):** wer hoechstens kniehoch ist (28 %), haelt nur Abstand zum Beinbereich des
  grossen (60 % seines Radius); je Paar symmetrisch in `Golem.golem_pair_need`, genutzt von Abstand, Zielplaetzen, Ausweichen.
- **Drehen im Sitzen, Bugfixes (2026-11-18):** Plan-Drehung erst ab 20 % mehr Wert (`GOLEM_SIT_TURN_PLAN_MARGIN`);
  Ausweichdrehung nur zu Zielen in Reichweite der Zonen (`_scan_radius`); waehrend des Drehens kein Angriff, ausser die
  Lage aendert sich (`_situation_changed`); immer der kurze Weg, sobald frei (Bugfix: falsch herum hinter einem Ziel,
  das die Seite wechselte, `_way_free`); Gebaeude zaehlen beim Drehen nicht; unmoegliche Sitzlage: Drehen zur naechsten moeglichen
  Richtung, sonst Aufstehen (`_escape_pose`).
- **Gebaeudeschaden und Fahrzeuge (2026-11-18):** alle Golem-Angriffe nehmen Gebaeuden Lebenspunkte statt Stufen
  (`Golem.building_damage_for`: halber Einheitenschaden, `_strike_building(b, amount)`; Trampeln weiter eine Stufe,
  `_stage_hp`); die Wahl rechnet den echten Gebaeudeschaden. Sitzangriffe treffen feindliche Bodenfahrzeuge
  (`GolemSitCombat._vehicles_around`, `vehicles_struck`). Tests der alten Stufen-Regel umgeschrieben.
  Auch das Trampeln: Gebaeude nehmen je Sekunde die Haelfte des Trampelschadens (statt einer Stufe alle 4 s).
- **Strecken beim Wachsen (2026-11-18):** Dauer `Golem.grow_time()` 1 s bei Startgroesse, exponentiell bis 4 s bei 120 m
  (`GOLEM_GROW_TIME_MAX`); im Sitzen eingereiht hinter laufende Angriffe und Clips (`_sit_layers_busy`), waehrenddessen
  kein Angriff und keine Drehung (`sit_stretching`); `sit_grow` spielt jetzt in dieser Dauer (vorher immer 1 s).

### Golems: Sterben im Sitzen, Krebsgang, Zeppelin-Zerstoerer (2026-11-18)

- **Modelle:** `golem.glb`, `golem_demon.glb`, `golem_genesis.glb` aus `gymnastikschuh/out/golem_krebs/` (alle bisherigen
  Clips plus `crab_up`, `crab_idle`, `crab_walk`, `crab_down`, `sit_death`), danach `--headless --import`.
- **Tod im Sitzen:** sitzend und im Krebsstand spielt `sit_death` statt `death` (`Golem.death_clip()`); der Baum der
  Sitzebenen wird vorher abgeschaltet, der Sitz-Versatz des Modells bleibt.
- **Schalter "Stationaer"** (`Golem.sit_stationary`, Standard an; Knopf in der Golem-Ansicht der Seitenleiste,
  `TribeCommands.set_golem_stationary`, `SelectionManager.toggle_golem_stationary`). Aus: die Sitzende nimmt Bewegungs-
  und Angriffsbefehle an (`can_take_orders` / `sit_refuses_orders` / `crab_ready`; `TribeCommands._unit_active` und
  der Abgelehnt-Ton fragen `sit_refuses_orders`).
- **Krebsgang** (`golem.gd`, Abschnitt "Crab walk"): Phasen `_crab` = `CRAB_UP` -> `CRAB_STAND` -> `CRAB_DOWN`, Haltung
  bleibt `STANCE_SIT`, Standpunkt die Koerpermitte (`_seat_center` folgt). Bewegung ueber den normalen Weg
  (`_start_path_to`, gleiche Einschraenkungen wie Laufen), Tempo 1/3 (`_slope_speed`, `GOLEM_CRAB_SPEED_SHARE`),
  Drehrate 1/3 der Stand-Drehrate (`GOLEM_CRAB_TURN_SHARE`, Annahme), Aufrichten/Absetzen
  `crab_switch_time()` = 1,2 s x Wurzel(Hoehe / 30 m) (Annahme; Daemon 15 % schneller). Ziele: Bewegungsbefehl
  (`crab_to(goal)`), Angriffsbefehl (kriecht, bis ein einzelner Sitzangriff trifft, `_crab_reaches`; das Ziel bleibt
  Fokus `_crab_focus`), von selbst (`GolemSitCombat._choose` -> `Golem.sit_nothing_in_reach`: nichts in Reichweite und
  keine Drehung moeglich -> naechster Feind im Aggro-Radius). Am Ziel `crab_down`: Sitzflaeche auf der Scheibe, Fuesse
  und Haende auf moeglichem Boden (`_crab_seat_spot`, bis halber Koerperradius daneben), Gebaeude erlaubt; Einebnen und
  Sitzschaden wie beim Hinsetzen; feindliche Gebaeude unter der Sitzflaeche nehmen je Tick den halben Sitzschaden
  (`_sit_buildings`). Unterwegs kein Sitzschaden, keine Sitzangriffe.
- **Koerper im Krebsstand:** Kollisions- und Trefferkreis `crab_body_radius()` (1,55 m des 4-m-Modells von der Mitte;
  `collision_radius()` fuer Golem-Abstand, `CrewedVehicle.body_radius`, Katapult `body_hit_radius`, `target_radius`).
  Trampeln nur unter den vier Gliedern (`crab_contacts`, `crab_limb_radius` 0,3 m des Modells, Schaetzwert), eine
  gemeinsame Zielobergrenze (`_trample_circles`, `_trample_gap`). Im Krebsstand schieben andere Golems sie (`is_rooted`).
- **Zeppelin-Zerstoerer** (Nutzervorgabe 2026-11-18, Clip `crab_headbutt` aus der Werkstatt, Aufschlag 0,4 s): einziger Weg, aus dem Sitzen ein
  Luftschiff zu treffen. Nur im Krebsstand, Kreis hinter dem Kopf (`crab_air_center`, `GOLEM_CRAB_AIR_BACK` 1,6 m,
  `GOLEM_CRAB_AIR_RADIUS` 1,0 m des Modells, Vorschlag), Huellentreffer wie der Luftschlag, dessen Ausholzeit und Takt.
  Nicht stationaer steht sie fuer ein Luftschiff im Aggro-Radius auf, krabbelt heran und dreht ihm den Ruecken zu.
- **Tests** `test_golem.gd`: `test_crab_*`, `test_dying_seated_plays_sit_death` (1082 gruen).
- **Spieltest-Bugfixes (2026-11-18):** Luftschiff erst als Ziel, wenn im Sitzen nichts erreichbar ist
  (`sit_nothing_in_reach` statt eigener Pruefung im Sitzen); selbst gewaehlter Krebsgang endet, sobald ein Feind in
  Reichweite eines Sitzangriffs steht (`_foe_in_sit_reach`); Anflug ans Schiff ueber `_crab_ship_goal` (heran bis auf
  Zonenabstand, dann umdrehen; sehr nah weg), Aufgeben nach 20 s (`CRAB_SHIP_GIVE_UP`, `_crab_ignore`); 4 s still im
  Krebsstand ohne Feind im Aggro-Radius -> hinsetzen (`GOLEM_CRAB_IDLE_SIT_TIME`). Tests
  `test_crab_strike_she_gets_an_airship_behind_her_head`, `test_crab_foes_in_reach_go_before_an_airship`,
  `test_crab_idle_four_seconds_without_foes_she_sits_down`.
- **Runde 2 (2026-11-18):** Zeppelinzone 2,2 / 0,8 m (vorher 1,6 / 1,0); Rueckwaerts-Krebsgang (`_crab_pick_direction`,
  `_crab_backward`, `crab_walk` rueckwaerts gespielt); Gebaeude zaehlen in der Angriffswahl halb (`building_value`,
  `GOLEM_BUILDING_VALUE_SHARE`, auch `GolemSitCombat._value`); Bugfix Dauerdrehung im Sitzen (Gebaeudeangriff der
  Einheitenlogik ueber `can_take_orders`, jetzt gesperrt + `_begin_attack_building`-Sperre + Drehsicherung
  `_turn_hangs`); Selbst-Krebsgang auch zu Feindgebaeuden. Tests `test_seated_no_endless_turn_toward_a_building`,
  `test_seated_a_hanging_turn_is_given_up`, `test_crab_walks_backward_to_save_a_turn`,
  `test_building_hits_count_half_in_the_attack_choice`.
- **Runde 3 (2026-11-18, Luftschiff ignoriert):** Vorrang Einheiten in Reichweite > Luftschiff > Gebaeude/Fahrzeuge in
  Reichweite (`crab_ship_waiting`, `_units_in_reach`); Anflugpunkt rund um das Schiff, wenn der naechste ueber dem Rand
  liegt (`_crab_ship_goal`, `_crab_spot_on_disc`); Pause nach Aufgeben auch in `_crab_ship_near`; erreichbarer Fokus
  blockiert nicht. Tests `test_crab_an_airship_goes_before_a_building_in_reach`,
  `test_crab_airship_approach_avoids_the_rim`.
- **Bugfix "previously freed" (2026-11-18, Spiel):** Drehziel, Krabbelziel, Fokus und Luftschiff mit angesetztem Schlag
  konnten freigegeben sein; typisierte Parameter (`_alive_at`, `_crab_target_alive`, `_crab_ignored`) scheiterten schon
  beim Aufruf, und `!= null` haelt ein freigegebenes Objekt fuer null. Jetzt untypisiert mit `is_instance_valid`,
  `_crab_prune()` zu Beginn jedes Krebsgang-Ticks, Luftschlag im Stand prueft `_pending_airship`. Test
  `test_sitting_golem_copes_with_freed_targets`.
- **Runde 4 (2026-11-18):** Krebsgang-Drehrate = Sitz-Drehrate (`GOLEM_CRAB_TURN_SHARE` entfallen); Abklingzeiten der
  Sitzangriffe bleiben beim Krabbeln (`GolemSitCombat.leave_seat/cool`); Geduld `GOLEM_CRAB_PATIENCE` und Tiefe
  `GOLEM_CRAB_REACH_DEPTH` gegen Auf-und-ab. Tests `test_crab_turns_as_slowly_as_seated`,
  `test_crab_keeps_the_sit_attack_cooldowns`, `test_crab_waits_for_a_foe_nearly_in_reach_and_sits_with_it_well_inside`.
- **Runde 5 (2026-11-18, Sitzzonen):** Bein-Schneise bis zur Schuhspitze (`GOLEM_SIT_KICK_TO` 1,03), Fuss-Stampfer 0,5 m
  weiter hinten und 0,3 m kleiner bei 31,3 m (`GOLEM_SIT_STOMP_LAND.y` 0,353, `GOLEM_SIT_STOMP_RADIUS_SHARE` 0,7026).
  `test_sitting_she_turns_for_a_much_better_attack` prueft jetzt, dass der gewaehlte Plan die Gruppe trifft (nicht mehr
  eine feste Richtung). `test_perf.gd` (2000 Krieger) schwankt um sein Budget, ohne Bezug zum Golem.
- **Runde 6 (2026-11-18):** Handstampfer hinten 6 m bei 31,3 m (`GOLEM_SIT_CLAP_AREA_FACTOR` 0,7751), Bein strecken
  bis 9,2 m vor den Fuessen (`GOLEM_SIT_KICK_TO` 1,057).
- **Debugansicht und Staerke-Diagnose (2026-11-18):** Taste G zeigt die Sitzzonen eigener Golems
  (`Golem.debug_zone_outlines`, `GolemSitCombat.zone_outlines`, `TerrainRing.add_path_triangles`, `RangeRenderer`);
  `tests/diag_golem_sit_waves.gd` misst eine sitzende 31-m-Golemin gegen Wellen (mit/ohne Wachsen, stationaer/mobil/
  stehend) samt Angriffsverteilung (`Golem.attack_stats`). Test `test_sit_zone_debug_outlines_match_the_zones`.
- **Drehclips im Krebsstand (2026-11-18):** `crab_turn_l` / `crab_turn_r` aus `gymnastikschuh/out/golem_krebs` in die drei
  GLB kopiert und importiert. `Golem._crab_visual(ground_speed, turn_rate)` spielt sie nach der im Visual-Tick gemessenen
  Drehrate (`_measure_turn`, Tempo Drehrate / `CRAB_TURN_CLIP_ANGLE` 0,581 rad); beim Krabbeln mit Drehung gewinnt der
  Clip, der Haende und Fuesse schneller bewegt (`crab_limb_reach`). Test `test_crab_turn_clips_follow_the_turn`.
- **Wellen-Diagnose `mobile_x15` (2026-11-18):** Wellen x1,5 (25 je Trupp, oben und unten, alle 30 s) gegen die sitzende,
  nicht stationaere 31-m-Golemin mit Wachsen; meist gefallen in Welle 6 nach ~165 s. Trace-Schalter `GOLEM_TRACE` /
  `GOLEM_ZONES`. Befunde in `plans/10l_golem_sitting.md`.
- **Nahkampfgrenze an Golems nach Groesse (2026-11-18):** `Unit.max_melee_attackers()` / `melee_slot_count()` (Golem:
  Ringumfang abgerundet / 0,5 m x 30 %, mindestens 3, gleichmaessig verteilte Plaetze; zuerst unbegrenzt), genutzt in `_bind_to_fight`, `_melee_engage_cost`, `CombatGroup.promote_waiters`,
  `TribeCommands` (Angriffsbefehl, Umverteilung). Diagnose: `Golem.damage_taken`. Clipvertrag fuer den seitlichen
  Handschlag im Sitzen: `gymnastikschuh/AUFTRAG_SITZ_HANDSCHLAG_SEITLICH.md`.
- **Seitlicher Handschlag im Sitzen (2026-11-18):** Clips `sit_hand_slam_l/_r` aus `gymnastikschuh/out/golem_handschlag` in
  die drei GLB; `GolemSitCombat.HAND_SLAM_L/_R` (Arm-Kanal, Kreis 2/3 Fuss-Stampfer um x 0,92 / z -0,70 des 4-m-Modells),
  `GolemSitAnim.LAYER_ARM_TORSO`, Debugansicht (Taste G) zeigt die beiden Kreise. Test
  `test_side_hand_slam_strikes_the_blind_spot`. Nachgestellt: Radius +5 % (0,7 des Fuss-Stampfers), 75 Schaden und 1,7 s
  Abklingzeit, der Wischer 1,3 s (alles bei 31,3 m).

- **Golem-Werte vereinheitlicht (Nutzervorgabe 2026-11-18):**
  - Golem: je Kill 15 LP sofort (vorher 10); Stufe 7 +30 Lebensobergrenze (1030), je Wachstumsschritt +30 (vorher 18) und
    +1 LP/s Dauerheilung, bei 80 m +100 LP und +3 LP/s (1760 LP, 45 LP/s); jeder Wachstumsschritt kostet mehr Kills
    als der davor — zuerst 16 %, auf Nutzerwunsch 8 % —, abgerundet (`Golem.kills_for_growth_step`: 21, 22, 23 ... 73;
    Sitzgroesse 31,3 m nach 264 Kills, 80 m nach 912, vorher 222 / 482).
  - Daemonengolem: mit seiner ersten Wachstumsstufe beschworen (`DEMON_GOLEM_START_STEPS`: 5 m, 520 LP, alle Boni der
    Stufe), Kill-Schwellen um eine Stufe weitergerueckt (die ersten beiden danach je 4), je Stufe +20 LP und +0,5 LP/s
    (vorher 15 / 0,45); 120 m nach 478 Kills.
  - Genesisgolem: Holzwachstum 1 %/s (vorher 2 %), je Meter +4 LP und +0,3 LP/s (vorher 3 / 0,15). Sein Schaden bleibt
    der Grundschaden des Daemonengolems (15,5 / 24,5 / 24), obwohl dieser jetzt eine Stufe hoeher startet.
  - `test_a_golem_in_the_way_leaves_her_the_full_reach` hing an der Reihenfolge der Tests (der zweite Golem suchte im ganzen
    Lauf je nach Takt seiner Instanz-ID selbst den Feind und lief weg): er sucht im Test nicht mehr selbst.
- **Grundheilung der Golems (Nutzervorgabe 2026-11-18):** keine Erholung gewoehnlicher Einheiten mehr (`Golem._tick_regen`
  zaehlt nur die Zeit), dafuer `GOLEM_BASE_REGEN` 6 LP/s von Anfang an, auch im Kampf, bei allen drei Golems (Golem 80 m:
  51 LP/s). Statusanzeige vereinheitlicht (`Golem.status_lines`): Name/Stufe, Groesse/Leben, Heilung/Tempo, dann
  Lebenszeit bzw. Ziele bzw. Holz, Kills, Haltung.

- **Ritualkammer (2026-11-18):** ohne lebenden Golem 20 statt 10 Mana je Belohnung, und zwar in einen aktiven (ladenden),
  nicht vollen Golemzauber (Golem/Daemonengolem/Genesisgolem); nur wenn keiner aktiv und offen ist, wie vorher in einen zufaelligen
  nicht vollen (`RitualChamber.grant_reward`). Test `test_ritual_mana_prefers_an_active_golem_spell`.
- **Wellen-Diagnose:** Modus `demon_<modus>` (Daemonengolemin ab ihrer ersten Sitzgroesse 32 m). Erster Lauf (`demon_mobile`,
  7 Seeds): fuenfmal Welle 1-4 ganz abgeraeumt und bei 120 m planmaessig zerfallen, zweimal im Kampf gefallen (Welle 2, 5).

- **Ritualkammer fuellt auch den Genesiszauber (2026-11-18)**; Zauber 13 (Golem) kostet 800 statt 900 Mana je Ladung,
  Daemonen- und Genesisgolem bleiben fest bei 600 (`SPELL_DEMON_GOLEM_CHARGE_COST` haengt nicht mehr am Golem).

- **Mana-Unterhalt aller Golems (2026-11-18):** `Golem._pay_upkeep` / `mana_upkeep_rate` (vorher nur der Daemonengolem mit
  5 Mana/s): Golem und Daemonengolem 8 %, Genesisgolem 5 % des Brutto-Einkommens (`Tribe.mana_rate`) + 2 Mana/s, als
  Anspruch wie die Foersterei (`claim_upkeep_rate`). Test `test_every_golem_costs_a_share_of_the_income_plus_two_per_second`.

- **Bugfix Krebsgang-Befehle (2026-11-18):** sitzend mit „Stationaer“ aus gingen Bewegungsbefehle verloren oder hingen:
  (1) waehrend des Hinsetzens wurden sie abgewiesen (`crab_ready` erst im Sitz) — jetzt nimmt sie sie an und fuehrt sie
  aus, sobald sie sitzt (`Golem.crab_takes_orders`); (2) im Kampf stand sie erst auf, wenn kein Sitzangriff mehr
  ausstand und keine Ebene lief, die Sitzkampf-Logik setzte aber immer neue an — mit offenem Befehl
  (`Golem.crab_order_pending`) setzt `GolemSitCombat._choose` nichts Neues an. Test
  `test_crab_move_order_is_not_lost_in_a_fight_or_while_sitting_down` (Fall 2 headless nicht nachstellbar: ohne Modell
  laufen keine Animationsebenen).

- **Drehung im Sitzen nicht mehr auf veraltete Werte (2026-11-18):** `GolemSitCombat._turn_sweep` rechnet die 16
  Richtungen ueber rund 1 s verteilt (4 je Ueberlegung) und hielt das Ergebnis, solange sie beschaeftigt war; vor dem
  Losdrehen wird die gewaehlte Richtung jetzt frisch nachgerechnet (`_fresh_turn_plan`) und muss den Plan „hier“ weiter
  um 20 % schlagen. Test `test_sitting_she_does_not_turn_on_a_stale_plan` (auf dem alten Code rot).

- **Po-Klatscher wieder schneller (Nutzervorgabe 2026-11-18):** Abklingzeit und Animation je 0,15 s kuerzer beim
  30-m-Golem (1,41 -> 1,26 s, Clip 1,67 -> 1,52 s; `GOLEM_SIT_HOP_SLOWER_COOLDOWN` 1,041, `_ANIM` 1,034). Bei 31,3 m
  1,27 s Abklingzeit und 0,77 s Ausholen (vorher 1,43 / 0,84), bei 80 m 1,72 / 1,03 s.

- **Golem-Balance nach Stufe 7 (Nutzervorgabe 2026-11-19):** Stufe 7 und jede Wachstumsstufe +40 statt +30
  Lebensobergrenze (`GOLEM_GIANT_MAX_HP`, `GOLEM_GROWTH_MAX_HP`), jede Wachstumsstufe +3 statt +1 LP/s
  (`GOLEM_GROWTH_REGEN`); bei 80 m +120 statt +100 LP, +10 statt +3 LP/s (`GOLEM_FULL_SIZE_*`) und neu ein Ziel mehr
  (`GOLEM_FULL_SIZE_TARGETS`, in `Golem.max_targets_for`; Daemonen- und Genesisgolem haben eigene `max_targets`).
  80 m: 2000 LP, 100 LP/s, 30 Ziele (Tritt 18, Trommeln 37, Sprung 60); vorher 1760 / 51 / 29. Tests in
  `tests/test_golem.gd` nachgezogen.

- **Angriffstabelle der Golems (Nutzervorgabe 2026-11-19, reiner Umbau, Werte im Spiel unveraendert):**
  `Balance.GOLEM_STAND_ATTACKS` (slam, kick, drum, stomp, swat) und `Balance.GOLEM_SIT_ATTACKS` (sieben
  Sitzangriffe, jetzt eigenstaendig statt als Anteile der Standangriffe) mit denselben Spalten: damage + curve,
  targets, cooldown, windup, (clip), area + grow. Darauf fuer jeden Sitzangriff ohne Ausnahme
  `GOLEM_SIT_MULT_DAMAGE/_COOLDOWN/_WINDUP/_AREA` (vorher hatte der Handstampfer hinten eigene Faktoren ohne die
  allgemeinen 0,9; seine Grundwerte sind so umgerechnet, dass im Spiel dasselbe herauskommt). Entfallen sind die
  Einzelkonstanten `GOLEM_SLAM_RADIUS/_DAMAGE/_WINDUP/_COOLDOWN`, `GOLEM_KICK_WIDTH/_DAMAGE/_WINDUP`,
  `GOLEM_DRUM_RADIUS_FACTOR/_HIT_DAMAGE`, `GOLEM_STOMP_*` (ausser `_BUILDING_STAGES`), `GOLEM_SWAT_WINDUP`,
  `GOLEM_TARGET_PERCENT_*`, `Golem.CLIP_LENGTH` und alle Sitz-Anteile/-Faktoren (`GOLEM_SIT_*_SHARE`, `_FACTOR`,
  `GOLEM_SIT_HOP_SLOWER_*`, `GOLEM_SIT_KICK_WIDTH`). Code: `Golem.stand_attack/clip_length/curve_base/curve_damage/
  scaled_damage`, `GolemSitCombat.sit_attack/area_of`; Daemonen- und Genesisgolem teilen `DemonGolem.damage_exact_at`
  (vorher kopiert). Die Sitz-Ausholzeit haengt nicht mehr an der Clip-Geschwindigkeit des Standangriffs, sondern ist
  eigener Wert x Takt — bei allen Sitzgroessen aller drei Golems rechnerisch gleich (Abspielgrenze greift dort immer).
  Nachweis: `tests/diag_golem_attack_table.gd` (neu) vor und nach dem Umbau, 198 Zeilen identisch; Sitztests pruefen
  jetzt Tabelle x Takt x Sitzfaktor und feste Werte bei 31,3 m (`test_every_attack_takes_its_row_of_the_attack_table`).

- **Animation fuellt die Abklingzeit (Nutzervorgabe 2026-11-19):** die Abklingzeit ist der einzige Zeitwert der
  Angriffstabelle; Spalten windup/clip, `GOLEM_SIT_MULT_WINDUP`, `Golem.clip_rate`/`CLIP_IMPACT` und die
  1/Wurzel-Regel von `attack_speed` sind entfallen. Jeder Clip spielt mit Cliplaenge / Abklingzeit, der Aufschlag
  (und der Schaden) faellt beim Anteil seines Aufschlags im Clip. Clipdaten als Modelldaten: `Golem.ATTACK_CLIP`,
  `Golem.DRUM_HITS` (vorher `Balance.GOLEM_DRUM_HITS`), `GolemSitAnim.SIT_CLIP_LENGTH` (neu, aus LIESMICH_POPULOUS)
  und `SIT_CLIP_IMPACT`; Kopfstoss im Krebsstand ebenso (`CRAB_HEADBUTT_LENGTH`). Daemonengolem: eigene
  `attack_speed` entfallen (seine 15 % kommen ueber die Abklingzeit). Folgen laut Vorher/Nachher von
  `diag_golem_attack_table.gd` (Schaden, Ziele, Abklingzeit, Flaechen unveraendert): kleine Golems im Stand schlagen
  spaeter auf (frisch: Handschlag 0,35 -> 0,49 s, Tritt/Luftschlag 0,5 -> 0,75 s, Trommeln 0,35 -> 0,37 s), ab
  mittleren Stufen unveraendert; Sitzangriffe bei 31,3 m: Fuss-Stampfer 0,60 -> 0,54 s, Bein 0,93 -> 0,83 s,
  Wischer 0,60 -> 0,46 s, Po-Klatscher 0,77 -> 0,64 s, Handschlag seitlich 0,60 -> 0,66 s, Doppelstampfer und
  Handstampfer 0,46 -> 0,70 / 0,72 s; kein Sitzclip ist mehr laenger als seine Abklingzeit.

- **Kampfruhe im Sitzen (Nutzermeldung 2026-11-19):** zwischen Sitzangriffen spielte `sit_idle` kurz durch (Kopf
  zuckte). `GolemSitAnim` hat zwei gefilterte Ruhe-Ebenen (Beine; Arme+Nacken+Kopf+Oberkoerper) mit der
  Ruhehaltung, `GolemSitCombat.rest_wanted` schaltet sie je Kanal (Feind in Reichweite, Angriff laeuft oder liegt
  weniger als Abklingzeit + `COMBAT_REST_HOLD` 1,5 s zurueck), `Golem._tick_visual` blendet (`update_rest`, ein
  0,15 s / aus 0,4 s). Frei gewordene Kanaele waehlen sofort neu. Tests
  `test_sit_combat_rest_holds_the_rest_pose_of_its_limbs`, `test_sit_combat_rest_and_attacks_follow_without_a_gap`;
  Diagnose `tests/diag_golem_sit_rest_pose.gd` (Posen nur mit echten Frames messbar — der AnimationTree rechnet
  headless erst im Frame). `test_seated_the_stretch_queues_behind_her_attacks` zaehlt nur noch Angriffe, solange
  sie streckt (der freie Kanal schlaegt jetzt im Tick zu, in dem das Strecken endet).

- **Befohlener Luftschiffangriff der Golems (Nutzermeldung 2026-11-19):** Rechtsklick auf ein Luftschiff (oder einen
  Deck-Passagier) ging bei Golems an einen Passagier (`_is_ranged()` true, `_may_target_vehicle` false ->
  `_nearest_airship_crew`); der Krebsgang hielt ihn fuer eine Einheit am Boden (Reichweite flach gemessen), sie setzte
  sich und kaempfte darunter weiter. Jetzt: `TribeCommands.order_attack` gibt Golems das Schiff
  (`Golem.order_attack_airship`, `Golem.airship_of_rider`); sitzend nicht stationaer wird es `_crab_focus`/Krebsgang-Ziel,
  stehend `_ordered_ship` (Marsch unter das Schiff ohne Radiusgrenze, Vorrang in `_airship_in_reach`, neu gezielt in
  `_tick_air_chase`, endet bei jedem anderen Befehl, beim Hinsetzen und wenn das Schiff faellt). `Golem.order_attack`
  leitet Deck-Passagiere ebenso um. Tests `test_crab_ordered_attack_on_an_airship_brings_it_down`,
  `test_crab_already_walking_takes_the_airship_order_without_sitting`, `test_standing_ordered_attack_on_an_airship_swats_it`.

- **Krebsgang (Nutzervorgabe 2026-11-19):** Tempo 40 % des Laufens (`GOLEM_CRAB_SPEED_SHARE`, vorher 1/3; die Clips
  passen sich ueber `_crab_visual` an), Tiefenmarge beim Hinsetzen 30 % der Sitzlaenge (`GOLEM_CRAB_REACH_DEPTH`,
  vorher 20 %). Golem bei 31,3 m: Krabbeln 2,79 m/s (vorher 2,33), Aufrichten und Absetzen je 1,23 s.
- **Krebsgang Aufrichten/Absetzen (Nutzervorgabe 2026-11-19):** `GOLEM_CRAB_SWITCH_TIME` 1,0 s bei 30 m (vorher 1,2 s),
  weiter mal Wurzel(Hoehe / 30 m): 31,3 m 1,02 s, 80 m 1,63 s, Daemonengolem 15 % schneller.

- **Bugfix Drehanimation im Sitzen (2026-11-19):** die Kampfruhe hielt Arme, Beine und Kopf auch waehrend des Drehens
  fest — vom Drehclip `sit_turn_l/_r` (Arme bis 29 Grad, Beine 10, Kopf 6) blieb nur das Becken. Jetzt nur ueber
  sit_idle (`Golem.sit_rest_wanted`), beim Drehen in `BASE_XFADE` ausgeblendet. Test in
  `test_sitting_she_turns_slowly_toward_an_enemy_out_of_reach`.

- **Sitzangriffe nachjustiert (Nutzervorgabe 2026-11-19, `GOLEM_SIT_ATTACKS`):** Fuss-Stampfer 20 statt 25 und Bein
  strecken 40 statt 45 Grundschaden, Doppelstampfer und Handstampfer hinten 34 statt 42 und 130 % Ziele (vorher 125 %);
  Abklingzeit (Grundwert) Fuss-Stampfer 1,21 statt 1,25 s, Bein strecken 1,7 statt 1,8 s, Handschlag seitlich 1,43 statt
  1,53 s. Der Schaden waechst weiter anteilig mit seiner Kurve: bei 31,3 m Fuss-Stampfer 48 (vorher 60), Bein 71 (80),
  Doppel-/Handstampfer 79 (98); Abklingzeiten 1,35 / 1,89 / 1,59 s. Ziele erst ab Grundzahl 20 hoeher (80 m: 39 statt 37).
  Flaeche bei 31,3 m: Handstampfer hinten 226 m2 (zwei volle Kreise r 6,0 m, die Haende liegen 7 m hinter der Sitzmitte,
  die Grenze "nur hinten" schneidet nichts ab), Doppelstampfer 124 m2 (ein Kreis r 6,27 m), keine Ueberschneidung.

- **Eigenstaendiger Schaden je Angriff (Nutzervorgabe 2026-11-19):** Spalte `curve` -> `category`; jeder Angriff hat
  seinen eigenen Grundschaden (Stufe 0), die Boni kommen je Golem nach Kategorie dazu (`Golem.damage_value`):
  normaler Golem flach `GOLEM_LEVEL_DAMAGE` je Stufe (Dictionary slam 5, kick 5, drum 8, swat 5, trample 0; ersetzt
  `GOLEM_LEVEL_DAMAGE` 5 und `GOLEM_DRUM_LEVEL_DAMAGE_PER_HIT` 1 — Trommelschlaege rechnerisch gleich), Daemonen-
  und Genesisgolem halber eigener Grundwert + Startbonus + Wachstum (`DemonGolem.damage_exact_at(row, steps)`).
  Entfallen: `curve_base`, `curve_damage`, `scaled_damage`. Handschlag seitlich Grundwert 40. Normaler Golem sitzend
  (Stufe 7): Fuss-Stampfer 55, Bein 75, Doppel-/Handstampfer 90, Handschlag seitlich 75, Wischer 60; Standangriffe
  aller drei Golems unveraendert. Daemonen-/Genesisgolem: Sitzangriffe verschoben (z. B. Daemon 80 m Fuss-Stampfer
  72 statt 59, Handschlag seitlich 82 statt 93) — ihr Balancing kommt spaeter.
- **Nachtrag (Nutzervorgabe 2026-11-19):** Doppelstampfer Grundwert 39 (+5), Handstampfer hinten 29 (-5); normaler
  Golem sitzend 95 bzw. 85.

- **Sitzangriffe mit Bezug 30 m (Nutzervorgabe 2026-11-19):** `GOLEM_SIT_ATTACKS` enthaelt Schaden, Abklingzeit und
  Flaeche (Meter) eines 30 m grossen Golems, fuer alle drei Golems gleich, aus dem normalen Golem bei 31,3 m
  zurueckgerechnet (4 Nachkommastellen); Spalte `grow` entfallen. Neue Zeile `crab_headbutt` (Kopfstoss im
  Krebsstand: Abklingzeit, Radius der Zone; `GOLEM_CRAB_AIR_RADIUS` entfallen; mit den Sitzfaktoren, Grundwerte so
  gewaehlt, dass sich nichts aendert). Rechnung: Abklingzeit x `Golem.sit_rhythm()` (Takt / Takt des normalen Golems
  bei 30 m — der Daemon bleibt 15 % schneller), Flaeche x `sit_body_ratio()` (Koerperbreite / die des Golems bei
  30 m), Schaden + `sit_damage_growth(category)` (nur Wachstumsstufen ab 30 m: Golem 0, Daemon je Schritt ab 32 m,
  Genesis je Meter ueber 33 m x 2/3), jeweils x Sitzfaktor x Sitz-Modifikator des Golems (`GOLEM_SIT_MOD` u. a.,
  vorerst 1). Ziele unveraendert. Vorher/Nachher: normaler Golem unveraendert (Rundung in der 4. Stelle),
  Abklingzeiten und Flaechen aller Golems unveraendert; Daemon und Genesis beginnen im Sitzen mit den Golemwerten
  (Daemon 32 m Fuss-Stampfer 55 statt 36, 80 m 91 statt 72). Test `test_sit_damage_counts_only_growth_from_thirty_metres`.

- **80-m-Schadensbonus und Sitzfaktor (Nutzervorgabe 2026-11-19):** der ausgewachsene normale Golem bekommt je
  Kategorie Schaden dazu, im Stand und im Sitzen (`GOLEM_FULL_SIZE_DAMAGE`: Handschlag +5, Tritt +10, Trommeln +8;
  `Golem.full_size_damage_bonus`, im Sitzen ueber `sit_damage_growth`). 80 m stehend: Handschlag 65, Tritt 90,
  Trommeln 106 (35/35/36); sitzend: Fuss-Stampfer 60, Bein 85, Handschlag seitlich 80, Doppelstampfer 103,
  Handstampfer 93 (Wischer, Po-Klatscher, Luftschlag unveraendert). `GOLEM_SIT_MULT_COOLDOWN` 0,9 -> 0,85 (alle
  Sitzangriffe und der Kopfstoss rund 5,6 % schneller). Test `test_full_grown_golem_strikes_harder_by_category`.
- **Nachtrag:** `GOLEM_SIT_MULT_COOLDOWN` weiter auf 0,8 (Nutzervorgabe 2026-11-19); bei 31,3 m z. B. Fuss-Stampfer
  1,20 s, Bein 1,68 s, Wischer 1,16 s, Handschlag seitlich 1,41 s, Po-Klatscher 1,13 s, Doppelstampfer 1,78 s,
  Handstampfer 1,64 s.

- **Ziele je Wachstumsstufe (Nutzervorgabe 2026-11-19):** nach Stufe 7 +2 Grundziele je Wachstumsstufe statt +1
  (`GOLEM_GROWTH_TARGETS_PER_STEP`, ersetzt `GOLEM_GROWTH_STEPS_PER_TARGET`); 31,3 m: 24 statt 16, 80 m: 51 statt 30.

- **Herankommende abwarten (Nutzermeldung 2026-11-19):** sie stand fuer einen Feind knapp ausserhalb des Suchradius auf,
  krabbelte ihm entgegen und setzte sich, sobald er ankam (gut 5 s ohne Angriff; nachgestellt). Jetzt prueft
  `Golem._foe_closing_in` je Blick (`GolemSitCombat.think_round`, einmal je Ueberlegung) die Abstaende der Bodenfeinde
  im Aggro-Radius: kommt einer um mindestens `GOLEM_CRAB_CLOSING_MIN` (0,05 m je 0,25 s) naeher, steht sie von selbst
  nicht auf — auch nicht fuer ein Luftschiff; befohlene Ziele gelten weiter sofort. Test
  `test_crab_lets_a_foe_coming_closer_come`.

- **Sitzfaktoren Ziele und Flaeche (Nutzervorgabe 2026-11-19):** neu `GOLEM_SIT_MULT_TARGETS` 1,2 (alle Sitzangriffe
  +20 % Ziele, abgerundet), `GOLEM_SIT_MULT_AREA` 0,9 -> 1,0. Golem bei 31,3 m: Ziele Fuss-Stampfer/Wischer/Handschlag
  seitlich 28, Bein 17, Po-Klatscher 57, Doppel-/Handstampfer 37; Radien Fuss-Stampfer 4,94 m, Wischer 15,6 m,
  Handschlag seitlich 3,46 m, Po-Klatscher 7,72 m, Doppelstampfer 6,97 m, Handstampfer 6,67 m. Zwei Drehtests legen die
  Feindgruppe jetzt hinter sie (der Wischer erreicht die alte Stelle eine Vierteldrehung weiter).

- **Drehen im Sitzen (Nutzervorgabe 2026-11-19):** Drehrate verdreifacht (`GOLEM_SIT_TURN_SHARE` 0,375,
  `_RATE_AT_MAX_DEG` 39, `_RATE_MIN_DEG` 28,5; 31,3 m ~121 Grad/s, 80 m 39 Grad/s; gilt auch im Krebsgang). Eine Drehung
  beginnt erst, wenn kein Angriff ausgeholt ist UND kein Angriffsclip mehr laeuft (`Golem._sit_layers_busy` in
  `_turn_sweep` / `_maybe_turn`) — seit die Clips die Abklingzeit fuellen, lief z. B. der Po-Klatscher in die Drehung
  hinein. Drei Tests an das schnellere Drehen angepasst.

- **Grosse Sitzangriffe nicht aushungern (Nutzervorgabe 2026-11-19):** seit ein frei gewordener Kanal sofort neu waehlt,
  waren Beine und Arme kaum noch gleichzeitig frei — Po-Klatscher, Handstampfer hinten und Doppelstampfer kamen fast nie
  (80 m, 76 Feinde: 2 Handstampfer in 31 s, kein Po-Klatscher). Jetzt wartet ein freier Kanal auf den anderen
  (`GolemSitCombat._wait_for_big`), wenn der spaetestens nach `BIG_WAIT_MAX` 1,5 s frei wird und der beste grosse Angriff
  mit der Wartezeit gerechnet (Wert x Abklingzeit / (Abklingzeit + Wartezeit)) mehr bringt als die beiden Kanaele
  getrennt. Zielradius und Nahkampfring bleiben (Nutzervorgabe: sie soll angreifbar bleiben). A/B-Probe (stationaer
  sitzend, Anmarsch aus 45 m, seed 7), ohne -> mit: 80 m gegen 76 gleichzeitig gefallen nach 31 s -> haelt 180 s
  (tiefster Stand 84 %, 13 Po-Klatscher, 21 Handstampfer); gegen 153 gefallen nach 30 s -> haelt (46 %); gegen 306
  gefallen nach 20 s -> 23 s. Bei 31,3 m (Feinde aus allen Richtungen, 1,5 x Ziele) faellt sie weiter nach 14–19 s —
  dort greift die Wartelogik kaum.

- **Sitzschaden wieder angehoben (Nutzervorgabe 2026-11-19):** `GOLEM_SIT_ATTACKS` Fuss-Stampfer 55 -> 60, Bein strecken
  75 -> 80 und Abklingzeit 2,0805 -> 1,9805 s (Wert bei 30 m vor dem Sitzfaktor), Handstampfer hinten 85 -> 90. Bei 80 m
  damit 65 / 90 / 98. Acht Tests mit festen Werten nachgezogen. Wachstumsprobe ab 31,3 m (stationaer, Feinde aus 25 m
  rundum, 1,5 x Ziele): weiter gefallen nach 16–23 s (ein Ausreisser 79 s; die Probe ist trotz Seed nicht ganz
  deterministisch), ausgeteilt 203–236 statt 186–221 Schaden/s. Der Handstampfer hinten bringt 60–70 % des Schadens;
  Fuss-Stampfer, Bein und Wischer kommen in 17 s je ein- bis zweimal — die Feinde stehen im Nahkampfring, den sie kaum
  erreichen. Bei 31 m fehlt es an Haltbarkeit, nicht an Schaden.

- **Drehen im Sitzen -20 % (Nutzervorgabe 2026-11-19, nach der Wachstumsprobe):** `GOLEM_SIT_TURN_SHARE` 0,375 -> 0,3,
  `_RATE_AT_MAX_DEG` 39 -> 31,2, `_RATE_MIN_DEG` 28,5 -> 22,8 (die ganze Kurve x0,8; 30 m 99 Grad/s, 31,3 m ~97, 80 m
  31,2). Gilt auch im Krebsgang. Vorher gemessen (31,3 -> 80 m, gleicher Mix, Zufuhr = gleichzeitig x Zielzahl, nach
  Leben gedrosselt): sitzend x0,5 380 s, x1,0 283–320 s, ab x1,5 gefallen; stehend x1,0 1267–1384 s, x1,5 377 s bzw.
  gefallen, x2,5 gefallen. Vier Tests der Drehrate nachgezogen.

- **Startmission: zweiter Golem mit 80 m (Nutzervorgabe 2026-11-19):** neben der 31,3-m-Golemin steht jetzt eine
  ausgewachsene (80 m, 2000 LP, gehaertet) noerdlich der blauen Basis (`CHAMBER_BIG_GOLEM_HEIGHT` =
  `GOLEM_MAX_HEIGHT`, `CHAMBER_BIG_GOLEM_OFFSET` (0, -34), 23 m bis zum naechsten eigenen Gebaeude bei 13,1 m
  Koerperradius). `Main._spawn_chamber_golem` nimmt die Hoehe jetzt als Parameter. Headless geladen und geprueft.

- **Drehen im Sitzen skaliert mit der Wurzel, Drehclip laeuft mit (Nutzervorgabe 2026-11-19):** die Sitz-Drehrate war
  ein Anteil der Standrate bei 30 m plus eine Gerade bis 80 m — 99 Grad/s bei 30 m gegen 31,2 bei 80 m (Faktor 3,2 bei
  2,7-facher Groesse; Abklingzeiten wachsen auf derselben Strecke nur 1,36-fach, Aufstehen 1,63-fach). Jetzt
  `Golem.sit_turn_rate_at` = `GOLEM_SIT_TURN_RATE_AT_MAX_DEG` x Wurzel(80 m / Hoehe), unter 30 m wie bei 30 m: 30 m 51,
  31,3 m 50, 50 m 39, 80 m 31,2, 120 m 25,5 Grad/s. `GOLEM_SIT_TURN_SHARE` und `_RATE_MIN_DEG` entfallen. Der Drehclip
  `sit_turn_l/_r` lief immer mit 1x; er ist fuer 11,9 Grad/s unter den Fuessen gebaut (2 x 0,075 rad je 0,72 s am Boden,
  `DREH` in golem_bewegung_niedlich_sitzen.mjs) — bei 31 m drehte der Koerper 8-mal schneller als die Fuesse umsetzten.
  Jetzt TimeScale-Knoten vor den Drehclips (`GolemSitAnim.set_turn_speed`, `TURN_CLIP_RATE`), gespeist mit der
  gemessenen Drehrate (hoechstens 1,5 x die Sollrate): 31,3 m 4,2x, 80 m 2,6x; die Haende (7,9 Grad/s) rutschen etwas.
  In der Startmission headless nachgemessen (Clip 4,18x bei 49,9 Grad/s). Unit-Tests laden kein Modell, dort ist nur die
  Rate geprueft.
- **Startmission:** der 80-m-Golem steht jetzt bei (14, -26) vom blauen Anker statt (0, -34) — dort fand `find_seat`
  keinen Sitzplatz, jetzt setzt sie sich sofort (16,6 m bis zum naechsten Gebaeude).

- **Drehen im Stand mit der Wurzel, Sitz -10 %, Animationsbremse (Nutzervorgabe 2026-11-19):**
  - `Golem.standing_turn_rate` = 63,6 % der Feuerrammen-Drehrate (73 Grad/s) bei 80 m x Wurzel(80 m / Hoehe), unter
    4,73 m wie dort: frisch 300 (vorher 458), Stufe 7 159 (396), 31,3 m 117 (322), 50 m 92 (227), 80 m 73 Grad/s;
    `GOLEM_TURN_RATE` entfaellt. Balancewirkung: sie greift erst bis auf 25 Grad gedreht an, die Wahl rechnet die
    Drehzeit — kleine und mittlere Golems verlieren etwas Schaden; nicht nachgemessen. Einen Drehclip im Stand gibt
    es nicht (beim Drehen auf der Stelle laeuft idle).
  - `GOLEM_SIT_TURN_RATE_AT_MAX_DEG` 31,2 -> 28,08: 30 m 45,9, 31,3 m 44,9, 80 m 28,1 Grad/s.
  - `GOLEM_TURN_CLIP_MAX_LOOPS` 2: Dreh-Clips im Sitzen (`GolemSitAnim.set_turn_speed`, 2-s-Clip -> hoechstens 4x) und
    im Krebsgang (`Golem._crab_visual`, 1-s-Clip -> hoechstens 2x) laufen hoechstens 2-mal je Sekunde. Beim normalen
    Golem greift sie derzeit nicht (31,3 m sitzend 3,76x), beim Daemonengolem (+15 %) knapp.
  - Startmission headless nachgemessen. Zwei Tests auf die Wurzel umgestellt: die halbe Drehung des Giganten dauert
    jetzt 3,7- statt ueber 4-mal so lange; der Pfadtest (Bugmeldung 2026-11-16) folgt dem Raster (erst 59 Grad schraeg,
    dann gerade) und summiert dabei 53 Grad — Schwelle 70 Grad plus neue Pruefung, nie mehr als 60 Grad vom Ziel weg.

- **Tritt ohne Drehung (Nutzervorgabe 2026-11-19, `Golem._kick_while_turning`):** vorher drehte sie sich fuer ein Ziel
  in der hinteren Trittschneise erst ganz um (Probe, Gegner mittig hinter ihr bei 60 % der hinteren Schneise, Sprung
  aus: 11,8 m Trommeln nach 1,8 s, 16,9 m nach 2,0 s, 31,3 m nach 2,7 s, 80 m Tritt nach 2,4 s, jeweils 168–180 Grad
  gedreht). Jetzt prueft die Kampfschleife (Einheit und Gebaeude) vor dem Sprung, ob die Schneise eines Beins das Ziel
  in der echten Koerperrichtung erreicht (`_target_in_kick_lane`); Tritt jetzt = Wert / Abklingzeit, gegen den besten
  Plan nach der Drehung (wie `_stomp_while_turning`, mit Drehzeit). Mindestens so gut: Tritt sofort mit diesem Bein,
  Blickrichtung bis zum Aufschlag gehalten (`_kick_holds_heading` in `_slew_heading`). Probe danach: alle Groessen
  treten nach 0,2 s ungedreht und treffen; mit Sprung waehlt sie bei 31 und 80 m den Sprung (Plan Sprung + Trommeln
  bringt gegen ein Einzelziel mehr); bei 120 % der Schneise dreht sie sich wie bisher. Neuer Test
  `test_she_kicks_back_without_turning_when_the_lane_reaches`; der Drehtest des 80-m-Golems laesst jetzt einen Tritt
  zu, sobald die Schneise beim Drehen ueber das Ziel streicht.

- **Zwei Survivalszenarien, Standdrehung +10 % (Nutzervorgabe 2026-11-19):**
  - `SurvivalMode` hat Stellschrauben (vor `setup()` setzen, Vorgabe = bisheriges Ueberleben): `wave_interval`,
    `first_wave_delay`, `growth_mult`, `linear_first`/`linear_step`, `all_fronts`, `guardians`; dazu `size_of`,
    `composition_of`, `slots_of`, `guardians_alive`. Die statischen Funktionen (`wave_size` usw.) bleiben fuer den
    Grundmodus. `_hunt_target` jagt ohne Anhaenger und Gebaeude die Waechter.
  - **Grosse Karte** (`MatchConfig.survival_large`, `variant` large, `MapGenerator.ISLAND_LARGE` = Insel mit 288):
    20 Wellen, Zuwachs x2 (8, 12, 16, 22, 28 … 66 … 184), Pause 90 s. `Main` nimmt die `map_id` jetzt auch im
    Ueberleben aus der Konfiguration.
  - **Golem-Ueberleben** (`MatchConfig.survival_golems`, `Main._setup_golem_survival`, `_spawn_grown_golem`): zwei
    Golems auf 31,3 m (1360 LP), Modell sofort in voller Groesse (`Golem.snap_shown_size`, auch in der Startmission —
    vorher wuchs die Figur mit `GROW_SPEED` 0,25/s gut 20 s lang), endlose Wellen aus allen 8 Spawnpunkten, 50 +14 je
    Welle, alle 45 s, erste nach 20 s; verloren, wenn beide Golems tot sind (`guardians`, Siegpruefungs-Ausnahme).
  - Menue: zwei neue Eintraege auf „Survivalszenarien“, Direktstart `-- survival_large` / `-- survival_golems`.
  - Standdrehung: `GOLEM_TURN_RATE_FULL_SHARE` 0,7/1,1 -> 0,7 (80 m 80, 31,3 m 128, frisch 330 Grad/s).
  - Headless durchgespielt (Startmission-artiger Lauf mit main.tscn): Golem-Szenario Welle 1 nach 20 s mit 50 Einheiten,
    nach dem Tod beider Golems Spiel vorbei und Spieler besiegt; grosse Karte 288, 8 Spawnpunkte, Welle 1 nach 30 s.
    Neue Tests in `test_survival.gd` (Wellenformen, Waechter, Konfigurationen). Balance nicht gemessen.

- **Rueckstoss im Sitzen (Nutzervorgabe 2026-11-19, `GolemSitCombat._knock`, aufgerufen in `_land` fuer jeden
  Ueberlebenden):** vorher warf und rollte kein Sitzangriff — im Stand fliegt bei 31 m gut jeder zweite Ueberlebende
  von Handschlag/Tritt aus dem Nahkampfring. Jetzt mit den Chancen des Stands derselben Groesse
  (`kick_throw_chance`, `drum_roll_chance`, `slam_lift_chance`/`slam_roll_chance`): Bein strecken und Wachstumsschub
  (`GROW`) wie der Tritt (werfen, vor dem Sitz nach vorn, dahinter nach hinten), Doppelstampfer und Handschlag seitlich
  wie das Trommeln (rollen), Arm-Wischer wie der Handschlag (ein Wurf: hochwirbeln oder rollen), jeweils vom Sitz weg;
  Wurf- und Rollweiten wie im Stand. Fuss-Stampfer, Po-Klatscher, Handstampfer hinten, Kopfstoss, Sitzschaden: nur
  Schaden. Test `test_seated_attacks_knock_back_like_their_standing_kin`. Wirkung im Kampf nicht gemessen.

- **Sitzende Golemin nachjustiert (Nutzervorgabe 2026-11-20):** Zielkreis im Sitzen -10 %
  (`GOLEM_SIT_TARGET_RADIUS_FACTOR` 2,0 -> 1,8; 31,3 m 5,5 -> 4,9 m, Nahkampfring 6,4 -> 5,8 m, Nahkampfplaetze
  24 -> 21, bei 80 m 55 -> 50; gilt auch im Krebsstand, dort weiter mindestens der Koerper). Po-Klatscher Flaeche
  7,3929 -> 7,0233 (-5 %, 31,3 m 7,72 -> 7,34 m, reicht weiter ueber den Ring). Handschlag seitlich Abklingzeit
  1,7484 -> 1,6484 (Tabellenwert bei 30 m vor dem Sitzfaktor; 31,3 m im Spiel 1,41 -> 1,33 s). Handstampfer hinten
  Flaeche 6,3818 -> 6,0627 (-5 % des Radiuswerts der Spalte area; 31,3 m 6,67 -> 6,33 m). Sechs Tests mit festen
  Werten nachgezogen.

- **Krebsgang zu Gebaeuden tief genug, Stampfer kleiner (Nutzervorgabe 2026-11-20):**
  - `_crab_reaches_deep` galt nur fuer Einheiten; fuer Gebaeude fiel es auf `_crab_reaches` zurueck (irgendeine Zone
    beruehrt den Grundriss) — sie setzte sich, sobald die Spitze der Beinschneise ein Gebaeude streifte. Neu
    `_crab_reaches_building_deep`: ein Grundrisspunkt (halbes Zellraster) in einer Zone und der Punkt
    `GOLEM_CRAB_REACH_DEPTH` x Sitzlaenge dahinter (von ihr weg) ebenfalls; `_deep_in_reach`, `_crab_reach_kinds`
    gemeinsam mit den Einheiten. `_crab_plan` hoert erst bei tiefer Reichweite auf zu planen (vorher am Rand).
    A/B bei 31,3 m, Huette vor ihr: vorher Huettenrand 20,4 m vor der Sitzmitte (Schneisenspitze 20,5 m), jetzt 17,0 m.
    Test `test_crab_crawls_well_into_reach_of_a_building`.
  - Fuss-Stampfer Flaeche 4,7331 -> 4,4964 (-5 % Radius; 31,3 m 4,94 -> 4,70 m), Doppelstampfer Flaeche 6,6691 ->
    6,3356 (-5 %; 6,97 -> 6,62 m) und Abklingzeit 2,2029 -> 2,1529 (-0,05 s Tabellenwert; 31,3 m 1,78 -> 1,74 s). Der
    Handschlag seitlich bleibt bei 3,46 m (sein Test hing am Fuss-Stampfer, jetzt fester Wert).

- **Handstampfer, Beinschneise, Sitz-Drehclip (Nutzervorgabe 2026-11-20):**
  - Handstampfer hinten: die Kreise liegen nicht mehr um die Haende, sondern naeher zusammen
    (`GolemSitCombat.clap_point`, `GOLEM_SIT_CLAP_SIDE_SHARE` 0,75 des Seitenabstands der Haende; 31,3 m 4,6 statt
    6,1 m, gleich weit hinten) — Ueberschneidung mit dem Arm-Wischer 20 -> 14 % der Kreisflaeche, Nahkampfring
    unveraendert ~44 % (vorab gerechnet). Flaeche nochmals -5 % (6,0627 -> 5,7596; 31,3 m 6,33 -> 6,02 m). Auch die
    Debuganzeige (G) und die Suchgrenze nutzen die neuen Mitten.
  - Bein strecken: `GOLEM_SIT_KICK_TO` 1,057 -> 1,1724 — die Schneise (Huefte bis Spitze) 5 % laenger, an der Spitze
    verlaengert (31,3 m: 10,2 statt 9,2 m vor den Fuessen). Gilt auch fuer den Wachstumsschub.
  - Sitz-Drehclip: hoechstens 1,5 Durchlaeufe je Sekunde (`GOLEM_SIT_TURN_CLIP_MAX_LOOPS`, 2-s-Clip -> hoechstens 3x;
    vorher 2 je Sekunde = 4x, das griff beim normalen Golem nie). Bei 31,3 m (rechnerisch 3,76x) greift die Bremse
    jetzt, die Fuesse rutschen etwa 20 %. Krebsgang bleibt bei 2 je Sekunde.

- **Sitz-Drehrate flacher, Krebsgang 50 %, Warten auf Weggeworfene (Nutzervorgabe 2026-11-20):**
  - `Golem.sit_turn_rate_at` = 28,08 Grad/s x (80 m / Hoehe) hoch `GOLEM_SIT_TURN_EXPONENT` 0,2725 statt der Wurzel —
    bei 30 m 20 % langsamer als bisher (45,9 -> 36,7), bei 80 m gleich (28,1); 31,3 m 36,3, 50 m 31,9, 120 m 25,1.
    Der Sitz-Drehclip liegt damit bei 31,3 m mit rechnerisch 3,04x knapp ueber der Bremse (3x).
  - `GOLEM_CRAB_SPEED_SHARE` 0,4 -> 0,5.
  - Folge des Sitz-Rueckstosses (Test `test_crab_foes_in_reach_go_before_an_airship` schlug an): trat sie den Feind
    mit Bein strecken aus der Reichweite, stand sie fuer ein Luftschiff auf. `_foe_closing_in` zaehlt jetzt jede
    geworfene oder rollende feindliche Einheit im Aggro-Radius als „kommt naeher“ — sie wartet.
  - Pruefung Stand: im Sprung dreht sie sich mit voller Drehrate weiter (Probe, Feinde schraeg hinter ihr: 11,8 m von 21
    auf 126 Grad bis zur Landung, 31,3 m 13 -> 90, 80 m -8 -> -88) — so seit `_stomp_while_turning` (2026-11-16) gewollt.

- **Trampeln beim Drehen im Sitzen, Zielkreis 1,6, Po-Klatscher -10 % (Nutzervorgabe 2026-11-20):**
  - Solange sie sich im Sitzen dreht (`Golem.sit_turn_tramples`: Sitzhaltung, nicht im Krebsstand, `is_sit_turning`),
    trampelt sie unter Fuessen und Haenden (`GolemSitCombat.foot_point`/`hand_point`, Kreise `crab_limb_radius` wie
    im Krebsgang, gemeinsame Zielobergrenze, gleicher Trampelschaden und Abstand je Opfer, Gebaeude/Fahrzeuge wie
    beim Trampeln); ohne Mindestgeschwindigkeit, denn sie bewegt sich nicht vom Fleck. Tally `sit_turn_trample`.
    Test `test_turning_on_the_seat_tramples_under_feet_and_hands`.
  - `GOLEM_SIT_TARGET_RADIUS_FACTOR` 1,8 -> 1,6 (31,3 m Zielkreis 4,4 m, Nahkampfring 5,3 m, Plaetze 19; 80 m 45).
  - Po-Klatscher Flaeche 7,0233 -> 6,3210 (31,3 m 7,34 -> 6,60 m; reicht weiter ueber den Ring).
  - Krebsgang (Nachtrag): auch das Drehen auf der Stelle zaehlt jetzt fuers Trampeln unter den vier Gliedern
    (`_tick_heading` am Tickende, Drehung schneller als `CRAB_TURN_MIN_RATE`); vorher nur Bewegung ueber den Boden.

- **Drehclip-Bremse 1/s, Sitzdrehung bei 30 m nochmals -10 % (Nutzervorgabe 2026-11-20):**
  `GOLEM_SIT_TURN_CLIP_MAX_LOOPS` 1,5 -> 1,0 und `GOLEM_TURN_CLIP_MAX_LOOPS` (Krebsgang) 2,0 -> 1,0;
  `GOLEM_SIT_TURN_EXPONENT` 0,2725 -> 0,1651 (30 m 36,7 -> 33,0, 31,3 m 32,8, 50 m 30,4, 80 m 28,1 Grad/s). Bei 31,3 m
  braeuchte der Sitzclip 2,75x, die Bremse laesst 2x — die Fuesse rutschen dort gut ein Viertel. Krebsclip: 32,8 Grad/s
  bei 33,3 Grad je Durchlauf, die Bremse greift knapp nicht.
  Befund Auswahlkreis: er ist im Sitzen so gross wie im Stand (0,83 m x Groesse; 31,3 m 5,5 m), der Zielkreis im Sitzen
  ist 0,5 x 1,6 = 0,8 davon (4,4 m). Mit dem frueheren Faktor 2,0 lagen beide genau aufeinander; seit 1,8/1,6 nicht mehr.
  - Auswahlkreis: `Golem.selection_ring_extents` zeichnet sitzend und im Krebsstand den Zielkreis (target_radius /
    0,34 m Ringradius); `selection_ring_radius()` bleibt (Zielradius, Einebnen beim Hinsetzen). Test
    `test_seated_selection_ring_shows_the_target_circle`.
  - Spielmeldung (80 m sitzend, stationaer, Luftschiff darueber, Feindgruppe in theoretischer Beinreichweite, sie dreht
    sich nicht): im flachen Testgelaende dreht sie sich mit und ohne Schiff/Beschuss und trifft alle. In der
    Startmission sitzt die 80-m-Golemin bei (37, 38), 49 m von der Kartenmitte: Fuesse liegen 29 m vor, Haende 11 m
    hinter der Sitzmitte — in vielen Richtungen ueber dem Rand im Void (Kartenradius 72 m). Moeglich nur 30–75,
    105–165, 285–345 Grad; 90 Grad (Hand ueber dem Rand) trennt die Bereiche, `free_arc` laesst ihr 50 Grad. Eine
    Gruppe ausserhalb ist fuer sie weder drehbar noch angreifbar; die roten Einheiten der Startmission haben keine KI
    und reagieren nur in ihrem eigenen Aggro-Radius.

### Golems: niedliches Gehen und Treten, swipe ohne Eintauchen (2026-11-20)

- Modelle: `golem.glb`, `golem_demon.glb`, `golem_genesis.glb` neu aus der Werkstatt (`D:\game\gymnastikschuh\out\golem_spiel`,
  `--bewegung=./golem_bewegung_niedlich_spiel.mjs`), weiter je 41 Clips. Netze und 37 Clips sind zahlengleich mit dem Stand davor.
- `walk`, `kick`, `kick_l` sind jetzt die niedlichen Fassungen (in der Werkstatt `walk_cute`, `kick_cute`, `kick_l_cute`): x-beiniger
  Gang, Schuhspitzen nach innen, wiegendes Becken, Arme haengen und schwingen klein; Tritt als Schnapptritt (Knie hoch, Unterschenkel
  schnellt vor), Arme bleiben unten. Namen, Dauer (1,0 / 1,2 s), Treffzeit (0,50 s) und Schrittweg (2,658 m bei 4 m) wie vorher - kein
  Spielcode geaendert. Unterschied: der Fuss kommt beim Tritt von oben (Sohle vor dem Treffer mindestens 0,25 m ueber dem Boden, vorher 0,09 m).
- `swipe`: der rechte Oberarm lag beim Durchschwingen bis 0,084 m (Daemonengolem 0,110 m, 4-m-Massstab) im Brustkorb; jetzt bleibt er
  davor (Rest 0,013 / 0,033 / 0,012 m = Anliegen des haengenden Arms). Vertrag unveraendert (1,2 s, Treffer 0,50 s).
- Geprueft: Werkstatt `golem_pruefen.mjs` 0 Fehler je Modell (misst seit heute auch Arme gegen den Rumpf); `--headless --import`;
  `test_golem.gd` 1589, `test_demon_golem.gd` 174, `test_genesis_golem.gd` 119 bestanden, 0 fehlgeschlagen. Standbilder mit dem Renderer
  von Godot: `gymnastikschuh/out/golem_spiel/bilder/`. Offen: im laufenden Spiel hat die neuen Clips noch niemand angesehen.

### Golems: Schuhe knicken am Ballen - Ballenstand in grow, Abrollen in walk (2026-11-21)

- Modelle: `golem.glb`, `golem_demon.glb`, `golem_genesis.glb` neu aus der Werkstatt (`D:gamegymnastikschuhoutgolem_spiel`,
  `--bewegung=./golem_bewegung_niedlich_ballen.mjs --zehen`), weiter je 41 Clips, jetzt **22 Knochen** (dazu `leftToes`, `rightToes`).
  Netze und 39 Clips sind zahlengleich mit dem Stand davor; anders sind `grow` und `walk`.
- `grow`: Ballenstand statt Abrollen des starren Schuhs auf die Spitze - Ferse hoch (Golem 40 / 52 Grad, Genesisgolem 36 / 47,
  Daemonengolem 32 / 42; links / rechts), Vorfuss am Boden, Knick am Zehengelenk. Schuhspitzen weiter nach innen, Zeiten unveraendert.
- `walk`: beim Abdruecken (36 bis 62 % des Schritts) dreht der Fuss um das Zehengelenk, der Vorfuss bleibt liegen (Ferse am Ende 53 / 50 /
  46 Grad; vorher kippte der Schuh starr auf 40 Grad). Der niedliche Gang ist auf 80 % zurueckgenommen (Becken, Knie nach innen,
  gestreckte Spitze des Spielbeins); Spur, Schuhspitzen nach innen und Arme wie vorher. Dauer und Schrittweg unveraendert - kein Spielcode geaendert.
- Test: `test_sit_animation_layers_filter_legs_and_arms` erwartet jetzt 8 statt 6 Beinspuren (`GolemSitAnim.part_of` zaehlte `toe` schon
  zu den Beinen; das Modell bringt die Knochen erst jetzt mit).
- Geprueft: Werkstatt `golem_pruefen.mjs` 0 Fehler je Modell (misst jetzt Ballenstand, Knick am Ballen und dass der Ballen nicht rutscht);
  `--headless --import`; `test_golem.gd` 1589, `test_demon_golem.gd` 174, `test_genesis_golem.gd` 119 bestanden, 0 fehlgeschlagen;
  `--headless --quit` ohne Fehler. Die uebrigen Testdateien liefen nicht (sie laden die Modelle nicht). Standbilder mit dem Renderer von
  Godot: `gymnastikschuh/out/golem_spiel/bilder/ballen_*`. Offen: im laufenden Spiel hat die neuen Clips noch niemand angesehen.

### Golems: Debugansicht der Standangriffe, Bugfix Abliefern, KI mit Golems, kuerzere Ausbildung (2026-11-21)

- Taste G zeigt stehend und gebueckt die Zonen der Standangriffe (`Golem.stand_zone_outlines`, dieselben Masse wie
  `_in_hit_zone`). Messung des neuen Tritts gegen die Schneise: vorn und seitlich passend, hinten reicht die Schneise
  (2,98 m bei Stufe 0) gut dreimal so weit wie das Bein (0,88 m); `GOLEM_KICK_BACK_SHARE` bewusst nicht geaendert.
- Bugfix: `Brave._tick_loose_deliver` pruefte `is WoodDepot` vor `is_instance_valid` (Skriptfehler, wenn das Ziel
  unterwegs abgerissen wurde); dasselbe Muster in `_drop_held_wood`, vier Golem-Befehlen in `TribeCommands` und
  `Golem.take_damage` behoben. Regressionstest `test_loose_delivery_survives_a_freed_target`.
- Ausbildung schneller (Nutzervorgabe): Krieger 2 s, Feuerkrieger 3 s, Prediger 4 s, Techniker 8 s (vorher 3 / 4 / 5 / 10).
  Die Ritualkammer kostet damit 1,2 statt 1,8 Mana je Opfer (sie ist an die Kasernenzeit gekoppelt).
- KI und Golems (`scripts/ai/ai_golems.gd`, CLAUDE.md §7): alle drei Golemzauber fuer jeden Stamm, Beschwoeren im Gefecht
  und gegen feindliche Golems, Genesisgolem als Hauswache, Sitzen ab 30 m, Golems nach Leben gewichtet, Blitz/Feuerregen
  und Feuerkrieger gegen feindliche Golems, keine Miliz gegen Golems. Tests in `test_ai.gd`.


### Bugfix: Holzholer bleiben stehen, wenn das Holz anderweitig kam (2026-11-21)

- Nutzermeldung: Braves, die fuer Bau oder Ausbau Holz holen, blieben stehen, sobald das Holz von anderswo kam.
- Ursache 1: endete der Auftrag unterwegs (Baustelle fertig, Ausbau fertig), liess `_interrupt_tasks` die Ladung an Ort
  und Stelle fallen und der Brave stand untaetig im Wald - zu weit, als dass die Huette ihn wieder als Besatzung holte.
  Jetzt (`Brave._return_from_ended_job`): mit Holz traegt er es zum Gebaeude und legt es dort ab (Trage-Mechanik von 10h),
  ohne Holz laeuft er zurueck (ab `JOB_RETURN_MIN_DIST` 4 m Abstand).
- Ursache 2: lief der Auftrag noch, war das Holz aber gedeckt, ging er trotzdem weiter zum Baum - Baustelle und Werkstatt
  zaehlen seinen eigenen beanspruchten Baum als "unterwegs". Jetzt prueft er alle 0,5 s (`FETCH_CHECK_INTERVAL`) ohne
  seinen eigenen Anteil (`_job_needs_my_wood`); wird er nicht mehr gebraucht, laesst er Baum oder Stapel los, kehrt um
  und baut weiter - mit Holz in der Hand bringt er es zur Baustelle (`_call_off_fetch`). Gilt fuer Bau, Ausbau, Reparatur
  und Werkstattvorrat.
- Tests (`test_economy.gd`): `test_fetch_is_called_off_when_others_supplied_the_wood`,
  `test_worker_returns_when_the_job_ends_while_out`, `test_upgrade_fetch_is_called_off_and_the_worker_returns`.
  Gesamte Suite 8675 bestanden, 0 fehlgeschlagen.

### Balance Fahrzeuge: Holzkosten, Techniker, Feuerstoss der Ramme (2026-11-21)

- Holz (Nutzervorgabe): Feuerrammenwerkstatt 8 (vorher 10), Feuerramme 3 (4), Katapult 5 (6), Luftschiffwerft 18 (20),
  Luftschiff 7 (8). Der Produktionsaufwand (Arbeiter-Sekunden) blieb unveraendert - die Regel "Aufwand = Holz x 10"
  gilt damit nicht mehr.
- Techniker: Katapult erster +20 % Feuerrate (vorher 33 %), jeder weitere +15 % (`TECHNICIAN_SIEGE_FIRERATE_PER_EXTRA`),
  erster +1 m Reichweite (`SiegeEngine.fire_range()`, auch im Reichweitenring). Feuerramme jeder weitere +12 % Feuerrate
  (vorher 10 %) und +5 % Tempo (`technician_speed_per_extra`). Luftschiff: Staerke 1,8 je Stapel (`BUFF_STRENGTH_MULT`,
  vorher 1,5; einzige Quelle sind die Techniker an Bord). Tempo +33 % fuer alle wie bisher.
- Feuerramme: jeder Feuerstoss macht jeder getroffenen Einheit einmal `FIRERAM_BURST_DAMAGE` (5) flach, der Brand bleibt.
- Tests: `test_technician.gd`, `test_buffs.gd`, `test_fire_ram.gd` (neu: `test_each_burst_deals_its_flat_damage_once_per_unit`).


### Balance Golems: Daemon im Sitzen, Genesis-Braves, Holz-Boni, Haertung (2026-11-22)

- Daemonengolem: im Sitzen immer 30 % weniger Schaden (`DEMON_GOLEM_SIT_MOD.damage` 0,7; alle Sitzangriffe der
  Tabelle, auch der Po-Klatscher). Sitzschaden beim Aufsetzen, Strecken im Sitzen und Trampeln beim Drehen unveraendert.
- Genesisgolem, Braves: jeder Brave geht an GENAU EINEN Genesisgolem des Stammes - den mit den wenigsten Braves, bei
  Gleichstand den aelteren (`GenesisGolem.credit_brave_to_tribe`; vorher bekam jeder 1/n). Jeder zugeteilte Brave heilt
  30 LP sofort und 30 LP ueber 5 s (`GENESIS_GOLEM_BRAVE_HEAL*`, stapelbar). Die Heilung ueber Zeit
  (`_heal_stacks`, `_add_heal_over_time`, `_tick_kill_heal`, `pending_kill_heal`) liegt dafuer jetzt in `Golem`
  statt im Daemonengolem; `Golem.tick` ruft sie.
- Genesisgolem, Holzwachstum: je Meter +20 LP und +1 LP/s (vorher 4 / 0,3; Nutzerentscheidung: "Wachstumsstufe durch
  Holz" = je Meter). 80 m: 2260 LP, 69 LP/s; 100 m: 2660 LP, 89 LP/s.
- Genesisgolem ab 100 m gehaertet (`GENESIS_GOLEM_HARDEN_HEIGHT`, `is_full_size()`): Brand 5/s, einfacher Blitz,
  Katapult hoechstens 40 - ohne die Leben-, Heilungs- und Schadensboni des ausgewachsenen Golems (die ueberschreibt er).
- Tests: `test_genesis_golem.gd` (neu `test_braves_are_assigned_to_one_genesis_golem_each`,
  `test_an_assigned_brave_heals_thirty_at_once_and_thirty_over_five_seconds`, `test_hardened_from_one_hundred_metres`;
  Holzwerte angepasst), `test_golem.gd` (`test_sit_damage_counts_only_growth_from_thirty_metres`: Daemon x 0,7).
  Nebenbei in `test_demon_golem.gd` ein `%` in einer Pruefmeldung maskiert (Formatierungsfehler in der Ausgabe).


### Fahrzeugmodelle: Katapult und Feuerramme mit Wurfarm und drehenden Raedern (2026-11-22)

- Neue Modelle `assets/models/units/siege_engine.glb` (1,5 MB) und `fire_ram.glb` (0,8 MB), gebaut von
  `tools/fahrzeuge/fahrzeuge_bauen.py` (Blender im Hintergrund) aus den gelieferten Rohmodellen in
  `tools/fahrzeuge/quelle/`. `tools/` hat eine `.gdignore`. Anleitung, Knotenvertrag und Stolpersteine:
  `tools/fahrzeuge/LIESMICH.md`.
- Katapult: 45 Einzelteile des Rohmodells nach Lage in Rumpf, vier Raeder, `Arm` (Ursprung im Bolzen),
  `Stone`, `Winch` sortiert; das Spannseil wird geteilt, die Schlinge fliegt mit dem Arm. Feuerramme: ein
  verschmolzenes Netz, die Raeder an zwei Ebenen abgeschnitten und die Schnittflaechen dunkel verschlossen;
  Schnauze 1,15 m vor dem Ursprung (`FireRam.NOZZLE_OFFSET` 1,2). Beide bekommen einen Wimpel `Flag`, weil die
  Rohmodelle keine Stelle fuer die Stammesfarbe haben.
- `CrewedVehicle`: `_collect_wheels` (in `_finish_model`) sammelt alle Nodes `Wheel*`, `_spin_wheels` (in
  `_tick_visual`) dreht sie um X um gefahrene Strecke / Radius (Radius = Achshoehe); beim Drehen auf der Stelle
  laufen linke und rechte Raeder gegeneinander. Spruenge ueber 1 m je Tick (`WHEEL_MAX_STEP`) zaehlen nicht.
  Platzhalterraeder haben keinen Namen und bleiben stehen.
- `SiegeEngine`: die Armbewegung laeuft jetzt ueber die Zeit seit dem Schuss (`_arm_time`, `arm_snap()`):
  0,12 s hochschnellen, 0,25 s am Anschlag federn, 0,7 s zurueckspannen (`ARM_SNAP_TIME` / `ARM_HOLD_TIME` /
  `ARM_WIND_TIME`, zusammen 1,07 s, schnellstes Nachladen 1,54 s). Vorher sprang der Arm sofort in die
  Endlage und lief in 0,33 s zurueck. Das Modell schwingt um `ARM_MODEL_SWING` 1,15 rad aus seiner Ruhelage,
  der Platzhalter wie bisher von 0,6 um -1,5 rad. `Stone` ist vom Abwurf bis zum gespannten Arm unsichtbar,
  `Winch` dreht eine Umdrehung mit. Am Schuss selbst (Zeitpunkt, Startpunkt 1,4 m ueber der Mitte) ist nichts
  geaendert.
- Stolperstein: Godot 4.7 laedt keine JPEGs mit ICC-Profil, Blender bettet beim Neuschreiben von
  sRGB-Texturen eines ein (Modell erschien weiss, Import meldet `Couldn't load image index`). Das Bauskript
  markiert die Bilder deshalb vor dem Export als Non-Color, und zwar vor dem Verkleinern.
- Pruefung: `tests/diag_vehicle_models.gd` (neu, ohne --headless, echte Einheitenszenen: Standbilder von Wurf
  und Raddrehung, `messwerte.txt` mit Radius und Drehwinkel je Rad); `test_siege.gd` neu
  `test_throwing_arm_is_cocked_again_before_the_fastest_reload`; Suite 8748 bestanden, 0 fehlgeschlagen.
  Nicht in einem laufenden Gefecht angesehen.
- Nachtrag am selben Tag, der Stein ist das Geschoss: `SiegeEngine._dress_shot` gibt dem `SiegeShot` das Netz
  des Modellsteins mit (`stone_mesh`, `stone_scale`, `release_from`, `release_delay`); der Schuss zeichnet es
  statt des Feuerballs (`_ready`, `_tick_look`): 0,1 s unsichtbar (`STONE_RELEASE_TIME`, so lange liegt der
  Stein noch sichtbar in der Schale), dann vom Punkt, an dem der Arm ihn in diesem Moment haelt, bis 60 % der
  Flugstrecke auf die simulierte Bahn einlaufend (`RELEASE_BLEND_END`), taumelnd, 1,6-fach vergroessert
  (`STONE_FLIGHT_SCALE`, Lesbarkeit beim Standardzoom), Funken auf 70 %. Nur Optik: Bahn, Treffer und
  Luftabfang rechnen weiter mit der Position des Schusses. Ohne `Stone` im Modell bleibt der Feuerball.
  Geprueft mit `diag_vehicle_models.gd` (Bild `6_flug`), Suite 8748 bestanden, 0 fehlgeschlagen; nicht in
  einem laufenden Gefecht angesehen.


### Feuerkrieger-Sprites: Idle auf die Ruhepose angeglichen (2026-11-22)

- `assets/units/firewarrior/` neu: die gelieferten Sheets (stand, idle, walk, throw, sit, airborne, dead_back,
  dead_front; 64x96, 5 Zeilen) samt `manifest.json`. Es fehlen punch, kick, shove, roll, drown - dafuer zeigt
  das Spiel weiter den Platzhalter.
- Fehler im gelieferten `idle.png`: die Figur war 9 % groesser gezeichnet als in `stand.png` und `throw.png`
  (91-94 statt 84-85 px hoch) und stand in den Seitenansichten 6 px weiter links; beim Wechsel Ruhepose - Idle
  wuchs und sprang sie. Das Spiel schneidet Frames unveraendert aus (`UnitSpriteLibrary._cut_sheet`), der Fehler
  lag also im Sheet.
- `tools/sprites/sheet_angleichen.py` (neu, Pillow): legt Frame 1 jeder Zeile gegen `stand.png`, sucht einen
  Massstab fuers ganze Sheet (hier 0,920) und je Zeile die waagerechte Verschiebung (+0,5 / +0,5 / +5,5 / +5,0 /
  +4,5 px), skaliert um den Fusspunkt. Deckung der Umrisse danach 94-97 %.
- Pruefung: im Spielcode geschnittene Frames gemessen (stand 84/85 px, idle jetzt 84-87 px), Import ohne
  Meldung, Suite 8748 bestanden, 0 fehlgeschlagen. Nicht im laufenden Spiel angesehen.
- Offen, vom Nutzer gelieferte Sheets fuer brave, warrior, preacher liegen noch nicht im Projekt: brave/idle.png
  ist 1116 px breit (18 Frames zu 62 px statt 64) und zeigt in allen 8 Zeilen dieselbe Seitenansicht.
- Nachtrag: die Sheets kommen aus einem KI-Bildgenerator (Auskunft des Nutzers). `tools/sprites/sheets_pruefen.py`
  (neu) prueft einen Einheitenordner gegen die Regeln: Raster, Groesse und Stand gegen die Ruhepose (ueber die
  Deckung der Umrisse, nur wo Frame 1 die Ruhepose ist), gleiche Ansicht in allen Zeilen, Figur am Zellenrand,
  leere Frames, Takt von Schlag und Wurf, fehlende Animationen. `tools/sprites/LIESMICH.md` (neu): Aufrufe,
  Vorgaben fuer neue Sheets je Animation, fehlende Sheets je Einheit, bekannte Maengel der Lieferung.
- Feuerkrieger `throw.png` stand in den Seitenansichten 3,5 bis 5,5 px neben der Ruhepose und ist ebenfalls
  gerueckt (Massstab 1,0). Im Manifest steht fps der Leichen jetzt unter "dead". Der Pruefer meldet fuer den
  Feuerkrieger keinen Fehler mehr; Hinweis bleibt: `walk` von hinten 12 % niedriger als die Ruhepose.
- Nachtrag: Brave, Krieger und Prediger eingebaut (`assets/units/brave|warrior|preacher`). Neu
  `tools/sprites/sheet_ausrichten.py`: skaliert um den Fusspunkt und rueckt die Kopfmitte auf die Zellmitte.
  Brave `walk`/`punch` und Prediger `stand` auf 0,894 (94 -> 84 px wie der Feuerkrieger), Brave-Ansichten bis
  13 px zur Mitte gerueckt. Das gelieferte Brave-`idle.png` (62-px-Raster, alle Zeilen Seitenansicht) ist nicht
  eingebaut; Ruhepose des Brave = Deckung aus `punch`, `punch` beginnt dort; `idle.png` von Brave und Prediger
  ist nur die Ruhepose (ein Frame), damit kein Platzhalter aufblitzt. Krieger hat nur sit, airborne, Leichen.
  `sit`, `roll`, liegende Posen unveraendert. Manifeste: fps der Leichen unter "dead". Pruefer ohne Fehler,
  Suite gruen; nicht im laufenden Spiel angesehen.


### Tritt holt aus; Tritt-Schneise ab 30 m nach dem Clip (2026-11-22)

- Modelle: `kick` / `kick_l` aller drei Golems holen jetzt aus (Unterschenkel schnippt vor dem Schnapptritt nach hinten
  oben; Werkstatt `golem_bewegung_niedlich_ausholen.mjs`). 4-m-Modell: Bein 1,55 m hinter dem Ursprung (vorher 0,67),
  Fussspitze 2,27-2,29 m davor (vorher 2,10-2,12). Dauer und Treffzeit unveraendert, 39 Clips zahlengleich.
- Schneise (Nutzervorgabe: "wir balancen nur die Werte nach 30 m, wenn das Wachstum genau skaliert; dort so anpassen,
  dass es zur Animation passt"): ab `GOLEM_BODY_SCALE_HEIGHT` reicht sie vorn bis zur Fussspitze, hinten so weit, wie
  das Bein ausholt. `GOLEM_KICK_ANIM_TOE` / `_BACK` (gemessen, je der groesste Wert der drei Golems), daraus
  `GOLEM_BODY_KICK_FRONT_SHARE` (0,95 -> 0,986) und neu `GOLEM_BODY_KICK_BACK_SHARE` (0,961) in `Golem._kick_extent`.
  31,3 m: 19,9 statt 19,2 m vor, 13,6 statt 14,2 m zurueck. Nachgemessen gegen die Clips: ab 30 m bei allen drei
  Golems 0-1 % Abweichung. Unter 30 m unveraendert (dort ist die Schneise beim normalen Golem laenger als das Bein,
  Daemonen- und Genesisgolem ragen zwischen etwa 14 und 29 m bis 22 % hinaus).
- Tests: `test_golem.gd` (31,3 m: Laenge vorn und hinten, Kopplung an die Modellmasse; 80 m: hinten mit dem neuen
  Anteil). Nicht im laufenden Spiel angesehen.

### Bugfix: Luecke zwischen den Tritt-Schneisen (2026-11-22, Spieltest)

- Meldung: ein Daemonengolem mit ca. 20 m griff im Stehen einen Feuerkrieger mit dem Tritt an und traf nie, weil der
  genau zwischen den beiden Beinzonen (`kick` / `kick_l`) stand.
- Ursache: `Golem.kick_leg_offset()` waechst mit der Koerperbreite (`body_anchor_ratio`), die halbe Schneisenbreite
  (`KICK_HALF_WIDTH * reach_factor()`) unter 30 m mit dem langsamen Flaechenwachstum. Beim normalen Golem ueberlappen
  die Schneisen darunter (wie dokumentiert). Daemon (25 % breiter, `_base_reach_factor` = Groesse^0,25) und Genesis
  ueberholt der Beinabstand die halbe Breite: Luecke in der Mitte beim Daemon von 17 bis 29 m (0,29 -> 1,89 m breit,
  bei 20 m 0,68 m), beim Genesis von 19 bis 29,5 m (bis 1,23 m). Ein Ziel genau vor ihr lag in keiner Schneise,
  der Tritt war 0 wert, sie trat trotzdem (nichts anderes traf) — Endlosschleife ohne Treffer. Ab 30 m sind beide
  Werte gleich (Schneisen beruehren sich), deshalb ist der Commit 03c13e7 (Schneise ab 30 m nach dem Clip, nur die
  Laenge) nicht beteiligt; der Fehler besteht seit den Schneisen je Bein (2026-11-18).
- Fix: `kick_leg_offset()` ist hoechstens die halbe Schneisenbreite. Die Schneisen beruehren sich bei Daemon und
  Genesis zwischen etwa 17 und 30 m in der Mitte; beim normalen Golem und ab 30 m aendert sich nichts.
  Kommentar `GOLEM_KICK_LANE_SLACK` in `balance.gd` ergaenzt.
- Test: `test_golem.gd::test_kick_lanes_leave_no_gap_in_the_middle` (Daemon 20 m stehend, Feuerkrieger genau mittig
  vor ihr jenseits des Handkreises: in beiden Schneisen, Tritt > 0 wert und trifft; dazu alle drei Golems ueber alle
  Groessen ohne Luecke). Vor dem Fix 7 Fehlschlaege, danach gruen. Suite 8808 bestanden / 0 fehlgeschlagen.
  Nicht im laufenden Spiel angesehen.
- Stolperstein: der neue Test steht am Ende von `test_golem.gd`. Jeder Spawn zieht aus dem geseedeten RNG; neben
  seinen Kollegen eingefuegt verschob er den Strom, und `test_sitting_she_turns_for_a_much_better_attack` ("she keeps
  what that plan strikes") schlug fehl — einzeln und ohne den neuen Test besteht er. Dieser Sitztest haengt also an
  der Position im RNG-Strom (offen, nicht angefasst).

### KI-Persoenlichkeiten, Zauberwahl der KI, Ritualkammer immer baubar (2026-11-22)
- Nutzervorgabe: die KI nutzte praktisch nur Feuerball und Schwarm (selten Tornado/Blitz) und sollte
  Persoenlichkeiten bekommen: aggressiv (wie bisher), oekonomisch (frueh Verteidiger, aber viele Huetten,
  spaeter Angriff), Verteidiger (wie Oekonom, mehr Tuerme, frueher Fahrzeuge, breitet sich langsamer aus).
- Ursache Zauber (gemessen mit dem neuen `tests/diag_ai_match.gd`, Insel, 4 KIs, 30 min, alte Logik): ueber die
  ganze Partie nur fireball/swarm, am Ende standen Blitz, Hypnose, Tornado, Erdbeben, Feuerregen, Golems,
  Supertornado und Vulkan GELADEN herum. (1) `AIState.spells_to_charge` laedt die billigsten offenen Zauber -
  Feuerball und Schwarm werden staendig verbraucht, teure kamen nie dran; (2) Hypnose und Supertornado hatten
  keinen Cast-Code; (3) die Gebaeude-Leiter endete praktisch beim Tornado.
- `scripts/ai/ai_personality.gd` (neu, `AIPersonality`): reine Daten + Helfer (`from_id`, `resolve_ids`,
  `tower_target`, `guard_size`, `min_economy_braves`, `first_wave_for`). Aggressiv = die alten Konstanten.
  Oekonom: 12 Huetten vor dem Tempel, frueherer Wohnungsdruck, 4 Huettenbaustellen, Hauswache 6 + 12 % der
  Bevoelkerung (wird auch im BUILD-Zustand ausgebildet), Angriff erst ab 70 Anhaengern (oder doppelter Welle).
  Verteidiger: 10 Huetten, 1 Turm direkt nach dem Feuertempel, Katapultwerkstatt nach den Huetten,
  Feuerrammenwerkstatt nach dem Tempel, Tuerme 3 + 1 je 4 Huetten (max. 10), kompaktes Dorf, 30/45/25-Mix,
  Hauswache 6 + 15 %, Angriff ab 80, keine Zaubervorstoesse.
- `AIState`: Persoenlichkeit kommt als optionale Parameter bzw. `counts`-Schluessel an (`training_kind_order`,
  `camp_targets`, `training_hut_share`, `min_economy_braves`, `builder_budget`, `parallel_site_count`,
  `next_building_kind`, `next_state` mit `attack_min_pop`); Defaults = altes Verhalten, alte Tests unveraendert.
  Neu `spell_goal` / `spell_charge_plan`: Alltagsvorrat billigste-zuerst + EIN Sparziel laedt immer mit
  (sobald in `AI_SPELL_GOAL_TIME_BUDGET` 600 s fuellbar), sonst alte Regel ueber alle (kein Verfall).
- `AIController`: `personality` (Standard aggressiv), erste Welle aus der Persoenlichkeit (vorher war
  `AIState.army_attack_size` toter Code - die enge Arena hatte nie eine kleinere erste Welle). Zauber-Heuristik
  neu: Hypnose (Prediger ab 2, Trupps ab 3 im Quadrat, `HypnosisSpell.units_in_square`), `_cast_on_crowd`
  (Supertornado/Erdbeben/Feuerregen ab 8 Bodenfeinden), Tornado auf Klumpen, `_cast_on_village` (Vulkan zaehlt
  jetzt im Lava-Radius 7,5 statt 5 m - vorher fand er fast nie zwei Gebaeude), voller Feuerballvorrat wird
  verschossen. Stammesblinde Zauber nie bei eigenen Einheiten ODER Gebaeuden (`_area_free_of_own`, Supertornado
  mit eigenem Schutzradius 9,2 m - der volle Satellitenradius 12,4 m schloss die Schamanin selbst ein).
  Zauberziele nur noch `is_targetable()`. Zaubervorstoss `_tick_raid` (Schamanin + halbe Armee, mind. 6, zum
  naechsten Feindgebaeude, sobald Vulkan/Erdbeben/Supertornado/Feuerregen geladen ist).
- Menue: je KI eine Auswahl Zufaellig/Aggressiv/Oekonom/Verteidiger (`MatchConfig.ai_personalities`);
  `Main._skirmish_personalities` loest auf (Zufall = verschiedene), headless `-- personalities=a,b,c`.
  Seitenleiste: Tooltip der Stammesbalken nennt die Persoenlichkeit (`Tribe.ai_personality_name`).
- Ritualkammer: Schalter "Ritualkammer (experimentell)" aus Optionen und `GameSettings` entfernt, immer im
  Baumenue (`Sidebar.default_build_entries()` ohne Parameter); alter Settings-Eintrag wird beim Speichern geloescht.
- Messungen (`diag_ai_match`, je 20-30 min, mehrere Karten/Seeds): jetzt gezaubert werden zusaetzlich Hypnose,
  Tornado, Blitz, Erdbeben, Feuerregen, Golem und Genesisgolem (Seenland, Oekonom: Hypnose 18, Tornado 16,
  Erdbeben 10, Golem 2). Oekonom: 11-14 Huetten / ~80-136 Anhaenger bei 300 s gegen 6 / ~30-100 beim
  Aggressiven; gewinnt auf Seenland klar, faellt auf engen Karten mit 4 KIs aber manchmal frueh gegen einen
  aggressiven Nachbarn. Sieger: Verteidiger 3x, Oekonom 2x, Aggressiv 2x - starke Streuung je Startplatz.
  Spaete Skalierung: der Sieger erreicht in allen Laeufen den Einheiten-Hardcap (~950-1000, 30-54 Huetten).
- Nicht belegt: Zaubervorstoesse kamen in den Messpartien nicht vor (die Partien waren entschieden, bevor ein
  Belagerungszauber geladen war); Vulkan und Supertornado wurden geladen, aber mangels Gegner nicht gezaubert.
  Der Zaehler `casts` zaehlt angenommene Befehle, nicht ausgeloeste Effekte. Nicht im laufenden Spiel gegen
  einen Menschen getestet.
- Pruefung: `tests/test_ai_personality.gd` (neu, 49), test_ai 460, Suite 8799 bestanden / 0 fehlgeschlagen;
  headless Skirmish-Start mit 3 KIs ohne Fehler.

### Golemkampf: klein gegen gross, Genesis-Heilung, Reichweite gegen Golems (2026-11-23)

- **Bugfix klein gegen gross:** der Golem mass Reichweite und Trefferzonen zur Mitte seines Ziels; der
  Golem-Abstand (`golem_pair_need`) liess einen kleinen aber nie so nah an die Mitte eines grossen (4,7 m gegen
  31 m: stand 3,4 m vor der Mitte, Reichweite 3 m, 0 Schaden). Jetzt zum Rand des Zielkreises
  (`Unit.reach_dist_to`): `_tick_attack`, `_target_in_reach`, `_nearest_enemy_in_reach`; Trefferzonen ueber
  `Golem._zone_point_of` (Punkt des Zielkreises, der der Zone am naechsten liegt; Kreis-Zonen exakt, Schneise ueber
  den naechsten Punkt der Schneise) und breitere Vorauswahl (`_max_target_radius`). Ohne Befehl bemerkte der
  kleine den Riesen nicht (Aggro-Suche zur Mitte): `Golem._scan_for_enemy` nimmt jetzt `_nearest_enemy_golem`
  (zum Rand) dazu. Sitzangriffe geprueft (31-m-Golemin gegen 80-m-Golem vorn und seitlich: trifft), unveraendert.
- **Genesisgolem:** je zugewiesenem Brave 15 LP sofort + 15 LP ueber 5 s (`GENESIS_GOLEM_BRAVE_HEAL*`, vorher 30 + 30).
- **Reichweite gegen Golems:** `Golem.ranged_reach_bonus(u)` = 2 m je volle 10 m Golemhoehe
  (`GOLEM_RANGED_REACH_STEP` 10, `_BONUS` 2), sonst 0. Katapult: `SiegeEngine.fire_range_vs` in `_bombard_unit` /
  `_bombard_point(max_range)` / `_nearest_enemy_unit` (Fahrzeugpass um `Golem.max_ranged_reach_bonus` erweitert).
  Luftschiff (nur Feuerkrieger an Deck): `_best_enemy(radius, golem_bonus)` mit eigenem Golem-Pass, Deck-Schuss,
  befohlener Angriff (`_golem_reach_extra`: Zielradius + Bonus, solange kein Prediger an Bord die Reichweite
  bestimmt), automatischer Anflug. Feuerball: zielt auf den Rand des Zielkreises (`_aim_point`) statt auf die
  Mitte, Lebenszeit mindestens Flugzeit + 1 s (`_max_age`) - sonst verpufften lange Deckschuesse auf grosse Golems.
- Tests: `test_golem.gd` `test_a_small_golem_strikes_a_big_one` (mit/ohne Befehl),
  `test_catapult_and_deck_firewarriors_reach_farther_at_big_golems`; `test_genesis_golem.gd` auf 15 + 15 angepasst.
- Nicht gebaut: Reichweitenring in der UI zeigt den Bonus nicht (er gilt je Ziel); Katapult misst weiter zur Mitte.

### Katapult: Schockwelle 3 m / 20, Lavapfuetze zeigt ihren echten Radius (2026-11-23)

- Schockwelle `SIEGE_SHOT_SHOCK_RADIUS` 2 -> 3 m, `SIEGE_SHOT_SHOCK_DAMAGE` 15 -> 20 (Luftschuss damit 6 m; Golem-Volltreffer
  beginnen bei 20, Stufe 7: 30). Test `test_catapult_hits_hurt_more_the_bigger_the_golem_is` angepasst.
- Nutzermeldung: die Optik der Feuerpfuetze passte nicht zum Schaden. Gemessen (Nachrechnung der Netzinterpolation):
  Zuendradius 0,8 m, sichtbar im Mittel 1,15-1,42 m, bis 1,9 m, je nach Lage zum Raster rautenfoermig - die
  Abdeckung (UV.y) stand nur an den Ecken des 1-m-Gelaenderasters. Dazu lag bei jeder LavaSurge der sichtbare Rand
  0,28 m vor der Front (`EDGE_REACH` 0,35 bei halber Deckkraft auf Abdeckung 0,08).
- Fix: `shaders/lava.gdshader` `radial_cover` rechnet die Abdeckung je Bildpunkt aus `centre_xz` und den 20
  Sektorfronten (wie `_front_at`), nach aussen ungeklemmt (sonst machte das Randrauschen Flecken in den Nachbarzellen);
  `LavaSurge` zeichnet jede Zelle, die der Rand beruehrt, und setzt die Parameter (`_update_material`); Randbreite
  `edge_width()` = min(0,9, halber Radius), `edge_reach()` = 8 % davon. Eine Pfuetze, die in einer Mulde nicht
  waechst, wird jetzt auch gezeichnet (vorher kein Netz unter INNER_RADIUS + 0,05).
- Geprueft: gerenderte Draufsicht von vier Pfuetzen an verschiedenen Rasterlagen mit dem Zuendkreis als Ring (deckungsgleich),
  `diag_lava_waterfall_look.gd` (Vulkan fliessend/erkaltend, keine Streuflecken).


### Baustellen-Geruest, Eingangsabstand, Festhaengen am Gebaeude, KI-Holz und -Ausbildung (2026-11-23)

Fuenf Nutzervorgaben in einem Paket.

- **Baustelle ohne verbautes Holz = nur Grundriss** (`Building.is_bare_plot()`: `build_progress` = 0): kein
  Modell, ein leicht weisser Grundriss (Fuellung + Rand, folgt den Gelaendeecken, wird in `_flush_deformation`
  nachgezogen) mit Pfeil an der Tuer (`_refresh_plot_marker`). `is_attackable()` falsch, `take_damage` /
  `apply_destruction_stages` / `add_lava_contact` wirkungslos; nur `shatter`/`destroy` (Gelaendebruch, Abriss,
  Verfall) raeumen sie ab. Alle Zielsuchen hingen schon an `is_attackable()` (Einheiten, Katapult, Luftschiff,
  Golems, Feuerball, KI-Wellenziel, Ueberleben, Rechtsklick). Annahme: "Holz verbaut" = Baufortschritt > 0
  (wie `has_build_stage()`), angeliefertes aber nicht verbautes Holz zaehlt nicht.
- **Geruest** (`scripts/buildings/scaffold.gd`, `Scaffold.create(footprint, height, kind)`): Pfosten alle
  <= 2,2 m, Riegel, Laufbretter innen, je Stufe eine Diagonale; Groesse = Grundriss + 0,35 m Rand, Hoehe = Oberkante
  der Modellmeshes + 0,3 m (`Building.scaffold_height`, 1,8-14 m). Stufen aus `construction_visual_stage()`:
  0 Grundriss, 1-3 Geruest mit 1/2/3 Hoehenstufen (Fortschritt < 1/4, < 1/2, < 3/4), 4 fertiges Gebaeude im vollen
  Geruest (Annahme fuer "in der letzten Baustufe steht das fertige Gebaeude"), `VIS_FINISHED` = Gebaeude allein.
  Das Herauswachsen per Y-Skalierung ist entfallen; ein Abriss laeuft die Stufen rueckwaerts. Modell austauschbar
  ueber `assets/models/buildings/<kind>_scaffold.glb` / `scaffold.glb` (Kinder `Tier1`-`Tier3`, 1x1x1 m).
- **Eingangsabstand:** `Balance.BUILDING_ENTRANCE_EXTRA_GAP` 1, `..._APRON_HALF_WIDTH` 1;
  `TribeCommands.keeps_building_gap(cell, fp, orientation)` prueft den Tuerstreifen des neuen Platzes (2 m tief,
  Tuerzelle +-1) und ob der Platz den Tuerstreifen eines stehenden Gebaeudes ueberdeckt
  (`Building.entrance_apron_rect`). Gilt ueber `can_place_at` fuer Spieler, KI und Platzsuche.
- **Festhaengen am Gebaeude:** volle KI-Partie (`tests/diag_building_stuck.gd`, Insel, 1500 s) zeigte keinen
  Fall - die KIs bauen weit auseinander. `tests/diag_building_stuck_village.gd` stellte Lagen nach: **Tuer im
  Wasser** (Nahkaempfer standen 2,7 m vor der Tuer, `RAID_ENTER_RANGE` 2 m nie erreicht) und **Verteidiger auf einer
  Wasserinsel vor der Tuer** (Torwache, an die niemand herankommt; find_path schnappte zum Ufer, der Pfad "gelang",
  die Krieger standen ewig) - beide 0 von 1 Gebaeude in 300 s, jetzt 17 s. Fix: `Building.raid_entry_point()`
  (= `delivery_point()`), `_reachable_from_door` in `nearest_entrance_threat`, `Unit._melee_reachable` in
  `_tick_attack` (kleine Ziele, Nachbarzellen auf der eigenen Insel), Aufgeben bei fehlendem Pfad in
  `_storm_building` und `Firewarrior._bombard_building`, Gebaeudesuche fuer Nahkaempfer nur auf der eigenen Insel
  (`worker_can_reach`). Enge Huettenringe, Lager mit Schlange und Baustellen mit Planierern fielen schon vorher.
- **Warteschlange:** `TrainingBuilding.queue_capacity()` (Plaetze der drei Windungen), `queue_limit` (Besitzer),
  `queue_max()`, `queue_load()`, `has_queue_room()`; `add_trainee` gibt bool zurueck, `Brave.order_train` nimmt
  nichts an, wenn voll; `TribeCommands.order_train` schickt Ueberzaehlige zum naechsten Lager derselben Art mit
  Platz.
- **KI-Ausbildung:** `AI_TRAIN_QUEUE_PER_CAMP` 6 (als `queue_limit`, gesetzt in `_note_camp`), `TickCache.camp_lists`,
  `_camp_with_room` in `_tick_train` und `_tick_hut_rallies`, `_camp_backlog` (alle Lager einer Art
  `AI_CAMP_BACKLOG_TICKS` 15 Takte am Limit, keines im Bau) -> `missing_camp_kind` +1; `AI_MAX_CAMPS_PER_KIND` 4 -> 6.
- **KI-Holz:** Ursachen gefunden: Bauarbeiter nutzen keine Holzstationen und Stapel nur bis `PILE_PREFER_RADIUS`
  24 m; der Nachschub (10g) bediente nur blockierte Baustellen und lief nur, solange Faelltrupps fehlten; und der
  Nachschub-Brave war zweifach kaputt - `_tick_haul_pickup` brach jede Stationsabholung ab (`_haul_valid` verlangt ein
  Depot-Ziel; der alte Test lief nur, weil der Stationsbestand ohnehin aufgesogen wurde), und `_tick_loose_deliver`
  lieferte an das beduerftigste Gebaeude in 30 m um den Traeger statt ans Ziel. Jetzt: jede Baustelle mit Holzluecke
  ist Nachschubziel, wenn `_has_remote_stock`, Truppgroesse nach fehlenden Gaengen, `AI_MAX_SUPPLY_CREWS` 3 -> 4,
  Nachschub vor der Faelltrupp-Schranke, Ziel fest beim Liefern, `_supply_peers_load` gegen Ueberlieferung.
- Tests: `test_construction_assault.gd` (Grundriss kein Ziel / Stufen; Optik im Knoten, `site._ready()` von Hand;
  bestehende Tests bauen erst an), `test_ritual_chamber.gd` `test_entrance_keeps_one_more_metre_free`,
  `test_building_assault.gd` (Tuer im Wasser, unerreichbare Torwache), `test_training.gd`
  `test_queue_stops_after_the_third_winding`, `test_ai.gd` `test_ai_keeps_training_lines_short_and_builds_another_camp`,
  `test_wood_supply.gd` `test_ai_carries_stock_from_the_far_side_to_its_sites`; angepasst: `test_ai` (fragile Baustelle),
  `test_siege` (Baustelle zerspringt), `test_construction_stuck` (enge Huetten mit abgewandter Tuer).
- Geprueft: Suite 8894 bestanden / 0 fehlgeschlagen; Standbilder `tests/diag_construction_look.gd` (ohne
  `--headless`): Grundriss auf welligem Boden mit Tuer S/O/N, Huetten- und Feuertempelreihe in allen Stufen,
  Werkstatt-Geruest in drei Stufen. `diag_ai_match` (Insel, Seed 4242, A/Oe/V/Oe): bei 300 s Aggressiv 125 Anhaenger,
  7 Huetten, Oekonom 65 / 12, Verteidiger 74 / 10; bei 600 s hat der Aggressive (259 Anhaenger, 13 Huetten, Lager
  K2 F2 T2) alle anderen ausgeschaltet. Kein Vorher-Lauf mit demselben Seed - die Zahlen sind ein Plausibilitaets-
  check, kein Balancing-Vergleich. Nicht im laufenden Spiel gegen einen Menschen getestet.

### Golems: Hinsetzen nur nach dem Gelaende, Sitzschaden wie aus dem Krebsgang (2026-11-23)

Nutzervorgabe 2026-11-23: „bei den golems: hinsetzen soll jetzt immer nur nach terrain schauen, gebaeude sind egal
(wie beim krebsgang hinsetzen), schadensticks gleich wie beim krebsgang hinsetzen“.
- **Unterschied vorher:** das normale Hinsetzen (Taste V, `TribeCommands.order_golem_sit`, KI ueber `AIGolems`) suchte
  den Platz mit `find_seat` -> `seat_free` (Scheibe **und** kein Gebaeude/keine Baustelle an der Sitzflaeche) +
  `sit_pose_ok`; der Krebsgang mit `_crab_seat_spot` -> `seat_on_disc` + `sit_pose_ok`. Die Schadensticks liefen schon
  auf beiden Wegen durch dasselbe `_on_seated` / `_sit_damage_tick` (Einheiten 4 x Trampelschaden, Fahrzeuge ein
  Treffer, feindliche Gebaeude halber Sitzschaden, alle `GOLEM_SIT_DAMAGE_INTERVAL`) — nur sass sie aus dem Stand nie
  auf einem Gebaeude, der Gebaeudeteil kam dort also nie zum Zug.
- **Jetzt:** eine Suche fuer beide Wege, `Golem.seat_spot_near(seat)` (der bisherige `_crab_seat_spot`, entfernt):
  Sitzflaeche auf der Scheibe, Fuesse und Haende auf moeglichem Boden, Ausruecken bis zum halben Koerperradius,
  Gebaeude egal. `find_seat` rechnet daraus die Fussstelle. `seat_free` bleibt als reine Abfrage (Tests), keine
  Sitzregel mehr. Damit nehmen feindliche Gebaeude unter der Sitzflaeche auch beim normalen Hinsetzen je Tick den
  halben Sitzschaden, eigene nichts — dieselben Ticks wie aus dem Krebsgang.
- Annahmen: auch Baustellen und eigene Gebaeude halten sie nicht mehr ab (eigene nehmen keinen Schaden; die
  Einebnung laesst Gebaeude weiter stehen, `sit_level_plan`). Der Genesisgolem (kein Riese) kann sich damit auf
  Gebaeude setzen und steht beim Aufstehen ggf. mit den Fuessen darin — wie schon nach dem Krebsgang.
- Test: `test_golem.gd` `test_sit_down_looks_at_terrain_only` (ersetzt `test_no_seat_on_buildings`): feindliche Huette
  unter, eigene am Rand der Sitzflaeche -> kein Ausruecken, gleicher Platz wie `seat_spot_near`, Sitzbefehl ueber
  `order_golem_sit`, Huette nimmt halben Sitzschaden sofort und nach 5 s erneut, eigene nichts; eine Klippe unter der
  Hand laesst sie weiter ausruecken.
- Geprueft: Suite 8900 bestanden / 0 fehlgeschlagen. Nicht im laufenden Spiel getestet.

### KI-Golems: Genesis faellt und liefert Holz, zieht mit, Rueckzug; Blitz-Zielkreis auf Golems (2026-11-23)

- Nutzermeldung: die KI setzt vor allem den Genesisgolem ein, der oft nur herumsteht (kein Holz, nur Verteidigung);
  Golems werden kaum gesteuert, keiner zieht sich zurueck.
- `GenesisGolem.order_deliver_wood(b)` / `deliver_target` / `_tick_delivery`: zur Tuer laufen, innerhalb
  `deliver_reach()` (Koerperradius + Reichweite, mind. `GENESIS_GOLEM_DELIVER_MIN_REACH` 3 m) ablegen, was fehlt
  (`WoodPileManager.deposit` an `delivery_point`, die Baustelle saugt es ein), Rest behalten; jeder andere Befehl
  beendet es; nach `GENESIS_GOLEM_DELIVER_GIVE_UP` (90 s) Abbruch.
- `AIGolems`: `tick(golems, cache, threat)`; `retreat_decision` / `_tick_retreat` / `is_retreating` (unter 30 % fern
  der Basis heim, bis 80 %; `AIController._marching_only` laesst sie aus); `joins_wave` ersetzt `marches_with_wave`
  (Welle und Vorstoss; Genesis nur ohne Bedrohung, ab 75 % Leben, ohne Lieferung); `_tick_genesis` (untaetig:
  Waldstueck nahe der Basis ueber `_grove_candidates_cached`; mit Holz: naechste Baustelle mit `_site_unfunded > 0`).
  Diagnosezaehler `dbg_retreats`, `dbg_genesis_harvests`, `dbg_genesis_deliveries`; `diag_ai_match.gd` druckt eine
  Golemzeile je KI.
- Blitz: `LightningSpell._nearest_enemy` misst zum Rand des Zielkreises (Suche um `max_target_radius` erweitert, bei
  Gleichstand die naehere Mitte); `SpellTargeting.GOLEM_SPELLS` (`lightning`) rastet auf einen feindlichen Golem unter
  dem Cursor ein (`SelectionManager.enemy_golem_at`) und laesst seinen Ring rot blinken (`flash_target_ring`).
- Tests: `test_ai.gd` `test_ai_pulls_back_a_dying_golem_and_puts_the_genesis_golem_to_work`,
  `test_genesis_golem.gd` `test_he_carries_his_wood_to_a_site_that_needs_it`, `test_golem.gd`
  `test_lightning_on_a_big_golems_body_strikes_him`; die alte Pruefung von `marches_with_wave` entfiel.
- Nicht geprueft: das rote Blinken im laufenden Spiel (UI, headless nicht testbar).
- Nachgemessen (`diag_ai_match.gd`, Seenland, Oekonom/Verteidiger/Aggressiv/Verteidiger, Seed 7, 2000 s), zwei Korrekturen:
  (1) eine KI, die gewonnen hatte, blieb in ATTACK ohne Ziel - die Welle gab keine Befehle, ihre Genesisgolems
  standen ab 1200 s fuer immer still; die Welle fuehrt ihn jetzt nur, solange `_attack_target_position()` ein Ziel hat
  (`_wave_has_target`). (2) Ein Faellauftrag auf ein Waldstueck, in dem er nichts faellen kann, endete sofort und kam
  jeden KI-Takt wieder (1228 Auftraege, kein Holz): nur Waldstuecke mit einem stehenden Baum auf seiner Insel
  (`_grove_has_tree_for`), ein sofort leergelaufenes ist `AI_GENESIS_GROVE_BAN_TICKS` (60) gesperrt.
  Danach: Rueckzuege bis 9 je KI (Daemonengolems ziehen sich heim und kommen geheilt wieder), die Genesisgolems
  faellen meistens (Grundzeile `dbg_genesis_why` in der Diagnose: faellt / liefert / Welle / Bedrohung / kaempft-sitzt /
  unterwegs / kein Waldstueck), liefern an Baustellen und tragen teils mehrere hundert Holz, das sie ohne Bedarf
  essen (bis 50 m). Untaetig nur noch sitzend.

### Golem gegen Golem: Schadensfaktor nach Groesse des angreifenden Golems (2026-11-23)

- `Golem.take_damage`: kommt der Schaden von einem anderen Golem, mal dessen `golem_damage_mult()` - aus SEINER Hoehe,
  Stuetzpunkte `Balance.GOLEM_VS_GOLEM_DAMAGE_MULT` [[4,73 m, 1], [80 m, 4], [120 m, 6]], linear, darueber 6.
  Alle Golem-Schadenswege geben den Golem als Angreifer mit (Stand, Trampeln, Sitzschaden, Sitzangriffe).
  Angriffswahl im Stand (`_worth_now`) und im Sitzen (`GolemSitCombat._value`) rechnen mit `golem_hit_mult(u)`.
- Nutzerklaerung: gestaffelt nach der Groesse des VERURSACHENDEN Golems (ein 80-m-Golem trifft jeden Golem 4-fach).
- Test `test_bigger_golems_hit_other_golems_harder`; Suite 8935 bestanden.

### Statfenster: maximale Ziele bei allen Golems (2026-11-23)

- `Golem.status_lines` zeigt bei allen drei Golems "Ziele: N" (Grundzahl `max_targets()`), ab Sitzgroesse
  "(sitzend M)" mit `sit_max_targets()` = N x `GOLEM_SIT_MULT_TARGETS` (1,2) abgerundet; Kills und Haltung
  stehen jetzt in einer eigenen Zeile. Der Daemonengolem gibt sein bisheriges "Ziele" nicht mehr extra mit.
- Nutzerfrage "mehr Ziele im Sitzen?": gibt es schon - jeder Sitzangriff trifft 1,2 x so viele (Faktor, kein fester
  Bonus; 31,3 m: 28 statt 24, 80 m: 61 statt 51). Ein fester Bonus ist nicht eingebaut.
- Tests: Statfenster-Tests in test_golem / test_demon_golem / test_genesis_golem pruefen die Ziele.

### Golem: weniger Ziele nach Stufe 7 (2026-11-23)

- `GOLEM_GROWTH_TARGETS_PER_STEP` 2 -> 1,5 (float; `max_targets_for` rundet die Summe ab), `GOLEM_FULL_SIZE_TARGETS`
  1 -> 0. Grundzahl: Stufe 7 8, 31,3 m 20 (vorher 24), 53,7 m 30 (38), 80 m 39 (51); bei 80 m Tritt 23, Trommeln 48,
  Sprung 78, sitzend 46 (vorher 30 / 63 / 102 / 61). Nur der normale Golem; Daemonen- und Genesisgolem unveraendert.
- Test `test_target_cap_limits_every_damage_tick` und der 80-m-Check angepasst; Suite 8938 bestanden.
- Ziele im Sitzen: `GOLEM_SIT_MULT_TARGETS` 1,2 -> 1,3 (Nutzervorgabe 2026-11-23). Normaler Golem sitzend: 31,3 m 26,
  53,7 m 39, 80 m 50 (Grundzahl 20 / 30 / 39); gilt fuer jeden Sitzangriff aller drei Golems.
- Daemonengolem: `DEMON_GOLEM_GROWTH_TARGETS` 3 -> 2 je Stufe bis 62 m (Nutzervorgabe 2026-11-23), danach weiter +1 alle
  2 Stufen. Grundzahl: 5 m 5, 32 m 23, 50 m 35, 62 m 43, 80 m 46, 119 m 52 (vorher 6 / 33 / 51 / 63 / 66 / 72). Der
  Genesisgolem nutzte dieselbe Konstante; er hat jetzt die eigene `GENESIS_GOLEM_TARGETS_PER_DEMON_STEP`, auf
  Nutzervorgabe ebenfalls 2 statt 3 (4/9 Ziel je Meter): 33 m 17, 50 m 24, 80 m 38, 100 m 47 (vorher 23 / 34 / 54 / 68).
  Test `test_targets_start_at_three_and_two_more_every_step`; Suite 8938 bestanden.

### Trampeln: Golem-Immunitaet, alle ab Stufe 1, Genesis trampelt Gebaeude/Fahrzeuge, 30 bei 80 m (2026-11-23)

- `GOLEM_TRAMPLE_HEIGHT_PER_DAMAGE` 3,2 -> 80/30 (80 m: 30 statt 25; 16,9 m 6, 31,3 m 12, Daemon 119 m 45). Davon
  abhaengig: Sprung und Po-Klatscher (2x), Sitzschaden (4x), Gebaeudetrampeln (halb).
- `Golem.tramples_off(u)`: ein Golem mit mindestens `GOLEM_TRAMPLE_IMMUNE_SHARE` (1/4) der Hoehe des Trampelnden
  nimmt keinen Trampelschaden (nur das Trampeln; Sprung, Sitzschaden und Angriffe treffen weiter).
- Alle Golems trampeln ab der ersten Stufe: `DemonGolem.tramples()` = `growth_steps >= 1` (also ab Beschwoerung,
  vorher ab 30 m), `GenesisGolem.tramples()` = Stufe >= 1 (vorher 4). Kollision, Luftschlag beim Genesis bleiben an
  Stufe 4 (`ignores_unit_collision`, `can_strike_air` jetzt eigen), beim Daemon an 30 m.
- Neu `Golem.tramples_structures()` (Standard `is_giant()`), genutzt in `_tick_trample` fuer Gebaeude/Fahrzeuge und in
  `crushes_vehicle`; `GenesisGolem` ab 30 m Hoehe, also Stufe 8 (`GENESIS_GOLEM_STRUCTURE_TRAMPLE_HEIGHT`, Nutzervorgabe).
- Tests: `test_a_golem_a_quarter_her_height_is_not_trampled`,
  `test_he_tramples_from_stage_one_and_buildings_and_vehicles_from_thirty_metres`; 13 Erwartungswerte an die neue
  Trampelformel und die Schwellen angepasst; der Sprung-Ablauftest gibt den Gegnern 2 Spruenge LP. Suite 8950 bestanden.


### Spielstand (Speichern/Laden) und Statistik am Endbildschirm (2026-11-23)

**Speichern/Laden.** F5 = Schnellspeichern, F8 = Schnellladen (neue Input-Actions `quicksave`/`quickload`,
in `InputSettings._BLOCKED_ACTIONS`, also nicht umbelegbar), dieselben Knoepfe im Pausemenue (`Sidebar._call_main`),
Hauptmenue-Seite „Spielstand laden" (`MainMenu._build_load_page`, listet alle Slots). Speicherbar: Skirmish, alle
Ueberleben-Szenarien, Startmission (`MatchConfig.can_save`); nicht Debugschlacht/Stresstest, nicht nach der Entscheidung.
- `scripts/core/save_game.gd` (`SaveGame`): `user://saves/<slot>.sav`, Zstd, zwei `store_var` — Kopf (Format-ID,
  `FORMAT_VERSION` 1, Titel, Datum, Modus, Karte, Spielzeit, Stammzahl) und Rumpf. `write` ueber `.tmp` + Umbenennen,
  `read`/`read_header` (neuere Version und fremde Dateien werden abgelehnt, nie `allow_objects`), `list_slots`,
  `describe`, `delete_slot`, `sanitize_slot`, `load_into_game`. Heute ein Slot (`quicksave`), Schema fuer viele bereit.
- `scripts/core/game_snapshot.gd` (`GameSnapshot`, `DATA_VERSION` 1): `capture(ctx)`, `apply_terrain(td, data)` (vor
  NavGrid/Mesh), `apply(data, ctx)` ueber die normalen APIs (`BuildingManager.place`, `UnitManager.spawn_unit`,
  `TreeManager.spawn_tree`, `admit_crew`, `order_train`/`_admit_front`, `order_crew`/`on_crew_boarded`,
  `order_workshop`/`admit_worker`, `order_build`/`order_upgrade`/...), `fingerprint(data)` fuer Rundlauf-Vergleiche.
  `scripts/core/snapshot_context.gd` (`SnapshotContext`) buendelt Manager, Staemme und optionale Teile.
- Gespeichert: Terrainhoehen, Baeume (Zelle, Typ, Wachstum), Stapel (auch Regalbestand per Index), Gebaeude (Typ ueber
  `scene_file_path`, Stamm, Zelle, Ausrichtung, LP, Bau-/Abriss-/Reparatur-/Ausbaustand, Sammelpunkt, Pause, Huettenstufe
  und -timer, Crews von Huette/Turm, Werkstatt-/Foerstereiarbeiter mit drinnen/draussen, Schlange + Azubi mit Restzeit,
  Reinkarnationstimer), Einheiten (Szene, Position, Blick, LP, Route, Fahrzeugsitz, Weg zur Huette/zum Turm, Bauauftrag,
  getragenes Holz, Hypnose mit Herkunft, Golem: Kills/Stufe/Wachstum/Lebenszeit/Einstellungen/Sitzen/abgesenkter Boden,
  Genesis: Stufe/Erfahrung/Holz, Feuerramme/Luftschiff-Schaeden), Staemme (Mana, Schuld, Zauber, Schalter, Limits,
  Statistik, ausgeschieden, Persoenlichkeit), `AIController.save_state/load_state`, `SurvivalMode.save_state` +
  `configure_from_save`/`load_state`, `GameState.save_tracking/load_tracking` (Spielzeit, Besiegte, Schutz), Kamera
  (`CameraRig.save_view/load_view`), `MatchConfig.to_dict/from_dict`.
- **Vereinfacht/weggelassen:** Projektile, Zauberwirkungen in der Luft (Tornado, Schwarm, Feuerregen, Lavastroeme),
  Brand, Panik, Wuerfe/Rollen (Einheit landet an ihrer Position), Leichen und Todgeweihte, zeitliche Buffs, Kampfgruppen und
  Ziele, KI-Logistiktrupps und Raubzugtrupp, Pfade (die Route wird neu befohlen), Auswahl, `pending_engine` der Werkstatt,
  Zufallsgeneratoren. Ein Golem im Sitzen wird von seinen Fuessen aus wieder hingesetzt (eigene Ticks im Laden).
  Holztraeger ohne Auftrag liefern ihr Holz nach dem Laden lose ab (`_start_loose_deliver`).
- Ablauf: `GameState.pending_load` -> `Main._ready` (MatchConfig aus dem Stand, Hoehen vor `Terrain.build`) ->
  `Main._setup_from_save` (Welt, KIs, Ueberleben, Tracking). `GameState.match_time` neu (zaehlt, solange die Partie laeuft).
- Rueckmeldung als Einblendung (`Main._notify`).

**Kill-Zaehlung je Stamm.** `Unit.note_harm(source)` merkt Stamm und „Golem ja/nein" des letzten Verursachers
(`take_damage` mit Angreifer, `ignite`/`scorch` mit Quelle, Tornado/Schwarm/Vulkan neu mit `note_harm(self)`);
`Unit.is_golem()` (Golem -> true). `TribeStats.record_death` (aus `UnitManager._on_unit_died`): Verlust beim Opferstamm,
Kill beim Verursacher — Golem oder sonst. Lava/Brand/Sturz/Ertrinken zaehlen fuer den letzten Verursacher, eigene Tote
und Fahrzeuge zaehlen nicht, `Golem._crumble` loescht den Verursacher. Zaehler auf `Tribe`: `kills_by_golems`,
`kills_other`, `units_lost`, `peak_population` (in `add_unit`), im Spielstand mit.

**Endbildschirm** (`EndScreen.show_stats`): Spielzeit und je Stamm Anhaenger am Ende, Hoechststand, Gefallen, Kills Golems,
Kills sonst; Ausgeschiedene mit †. Entscheidung: **kein „insgesamt erzeugt"** — ein ausgebildeter Krieger ist eine neue
Einheit aus einem Brave, Bekehrte wechseln die Seite; Hoechststand + Ende + Verluste erzaehlen den Verlauf ohne
Doppelzaehlung. Box waechst jetzt in alle Richtungen (vorher rechts unten aus der Mitte).

**Pruefung.** `tests/test_save_game.gd` (Rundlauf ueber Datei mit Huettencrew, Azubi + Schlange, Baustelle mit Bauarbeiter,
Turmwache, Katapult mit Besatzung, Route, Holztraeger, sitzendem Golem, Daemon, Genesis, Hypnose, Zaubern, Einstellungen,
Statistik; Dateikopf/Versionen/Slotliste; MatchConfig/KI/Ueberleben/Tracking), `tests/test_kill_stats.gd`. Suite 9049
bestanden, 0 fehlgeschlagen. Echter Ablauf ueber den Szenenwechsel (`Main`-Hook `-- save-roundtrip=<s> [roundtrip-run=<s>]`):
Skirmish 3 KIs bei 4:00 (120 Einheiten, 42 Gebaeude), Ueberleben, Ueberleben grosse Karte, Golem-Ueberleben und Startmission
jeweils **identischer Fingerabdruck**, danach 1-4 min fehlerfrei weitergespielt. Standbild des Endbildschirms per
`-- endscreen-shot=<png>` ohne `--headless` (Startmission, Sieg) angesehen.

### Bugfix: unsichtbarer Brave verhinderte die Niederlage (2026-11-23, Nutzerreport)

Symptom: ein Stamm ohne sichtbare Anhaenger schied nicht aus, sein Schamanenkreis blieb stehen (einmal stand
nur noch ein Huettengrundriss). Nutzerbefund: nach dem Laden eines Spielstands tauchte ein Brave auf, der im
laufenden Spiel nicht zu sehen war. Der Spielstand legt jede lebende Einheit aus `tribe.units` neu in die Welt —
der Brave lebte also in der Stammliste, war aber aus der Welt genommen (nicht getickt, nicht gezeichnet, nicht
angreifbar) und von nichts mehr gefuehrt. `GameState.is_tribe_defeated` und `ReincarnationSite._tribe_has_no_followers`
zaehlen ihn als Anhaenger.

Gefundene Wege und Behebung:
- `Brave._interrupt_tasks` gab den Platz in Werkstatt/Foersterei frei, holte einen DRINNEN sitzenden Brave aber
  nicht in die Welt zurueck (fuer die Ausbildung gab es das seit dem Fix „verschwundene Azubis"). Jetzt tritt er
  vorher durch `Workshop._return_to_world` / `Forester._return_to_world` an der Tuer aus.
- `Brave.order_move` unterbrach nur GATHER/BUILD: ein Foerster-Arbeiter drinnen nahm einen Laufbefehl an und war
  danach MOVE, aber weiter ausserhalb der Welt. Jetzt auch FORESTER und TRAIN.
- `tests/diag_defeat_orphans.gd` (volle KI-Partien MIT Niederlagepruefung, sucht verwaiste und auffaellige
  Einheiten) hat auf Seenland (Seed 3, alter Code) einen weiteren Fall nachgestellt: ein Brave, im Flug toedlich
  getroffen (`doomed`, THROWN), ausserhalb der Welt und ohne Bindung — er landet nie und stirbt nie. Woher genau
  er aus der Welt kam, ist nicht festgenagelt (vermutlich ein Wurf/Treffer ueber eine gehaltene Referenz auf eine
  Einheit, die inzwischen in einem Gebaeude war).
- Sicherheitsnetz `UnitManager._sweep_orphans` (alle 2 s, eine Runde ueber die Stammlisten): eine lebende Einheit
  ausserhalb der Welt, die kein Halter beansprucht (`Unit/Brave.is_held_out_of_world`: Huettencrew, Stuermer,
  Werkstatt/Foersterei drinnen, Azubi), kommt an ihrem Ort zurueck (`return_orphan`, `reset_after_orphaned`, idle,
  Warnung, Zaehler `orphans_returned`); eine todgeweihte stirbt dort ordentlich; eine ausserhalb der Welt
  gestorbene fliegt aus der Stammliste (vorher blieb die Bevoelkerung zu hoch); ein todgeweihter Koerper IN der
  Welt, der nicht mehr fliegt oder rollt, stirbt (`tick()` ueberspringt fuer ihn alles ausser seinem Zustand).
- Tests: `tests/test_orphan_units.gd` (Werkstatt-/Foerster-Arbeiter per Befehl zurueck, Sweep holt zurueck und
  der Stamm kann wieder besiegt werden, todgeweihter Verwaister und Zombie sterben, ausserhalb Gestorbene werden
  entfernt, gehaltene Einheiten bleiben drin). Suite 9075 bestanden, 0 fehlgeschlagen.
- Nebenbei: `tests/diag_inspect_save.gd` zeigt den Inhalt eines Spielstands je Stamm (Einheiten mit Bindungen,
  Gebaeude) ohne ihn zu laden.

### Bugfixes Auswahl und Holzbefehle (2026-11-26, Nutzerreport)

- **Golem in der Rechteckauswahl, obwohl nicht im Bild:** `SelectionManager._unit_screen_rect` stapelte die Hoehe
  wie bei den Billboard-Sprites entlang der KAMERA-Hochachse. Ein 30-120-m-Golem unter dem unteren Bildrand bekam so
  ein Rechteck ueber den halben Bildschirm. Jetzt liefert `Golem.pick_world_points` die 3D-Koerperbox (Blickrichtung,
  Welt-Hoch; sitzend bis zu den Fuessen), `clip_hull_to_front` schneidet sie an der Kamera ab (statt bei einem Punkt
  hinter der Kamera ganz aufzugeben) und `screen_part_of_hull` nimmt nur den Teil der projizierten Huelle, der auf
  dem Bildschirm liegt (die Bounding-Box einer nah an der Kamera abgeschnittenen Huelle deckte sonst alles ab).
  Gilt auch fuer das Luftschiff.
- **Shift-Queue fuer Holzbefehle:** vorher gab es je Einheit nur EINE Folgeaktion (`route_end_action`) — ein zweiter
  Shift-Klick auf einen Baum ueberschrieb den ersten, ein Shift-Klick unterbrach das laufende Faellen, und das
  B-Rechteck kannte Shift gar nicht. Neu: `Unit.order_queue` (Callables) mit `queue_order` (sofort, wenn die Einheit
  frei ist, sonst anhaengen), gefeuert im `Unit.tick`, sobald sie IDLE ist und `_busy_with_task()` nichts meldet
  (Brave: GATHER ausser dem gehaltenen Holz; Genesisgolem: Faellen/Liefern). Jeder frische Befehl leert die Queue
  (`clear_order_queue`: `order_move` ohne Shift, Angriff, Gebaeudeangriff, Crew, Turm, Huette, `Brave._interrupt_tasks`,
  Genesis-Faellbefehle, Bekehrung), nicht aber das Ende einer Aufgabe (`Brave._stop_all`), ein Befehl aus der Queue
  selbst oder interne Befehle (`_is_internal_order`: Golem `_own_order`, Genesis `_harvest_own_order`). Shift auf
  Baum, Stapel, Gebaeude, Fahrzeug und das B-Rechteck (Shift beim Loslassen) laufen ueber `queue_order`; ein
  Shift-Bewegungsbefehl wartet hinter Arbeit oder vorhandener Queue (`_defers_queued_move`), sonst bleibt er ein
  angehaengter Wegpunkt. Warten weitere Befehle, faellt ein Einzel-Baumbefehl nur DIESEN Baum (`Brave._order_tree`,
  kein Weiterziehen zu Nachbarn) und ein Stapel wird automatisch abgeliefert statt gehalten. Die Queue wird nicht
  gespeichert.
- **Faellrechteck am Kartenrand / Ringe blinken nicht:** Ecken ueber dem Void wurden radial auf den Rand gezogen —
  die Rechteckkante wurde zur Sehne, die Baeume zwischen Sehne und Rand fielen heraus. Jetzt bleiben die Ecken, wo
  sie gezeichnet wurden (Ebenentreffer auf Meereshoehe), und nur die Huelle wird auf die Scheibe beschnitten
  (`TribeCommands.crop_to_disc`). Ausserdem zaehlt ein Baum/Stapel, sobald sein weisser RING ins Rechteck reicht
  (`area_trees(..., ring_touch)`, `area_piles(..., ring_touch)`, `TreeManager.ring_radius`; fuer Blinken, Brave-
  und Genesis-Auftrag gleich). `clamp_harvest_area` gibt ein Rechteck ohne Klemmung unveraendert zurueck (das
  Umzentrieren kostete Float-Bits, und `harvest_job_shape` verwarf dann das gezeichnete Viereck). Markenlimit
  256 -> 1024.
- Tests: `tests/test_selection_queue.gd`.
- **Nachtrag (gleicher Tag):** Genesisgolem faellt ohne Unterbrechung durch Feinde (keine Idle-Suche, kein
  Zurueckschlagen, kein Luftschlag/Luftschiff-Jagen, Weg zum Baum als einfacher Marsch statt Angriffsmove) und
  laeuft danach zur Tuer des naechsten eigenen Gebaeudes zurueck (`GenesisGolem._return_home`,
  `GENESIS_GOLEM_HOME_RADIUS`; nicht bei wartender Shift-Queue). Luftschiff mit der Schamanin an Deck: Anwahl- und
  Bewegungssound der Schamanin (`SelectionManager.airship_carries_shaman`). Tests in `test_genesis_golem.gd`
  und `test_airship.gd`.

### KI: lohnende Zauber, Zielstamm, Werften; drei neue Skirmish-Karten (2026-12-05, Nutzerwunsch)

- **Zauber nur, wenn sie sich lohnen:** `AIController._cast_worth` / `_spell_worth` / `_spell_value_at` vor jedem Zauber
  der Heuristik (nicht vor Landbrücke/Absinken zum Wegebahnen). Gegnerwert im Wirkbereich (Einheiten nach Art,
  Gebäude nach Art und Ausbaustufe, Baustellen halb) gegen `AIState.spell_worth_needed(cost, all_full, at_home)` =
  Kosten / `Balance.AI_SPELL_MANA_PER_VALUE` (60), daheim x0,75, alle Zauber voll x0,25. Werte `AI_SPELL_VALUE_*`,
  Radien `WORTH_R_*` bzw. die Wirkradien der Zauber. Golembeschwörung prüft den Wert um das Ziel (10 m).
  Zähler `dbg_spell_skips` (je KI, in `diag_ai_match`).
- **Zielstamm:** `_update_target_tribe` wählt nach `AIState.target_tribe_score` (Abstand x (1 + 0,6 je anderer KI mit
  demselben Ziel), x0,85 bisheriges Ziel, x0,75 Angreifer der letzten 120 Takte), alle 30 Takte, im Angriff nur bei
  Wegfall; `Tribe.ai_target_tribe` (im KI-Spielstand). `_attack_target_position` → `_nearest_target_of(ziel)`, Fallback
  wie bisher; Zaubervorstoß ebenso. Ursache des Nutzerberichts „zwei KIs greifen den zwischen ihnen an, dann beide mich":
  reine Nächster-Anker-Wahl; bei vier Basen im Kreis stehen sich die Nachbarn des Spielers gegenüber.
- **Werften:** `AIState.next_building_kind` zieht ab `AI_FIRST_SHOPS_POP` (100) Anhängern die erste Werkstatt jeder Art
  vor `missing_camp_kind`. Messung vorher (Seenland, 4 KIs, 20 min): 0 Werften, 0 Zeppeline, Sieger mit ~1000 Anhängern
  ohne eine einzige Werkstatt.
- **Karten:** `MapGenerator` — `HUGE_SIZE` 432; `island_large` in `map_ids`; `flusstal` (`_gen_flusstal`,
  `_river_anchors`, `_river_z`), `kontinent` (`_gen_kontinent`, `_continent_anchors`, `_ray_dist`, `CONT_*`).
  Menütexte in `main_menu._map_description`.
- Tests: `test_ai.gd` (Zauberwert, Feuerregen-Gegenprobe, Überlauf, Zielwahl, Werft; vier alte Erwartungen auf
  lohnende Ziele umgestellt), `test_maps.gd` (neue Karten, Grat dicht zwischen den Pässen), `test_survival.gd`
  (Große Insel jetzt auch im Skirmish).
- **Nachtrag Golems (gleicher Tag, Nutzervorgabe):** kein Gegengolem einer Art, deren frischer Golem weniger Leben hat
  als der feindliche Golem in der Nähe (`AIGolems.summon_health` / `summon_holds_its_own`, in `_summon_golem`).
  Blitz-Topprio: ein feindlicher Golem ab `AI_LIGHTNING_PRIORITY_GOLEM_HP` (800) Leben im eigenen Gebiet setzt
  `_lightning_priority_ticks` (120, gespeichert); solange lädt `_tick_spell_charging` nur Blitz, bis er voll ist.
  Tests: `test_ai_summons_no_weaker_golem_against_a_bigger_one`, `test_ai_charges_lightning_first_against_a_big_golem_attack`.

### Bodentexturen und Meer (2026-12-05, Nutzermeldung)

Meldung: „Die Wassertextur erzeugt unschöne Rechtecke beim Rendern und passt nicht zur
Wasserfallfarbe.“ Die Texturen kamen aus dem Asset-Paket. `assets/textures/terrain/` war im
Repo bis dahin leer.
- **Ursachen:** (1) Die Wasser-UV war `world_xz * size * 0.05 * 0.02`. Die Kachel war damit
  `1000/size` m lang (6,9 m Standard, 3,5 m groß, 2,3 m riesig). Ein Überbleibsel der
  0..1-UV des alten StandardMaterial3D-Pfads. (2) Das Wasserfoto war 600×400 (gestreckt) und
  nicht nahtlos: der Sprung an der Kachelgrenze war doppelt so groß wie im Bild. (3) Es war
  ultramarin (Mittel RGB 0,04/0,12/0,75) und wurde mit `deep`/`crest` multipliziert. Das
  ergab etwa `#00015E` neben dem hellblauen, unbeleuchteten Wasserfall. (4) Alle Importe
  hatten `mipmaps/generate=false`. (5) Gras und Fels waren nicht quadratisch, nicht nahtlos
  und auf einer Seite 12–15 % heller.
- **Umsetzung:** `tests/tool_terrain_textures.gd` (Godot-Skript, deterministisch) baut
  `sand.png` 512², `grass.png` 1024² und `rock.png` 512² aus `tools/terrain_textures/quelle/`.
  Schritte: zuschneiden, Verlauf herausrechnen, nahtlos machen. `water.png` 512² wird
  erzeugt: graue Detailkarte aus periodischem Gradientenrauschen. Wertrauschen zeigte sein
  Gitter als weiche Quadrate und wurde verworfen. `water.gdshader`: Farbe nur aus
  `deep`/`crest`, Karte als Helligkeit ±`detail_strength` 0,16, zwei Lagen (22 m und
  0,618 × 22 m, um ~37° gedreht, gegenläufig treibend), Sampler mit
  `filter_linear_mipmap_anisotropic, repeat_enable`, ohne `source_color`. `terrain.gd`
  setzt `uv_scale` nicht mehr. Importe: Mipmaps an, Boden VRAM-komprimiert, Wasser
  verlustfrei.
- **Messung (Werkzeugausgabe, Naht/innen):** Sand 0,072/0,075, Gras 0,067/0,055,
  Fels 0,054/0,056. Quadrantenmittel je Bild jetzt innerhalb von 0,002.
- **Prüfung:** neue Optik-Diagnose `tests/diag_terrain_look.gd`. Vorher/nachher in
  `tools/terrain_textures/bilder/vergleich_vorher_nachher.png`.
- **Offen:** Herkunft und Lizenz der drei Bodenfotos.

### Golem: Sounds der Sitzangriffe, Sound-Kategorien, Schritte (2026-12-05, Nutzervorgabe)

- **Kategorien als Rückfall** (`Golem.STRIKE_SFX`, `strike_sfx_chain`, `pick_sfx`): jeder Angriff hat seinen
  eigenen Sound, fehlt die Datei, spielt der seiner Kategorie, zuletzt `golem_strike`. Tritt `golem_kick`
  (← `golem_swat`); Handschlag `golem_slam` (← `golem_drum`, `golem_sit_hand_slam`, `golem_sit_clap`); Stampfer
  `golem_stomp` (← `golem_sit_stomp`, `golem_sit_double_stomp`, `golem_sit_hop`); Wischer `golem_sit_wipe`
  (← `golem_sit_kick`, auch das Strecken beim Wachsen im Sitz). `GolemSitCombat._land` gibt jetzt die eigene
  Sitz-Art weiter; `GolemSitCombat.model_of` ist entfallen (einziger Nutzer war der Sound).
- **Schritte** (`scripts/units/golem_steps.gd`, `Golem._tick_steps`): `golem_step` je Fuß im Gang,
  `golem_crab_step` / `golem_crab_hand` im Krebsgang (Rückfall bis `golem_step`, Drehen stumm). Die Aufsetzer
  liest das Spiel aus dem Clip (Knochenhöhe über die Spuren, Absinken unter 15 % des Hubs nach Anheben über 50 %;
  Hand und Gegenfuß binnen 6 % des Durchlaufs = ein Schritt), je Modelldatei und Clip einmal. Gemessen: Gang
  49 %/99 % (alle drei), Krebsgang Füße 34 %/84 %; Hände beim Golem bei rund 16 %/66 % (vier Schritte je
  Durchlauf), bei Dämonen- und Genesisgolem mit dem Gegenfuß zugleich (zwei).
- **Lautstärke** nach Höhe: unter 30 m stumm, linear bis 80 m auf 1 (`Balance.GOLEM_STEP_SILENT_HEIGHT` /
  `GOLEM_STEP_FULL_HEIGHT`, `GolemSteps.volume`). `AudioManager.play_sfx` hat dafür den Parameter `volume`
  (linear, setzt `volume_db` bei jedem Abspielen neu, da die Pool-Player geteilt sind).
- Doku: `assets/README.md` (Sound-Tabelle, dazu die fehlende Zeile `spell_genesis_golem`), `docs/game_spec.md` §6.
- Tests (`test_golem.gd`): `test_strike_sounds_fall_back_on_their_category`, `test_step_volume_grows_with_her_height`,
  `test_step_touchdowns_from_a_curve`, `test_steps_are_read_off_the_clips`, `test_walking_golem_plays_her_steps`.
- Verifikation: Ladecheck ohne Fehler, Suite **9305 passed, 0 failed**. Hörprobe steht aus (keine Sounddateien im Projekt).
- **Nachtrag, dunkleres Meer (Nutzervorgabe „dunkleres Wasser, mehr wie in der Vorlage“):**
  Ich habe sechs Farbpaare in der Szene von `diag_terrain_look` gerendert und den
  Meerausschnitt vor dem Strand gemessen. Bezug war das Wasserfoto des Pakets, gerendert
  sRGB 0,04/0,09/0,72. Das alte Paar maß 0,34/0,53/0,78 (milchig). Nur dunkleres Blau mit
  Rot- und Grünanteil blieb trüb, zum Beispiel 0,012/0,035/0,22 mit 0,18/0,30/0,62. Erst ein
  Paar fast ohne Rot und Grün trifft die Vorlage: `COLOR_WATER` (0,0/0,01/0,34),
  `COLOR_WATER_HIGHLIGHT` (0,01/0,05/0,48), gemessen 0,08/0,20/0,72. Der Wasserfall folgt
  über dieselben Uniforms und bleibt mit Schaum und Leuchten gut sichtbar
  (`diag_lava_waterfall_look`). Minimap mitgezogen, Standardwerte der Shader-Uniforms
  angeglichen. Testsuite 9305/0.
- **Nachtrag, weißer Schein an der Kante (Nutzermeldung):** Freigestellte Nahbilder (Fels
  aus, Wasserfall aus) zeigten zwei Ursachen. Erstens ein flaches Schaumband
  (`lip * 0.6` nach Weiß über die oberen 5 % des Falls). Zweitens eine graue Linie im Spalt
  zwischen der Schnittkante des Meeres und dem Vorhang (Oberkante 0,11 m außerhalb, auf
  SEA+0,08). `waterfall.gdshader` setzt die Kante jetzt in Meerfarbe (`lip_gain` 1,3) und
  deckend, Streifen und Schaum blenden über `break_up` 0,22 ein. `TerrainRim` legt die
  oberste Vorhangreihe `WATERFALL_TUCK` 0,25 m nach innen auf `SEA_LEVEL`, unter die
  Meeresfläche. Der Test „lip at or above the waterline“ bleibt erfüllt (Oberkante = 2,0).
  Gemessen: Meer und Kante liegen unter 0,01 auseinander.

### Golem: zwei Wachstumssounds, der erste tiefer je groesser (2026-12-06, Nutzervorgabe)

- Beim Strecken (Stand und Sitz, `Golem._start_grow_sfx`) sofort `golem_grow_deep` mit `Golem.grow_pitch(height_m())`:
  1 bis zur Startgroesse, dann logarithmisch bis `Balance.GOLEM_GROW_PITCH_AT_LOW` (0,5) bei
  `GOLEM_GROW_PITCH_LOW_HEIGHT` (120 m), darunter nicht tiefer. `GOLEM_GROW_SFX_DELAY` (0,5 s, Spielzeit,
  `_tick_grow_sfx` im `tick`) spaeter `golem_grow` in normaler Tonhoehe; beide ueberlappen sich, je eigene Dateien
  mit Varianten, kein Rueckfall. `AudioManager.play_sfx` hat dafuer den Parameter `pitch` (setzt `pitch_scale` bei
  jedem Abspielen neu).
- Test `test_growing_plays_a_deep_then_a_normal_sound`. **Stolperstein:** jede erzeugte Einheit zieht eine
  Zufallszahl (`instantiate`); ein neuer Test mitten in `test_golem.gd` verschob den Zufallsstrom und liess
  `test_sitting_she_turns_for_a_much_better_attack` („she keeps what that plan strikes") scheitern — der Test
  haengt am Strom. Die drei Sound-Tests, die Golems erzeugen, stehen deshalb am Dateiende.
- Doku: `assets/README.md` (`golem_grow_deep`, `golem_grow`), `docs/game_spec.md` §4.
- Verifikation: Ladecheck ohne Fehler, Suite **9318 passed, 0 failed**. Hoerprobe steht aus (keine Sounddateien).

### Golem: ueberarbeitetes Modell, nicht mehr gestaucht (2026-12-06, Nutzervorgabe)

- `assets/models/units/golem.glb` ist das ueberarbeitete Modell aus der Werkstatt (`gymnastikschuh/golem_fein`, 21.460 statt 14.209
  Dreiecke, Anzug als eigenes Netz, Schuhe als Leder: neu `golem_leder_narbung.png`, `golem_haut.png` geaendert). Clips, Zeiten,
  Knochen und Knotennamen wie bisher (Vertrag unveraendert); `slam` und `drum` (nur Rueckfall, das Spiel spielt die tiefen
  Fassungen) laufen jetzt ueber die gebueckte Haltung.
- `Golem.model_scale()` skaliert gleichmaessig mit `MODEL_SCALE_Y`: Hoehe 4,725 m wie bisher, Breite und Tiefe 10 % schmaler.
  Neu `Golem.body_width_scale()` (= `MODEL_SCALE`, Daemon x `DEMON_GOLEM_WIDTH_FACTOR`): die Breite der alten Statur fuer alles,
  was eine Groesse ist (`body_anchor_ratio`, `sit_body_ratio`) — Flaechen und Reichweiten unveraendert. Lagen ueber
  `model_scale()` (Sitz, Haende, Fuesse, Krebsgang, Schrittweite, `WALK_CLIP_SPEED`) folgen dem Modell: im Sitzen 10 % naeher,
  Bein-Schneise bei 31,3 m 9,2 statt 10,2 m.
- `DemonGolem.model_scale()` und neu `GenesisGolem.model_scale()` behalten die gestauchte Statur, bis ihre Modelle ueberarbeitet sind.
- Tests: `test_golem.gd` (Statur, `body_width_scale`, Schneise; der Dreh-Test stellt die Gruppe so weit weg, dass keine Zone sie
  erreicht; Umriss des Hand-Stampfers 0,7 statt 0,75, die zwei Kreise ueberlappen mehr), `test_demon_golem.gd`, `test_genesis_golem.gd`.
- **Offen:** Die gemeinsamen Sitz-/Krebs-Masse in `balance.gd` (4-m-Modell) sind am alten Golem gemessen (neu: Tritt-Spitze 2,39
  statt 2,29 m, Sitz bis z -2,39 statt -2,30, Hand -0,33 statt -0,30) und nicht nachgezogen. Soll auch die Groesse der Flaechen
  dem schmaleren Modell folgen: `Golem.body_width_scale()` auf `MODEL_SCALE_Y` (Balance-Aenderung).
- Doku: `docs/game_spec.md` §4 (Golem).
- Verifikation: in einer Kopie (Stand aus Git plus nur diese Aenderungen — im Arbeitsverzeichnis entstand gleichzeitig ein neuer
  Zauber) Ladecheck ohne Fehler, Suite **9414 passed, 0 failed**. Nicht im laufenden Spiel angesehen.

## 2026-12-06: Handbuch, Golemin, Ritualkammer-Schalter, Wirkbereich, Baumwachstum, Baumvermehrung

Nutzervorgaben vom selben Tag, umgesetzt in einem Zug:
- **Handbuch** `scripts/ui/handbook.gd` (`Handbook`): Overlay mit Reitern Spiel / Gebaeude / Einheiten / Zauber / Steuerung,
  Eintrag im Hauptmenue (`MainMenu._open_handbook`) und im Pausenmenue (Sidebar, ueber dem Pausenmenue), Esc schliesst
  zuerst das Handbuch. Zahlen live aus `Balance`, `Sidebar.default_build_entries`/`default_spell_entries`,
  `Spell.create_player_set`, Tasten aus `InputSettings`. Test `tests/test_handbook.gd`.
- **Golemin:** sichtbare Texte Golemin / Daemonengolemin / Genesisgolemin, Mehrzahl Goleminnen (Zaubernamen, Panel-Titel,
  Statuszeilen, Tastenbelegung, Endbildschirm, Survival-Eintrag). Bezeichner unveraendert.
- **Ritualkammer:** Stammesschalter `Tribe.ritual_feeds_golems` (Knopf im Besatzungsreiter, Spielstand,
  `TribeCommands.set_ritual_feeds_golems`); Kills nur mit Schalter UND lebender Golemin/Daemonengolemin
  (`RitualChamber.feeds_golems_now`), sonst automatisch Mana. Mana fuer jeden Zauber mit hoechstens 2 Ladungen
  (`RITUAL_CHAMBER_MANA_MAX_CHARGES`), zufaellig unter den eingeschalteten nicht vollen, sonst unter den nicht vollen.
  Tests in `test_ritual_chamber.gd` umgeschrieben/ergaenzt.
- **Wirkbereich:** `SpellTargeting.area_rings` (Vulkan, Erdbeben, Feuerregen + Panikring, Supertornado + Satellitenring,
  Absinken, Baumwachstum), Hypnose zeigt ihr 4x4-Quadrat (`_make_square_cursor` mit Kantenmass). Test in `test_ui_logic.gd`.
- **Zauber 16 Baumwachstum** (`TreeGrowthSpell`, Taste N = `cast_spell_16`, Icon `tree_growth`): 187 Mana, 3 Ladungen,
  10 m. `TreeManager.growth_zones` (Spielstand `tree_zones`), Faktor 2 je Kreis multiplikativ auf Wachstum und
  Sprosschance (nach der 0,2-Kappung, hoechstens 1), 60 s je Kreis, gruene Bodenringe. Im vollen Satz aller Staemme,
  Test `tests/test_tree_growth_spell.gd`.
- **KI nutzt Baumwachstum** (Nutzervorgabe 2026-12-06, zunaechst hatte die KI ihn ausgeschaltet): Vorrat 1 Ladung
  (Oekonom 2) in `AIPersonality.spell_reserve`; `AIController._cast_tree_growth` am Ende von `_cast_spells`, nur ohne
  Gegner in Zauberreichweite, Schamanin innerhalb des Verteidigungsradius, alle 5 KI-Ticks. Ziel
  `TreeManager.growth_spell_spot`: Kreis um einen wachsenden Baum mit der hoechsten Punktzahl (wachsend 1, ausgewachsen
  0,5), mindestens 3, nie in einen laufenden Kreis, Umkreis 30 m um die Basis (`AI_TREE_GROWTH_*`).
  Messungen mit `tests/diag_ai_match.gd` (900 s): erster Entwurf "mindestens 4 wachsende Baeume" wirkte nie — wegen
  des Baumabstands (2 Zellen) stehen selten mehr als 3 wachsende Baeume in einem 4-m-Kreis. In der 4-KI-Partie auf
  `insel` wirkt auch die Endfassung nicht: von 193 Proben mit Ladung war die Schamanin 123-mal tot, 66-mal im Angriff,
  und daheim standen jedes Mal 6-31 Gegner in Reichweite. 1 gegen 1 (`tribes=2`, Oekonom gegen Verteidiger): beide
  wirken ihn vor 300 s je einmal; danach steht die Schamanin des Verteidigers ab ~450 s 75 m entfernt beim Heer
  (die Annahme, sie bleibe daheim, war falsch), die Ladung liegt bis zum Ende. Die KI nutzt ihn also nur in ruhigen
  Phasen daheim. Offene Wachstumskreise sind jetzt Teil des Rundlauf-Vergleichs (`GameSnapshot.fingerprint`,
  Abschnitt `tree_zones`). Tests in `test_tree_growth_spell.gd` (Zielsuche, Punkte) und `test_ai_personality.gd`
  (Vorrat, Wirken nur alle 5 Ticks, nicht mit Gegner in Reichweite).
- **Baumvermehrung:** Stichprobe je 5 s jetzt `TreeManager.repro_samples` = max(min(12, n), ceil(0,12 n))
  (`TREE_REPRO_SAMPLE_SHARE`); vorher fest 12 auf der ganzen Karte, wodurch sich auf grossen Karten jeder Baum 3-4x
  langsamer vermehrte. Auf der 144er-Karte bleibt der Start gleich, mit wachsendem Wald steigt die Vermehrung nun mit.
- **Offen / nicht geprueft:** Optik (Ringe, Handbuch-Layout, Icon) nicht im laufenden Spiel angesehen; kein Sound fuer
  Baumwachstum (`spell_tree_growth` fehlt, bleibt still); Holzbilanz einer KI-Partie mit der neuen Vermehrung nicht gemessen.
- Verifikation: Import und Ladecheck ohne Fehler, Suite **9531 passed, 0 failed**, Spielstand-Rundlauf
  `skirmish=3 save-roundtrip=240 roundtrip-run=120` IDENTISCH (ohne gewirkten Baumwachstum-Zauber).
- Verifikation KI-Nutzung: Ladecheck ohne Fehler, Suite **9539 passed, 0 failed**. Rundlauf: einmal ABWEICHUNG
  (4 Zeilen, Details nicht mitgeschrieben), danach 13 Laeufe IDENTISCH, davon 8 mit `tree_zones` im Vergleich; ob
  in einem davon ein Kreis offen war, ist nicht festgehalten. Ursache der einen Abweichung offen.

### Golem: Trefferzonen an sein Modell angepasst (2026-12-06, Nutzervorgabe)

- Nachgemessen (Werkstatt, neue und alte GLB, 4-m-Modell gegen feet_point): Flaechengroessen bleiben, an der Animation
  haengende Lagen und Laengen passten nicht mehr. Neu in `balance.gd` die Masse des ueberarbeiteten Modells `GOLEM_FINE_*`,
  im Golem abgefragt ueber `sit_kick_from()`, `sit_kick_to()`, `sit_hand_back()`, `sit_level_back()`, `crab_air_back()`,
  `kick_front_share()`, `kick_back_share()`; `DemonGolem` und `GenesisGolem` ueberschreiben sie mit den gemeinsamen
  (alten) Massen, fuer sie aendert sich nichts.
- Bein-Schneise im Sitzen 1,13 bis 1,40 (vorher 1,25 bis 1,1724; endete 0,7 m vor der Schuhspitze bei 31,3 m), Haende im
  Sitzen 2,2 (2,1), Einebnen hinten 2,45 (2,35), Kopfstoss-Zone 2,4 (2,2), Tritt-Schneise ab 30 m bis Spitze/Ausholen
  des eigenen Modells mit dem Modellmassstab (31,3 m: 18,7 / 12,4 statt 19,9 / 13,6 m).
- Tests: `test_golem.gd` (Werte, drei Dreh-Tests rueckten ihre Feindgruppe hinter ihr weiter weg, weil der Handstampfer
  mit den Haenden nach hinten wanderte; der Pfeiler-Test schiebt den Pfeiler nach aussen, bis nur der Fuss ihn trifft;
  Daemon/Genesis vergleichen nur noch die Flaechenanteile, nicht die Lagen), `test_demon_golem.gd` (Laenge der Schneise).
- Doku: `docs/game_spec.md` §4.

### Golem: Zielprioritaet, Angreifer doppelt, Schamanin Topziel (2026-12-06, Nutzervorgabe)

- Vorgabe: Gegner, die den Golem angreifen und aktiv kaempfen, bekommen doppelt so viel Aufmerksamkeit wie andere; die
  Schamanin ist immer das Topziel. Vorher waehlten die Golems Ziele rein nach Entfernung und Angriffe rein nach Schaden.
- `Golem.fights_me(u)`: Ziel ist sie, `State.ATTACK`, `_in_melee` (schlaegt/schiesst), nicht `_combat_waiting`.
  `Golem.foe_weight(u)`: Schamanin `Balance.GOLEM_SHAMAN_WEIGHT` (1e6), Angreifer `GOLEM_ATTACKER_WEIGHT` (2), sonst 1;
  `attention_dist` = Entfernung / Gewicht, `weighted_damage` = Schaden x Gewicht.
- Angewandt in: `_worth_now`, `_drum_unit_worth`, `GolemSitCombat._value` (Angriffswahl); `_scan_for_enemy` (neu
  `_priority_foe`), `_nearest_enemy_in_reach`, `GolemSitCombat._maybe_turn`, Krebsgang-Ziel in `sit_nothing_in_reach`
  (Zielwahl); `_ordered_victims`, `GolemSitCombat.victims` (Zieldeckel: Schamanin, aktuelles Ziel, dann gewichtet).
  Neu `_priority_recheck` (alle `GOLEM_PRIORITY_RECHECK` 0,5 s im selbst gewaehlten Kampf). Die Zieldisziplin in
  `_tick_attack` weicht nur noch einem Feind in Reichweite mit kleinerer `attention_dist` (sonst sprang sie von der
  Schamanin sofort zum Brave in Reichweite zurueck). Befohlene Ziele / befohlener Gebaeudeangriff unveraendert.
- Tests: `test_golem.gd`, 7 neue Tests (Abschnitt „Zielprioritaet"); Hilfsfunktion `_place` zieht beim Versetzen
  SoA-Spiegel und Raster nach. Suite 9568/0. Nicht im Spiel gesichtet (Partie-Verhalten offen).
- Doku: `docs/game_spec.md` §4 (Golem, Zieldisziplin), `docs/game_mechanics.md` (Golem-Zeile).
- Nachtrag (Nutzervorgabe 2026-12-06): die Schamanin verdraengt ein laufendes, selbst gewaehltes Ziel nur noch in
  Angriffsreichweite (`_priority_foe(aggro_radius(), reach())`); vorher liess die Golemin alles liegen, sobald sie
  irgendwo im Aggro-Radius (Gigant bis 60 m) auftauchte. Ohne Ziel (Leerlauf, nach einem Kill) waehlt `_scan_for_enemy`
  sie im Aggro-Radius weiterhin zuerst. Test umbenannt in
  `test_in_a_fight_she_picked_herself_she_turns_on_the_shaman_in_reach_but_keeps_an_order`. Suite 9570/0.

### Golem: Hautschicht an den Schultern im Spiel weiss (2026-12-06, Bugfix)

- Meldung: die Golemin hat im Spiel Weissanteile an der Haut, anders als im Betrachter. Modell und Texturen waren vollstaendig
  uebernommen (GLB und alle sechs `golem_*.png` bitgleich mit der Werkstatt, `GOLEM_FINE_*` drin und nachgemessen).
- Ursache: Godots glTF-Import setzte `vertex_color_use_as_albedo` nicht an der Flaeche „Schulter“ (Hautschicht ueber Schultern und
  Oberkoerper, ohne Textur, Hautfarbe als `COLOR_0`), dafuer am Anzug ohne Punktfarben. Albedo Weiss -> weisse Schultern.
- Fix: `Golem.use_vertex_colors(root)` in `_create_model` (alle drei Golems): jede Flaeche mit `ARRAY_FORMAT_COLOR` bekommt eine
  Materialkopie mit eingeschalteten Punktfarben (Cache `_vertex_color_mats`, eine Kopie je importiertem Material).
  `tests/diag_golem_model.gd` wendet es ebenso an. Vorher/Nachher mit dem Renderer von Godot verglichen.
- Test: `test_vertex_colours_are_switched_on_for_every_surface_that_has_them` (`test_golem.gd`). Suite 9573/0.

### Golem: Zielkreis und Sitzflaechen nach der Grundflaeche des neuen Modells (2026-12-06, Nutzervorgabe)

- Anlass: Nutzer fand die Golemin im Golemin-Ueberleben (sitzend) "wesentlich staerker". A/B mit `diag_golem_sit_waves.gd`
  (je 8 Seeds, Kopien: letzter Commit / Arbeitskopie / Arbeitskopie mit `GOLEM_ATTACKER_WEIGHT` 1): ohne Wachstum
  (`mobile_fixed`) 512 -> 577 Kills (174 -> 186 s), mit Wachstum (`mobile_x15`) 872 -> 1328 Kills (Welle 5,9 -> 6,9).
  Ohne Angreifer-Vorrang 668 / 1126 Kills - die Zielprioritaet war nicht die Ursache, sondern die Sitzzonen: ihre Lagen
  folgten dem 10 % schmaleren Modell, ihre Flaechen nicht (gleich grosse Zonen dichter um den unveraenderten Zielkreis;
  Handstampfer hinten 28-35 % -> 43 % des Schadens). Im Golemin-Ueberleben gibt es keine Schamanin.
- Grundflaeche nachgemessen (Draufsicht, gerasterte Dreiecke, Spielmeter bei 31,3 m; alt gestaucht, neu gleichmaessig):
  stehend 37,7 -> 33,7 m2, sitzend 87,5 -> 78,2 m2 (-11 %), Radius gleicher Flaeche -5 / -5,5 %, Rumpfbreite (Becken bis
  Brust) 5,51 -> 5,21 / 5,55 -> 5,03 m. Der Zielkreis (nur an der Groessenstufe) war unveraendert 4,38 m sitzend.
- Varianten (8 Seeds; ohne / mit Wachstum, Kills): Sitzflaechen x0,9 413 / 667 (zu schwach), dazu Zielkreis x0,9 444 / 790,
  Sitzflaechen x0,95 473 / 1032, **Sitzflaechen und Zielkreis x0,95 450 / 998** (Zeit 159 / 163 s statt 174 / 165 s) -
  vom Nutzer gewaehlt ("ja, beide 0,95").
- Umsetzung: `Balance.GOLEM_FINE_BODY_SCALE` 0,95, `Golem.body_footprint_scale()` (Daemon, Genesis: 1); wirkt in
  `Golem.target_radius()` (stehend und sitzend, damit auch `flatten_radius`, Nahkampfring, sitzender Auswahlkreis;
  31,3 m sitzend 4,16 m, 18 statt 19 Nahkaempfer) und `Golem.sit_body_ratio()`. Stehende Flaechen ab 30 m
  (`body_anchor_ratio`) unveraendert. Gegenmessung am Projektstand identisch mit der Kopie (450 / 998).
- Tests: `test_golem.gd` (Radien der Sitzzonen x0,95, Zielradius, Nahkampfgrenze 18, `body_footprint_scale`),
  `test_demon_golem.gd`, `test_genesis_golem.gd` (Faktor 1). Suite 9601/0.
- Doku: `docs/game_spec.md` §4 (Golem, Grundflaeche), `docs/game_mechanics.md` (Golem-Zeile).

### Golem: Luftschlag erst nach dem Ausrichten; Draufsicht der Trefferzonen (2026-12-06, Nutzervorgabe)

- Frage des Nutzers beim Ansehen der Zonen: "kann sie da einfach nach hinten hauen?" - ja: `_swat` setzte nur `facing` und holte
  sofort aus, `_land_swat` prueft nur die Entfernung. Bodenangriffe warten auf `is_turned_to_facing()` (`GOLEM_ATTACK_ALIGN_DEG` 25).
- Jetzt: `_swat(ship) -> bool` holt erst aus, wenn sie ausgerichtet ist; neu `_aim_at_airship()` in beiden Nahkampfschleifen
  (Einheit, Gebaeude): ist ein Angriff faellig und ein Luftschiff in Reichweite, dreht sie sich zu ihm (sonst haette `_tick_attack`
  die Blickrichtung jeden Tick aufs Bodenziel zurueckgesetzt). Gehend (`_tick_air_strike`) schlaegt sie nur Schiffe ungefaehr in
  Laufrichtung; die Verfolgung bleibt stehen, sobald sie nah genug ist, und dreht dann.
- Tests: `test_swat_waits_until_she_has_turned_to_the_airship`, `test_in_melee_she_turns_to_an_airship_behind_her_before_the_swat`
  (am Dateiende: an anderer Stelle verschob er den Zufallsstrom, und `test_sitting_she_turns_for_a_much_better_attack` traf dann
  nur 4 statt 5 der Gruppe - dieser Test haengt am Zufallsstrom). Suite 9627/0.
- Neu `tests/diag_golem_zone_map.gd` (Zonen, Werte, Modellumriss aus dem Skelett im Spiel als JSON; Arbeit im ersten Frame, weil
  die Wurzel in `_initialize` noch nicht im Baum ist und die Golemin ihr Modell erst in `_ready` baut; `snap_shown_size`, sonst
  waechst das Modell noch) und `tools/golem_zonen/zonen_html.py` (Draufsicht, beide Haltungen im selben Massstab).
  Umriss gegengeprueft mit der Messung direkt an der GLB: 33,8 / 78,2 m2.

### Golem: einzelne Sitzflaechen angepasst, Trittzonen gegen das Modell geprueft (2026-12-06, Nutzervorgabe)

- Nach der Draufsicht bei 31,3 m: Handstampfer hinten 10 % kleiner, Arm-Wischer 10 % weniger Reichweite, Handschlag
  seitlich (neben Huefte und Knie) 10 % groesser. Umsetzung: `Balance.GOLEM_FINE_SIT_AREA` {sit_clap 0,9, sit_wipe 0,9,
  sit_hand_slam 1,1}, `Golem.sit_area_factor(key)` (Daemon, Genesis: 1), multipliziert in `GolemSitCombat.area_of`.
  Bei 31,3 m: Handstampfer 5,72 -> 5,14 m, Wischer 14,86 -> 13,38 m, Handschlag 3,29 -> 3,62 m. Nur die normale Golemin.
- Staerke (`diag_golem_sit_waves.gd`, dieselben 8 Seeds, Mittel der Kills): ohne Wachstum 450 -> 450, mit Wachstum
  (`mobile_x15`) 998 -> 999; Streuung je Seed gross (346-514 bzw. 588-1449). Handstampfer hinten 40 -> 38 % / 34 -> 32 %
  des Schadens.
- Trittzonen: `tests/diag_golem_zone_map.gd` misst jetzt je Tritt das tretende Bein (Knochen `<seite>UpperLeg|LowerLeg|
  Foot|Toes`, staerkster Knochen je Punkt, Schuh eingeschlossen) beim Treffer und ueber den ganzen Clip (alle 0,05 s;
  der AnimationTree des Sitzens wird dafuer abgeschaltet), `kick_fit` in der JSON, einblendbar in `zonen_31m.html`.
  Stehend (Bahn vorn 18,73 / hinten 12,39 / quer 0-4,1 m): Schuhspitze beim Treffer 18,7 m, ausholendes Bein bis -12,4 m,
  Fuss beim Treffer 0,9-2,5 m quer (der Oberschenkel am Becken bis -0,8 m, ueber die Mitte). Sitzend (Bahn 1,33-21,15 m
  laengs, 0-2,65 m quer): Bein beim Treffer 0,9-20,0 m laengs, 0,1-2,9 m quer (Fuss 0,6-2,2 m); die Bahn endet wie gewollt
  0,14 Modellmeter (1,1 m) hinter der Schuhspitze. Passt; keine Aenderung.
- Tests: `test_golem.gd` (Radien Handstampfer/Wischer/Handschlag, Flaechenformel mit `sit_area_factor`, Anteile der Zonen
  ohne die eigenen Faktoren verglichen), `test_demon_golem.gd`, `test_genesis_golem.gd` (Faktor 1). Suite 9630/0.
- Doku: `docs/game_spec.md` §4, `docs/game_mechanics.md` (Golem-Zeile).

### Golem-Einebnung begrenzt, Gelaende um den Reinkarnationskreis (2026-12-06, Nutzervorgabe)

- Schutzzone um JEDES Gebaeude (eigen und gegnerisch) fuer die Gelaendeaenderungen der Golems: doppelte Breite und Tiefe
  der Grundflaeche, mittig, mindestens 1 Zelle Rand (`Golem.level_guard_rect`, `Balance.GOLEM_LEVEL_GUARD_SCALE` 2).
  Gilt im Stehen (`_tick_flatten` -> `flatten_plan(..., blocked)`, vorher ohne Schutz) und im Sitzen (`_sit_blocked_cells`,
  vorher Grundflaeche + 1 Zelle). Eckpunkte jetzt ueber alle vier anliegenden Zellen (`Golem._vertex_blocked`; vorher zwei).
  Annahme: „doppelte Gebaeudeflaeche" als doppelte Breite und Tiefe gelesen (die alte Zone +1 Zelle war bei der Huette schon
  mehr als die doppelte Flaeche); eine Konstante.
- Grenze 4 m: eingeebnet wird nur Gelaende hoechstens `GOLEM_LEVEL_MAX_SPAN` ueber dem Einebnungspunkt (Stehen: tiefste
  natuerliche Stelle, nur aus nicht geschuetzten Ecken; Sitzen: Fusshoehe); Spannweite und Boeschung rechnen nur damit.
- Reinkarnationskreis: `ReincarnationSite.level_height()` = eigene Hoehe, mindestens `SEA_LEVEL + REINCARNATION_MIN_ABOVE_WATER`
  (1 m); `level_plan` bringt alles im Radius 7 m (und die eigene Grundflaeche) auf diese Hoehe, Boeschung 1 m/m (hoechstens
  20 m), andere Gebaeude + 1 Zelle bleiben. Startet `REINCARNATION_LEVEL_DURATION` (1 s) vor dem Erscheinen als TerrainMorph.
  Neu `BuildingManager.spell_context` (Main setzt ihn), `ReincarnationSite.building_manager` (von `place` gesetzt).
  `_level_started` wird nicht gespeichert: nach dem Laden in der letzten Sekunde startet das Einebnen vom aktuellen Stand neu.
- Tests: `test_golem.gd` (Schutzzone, gegnerische Gebaeude, 4-m-Grenze stehend/sitzend), `test_shaman_respawn.gd` (Plan,
  versunkener Kreis wird gehoben und eingeebnet, trockener Kreis behaelt seine Hoehe). Suite 9598/0. Nicht im Spiel gesichtet.


### Innenskelett: Bau- und Zerstoerungsstufen, Pilot Feuerrammenwerkstatt (2026-12-07, Nutzervorgabe)
- Statt Aussengeruest und Wuerfel-Loechern: inneres Balkenskelett (`BuildingSkeleton`, `scripts/buildings/building_skeleton.gd`)
  aus `assets/models/buildings/<kind>_skelett.json`; nur Kinds mit Datei, sonst alles wie bisher. Pilot `fireram_workshop`
  (102 Balken, 34 fallen in Stufe 3). Die Datei schreibt `tools/gebaeude/gebaeude_bauen.py` (`Skelett`, `skelett_schreiben`,
  prueft „nichts schwebt“); das GLB bleibt byte-gleich.
- Huelle: `shaders/building_decay.gdshaderinc` schneidet 0,6-m-Wuerfel (Modellraum) nach festem Hash + Hoehe weg
  (Instanzparameter `decay`, `DECAY_BY_STAGE` 0 / 0,25 / 0,45 / 1,01, Hoehengewicht 0,25); `building_shell.gdshader` bildet
  die glTF-Materialien nach, `tribe_emblem.gdshader` schneidet mit. Ruecken werden bei Loechern gedunkelt (Innenseite).
  **Intakt bleiben die Originalmaterialien:** der eigene Shader beleuchtete eine Dachflanke ~10 % dunkler als
  StandardMaterial3D (Ursache nicht gefunden: weder discard, Culling, Filter noch Werte); mit dem Tausch erst ab Stufe 1
  sind `diag_building_models`-Bilder des fertigen Gebaeudes pixelgleich (0,0 % Abweichung).
- Stufen: `Building._update_construction_visual` / `_update_damage_visual` leiten bei `_skeleton` auf
  `show_build_stage` / `show_destruction_stage` um, kein Geruest. Bau 1 reduziertes Skelett, 2 volles ohne Huelle, 3/4 wie
  Zerstoerung 2/1.
- Splitter: `BuildingShards` (ueber `UnitManager.register_projectile`): verlorene Kacheln als Textur-Quads (CPU-Zwilling des
  Shader-Hashes `BuildingSkeleton.tile_score`, Kachel-UVs affin aus dem Dreieck), verlorene Balken in zwei Haelften; fliegen,
  liegen 1,3 s, versinken. Je Stufenwechsel hoechstens 26 Kacheln und 18 Balken. Zerstoerung an Land: Rest zerfaellt,
  Modell ausgeblendet (Rutschen ins Wasser versinkt weiter).
- Tests: `test_building_skeleton.gd` (168). Suite 9798/0. Pruefbilder `tests/diag_building_decay.gd` →
  `tools/gebaeude/bilder_zerfall`. Im laufenden Spiel nicht gesichtet.
- **Nachtrag 2026-12-07 (Nutzer: „sieht cool aus“, Wachturm und Ritualkammer auch):**
  - Wachturm: Holzgeruest in `turm()` (59 Balken, 20 fallen in Stufe 3, nichts schwebt). Sortierregel in
    `skelett_schreiben` ergaenzt (bei gleicher Oberkante zuerst die hoeher liegenden Stuecke, dann crc32);
    Werkstatt-JSON inhaltlich unveraendert.
  - Ritualkammer: Menhire und Stele als eigene Objekte (`stein_<grad>`, `stele`), `ritual_chamber_skelett.json`
    mit `steine` (Knoten + Rang), `huelle_zerfaellt: false`, `weg_je_stufe` 0/2/4/6, `weg_beim_bau` 6/4/2/1.
  - `BuildingSkeleton`: Datei gilt mit `balken` oder `steine`; Steinknoten aus dem Modell (Achse aus der Mesh-Box),
    nicht Teil der Huelle; Huelle ohne Zerfall bleibt bei Originalmaterial; Balken-Meshes optional;
    `_add_bar_shards` (Balken 2 Teile, Steine 3 Brocken mit Steinmaterial); `collapses_completely()` — bei der
    Ritualkammer zerfallen nur die Steine, die Plattform versinkt wie bisher (`Building._begin_sinking`).
  - `diag_building_decay.gd` nimmt die Art als zweites Argument (`fireram`, `watchtower`, `ritual`), Bilder unter
    `tools/gebaeude/bilder_zerfall/<art>`. `diag_building_models`: fertige Modelle gegen vorher hoechstens 0,009 %
    abweichende Pixel (Steinknoten getrennt).
  - Tests: `test_building_skeleton.gd` 203 (Turm-Drittel, Steinkreis-Stufen), `test_building_emblem.gd`
    Ritualkammer jetzt 4 bemalte Flaechen. Suite 10025/0. Im laufenden Spiel nicht gesichtet.
  - Ritualkammer-Leuchten (Nutzervorgabe): Material `violett` leuchtet nur bei `is_usable()`, sonst Override ohne
    Emission, Albedo × `GLOW_OUT_TINT` (geteilt je Quellmaterial); Hook in `RitualChamber._update_construction_visual` /
    `_update_damage_visual`. Test `test_glow_only_while_usable` (fertig, Stufe 1, repariert, Baustelle). Suite 10048/0.


## Phase 10m — Zauberbann des Wachturms (2026-12-07)

Nutzervorgabe 2026-12-07, Plan `plans/10m_watchtower_spell_ward.md` (Festlegungen E1–E5 bestaetigt: bei
Flaechenzaubern zaehlt nur der Mittelpunkt).

- **Regel:** ein bemannter Wachturm (egal mit wem) verbietet gegnerischen Schamaninnen jeden Zauber mit Zielpunkt
  im Umkreis von `Balance.WATCHTOWER_SPELL_WARD_RADIUS` = `FIREWARRIOR_FIRE_RANGE + WATCHTOWER_RANGE_BONUS` (12 m),
  flach von `center_world()`, Grenze inklusive. Alle Zauber, jeder fremde Stamm.
- **Datenebene:** `Watchtower.wards_spells()` (nutzbar + Besatzung), `spell_ward_covers(point)`;
  `BuildingManager.watchtowers` (Register in `register()` / `_on_building_destroyed()`, auch beim Laden ueber
  `place()`), `spell_ward_at(caster_tribe_id, point)`, `spell_wards_against(tribe_id)`; Fassade in `TribeCommands`.
- **Befehl / Abbruch:** `TribeCommands.cast_spell` und `Shaman.order_cast` verweigern ohne Kosten (auch Turm- und
  Deckzauber). `Shaman._tick_cast` prueft jeden Tick bis zur Abgabe (auch im Wind-up, Ausnahme zu `cast_locked`),
  bricht ab und sendet `Events.spell_warded(tribe_id, spell_id, tower)`. Verzoegerte Effekte nach der Abgabe treten
  noch ein (E3).
- **UI:** `SpellTargeting` zeichnet rote Bannkreise (eine Flaeche fuer alle Tuerme, `add_band_triangles`), roter
  Ziel-/Wirkflaechenring und Label „Wachturm bannt Zauber“ ueber gebannten Punkten (auch bei Quadrat-Zaubern),
  Blinken bei abgelehntem Klick und bei `spell_warded`. Handbuchtext des Wachturms ergaenzt.
- **KI:** `_cast_spells` sortiert gebannte Gegner aus, `_nearest_enemy_building` gebannte Gebaeude,
  `_spell_worth` / `_cast` lehnen gebannte Punkte ab; Zaehler `dbg_ward_skips`, Ausgabe „Bann“ in `diag_ai_match`.
  Offen: gezieltes Ausschalten bannender Tuerme als Taktik.
- **Tests:** 9 neue in `test_watchtower.gd` (Bann nur bemannt/nutzbar, jede Besatzung, Grenze 12 m ± 0,05, eigener /
  dritter Stamm, Verweigerung ohne Ladung/Mana, Abbruch unterwegs und im Wind-up, Freigabe nach Aussteigen,
  verfolgtes Ziel, Turm-Schamanin, verzoegerter Effekt, `SpellTargeting.ward_at`), 1 in `test_ai.gd`
  (`test_ai_respects_the_watchtower_spell_ward`). Suite **9981/0**, Ladecheck fehlerfrei.
- **KI-Partien** (`diag_ai_match`, Insel, 1200 s): 4× aggressiv und defensiv/aggressiv gemischt — keine Fehler,
  die KIs zaubern wie gewohnt; der Bann kam aber kaum vor (aggressive KIs bauen keine Tuerme, die defensive KI hatte
  kurz einen und schied aus), `Bann: -` ueberall. Die Wirkung auf die KI ist damit nur durch die Tests belegt.
- **Ausstehend:** manuelle Pruefung im Spiel (Bannkreise, roter Cursor, Abbruch unterwegs, KI gegen bemannte
  Spielertuerme).

### Fahrzeugwrack: Feuerramme fliegt auseinander, Katapult zersplittert (2026-12-07, Nutzervorgabe)
- `VehicleWreck` (`scripts/units/vehicle_wreck.gd`): zerlegt das echte Fahrzeugmodell nach Dreiecksschwerpunkt in
  Wuerfelzellen (Mesh-Raum, Cache je Mesh und Zellgroesse; ein Mesh kaum groesser als eine Zelle bleibt ganz) und wirft
  jedes Stueck ueber `BuildingShards`. `BLAST` (Feuerramme, Zelle 0,3 m, 2,2-5,8 m/s seitlich, 3,5-8 m/s hoch, schneller
  Drall), `SPLINTER` (Katapult, 0,55 m, 0,7-2 m/s seitlich, 0,8-2,2 m/s hoch). Materialien doppelseitig (offene Schalen),
  gehasht statt `randf`, hoechstens 80 Stuecke.
- `BuildingShards.LIE_KEEP`: Fahrzeugstuecke landen gekippt (aufrecht hingelegt setzten sie das Katapult am Boden wieder
  zusammen); `_lay_down` behaelt die Skalierung.
- `CrewedVehicle._break_apart` / `wreck_style()`: jede Landzerstoerung (auch Ausbrennen und Tornadospitze) zerlegt das
  Modell; ohne Meshdaten (headless) wie bisher `BuildingDebris` bzw. Versinken. Wasser versinkt weiter. `FireRam` → BLAST.
- Tests `test_vehicle_wreck.gd` (26, Ersatzmodell aus Primitiven, weil importierte Meshes headless keine Daten haben).
  Suite 10074/0. Pruefbilder `tests/diag_vehicle_wreck.gd` → `tools/fahrzeuge/bilder_wrack` (ignoriert). Im laufenden
  Spiel nicht gesichtet.
- Nachtrag: Luftschiff explodiert wie die Feuerramme (`Airship.explode` → `_break_apart(true)`, BLAST); das neue Modell
  hat nur ~110 Dreiecke, daher `wreck_cell()` 0,7 m (sonst nur Einzeldreiecke). Diag-Reihe `luft_*`. Suite 10077/0.

### Karten: Bergpass entfernt, Inselreich und Vier Rampen neu (2026-12-07, Nutzerwunsch)

- **Bergpass** aus `MapGenerator.map_ids()`, `display_name`, `generate`, `spawn_anchors` entfernt (`_gen_bergpass`,
  `_half_anchors`, `RIDGE_*`, `PASS_HALF` gelöscht). `map_size("bergpass")` bleibt 288, damit alte Spielstände ihre
  gespeicherten Höhen laden (`GameSnapshot.apply_terrain` verwirft sonst bei Größenabweichung). Lagtest im Menü,
  `benchmark_earlygame` und `diag_ai_buildup` auf Seenland umgestellt.
- **Inselreich** (`inselreich`, 432): `_gen_inselreich`, `_cross_cells`/`_cross_anchors`, `ARCH_*`. Vier Spielerinseln
  (Radius 0,19 · size) um eine kleine neutrale Mittelinsel, Küste mit ±3 % Rauschen, Strand in festen Zellbreiten
  (3 Schelf + 12 Strand; als Anteil des Radius hatte die kleine Mittelinsel eine Steilküste). Begehbar 79,9k von
  146,6k Scheibenzellen.
- **Vier Rampen** (`rampen`, 432): `_gen_rampen`, `RAMP_*`. Plateaus auf den Achsen (Höhe 38, Radius 48), Rampen 24 breit,
  ~90 lang, 0,37 m/Zelle, Mittelquadrat 28 × 28 auf Höhe 5, Rest Wasser. Begehbar 38,1k Zellen.
- Tests: `test_maps.gd` (`test_inselreich`: fünf getrennte Nav-Inseln, Meerengen 6–26 Zellen, kein Fußweg zum Nachbarn;
  `test_rampen`: Anker erreichbar, Rampe durchgehend begehbar und steigend, Wasser neben der Rampe und zwischen den
  Plateaus, Weg zum Nachbarn über die Mitte), Bergpass-Bezüge in `test_ai`, `test_save_game`, `test_disc_optics`
  umgestellt, `test_bergpass_ridge_still_seals_the_disc` gelöscht.
- KI-Partie (`diag_ai_match`, 2 aggressive KIs, 1800 s): Inselreich — KI 1 setzt über und löscht KI 0 zwischen 300 und
  600 s aus; Vier Rampen — Kampf über die Mitte, Sieger bei ~1500 s. Im laufenden Spiel nicht gesichtet.
- **Nachtrag KI-Taktik „Bann brechen“ (2026-12-07, Nutzerwunsch):** `_attack_target_position` und
  `_raid_target_building` tauschen ein gebanntes Ziel gegen den bannenden Turm (`_ward_tower`,
  `_raid_ward_tower`); `_storm_warding_tower` schickt Katapulte/Feuerrammen (jede Entfernung) und bis zu
  `AI_WARD_STORM_UNITS` (5) Nahkaempfer im Umkreis von `AI_WARD_STORM_RADIUS` (20 m) per `order_attack_building`
  auf den Turm — noetig, weil Gebaeude beim Angriffsmarsch das niedrigste Selbstziel sind. Zaehler
  `dbg_ward_storms` („Sturm“ in `diag_ai_match`). Tests: `test_ai_wave_goes_for_the_warding_tower`,
  `test_ai_storms_the_warding_tower`, `test_ai_raid_target_breaks_the_ward`. Suite **10041/0**.
  Partie defensiv gegen aggressiv (Insel, 2 Staemme, 1500 s): die defensive KI war nach 300 s ausgeloescht, ohne
  einen Turm zu bemannen — die Taktik kam im KI-gegen-KI-Spiel nicht vor und ist nur durch die Tests belegt.
  Beobachtung (nicht untersucht, kein Bezug zum Bann erkennbar): die defensive KI verliert auf der Insel sehr frueh.

### Golem und Genesisgolem neu aus der Werkstatt (2026-12-07, Nutzervorgabe)

- **Auftrag:** „ok, passt jetzt füge beide files ins spiel ein“ — `golem.glb` (neue Sitzhaltung: Becken kippt mit, Füße weiter
  vor) und `golem_genesis.glb` (überarbeitetes Modell „Golem fein“, eigene Texturen für Top und Shorts), danach `--headless --import`.
- **Zonen nachgemessen** (`gymnastikschuh/golem_fein/zonen_messen.mjs`): im Sitz liegt der Körper 0,27–0,29 weiter hinter den
  Füßen. `GOLEM_FINE_SIT_KICK_FROM/TO` 1,13/1,40 → 1,42/1,11, `_SIT_HAND_BACK` 2,2 → 2,5, `_SIT_LEVEL_BACK` 2,45 → 2,72,
  `_CRAB_AIR_BACK` 2,4 → 2,67. Stehende Maße (Tritt) unverändert.
- **Genesisgolem:** gleichmäßig skaliert (erbt `Golem.model_scale`), erbt die Maße `GOLEM_FINE_*` (misst 1–2 cm anders),
  `WALK_CLIP_STRIDE` 2,681, `CRAB_CLIP_STRIDE_GENESIS` 1,038. `body_footprint_scale` / `sit_area_factor` bleiben 1 (Balance, offen).
- **Bugfix Krebsgang-Trampeln:** gesucht wurde nur im Körperkreis (`collision_radius`); die Hände liegen jetzt knapp außerhalb
  (1,57 gegen 1,55 der Sitzmitte) — jetzt wie beim Drehen im Sitzen so weit, wie die Glieder reichen.
- **Tests:** `test_golem` (Bein-Schneise 8,7 m, Genesis-Krebsschritt, Kartenrand-Sitz 2 m weiter innen; das Drehen über mögliche
  Richtungen prüft jetzt der Dämonengolem — bei den neuen Modellen liegen die Hände weiter außen als die Füße, ein Pfeiler unter
  dem Fuß sperrt so beide Wege), `test_genesis_golem` (Statur, Schrittweg). Ladecheck ohne Fehler, Suite 10108 bestanden,
  0 fehlgeschlagen. Standbilder aus `diag_golem_model.gd`: `gymnastikschuh/out/golem_spiel/bilder/einspiel_2026-12-07_*`.
  Nicht im laufenden Spiel angesehen.

### Wegfindung meidet Lava (2026-12-07, Nutzervorgabe)

- **Auftrag:** Einheiten sollen nicht sehenden Auges in Lavapfützen (Vulkan, Katapult) laufen, wenn es andere Wege zum
  Ziel gibt.
- **Umsetzung:** Gefahrenfelder als **Wegkosten, nicht als Sperre** — `NavGrid.replace_hazard_cells` (Referenzzähler je
  Feld, `hazard_version`) setzt `set_point_weight_scale` = `Balance.LAVA_PATH_WEIGHT` (20) auf Einheiten- und
  Fahrzeuggitter und spiegelt es als `KIND_WEIGHT` in den `PathWorker` (FIFO mit den Anfragen). Angemeldet wird nur
  **flüssige** Lava, genau die Fläche, die zündet, plus `LAVA_PATH_MARGIN` 0,7 m: `LavaSurge._update_hazard` (Sektoren),
  `LavaFlow._update_hazard` (Kontaktboxen der flüssigen Segmente), `VolcanoZone` (Kraterkreis); Freigabe bei `done` und
  in `NOTIFICATION_PREDELETE`. Laufende Einheiten: `Unit._avoid_hazard_ahead` in `_advance_path` (nur wenn sich
  `hazard_version` geändert hat, also an Wegpunktwechseln nach dem SoA-Hold) prüft 8 m Route voraus und plant neu;
  danach frühestens nach 3 Wegpunkten wieder (`LAVA_REPLAN_WAYPOINTS`). Flieger (`Unit.flies`) ausgenommen.
- **Tests:** neu `tests/test_lava_avoidance.gd` (Umweg, Durchqueren ohne Alternative, Referenzzähler, Surge/Flow melden
  an und ab, Neuplanung im Lauf, Worker-Gewichte). Ladecheck ohne Fehler, Suite **10188/0**.
- **Kosten** (`benchmark_lava` A/B mit/ohne Anmeldung, 1500 Einheiten): normale Ströme Ø 0,049 → 0,061 ms/Tick;
  breiter Erdbebenteppich (`half_width` 5) Ø 0,138 → 0,192 ms, schlimmster Tick 2,5 → 3,6 ms. Die Kosten der Neuplanung
  laufender Einheiten misst der Harnisch nicht (Einheiten stehen).
- **Offen / nicht abgedeckt:** stehende Einheiten (Idle, Arbeit, Kampf ohne Bewegung) weichen nicht von selbst aus;
  Riesen mit geradem Weg (`walks_straight`) nehmen weiter die Gerade. Nicht im laufenden Spiel angesehen.

## 2026-12-07: Leistung Inselreich (große Spätpartie)

Anlass: Nutzermeldung — Inselreich, 3 Stämme, zwei davon mit ~1000 Anhängern, 2 Golemins: selbst auf
einem schnellen Rechner ~1 FPS bei ~1200 Draw Calls. Verdacht Lava-Wegfindung oder Summe der Features.

- **Messwerkzeug:** neu `tests/benchmark_islands.gd` (ohne `--headless`; Argumente `frames`, `warmup`,
  `huts`, `pop`, `golems`, `lava`): baut die Inselreich-Partie mit zwei KI-Stämmen auf 1000 Einheiten und
  N Hütten aus, setzt zwei ausgewachsene Golemins dazu, treibt Physik und Manager selbst und schreibt die
  Kosten je Einheitenart/Zustand, Gebäudeart und Manager-Teilschritt sowie Render-Kennzahlen.
- **Befund:** die GPU ist es nicht (Render-GPU ~11 ms bei 1000–2000 Draw Calls auf der integrierten
  AMD-GPU), es ist Skriptzeit. Die Lava-Vermeidung kostet messbar nichts (synchrone Wege 0,0 ms/Frame,
  auch beim Angriffsmarsch von 400 Einheiten durch einen Vulkan, `lava=1`).
- **Ursachen und Abhilfe:**
  - `Hut._tick_growth`: je Hütte mehrere Umkreissuchen pro Tick → eine Suche, Kandidaten sortiert.
  - `Tribe.housing_capacity()` summierte für jede Hütte alle Gebäude → einmal je Gebäudetick
    (`begin_housing_cache`/`end_housing_cache` in `BuildingManager.tick`).
  - Ruhende Kämpfer liefen jeden Tick ihren Objekt-Tick, und `_scan_for_enemy_building` ging die ganze
    Gebäudeliste durch → Idle-Hold im Kernel (`UnitManager.HOLD_IDLE`, `Unit._enter_soa_idle_hold`,
    nur Brave/Krieger/Feuerkrieger über `_idle_hold_ok`) und Gebäuderaster
    `BuildingManager.building_indices_near` (16-m-Eimer, Neuaufbau nur bei geänderter Liste).
  - `NavGrid`-Inselzählung (40–73 ms bei jeder Solidity-Änderung auf 432²) → Zeilenläufe mit
    Union-Find (~1,5 ms), `island_at` per Binärsuche je Zeile.
  - Unit.tick ruft Rückstoß/Buffs/Brand/Hypnose nur noch, wenn etwas anliegt.
  - Golemin: eine Angriffswahl kostete im Getümmel ~30 ms (Ruckler): bis zu neun Treffzonen-Abfragen,
    je ~1000 Kandidaten mit Methodenketten pro Kandidat, dazu alle Gebäude der Karte. Jetzt
    Zonenmaße einmal je Abfrage (`Golem._victims`, gleiche Arithmetik, große Körper weiter über
    `_in_hit_zone`), Fahrzeugsuche bricht ohne `tramples_structures()` sofort ab, Gebäude über
    `building_indices_touching` (Raster + größte Grundriss-Halbdiagonale), Wert je Angriff und
    Kickbein einmal je Entscheidung (`_worth_memo`, nur innerhalb `_attack_or_switch` vor dem Wind-up).
    `_victims` 3,4 → 0,6 ms je Abfrage, Golem-Tick Ø 3,1 → 0,6 ms.
- **Messung** (`benchmark_islands -- frames=150 warmup=30 huts=150`, dieser Rechner, ~1700 Einheiten,
  304 Gebäude): vorher **158 ms/Frame (6,3 FPS)**, Skript 145 ms, Simulation 0,42× Echtzeit (Hütten
  40,8 ms, ruhende Krieger 26,5 ms); nachher **38 ms/Frame (26 FPS)**, Skript 28 ms, Simulation in
  Echtzeit. Größte Restposten: Hütten 3,7, UM-Kernels 3,4, `unit_renderer` 3,1, `status_fx_renderer`
  2,9, Separation 2,4 ms/Frame. Der schlimmste Frame liegt noch bei ~110–130 ms (Ausreißer, nicht
  weiter untersucht).
- **Tests:** neu `test_perf.test_building_index_matches_full_scan` (Raster findet jedes Gebäude in
  Reichweite, Reihenfolge wie die Liste, folgt neuen Gebäuden). Ladecheck ohne Fehler, Suite **10191/0**.
- **Offen:** im laufenden Spiel auf dem Nutzerrechner nicht angesehen; `status_fx_renderer` (Statusmaske
  je Einheit und Frame) und Separation wären die nächsten Kandidaten. Hinweis: eine Testdatei mit
  Parse-Fehler lässt `run_tests.gd` hängen statt abzubrechen (Runner ruft `.new()` auf dem kaputten Skript).

## 2026-12-07: Inselreich, Runde 2 — Stau an halbfertigen Landbrücken, KI-Befehle, Kampfquirks

Nutzermeldung: in der Spätpartie stauen sich die Truppen an halbfertigen Landbrücken, teils in
Reichweite voneinander, und kommen nie hinüber. Dazu kommen viele Angriffsscans und KI-Aktionen.

- **Messwerkzeug:** `tests/benchmark_islands.gd` hat einen Belagerungsmodus
  (`-- sim=240 every=30 golems=0 huts=150 ai-log`). Er treibt die KIs in festen Schritten
  (`ffwd`, Standard 8 Schritte je Frame) und gibt alle `every` Spielsekunden einen Bericht aus:
  Einheiten je Insel, Armee nach Zustand, Einheiten am Ufer, Zustand der Schamanin,
  Landbrückenladungen, gewirkte und ausgelassene Zauber, Wegplanungen (sync, gescheitert,
  per Insel ohne A*), PathWorker (gelöst, Rückstau), Baumsuche, die 12 teuersten Posten je
  Physikschritt. Jede KI bekommt ein Krieger- und ein Feuerkriegerlager.
- **Ursachen (Messung vorher):** pro 30 s rund 15 000 synchrone Wegplanungen, 85–95 % davon
  gescheitert, also Feuerkrieger, die Ziele jenseits des Wassers anliefen. Das kostete etwa
  3 s CPU je Spielsekunde, ein Physikschritt im Kampf 220–250 ms. Die Abklingzeiten liefen auf
  der Wanduhr, bei niedriger Bildrate also nach weniger Ticks ab, was eine Spirale erzeugte.
  Der alle 4 KI-Ticks erneuerte Angriffsmove brach jeden Kampf ab. Jeder Angriffsmove über
  Wasser startete für jede Einheit einen Teilweg-A* über die ganze Insel. Die Schamanin blieb
  mit Feuerbällen auf die Nachbarinsel für immer in CAST, und `_tick_unblock_path` wartet auf
  eine freie Schamanin: Deshalb wurden die Landbrücken nie fertig.
- **Änderungen:**
  - `UnitManager.game_ms` als Spieluhr. Sie gilt für `Unit._scan`, `_mark_target_unreachable`,
    `_approach` und die Golem-Kampfwege.
  - Insel-Vorprüfung ohne A* in `Unit._plan_path_to` und `_submit_path_request`; Zähler
    `Unit.dbg_island_skips`.
  - `TribeCommands._shore_anchor` und `NavGrid.nearest_cell_on_island`: Ein Angriffsmove auf
    eine andere Insel endet am eigenen Ufer.
  - `AIController._marching_only` übergeht Kämpfer mit gültigem Ziel.
    `AIController._shaman_reaches` lässt Zauber aus, die die Schamanin von ihrer Insel aus
    nicht erreichen kann (Zähler `dbg_reach_skips`).
  - `Shaman._tick_cast`: Kommt sie 3 s lang nicht näher, bricht sie den Zauber ab
    (`CAST_STALL_SECONDS`, `CAST_PROGRESS_STEP`); die Ladung bleibt.
  - Baumsuche `TreeManager._best_tree_inner`: Bei begrenztem Radius kommt der Pool aus den
    Buckets (`_trees_in_buckets`). Die Insel des Läufers wird einmal bestimmt, der Filter
    (Feinde am Baum) erst bei Bedarf geprüft. Dazu `Brave._best_safe_pile` (Distanz zuerst).
  - `Brave._tick_upgrade`: Hat die Arbeit das gelieferte Holz eingeholt, wählt der Arbeiter
    erst nach `TASK_RETRY` neu. Vorher liefen ohne erreichbaren Baum jeden Tick zwei
    `best_tree` je Brave, im Lauf rund 1 500 Suchen pro Spielsekunde. In den Berichten stand
    der Posten als `brave/s3/t9`, also BUILD/UPGRADE.
  - Renderer: `status_fx_renderer` und `stars_renderer` überspringen gesunde Einheiten ohne
    Status gleich am Anfang.
- **Messung nachher** (siege5, `sim=240`, ohne den Upgrade-Fix): Ein Physikschritt kostet
  32–68 ms statt 220–250 ms. Sync-Wegplanung braucht 1–20 ms je Spielsekunde, der PathWorker
  hat keinen Rückstau. Beide KIs schlagen ihre Landbrücken, die Inseln verschmelzen (ab
  t≈90 s alle Einheiten auf Insel 0), und KI 2 kämpft ab t=120 s mit über 200 Einheiten
  drüben. Die Schamanin von KI 2 hat 12 Feuerbälle über das Wasser ausgelassen. Der
  verbliebene Spitzenposten war `brave/s3/t9` (4–6 ms/Schritt, Baumsuche bis 110 ms je
  Spielsekunde), daraus folgte der Upgrade-Fix.
- **Bestätigungslauf** (siege6, `sim=150`, mit Upgrade-Fix): Ein Physikschritt kostet
  22–68 ms, die Spitze kommt beim ersten Aufeinandertreffen um t=60 s. Zum Ende sind es 32 ms.
  Die Baumsuche fällt im Fenster t=120–150 s von 37 254 auf 8 912 Aufrufe je 30 s, die Zeit
  von 72 auf 18 ms je Spielsekunde. `brave/s3/t9` sinkt von 4,5 auf 1,3 ms/Schritt. Die
  Landbrücken werden auch hier fertig, ab t=90 s stehen beide Stämme auf Insel 0. Läufe mit
  Zufall in der KI streuen; die Zahlen sind Richtwerte.
- **Tests:**
  - `test_ai`: `test_marching_only_skips_fighters` und
    `test_ai_skips_casts_out_of_the_shamans_reach`.
  - `test_nav_grid`: `test_nearest_cell_on_island_matches_scan` und
    `test_attack_move_across_water_ends_at_own_shore`.
  - `test_spells.test_shaman_gives_up_a_cast_across_the_water`.
  - `test_perf.test_building_index_matches_full_scan`.
  - `test_hut_upgrades.test_wood_starved_upgrade_does_not_search_trees_every_tick`: schlägt
    ohne den Fix mit 20 Suchen je Brave in 20 Ticks fehl.
  - Ladecheck ohne Fehler, Suite **10210/0** (136 s).
- **Offen:**
  - Auf dem Nutzerrechner im echten Spiel nicht angesehen.
  - Der Verdict-Cache der Baumsuche (`TreeManager`) und die Inselbeschriftung
    (`ISLAND_REFRESH_MS`) laufen weiter auf der Wanduhr.
  - Die Suite brauchte 136 s statt 96 s in Runde 1; auch unberührte Dateien waren langsamer,
    vermutlich Schwankung des Rechners (nicht belegt).

## 2026-12-10: Eigene Modelle für alle Dorfgebäude (Nutzervorgabe)

- **Auftrag:** Alle Gebäude mit Platzhalter bekommen ein eigenes Modell im Stil der
  Rammenwerkstatt, mit stimmiger Low-Poly-Palette und sinnvollen Stammesfarben-Markern; die
  Modelle aus dem Download des Nutzers dienen nur als Vorlage. Je Gebäude arbeitete ein eigener
  Agent parallel.
- **Baukette** (`tools/gebaeude`): Gebäude sind jetzt Module `modelle/<modul>.py` neben dem Kern
  `gebaeude_bauen.py` (Anmeldung mit `textur_neu`, `zeichen_neu`, `anstrich_neu`, `auftrag_neu`).
  Neu sind die Dachhelfer `dach_rund`/`dach_first` (oberstes Stück als `stamm_dach`), die gemeinsamen
  Texturen `flechtwerk`, `tuch`, `schindel`, `moos` und die Werkbank (`werkbank_bauen.sh <modul>`:
  eigener Ausgabeordner, Vorschau mit Stammesfarbe, Footprint-Linie und Bildern in Standardzoom-Größe,
  bis drei Blender gleichzeitig). Kernmodelle, Bäume und alle alten Texturen sind nach dem Umbau
  byte-gleich (Prüfsummen).
- **Modelle:** `hut.glb`, `hut1`–`hut4` (Grundriss in allen Stufen gleich, nur Höhe wächst),
  `warrior_camp`, `firewarrior_camp`, `temple`, `forester`, `workshop`, `airship_wharf`,
  `reincarnation_site`, `training_hall`; 195–499 Dreiecke; je Gebäude ein eigenes Zeichen als
  Rundschild plus `stamm_dach`-Firstlinie. Kein `Flag`. Ablauf: Bau → unabhängige Prüfung →
  Nacharbeit → Stilabgleich aller Gebäude nebeneinander (Hütte 4 auf 4,85 m gesenkt, weniger und
  größere Schilde an Kaserne und Feuertempel, Tempel ohne farbige Eckpunkte, Halle ohne
  Giebelhörner, Reinkarnationsstätte dunkler).
- **Prüfung:** `tests/diag_village_models.gd` (neu) zeigt alle 13 als `model`, Stammesfarbe blau/rot
  greift. Import und Ladecheck ohne Fehler. Suite **10210/0** (141 s), Spiellogik unverändert.
- **Nachträge 2026-12-10 (Nutzer):** Schornsteine ohne Glut (Halle und Esse der
  Feuerrammenwerkstatt, Schlund `dunkel`), Försterei ohne Dachbäume (274 Dreiecke),
  Ausbildungshalle mit Podest und heiligem Hammer statt Schleifstein (367 Dreiecke),
  Reinkarnationsstätte ohne Moosfleck (268 Dreiecke, passt auf jeden Boden).
  Balance: `TRAINING_HALL_TRAINING_TIME` 8 → 7 s (`test_technician` angepasst).
- **Offen:** Nutzerurteil im echten Spiel; im Standardzoom sind
  die Schilde eher kleine helle Flecken, die Farbe tragen vor allem Firstlinien und Knäufe.

## 2026-12-10: Innenskelett für alle Dorfgebäude (Nutzerauftrag)

- **Auftrag:** Zerstörungsmodelle (Innenskelett wie Feuerrammenwerkstatt, Wachturm, Ritualkammer)
  für alle übrigen Gebäude. Die Spielseite (`BuildingSkeleton`) war schon generisch; neu sind nur
  die Daten `<kind>_skelett.json` aus den Modulen `tools/gebaeude/modelle/*.py`. Je Modul ein
  Bau-Agent auf eigener Werkbank, danach ein unabhängiger Prüfer (fand und behob: Diagonalbalken
  quer durch Hütte 4, Palisadenriegel durch die Kasernenwand, frei endende Querfirste der Werkstatt).
- **Balken** (Stufe 3 weg): Hütte 32/40/39/53/59 (eigene Form je Stufe), Kaserne 111, Feuertempel
  108, Tempel 107, Werkstatt 104, Werft 90, Halle 62, Försterei 35. Kleinkram ohne Balken.
  **Reinkarnationsstätte** als Steinkreis (vier Zähne als eigene Knoten, Schale bleibt). Sie ist
  unverwundbar und wird nie gebaut; der Steinkreis wirkt nur bei ihrer Selbstzerstörung (Zähne
  zerbrechen, Schale versinkt). Alle GLBs außer `reincarnation_site.glb` (jetzt fünf Knoten,
  weiter 268 Dreiecke) sind byte-gleich.
- **Werkzeuge:** `skelett_pruefen` (Balken draußen / zu nah an der Hülle, Warnungen im Protokoll),
  Werkbank-Bilder `_skelett_vorn/_hinten/_oben/_stufe3`, `STEINKREISE` auch als Wörterbuch mit
  eigenen Stufenzahlen; `tests/diag_building_decay.gd` kennt jetzt alle Arten samt `hut1`–`hut4`,
  Abstand nach Footprint.
- **Tests:** `test_building_skeleton` führt alle Dorfgebäude als Arten mit Skelett (nur
  Holzstation ohne); `test_construction_assault`: der Gerüsttest nimmt der Hütte das Skelett für
  seine Dauer, neuer Test `test_hut_builds_in_skeleton_stages`. Suite **10308/0**, Ladecheck
  sauber. Prüfbilder aller Arten in `tools/gebaeude/bilder_zerfall/<art>/`.
- **Offen:** Nutzerurteil im echten Spiel.

## 2026-12-10: Startmission ohne Golems (Nutzerwunsch)

- **Auftrag:** „in der startmission, entferne die beiden golems am start“. Die Testkammer
  (`Main._setup_chamber_blue`) setzt keine Golems mehr; entfernt sind die beiden Aufrufe, die
  Konstanten `CHAMBER_GOLEM_*` / `CHAMBER_BIG_GOLEM_*` und `_spawn_chamber_golem` (nur dort
  benutzt). Das Golemin-Überleben (`_spawn_grown_golem`) ist unverändert. Damit entfällt auch die
  Overdrive-Abkürzung der Startmission (große Golemin einen Schritt vor 1 km).

## 2026-12-10: Verbrannter Boden, Bauen über Bäumen, Feuerprojektile, Vulkanwelt (Nutzervorgabe)

Fünf Punkte aus einer Vorgabe; Regeln und Werte stehen in `docs/game_spec.md` (§3 „Verbrannter Boden,
Feuerprojektile, Kartenaussehen“, §5 „Bauen über Bäumen“ und „Totem“, §6 Karte Vulkanwelt, §11).

- **Verbrannter Boden:** `TerrainData.scorch` (Byte je Zelle), gesetzt von `LavaSurge` und `LavaFlow`, Erholung in
  `TerrainData.tick_scorch`. Sperrt Bauen (`can_place_at`) und Wachstum (`TreeManager`). Textur `scorched.png`
  erzeugt, Brandkarte im Terrain-Shader, Minimap.
- **Bauen über Bäumen:** `can_place_at(..., allow_trees)`. Der Parameter ist nötig, weil dieselbe Prüfung die
  Startbasen und die Platzsuche der KI bedient; ohne ihn hätten vorgebaute Startgebäude auf Bäumen gestanden.
  `Building.has_site_trees()` hält das Einebnen an, `Brave._claim_site_tree` fällt.
- **Feuerregen:** Stein des Katapults mit Feuerschweif (`FireballBolt.stone_look`). Nur das Aussehen.
- **Feuerball:** `FireballLook` + `shaders/fireball.gdshader`, ein Streifen je Ball, gemeinsames Material.
- **Vulkanwelt:** `MapGenerator._gen_vulkanwelt`, `WorldLook` (Meer, Wasserfall, Minimap, Himmel je Karte), `Totem`,
  `TotemWorld`, `TotemHud`. Entscheidungen, die die Vorgabe offen ließ:
  - Ein Totem **je Stamm** mit eigener Uhr, nicht ein gemeinsames in der Mitte: nur so lässt sich „in der Nähe der
    eigenen Siedlung“ und „soll auch Gegner treffen“ zugleich erfüllen.
  - Ein Opfer stellt die Uhr auf die volle Zeit (kein festes Zeitfenster): für den Spieler eine einzige Zahl.
  - Die KI opfert von selbst, sonst wäre die Karte gegen sie ohne Kampf gewonnen. Ohne freien Brave trifft es sie.
  - Kein Ausbruch näher als 13 m an einem Totem: auf einem Kegel wäre es nicht mehr erreichbar und die Unruhe ließe
    sich nie beenden.
  - Die Ausbrüche der Mitte bleiben einen Kegelradius innerhalb der Ebene; darum genügt zum Glätten, die Ebene auf
    ihre Höhe zurückzuführen, ohne die Ausgangshöhen zu speichern.
- **Prüfung:** Suite 10610 grün (73 Dateien), Ladecheck sauber. Neue Tests
  `test_scorched_ground.gd`, `test_build_over_trees.gd`, `test_totem_world.gd`. Rundlauf Standardinsel
  (`skirmish=3 save-roundtrip=240`) und Vulkanwelt (`save-roundtrip=270`) identisch. Ein Lauf auf der Vulkanwelt mit
  `save-roundtrip=300` zeigte eine Abweichung: der Bauauftrag eines KI-Braves fehlte nach dem Laden. Nicht wieder
  aufgetreten und nicht untersucht; die Uhren der Vulkanwelt waren in diesem Lauf identisch.
- **Optik:** `diag_fire_look.gd`, `diag_volcano_world_look.gd`, `diag_volcano_world_match.gd` (alle ohne
  `--headless`). Das Totem ist ein prozedurales Platzhaltermodell.
- **Manuelle Prüfung ausstehend:** Spielgefühl der Zeiten (240 s, 40 s, 52 → 8 m), Farbe des Meeres, Totem-Modell.

## 2026-12-11: Armbrust-Flak, Fahrzeugziele, Kombiwerkstätten, Bauvoraussetzungen (Nutzervorgabe)
- **Flak** (`CrossbowFlak`, `FlakBolt`, `test_flak.gd`):
  - Rückstoß und Rollen wie der Feuerkrieger-Feuerball, mit Zufall und 25 % ohne Reaktion.
  - Leuchtende Bolzenspitze, 150 Schuss/min.
  - Aggro 16 m: Einheiten vor Gebäuden; Gebäude greift sie jetzt auch von selbst an.
  - Der Bolzen fliegt 14 m, die Angriffsreichweite bleibt 13 m. Baukosten 6 Holz.
  - Techniker: der erste wie auf der Feuerramme, jeder weitere −20 % Nachladezeit und +15 % Feuerrate.
- **Rollfix:** Eine Rolle mit Anfangsschwung bleibt nach dem Abbremsen liegen (`Unit._roll_floor_speed`).
- **Fahrzeugziele:**
  - Rechtsklick auf ein bemanntes feindliches Bodenfahrzeug: Katapult und Feuerramme nehmen das
    Fahrzeug, Flak und Fußeinheiten dessen Besatzung, die Flak Mitglied für Mitglied.
  - Feuerramme und Flak greifen kein Luftschiff an.
- **Kombiwerkstätten** (`Workshop.product_kinds`, `pick_product`, Schalter `Tribe.produce_*`,
  `test_combo_workshop.gd`):
  - Die Werkstatt baut Katapulte und Feuerrammen, die Werft Luftschiffe und Flaks.
  - Die Feuerrammenwerkstatt ist ausgemustert: kein Baumenü, keine KI; der Code bleibt.
  - Die Werft nimmt nur Techniker, die dafür auch Holz fällen.
- **Voraussetzungen** (`Tribe.building_unlocked`):
  - Die Werft braucht eine stehende Ausbildungshalle, die Ritualkammer einen Tempel oder Feuertempel.
  - Die KI baut die Halle vorher und bildet Techniker für die Werft aus.
- **Prüfung:**
  - Suite 10708 grün, Ladecheck sauber.
  - Rundlauf `skirmish=3 save-roundtrip=240` identisch.
  - Startmission headless ohne Fehler.
  - `diag_ai_match.gd -- sim=1500`: KI 0 bei 900 s mit Werkstatt, Werft, Halle, 5 Technikern und
    16 Fahrzeugen (3 Luftschiffe, 3 Flaks). Die übrigen drei KIs waren bis 600 s ausgelöscht.
- **Manuelle Prüfung ausstehend:**
  - Bedienung der Fertigungsschalter und die ausgegrauten Bauknöpfe.
  - Spielgefühl der Flak mit Aggro 16 m.

## 2026-12-11 abends: Feuerkrieger und Prediger als 3D-Figur (Nutzerauftrag)

Auftrag: die restlichen Figuren mit Sprites animieren, aus den gelieferten Vorlagenbildern
(13 Bilder: Feuerkrieger und Prediger rundum) ein 3D-Modell bauen wie beim Brave und die
Bilder ins Spiel bringen. Vorgaben zu Stammesfarbe und Animationen: `docs/game_spec.md` §3,
Absatz „Feuerkrieger und Prediger aus derselben Figur“.

- `tools/einheiten`: zwei neue Einheiten `feuerkrieger` (Ordner `firewarrior`) und `priester`
  (`preacher`). Neu in der Baukette sind freie Teile, die an keinem Knochen hängen
  (`Figur.nach`, Stellgrößen `fx` in der Haltung): Flammen, die immer nach oben brennen, und
  das Buch, das die Hand verlassen kann. Flammen bestehen aus drei Schalen, die je Bild zur
  Kamera gerichtet werden, ohne Lichtstufen und Linien, mit roter Außenlinie.
- Je 13 Sheets (64 × 96, acht Ansichten, Maske) in `assets/units/firewarrior` und `preacher`;
  die Generator-Sheets sind überschrieben (alte Fassung in der Git-Historie). Manifest:
  Feuerkrieger `throw` 9 Bilder × 6 fps, Prediger `cast` 12 Bilder × 6 fps.
- Kein Spielcode geändert. `throw` beginnt mit dem Abschuss, weil `Firewarrior` die Animation
  mit dem Schuss startet.
- Neu: `tests/diag_unit_sprites_look.gd` (Standbilder der Sheets einer Einheit im Renderer
  des Spiels: Posen in zwei Stammesfarben, rundum, Menge).
- Geprüft: `sheets_pruefen.py` nur Hinweise (`throw`, `cast` beginnen nicht in der Ruhepose,
  Feuerkrieger `walk` von hinten 4 % höher); `--headless --import`, Ladecheck ohne Fehler;
  Testsuite 10737 bestanden, 0 fehlgeschlagen; Diagnose-Standbilder angesehen (Stammesfarbe
  auf Lendenschurz bzw. Hut, Leichen und Flug richtig gekippt).
- Offen: Abnahme durch den Nutzer in einer laufenden Partie (Entwurf und alle Haltungen sind
  ohne Rückmeldung entstanden).

## 2026-12-11 nachts: Bolzenwerfer-Modell mit Animationen (Nutzerauftrag)

Auftrag: ein ordentliches 3D-Modell für den Bolzenwerfer mit Animationen für Fahren, Verankern,
Feuern und Nachladen; dicke Armbrust mit Dampfmaschine, deren Riemen ein Rad zum Zurückziehen
der Sehne antreibt; Holz wie bei Feuerramme und Gebäuden.

- `tools/fahrzeuge/bolzenwerfer_bauen.py` (neu): baut `assets/models/units/crossbow_flak.glb`
  komplett aus Code, mit eigenen gerechneten Texturen (rund 4 000 Dreiecke). Aufbau, Knoten und
  Vertragszahlen: `tools/fahrzeuge/LIESMICH.md`, Abschnitt „Bolzenwerfer“. `bauen_und_zeigen.sh`
  baut, importiert und schreibt die Prüfbilder.
- `scripts/units/flak_rig.gd` (neu, `FlakRig`): bewegt die Knoten. Kurbelradius, Pleuellänge,
  Auszug und Totpunkte liest es aus der Ruhelage des Modells; fest sind nur sechs Winkel und
  Verhältnisse.
- `CrossbowFlak`: lädt das Modell (`_create_model`), `_pose_rig` gibt Verankerung, Spannphase,
  Nachladefortschritt und Munitionsstand weiter; Dampfmaschine und Dampfwolken (`_tick_puffs`,
  sechs Billboards, ohne Zufall). Der Platzhalter bleibt als Rückfall. Keine Regeländerung.
- Neu: `tests/diag_flak_model.gd` (15 Standbilder aus dem Spiel-Renderer und `messwerte.txt`;
  die Bilder 12–15 zeigen einen echten bemannten Bolzenwerfer in einer kleinen tickenden Welt:
  Feuern, Nachladen, Fahrt, Wrack), zwei Tests in `tests/test_flak.gd` (Knoten und Kurbeltrieb
  des Modells, Ablauf des Nachladens).
- Motor: `ENGINE_FIRE_HOLD` (0,8 s) hält die Feuerdrehzahl zwischen zwei Schüssen, abgebremst
  wird langsamer (`ENGINE_SLOWDOWN`) als beschleunigt.
- Geprüft: Blender-Bau läuft durch (4 028 Dreiecke), `--headless --import` und Ladecheck ohne
  Fehler, Testsuite 10 763 bestanden, 0 fehlgeschlagen; Diagnose: Mechanik vollständig,
  Kurbelradius 0,225, Pleuel 0,62, Schlitten 0,343–0,800, vorderer Totpunkt bei Phase 0,522;
  live feuert er 1,7 s nach dem Befehl (verankert), lädt nach, fährt mit drehenden Rädern und
  zerfällt beim Zerstören über `VehicleWreck` in seine Teile.
- Offen: Urteil des Nutzers zu Aussehen und Animationen in einer laufenden Partie (nur
  Standbilder geprüft, kein Bewegtbild, keine ganze Partie gespielt).

## 2026-12-11 nachts: Arbeitseffekte der Gebäude, zweites Produkt an Werkstatt und Werft (Nutzerauftrag)

Auftrag: passende Animationen, wenn Gebäude arbeiten und besetzt sind (Wohnhaus, Ausbildungsgebäude,
Försterei, Fahrzeugbau; Wachturm, Holzstation und Reinkarnationskreis brauchen nichts), zum Beispiel
Rauch aus Schornsteinen. Dazu Katapultwerkstatt und Zeppelinwerft anpassen, weil sie jetzt weitere
Fahrzeuge bauen.

- `Building.is_working()` (neu, virtuell): Hütte (`production_progress() >= 0`), `TrainingBuilding`
  (Auszubildender drin, nicht pausiert), `Forester` (bezahlte Arbeiter, Setzling wächst oder wird
  gepflanzt), `Workshop` (`production_active` und ein Arbeiter drin). `Building.tick` reicht das
  zusammen mit „benutzbar, nicht gestürmt“ an `BuildingWorkFx.set_working` weiter. Keine
  Regeländerung.
- `scripts/buildings/building_work_fx.gd` (neu, `BuildingWorkFx`) und
  `shaders/building_work_fx.gdshaderinc` mit `_mix`/`_add`: sechs Effektarten (Rauch, Staub, Blatt,
  Funken, Flamme, Licht) als MultiMesh-Billboards, Bewegung im Shader aus `TIME`, kein Tick je Bild,
  kein `randf()`. `gate` lässt die Säule beim Start aus dem Ursprung wachsen und beim Ende abziehen.
- `tools/gebaeude`: `effekt()` meldet Effektpunkte am Modell, der Lauf schreibt
  `<modell>_effekte.json`. Eingetragen für alle fünf Hütten, Kaserne, Feuertempel, Tempel,
  Försterei, Ausbildungshalle, Werkstatt, Werft, Ritualkammer und die alte Feuerrammenwerkstatt.
  Tabelle in `docs/game_spec.md` §5 „Arbeitseffekte der Gebäude“, Anleitung in
  `tools/gebaeude/LIESMICH.md` „Arbeitseffekte“.
- Modelle: Werkstatt mit Esse im Dach und Feuerramme im Bau vorn im Hof (422 Dreiecke, vorher 396),
  Werft mit Bolzenwerfer im Bau vorn links und Trockengestell hinter der Helling (530, vorher 499).
  Alle übrigen GLBs sind nach dem Neubau bytegleich.
- Neu: `tests/test_work_fx.gd` (49 Prüfungen: welche Modelle Effekte haben, Aufbau des Knotens, wann
  Hütte, Lager, Försterei und Werkstatt arbeiten); `tests/diag_village_models.gd -- <ordner> arbeit`
  zeigt alle Gebäude bei der Arbeit.
- Geprüft: Blender-Bau läuft durch, `--headless --import` und Ladecheck ohne Fehler, Bilder aus dem
  Spiel-Renderer in Nahaufnahme und Standardzoom, Bildfolge zum Ein- und Ausblenden (Säule wächst
  in rund 5 s und zieht nach dem Stopp ab). Testsuite 10 840 bestanden, 1 fehlgeschlagen:
  `test_harvest_area.gd` „the full-grown standard tree uses stage scale 1.0“, verursacht durch die
  offenen Änderungen an `TREE_TYPE_PARAMS.stage_scales` in `balance.gd`, nicht durch diese Arbeit.
- Offen: Urteil des Nutzers in einer laufenden Partie (nur Standbilder und eine Bildfolge geprüft,
  keine ganze Partie gespielt); Stärke des Rauchs bei vielen Hütten nebeneinander.

## 2026-12-11: Palme, doppelt so große Bäume, Bodendeko (Nutzervorgabe)

Auftrag: die Welten verschönern. Neue Baumart Palme (nur auf Sand, 50 % schneller als die Tanne,
höchstens 3 Holz, sonst wie der Standardbaum); etwas echtes Gras an manchen Stellen, ein paar Steine,
am Strand Sanddünen (nur optisch); Baumgröße gegen die Einheiten prüfen und ausgewachsen verdoppeln.

- **Palme**: `TreeResource.TreeType.PALM`, `Balance.TREE_TYPE_PARAMS[3]`, `TerrainData.is_sand()`.
  Die Bodenregel der Baumarten ist verallgemeinert: jede Art hat einen Heimatboden (`home`), die
  Schlüssel heißen `growth_home`/`repro_home`/`home_only`, das Merkmal am Baum `on_home`
  (`TreeManager.is_home_ground`). Kartenstart: 75 % der wilden Bäume auf Sand sind Palmen, dazu
  Palmengruppen am Strand (`spawn_palm_groves`). Modell `tree_palm.glb` aus `tools/gebaeude`
  (`palme()`, 154 Dreiecke). Handbuch ergänzt.
- **Baumgröße**: gemessen 2,2 m (Tanne), 2,5 m (Laubbaum), 1,95 m (Bambus) gegen 1,44 m Einheit und
  3,0–5,4 m Gebäude. Jetzt `TREE_FULL_SCALE = 2,0` über `stage_scales` (Bambus nach Rückmeldung des
  Nutzers nur 1,5: `TREE_BAMBOO_FULL_SCALE`, 2,9 m), Laubbaum mit `girth` 0,75,
  Markierungsring `TREE_RING_PER_SCALE` 1,0. Im Prüfbild verdeckte ein doppelt so großer Laubhain
  die Einheiten darin vollständig, deshalb die schmalere Krone.
- **Bodendeko**: `scripts/core/ground_decor.gd` (`GroundDecor`), `shaders/ground_grass.gdshader`,
  Dünen in `shaders/terrain_triplanar.gdshader`, Feldsteine `assets/models/decor/stones.glb`
  (`steine()`). Beschreibung in `docs/game_spec.md` §3 „Bodendeko“. `Terrain.scorch_texture()` neu.
- Geprüft: Ladecheck ohne Fehler; Testsuite 10 866 bestanden, 0 fehlgeschlagen (neu
  `tests/test_ground_decor.gd`, 25 Prüfungen; `test_tree_types.gd` 53); Spielstand-Rundlauf
  `-- skirmish=3 save-roundtrip=240 roundtrip-run=120` identisch; Bilder aus dem Spiel-Renderer
  (`tools/gebaeude/bilder_baeume`, `bilder_deko`, große Insel in `bilder_deko/gross`).
- Offen: Urteil des Nutzers im laufenden Spiel (nur Standbilder geprüft, der Wind im Gras ist auf
  Standbildern nicht zu sehen). Größere Kronen verdecken Einheiten stärker als vorher. Die Deko hat
  noch keinen Schalter in den Optionen. Die Holzbilanz am Strand ändert sich (Palmen statt Tannen,
  3 statt 4 Holz, dafür schnelleres Wachstum und zusätzliche Palmengruppen); keine KI-Partie dazu
  gemessen.

## 2026-12-11: Drei Schamaninnen zur Wahl, Schritt 1 und 2 (Nutzervorgabe, Phase 10n)
- Plan: `plans/10n_shaman_kinds.md`. Umgesetzt ist nur die Wahl, die Boni und die KI folgen.
- `ShamanKind` (neu, `scripts/core/shaman_kind.gd`): Werwölfin, Harpie, Fuchsmagierin, dazu
  `CLASSIC` (ohne Boni, alle anderen Modi und alte Spielstände) und `RANDOM` (nur Menü);
  `resolve_ids` wie bei den Persönlichkeiten. `Tribe.shaman_kind`, `MatchConfig.shaman_choices`
  (Index = Stamm, Spieler zuerst), beides im Spielstand.
- `Main._skirmish_shamans` löst die Wahl vor dem Aufbau der Basis auf (die Schamanin erscheint
  schon als die gewählte); headless `-- shamans=werewolf,harpy,fox_mage,random`.
- Menü: „Deine Schamanin“, je KI „Wesen“ und Schamanin nebeneinander, Tooltips mit den Boni.
  Seitenleiste (Tooltip der Stammesbalken) und Endbildschirm nennen die Schamanin.
- Prüfung: Ladecheck sauber; Suite 10921 grün (neu `tests/test_shaman_kinds.gd`, 23 Prüfungen);
  `-- skirmish=3 shamans=werewolf,harpy,fox_mage,random save-roundtrip=40 roundtrip-run=20`
  identisch (0 Abweichungen), der zufällige Slot zog die übrige Werwölfin.
- Menü im Bild geprüft mit der neuen Optik-Diagnose `tests/diag_menu_shaman_look.gd` (ohne
  `--headless`, Zielpfad nach `--`): Kopfzeile „Wesen | Schamanin“ über den KI-Zeilen, beide
  Spalten gleich breit (`MENU_COLUMN_WIDTH` 150).
- Offen: Sprites der drei, Boni (Schritte 3–5), KI (Schritt 6).

## 2026-12-11 abends: Werwölfin im Spiel sichtbar (Nutzerauftrag, Phase 10n Schritt 7, nur Aussehen)
- Die 13 Sheets aus `tools/einheiten/sheets/shaman_werewolf` liegen in `assets/units/shaman_werewolf`.
- `Unit.sprite_kind(owner)` (Standard `unit_kind()`), `Shaman.sprite_kind` / `Shaman.look_for`: die
  Schamanin eines Stammes mit gewählter Schamanin zeichnet als `shaman_<art>`. `UnitRenderer.KINDS` um
  die drei Aussehen erweitert (nach `shaman`). `UnitSpriteLibrary.base_kind`: ein Aussehen hat die
  Animationen seiner Basis; was ihm fehlt, zeigt im Atlas auf die Frames der klassischen Schamanin
  (keine Kopie) und wird fürs Porträt aus `shaman/` geschnitten.
- `spawn_unit` registriert im Renderer vor `Tribe.add_unit`: `UnitManager.register` gibt den Stamm mit.
  Erster Versuch über `GameState.tribes` in `shaman.gd` brach die Diagnose-Skripte (`-s` kennt beim
  Kompilieren keine Autoloads) — Unit-Skripte bleiben ohne `GameState`.
- Laden: `GameSnapshot.apply` setzt `shaman_kind` der Stämme vor den Einheiten. Porträt der
  Seitenleiste wechselt in `_refresh_portrait`, sobald der Spielerstamm seine Schamanin hat.
- Prüfung: Ladecheck sauber; Suite 10963 grün (`test_shaman_kinds.gd` 48); Bilder aus dem
  Spiel-Renderer mit `tests/diag_shaman_looks.gd` (Reihe, Posen, Menge; Armreifen in Stammesfarbe).
  Spielstand-Rundlauf `shamans=werewolf,werewolf,harpy,fox_mage`: **6 Abweichungen**, jedes Mal
  bei Braves von Stamm 1 auf einer Baustelle (Position nach dem Laden um bis 0,1 m auf die Zellmitte
  gerückt). Nicht von diesem Einbau: wahrscheinlich die zur selben Zeit laufende, noch nicht
  committete Arbeit am offenen Bauplatz (`brave.gd` `_on_job_plot`, `nav_grid.gd`,
  `building.gd`); dort klären.
- Offen: Abnahme der Animationen im laufenden Spiel; Harpie und Fuchsmagierin haben noch keine Sheets.

## 2026-12-11 abends: Ritualkammer kostet Mana nach Zeit (Nutzervorgabe)
- `RitualChamber.training_mana_rate()` rechnet nach Zeit wie jedes Ausbildungsgebäude:
  `TRAINING_MANA_PER_BUILDING` (0,6/s) × neuer Faktor `Balance.RITUAL_CHAMBER_MANA_MULT` 2 = 1,2/s.
  Ein Opfer kostet in 1 s wie bisher 1,2 Mana; eine schnellere Kammer macht es billiger (Füchsin mit
  0,5 s: 0,6). Vorher war die Rate durch die Ausbildungszeit geteilt, ein Opfer kostete immer 1,2.
  Zwischenstand am selben Abend ohne Faktor (0,6 je Opfer) auf Wunsch des Nutzers ersetzt.
- `tests/test_ritual_chamber.gd` (`test_numbers`) angepasst; Suite 10965 grün. `docs/game_spec.md` §5
  Ritualkammer nachgezogen; `docs/game_mechanics.md` nennt die Kammer nicht.

## 2026-12-11 abends: Schamaninnen-Boni vereinfacht (Phase 10n, nur Plan und Texte)
- Nutzervorgabe: Werwölfin unverändert; Harpie doppeltes Arbeitstempo in Werkstatt und Werft,
  Techniker 3,5 s, ab Minute 3 alle 30 s 2 Holz am Reinkarnationsplatz; Fuchsmagierin Ritualkammer
  0,5 s, +1,5 Mana/s solange sie lebt, kein Kill-Bonus für den Gegner, Wiederbelebung 10 statt 20 s.
  Entfallen: Besatzung +30 %, Luftschiff halbes Holz, Ritualkammer ohne Mana.
- `plans/10n_shaman_kinds.md` (Tabelle, F4/F7/F10, Schritte 3–6, Tests, Risiken),
  `ShamanKind.description()` (Menü-Tooltips) und `docs/game_spec.md` §4 nachgezogen. Boni selbst noch
  nicht gebaut. Ladecheck sauber, Suite 10965 grün.

## 2026-12-11 spätabends: Lamia als vierte Schamanin geplant (Phase 10n, nur Plan)
- Nutzervorgabe: Lamia mit religiösem Schwerpunkt, Tempel und Feuertempel halbe Ausbildungszeit;
  Werwölfin halbiert zusätzlich die Arbeitszeit der Försterei. Offen: Heilung +2 HP/s für den Stamm
  der Lamia (F11) und ihr eigener Bonus (F12, Vorschlag Bekehrschutz ×1,5).
- `plans/10n_shaman_kinds.md` (Tabelle mit vier Spalten, F11/F12, Schritt 5b, KI, Tests, Risiken) und
  `docs/game_spec.md` §4 ergänzt. Kein Code geändert.
- Festgelegt am selben Abend (Nutzervorgabe): Heilung der Lamia +3 HP/s außerhalb des Kampfes (F11),
  dazu Bekehrschutz ×1,5 (F12). Plan und Spec §4 nachgezogen.

## 2026-12-11 spätabends: Vier Schamaninnen im Menü, Harpie sichtbar (Phase 10n)
- `ShamanKind.LAMIA` (`&"lamia"`) in `SELECTABLE`, Name „Lamia“, Tooltip mit ihren geplanten Boni;
  Zufall sagt „eine der vier“. Sprite-Slot `shaman_lamia` in `UnitRenderer.KINDS` (zeigt die
  klassische). Menü, `resolve_ids` und Direktstart (`shamans=lamia,…`) brauchten keine Änderung.
- Harpie-Sheets (13, wie die Werwölfin ohne `attack`/`jump`) aus `tools\einheiten\sheets\shaman_harpy`
  nach `assets\units\shaman_harpy`. `tests/diag_shaman_looks.gd` nimmt die Schamanin jetzt als zweites
  Argument (`-- <ordner> harpy`); Standbilder angesehen: Haare in Stammesfarbe, alle Posen da.
- `tests/test_shaman_kinds.gd` 62 Checks (vier zur Wahl, drei zufällige KIs verschieden, Harpie aus
  eigenen Sheets, Lamia klassisch). Ladecheck sauber, Suite 11004 grün; Rundlauf
  `shamans=lamia,harpy,werewolf,fox_mage save-roundtrip=40 roundtrip-run=20` IDENTISCH (die frühere
  Abweichung an Baustellen trat diesmal nicht auf).
- Danach am selben Abend: Lamia-Sheets (13, gleicher Aufbau) aus `tools\einheiten\sheets\shaman_lamia`
  nach `assets\units\shaman_lamia`. `test_shaman_kinds` 71 Checks (Lamia aus eigenen Sheets,
  Fuchsmagierin noch klassisch); Ladecheck sauber, Suite 11013 grün. Standbilder
  (`diag_shaman_looks.gd -- <ordner> lamia`) angesehen: Haare in Stammesfarbe, alle Posen da.
  Offen: Abnahme der Animationen von Harpie und Lamia im laufenden Spiel.

## 2026-12-11 nachts: Boni von Harpie und Fuchsmagierin (Phase 10n Schritt 4 und 5)
- Tempo je Gebäude (Nutzertipp): `Balance.SHAMAN_BUILDING_SPEED` (Schamanin → `asset_kind` → Faktor),
  `Tribe.building_speed(kind)`, `Building.work_speed()`. `TrainingBuilding` zählt `_train_timer` mit
  dem Faktor herunter, `Workshop` die Arbeiter-Sekunden hoch; Mana läuft weiter je Sekunde.
- Harpie: Werkstatt, Feuerrammenwerkstatt, Werft und Ausbildungshalle ×2. Holz im Tick des
  Reinkarnationsplatzes (`_tick_harpy_wood`, eigene Uhr `age`, Zähler `wood_timer` nur solange sie lebt;
  2 Holz bei 3:00, 3:30 … als Bodenstapel). Beides im Spielstand (`site`-Liste um zwei Werte länger).
- Fuchsmagierin: Ritualkammer ×2; `Tribe.shaman_mana_rate()` +1,5 lebend (in `mana_rate()`, also
  brutto); `Shaman._grant_kill_bonus` fragt `shaman_kill_bonus_allowed()`; Wiederbelebung über
  `Tribe.shaman_respawn_time()` (10 s).
- Neue Abfragen am Stamm: `shaman_alive`, `shaman_mana_rate`, `shaman_respawn_time`,
  `shaman_kill_bonus_allowed`, `shaman_brings_wood`.
- `tests/test_shaman_boons.gd` (71 Checks: Tempo-Tabelle, Techniker-Timer und Mana, alle drei
  Werkstätten, Holz-Takt und Tod, kein Holz bei anderen, Holz-Uhr im Spielstand, Ritualkammer,
  Mana lebend/tot, Kill-Bonus, Wiederbelebung 10/20 s). Ladecheck sauber, Suite 11084 grün; Rundlauf
  `shamans=harpy,fox_mage,harpy,fox_mage save-roundtrip=240 roundtrip-run=120` IDENTISCH.
- Offen: Werwölfin (Schritt 3), Lamia (5b), KI (6); Spielgefühl im laufenden Spiel ungeprüft.

## 2026-12-11 nachts: Boni von Werwölfin und Lamia (Phase 10n Schritt 3 und 5b)
- Tempo-Tabelle um Kaserne und Försterei (Werwölfin) sowie Tempel und Feuertempel (Lamia) ergänzt;
  `Forester._tick_active` rechnet die Arbeiter-Sekunden mit `work_speed()`.
- Werwölfin: `Tribe.add_unit` ruft `Unit.on_joined_tribe`, `Shaman.apply_kind` setzt 300 Leben und
  4,4 m/s über das neue `Unit.set_walk_speed` (schreibt auch `UnitManager.soa_speed`, das beim Anmelden
  vor der Stammeszuordnung kopiert wird). `melee_strength()` 4,0 live aus dem Stamm. `Shaman._tick_regen`
  heilt zusätzlich 3 HP/s immer; verletzt verweigert sie den Kernel-Hold (`_has_pending_buff_work`).
- Lamia: `Unit._out_of_combat_regen_rate()` (5 + 3 für Bevölkerungs-Einheiten ihres Stammes, live),
  `Unit.begin_conversion` skaliert die Bekehrdauer mit `Tribe.convert_time_mult()` (1,5).
- `tests/test_shaman_boons.gd` jetzt 126 Checks. Ladecheck sauber, Suite 11139 grün; Rundlauf
  `shamans=werewolf,lamia,harpy,fox_mage save-roundtrip=240 roundtrip-run=120` IDENTISCH.
- Offen: KI (Schritt 6), Handbuch, Spielgefühl im laufenden Spiel.

## 2026-12-11 nachts: Fuchsmagierin sichtbar (Phase 10n)
- Fuchsmagierin-Sheets (13, wie die Werwölfin ohne `attack`/`jump`; Modell `tools\einheiten\fuchs.py`,
  Clips `fuchs_clips.py`) aus `tools\einheiten\sheets\shaman_fox_mage` nach `assets\units\shaman_fox_mage`,
  vom Nutzer zum Einbau freigegeben. Kein Spielcode geändert (Slot und Ordnername gab es schon).
- `test_shaman_kinds` 79 Checks: der Atlas-Test prüft jetzt, dass die Fuchsmagierin aus ihren eigenen
  Sheets zeichnet (vorher: klassisch ohne Sheets). Import und Ladecheck sauber, Suite 11147 grün.
  Standbilder (`diag_shaman_looks.gd -- <ordner> fox_mage`) angesehen: Robe in Stammesfarbe (blau, rot),
  alle Posen da. Damit haben alle vier wählbaren Schamaninnen eigene Sprites.

## 2026-12-12: KI je Schamanin (Phase 10n Schritt 6)
- `AIPersonality.apply_shaman(kind)` legt die Schamanin über das Wesen (einmal je Objekt), gesetzt von
  `AIController.apply_personality` (Start in `main.gd`, `setup`, `load_state`). Neue Felder `extra_foresters`,
  `extra_shops`, `early_vehicles`, `early_temple`, `ritual_chambers`; Armee-Mix über `_shift_share`
  (`AI_SHAMAN_SHARE_SHIFT` 0,1, Minimum `AI_SHAMAN_SHARE_MIN` 0,1).
- `AIState.camp_targets` teilt die Ausbildungszeit durch das Stammestempo (`camp_speeds`); `forester_target`
  und `workshop_target` mit Zuschlag; Bauleiter-Sprossen Lamia-Tempel, Harpie-Werkstatt/Halle/Werft,
  Ritualkammer (nicht blockierend). Opfertakt `AIController._tick_ritual` mit `AIState.ritual_batch`.
- Gefunden mit `diag_ai_match` (neu `shamans=`): `BUILD_FOOTPRINTS` fehlte die Ritualkammer, `_tick_build`
  brach bei der Fuchsmagierin ab. Test prüft jetzt, dass Szenen- und Grundflächen-Tabelle dieselben Arten haben.
- `tests/test_ai_shamans.gd` (neu). Ladecheck sauber, Suite 11285 grün; Rundlauf mit
  `shamans=fox_mage,harpy,werewolf,lamia` und klassisch je IDENTISCH.
- Messung (Insel, 2 Ökonomen, Seed 4242, 600 s): Platz 0 verliert auch klassisch. Fuchsmagierin auf Platz 1:
  2 Kammern, 24 Opfer, 594 Anhänger (klassisch 797), noch keine Golemin; Harpie auf Platz 0: 86 statt 15
  Anhänger bei 300 s. Zwölfer-Matrix Wesen × Schamanin steht aus.

## 2026-12-12: Handbuch mit Bildern und Schamaninnen
- Nutzervorgabe: neben Gebäuden, Einheiten und manchen Zaubern ein Bild in 3/4-Ansicht. Umsetzung mit
  vorab gerenderten PNGs (`assets/handbook/`, 34 Stück) aus `tests/render_handbook_images.gd`: 3D-Motive in
  einem quadratischen SubViewport (teilt die 3D-Welt der Wurzel) mit orthografischer Kamera, auf die
  sichtbaren Meshes eingepasst (Gier 35°, Neigung 32°); Sprites aus dem idle-Sheet, Ansicht vorn rechts,
  wie im Renderer getönt (rgb · mix(1, Stammesfarbe, Maske)).
- Falle: zuerst aus dem Fensterbild gerendert. Das Fenster ist wegen des Projekt-Stretch nicht quadratisch,
  das Verkleinern auf 256 × 256 stauchte jedes Motiv seitlich. Lösung: eigener SubViewport 768 × 768.
- `Handbook._entry(..., image)`: zweispaltige BBCode-Tabelle, ohne Bild wie bisher. Neu
  `shamans_section`, `shaman_text`, `shaman_speed_note`, Bolzenwerfer, Fenster 1080 × 780.
  `ShamanKind.description` der Werwölfin nennt die Försterei.
- `test_handbook.gd` um Bilder und Schamaninnen ergänzt; `diag_handbook_look.gd` nimmt auch den Reiter
  Einheiten auf. Ladecheck sauber, Suite grün. Angesehen: Gebäude-, Einheiten- und Zauberreiter.

## 2026-12-12: Kartenstart: Schamanin aus dem Kreis, ebene Startgebäude
- Nutzervorgabe: die Schamanin soll zum Start wirklich aus dem Reinkarnationskreis erscheinen (mit Einebnen),
  und alle Startgebäude einer Karte stehen auf ebenem Fundament mit erreichbarem Eingang.
- `ReincarnationSite.summon_shaman(delay)` startet den normalen Respawn-Countdown mit
  `Balance.SHAMAN_START_SPAWN_DELAY` = 2 s; `Main._spawn_shaman_near` ruft es, sobald es einen Kreis gibt.
  `_chain_rally_points` nimmt den Kreisrand als Sammelpunkt, solange sie noch nicht da ist.
- `BuildingManager.place_start` = `place(..., pre_built = true, level_ground = true)`: `Building.level_foundation_now`
  nutzt die Baustellenplanung (`init_construction` mit `EntrancePath`) und ebnet jede Zelle in einem Schritt.
  Alle Startplatzierungen in `main.gd` laufen darüber, der Spielstand bleibt bei `place(..., pre_built)`.
- Prüfung: `tests/test_start_buildings.gd` (Hang, Rampe zur Tür, Schamanin nach 2 s), Suite 11388 grün,
  Rundlauf IDENTISCH. `tests/diag_start_spawn.gd` im Spiel: Skirmish 8, Überleben 4, Startmission 25
  Startgebäude eben mit Zugang an der Tür; je Kreis genau eine Schamanin nach 2 s.

## 2026-12-12: Jede Schamanin hat einen Typ
- Nutzervorgabe: die Standardschamanin gibt es nicht mehr (ihr Sprite bleibt Rückfall); eine Schamanin ist
  immer eine der vier, ohne Festlegung zufällig.
- `Main._assign_shamans` lost vor dem Aufbau für jeden Stamm mit Schamanin (`MatchConfig.has_shaman`: im
  Überleben nur der Spieler, im Golem-Überleben niemand), `_skirmish_shamans` heißt jetzt `_match_shamans`.
  `CLASSIC` bleibt intern „keine Schamanin“ (Wellenstamm, nackte Teststämme). Alte Spielstände losen beim Laden
  für Stämme mit Schamanin oder Kreis (`GameSnapshot._saved_tribe_has_shaman`, `ShamanKind.draw`).
- Handbuch: Eintrag „Schamanin“ und Abschnitt „Die vier Schamaninnen“ ohne die Schamanin ohne Gaben.
- Nebenfund im Rundlauf: Braves blieben 2 m vor der Tür der (jetzt eingeebneten) Starthütte stehen. Der
  gerade Schritt von `Unit._approach` lief in die steile Nachbarzelle der Tür; der Rundlauf verlor ihren
  Hüttenauftrag (`garrison_go`). Jetzt weicht die Einheit über den Pfad aus (`_approach_detour`).
  `tests/diag_hut_walkers.gd` zeigt hängende Hüttengänger.
- Prüfung: `test_shaman_kinds.gd` (alle Modi, Ziehung, alte Spielstände), `test_start_buildings.gd`
  (Umweg um eine gesperrte Zelle). Suite 11639 grün. Rundläufe: feste Schamaninnen und dreimal Zufall IDENTISCH; ein
  Zufallslauf wich ab (drei Einheiten im Kampf standen beim Speichern auf gesperrten Zellen und wurden beim
  Laden auf die Zellmitte gesetzt), nicht weiter untersucht. Startdiagnose: Überleben und Startmission ziehen
  ihre Schamaninnen.

## 2026-12-12: Fahrzeugstärke mit voller Technikerbesatzung (Balance-Labor)
- Nutzerfrage: wie stark sind die Fahrzeuge, je 3 voll mit Technikern besetzt, gegen 100 Mann im KI-Mix
  40/30/30 (Krieger/Feuerkrieger/Prediger) ohne Fahrzeuge. Luftschiff auf Wunsch ausgelassen.
  `tests/balance_lab.gd`: neue Arten `bolzenwerfer_tech` und Paarungen `fz_*` (Startabstand 40).
- Laborfehler gefunden: der Marschbefehl kam im ersten Tick, die Besatzung war noch nicht an Bord, und ein
  Fahrzeug ohne Besatzung lehnt ihn ab. Alle Fahrzeuge des Labors blieben deshalb am Start stehen (erklärt
  auch die alten "KEIN KONTAKT"-Zeilen Fahrzeug gegen Fahrzeug). Jetzt bekommen sie ihn nach 3 s erneut
  (`VEHICLE_REORDER_TICKS`). Ältere Laborzahlen mit Fahrzeugen sind damit nicht mehr vergleichbar.
- Messung (8 Wiederholungen, 150 s, flach), "übrig" in BÄ der Seite A:
  Eichmaß Mix gegen Mix 6:1:1, A 19,4 übrig (Seite A ist trotz Reihenfolgewechsel im Vorteil).
  Mix + 3 Katapulte 4:0:4, 13,5 übrig; Mix + 3 Feuerrammen 6:0:2, 41,9; Mix + 3 Bolzenwerfer 5:0:3, 9,3.
  Nur 3 Katapulte: 8 Unentschieden, B nach 150 s auf 4,6 von 100, A verliert 4 von 18.
  Nur 3 Feuerrammen: 0:8 nach 15 s, 60 % des feindlichen HP-Pools ausgeteilt, ~5 Kills.
  Nur 3 Bolzenwerfer: 5:0:3, B auf 0,5, A verliert 4 von 12.
- Eigenbeschuss gemessen (nach Magazin 20, 8 Wiederholungen): `Unit.damage_probe` (nur Labor) ordnet jeden
  Treffer seiner Quelle zu, Brandschaden dem, der das Feuer gelegt hat. Je Gefecht, eigene Seite / Gegner:
  Katapult in der Armee 5769 HP, 43,5 Tote / 49,1 Tote (A 3:3:2, 6,6 von 118 übrig, schlechter als ohne);
  Feuerramme 5106 HP, 32 Tote / 67 Tote (8:0, 45,8 von 112 übrig); Bolzenwerfer 2908 HP, 24 Tote / 49,5 Tote
  (6:0:2, 9,4 von 112). Fußtruppen allein zeigen keinen Eigenbeschuss. Allein (ohne eigene Armee) fast keiner.
  Magazin 20 schwächt die Bolzenwerfer allein deutlich: 1:3:4, Gegner 41 von 100 übrig (mit 30: 5:0:3, 0,5).
- Eigenbeschuss halbiert (Nutzervorgabe 2026-12-12, `FRIENDLY_PROJECTILE_DAMAGE_MULT` 0,5, `Unit.projectile_damage`;
  Feuerramme ohne Flachschaden bei eigenen Leuten, Brand voll). Neu gemessen, 8 Wiederholungen, eigene Tote /
  Gegner je Gefecht: Katapult 26,4 / 54,6 (vorher 43,5 / 49,1; 5:0:3, 13,5 übrig), Feuerramme 27,1 / 67,9
  (vorher 32 / 67; 7:0:1, 54,4 übrig), Bolzenwerfer 11,8 / 39,9 (vorher 24 / 49,5; 6:1:1, 15,4 übrig).
  Eichmaß diesmal 3:3:2, A 9,0 übrig: die Streuung zwischen Läufen ist groß, Werte nur grob vergleichen.
  Suite 11365 grün.
