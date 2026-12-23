# 10q — Wetter (Konzept 2026-12-22, gebaut 2026-12-23)

Nutzervorgabe 2026-12-22: Wetter in der Spielwelt für die Kampagne und den Skirmish. Arten: sonnig (wie jetzt),
neblig, Regen, Sturm. Im Skirmish lässt sich das Wetter abschalten.

**Nacht und Beleuchtung sind zurückgestellt** (Nutzervorgabe 2026-12-22). Was dazu schon gemessen und überlegt
ist, steht am Ende unter „Zurückgestellt“.

Status: **Stufe 1 bis 5 gebaut am 2026-12-23, Abnahme offen.** Der Ist-Stand steht in `docs/game_spec.md` §3 „Wetter“;
dieser Plan bleibt als Begründung mit den Messungen der Prototypen stehen. Abweichungen vom Konzept:

- Blitze im Sturm schlagen wirklich ein und wirken wie der Zauber Blitz (Nutzervorgabe 2026-12-23).
- „Wechselhaft“ zieht nie dieselbe Art zweimal hintereinander.
- Das Umgebungslicht kommt in der Szene aus dem Himmel, nicht aus einer Farbe; siehe Spezifikation.

## Kurzfassung

- Das Wetter kostet auf der integrierten Grafik dieses Rechners rund 0,2 bis 2,3 ms GPU-Zeit je Bild. In großen
  Schlachten bremst die Skriptzeit, und die ändert sich kaum.
- Gebaut wird in fünf Stufen: erst die Optik (1 bis 4), dann die Wirkung im Spiel (5).

## So sieht es aus

| Art | Licht | Zusätzlich |
|---|---|---|
| **Sonnig** | wie heute | nichts, auch keine Kosten |
| **Neblig** | Sonne schwächer, Licht grauer | ziehende Schwaden, in Senken dichter, Berge ragen heraus |
| **Regen** | kühler und dunkler | Regenstreifen, nasser Boden mit Pfützen |
| **Sturm** | noch dunkler | dichter, schräger Regen, dünne Schwaden, starker Wind im Gras, Wetterleuchten |

Das Wetter blendet in etwa 20 s über. Es verändert das Licht der Karte und ersetzt es nicht, damit Vulkanwelt
und Dornwildnis ihre eigene Stimmung behalten.

Aus den Prototypbildern:

- **Lesbarkeit:** Einheiten-Sprites sind unbeleuchtet und bleiben hell, wenn nur die Sonne dunkler wird. Sie
  brauchen eine eigene Tönung.
- **Nebeldichte:** Der Prototyp war mit 0,75 viel zu dicht, Einheiten verschwanden. Startwert etwa 0,35.
- **Regen im All:** Die Streifen fielen auch neben der Scheibe. Der Shader muss sie am Rand abschneiden.

## Leistung

Gemessen am 2026-12-22: Ryzen 7 8840HS mit Radeon 780M, 1920 × 1080, Karte Insel, 22 Hütten, 390 Einheiten,
Nebel des Krieges an, Simulation angehalten. Je Wert der Median aus drei Durchläufen zu 60 Bildern.

| Prototyp | Zoom 45 m | Zoom 90 m |
|---|---|---|
| Sonnig (Grundwert) | 7,5 ms | 3,8 ms |
| Nebel, eigene Schicht mit Schwaden | +0,2 | +0,3 |
| Nebel, volumetrisch (Godot) | +1,4 | +1,1 |
| Regen, 3000 Streifen und nasser Boden | +0,9 | +0,6 |
| Sturm, 6000 Streifen, Schwaden, nasser Boden | +2,3 | +1,1 |

- **Genauigkeit:** Der Grundwert schwankte bei Zoom 45 zwischen 6,9 und 8,0 ms. Unterschiede unter etwa
  0,5 ms sind Rauschen.
- **Bildrate:** Für 60 FPS stehen 16,7 ms bereit. In dieser Szene braucht die GPU auch im Sturm nur
  rund 10 ms.
- **Große Schlachten:** Die Messung vom 2026-12-07 (Inselreich, 1700 Einheiten) lag bei 28 ms Skript und
  11 ms GPU. Dort dürfte das Wetter die Bildrate kaum ändern.
- **Engste Stelle:** An den Feuerstellen von I.1 waren es 22 bis 46 FPS. Ist dort die GPU die Grenze, macht
  ein Sturm daraus rechnerisch 21 bis 42.
- **Nicht gemessen:** 1440p, laufende Kämpfe mit vielen Effekten, große Karten, andere Grafikkarten. Bei 1440p
  sind es 78 % mehr Pixel; die Kosten der flächigen Effekte steigen etwa in diesem Maß.

Daraus folgt: eigene Nebelschicht statt volumetrischem Nebel. In den Optionen kommt „Wettereffekte: voll /
reduziert“ dazu: reduziert halbiert die Streifen und lässt die Pfützen weg.

## Wirkung im Spiel (Nutzervorgabe 2026-12-22, Stufe 5)

| Wirkung | Neblig | Regen | Sturm |
|---|---|---|---|
| Sichtweite −3 m | ja | – | ja |
| Fernschaden von Feuerkriegern, Katapulten und Bolzenwerfern −20 % | – | ja | ja |
| Branddauer von Einheiten und Tieren −50 % | – | ja | ja |
| Wachstum und Vermehrung der Bäume +50 % | – | ja | – |

Gilt für alle Stämme gleich, auch für die KI, in Kampagne und Skirmish.

- **Sicht:** Fußeinheiten 10 → 7 m, Schamanin 15 → 12 m, Wachturm 15 → 12 m, verstärkter Wachturm 18 → 15 m,
  Gebäuderand 8 → 5 m, Fahrzeuge und Goleminnen je 3 m weniger. Stellen: `FogOfWar.sight_of`, `_stamp`,
  `_make_building_brush` (die Pinsel sind zwischengespeichert und müssen beim Wechsel neu entstehen).
- **Schaden:** Feuerkrieger 10 → 8 (gegen Gebäude 5 → 4), Katapult-Druckwelle 30 → 24, Bolzen 20 → 16
  (Streifschuss 10 → 8, gegen Gebäude 5 → 4). Stellen: `fireball.gd`, `siege_shot.gd`, `flak_bolt.gd`.
- **Zerstörungsstufen bleiben fest** (Nutzervorgabe 2026-12-22): Was Gebäude um ganze Stufen beschädigt
  (Fahrzeuge, Lava, Zauber), wirkt bei jedem Wetter gleich.
- **Brand:** 4 → 2 s bei gleichem Schaden je Sekunde, also 30 statt 60 Schaden. Ein gesunder Brave überlebt den
  Brand damit. Stellen: `Unit.ignite`, `lava_contact`, `scorch`, dazu `AnimalManager`. Der Untergang brennender
  Fahrzeuge (`VEHICLE_BURN_TIME`) bleibt, er ist kein Schaden über Zeit.
- **Bäume:** ein Faktor 1,5 in `TreeManager._tick_growth` und `_reproduce`.

Annahmen, solange nichts anderes gesagt ist:

- **Zielwahl:** Die Zielsuche beachtet den Nebel des Krieges heute nicht. Damit niemand auf Feinde schießt, die
  der Spieler nicht sieht, wählen Einheiten bei Neblig und Sturm nur Ziele, die ihr Stamm sieht.
- **Dampfpanzer** verschießen dieselben Steine und Bolzen und verlieren ebenfalls 20 %.
- **Blitze im Sturm** sind nur Licht und Donner. (Überholt, siehe Status.)

## Kampagne

- `MissionCatalog` bekommt je Mission ein Startwetter.
- Das Skript wechselt mit `MissionDirector.set_weather(weather, seconds)`, etwa für einen aufziehenden
  Sturm als Wendepunkt.
- Passend zu den vorhandenen Weltbeschreibungen: Nebeltal (I.3) neblig, Spiegelmoor (IV.5, VI.1, VI.4) violetter
  Dunst. Vorschläge ohne Vorlage: Kahle Höhe (I.6) mit aufziehendem Sturm, Hochhorst (V.2) im Sturm.

## Skirmish

Unter der Karte kommt der Schalter „Wetter“ dazu, wie „Wilde Tiere“. Aus heißt sonnig ohne jede Wirkung und ist
die Voreinstellung. An zeigt die Auswahl Neblig, Regen, Sturm oder Wechselhaft.

Wechselhaft wechselt alle 3 bis 5 Minuten zwischen allen vier Arten, nie zweimal hintereinander zu Sturm. Der
Ablauf hat einen eigenen Zufallsgenerator mit gespeichertem Startwert, damit Tests und Spielstände gleich bleiben.
Überleben, Sandkästen und Menüschlacht bleiben sonnig. Alte Spielstände laden ohne Wetter.

## Technik

| Baustein | Aufgabe |
|---|---|
| `scripts/core/weather.gd` (`Weather`) | Zustand, Überblendung, Ablauf, Spielstand; läuft auch headless |
| `scripts/ui/weather_view.gd` (`WeatherView`) | Licht, Nebelschicht, Regen, Wetterleuchten; nicht headless |
| `shaders/weather_fog.gdshader`, `weather_rain.gdshader` | Schwaden nach Weltposition und Höhe; Streifen als ein MultiMesh, Bewegung im Shader |
| Globale Shaderwerte `weather_tint`, `weather_wet`, `weather_wind` | Tönung unbeleuchteter Sprites, nasser Boden, Wind im Gras |
| `MatchConfig.weather` | Auswahl aus Menü oder Mission, im Spielstand |

- **Tönung nötig bei:** `UnitRenderer`, `AnimalRenderer`, Wasserfall, Schwarm, Tornado. Flammen, Lava, Feuerbälle
  und Markierungen bleiben hell.
- **Reihenfolge:** Die Nebelschicht wird vor dem Nebel des Krieges gezeichnet, dieser dunkelt sie mit ab.
- **Umgebungslicht** bleibt `AMBIENT_SOURCE_COLOR`, nur Farbe und Stärke ändern sich.
- **Zurücksetzen:** Globale Shaderwerte gelten über Partien hinweg; `Main` setzt sie beim Verlassen zurück.
- **Ton:** Die Ordner `ambience` und `sfx` sind auf diesem Rechner leer. Regen, Wind und Donner bekommen
  Dateiplätze und bleiben stumm, bis Dateien da sind.

## Aufwand

Umfang geschätzt; die Zeit ist Claudes Arbeitszeit samt Prüfungen, ohne die Abnahme durch den Nutzer. Ein Lauf
der Testsuite dauerte zuletzt 2 bis 6 Minuten und ist je Stufe eingerechnet.

| Stufe | Inhalt | Zeilen | Zeit |
|---|---|---|---|
| 1 | Grundgerüst, Licht und Tönung, Menüschalter, Spielstand, Missionsanschluss | rund 650 | 15 bis 22 min |
| 2 | Nebel | rund 150 | 8 bis 12 min |
| 3 | Regen, nasser Boden, Option „Wettereffekte“ | rund 300 | 10 bis 15 min |
| 4 | Sturm, Wetterleuchten, Wind, Wechselhaft | rund 250 | 8 bis 14 min |
| 5 | Wirkung im Spiel mit Zielwahl, Handbuch, KI-Vergleichspartien | rund 450 | 20 bis 35 min |

Zusammen etwa 1800 Zeilen und 60 bis 100 Minuten. Am unsichersten ist Stufe 5, weil das Balancing von den
Vergleichspartien abhängt. Bei der Optik entscheidet die Abnahme, wie viele Runden nötig sind.

**Prüfung je Stufe:** Ladecheck und Testsuite; neu `tests/test_weather.gd` (Ablauf, Überblendung, Spielstand,
Wirkung), `tests/diag_weather_look.gd` (Bilder jeder Art auf Insel, Vulkanwelt und Dornwildnis) und
`tests/benchmark_weather.gd` (Messung wie oben).

## Zurückgestellt: Nacht und Beleuchtung

Nicht Teil dieses Plans. Stand der Vorarbeit vom 2026-12-22 für später:

- **Kosten** (Zoom 45 m): Nacht ohne Lichter +0,3 ms, mit 24 Lichtern +1,1, mit 64 +1,4, mit 160 +2,2, Sturmnacht
  mit 24 Lichtern +3,5.
- **Sicht** (Nutzervorgabe): −3 m, Wachtürme und Fahrzeuge behalten ihre Sichtweite.
- **Tönung:** Faktor 0,67 auf die Sprites passte. Die Abdunklung für erkundetes Gebiet müsste von 0,55 auf etwa
  0,40 sinken, sonst wird es fast schwarz.
- **Lichter:** höchstens 24 echte nahe der Kamera für Gebäude und Fahrzeuge mit Glut, Fenster nur an den Hütten
  `hut3` und `hut4`; bei Feuerkriegern ein gezeichneter Schein am Boden statt echter Lichter. Lichter erhellen
  Boden und Gebäude, nicht die unbeleuchteten Sprites.
