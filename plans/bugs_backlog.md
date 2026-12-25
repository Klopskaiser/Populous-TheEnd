# Bug-Backlog — offene Fehler für spätere Behebung

> Gesammelt am 2026-07-13 (Nutzertest nach Phase 8.2). Behebung geplant als eigener
> Bugfix-Pass **vor oder zu Beginn von Phase 9**. Pro Bug: Symptom, Soll-Verhalten,
> bekannte Code-Ansatzpunkte. Nach Behebung: Checkbox abhaken, Eintrag ggf. um
> Ursache/Fix ergänzen (Erkenntnisse zusätzlich in PROGRESS.md).

## Bug 1 — UI-Skalierung / Auflösung

- [x] **Status: behoben (2026-07-18)**

**Symptom:** UI ist ungünstig skaliert. Bei 1080p ist z. B. im Werkstatt-Panel unten
die Katapult-Anzahl abgeschnitten und die Arbeiterplätze sind nicht alle sichtbar.

**Soll:**
- Zielauflösungen sind **1920×1080 und 2560×1440** — dort müssen alle UI-Elemente
  vollständig sichtbar und gut lesbar sein.
- **Neuer Optionspunkt „Auflösung"** im Optionsmenü (Auswahl der Fensterauflösung,
  mind. 1080p und 1440p).

**Ursache/Fix (2026-07-18):**
- Ursache: `project.godot` hatte Basis 1280×800 **ohne Stretch-Mode** (UI skalierte
  nicht mit dem Fenster), und die Sidebar-VBox stapelte Tab-Content (min. 300 px)
  + Gebäudepanel über die verfügbare Höhe hinaus → Werkstatt-Panel unten abgeschnitten.
- `project.godot`: Basisauflösung **1920×1080**, `window/stretch/mode="canvas_items"`,
  `aspect="expand"` — bei 1080p rendert das UI 1:1, bei 1440p skaliert es ×1,33.
- `game_settings.gd`: Auflösung persistiert (`resolution_w/h` in `user://settings.cfg`,
  Sektion `display`), `apply_resolution()` setzt/zentriert das Fenster
  (Headless-Guard für Tests).
- `main_menu.gd`: Optionspunkt „Auflösung" (OptionButton 1920×1080 / 2560×1440),
  Anwendung beim Start in `_ready()`.
- `sidebar.gd`: Tab-Content schrumpft auf Kompakt-Höhe (120 px), solange ein
  Gebäude-/Crew-Panel offen ist (`_update_tab_content_height()`); Zauber- und
  Gefolgsleute-Tab scrollen dafür jetzt wie der Gebäude-Tab.

## Bug 2 — Unfertige Gebäude durch Einheiten nicht zerstörbar

- [x] **Status: behoben (2026-07-18)**

**Symptom:** Nicht fertig errichtete Gebäude (Baustellen) können von Einheiten
angegriffen werden, werden aber nie zerstört — nur Katapulte (und Zauber, siehe
`apply_destruction_stages`) können Baustellen vernichten.

**Soll:**
- Einheiten können halb fertige Gebäude **auch zerstören**.
- Unfertige Gebäude haben **Lebenspunkte auf Grundlage des bisher verbauten Holzes**:
  maximal **3 Stufen** (weil noch nicht fertig) — fertige Gebäude haben 4 Stufen.
  D. h. HP skalieren mit `wood_delivered / wood_cost`, gedeckelt bei 3/4 der
  Voll-HP.

**Ansatzpunkte:**
- `scripts/buildings/building.gd`: `take_damage()` / `under_construction` /
  `apply_destruction_stages()` (Baustellen werden dort bei Zauber-Stufenschaden sofort
  eingeebnet, Zeile ~326). Prüfen, warum Einheiten-Angriffe (Sturmangriff/Fernkampf aus
  Phase 7g) Baustellen nicht töten — vermutlich sind HP der Baustelle von Anfang an auf
  `max_health` bzw. der Sturm-/Zerstörungspfad ist auf fertige Gebäude beschränkt.
- HP-Modell für Baustellen einführen: aktuelle HP an Baufortschritt/verbautes Holz
  koppeln; bei 0 HP Baustelle zerstören (versinkt, Bauplatz wieder frei — wie Stufe 4).
- Phase-7g-Logik (Sturmangriff, Insassen-Auswurf) gegen Baustellen absichern
  (Baustellen haben keine Insassen/Raiders).

**Ursache/Fix (2026-07-18):**
- Bestätigt per Repro-Test: Baustellen starteten mit **vollen HP** (300), und
  `Building.tick()` rief `_tick_raid()` nur für **fertige** Gebäude auf —
  Nahkampf-Raider wurden zwar eingelassen, machten aber nie Schaden.
  (Feuerkrieger-Beschuss konnte Baustellen schon vorher zerstören, nur eben
  gegen volle 300 HP.)
- Fix in `building.gd`: Baustellen-HP-Modell — `health` startet bei
  `SITE_MIN_HP` (1) und wächst mit dem angelieferten Holz
  (`wood_delivered / wood_cost × max_health`, Deckel `SITE_HP_CAP_FRACTION`
  = 3/4 der Voll-HP = 3 von 4 Zerstörungsstufen). Schaden bleibt beim
  HP-Wachstum erhalten (nur das Deckel-Delta wird addiert) und wird bei
  `finish_construction()` in das Voll-HP-Modell übernommen (reparierbar).
  `tick()` ruft `_tick_raid()` jetzt auch während der Bauphase auf.
- Tests: `tests/test_construction_assault.gd` (neu, 17 Checks: HP-Modell,
  Nahkampf-Raid, Befehls-Pipeline, Feuerkrieger, Pre-Built unverändert).

## ~~Bug 3 — Reparatur von Gebäuden~~ (gestrichen)

**Gestrichen 2026-07-13:** Reparatur ist bereits implementiert und funktioniert
(Nutzer bestätigt) — `TribeCommands.order_repair()`, `Brave.order_repair()`,
`Building.repair()` mit `floor(Schadensanteil × Holzkosten)` gemäß CLAUDE.md §5.
Kein Handlungsbedarf.

## Bug 4 — Holzsuche: Priorisierung nach Luftlinie führt zu Umwegen

- [x] **Status: behoben (2026-07-18)**

**Symptom:** Braves machen große Umwege, um Bäume zu fällen, die z. B. mitten an einer
Klippe wachsen (Arbeiter muss erst eine Rampe hinunter), obwohl näher erreichbare Bäume
auf der gleichen Ebene stehen.

**Ursache (verifiziert):** `TreeManager._nearest()`
(`scripts/core/tree_manager.gd:199`) wählt Bäume rein nach **XZ-Luftlinie**
(`distance_squared_to`), ohne Erreichbarkeit/Laufweg zu berücksichtigen. Genutzt von
`claim_nearest_tree()` (Brave-Holzsuche, `scripts/units/brave.gd:804`) und
`nearest_tree()` (KI).

**Soll:**
- Bäume auf der **gleichen Ebene** bevorzugen — nicht bloße Luftlinie.
- Vermutlich reicht bereits der Vergleich der **tatsächlichen Laufweg-Länge**
  (NavGrid-Pfadkosten) statt Luftlinie. Priorisierung insgesamt prüfen.

**Ansatzpunkte:**
- Kandidaten weiterhin per Luftlinie vorfiltern (Top-N), dann per
  `NavGrid.find_path()`-Länge (oder einer billigeren Erreichbarkeits-/Höhenheuristik,
  z. B. Höhendifferenz-Malus) nachsortieren — **Achtung Performance:** keine
  Pfadberechnung pro Baum pro Scan für hunderte Braves; ggf. Path-Worker (Phase 8.1)
  nutzen oder Ergebnis cachen.
- Betroffene Stellen: `tree_manager.gd` (`_nearest`, `claim_nearest_tree`,
  `nearest_tree`), Aufrufer `brave.gd` (CHOP_CHAIN_RADIUS-Suche) und
  `ai_controller.gd:884`.

**Ursache/Fix (2026-07-18), 2 Anläufe:**
- Ein `same_island`-Check existierte bereits (völlig unerreichbare Bäume
  wurden übersprungen), half aber nicht im Plateau-Fall: Der Baum unter der
  Klippe IST über die Rampe erreichbar (gleiche Insel) — nur mit Riesenumweg.
- **Anlauf 1 (reichte nicht):** Höhendifferenz-Malus in `TreeManager._nearest`.
  Nutzertest weiterhin fehlerhaft — Hauptgrund: Die **Bau-Holzsuche** läuft
  gar nicht über den TreeManager, sondern über den eigenen Scan
  `Brave._nearest_claimable_tree()` (JOB_TREE_RADIUS 40 um die Site, reine
  Luftlinie) — der war ungefixt; außerdem gewinnt der Klippen-Baum ohne
  Ebenen-Alternative im Radius trotzdem (Fallback).
- **Anlauf 2 (final): pfadverifizierte Auswahl `TreeManager.best_tree()`**,
  genutzt von Chop-Kette, Bau-Suche (Brave, mit Safe-Filter-Callable) und KI:
  Kandidaten per Luftlinie+Malus geranked, dann bis zu `PATH_CANDIDATES` (4)
  per echter `find_path`-Länge verifiziert. **Early-Accept**: Pfad ≈ Luftlinie
  (Faktor 1,35 + 2 m) → sofort nehmen; der Normalfall kostet damit EINEN
  billigen Pfad. Läufe über `PATH_RADIUS_FACTOR` (1,5) × Suchradius werden
  abgelehnt → Site stallt (30-s-Recheck), statt Arbeiter die Klippe
  runterzuschicken. Unbegrenzter Radius (KI-Anker) prüft keine Pfade
  (Cross-Map-A* wäre ms-teuer, grober Anker reicht).
- **Gemessen** (`tests/benchmark_pathcost.gd`): direkte Pfade 12–37 µs,
  Umwegpfad ~550 µs, `same_island` ~10 µs. `benchmark_earlygame` (Bergpass,
  4 KIs): Pfadkosten je 30-s-Fenster 157→50 ms, Ø Unit-Tick bei t=150 s
  3,75→1,95 ms — netto SCHNELLER, weil die sinnlosen Klippen-Märsche samt
  ihrer Pfad-Fehlversuche wegfallen. Schlimmster Frame 57→53 ms.
- Tests: `tests/test_tree_priority.gd` (15 Checks inkl. Site-Worker-Repro
  am Plateaurand, Umweg-Ablehnung, Chop-Ketten-Ablehnung).
- **Nutzertest 2026-07-18: bestätigt funktionierend** (Plateau-Karte, Hütte
  am Rand — Arbeiter bleiben oben).

## ~~Bug 5 — Katapult & Feuermechanik (Lava, Brennen, Raider-Beschuss)~~ (behoben)

- [x] **Status: behoben 2026-07-18** (gemeldet und gefixt am selben Tag)

Vier zusammenhängende Bugs, alle behoben:

1. **Katapult-Treffer auf Gebäude erzeugte keine Lavapfütze** — Einheiten am Einschlag
   brannten nicht. Fix: `SiegeShot._impact()` spawnt die Pfütze jetzt IMMER; bei
   Gebäudetreffern mit `damage_buildings = false` (das Projektil hat den Gebäudeschaden
   schon gemacht, die Pfütze beschädigt dann keine Gebäude mehr).
2. **Lava beschädigte Gebäude nicht.** Fix: `Building.add_lava_contact()` — 1
   Zerstörungsstufe je volle 5 s Lavakontakt (`Balance.LAVA_BUILDING_STAGE_TIME`),
   Zähler-Reset nach 1 s ohne Kontakt (`LAVA_BUILDING_CONTACT_GRACE`, nur DAUERHAFTER
   Kontakt zählt). `LavaSurge`/`LavaFlow` melden Kontakt im 0,2-s-Takt. Der pauschale
   `VolcanoZone._wreck_buildings()`-Schaden (alle 4 s, Radius 5) wurde ERSETZT —
   Vulkan-Gebäudeschaden kommt jetzt nur noch aus echtem Lavakontakt der Wellen
   (Reichweite 7,5).
3. **Einheiten brannten am Vulkan nicht zuverlässig** (Zündlücke zwischen den
   Eruptionswellen: molten-Fenster ~3,7 s je Welle, Intervall 4,5 s). Fix: die
   `VolcanoZone` zündet während der Eruptionsphase selbst kontinuierlich (alle 0,2 s)
   alle Einheiten im Lavabereich.
4. **Katapult gegen eigenes Gebäude mit Raidern war nutzlos** (eigene Gebäude waren für
   Befehl und Einschlag komplett gesperrt). Fix: eigenes Gebäude MIT Raidern ist gültiges
   Ziel (`SiegeEngine.order_attack_building`, `SiegeShot._building_at_impact`,
   `SelectionManager._dispatch_own_raided_building`); Treffer ruft
   `Building.blast_raiders()` — Raider fliegen mit 30 Schaden
   (`Balance.SIEGE_SHOT_RAIDER_DAMAGE`) und Roll-Effekt raus, können danach wieder rein
   oder das Katapult angreifen — und das eigene Gebäude nimmt 1 Stufe pro Treffer.
   Eigene Gebäude OHNE Raider bleiben unantastbar (Frust-Schutz).

Tests: `test_siege.gd` (+4 Tests) und `test_spells.gd` (Kadenz-Test umgeschrieben,
+3 Tests) decken alle vier Fälle ab.

## Bug 6 — Angriff auf bemannten Wachturm: Einheiten laufen nicht los

- [x] **Status: behoben (2026-07-18)** (gemeldet und gefixt am selben Tag)

**Symptom:** Prediger oder Nahkämpfer mit Gebäude-Angriffsbefehl auf einen
(bemannten) Wachturm zeigen die Bewegungsanimation, laufen aber nicht los und
können den Turm nie angreifen. Bei anderen Gebäuden funktioniert der Befehl.
Nachstellbar auf der Startmission.

**Ursache:** `Building.nearest_entrance_threat()` filterte nicht auf
`is_targetable()`. Die garnisonierte Turm-Crew (geschützte Reserve, bleibt in
der Welt registriert und steht auf der Plattform nahe dem Eingang) zählte
dadurch als „Bedrohung am Eingang". `_storm_building()` versuchte jeden Tick,
diese Bedrohung per `_begin_attack()` anzugreifen — das weist nicht-zielbare
Einheiten aber grundsätzlich ab (Katapult-/Turm-Crew-Schutzregel). Ergebnis:
Deadlock — kein Anmarsch, kein Sturm, nur stehende „Lauf"-Animation.

**Fix:** `nearest_entrance_threat()` überspringt nicht-zielbare Einheiten.
Die Crew ist IM Turm, nicht an der Tür — der Sturm beginnt normal, wirft die
Crew lebend raus (dann ist sie zielbar und verteidigt), danach wird abgerissen.

Tests: `test_watchtower.gd` +3 (Crew ≠ Eingangs-Bedrohung; Prediger marschiert
los — ohne Fix „moved 0.0 m"; volle Pipeline: Krieger schleifen bemannten Turm).

## Bug 7 — KI-Wegfreimachung (Landbrücke/Absinken) noch unzuverlässig

- [ ] **Status: offen (Nachbesserung, niedrige Prio)**

**Stand 2026-07-18:** Die Mechanik aus `ai_controller.gd`
(`_tick_unblock_path`: Schamanin läuft zur Inselkante Richtung Angriffsziel,
wirkt Landbrücke über die Lücke, Absinken als Wand-Fallback mit Flut-Guard)
ist implementiert und headless getestet (`tests/test_ai_unblock.gd`, 21
Checks inkl. Ende-zu-Ende auf synthetischem Terrain). **Nutzertest: klappt im
echten Spiel noch nicht gut** — reicht laut Nutzer aber erstmal.

**Bekannte Schwachstellen / Ansatzpunkte für die Nachbesserung:**
- Kanten-/Castpunktwahl folgt stur der Sichtlinie Schamanin→Ziel
  (`_island_edge_toward`-Sampling): Liegt die beste Überbrückungsstelle
  seitlich (schmalste Lücke statt Lücke auf der Linie), wird sie nicht
  gefunden; ggf. mehrere Richtungen/Kandidaten sampeln.
- Greift nur im **ATTACK-State** (alle 4 KI-Ticks). Ist die KI in
  BUILD/TRAIN eingeschlossen (z. B. eigene Basis vom Spieler isoliert,
  Arbeiter draußen), wird nichts überbrückt.
- Kein Fortschritts-Tracking: Schlägt der Brückenschlag wiederholt fehl
  (Cast verpufft, Morph ändert nichts an der Begehbarkeit), gibt es keinen
  Strategiewechsel (andere Stelle probieren / mehr Ladungen sparen).
- Teilbrücken über breite Lücken brauchen mehrere Casts mit je ~60 Mana —
  bei knapper Mana-Lage dauert das lange; evtl. Ladungen für die
  Wegfreimachung reservieren, sobald `same_island` zum Ziel false ist.

## ~~Spielstand-Rundlauf: Krieger auf Zellmitte~~ (behoben 2026-12-21)

- Einmal in drei Läufen (`-- skirmish=3 save-roundtrip=240`, Partien ohne festen Seed): ein Krieger der KI
  (Stamm 1) stand nach dem Laden auf der Zellmitte (54,50 / 62,50 statt 54,97 / 62,77), sonst alles gleich. Die zwei
  Wiederholungen waren identisch. In welchem Zustand der Krieger war (Kaserne, Turm, Halt), ist nicht geklärt.
- 2026-12-21 noch einmal (Stamm 2, 63,63 / 30,98 → 63,50 / 30,50, Blickrichtung gleich): also kein Einzelfall,
  jedes Mal ein Krieger, jedes Mal genau auf die Zellmitte.
- **Behoben 2026-12-21:** Einheit auf einem offenen Bauplatz (begehbar); das Herunterstellen vom Grundriss beim Laden
  fand dieselbe Zelle und setzte auf die Mitte. Jetzt nur bei nicht begehbarer Zelle (`GameSnapshot`).

## Schamaninnen: Schultern von Wölfin und Füchsin, Körperform von Harpie und Wölfin

- [x] **Status: umgesetzt, eingebaut und abgenommen (2026-12-25)**, siehe `docs/game_spec.md` §4 und `tools/einheiten/LIESMICH.md`

Vorbild für die Schultern ist der Umbau von Lamia und Harpie, siehe `tools/einheiten/LIESMICH.md`, Abschnitt
„Schultern und Rücken von Lamia und Harpie“. Schulterblätter und Schulterbewegung sind vor allem im Kampagnenmenü zu
sehen, in den Sprites kaum.

**Werwölfin, Schultern (mittlerer Aufwand)**
- Schulterblätter sind zwei runde Polster mit Kante darunter, die Rückenstrecker wulstige Stränge, beides auch durch das
  Fell sichtbar. Flacher und mit Übergang bauen: `wolf_wild.muskeln`.
- Der Schulterknochen steht still (nur `itch` 6°), die Arme gehen bis 105° (`stretch`), der Arm wirkt angesteckt.
  `Figur.schulterhub` einschalten. Achtung: `itch` stellt `shoulder.R` selbst, `wolf_menue.py` hat eine eigene
  Greifkette mit der Schulter.

**Fuchsmagierin, Schultern (kleiner Aufwand)**
- Die Form kann bleiben, der Rücken liegt unter der Robe.
- Gezackte Falte rechts am Rücken der Robe in `gesture` (um Bild 66): Gewichte der Robe glätten.
- Schulterknochen starr, Arme bis 96° (`pounce`): `Figur.schulterhub` einschalten.

**Harpie, Po und Schritt (mittlerer Aufwand); Brust bleibt**
- Der Po besteht aus einer glatten Kugel je Seite (`harpie.rumpf_bauen`, „Gesaess“), rund bis dicht unter den Bund, mit
  gleichmäßig tiefer Rinne und ohne Übergang zum Oberschenkel.
- Im Schritt hängt ein breiter Zipfel: Die Shorts sind mit zwei schrägen Ebenen aus der Haut geschnitten, die sich in
  der Mitte erst bei z = 0,800 treffen (`harpie.kleidung_bauen`).
- Der Bund steht hinten wie eine Kante vom Rücken ab, die Ränder der Shorts sind leicht gezackt.
- Ursache: Becken und Shorts stammen noch vom groben Körper, `harpie_fein.py` setzt nur Oberkörper und Beine neu daran.
  Lösung: Becken als Abstandsfeld wie der Rumpf (`frau.py`), Shorts und Bund daraus neu schneiden.

**Werwölfin, Brust (kleiner Aufwand); Po nur angleichen**
- Zwei Kugeln je Seite (`wolf.rumpf_bauen` und `wolf_wild.muskeln`), dicht beieinander, mit scharfer Unterkante und kaum
  Übergang zu Brustmuskel und Achsel. Bei gehobenen Armen bleiben sie rund und starr.
- Das Fell ist dort kürzer als ringsum (`busen` in der Haarlänge) und betont die Kugeln noch.
- Lösung: flacher und breiter, oben in den Brustmuskel auslaufend, Unterkante weich, Fell länger.
- Po: in Ordnung, Rute und Fell verdecken das meiste. Nur die harte Unterkante zum Oberschenkel weicher machen.
- `wolf.rumpf_bauen` und `bein_natur.bein` nutzt auch die Fuchsmagierin: nur für die Wölfin ändern.
