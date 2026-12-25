# Projekt: Populous-TheEnd (Godot-RTS)

> ⚠️ **Sonderfall – kein proALPHA/ABL.** Godot-4-Spielprojekt (GDScript). Hier gilt **nicht**:
> ABL-/OOABL-Quellen und -Coderichtlinien, PROPATH/`propath.txt`/`.propath`,
> „Kundenanpassung vor Standard", **MCP-Server** (`lit-studio`, `lit-dev`, `ProalphaGate` u. a.
> nicht aufrufen — kein Compile/Check/Format über MCP). Die übrigen globalen Regeln der
> Benutzer-`CLAUDE.md` bleiben; Erkenntnisse zu diesem Projekt bleiben auf dieses Projekt
> beschränkt. Verifikation über die Godot-CLI (§6).

## 1. Überblick

Echtzeit-Strategiespiel mit Stamm und Schamanin, **Godot 4.7**, GDScript. Nur **Skirmish**
(1 Spieler gegen KI, dazu Überleben-Szenarien), keine Kampagne. Kernschleife: Hütten →
Bevölkerung → Mana, Braves zu Kampfeinheiten ausbilden, mit Schamanin, Zaubern, Fahrzeugen und
Golems den Gegner vernichten. Welt: runde Scheibe im All mit zur Laufzeit verformbarem
Heightmap-Terrain; Gebäude als 3D-Modelle, Einheiten als Billboard-Sprites (Golems und
Fahrzeuge 3D).

## 2. Wo steht was

| Datei | Inhalt |
|---|---|
| `docs/game_spec.md` | **Spezifikation — maßgeblich für *was* gebaut wird:** §3 Grafik & Rendering, §4 Einheiten & Steuerung (inkl. Golems, Fahrzeuge), §5 Gebäude & Wirtschaft, §6 Magiesystem & Karten, §7 Skirmish-KI, Siegbedingungen, Überleben, §11 Spielstand & Statistik. Groß (~150 KB): gezielt per Überschrift/Grep lesen. |
| `docs/game_mechanics.md` | Knappe Werteübersicht |
| `scripts/core/balance.gd` | Alle Balance-Konstanten (`Balance.*`) — die Werte-Quelle |
| `plans/00_overview.md` | Phasenstatus, Arbeitsanweisung, Teststrategie, bekannte Godot-Risiken |
| `plans/<nn>_*.md` | Phasenpläne, z. B. `10l_golem_sitting.md` (Sitzen, Krebsgang, Clipvertrag) |
| `plans/PROGRESS.md` | Ist-Stand je Phase, Erkenntnisse, Messungen. **Sehr groß (~900 KB): nie ganz lesen, gezielt durchsuchen.** |
| `plans/bugs_backlog.md` | Offene Fehler |
| `assets/README.md` | Asset-Slots und Dateinamen (Sounds, Modelle, Sprites) |
| `tools/fahrzeuge/LIESMICH.md`, `tools/gebaeude/LIESMICH.md`, `tools/sprites/LIESMICH.md` | Baukette der Fahrzeugmodelle und der eigenen Gebäudemodelle; Prüfen/Angleichen der Einheiten-Sprites |

## 3. Engine & Befehle

- **Godot 4.7 stable**, Exe: `C:\Users\johannes.wutzke\Downloads\Godot_v4.7-stable_win64.exe\Godot_v4.7-stable_win64.exe`
  (der äußere Eintrag `…win64.exe` ist ein **Ordner**, die Exe liegt gleichnamig darin). Wird
  sie verschoben, nur hier anpassen.

```powershell
$GODOT = 'C:\Users\johannes.wutzke\Downloads\Godot_v4.7-stable_win64.exe\Godot_v4.7-stable_win64.exe'

& $GODOT --path D:\game\Populous-TheEnd --editor                      # Editor
& $GODOT --path D:\game\Populous-TheEnd                               # Spiel starten
& $GODOT --path D:\game\Populous-TheEnd --headless --import           # Assets/Klassen-Cache importieren
& $GODOT --path D:\game\Populous-TheEnd --headless --quit             # Ladecheck (maßgeblich)
& $GODOT --path D:\game\Populous-TheEnd --headless --check-only --script <pfad>.gd   # Syntax einer Datei
& $GODOT --path D:\game\Populous-TheEnd --headless -s res://tests/run_tests.gd       # Testsuite, Exit 0 = grün
```

- **Direktstart-Argumente** nach `--`: `skirmish=3`, `survival`, `survival_endless`,
  `survival_large`, `survival_golems`, `personalities=aggressive,economic,defensive`;
  Spielstand-Rundlauf `-- skirmish=3 save-roundtrip=240 roundtrip-run=120` (Exit 0 = identisch,
  Details `docs/game_spec.md` §11).
- **Diagnose-/Messskripte** liegen als `tests/diag_*.gd` und `tests/benchmark_*.gd` neben den
  Tests. Optik-Diagnosen (`diag_*_look.gd`, `diag_golem_sit.gd`, `diag_construction_look.gd`)
  **ohne** `--headless` laufen lassen. Golemwerte: `tests/diag_golem_attack_table.gd`,
  `diag_golem_values.gd`, `diag_demon_golem_values.gd`; volle KI-Partie: `tests/diag_ai_match.gd`.

## 4. Architektur-Stolpersteine

Kurzfassung — Details und Begründungen in `docs/game_spec.md` und `plans/PROGRESS.md`.

- **Scheibenwelt:** `NavGrid.update_region()` ist der **einzige** Solidity-Writer; die
  Scheibenmaske sitzt in `TerrainData.is_walkable()`/`is_grass()`. `get_height()` clampt und
  liefert draußen die Randhöhe — „gibt es hier Boden?" fragt `has_ground(x, z)`.
- **Licht:** Ambient bleibt `AMBIENT_SOURCE_COLOR`, sonst wird die Karte unlesbar dunkel.
- **Determinismus:** der Testrunner setzt je Datei `seed(TestBase.TEST_SEED)`. Optik- und
  Renderpfade würfeln nicht mit `randf()` (z. B. Idle-Zeitpunkt gehasht), damit der RNG-Strom
  der Tests unberührt bleibt.
- **Bevölkerung:** einziger Schalter ist `Unit.counts_population` (Fahrzeuge und Golems
  `false`); der Hardcap `Balance.TRIBE_MAX_UNITS` (1000) zählt trotzdem alle Einheiten.
- **Buffs:** Auren haben keinen Timer (`set_aura_buffs`, Replace-Semantik je Tick); befristete
  Buffs zählen im eigenen Tick herunter. Einheiten mit Buff-Arbeit verweigern den SoA-Hold.
- **SoA/Kampf-Kernels:** gehaltene Einheiten überspringen ihren Objekt-Tick; die Kernels
  schreiben `position` direkt — `_snap_to_ground()` ist kein Backstop.
- **Zauber:** die Ladung ist mit dem Wind-up verbraucht; verzögerte Effekte zündet
  `Spell.DelayedEffect`. Kein Zauber unter 9 m Reichweite.
- **Golems:** Stufenschalter über `tramples()` / `is_giant()` / `has_lifetime()` /
  `is_full_size()`, Statur über `model_file()` / `model_scale()` / `body_half_width()`;
  Dämonen- und Genesisgolem erben von `Golem`. Angriffswerte in
  `Balance.GOLEM_STAND_ATTACKS` / `GOLEM_SIT_ATTACKS`.

## 5. Struktur & Konventionen

```
project.godot
scenes\     main.tscn, terrain, ui, units, buildings
scripts\    core (GameState, Balance, NavGrid, MapGenerator, SaveGame …), units, buildings,
            spells, ai, ui
shaders\    Terrain, Wasser, Wasserfall, Lava, Tornado, Sternenhimmel
assets\     Sprites, Modelle (.glb), Texturen, Audio
tests\      run_tests.gd, test_base.gd, test_*.gd, diag_*.gd, benchmark_*.gd
docs\  plans\  tools\
```

- **UI-Sprache Deutsch;** Code, Identifier, Datei- und Klassennamen **Englisch**.
- GDScript typisiert (`var health: int = 100`, `func take_damage(amount: int) -> void`),
  `snake_case` für Variablen/Funktionen/Dateien, `PascalCase` für Klassen/Nodes.
- Godot-Idiome: Signals zur Entkopplung, Szenen-Komposition statt tiefer Vererbung,
  `class_name` für Basisklassen (Unit, Building, Spell).
- Balance-Werte als Konstante in `balance.gd`, nicht verstreut im Code.
- Tests erben von `TestBase` (`tests/test_base.gd`) und prüfen mit `check(cond, msg)` — kein
  `assert()` (in Release-Builds wirkungslos).
- Kleine, gezielte Änderungen; bestehende Muster wiederverwenden; keine unnötigen Refactorings.

## 6. Verifikation

- Nach Skript-Änderungen: **Ladecheck** `--headless --quit` und Output auf Fehler prüfen.
  `--check-only` kennt keine Autoloads und meldet bei `GameState`/`Events` fälschlich
  „Identifier not found".
- Logik-Änderungen: **Testsuite** (`run_tests.gd`); betroffene Tests gezielt ergänzen.
- Optik/Bedienung: Spiel bzw. Optik-Diagnose starten; was nur manuell prüfbar ist, als
  ausstehende Nutzerprüfung nennen.
- Nach `git pull` auf einem anderen Rechner einmal `--headless --import`: der Klassen-Cache
  in `.godot\` ist nicht im Repo, neue `class_name`-Skripte fehlen sonst („Could not find
  type …", Folgefehler wie Minimap-`nil`, weil `Main._ready` nie durchläuft).
  Der Import läuft in einem Thread (`import/use_multiple_threads=false` in `project.godot`): mit
  mehreren stürzt Godot 4.7 dabei gelegentlich ab. Hilft es nicht, den Import wiederholen.
- Keine erfolgreiche Prüfung behaupten, die nicht lief; Gründe für ausgelassene Checks nennen.

## 7. Doku pflegen

- **Neue Nutzervorgaben und geänderte Mechaniken/Werte** in `docs/game_spec.md` im passenden
  Abschnitt nachtragen (Datum, Code-Bezeichner) — **nicht** in diese Datei. Sie bleibt ein
  kurzer Arbeitsleitfaden.
- Nach einer Phase oder größeren Erweiterung `plans/PROGRESS.md` ergänzen und die Checkbox in
  `plans/00_overview.md` setzen (Schritt 7 der Arbeitsanweisung dort).
- Bei Balance-Änderungen `docs/game_mechanics.md` mitziehen.
