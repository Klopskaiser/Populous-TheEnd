# 10p — Tiere im Skirmish: Jagd, Jagdfleisch, Kollateralschaden (Plan 2026-12-21)

Nutzervorgabe 2026-12-21: Die Tiere (Rehe mit Hirsch, Affen; `AnimalManager`, `docs/game_spec.md` §4
„Tiere“) kommen in die Skirmish-Karten und sollen spielerisch etwas bringen. Braves jagen sie per Auftrag
und bringen das Fleisch zum Reinkarnationsplatz. Dafür gibt es einen schwächeren Fleischbuff als bei der
Tierfarm, ohne neues Gebäude und ohne Fleisch als liegende Ressource. Neue Tiere entstehen nur durch
Vermehrung.

Status: **Alle Stufen (1 bis 6) umgesetzt 2026-12-21** (Zuwanderungsschalter, Leben, Erschöpfung, `hurt`/`animal_killed`;
Brennen, Fliegen, Rollen, Ertrinken, Leiche; Flächen- und Trampelschaden aller Quellen; Jagd- und Angriffsauftrag aller
Einheiten außer dem Luftschiff; Jagdfleisch-Buff; KI-Jagd und Skirmish-Schalter; Fleischtrage-Sheet, Jagd im Spielstand, Gebietsjagd); Optik-Abnahme durch den Nutzer offen.

## Ist-Stand (Code gelesen 2026-12-21)

- Braves laufen `BRAVE_SPEED` 4,0 m/s. Fliehende Rehe laufen 6,5 m/s, Affen 4,5 m/s, und sie fliehen,
  solange eine Einheit in 11 m (Rehe) bzw. 8 m (Affen) ist. **Heute holt ein Brave nie ein Tier ein.**
- Ruhelauf (`ANIMAL_WALK_SPEED_*`): **Reh und Hirsch 1,1 m/s, Affe 0,9 m/s**, also etwa ein Viertel
  des Brave-Tempos.
- Leben heute: Hirschkuh 50, Hirsch 80, Affe 35. Es gibt noch nichts, was Tieren Schaden macht.
- Zuwanderung `AnimalManager.immigrate`: Leben weniger als 50 % der Tragfähigkeit, kommt alle 240 s ein
  Rudel im Nebel dazu. Läuft in jeder Partie mit Tieren.
- Fleischbuff der Tierfarm (`Tribe.tick_meat`): Ein Fleisch deckt 10 in Hütten einquartierte Leute für
  90 s ab, mit +75 % unter 200 Bevölkerung und +50 % ab 200. Der Buff stapelt nicht, und bei voller
  Bevölkerung steht er still.
- Brave-Nahkampf: Schlag 6, Tritt 8, Stoß 3, Abklingzeit 0,8 s, also etwa 7 Schaden/s.
  Krieger ×2,5, Schamanin ×2.
- Flächenschaden: kein zentraler Weg. 14 Dateien rufen `take_damage` auf, dazu kommen `ignite`
  (Lava, Vulkan, Feuersturm) und `throw_airborne` (Tornado, Einebnen). Alle holen ihre Opfer über
  `UnitManager.get_units_in_radius(pos, r)`. Lava zündet daneben `tree_manager.ignite_in_radius` und
  `wood_pile_manager.ignite_in_radius` an. Dasselbe Muster bekommen die Tiere.
- Reinkarnationsplatz: genau einer pro Stamm, steht von Anfang an, kein Angriffsziel, nimmt keinen
  Schaden. Die Harpie legt dort schon Holz ab.

## Stufe 1 — Grundlagen am Tier (umgesetzt 2026-12-21)

1. **Zuwanderung als Schalter, Standard aus.** `MatchConfig.animal_immigration` (bzw. ein Feld der
   Missionsdefinition), Standard `false`. Im Skirmish wird er immer `false` gesetzt, auch beim Laden
   alter Spielstände. `immigrate()` bleibt für spätere Kampagnenmissionen erhalten. Danach entstehen
   Tiere nur noch durch Vermehrung, und sind alle tot, bleiben sie tot.
2. **Leben (Nutzervorgabe 2026-12-21):** `ANIMAL_HP_MONKEY` 20, `ANIMAL_HP_DEER` 30,
   `ANIMAL_HP_STAG` 30.
3. **Erschöpfung:** Ein fliehendes Tier sprintet höchstens `ANIMAL_SPRINT_TIME` **5 s** am Stück.
   Danach ist es **30 s erschöpft** (`ANIMAL_EXHAUST_TIME`): Es flieht
   weiter, aber nur im Ruhelauf (Reh und Hirsch 1,1 m/s, Affe 0,9 m/s), mit der normalen Laufanimation.
   Nach den 30 s ist der Sprint wieder voll. Ein Wert pro Tier (`Animal.sprint_left`,
   `exhausted_left`), mit gespeichert.
4. **Tod mit Ursache:** `AnimalManager.hurt(a, amount, attacker, from)` als einziger Schadensweg, dazu
   das Signal `animal_killed(a, killer)` (die Fleischentscheidung kommt mit Stufe 3). Fleisch gibt es nur, wenn der Treffer, der das Tier tötet, von einem
   Brave mit Jagdauftrag auf genau dieses Tier kommt. Jeder andere Tod (Militär, Zauber, Trampeln,
   Streuschaden) bringt nichts.
5. **Tiere wehren sich nicht.** Kein Angriff und kein Gegenangriff. Für eine spätere Stampede gibt es
   eine Vormerkung: höchstens ein Angriff, aber heute nichts davon gebaut.

## Stufe 1b — Brennen, Fliegen, Rollen, Sterben (Nutzervorgabe 2026-12-21, umgesetzt 2026-12-21)

Umgesetzt: `AnimalManager.ignite`, `throw_animal`, `start_roll`, Leiche (`_lay_corpse`, `_tick_corpse`),
`_drown`, Sturz ins All; Flammen über `StatusFxRenderer.animal_manager`; Sheets `fly` (8 Bilder), `roll`
(8 Bilder) und `dead` (1 Bild) für alle drei Arten, Hirsch seitdem in 112er-Zellen; Spielstand; Tests in
`tests/test_animals.gd`; Bilder mit `tests/diag_animals_look.gd -- <ordner> harm=1`. Abweichungen vom Plan:
Leichen sinken ein wie bei den Einheiten (statt auszublenden); ein mit `Animal.take_damage` am Manager vorbei
getötetes Tier wird im nächsten Tick ebenfalls zur Leiche. Optik-Abnahme durch den Nutzer offen.

Die Tiere bekommen dieselben Zustände wie die Einheiten, in schlanker Form im `AnimalManager`. Die
Werte und Abläufe kommen aus `Unit`, der Code bleibt aber eigener, weil Tiere keine Einheiten sind.

- **Brennen** (`Animal.burn_time`): Vorbild ist `Unit.ignite` und `scorch`. Bei Kontakt gibt es
  `LAVA_CONTACT_DAMAGE`, dann brennt das Tier `BURN_DURATION` lang für insgesamt `BURN_TOTAL_DAMAGE`.
  Das sind 60 und damit für jedes Tier tödlich. Während es brennt, rennt es in Panik mit Sprinttempo
  weg; Erschöpfung zählt dabei nicht. Wiederholter Kontakt frischt das Brennen nur auf. Die Flammen
  zeichnet der vorhandene `StatusFxRenderer`, der dafür eine Tierliste wie bei Einheiten und Bäumen
  bekommt. Ein brennendes Tier entzündet nichts.
- **Fliegen** (`State.FLY`): Vorbild ist `Unit.throw_airborne` und `_tick_thrown`. Das Tier fliegt im
  Bogen über `Animal.lift`. Bei der Landung bekommt es Fallschaden und rollt mit dem Schwung weiter.
  Landet es im Wasser, ist es sofort tot. Auslöser sind Tornado, Einebnen, Blitzstoß und
  Golemtritte, also alles, was heute `throw_airborne` aufruft. Ein weiterer Wurf in der Luft addiert
  sich zur Geschwindigkeit.
- **Rollen** (`State.ROLL`): Vorbild ist `Unit.start_roll` und `_tick_roll`. Ausgelöst wird es durch
  Schwung nach einem Wurf und durch Stoßtreffer (`shove`) am Hang. Das Tier rollt hangabwärts mit
  `ROLL_DPS` und ertrinkt, wenn es ins Wasser rollt.
- **Sterben** (`State.DEAD`): Statt sofort zu verschwinden, bleibt eine Leiche liegen und blendet aus
  wie bei den Einheiten. Erst danach kommt `animal_removed`. Die Leiche ist keine Beute: Fleisch trägt
  nur der Jäger direkt davon.
- **Darstellung:** neue Sheets `fly`, `roll` und `dead` je Art aus `tools\einheiten\tiere_clips.py`.
  Gekippt gezeichnete kommen in `ROLLED_ANIMS`, `anim_name()` liefert sie. Eigene Bildabnahme.
- **Spielstand:** Brennzeit, Wurfgeschwindigkeit, Rollrichtung und Leichenzeit werden mit
  gespeichert.

## Stufe 2 — Kollateralschaden (Tiere im Weg) (umgesetzt 2026-12-21)

Umgesetzt: statische Weiche `AnimalHarm` (nur als `Object` gehalten, weil Einheiten- und Zauberskripte vor den
Autoloads geladen werden), im `AnimalManager` `animals_near` (16-m-Raster), `damage_in_radius`,
`ignite_in_radius`, `lift`, `trample`; alle 22 Stellen angebunden, Ausnahmen begründet in
`tests/test_animal_damage_contract.gd`. Abweichungen vom Plan: Nahkampf direkt in `Unit._do_strike` statt über
`Events.combat_hit` (dort fehlen Angreifer und Schaden); Tornado schleudert Tiere sofort, statt sie im Trichter
mitzunehmen; Tiere würfeln nicht (Wurf/Rollen, sobald die Chance über 0 liegt). Die Randfälle mit Jagd und
Fleisch kommen mit Stufe 3/4.

Tiere nehmen **jeden** Flächenschaden und Trampelschaden, auch ohne Angriffsbefehl und ohne Ziel zu
sein (Nutzervorgabe 2026-12-21).

- **Zentrale Tierseite** im `AnimalManager`: `damage_in_radius(pos, radius, amount)`,
  `ignite_in_radius(pos, radius)`, `throw_in_radius(pos, radius, velocity_fn)` und
  `trample(circles, damage)`. Sie werden an denselben Stellen aufgerufen wie heute
  `get_units_in_radius` bzw. `tree_manager.ignite_in_radius`. Wo es schon einen gemeinsamen Helfer
  gibt (`lava_common`, Golem-Trampeln über `_trample_circles`, Feuerball-Einschlag), genügt ein Aufruf
  im Helfer. Siehe „Globaler Schadensweg“ unten.
  - **Zauber:** Blitz, Feuerball (Zauber und Bolzen), Feuersturm, Schwarm, Erdbeben, Lava
    (`lava_common`, Fluss, Welle), Vulkan, Tornado, Einebnen.
  - **Einheiten:** Feuerball der Feuerkrieger, Flammenstoß, Belagerungsschuss, Flakbolzen, Trampeln
    von Golems (stehend, sitzend) und Dampfpanzer, Fahrzeugexplosion.
  - **Nahkampf:** Streuschaden in `MELEE_RANGE` um einen Nahkampftreffer, über das Signal
    `Events.combat_hit` (nur `punch`, `kick`, `shove`; der Feuerball läuft schon über seinen Einschlag).
- **Feuer und Wurf** laufen über Stufe 1b: Tiere brennen, fliegen und rollen wie Einheiten.
- **Wasser:** Wird der Boden unter einem Tier zu Wasser, springt es auf die nächste begehbare Zelle,
  wie heute. Landet oder rollt es im Wasser, ertrinkt es.
- **Nicht für Tiere:** Heilung, Hypnose, Bekehrung, Auren und Buffs.
- **Performance:** Jeder Aufruf prüft den Abstand zu höchstens 80 Tieren. Dauereffekte wie Lavafluss
  oder Feuersturm laufen mit 30 Hz. Selbst 10 Effekte zugleich ergeben etwa 24 000 Abstandstests pro
  Sekunde, das sind Bruchteile einer Millisekunde. Erst einmal eine einfache Schleife mit
  Rechteck-Vorprüfung. Ein Raster nur dann, wenn die Messung (Stufe 6) es verlangt.
- **Randfälle, die Tests abdecken müssen:**
  - Ein Tier stirbt im selben Takt durch die Jagd und durch einen Flächeneffekt: Es zählt der
    tödliche Treffer. Fleisch gibt es nur, wenn das der Jagd-Brave war, und nur einmal.
  - Ein Tier, das gerade frisst (`FEED`) und stirbt: Der Baum behält sein Holz, und es kommt kein Junges.
  - Ein Rudel, das leer wird: Es fällt aus der Vermehrung, und die Uhren der Rudel bleiben stimmig
    (`herds`, `_birth_timers`).
  - Golems töten beim Gehen ganze Rudel: Das ist gewollt („im Weg“).
  - Ein toter Jäger mit Beute: Das Fleisch ist verloren.
  - Ein Tier wird geworfen und landet auf einer Klippe außerhalb der Scheibe (`has_ground`): Es
    stirbt, so wie Einheiten.
  - Ein brennendes Tier flieht durch eine Herde: Es entzündet niemanden.

### Globaler Schadensweg — geprüft 2026-12-21

Frage des Nutzers: Lässt sich der Schaden an einer Stelle abdecken statt in jeder Klasse, und bringt
das Performance?

- **Ebene Suche** (`UnitManager.get_units_in_radius`): Die Funktion weiß nicht, wofür gesucht wird.
  Sie dient auch Panik, Aggro, Flucht, Hypnose und Ausweichen. Ein Haken dort kann keinen Schaden
  verteilen. **Nicht möglich.**
- **Ebene Empfänger** (`Unit.take_damage`, `ignite`, `throw_airborne`, `start_roll`): Die gehören zu
  `Unit`. Tiere müssten dazu Einheiten werden, also Nodes mit vollem Tick, in `units`, SoA und
  Kampfgruppen. Das wäre deutlich teurer und zieht die Kampf-, Ziel- und Bevölkerungslogik mit hinein,
  die Tiere gerade nicht haben sollen. **Nicht sinnvoll.**
- **Ebene Effekt** (ein gemeinsames `hit_area(...)` für Einheiten und Tiere): Die etwa 20 Stellen
  haben jeweils eigene Regeln, nämlich Freund-Filter, Luftfilter, Schadensabfall zum Rand, Stoßrichtung,
  Panik, Zielhöchstzahl und Ausnahmen für die Schamanin. Ein gemeinsamer Weg hieße, alle bestehenden,
  getesteten Stellen umzubauen. Das ist ein großes Refactoring mit Risiko, und der Nutzen ist klein.
- **Performance:** Zentral gibt es keinen Gewinn, denn es ist dieselbe Schleife, nur an anderer
  Stelle. Ein Gewinn wäre nur möglich, wenn Tiere im Raster der Einheiten lägen (eine Suche statt
  zwei). Gespart würden etwa 80 Abstandstests pro Effekt, also Mikrosekunden. Das rechtfertigt die
  Kopplung nicht.
- **Gewählt:** zentral auf der **Tierseite**, wie oben beschrieben. Pro Quelle ein Aufruf, in
  gemeinsamen Helfern nur einmal. Dazu kommt ein **Vertragstest**
  (`tests/test_animal_damage_contract.gd`): Er durchsucht `scripts/spells` und `scripts/units` nach
  Dateien, die Einheiten in einem Umkreis Schaden, Feuer oder Wurf geben (`take_damage`, `ignite`,
  `scorch`, `throw_airborne`), und schlägt fehl, wenn die Datei die Tierseite nicht aufruft und nicht
  in einer begründeten Ausnahmeliste steht. So vergisst eine neue Schadensquelle die Tiere nicht. Das
  ist der eigentliche Vorteil, den ein globaler Weg bringen sollte.

## Stufe 3 — Jagd- und Angriffsauftrag

**Stufe 3a umgesetzt 2026-12-21:** eigener Zustand `Unit.State.HUNT` (angehängt, keine Kampfgruppe, kein
SoA-Halt), `Unit.order_attack_animal`, `_tick_hunt`/`_hunt_walk`, Brave mit Beute (`hunt_prey`,
`_prey_drop_building`, `Tribe.deliver_hunt_meat` zählt nur), Feuerkrieger mit `Fireball.setup_animal`,
Rechtsklick in `SelectionManager._command_animal`, Tests in `tests/test_animal_hunt.gd`. Abweichung: der
Abbruch hängt zentral an `Unit._set_state` (jeder Wechsel aus HUNT außer dem harmlosen Stolperer).
**Stufe 3b umgesetzt 2026-12-21:** Haken `_hunt_busy`/`_hunt_in_reach`/`_hunt_reach` in `Unit`; Golemin
(Tritt in der Beinspur, sonst Stampfen, `_wind_up`), `GroundVehicle` (fährt nur auf dem Fahrzeugraster, Ende
ohne Besatzung), Katapult `_bombard_point`, Feuerramme `_burn_point`, Bolzenwerfer `_shoot_point` (packt
vorher zusammen), Dampfpanzer über `_tick_gun`/`_fire_at_point`, Drachenmaid `_breathe_at`. Das Luftschiff
bleibt außen vor (`can_hunt_animals` false). Tests in `tests/test_animal_hunt.gd` (jede Waffe tötet einen
Hirsch aus der Reichweite).

- **Keine automatischen Ziele.** Leerlauf-Aggro, Kampf-Scans und die KI-Zielwahl sehen Tiere weiter
  nicht. Tiere kommen nicht in `UnitManager.units` und nicht in die `CombatGroup`.
- **Rechtsklick auf ein Tier** (Kollisionsebene `AnimalManager.COLLISION_LAYER` gibt es schon):
  - **Braves** bekommen den Jagdauftrag (`Brave.Task.HUNT`).
  - **Alle anderen Einheiten mit Angriff** greifen an (`Unit.order_attack_animal`), Nutzervorgabe
    2026-12-21: Krieger, Feuerkrieger, Schamanin, Golems und Fahrzeuge, jeweils mit ihrem normalen
    Angriff. Bei Golems und Fahrzeugen mit Flächenangriffen trifft der Schlag auch die Tiere daneben.
    Kein Fleisch.
- **Verfolgen:** Ist der Weg frei (`AnimalManager.line_free`), läuft die Einheit geradeaus, ohne
  Wegsuche. Nur wenn er verstellt ist, rechnet sie den Weg neu, höchstens alle 0,5 s. In `MELEE_RANGE`
  schlägt sie mit der normalen Abklingzeit und `melee_damage()` zu, ohne Kampfgruppe. Feuerkrieger
  werfen von ihrer Reichweite aus. Verschwindet das Tier im Nebel, geht die Einheit zur letzten
  bekannten Stelle und bricht ab.
- **Rechenbeispiel:** Ein Reh sprintet 5 s, also 32 m, und liegt dann 12 m vor dem Brave. Erschöpft
  holt der Brave mit 2,9 m/s auf, das dauert etwa 4 s. Dann 5 Treffer in etwa 4 s. Pro Reh sind das
  rund 10 s Jagd plus der Rückweg. Ein Affe sprintet nur 0,5 m/s schneller als der Brave und ist
  noch schneller gefangen.
- **Beute:** Der Brave mit dem tödlichen Treffer trägt sie zum eigenen Reinkarnationsplatz. Gibt es
  keinen, zur nächsten eigenen Hütte. Wer sonst noch mitgejagt hat, nimmt das nächste Tier desselben
  Rudels, solange es eins in Sicht gibt, sonst wird er untätig (wie beim Holzfällen in einem Gebiet).
- **Abbruch:** Ein neuer Befehl, Tod, Panik, Wurf oder Bekehrung: Die Beute ist weg, Fleisch liegt nie
  herum. Ein Brave mit Beute fällt keine Bäume und trägt kein Holz.

## Stufe 4 — Jagdfleisch-Buff (umgesetzt 2026-12-21)

Umgesetzt in `Tribe.deliver_hunt_meat`/`tick_meat`, `HUNT_MEAT_BONUS`, Spielstand, Seitenleiste
(`Sidebar.hunt_buff_text` bei Tierfarm, Reinkarnationsplatz und Hütten mit laufendem Jagdbuff), Handbuch und
Technikbaum. Abweichung: statt einer Art je Eintrag eine eigene Liste `Tribe.hunt_buffs` neben `meat_buffs`, damit
alte Spielstände ohne Umrechnung laden. Festgelegt: Jagdfleisch hält kein Farmfleisch auf dem Gestell zurück.
Tests in `tests/test_animal_farm.gd`, `test_animal_hunt.gd`, `test_save_game.gd`. Sichtprüfung im Spiel offen.

- Genau wie das Farmfleisch: **1 Fleisch = 10 einquartierte Leute für 90 s**, jedes Tier gibt
  **1 Fleisch**. Der Bonus beträgt **+25 %**, egal wie groß die Bevölkerung ist
  (`HUNT_MEAT_BONUS` 0,25). Stapelt nicht, und bei voller Bevölkerung steht die Uhr still
  (`meat_paused`).
- **Technik:** `Tribe.meat_buffs` bekommt eine Art je Eintrag (Farm oder Jagd). Farmeinträge decken
  zuerst ab, Jagdeinträge den Rest:
  `bonus = farm_anteil × 0,75 (bzw. 0,5) + jagd_anteil × 0,25`.
  `Hut._spawn_rate_factor` bleibt unverändert, weil es nur `meat_breeding_bonus` liest.
- **Abgegebenes Fleisch** wird sofort zu einem Eintrag, ohne Vorrat und ohne Lager. Decken die
  laufenden Buffs schon alle Hüttenleute ab, oder steht der Buff wegen voller Bevölkerung still,
  **verfällt** es (Nutzervorgabe 2026-12-21). **Seit 2026-12-22 überholt:** es erneuert dann den ältesten
  Jagdbuff auf 90 s und verfällt nur, wenn Farmfleisch alle versorgt; die Pause der Gebietsjagd entfällt.
- Seitenleiste: eigene Zeile für das Jagdfleisch neben dem Farmfleisch. Handbuch und Technikbaum
  bekommen einen Satz dazu.

## Stufe 5 — KI und Skirmish (umgesetzt 2026-12-21)

Umgesetzt: `AIController._tick_hunt` (`AI_HUNT_*`), `MatchConfig.animals` im Skirmish an, Menüschalter
„Wilde Tiere“, Direktstart `no_animals`, `tests/diag_ai_match.gd` mit Tieren. „Wirtschaftsziel erreicht“ heißt: mehr
Braves als `_min_economy`. Abweichungen: je Tier geht ein Brave allein (reicht laut Messung), und die KI jagt
nur, wenn Hüttenleute ohne Fleisch sind. **Fehler aus Stufe 3 behoben:** im Nebel gelang keine Rehjagd (0 von 10,
das Reh lief aus der Sicht); jetzt Fährte bis 30 m und 8 m mehr Sicht auf Tiere (10 von 10).

- **KI (einfach):** Ist das Wirtschaftsziel erreicht und steht ein Rudel nah an der Basis (etwa
  60 m vom Platz entfernt), schickt sie 2 bis 3 Braves los. Sie lässt jedem Rudel zwei erwachsene
  Tiere, damit es sich weiter vermehrt. Gibt es Kampf in der Nähe, jagt sie nicht.
- **Skirmish freischalten:** `MatchConfig.animals` steht dann standardmäßig an und bekommt einen
  Schalter im Skirmish-Menü. Die Vulkanwelt bleibt ohne Tiere. Die Dichte auf kleinen Karten
  (144er: etwa 2 Rudel) wird nach dem ersten Spieltest geprüft.

## Stufe 6 — Optik, Tests, Messung, Spezifikation (umgesetzt 2026-12-21)

Umgesetzt: Sheets `carry_meat`/`carry_meat_walk` (Brave, Techniker; `keule_bauen` in `tools/einheiten`),
`GameSnapshot.restore_hunts`, dazu auf Nutzerwunsch das Kommando „Tiere jagen“ (Taste `L`) und der weiße Ring.
**Messung** (`tests/benchmark_animals.gd`: 80 Tiere mitten unter 400 kämpfenden Kriegern, Feuersturm, Lavafluss):
Schritt 9,26 ms mit gegen 8,95 ms ohne Tiere, davon `AnimalManager.tick` 0,87 ms. Bedienung im echten Spiel mit
Eingabeereignissen geprüft: `tests/diag_hunt_look.gd`.

- **Brave trägt Beute:** zunächst das Holztrage-Sheet. Ein eigenes Sheet aus `tools\einheiten`
  kommt später.
- **Tod, Flug, Rollen:** die Sheets aus Stufe 1b, eigene Abnahme.
- **Tests** in `tests/test_animals.gd` und `test_animal_farm.gd`:
  - Erschöpfung, Fang, Fleisch nur beim Jagdauftrag.
  - Kein Fleisch durch Militär oder Zauber.
  - Abbruch verwirft die Beute.
  - Buffverrechnung Farm und Jagd.
  - Zuwanderung im Skirmish aus.
  - Spielstand-Rundlauf mit Beute, Erschöpfung und Jagdbuff.
- **Messung:** `tests/benchmark_animals.gd` mit 80 Tieren, 400 Einheiten, laufendem Feuersturm und
  Lavafluss. Gemessen wird die Zeit für `AnimalManager.tick` und für die Flächenaufrufe.
- **Spezifikation:** `docs/game_spec.md` §4 „Tiere“, `docs/game_mechanics.md`, Balance-Kommentare.

## Rückfragen

Alle beantwortet (2026-12-21): Hirsch 30 Leben, Sprint 5 s, alle Einheiten mit Angriff dürfen Tiere
angreifen, Jagdfleisch verfällt, wenn kein Buff vergeben werden kann. Brennen, Fliegen, Rollen und
Sterben werden gleich mitgebaut. Umsetzung erst auf Nutzerwort.
