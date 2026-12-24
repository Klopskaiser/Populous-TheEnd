# Populous — The End

Ein Echtzeit-Strategiespiel über einen Stamm und seine Schamanin, gebaut mit **Godot 4.7** und
GDScript. Du ziehst Hütten hoch, bildest deine Leute aus, sammelst Mana und formst mit Zaubern die
Welt um: eine runde Scheibe im All, von deren Rand das Meer in die Leere fällt.

Das Spiel ist in Entwicklung. Skirmish und Szenarien sind spielbar, die Kampagne wächst Mission für
Mission. Oberfläche und Dokumentation sind deutsch.

<p align="center">
  <img src="docs/bilder/schamanin_werewolf.png" width="130" alt="Werwölfin">
  <img src="docs/bilder/schamanin_harpy.png" width="130" alt="Harpie">
  <img src="docs/bilder/schamanin_fox_mage.png" width="130" alt="Fuchsmagierin">
  <img src="docs/bilder/schamanin_lamia.png" width="130" alt="Lamia">
  <img src="docs/bilder/schamanin_dragon_maid.png" width="130" alt="Drachenmaid">
  <img src="docs/bilder/schamanin_fairy_queen.png" width="130" alt="Feenkönigin">
</p>

## Was dich erwartet

- **Eine Welt, die sich verformen lässt.** Landbrücken, Vulkane, Erdbeben und Absenkungen verändern
  das Gelände dauerhaft. Wer ins Wasser gerät, ertrinkt.
- **Sechs Schamaninnen** mit eigenen Gaben: Werwölfin, Harpie, Fuchsmagierin, Lamia, Drachenmaid und
  Feenkönigin.
- **19 Zauber**, vom Feuerball über Tornado und Hypnose bis zur Stampede.
- **Vier Goleminnen**, die auf dem Schlachtfeld zu Gigantinnen heranwachsen, jede auf ihre Weise:
  durch Kills, durch Nachwuchs und Holz oder durch Opfer.
- **Wirtschaft aus Holz und Mana.** Braves fällen Bäume, bauen und bewohnen Hütten. Wälder wachsen
  nach und breiten sich aus; das Sägewerk macht aus Holz Bretter für schweres Gerät.
- **Fahrzeuge** wie Katapult, Feuerramme, Luftschiff, Bolzenwerfer und Dampfpanzer.
- **Lebendige Karten** mit wilden Tieren, die man jagen kann, und auf Wunsch mit Nebel, Regen und
  Sturm.

<p align="center">
  <img src="assets/handbook/hut.png" width="150" alt="Hütte">
  <img src="assets/handbook/temple.png" width="150" alt="Tempel">
  <img src="assets/handbook/steam_tank_crossbow.png" width="150" alt="Bolzenwerfer Ausf. B">
  <img src="assets/handbook/airship.png" width="150" alt="Luftschiff">
</p>

## Spielmodi

| Modus | Inhalt |
|---|---|
| **Skirmish** | Gegen ein bis drei KI-Stämme auf neun Karten. Wesen und Schamanin jeder KI sind wählbar. |
| **Kampagne** | Ein Sonnensystem aus Scheibenplaneten, je Schamanin sechs Missionen geplant. Gebaut sind die ersten vier der Werwölfin: „Gejagt“, „Funkenflug“, „Unter eigenem Dach“ und „Die Hintertür“. |
| **Szenarios** | Überleben gegen Wellen von Gegnern (auch endlos, auf großer Karte oder mit Goleminnen), Fahrzeugszenarien und eine Startmission. |

## Starten

Fertige Builds gibt es noch nicht, das Spiel läuft aus dem Godot-Projekt.

1. [Godot 4.7](https://godotengine.org/download) herunterladen (Standardversion, kein .NET nötig).
2. Das Repository klonen:

   ```
   git clone https://github.com/Klopskaiser/Populous-TheEnd.git
   ```

3. In Godot `project.godot` importieren und mit **F5** starten. Beim ersten Öffnen importiert Godot
   alle Assets, das dauert einen Moment.

Oder über die Kommandozeile, im Projektordner (`godot` steht für den Pfad zur Godot-Exe):

```
godot --headless --import
godot
```

Den Import nach jedem `git pull` wiederholen, sonst fehlen neue Skripte und Assets.

## Steuerung

| Eingabe | Wirkung |
|---|---|
| Linksklick, Ziehen | Auswählen |
| Rechtsklick | Befehl: laufen, angreifen, fällen, jagen, betreten |
| Umschalt + Rechtsklick | Befehl anreihen |
| W A S D, Q / E, Mausrad | Kamera bewegen, drehen, zoomen |
| F | Angriffsbewegung |
| B / L | Holz fällen / Tiere jagen in einem Rechteck |
| P | Patrouille an/aus |
| H, R, Entf | Hütte bauen, Gebäude drehen, Gebäude abreißen |
| V | Große Golemin hinsetzen oder aufstehen lassen |
| G | Reichweiten anzeigen |
| 1 bis 0 und weitere Tasten | Zauber |
| F5 / F8 | Schnell speichern / laden |
| Esc | Pausenmenü |

Die meisten Tasten lassen sich unter *Optionen › Steuerung* ändern. Die vollständige Liste, alle
Gebäude, Einheiten und Zauber sowie der Technologiebaum stehen im **Handbuch** im Hauptmenü.

## Entwicklung

```
godot --headless --quit                                        # Ladecheck
godot --headless -s res://tests/run_tests.gd                   # alle Tests, Exit-Code 0 = grün
godot --headless -s res://tests/run_tests.gd -- only=mission   # nur passende Testdateien
godot -- skirmish=3                                            # direkt in eine Partie gegen drei KIs
```

| Ordner | Inhalt |
|---|---|
| `scenes/`, `scripts/`, `shaders/` | Das Spiel: Szenen, GDScript, Shader |
| `assets/` | Sprites, Modelle, Texturen, Audio |
| `tests/` | Testsuite, dazu Diagnosen (`diag_*`) und Messungen (`benchmark_*`) |
| `tools/` | Bauketten für Figuren, Gebäude, Fahrzeuge, Texturen und Stimmen |
| `docs/`, `plans/` | Spezifikation, Kampagnenkonzept, Phasenpläne |

Zum Weiterlesen:

- [Spielspezifikation](docs/game_spec.md): was gebaut wird und warum
- [Werteübersicht](docs/game_mechanics.md): Einheiten, Gebäude und Zauber in Zahlen
- [Kampagne](docs/kampagne/00_roadmap.md): Geschichte und Fahrplan der Missionen
- [Phasenübersicht](plans/00_overview.md): Stand der Entwicklung
- [Asset-Konventionen](assets/README.md): eigene Sprites, Modelle und Sounds einsetzen
- [CLAUDE.md](CLAUDE.md): Architektur und Konventionen im Code

## Lizenz

Der Quellcode steht unter der [Apache License 2.0](LICENSE).

Dies ist ein nicht kommerzielles Fanprojekt, inspiriert von *Populous: The Beginning*. Es steht in
keiner Verbindung zu Electronic Arts oder Bullfrog Productions.
