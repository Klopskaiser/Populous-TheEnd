# Kampagne: die Welten

Stand 2026-12-20. Jede Mission spielt auf einer eigenen Welt; wiederverwendet wird nur, wo die
Geschichte es verlangt (Vorgabe 2026-12-20). Für 31 Missionen sind das 23 Welten: 16 neue (mit Nebeltal und Furtwacht) und
7 vorhandene Karten, jede genau einer Welt zugeordnet. Die Zuordnung der vorhandenen Karten
ist ein Vorschlag; wer lieber alles neu baut, ersetzt sie einzeln. Namen sind Vorschläge.

Technisch ist eine Welt heute ein Generator in `MapGenerator` (eine Funktion je Karte, mit Größe
und Startplätzen) und ein Aussehen in `WorldLook.for_map` (Himmel, Meer, Nebel). Gebäude,
Einheiten und Geländeänderungen setzt das Missionsskript. Geprüft ist das am Code nur so weit,
dass beide Stellen je Karte verzweigen. Die erste neue Welt, die Dornwildnis, ist seit
2026-12-20 gebaut: ein eigener Generator (`scripts/missions/worlds/`), ein Zweig in
`MapGenerator` und einer in `WorldLook`, dazu benannte Orte für das Missionsskript.

## Neue Welten (14)

| Welt | Missionen | Gelände und Aussehen | Wem gehört sie | Skirmish |
|---|---|---|---|---|
| **Dornwildnis** (gebaut) | I.1 | Wald, quer durch die Welt der Dornkamm mit zwei Pässen, Bau der Wölfin im Südwesten, Dorf Federhang auf einer Terrasse im Nordosten, Totemhügel; grün, dunstig. Steckbrief in `04_kampagne_1_woelfin.md` | Heimat der Wölfin; ein Dorf der Harpie | nein (zwei ungleiche Hälften) |
| **Spanwelt** (gebaut) | I.2 | Kahlschlag mit Baumstümpfen, sandige Grube in zwei Stufen mit dem großen Feuer, drei Sägewerke, Anhöhe im Nordosten, Sprungstein im Felsenring im Nordwesten; fahl, staubig | Arbeitswelt der Harpie | bedingt |
| **Dornenwelt** (bisher Steinhain) | I.5 | Dornenwildnis mit Aussichtshügel und zugewachsenem Dorf; im Norden, hinter einem Ring magischer Dornen, die Grabungsstätte mit drei leeren Gruben (2026-12-24) | Grabungswelt der Harpie | bedingt |
| **Kahle Höhe** | I.6 | grauer Fels ohne Bäume, Regen; im Norden die Festung der Harpie auf einer Hochfläche mit dem einzigen Wald, ganz im Südosten eine weite Mulde für die Siedlung, abseits ein Totem; 432 Zellen, die anderen Missionswelten haben 288 (2026-12-24) | Festungswelt der Harpie | nein |
| **Perlgrund** | II.1 | flaches, helles Meer mit vielen Sandinseln und Sandbänken, ein versunkener Schrein | niemandem | nein |
| **Totemgrund** | II.3, III.3 | Ring aus drei alten Totems; eine Seite Lagune, eine Seite Ascheebene, dazwischen ein Damm | neutral, umkämpft | ja, mit Totem-Haltepunkten als eigenem Modus |
| **Himmelsspiegel** | II.5, IV.4, V.5 | weite, spiegelglatte Lagune mit vier Untiefen, flaches Ufer ringsum; Sternenhimmel | Ritualwelt der Lamia | ja (nach II.5 mit vier Inseln) |
| **Glutpfad** | III.1 | schwarzer Basalt, Lavaströme mit wenigen Brücken, glühender Himmel | niemandem | nein |
| **Schlackenweg** | III.4 | langer, schmaler Landstreifen zwischen Lavafeldern, vier Wegtotems | Grenzland der Echse | nein |
| **Mondschale** | IV.3 | kleine, kahle Schale aus hellem Stein, Schrein in der Mitte, drei Visionssteine; Nacht, großer Mond | Schrein der Harpie | nein |
| **Spiegelmoor** | IV.5, VI.1, VI.4 | Moor mit Spiegelteichen, Ritualhügel in der Mitte, Stege und Inseln; violetter Dunst | Heimat der Fuchsmagierin | ja |
| **Kliffgang** | V.3 | lange Schlucht mit Seitenschluchten und drei Felsüberhängen | niemandem | bedingt (zwei Enden, ein Weg) |
| **Stummwelt** | VI.2 | grau, baumlos, Ruinen der ersten Götter, drei Siegel hintereinander | tot | nein |
| **Weltennabel** | VI.5 | Mitte des Sonnensystems: runde Terrasse mit sechs Steinen außen und vier Bindekreisen innen; schwarzer Himmel, in dem die Welten verlöschen | niemandem | ja, als Schaukarte |

Dazu seit 2026-12-23 **Nebeltal** (I.3), gebaut statt der Karte „Große Insel“: Waldtal zwischen zwei Hügelarmen, Pass im
Nordwesten, Ausgang im Südosten, altes Totem am Weg; gehört niemandem, eignet sich für eine Basis.

Dazu seit 2026-12-23 **Furtwacht** (I.4), gebaut statt der Karte „Flusstal“: Fluss von Ost nach West mit zwei Furten, im Osten
der Berg mit Quelle, Wasserfall und schmalem Pfad, zwei Basen am Nordufer, Lagerplatz im Süden; gehört der Harpie.

## Vorhandene Karten als Welten (7)

| Welt | Karte | Missionen | Warum sie passt |
|---|---|---|---|
| **Hütergrund** | Seenland | II.2 | See in der Mitte, das Totem der Hüter am Ufer |
| **Tausendbecken** | Inselreich | II.4 | vier Inseln ohne Landverbindung: Landbrücken und Luftschiffe der Jäger, Absinken der Lamia |
| **Aschenschüssel** | Vulkanwelt | III.2 | einzige Karte mit Totem-Regeln; Heimat der Echse |
| **Sonnenstufe** | Plateau | III.5, V.4 | Hochflächen mit harten Klippen und schmalen Rampen: erst Belagerung, dann Rettung über Landbrücken |
| **Stillwinkel** | Insel | IV.1, IV.2 | klein und abgelegen, wie der Stamm der Feenkönigin |
| **Hochhorst** | Vier Rampen | V.1, V.2 | hohe Plattformen, lange Rampen, sonst Meer: Ritual auf der eigenen Plattform, Sprungkreis auf der nächsten |
| **Vortor** | Kontinent | VI.3 | zwei Bergrücken mit vier Pässen: dort lassen sich Göttinnen aufhalten |

Hochhorst geht in V.2 unter. Die Karte „Vier Rampen“ bleibt im Skirmish trotzdem bestehen.

## Wo wiederverwendet wird, und warum

| Welt | Zum zweiten oder dritten Mal in | Grund |
|---|---|---|
| Totemgrund | III.3 | Dieselbe Schlacht von der anderen Seite. |
| Himmelsspiegel | IV.4, V.5 | Der Platz, den man als Lamia gebaut hat, wird erst sabotiert, dann von der Sternengöttin verwüstet. |
| Sonnenstufe | V.4 | Der Ritualplatz der Echse, jetzt mit Sonnengöttin. |
| Stillwinkel | IV.2 | Der Angriff trifft das Zuhause, das man gerade erweitert hat. |
| Hochhorst | V.2 | Dieselbe Welt, Minuten nach dem Ritual. |
| Spiegelmoor | VI.1, VI.4 | Nach der Sabotage; später steht hier das Totem für das vierte Ritual. |

Das sind acht Wiederverwendungen bei 31 Missionen. Jede zeigt den Ort verändert: gebaut,
angegriffen, sabotiert, verwüstet. Wer noch seltener wiederverwenden will, kann am ehesten VI.1
auf eine eigene Welt legen; bei den anderen ginge der Witz der Szene verloren. Kampagne I
verwendet seit 2026-12-20 keine Welt zweimal.

## Steckbrief je Welt

Bevor eine Welt gebaut wird, legt ein kurzer Steckbrief fest:
- Kantenlänge (vorhanden sind 144, 288 und 432 Zellen) und ob der Rand Meer oder Leere ist,
- Geländeform: Höhenstufen, Klippen, Wasser, Lava, Engstellen,
- Aussehen: Himmel, Farbe von Meer und Nebel, Baumarten (Tanne, Laubbaum, Bambus, Palme),
- feste Orte für das Missionsskript (Start, Ziel, Totems, Kreise) als benannte Punkte,
- ob und mit wie vielen Startplätzen sie in den Skirmish übernommen wird; dafür braucht sie
  gleichwertige Startplätze, die eine Missionswelt nicht haben muss.

Missionswelten dürfen kleiner und einseitiger sein als Skirmish-Karten. Glutpfad, Mondschale
und Stummwelt sind Wege mit Anfang und Ende und kommen mit 144 Zellen aus. Die Dornwildnis hat
288 bekommen: mit 144 lagen Bau, Kamm, Lager und Dorf zu dicht beieinander.
