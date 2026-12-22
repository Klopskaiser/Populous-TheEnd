# 10n – Vier Schamaninnen zur Wahl (Plan, 2026-12-11)

> Architektur-Entscheidungen und Verifikations-Befehle: siehe [00_overview.md](00_overview.md).
> Vorgänger: [06_shaman_spells.md](06_shaman_spells.md) (Schamanin, Reinkarnation),
> [07_ai_win_conditions.md](07_ai_win_conditions.md) (Skirmish-Setup), KI-Persönlichkeiten
> (2026-11-22, `scripts/ai/ai_personality.gd`).

## Ziel (Nutzervorgabe 2026-12-11)

Zu Beginn eines **Skirmish** wählt jeder Stamm eine von vier Schamaninnen (die vierte, die
**Lamia**, kam am 2026-12-11 spätabends dazu; bis dahin waren es drei). Sie unterscheiden
sich in Boni für sich selbst und für ihren Stamm. Für jede KI stellt der Spieler zwei Dinge
ein, **Wesen** (die bisherige Persönlichkeit) und **Schamanin**, beides auch als **Zufall**.
Die KI sucht sich ihre Schamanin also nicht selbst aus. Sie weiß aber, welche sie hat, und
plant entsprechend um: Bei der Werwölfin ändert sich am wenigsten, bei Harpie,
Fuchsmagierin und Lamia legt sie mehr Gewicht auf deren Stärken. Die Sprites kommen später, bis dahin
zeigen alle das heutige Schamaninnen-Sprite.

### Die Boni

| | Werwölfin (`&"werewolf"`) | Harpie (`&"harpy"`) | Fuchsmagierin (`&"fox_mage"`) | Lamia (`&"lamia"`) |
|---|---|---|---|---|
| Selbst | **+60 Leben** (240 → 300); **+3 HP/s Heilung immer**, auch im Kampf, zusätzlich zur normalen Heilung außerhalb des Kampfes (5 HP/s nach 8 s); **+15 % Tempo** (4,0 → 4,6 m/s; bis 2026-12-15 +10 %); **doppelte Nahkampfstärke** (×2,0 → ×4,0) | — | Ihr Tod bringt dem **Gegner kein Mana** (kein Kill-Bonus, F3); **Wiederbelebung halb so lang** (20 → 10 s) | — |
| Stamm | **Krieger doppelt so schnell ausgebildet** (Kaserne 2 → 1 s); **Försterei arbeitet doppelt so schnell** (15 statt 30 Arbeiter-Sekunden je Baum) | **Doppeltes Arbeitstempo in Werkstatt und Werft** (halbe Bauzeit); **Techniker in 3,5 s** (Ausbildungshalle 7 → 3,5 s); **ab Minute 3 alle 30 s 2 Holz am Reinkarnationsplatz** | **+1,5 Mana/s, solange sie lebt**; Ritualkammer **0,5 s** pro Opfer (statt 1 s) | **Tempel und Feuertempel doppelt so schnell** (Prediger 4 → 2 s, Feuerkrieger 3 → 1,5 s); **Heilung außerhalb des Kampfes +3 HP/s** (5 → 8, F11); **Bekehrschutz**: feindliche Prediger brauchen an ihren Einheiten 1,5-mal so lang (F12) |
| KI-Schwerpunkt | kaum Änderung: etwas mehr Krieger, eine Försterei mehr, Schamanin führt die Welle | Ausbildungshalle, Werkstatt und Werft früher, mehr Fahrzeuge | **baut und füttert die Ritualkammer**, Golemzauber als erstes Sparziel | Tempel und Feuertempel früher, mehr Prediger und Feuerkrieger |

Vereinfacht am 2026-12-11 (Nutzervorgabe, damit die Umsetzung schlank bleibt): entfallen sind
Besatzung +30 % Leben und Luftschiff zum halben Holz (Harpie) sowie die Ritualkammer ohne
Manakosten (Fuchsmagierin). Die Ritualkammer kostet seitdem für alle Stämme Mana nach Zeit
(0,6/s × `RITUAL_CHAMBER_MANA_MULT` 2); mit 0,5 s zahlt die Fuchsmagierin je Opfer also
0,6 statt 1,2 Mana. Die halbierte Wiederbelebung kam nach der Balance-Abschätzung dazu: ohne
sie war die Fuchsmagierin außerhalb der Frühphase deutlich schwächer als die beiden anderen.
Harpie und Fuchsmagierin zeigen vorerst das klassische Schamaninnen-Sprite (die Harpie hat seit
2026-12-11 spätabends eigene Sheets).

Ergänzt am 2026-12-11 spätabends (Nutzervorgabe): die **Lamia** als vierte Schamanin mit
religiösem Schwerpunkt, und die Werwölfin halbiert die Arbeitszeit der **Försterei**. Bei
4 Arbeitern dauert ein Baum dann 3,75 statt 7,5 s und kostet 9 statt 18 Mana; wo genug Platz
zum Pflanzen ist, verdoppelt sich der Holznachschub einer Försterei (Bäume wachsen weiter 75 s).
Die Lamia hat seit 2026-12-11 spätabends eigene Sheets im Spiel. Festgelegt am selben
Abend: Heilung +3 HP/s außerhalb des Kampfes für ihren Stamm und Bekehrschutz zusätzlich.

## Stand

- **2026-12-12:** Schritt 6 (KI) umgesetzt, siehe Umsetzungsnotiz bei Schritt 6; danach das Handbuch
  (Schritt 7). Offen: Spielgefühl und KI-Verhalten im laufenden Spiel.
- **2026-12-11:** Schritt 1 und 2 umgesetzt (Datenebene, Menü, Spielstand, Anzeige in Seitenleiste und
  Endbildschirm). F1, F2 und F8 wie vorgeschlagen; die übrigen Festlegungen gelten als Vorschlag, bis
  die Boni gebaut werden. Abweichungen vom Plan: die Balance-Konstanten und die Regel-Abfragen am
  Stamm kommen erst mit ihrer Wirkung (Schritte 3–5); Direktstart nur `shamans=` in Stammreihenfolge
  (Spieler zuerst) wie `personalities=`, kein eigenes `player_shaman=`.
- **2026-12-11 nachts:** Auch Schritt 3 (Werwölfin) und 5b (Lamia) umgesetzt; alle Boni wirken,
  offen ist die KI (Schritt 6).
- **2026-12-11 nachts:** Schritt 4 (Harpie) und 5 (Fuchsmagierin) umgesetzt. Statt einzelner
  Abfragen je Gebäude gibt es eine Tempo-Tabelle (Nutzertipp): `Balance.SHAMAN_BUILDING_SPEED`
  (Schamanin → Gebäudeart → Faktor), gelesen über `Tribe.building_speed(kind)` und
  `Building.work_speed()`. Ausbildungsgebäude zählen ihren Timer damit schneller herunter,
  Werkstätten ihre Arbeiter-Sekunden schneller hoch; das Mana läuft weiter je Sekunde. Werwölfin
  (Kaserne, Försterei) und Lamia (Tempel, Feuertempel) brauchen dort nur noch ihre Einträge.
  Tests `tests/test_shaman_boons.gd`.
- **2026-12-11 spätabends:** Lamia und Försterei der Werwölfin in den Plan aufgenommen (noch kein
  Code). Danach am selben Abend: Lamia im Menü wählbar (`ShamanKind.LAMIA`, Sprite-Slot
  `shaman_lamia`, noch ohne Boni), Harpie- und Lamia-Sheets im Spiel. Am selben Abend festgelegt: Heilung +3 HP/s,
  Bekehrschutz ×1,5.
- **2026-12-11 abends:** Werwölfin im Spiel sichtbar (eigene Sheets, nur Aussehen); Harpie und
  Fuchsmagierin mit dem klassischen Sprite. Boni vereinfacht (siehe oben), Ritualkammer kostet
  Mana nach Zeit. Als Nächstes: die Boni (Schritte 3–5), danach die KI (Schritt 6).

## Festlegungen (Vorschlag zuerst)

| # | Frage | Vorschlag | Alternative |
|---|---|---|---|
| F1 | Wie heißt die Einstellung „Persönlichkeit“ im Menü? | **„Wesen“** (nur die Beschriftung; Code, Spielstand und Direktstart-Argumente behalten `personality`) | Beschriftung bleibt „KI-Persönlichkeit“ |
| F2 | Wählt auch der **Spieler** eine Schamanin? | **Ja**, eigene Zeile „Deine Schamanin“, auch mit Zufall | nur die KIs |
| F3 | „Fuchsmagierin verliert kein Mana, wenn sie getötet wird“: Heute verliert der Stamm beim Tod seiner Schamanin **gar kein** Mana, nur der Töter bekommt einmalig 10 % der Minutenproduktion des Opfers (`Shaman._grant_kill_bonus`). | Ihr Tod bringt dem **Gegner keinen Mana-Bonus** | zusätzlich: Ladungen laden weiter, während sie tot ist (tun sie heute ohnehin schon, bitte bestätigen) |
| F4 | Doppeltes Arbeitstempo der Harpie: welche Gebäude? | **Werkstatt und Werft** (beide `Workshop`, also Katapult, Feuerramme, Luftschiff, Bolzenwerfer): Arbeiter-Sekunden zählen doppelt. Holzkosten und Besatzung bleiben. | nur die Werkstatt |
| F5 | Holz der Harpie, während sie tot ist? | **Nur solange sie lebt**, wie das Mana der Fuchsmagierin; der 30-s-Takt beginnt mit Minute 3 (Partiezeit 180 s) | läuft immer |
| F6 | Holz am Reinkarnationsplatz: wohin genau? | Als Bodenstapel neben dem Platz (`WoodPileManager.deposit`, Stapel zu 5, weitere daneben). Steht eine eigene Holzstation in 6 m mit Platz, kommt es dort hinein. | immer Bodenstapel |
| F7 | Halbe Wiederbelebung der Fuchsmagierin: auch die Einebnung? | **Nur der Zähler** (10 s); die Einebnung des Platzes beginnt wie bisher `REINCARNATION_LEVEL_DURATION` vor Ablauf | — |
| F8 | Andere Modi (Überleben, Startmission, Debug, Stresstest) | **Neutrale Schamanin ohne Boni** (`&"classic"`, intern), damit die Überleben-Balance unverändert bleibt; nicht im Menü wählbar | Überleben bekommt dieselbe Wahl |
| F9 | Bauen KIs ohne Fuchsmagierin die Ritualkammer? | **Nein**, wie bisher | alle KIs nutzen sie ein wenig |
| F11 | Heilung der Lamia: wer bekommt sie? | **Entschieden 2026-12-11: +3 HP/s** für **alle Fußeinheiten ihres Stammes**, nur außerhalb des Kampfes (nach `REGEN_DELAY` 8 s, 5 → 8 HP/s; ein Brave ist 7,5 statt 12 s nach der Pause wieder heil); Golems und Fahrzeuge haben eigene Heilung und bleiben unverändert | (verworfen: +2 HP/s; Heilaura um die Lamia) |
| F12 | Bekommt die Lamia noch etwas dazu? | **Entschieden 2026-12-11: Bekehrschutz** zusätzlich zu Tempeln und Heilung: feindliche Prediger brauchen an Einheiten ihres Stammes 1,5-mal so lang (4–9 s → 6–13,5 s). Gilt für den ganzen Stamm, auch während sie tot ist (F10). Passt zum Glauben, ist ein einzelner Faktor beim Bekehren und bremst die bekannte Prediger-Dominanz (Balance-Labor 10i), statt sie zu verstärken. | (verworfen: eigene Prediger bekehren 25 % schneller) |
| F10 | Gelten die Stammesboni nur, solange die Schamanin lebt? | **Nein, immer** (Ausbildungszeiten, Werkstatttempo, Försterei, Ritualkammer, Heilung und Bekehrschutz der Lamia sind Eigenschaften ihres Stammes); nur Holz der Harpie und Mana der Fuchsmagierin hängen an ihrem Leben | alles nur, solange sie lebt |

## Umsetzung

### Schritt 1 — Daten: Schamaninnen-Art pro Stamm ✅ (2026-12-11, ohne Balance-Werte und Regel-Abfragen)

- `balance.gd`, neuer Abschnitt `SCHAMANINNEN (10n)`: alle Werte oben als Konstanten,
  z. B. `WEREWOLF_EXTRA_HP 60`, `WEREWOLF_REGEN 3.0`, `WEREWOLF_SPEED_MULT 1.15` (bis 2026-12-15 1.1),
  `WEREWOLF_MELEE_STRENGTH 4.0`, `WEREWOLF_WARRIOR_TRAINING_TIME 1.0`,
  `WEREWOLF_FORESTER_WORK_MULT 2.0`, `HARPY_WORKSHOP_WORK_MULT 2.0`, `HARPY_TECHNICIAN_TRAINING_TIME 3.5`,
  `HARPY_WOOD_START 180.0`, `HARPY_WOOD_INTERVAL 30.0`, `HARPY_WOOD_AMOUNT 2`,
  `FOX_MAGE_MANA_RATE 1.5`, `FOX_MAGE_RITUAL_TRAINING_TIME 0.5`, `FOX_MAGE_RESPAWN_TIME 10.0`,
  `LAMIA_TEMPLE_TRAINING_TIME 2.0`, `LAMIA_FIREWARRIOR_TRAINING_TIME 1.5`, `LAMIA_REGEN_BONUS 3.0`,
  `LAMIA_CONVERT_RESIST_MULT 1.5`.
- Lamia nachrüsten: `ShamanKind.LAMIA = &"lamia"` in `SELECTABLE`, Anzeigename „Lamia“, Tooltip;
  Sprite-Slot `shaman_lamia` in `UnitRenderer.KINDS` (fällt auf die klassische zurück). Das Menü
  und `resolve_ids` nehmen die vierte ohne weitere Änderung; bei drei KIs bleiben alle verschieden.
- Neue Klasse `scripts/core/shaman_kind.gd` (`class_name ShamanKind`, statisch, Muster
  `AIPersonality.from_id`/`resolve_ids`): Kennungen `&"werewolf"`, `&"harpy"`, `&"fox_mage"`,
  `&"classic"`, `&"random"`; Anzeigenamen, Kurztext für Tooltip und Handbuch,
  `resolve(choice, rng)`.
- `Tribe.shaman_kind: StringName = &"classic"` und kleine Abfragen für die Spielregeln:
  `warrior_training_time()`, `technician_training_time()`, `ritual_training_time()`,
  `workshop_work_mult()`, `forester_work_mult()`, `temple_training_time()`,
  `firewarrior_training_time()`, `regen_rate()`, `convert_time_mult()`,
  `shaman_respawn_time()`, `shaman_kill_bonus_allowed()`. So bleibt die
  Regel in den Gebäuden ein einzelner Aufruf statt verstreuter `if`-Ketten.
- `MatchConfig`: `shaman_choices: Array[StringName]` (Index 0 = Spieler, 1..3 = KIs), in
  `to_dict`/`from_dict`. `Main` löst Zufall mit dem Partie-RNG auf (Muster der
  Persönlichkeiten, `main.gd:459–474`) und setzt `tribe.shaman_kind`, bevor die Schamanin
  erscheint.
- Spielstand: `shaman_kind` je Stamm in `game_snapshot.gd`; fehlt er (alte Stände), gilt
  `&"classic"`. Das Lebensmaximum der Einheiten wird schon gespeichert.
- Direktstart: `-- skirmish=3 shamans=werewolf,harpy,fox_mage,random` (Stammreihenfolge, Spieler zuerst).

### Schritt 2 — Menü (`main_menu.gd`) ✅ (2026-12-11)

- Jede KI-Zeile bekommt einen zweiten `OptionButton` „Schamanin“ (Zufall, Werwölfin, Harpie,
  Fuchsmagierin) neben „Wesen“ (F1). Dazu eine Spielerzeile „Deine Schamanin“ (F2).
- Tooltip je Eintrag mit den Boni aus `ShamanKind`.
- `_start_skirmish` gibt beide Listen an `MatchConfig.skirmish(...)` weiter.

### Schritt 3 — Werwölfin ✅ (2026-12-11 nachts)

- `Tribe.add_unit` ruft für die Schamanin `on_joined_tribe(tribe)` (Hook auf `Unit`), sie setzt
  `Shaman.apply_kind(kind)`: Lebensobergrenze 300 (volles Leben bleibt voll, verletztes bleibt,
  wie es ist) und Tempo 4,4 über `Unit.set_walk_speed`. Das schreibt auch die Kopie im
  Bewegungs-Kernel (`UnitManager.soa_speed`), die beim Anmelden VOR der Stammeszuordnung
  angelegt wird. Läuft bei jeder Wiederbelebung und beim Laden; der Spielstand setzt das
  aktuelle Leben danach.
- `Shaman.melee_strength()` fragt live den Stamm: 4,0 bei der Werwölfin.
- Heilung: `Shaman._tick_regen` ruft `super` und heilt danach mit eigenem Bruchteil-Zähler
  `tribe.shaman_always_regen()` (3 HP/s), auch im Kampf. Verletzt verweigert sie jeden
  Kernel-Hold (`Shaman._has_pending_buff_work`), sonst würde sie gehalten nicht heilen.
- Kaserne und Försterei: Einträge in `SHAMAN_BUILDING_SPEED`; die Försterei multipliziert ihre
  Arbeiter-Sekunden mit `work_speed()`. Das Mana läuft weiter je Arbeiter und Sekunde, ein Baum
  kostet also die Hälfte. Der Weg des Försters zum Pflanzplatz wird nicht schneller, der
  Holznachschub steigt also etwas weniger als aufs Doppelte.

### Schritt 4 — Harpie ✅ (2026-12-11 nachts)

- Werkstatt, Feuerrammenwerkstatt und Werft (F4) sowie Ausbildungshalle: Faktor 2 in
  `SHAMAN_BUILDING_SPEED`. `Workshop._tick_active` rechnet `work_done += inside * delta *
  work_speed()`, `TrainingBuilding._tick_active` `_train_timer -= delta * work_speed()`. Die
  Fortschrittsanzeigen rechnen aus `work_done` bzw. dem Timer-Anteil und stimmen von selbst;
  die gespeicherten Timer bleiben unverändert gültig.
- Holz: im Tick des Reinkarnationsplatzes (`ReincarnationSite._tick_harpy_wood`), weil der
  Platz Stamm und Ort kennt; ohne Platz gibt es kein Holz. Der Platz hat eine eigene Uhr
  (`age`, ab Partiebeginn, Gebäude lesen `GameState` nicht); ab `HARPY_WOOD_START` 180 s fällt
  alle `HARPY_WOOD_INTERVAL` 30 s `HARPY_WOOD_AMOUNT` 2 Holz als Bodenstapel am Lieferpunkt
  (`_refund_wood`), genau bei 3:00, 3:30 … Der Zähler `wood_timer` läuft nur, solange sie
  lebt (F5). `age` und `wood_timer` stehen im Spielstand (`site`-Liste, ältere Stände laden
  ohne). Abweichung von F6: immer Bodenstapel, keine Holzstation.

### Schritt 5 — Fuchsmagierin ✅ (2026-12-11 nachts)

- `Tribe.mana_rate()` + `shaman_mana_rate()` (1,5, solange `shaman_alive()`). Das zählt brutto, erhöht also auch den
  Golem-Unterhalt (8 % des Brutto-Einkommens) um 0,12/s, was vertretbar ist.
- Ritualkammer: Faktor 2 in `SHAMAN_BUILDING_SPEED` (0,5 s). Das Mana läuft unverändert nach
  Zeit (1,2/s), ein Opfer kostet damit 0,6 statt 1,2 Mana.
- Tod: `_grant_kill_bonus` zahlt nichts aus, wenn `not tribe.shaman_kill_bonus_allowed()` (F3).
- Wiederbelebung: `ReincarnationSite` setzt `respawn_timer` aus `tribe.shaman_respawn_time()`
  (`FOX_MAGE_RESPAWN_TIME` 10 s) statt aus der Konstante `RESPAWN_TIME`; die Einebnung bleibt
  zeitlich am Ende (F7). Die Anzeige „Wiederbelebung in …“ liest `respawn_remaining()` und
  stimmt damit von selbst.

### Schritt 5b — Lamia ✅ (2026-12-11 nachts)

- Tempel und Feuertempel: Einträge `&"temple": 2.0` und `&"firewarrior_camp": 2.0` in
  `SHAMAN_BUILDING_SPEED`, sonst nichts. Mana bleibt 0,6/s, Prediger und Feuerkrieger kosten also
  die Hälfte.
- Heilung (F11): `Unit._tick_regen` nimmt `_out_of_combat_regen_rate()` = `REGEN_RATE` +
  `tribe.regen_bonus()` für Einheiten mit `counts_population`. Abweichung vom Plan: live
  gefragt statt beim Zuordnen gespeichert; das trifft nur verletzte Einheiten nach der
  Kampfpause, der Leerlauf-Pfad bleibt frei, und nach einer Bekehrung stimmt es von selbst.
  Golems und Fahrzeuge zählen nicht zur Bevölkerung und bekommen nichts.
- Bekehrschutz (F12): `Unit.begin_conversion` multipliziert die übergebene Dauer mit
  `tribe.convert_time_mult()` des Ziels (1,5). Alle Bekehrwege (Prediger zu Fuß, auf dem
  Wachturm, auf dem Luftschiff) laufen dort durch; der Zufall wird nicht neu gewürfelt.

### Schritt 6 — KI ✅ (2026-12-12)

**Umgesetzt** wie unten geplant, mit diesen Abweichungen und Details (Spec §7 „Schamaninnen-Schicht“):
`AIController.apply_personality` legt die Schicht beim Start, nach `setup` und beim Laden; gespeichert
wird weiter nur das Wesen. Durchsatz über `counts["camp_speeds"]`. Werwölfin `extra_foresters` 1 statt
eines kleineren `AI_BRAVES_PER_FORESTER`. Harpie `early_vehicles` (eigener Schalter, `early_workshops`
des Verteidigers bleibt) und `extra_shops` 1; keine eigene Holzstation am Platz, die Braves holen den
Stapel über die vorhandene Stapelsuche (im Spiel nicht eigens gemessen). Fuchsmagierin: Kammer-Sprosse
nach dem Tempel, blockiert nicht, solange sie gesperrt ist; Opfertakt nach dem Ausbilden mit der reinen
Regel `AIState.ritual_batch` — während einer Sammelphase (TRAIN) nur bei vollem Wohnraum statt nie.
`ritual_feeds_golems` muss die KI nicht schalten: der Stammesschalter steht ab Werk auf Golemin, ohne
lebende Golemin zahlt die Kammer von selbst Mana. Lamia `early_temple`, je +0,1 Prediger und
Feuerkrieger zulasten der Krieger.
Tests `tests/test_ai_shamans.gd`. Messung `diag_ai_match.gd -- shamans=…` (Insel, Ökonomen, Seed
4242): Platz 0 verliert dort auch klassisch (Startposition); Fuchsmagierin auf Platz 1 gewinnt, zwei
Kammern, 24 Opfer bis 600 s, 594 Anhänger (klassisch 797); Harpie auf Platz 0 hält länger (86 statt
15 Anhänger bei 300 s), Werkstatt und Halle früh. Die Zwölfer-Matrix steht noch aus.


**Grundsatz:** Erst entsteht das Wesen (`AIPersonality.from_id`), dann legt
`AIPersonality.apply_shaman(kind)` die Schamaninnen-Schicht darüber. Die Schicht ändert nur
Werte, die es schon gibt, oder setzt neue Schalter. Die drei Wesen bleiben unterscheidbar.

- **Durchsatz:** `ai_state.gd:430–441` rechnet die nötige Zahl Kasernen aus den
  Ausbildungszeiten. Dort die Zeit des Stammes verwenden, sonst baut die Werwölfin-KI doppelt
  so viele Kasernen wie nötig.
- **Werwölfin:** `share_warrior` etwas höher (z. B. +0,1 zulasten der Feuerkrieger), weil
  Krieger jetzt halb so viel Mana kosten; `AI_BRAVES_PER_FORESTER` für sie kleiner (eine
  Försterei mehr), weil jede doppelt so viel liefert. Sie zieht schon heute mit jeder Welle mit
  (`_tick_attack`); dabei bleibt es.
- **Harpie:** neuer Schalter `early_workshops`: Ausbildungshalle, erste Werkstatt und erste
  Werft direkt nach dem ersten Tempel statt erst ab `AI_FIRST_SHOPS_POP`; Ziel für Werkstätten
  und Werften etwas höher (`_may_add_shop`). Ihre Fahrzeuge sind doppelt so schnell fertig,
  also braucht sie mehr Techniker als Besatzung. Das Holz am Reinkarnationsplatz holen die
  Braves ab, wenn es dort liegt. Im Test prüfen, ob die vorhandene Stapelsuche das schon
  erledigt; sonst eine Holzstation am Platz bauen (Muster Hüttenregal, 1 Holz).
- **Fuchsmagierin (neu, größter Teil):**
  - Bauleiter: Ritualkammer als Sprosse nach dem Tempel (`next_building_kind`), höchstens
    eine, zweite ab großer Bevölkerung.
  - Opfern: neuer Takt `_tick_ritual(cache)`. Er schickt Braves aus dem Überschuss in die
    Kammer, also das, was über `min_economy_braves` hinausgeht. Vorrang hat das, wenn der
    Wohnraum voll ist: Dann wachsen die Hütten nach, und das Opfer ist fast umsonst. Er
    opfert nie, solange eine ernste Bedrohung besteht oder eine Angriffswelle gesammelt
    wird, und höchstens N Braves gleichzeitig in der Schlange.
  - `ritual_feeds_golems`: an, solange eine eigene Golemin lebt (wächst durch Kills),
    sonst läuft der vorhandene Mana-Rückfall.
  - Zauber: `spell_goals` mit `golem` und `demon_golem` vorn. Das Sparziel bleibt durch
    `AI_SPELL_GOAL_TIME_BUDGET` begrenzt.
- **Lamia:** Tempel und Feuertempel als frühe Sprossen; `share_preacher` und
  `share_firewarrior` höher zulasten der Krieger. Die Durchsatzrechnung (`ai_state.gd:430–441`)
  nimmt auch hier die Zeiten des Stammes.
- **Test-Messung:** `tests/diag_ai_match.gd` um die Schamanin je Slot erweitern
  (Argument wie im Direktstart) und die zwölf Kombinationen Wesen × Schamanin auf derselben
  Karte laufen lassen: Bevölkerung, Mana, Fahrzeuge, Golem-Kills, Opfer nach 300/600/900 s.

### Schritt 7 — Darstellung (Aussehen ✅ 2026-12-11 abends; Handbuch ✅ 2026-12-12 mit Bildern, Abschnitt „Schamaninnen im Skirmish“ und Gebäudehinweisen)

- `Unit.sprite_kind()` (Standard `unit_kind()`), Schamanin liefert `&"shaman_werewolf"` usw.
  **`unit_kind()` bleibt `&"shaman"`**, weil die Spiellogik darauf prüft. Der Renderer fällt
  auf `&"shaman"` zurück, solange es kein eigenes Sprite gibt. Asset-Slots in
  `assets/README.md` eintragen.
- Handbuch: Eintrag je Schamanin; die Gebäudetexte (Kaserne, Ausbildungshalle, Werft,
  Ritualkammer) nennen die Abweichung.
- Seitenleiste / Auswahl: Name der Schamanin statt nur „Schamanin“; Tooltip mit den Boni.
- Partie-Ende-Statistik: Schamanin je Stamm anzeigen.

### Schritt 8 — Tests (`tests/test_shaman_kinds.gd`, dazu bestehende ergänzen)

- Auflösung von Zufall und `ShamanKind.resolve` deterministisch mit festem Seed.
- Werwölfin: 300 Leben nach Erscheinen und nach Wiederbelebung, 4,6 m/s, Schaden ×4,
  +3 HP/s im Kampf, Kaserne 1 s, Försterei 15 Arbeiter-Sekunden je Baum.
- Lamia: Tempel 2 s, Feuertempel 1,5 s, Heilung 8 HP/s nur außerhalb des Kampfes, Golem und
  Fahrzeug unverändert, Bekehrdauer gegen ihren Stamm ×1,5.
- Harpie: Werkstatt und Werft halbe Bauzeit, Halle 3,5 s, kein Holz vor 180 s, danach 2 Holz
  je 30 s am Platz, keins während sie tot ist, Takt über Speichern/Laden erhalten.
- Fuchsmagierin: Mana-Rate +1,5 nur lebend, Kammer 0,5 s und 0,6 Mana je Opfer, kein
  Kill-Bonus, Wiederbelebung nach 10 s.
- Klassisch: alles wie vor 10n (Regressionsschutz für Überleben).
- KI: `test_ai_personality.gd` um `apply_shaman` ergänzen; Bauleiter liefert die
  Ritualkammer nur mit Fuchsmagierin; der Opfertakt hält die Wirtschafts-Braves.
- Spielstand-Rundlauf mit gemischten Schamaninnen
  (`-- skirmish=3 shamans=… save-roundtrip=240 roundtrip-run=120`).

### Schritt 9 — Verifikation und Doku

- Ladecheck, Testsuite, Rundlauf, KI-Matrix aus Schritt 6.
- `docs/game_spec.md`: neuer Abschnitt in §4 (Schamaninnen) und §7 (KI), mit Datum und
  Bezeichnern. `docs/game_mechanics.md`: Tabelle der Boni. `plans/PROGRESS.md` ergänzen.
- Ausstehende Nutzerprüfung: Menü, Spielgefühl der vier, KI-Verhalten im Spiel.

## Risiken

- **Werte im `_init` gelesen:** Gebäude und Schamanin kennen dort ihren Stamm noch nicht.
  Alles Stammesabhängige erst beim Zuordnen bzw. beim Start einer Ausbildung lesen.
- **SoA-Hold** schluckt die Dauerheilung der Werwölfin, wenn sie gehalten wird; bei der
  stammweiten Heilung der Lamia prüfen, ob gehaltene verletzte Einheiten heute heilen.
- **Prediger-Masse der Lamia:** halbe Tempelzeit heißt halbes Mana je Prediger. Das Labor hat
  Prediger schon einmal als dominant gemessen; deshalb der Schutz in F12 statt schnellerem
  Bekehren. Mit der KI-Matrix gegenprüfen.
- **KI-Opfern** kann die Wirtschaft aushungern. Die Untergrenze `min_economy_braves` und der
  Bedrohungsschutz sind Pflicht; mit der KI-Matrix messen.
- **Determinismus:** Die Auflösung von Zufall nutzt den Partie-RNG, nicht `randf()`.
- **Balance:** Die Fuchsmagierin-KI hängt an der Ritualkammer-Logik; ohne die ist sie
  deutlich schwächer. Die Harpie ist nur stark, wenn die KI wirklich Fahrzeuge baut. Das
  Mana +1,5/s der Fuchsmagierin wiegt früh viel (bei 20 Anhängern etwa +70 %), spät wenig
  (bei 500 etwa +7 %); die halbe Wiederbelebung gleicht das spät aus.

## Definition of Done

- Im Skirmish-Menü sind für Spieler und jede KI Schamanin und Wesen wählbar, auch Zufall;
  die Wahl ist im Spiel sichtbar und wird gespeichert.
- Alle Boni wirken wie in der Tabelle, Überleben und andere Modi sind unverändert.
- Die KI baut und nutzt mit der Fuchsmagierin die Ritualkammer und setzt mit der Harpie
  sichtbar auf Werkstätten, Fahrzeuge und Techniker.
- Ladecheck sauber, Testsuite grün, Spielstand-Rundlauf identisch, KI-Matrix in PROGRESS.md.

## Nachtrag 2026-12-12: keine Schamanin ohne Typ

Nutzervorgabe: Jede Schamanin ist eine der vier, ohne Festlegung zufällig, in allen Modi (`Main._assign_shamans`,
`MatchConfig.has_shaman`). `ShamanKind.CLASSIC` heißt nur noch „keine Schamanin“ (Überleben-Wellen,
Golem-Überleben); ihr Sprite bleibt der Rückfall. Details in `docs/game_spec.md` §7 „Schamaninnen“.

## Nachtrag 2026-12-15: Werwölfin schneller, Overdrive für die Fuchsmagierin

Nutzervorgabe: Die Werwölfin läuft 15 % statt 10 % schneller (`WEREWOLF_SPEED_MULT` 1.15, 4,6 m/s). Der
Golem-Overdrive ist kein Schalter in den Optionen mehr, sondern gilt für die Golems eines Stammes mit
Fuchsmagierin (`Tribe.golem_overdrive`). Den Zusatzzoom der Kamera gibt es nur, solange eine Golemin im
Overdrive größer als 80 m ist (`Main._tick_overdrive_zoom`). Details in `docs/game_spec.md` §4
„Golem-Overdrive“.

## Nachtrag 2026-12-16: Konzept Drachenmaid und Feenkönigin (nur Konzept, nichts umgesetzt)

Nutzervorgabe 2026-12-15: Die Boni der beiden Platzhalter-Schamaninnen nur festhalten, **nichts davon
umsetzen**. Beide haben noch keine Gaben (`docs/game_spec.md` §7). Stand 2026-12-19: beide haben eigene
Sprites und sind im Skirmish wählbar; der Zufall nimmt sie nicht (`ShamanKind.WITH_BOONS`). Die Bewertung von Aufwand und Sinn stammt aus derselben Besprechung.

**Drachenmaid**
- **Feuerrammen-Angriff:** Sie greift mit einem Flammenstoß wie die Feuerramme an, als Ersatz für ihren
  Nahkampf, mit festem Abklingen. Hoher Aufwand: eigener Angriffspfad, Optik und Balance gegen Gebäude.
- **Immun gegen Feuer:** Brandschaden auf 0 und keine Feuerpanik. Offen ist, was alles als Feuer gilt:
  Lavakontakt, Feuerball, Feuersturm, Vulkan.
- **Hausausbauten 1 Holz billiger:** `HUT_UPGRADE_WOOD_COST` − 1 für ihren Stamm. Kleiner Aufwand; seit der
  neuen Bauzeit (2026-12-15) spart das auch 2 Arbeitersekunden je Ausbau.

**Feenkönigin**
- **+1 Reichweite für Zauber:** Vorschlag +2 m oder +20 %, weil Zauberreichweiten in Metern zählen und
  kein Zauber unter 9 m liegen darf.
- **Bautempo aller Gebäude +50 %:** Vorschlag nur auf den Holzanteil der Bauzeit (`BUILD_WORK_PER_WOOD`),
  der Abschluss `BUILD_FINISH_TIME` bleibt. Offen: nur Neubau und Ausbau oder auch die Produktion der
  Gebäude (dann Überschneidung mit der Harpie).
- Neben den anderen Schamaninnen fehlt ihr vermutlich eine dritte Gabe.


## Nachtrag 2026-12-21: Gaben von Drachenmaid und Feenkönigin (umgesetzt)

Nutzervorgabe 2026-12-21, ersetzt das Konzept vom 2026-12-16. Einzelheiten und Bezeichner in
`docs/game_spec.md` §7 „Gaben von Drachenmaid und Feenkönigin“, Werte in `docs/game_mechanics.md`.

- Beide 1,1-mal so groß (`SHAMAN_KIND_SIZE_MULT`, `Unit.render_scale_for`), beide in `ShamanKind.WITH_BOONS`
  (der Zufall wählt unter allen sechs).
- **Feenkönigin:** Bewegung von Harpie und Lamia zusammen, ohne Einsinken und ohne Fluganimation; Tierfarm ×2;
  Hüttenausbau 1 Holz billiger; Neubauten ohne 4-s-Abschluss.
- **Drachenmaid:** Feueratem statt aller Angriffe (Flammenstoß der Feuerramme mit vier Leuten, gemeinsame
  Logik `FlameBurst`), verschont eigene Leute und Gebäude; dauerhafter Feuerschutz (Brand ≤ 5 Leben/s);
  Sägewerk ×2; Reparatur von Dampfpanzer und Bolzenwerfer Ausf. B 10 statt 5 Leben/s.
- Keine eigene KI-Schicht (erst Wirkung messen). Tests: `test_shaman_fairy_dragon.gd`, Ergänzungen in
  `test_shaman_movement.gd`, `test_build_time.gd`, `test_steam_tank.gd`, `test_shaman_kinds.gd`.

## Nachtrag 2026-12-22: Gaben von Lamia, Werwölfin und Fuchsmagierin geändert

Nutzervorgabe; Einzelheiten in `docs/game_spec.md` §4. Ersetzt F3, F11 und F12 oben.

- **Lamia:** alle Mitglieder des Stammes samt ihr selbst heilen immer 1 Leben/s, auch im Kampf (außerhalb 6; zunächst 2 bzw. 7);
  der Bekehrschutz entfällt.
- **Werwölfin:** je Kill 20 Leben (10 sofort, 10 über 5 s) statt der Dauerheilung; +20 % statt +15 % Tempo.
- **Fuchsmagierin:** ihr Tod bringt dem Gegner wieder den Kill-Bonus.
- **Harpie:** auch die Dampfmaschinenhalle arbeitet doppelt so schnell.
- **Feenkönigin:** Hüttenausbau 2 statt 1 Holz billiger (2 statt 4 Holz).
- **Drachenmaid:** die Flammen ihres Atems sind in der Welt zu sehen (`FlameJet`).
