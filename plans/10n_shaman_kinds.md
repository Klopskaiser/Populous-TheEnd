# 10n – Drei Schamaninnen zur Wahl (Plan, 2026-12-11)

> Architektur-Entscheidungen und Verifikations-Befehle: siehe [00_overview.md](00_overview.md).
> Vorgänger: [06_shaman_spells.md](06_shaman_spells.md) (Schamanin, Reinkarnation),
> [07_ai_win_conditions.md](07_ai_win_conditions.md) (Skirmish-Setup), KI-Persönlichkeiten
> (2026-11-22, `scripts/ai/ai_personality.gd`).

## Ziel (Nutzervorgabe 2026-12-11)

Zu Beginn eines **Skirmish** wählt jeder Stamm eine von drei Schamaninnen. Sie unterscheiden
sich in Boni für sich selbst und für ihren Stamm. Für jede KI stellt der Spieler zwei Dinge
ein, **Wesen** (die bisherige Persönlichkeit) und **Schamanin**, beides auch als **Zufall**.
Die KI sucht sich ihre Schamanin also nicht selbst aus. Sie weiß aber, welche sie hat, und
plant entsprechend um: Bei der Werwölfin ändert sich am wenigsten, bei Harpie und
Fuchsmagierin legt sie mehr Gewicht auf deren Stärken. Die Sprites kommen später, bis dahin
zeigen alle drei das heutige Schamaninnen-Sprite.

### Die Boni

| | Werwölfin (`&"werewolf"`) | Harpie (`&"harpy"`) | Fuchsmagierin (`&"fox_mage"`) |
|---|---|---|---|
| Selbst | **+60 Leben** (240 → 300); **+3 HP/s Heilung immer**, auch im Kampf, zusätzlich zur normalen Heilung außerhalb des Kampfes (5 HP/s nach 8 s); **+10 % Tempo** (4,0 → 4,4 m/s); **doppelte Nahkampfstärke** (×2,0 → ×4,0) | — | Stirbt sie, **verliert der Stamm kein Mana** (Auslegung siehe F3) |
| Stamm | **Krieger doppelt so schnell ausgebildet** (Kaserne 2 → 1 s) | **1 Holz alle 30 s am Reinkarnationsplatz**; **Techniker in 4 s** (Ausbildungshalle 7 → 4 s); **Besatzung von Fahrzeugen +30 % Leben**; **Luftschiffe kosten die Hälfte Holz** (7 → siehe F4) | **+1,5 Mana/s, solange sie lebt**; Ritualkammer **ohne Mana** und **0,5 s** pro Opfer (statt 1 s) |
| KI-Schwerpunkt | kaum Änderung: etwas mehr Krieger, Schamanin führt die Welle | Ausbildungshalle und Werft früher, mehr Luftschiffe, mehr Besatzung | **baut und füttert die Ritualkammer**, Golemzauber als erstes Sparziel |

## Festlegungen (offen, Vorschlag zuerst)

| # | Frage | Vorschlag | Alternative |
|---|---|---|---|
| F1 | Wie heißt die Einstellung „Persönlichkeit“ im Menü? | **„Wesen“** (nur die Beschriftung; Code, Spielstand und Direktstart-Argumente behalten `personality`) | Beschriftung bleibt „KI-Persönlichkeit“ |
| F2 | Wählt auch der **Spieler** eine Schamanin? | **Ja**, eigene Zeile „Deine Schamanin“, auch mit Zufall | nur die KIs |
| F3 | „Fuchsmagierin verliert kein Mana, wenn sie getötet wird“: Heute verliert der Stamm beim Tod seiner Schamanin **gar kein** Mana, nur der Töter bekommt einmalig 10 % der Minutenproduktion des Opfers (`Shaman._grant_kill_bonus`). | Ihr Tod bringt dem **Gegner keinen Mana-Bonus** | zusätzlich: Ladungen laden weiter, während sie tot ist (tun sie heute ohnehin schon, bitte bestätigen) |
| F4 | Luftschiff halbes Holz: 7 / 2 = 3,5 | **4 Holz** (aufgerundet); die Bauzeit bleibt bei 80 Arbeiter-Sekunden | 3 Holz; oder Bauzeit mit halbieren (40 Arbeiter-Sekunden) |
| F5 | Holz der Harpie, während sie tot ist (20 s)? | **Nur solange sie lebt**, wie das Mana der Fuchsmagierin | läuft immer |
| F6 | Holz am Reinkarnationsplatz: wohin genau? | Als Bodenstapel neben dem Platz (`WoodPileManager.deposit`, Stapel zu 5, weitere daneben). Steht eine eigene Holzstation in 6 m mit Platz, kommt es dort hinein. | immer Bodenstapel |
| F7 | +30 % Leben der Besatzung: wie umsetzen? | **Lebensobergrenze beim Einsteigen ×1,3, beim Aussteigen zurück**, jeweils mit gleichem Anteil am aktuellen Leben (ein Brave mit 60/60 hat an Bord 78/78, steigt er mit 39/78 aus, hat er 30/60). Die Sterne bei schweren Verletzungen bleiben richtig. | Schaden an Bord ×1/1,3 (einfacher, aber Rundungsfehler bei kleinem Schaden und die Anzeige stimmt nicht) |
| F8 | Andere Modi (Überleben, Startmission, Debug, Stresstest) | **Neutrale Schamanin ohne Boni** (`&"classic"`, intern), damit die Überleben-Balance unverändert bleibt; nicht im Menü wählbar | Überleben bekommt dieselbe Wahl |
| F9 | Bauen KIs ohne Fuchsmagierin die Ritualkammer? | **Nein**, wie bisher | alle KIs nutzen sie ein wenig |
| F10 | Gilt der Ritualbonus der Fuchsmagierin solange sie lebt oder immer? | **Immer** (es ist eine Eigenschaft ihres Stammes); nur das Mana +1,5/s hängt an ihrem Leben | beides nur, solange sie lebt |

## Umsetzung

### Schritt 1 — Daten: Schamaninnen-Art pro Stamm

- `balance.gd`, neuer Abschnitt `SCHAMANINNEN (10n)`: alle Werte oben als Konstanten,
  z. B. `WEREWOLF_EXTRA_HP 60`, `WEREWOLF_REGEN 3.0`, `WEREWOLF_SPEED_MULT 1.1`,
  `WEREWOLF_MELEE_STRENGTH 4.0`, `WEREWOLF_WARRIOR_TRAINING_TIME 1.0`,
  `HARPY_WOOD_INTERVAL 30.0`, `HARPY_TECHNICIAN_TRAINING_TIME 4.0`, `HARPY_CREW_HP_MULT 1.3`,
  `HARPY_AIRSHIP_WOOD 4`, `FOX_MAGE_MANA_RATE 1.5`, `FOX_MAGE_RITUAL_TRAINING_TIME 0.5`.
- Neue Klasse `scripts/core/shaman_kind.gd` (`class_name ShamanKind`, statisch, Muster
  `AIPersonality.from_id`/`resolve_ids`): Kennungen `&"werewolf"`, `&"harpy"`, `&"fox_mage"`,
  `&"classic"`, `&"random"`; Anzeigenamen, Kurztext für Tooltip und Handbuch,
  `resolve(choice, rng)`.
- `Tribe.shaman_kind: StringName = &"classic"` und kleine Abfragen für die Spielregeln:
  `warrior_training_time()`, `technician_training_time()`, `ritual_training_time()`,
  `ritual_costs_mana()`, `airship_wood()`, `crew_hp_mult()`. So bleibt die Regel in den
  Gebäuden und Fahrzeugen ein einzelner Aufruf statt verstreuter `if`-Ketten.
- `MatchConfig`: `shaman_choices: Array[StringName]` (Index 0 = Spieler, 1..3 = KIs), in
  `to_dict`/`from_dict`. `Main` löst Zufall mit dem Partie-RNG auf (Muster der
  Persönlichkeiten, `main.gd:459–474`) und setzt `tribe.shaman_kind`, bevor die Schamanin
  erscheint.
- Spielstand: `shaman_kind` je Stamm in `game_snapshot.gd`; fehlt er (alte Stände), gilt
  `&"classic"`. Das Lebensmaximum der Einheiten wird schon gespeichert.
- Direktstart: `-- skirmish=3 shamans=harpy,fox_mage,werewolf player_shaman=werewolf`.

### Schritt 2 — Menü (`main_menu.gd`)

- Jede KI-Zeile bekommt einen zweiten `OptionButton` „Schamanin“ (Zufall, Werwölfin, Harpie,
  Fuchsmagierin) neben „Wesen“ (F1). Dazu eine Spielerzeile „Deine Schamanin“ (F2).
- Tooltip je Eintrag mit den Boni aus `ShamanKind`.
- `_start_skirmish` gibt beide Listen an `MatchConfig.skirmish(...)` weiter.

### Schritt 3 — Werwölfin

- `Shaman.apply_kind(kind)`: wird aufgerufen, sobald die Schamanin ihrem Stamm zugeordnet ist
  (`Tribe`, `tribe.gd:555`), also auch nach jeder Wiederbelebung. Setzt `max_health`,
  `health` (beim Erscheinen voll) und `speed`.
- `melee_strength()` liefert 4,0 bei der Werwölfin.
- Heilung: `_tick_regen` überschreiben, erst `super`, dann eigener Bruchteil-Zähler mit
  3 HP/s, ohne Kampfpause. **Vorsicht SoA-Hold:** Eine verletzte Werwölfin muss den Hold
  verweigern wie Einheiten mit Buff-Arbeit (siehe CLAUDE.md §4), sonst heilt sie gehalten
  nicht.
- Kaserne: Ausbildungszeit aus `tribe.warrior_training_time()` (beim Start jeder Ausbildung
  gelesen, nicht im `_init`, weil der Stamm dort noch fehlt). Das Mana pro Sekunde bleibt
  0,6, ein Krieger kostet also nur noch die Hälfte. Die Ritualkammer rechnet weiter mit der
  Konstante `WARRIOR_CAMP_TRAINING_TIME`.

### Schritt 4 — Harpie

- Holz: Timer im Tribe-Tick (nur solange sie lebt, F5), alle 30 s 1 Holz am eigenen
  Reinkarnationsplatz (F6). Ohne Platz (zerstört) gibt es kein Holz.
- Ausbildungshalle: Zeit aus `tribe.technician_training_time()` (4 s).
- Luftschiff: `Workshop`-Holzkosten (`workshop.gd:150`) und `Airship.build_wood()`
  (`airship.gd:146`) aus `tribe.airship_wood()`. Dadurch sinken auch der Holzanteil, den der
  Genesisgolem beim Zerstören bekommt (4 → 2), und die Reparaturkosten.
- Besatzung +30 % (F7): beim Ein- und Aussteigen in `CrewedVehicle` (alle vier Fahrzeuge
  inkl. Deck-Besatzung des Luftschiffs). Prüfen, dass jeder Weg von Bord (Abstieg, Wrack,
  Absturz, Bekehrung, Tod des Fahrzeugs, Spielstand laden) zurückrechnet. Der Spielstand
  speichert `max_health` schon; der Zustand „an Bord“ muss dazu passen.

### Schritt 5 — Fuchsmagierin

- `Tribe.mana_rate()` + 1,5, solange `shaman` lebt. Das zählt brutto, erhöht also auch den
  Golem-Unterhalt (8 % des Brutto-Einkommens) um 0,12/s, was vertretbar ist.
- `RitualChamber.training_mana_rate()` gibt 0 zurück, wenn `not tribe.ritual_costs_mana()`;
  `training_time` aus `tribe.ritual_training_time()` (0,5 s).
- Tod: `_grant_kill_bonus` zahlt bei der Fuchsmagierin nichts aus (F3).

### Schritt 6 — KI

**Grundsatz:** Erst entsteht das Wesen (`AIPersonality.from_id`), dann legt
`AIPersonality.apply_shaman(kind)` die Schamaninnen-Schicht darüber. Die Schicht ändert nur
Werte, die es schon gibt, oder setzt neue Schalter. Die drei Wesen bleiben unterscheidbar.

- **Durchsatz:** `ai_state.gd:430–441` rechnet die nötige Zahl Kasernen aus den
  Ausbildungszeiten. Dort die Zeit des Stammes verwenden, sonst baut die Werwölfin-KI doppelt
  so viele Kasernen wie nötig.
- **Werwölfin:** `share_warrior` etwas höher (z. B. +0,1 zulasten der Feuerkrieger), weil
  Krieger jetzt halb so viel Mana kosten. Sie zieht schon heute mit jeder Welle mit
  (`_tick_attack`); dabei bleibt es.
- **Harpie:** neue Schalter `early_training_hall` und `early_wharf`: Ausbildungshalle und
  erste Werft direkt nach dem ersten Tempel statt erst ab `AI_FIRST_SHOPS_POP`.
  Werft-Ziel höher (`_may_add_shop`), Fertigungsschalter der Werft bevorzugt auf Luftschiffe,
  `AI_VEHICLE_EXTRA_CREW` +1 für ihre Fahrzeuge. Das Holz am Reinkarnationsplatz holen die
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
- **Test-Messung:** `tests/diag_ai_match.gd` um die Schamanin je Slot erweitern
  (Argument wie im Direktstart) und die neun Kombinationen Wesen × Schamanin auf derselben
  Karte laufen lassen: Bevölkerung, Mana, Fahrzeuge, Golem-Kills, Opfer nach 300/600/900 s.

### Schritt 7 — Darstellung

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
- Werwölfin: 300 Leben nach Erscheinen und nach Wiederbelebung, 4,4 m/s, Schaden ×4,
  +3 HP/s im Kampf, Kaserne 1 s.
- Harpie: Holz nach 30 s am Platz, keins während sie tot ist, Halle 4 s, Luftschiff 4 Holz,
  Besatzung 78/78 und Rückrechnung auf allen Wegen von Bord.
- Fuchsmagierin: Mana-Rate +1,5 nur lebend, Kammer 0 Mana und 0,5 s, kein Kill-Bonus.
- Klassisch: alles wie vor 10n (Regressionsschutz für Überleben).
- KI: `test_ai_personality.gd` um `apply_shaman` ergänzen; Bauleiter liefert die
  Ritualkammer nur mit Fuchsmagierin; der Opfertakt hält die Wirtschafts-Braves.
- Spielstand-Rundlauf mit gemischten Schamaninnen
  (`-- skirmish=3 shamans=… save-roundtrip=240 roundtrip-run=120`).

### Schritt 9 — Verifikation und Doku

- Ladecheck, Testsuite, Rundlauf, KI-Matrix aus Schritt 6.
- `docs/game_spec.md`: neuer Abschnitt in §4 (Schamaninnen) und §7 (KI), mit Datum und
  Bezeichnern. `docs/game_mechanics.md`: Tabelle der Boni. `plans/PROGRESS.md` ergänzen.
- Ausstehende Nutzerprüfung: Menü, Spielgefühl der drei, KI-Verhalten im Spiel.

## Risiken

- **Besatzungsleben (F7):** viele Wege von Bord. Wird einer vergessen, behält ein Brave 78
  Leben dauerhaft oder verliert beim Aussteigen Leben. Gegen jeden Weg ein Test.
- **Werte im `_init` gelesen:** Gebäude und Schamanin kennen dort ihren Stamm noch nicht.
  Alles Stammesabhängige erst beim Zuordnen bzw. beim Start einer Ausbildung lesen.
- **SoA-Hold** schluckt die Dauerheilung der Werwölfin, wenn sie gehalten wird.
- **KI-Opfern** kann die Wirtschaft aushungern. Die Untergrenze `min_economy_braves` und der
  Bedrohungsschutz sind Pflicht; mit der KI-Matrix messen.
- **Determinismus:** Die Auflösung von Zufall nutzt den Partie-RNG, nicht `randf()`.
- **Balance:** Die Fuchsmagierin-KI hängt an der Ritualkammer-Logik; ohne die ist sie
  deutlich schwächer. Die Harpie ist nur stark, wenn die KI wirklich Luftschiffe fährt.

## Definition of Done

- Im Skirmish-Menü sind für Spieler und jede KI Schamanin und Wesen wählbar, auch Zufall;
  die Wahl ist im Spiel sichtbar und wird gespeichert.
- Alle Boni wirken wie in der Tabelle, Überleben und andere Modi sind unverändert.
- Die KI baut und nutzt mit der Fuchsmagierin die Ritualkammer und setzt mit der Harpie
  sichtbar auf Luftschiffe und Techniker.
- Ladecheck sauber, Testsuite grün, Spielstand-Rundlauf identisch, KI-Matrix in PROGRESS.md.
