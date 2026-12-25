# Deko, Vegetation und Props der Kampagnenwelten

Stand 2026-12-21. Anlass: Die Dornwildnis wirkt kahl. Zwischen Bäumen, Felsnadeln und Gras fehlt
alles, was eine Welt bewohnt und lebendig aussehen lässt. Dieses Papier beschreibt, wie die
Kampagnenwelten dichter werden, was dafür schon gebaut ist und was als Nächstes kommt.

## Grundsätze

Deko ist nur zu sehen. Sie hat keine Kollision, ändert keine Wegfindung, steht nicht im
Spielstand und würfelt nicht mit `randf()`. Die eine Ausnahme ist der Dornbusch: Er ist ein
Hindernis und deshalb eine Baumart des Spiels (siehe unten), keine Deko. Damit bleibt die Simulation, wie sie ist, und jede
Welt sieht bei jedem Start gleich aus.

Jede Welt bekommt eine eigene Handschrift. Die Dornwildnis ist feucht und dunkel (Farne, Moos,
Pilze), die Spanwelt staubig und gerodet (Stümpfe, Späne, Holzlager), der Glutpfad schwarz und
heiß (Schlacke, glühende Risse). Was in einer Welt wächst, soll man auf den ersten Blick einer
Welt zuordnen können.

Deko erzählt. Ein Lagerfeuer mit Sitzstämmen zeigt, dass hier Jäger rasten, ein umgestürzter
Karren zeigt einen Überfall. Missionen setzen solche Stellen gezielt; Pflanzen und Steine
streut die Welt selbst.

Der Rechner bestimmt die Menge. Gemessen auf der integrierten Grafik liegt die Dornwildnis mit
Gras, Steinen und Farnen bei 22 bis 46 Bildern je Sekunde. Neue Streudeko kommt deshalb als
MultiMesh mit 100 bis 200 Dreiecken je Stück, Props dürfen mehr haben, weil es nur wenige sind.

## Drei Schichten

**1. Boden.** Der Terrain-Shader mischt Sand, Gras und Fels nach Höhe und Hang. Je Welt lassen
sich dort eigene Bodentexturen und Flecken anlegen (Laubstreu und Moos im Wald, Asche auf dem
Glutpfad, Schlamm im Spiegelmoor). Das ist noch nicht gebaut; die Stelle dafür ist `WorldLook`
zusammen mit den Uniforms des Terrain-Shaders, so wie die Dünen dort schon als Schattierung
liegen.

**2. Streudeko.** `GroundDecor` verteilt Gras, Feldsteine und seit 2026-12-21 Farne als
MultiMesh, gehasht aus Zelle und Kartensaat. Wie dicht eine Pflanze in einer Welt wächst, steht
in `WorldLook` (heute `fern_density`). Neue Pflanzen kommen nach demselben Muster dazu: drei
Netze in einer GLB-Datei, eine Dichte je Welt, eine Regel, wo sie wachsen.

**3. Props und Kampagnengebäude.** Einzelne Stücke, die eine Mission bewusst setzt:
`MissionDirector.place_prop()`, `place_prop_at()` und `place_fireplace()` stellen `DecorProp`s
auf. Ein Prop mit Feuer brennt dauerhaft (Flammen, Funken, Rauch aus dem Effektsystem der
Gebäude, dazu ein flackerndes Licht) und ist im Nebel nur zu sehen, wo der Spieler Sicht hat.
Kampagnengebäude, die etwas können (Ziel, Hindernis, Versteck), sind echte Gebäude des
Spiels und gehören nicht hierher.

## Gebaut (2026-12-21)

| Stück | Datei | Dreiecke | Wo |
|---|---|---|---|
| Lagerfeuer: Steinring, Asche, Glutbett, Scheite als Zelt, verkohlte Scheite | `assets/models/decor/campfire.glb`, Effekte `assets/models/buildings/campfire_effekte.json` | 485 | Mission I.1: Rastplatz der Jäger am Holzweg, Holzfällerlager, Dorfmitte von Federhang |
| Sitzstamm: halbierter Stamm auf zwei Klötzen | `assets/models/decor/log_seat.glb` | 56 | um die Feuer, zum Feuer gedreht |
| Farne klein, mittel, groß (0,55 / 0,80 / 1,05 m Wedellänge) | `assets/models/decor/ferns.glb` | 133 / 168 / 189 | Streudeko der Dornwildnis, in Flecken im Grasband, rund 1 350 Stück |
| Pilze: Steinpilze, Fliegenpilze, Hallimasch-Büschel | `assets/models/decor/mushrooms.glb` | 216 / 144 / 432 | Streudeko der Dornwildnis in eigenen kleinen Flecken (`mushroom_density` 0,008) |
| Dornbusch: Laubballen, Ranken mit Dornen, rote Beeren, 2,7 m breit | `assets/models/decor/thorn_bush.glb` | 898 | Baumart `THORN`: Dickichte aus 4 bis 7 Büschen im Wald der Dornwildnis; sperrt 3 × 3 Zellen, Braves roden ihn, Feuer brennt ihn nieder |
| Umgestürzter Stamm mit Wurzelteller, Moos, Aststummeln (3,6 m) | `assets/models/decor/fallen_log.glb` | 211 | Prop, 14 Stück neben Bäumen, an den Hang gekippt (`place_fallen_logs`) |

Gebaut werden sie in Blender aus Code: `tools/gebaeude/modelle/wildnis.py` (Werkbank:
`bash tools/gebaeude/werkbank_bauen.sh wildnis`, danach die GLBs und die Effektdatei aus
`werkbank/wildnis/modelle/` ins Projekt kopieren).

**Tiere (2026-12-21).** Die Dornwildnis hat neutrale Tiere: Rehe in Rudeln von 2 bis 4 mit je einem
Hirsch und Affen in Trupps von 3 bis 6, zusammen rund 11 Rudel (`WorldLook.animal_density`). Sie
grasen bei Bäumen, ziehen weiter, meiden Gebäude und fliehen vor jeder Einheit. Gezeichnet als
Sprites (Fressen, Gehen, acht Richtungen) aus `tools/einheiten/tiere.py` und `tiere_clips.py`,
im Spiel `assets/animals/`; Regeln und Werte in `docs/game_spec.md` §4 „Tiere“. Weitere Welten
bekommen Tiere über ihre Dichte in `WorldLook`, neue Arten über `Animal.Kind` und ein Sheet-Set.
Seit dem 2026-12-21 vermehren sie sich (Junge, Rudelteilung, Zuwanderung bis zur Tragfähigkeit der
Welt); vor jedem Jungen frisst die Mutter ein Holz von einem Baum daneben (der Baum wird kleiner), Nachwuchs
gibt es also nur, wo Bäume mit Holz stehen und kein Gebäude nah ist.

## Katalog je Welt

Vorschläge, nach Kampagne geordnet. Fett ist, was ich als Nächstes bauen würde.

| Welt | Streudeko | Props | Kampagnengebäude |
|---|---|---|---|
| Dornwildnis (I.1) | Farne (gebaut), **Dornbüsche** als niedrige Sträucher, **Pilze** und Moospolster an Baumfüßen, umgestürzte Stämme | Lagerfeuer (gebaut), Sitzstamm (gebaut), **Jagdtrophäen** (Geweih am Pfahl), Fallen, Hochsitz, Knochen vor dem Bau der Wölfin | Hornposten (Wachturm mit Horn) |
| Spanwelt (I.2) | **Baumstümpfe** (gebaut), Spänehaufen, Sägemehl-Flecken im Boden | Holzstapel (gebaut), großes Feuer (gebaut), Schwertständer (gebaut), Karren, Hackklotz mit Axt, Pferch mit Zaun | Brandziele: Sägegruben, Pferche |
| Dornenwelt (I.5) | normale und magische Dornen, dürres Gras | Schleifspuren, Grabwerkzeug, Seilwinden | Grabungsgruben mit leeren Sockeln, zugewachsenes Dorf |
| Kahle Höhe (I.6) | dürres Gras, Flechten | Steinmännchen, Schriftsteine | Festung der Harpie, Totem im Steinring |
| Perlgrund (II.1) | Muscheln, Tang am Strand | Netze, Boote im Sand | versunkener Schrein |
| Glutpfad, Schlackenweg (III) | Schlackebrocken, glühende Risse im Boden | erkaltete Lavabomben, verbrannte Bäume | Wegtotems |
| Mondschale (IV.3) | helle Kiesel, Mondblumen (leuchten schwach) | Visionssteine | Schrein der Harpie |
| Spiegelmoor (IV.5, VI) | Schilf, Rohrkolben, Seerosen auf den Spiegelteichen | Stege, Laternen, Irrlichter | Ritualhügel |
| Stummwelt (VI.2) | Asche, tote Bäume | Ruinenstücke, umgestürzte Säulen | drei Siegel |

Querschnitt für alle Welten: Vögel oder Insektenschwärme über Wäldern und Wasser (Effekt wie
die Partikel der Gebäude), Wind in Gras und Farnen (Shader wie beim Gras), Tageszeit- und
Wetterstimmung je Mission über `WorldLook`.

## Reihenfolge

1. Dornwildnis fertig ausstatten: Dornbüsche, Pilze und umgestürzte Stämme sind gebaut
   (2026-12-21), ebenso die Tiere (Rehe mit Hirsch, Affen); offen sind Jagdtrophäen, Farne im
   Wind und eine Bodentextur Laubstreu unter den Bäumen.
2. Bodentexturen je Welt über `WorldLook` (Flecken im Terrain-Shader), weil sie die meiste Fläche
   bedecken und nichts kosten.
3. Für jede neue Welt zusammen mit ihrem Generator zwei Streupflanzen und drei Props bauen,
   ausgewählt aus dem Katalog oben.

## Offene Punkte

- Die Farne stehen auch in Lichtungen, die eine Mission frei räumt (`clear_trees`). Soll eine
  Lichtung auch frei von Farnen sein, braucht `clear_trees` ein `clear_around` für die
  Bodendeko, wie es die Props schon haben.
- Props haben keine Kollision; Einheiten laufen durch ein Lagerfeuer oder einen umgestürzten
  Stamm. Missionen setzen sie deshalb abseits der Wege. Was den Weg sperren soll, wird wie der
  Dornbusch eine Baumart (Sperre über `blocks`) oder ein Gebäude.
- Kampfeinheiten greifen den Dornbusch nicht an, nur Braves roden ihn und Feuer brennt ihn. Ein
  Angriff durch Krieger hieße, ihn zum neutralen Gebäude zu machen; das berührt rund 77 Stellen
  der Gebäude-Logik, die heute jeden fremden Stamm als Feind behandeln.
- Die Skirmish-Karten haben keine Farne (`fern_density` 0). Ob sie welche bekommen sollen, ist
  deine Entscheidung.
