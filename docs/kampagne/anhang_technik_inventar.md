# Technik-Inventar Missionssystem (Populous-TheEnd, nur gelesen)

Basis: `D:\game\Populous-TheEnd\scripts\...`. Nichts geändert, nichts gestartet. Was unter 3 und 4 steht, ist Einschätzung aus dem Code, nichts davon ist ausprobiert.

## 1. VORHANDEN

- **Modus-Gerüst:** `MatchConfig.Mode` plus Fabrikmethoden (`core/match_config.gd`). `Main._ready()` verzweigt per `match config.mode` auf `_setup_skirmish`, `_setup_survival`, `_setup_golem_survival`, `_setup_test_chamber`, `_setup_vehicle_battle`, `_setup_menu_battle`. `to_dict`/`from_dict`, `can_save()`, `tribe_count()`, `has_shaman(tribe_id)` existieren.
- **Handgesetzte Startaufstellung:** `Main._place_chamber_buildings(tribe, [[scene, cell], …])`, `_place_site_near`, `_spawn_shaman_near`, `_spawn_braves_near`, `_fill_huts`, `_max_out_huts`, `_crew_vehicle_full`, `_spawn_chamber_army`, `_spawn_grown_golem(tribe, cell, nav, height)`, `_ensure_trees_near`, `_chain_rally_points`.
- **Wellen:** `SurvivalMode` mit Reglern `endless`, `wave_interval`, `first_wave_delay`, `growth_mult`, `linear_first/step`, `all_fronts`, `guardians`. Dazu Signal `wave_spawned`, `find_spawn_cells`, `save_state`/`load_state`. Der Wellenstamm hat weder KI noch Gebäude.
- **Sieg/Niederlage:** `GameState.start_win_tracking`, `set_defeat_exempt`, `check_defeats`, `declare_draw`, Signale `tribe_defeated`/`match_ended` (`DRAW = -2`). `EndScreen.victory_subtitle` ist setzbar.
- **Wächter-Muster:** `SurvivalMode.guardians` — Niederlage erst, wenn die benannten Einheiten tot sind.
- **Totem:** Gebäude `Totem` zählt nur `Tribe.totem_sacrifices`, ist unverwundbar und hat `set_mood`. `TotemWorld` liefert Uhr je Stamm, `erupt(at)` als Vulkan ohne Besitzer (`NEUTRAL_TRIBE = -1`), `smooth_center` und Signale `sacrificed`/`unrest_started`/`erupted`. HUD-Vorlagen: `TotemHud`, `SurvivalHud`.
- **Events-Bus (`core/events.gd`):** `unit_died`, `unit_converted`, `building_destroyed`, `building_completed`, `unit_trained(kind,pos)`, `spell_cast(spell_id,pos)`, `spell_cast_started`, `stockpile_changed`, `population_changed`, `terrain_deformed`, `golem_overdrive_complete`.
- **Zähler:** `Tribe.kills_other`, `kills_by_golems`, `units_lost`, `ritual_sacrifices`; `Unit.note_harm` merkt den Verursacher.
- **Zauber:** `Tribe.set_spells(Array)` nimmt beliebige Teilmengen, `Spell.charges` ist direkt setzbar, `TribeCommands.cast_spell` geht über die Schamanin. Effekte ohne Schamanin laufen über `Spell.execute(tribe, target, ctx)` und `TerrainMorph` (Muster `TotemWorld.erupt`, `WorldBreak`).
- **Bausperre:** `Tribe.BUILDING_PREREQUISITES` und `building_unlocked(kind)` werden in `TribeCommands.place_building`, `Sidebar._refresh_gated_build_buttons` und der KI geprüft.
- **Skript-Treiber als Vorlage:** `MenuBattle` (Nachschub, zaubernde Schamaninnen ohne `AIController`), `WorldBreak` (Phasen, `CameraRig.glide_to`, Riss per `TerrainMorph`).
- **Passive Stämme:** Die Startmission läuft ohne `AIController`, Rot ist eine statische Basis.
- **Stämme und Schamaninnen:** vier Farben in `Unit.TRIBE_COLORS`. Alle sechs Arten sind in `ShamanKind` angelegt; `DRAGON_MAID` und `FAIRY_QUEEN` sind seit 2026-12-19 im Skirmish wählbar, aber noch ohne Gaben (nicht in `WITH_BOONS`).
- **Spielstand:** `GameSnapshot.capture` hängt Szenario-Blöcke optional an (`"survival"`, `"totem_world"`), `Main._setup_from_save` baut sie wieder auf. Ein Block `"mission"` passt in dasselbe Muster.
- **Sonstiges:** `Main._notify(text)` für eine kurze Einblendung, Menüseite `MainMenu._build_campaign_page()` (bisher nur „Startmission“), `GameSettings` als ConfigFile-Muster (`user://settings.cfg`).

## 2. LÜCKEN

- **Bündnisse:** nicht gefunden. Feind heißt überall `tribe_id != tribe_id`, rund 110 Stellen in 25 Dateien, dazu die Bitmaske in `UnitManager.get_enemy_candidates` (`enemy_mask`). Ansatzpunkt wäre eine zentrale Feindmaske je Stamm; die Maske im Raster existiert schon.
- **Mehr als vier Stämme:** `Main._ready` indiziert `TRIBE_COLORS[i]` direkt, die Sidebar baut Balken je Farbe, die Rastermaske trägt höchstens acht (`& 7`). Sechs Schamaninnen plus Golem-Stamm sind sieben.
- **Zwei Schamaninnen in einem Stamm:** `Tribe.shaman` ist eine einzelne Variable, `add_unit` überschreibt sie. Aussehen und Gaben hängen an `Tribe.shaman_kind`. Kein Ansatzpunkt außer Umbau auf Einheitenebene.
- **Trigger und Zonen:** nicht gefunden. Ansatz: Polling in einem Missions-Node über `UnitManager.get_units_in_radius`.
- **Zielanzeige, Timer-UI, Briefing, Sprechblasen:** nicht gefunden. Es gibt nur `_notify`, die beiden HUDs als Vorlage und den Endbildschirm.
- **Missionssperre für Gebäude:** `BUILDING_PREREQUISITES` ist eine Konstante. Ansatz: Stammesfeld `locked_buildings` in `building_unlocked()` — UI, Befehl und KI greifen dann sofort. Die Buttons ohne `requires` sind allerdings nicht in `_gated_build_buttons`.
- **Missionssperre für Zauber:** Die Logik geht über `set_spells`. Die Zauberleiste wird aber statisch aus `Sidebar.default_spell_entries()` gebaut; Ausblenden fehlt.
- **Fahrzeugsperre:** nur `Tribe.produce_*` und `max_*`, vom Spieler umschaltbar; harte Sperre fehlt.
- **Kampagnenfortschritt:** nicht gefunden. Ansatz: ConfigFile wie `GameSettings`.
- **Handgebaute Karten:** `MapGenerator.generate()` kennt nur prozedurale `_gen_*` je `map_id`, kein Laden aus Datei. Ansatz: `GameSnapshot.apply_terrain` setzt bereits ein Höhenfeld ein; für Missionen reichen bestehende Karten plus `TerrainData.raise_area`/`raise_line`.
- **Holz je Stamm:** existiert nicht. `Events.stockpile_changed` meldet die Gesamtsumme der Stapel. Ansatz: `WoodPileManager.wood_near_positions` wie in `Sidebar._refresh_wood_near_base`, oder Depotbestand.
- **Signale ohne Stamm:** `spell_cast` trägt keinen Stamm, `unit_converted` keinen alten Stamm.
- **KI passiv oder skriptgeführt:** kein Schalter in `AIController.tick_ai`. Es gibt nur ganz weglassen oder `AIPersonality`-Felder (`first_wave`, `spell_raids`, `guard_base`, …). `AIGolems` hängt am `AIController`.
- **Steigendes Wasser:** `TerrainData.SEA_LEVEL` ist eine Konstante.
- **Speicherbarkeit und Karte:** `can_save()` und die `map_id`-Wahl in `Main._ready` kennen nur Skirmish und Survival.

## 3. AUFWAND

| Baustein | Größe | Begründung |
|---|---|---|
| X Holz in T Minuten | S–M | Zählregel über `wood_near_positions`, dazu Timer und HUD; Wellen parallel aus `SurvivalMode`. |
| T Minuten gegen Wellen überleben | S | `SurvivalMode` plus Zeitsieg statt Wellenzahl. |
| A nach B ohne Eskorte | S | Radiusabfrage auf Schamanin oder Einheiten. |
| A nach B mit Eskorte | M | Zusätzlich Wächter-Muster und ein Marker im Gelände. |
| Ohne Basisbau | S | Feste Truppe über die Spawn-Helfer, Bau-Tab sperren. |
| Totem anbeten oder halten | M | `Totem` zählt schon; `TotemWorld` hängt an `MapGenerator.has_totems` und Vulkanfunktionen und braucht eine neutrale Variante. |
| Zauber N-mal oder auf Ziel | S | `Events.spell_cast` plus Positionsprüfung; der Stamm fehlt im Signal. |
| Gebäude oder Einheit beschützen | S | `building_destroyed`/`unit_died` plus Wächter-Muster. |
| N Feinde bekehren | S | `unit_converted` zählen. |
| Feindliche Schamanin N-mal besiegen | S | `unit_died` mit `unit_kind() == &"shaman"`; der Respawn läuft schon. |
| Neutrale, passive KI | S–M | Stamm ohne `AIController` geht, bleibt aber feindlich. |
| Verbündete KI | L | Feindlogik liegt verstreut und in den SoA-Kernels. |
| Zwei oder mehr Schamaninnen beim Spieler | L | `Tribe.shaman`, Zauberleiste, Portrait und Gaben hängen am Stamm. Billiger wäre ein verbündeter Stamm, der aber Bündnisse braucht. |
| Boss-Golemin „herrenlos“ | M | Eigener Stamm ohne KI wie der Wellenstamm, `_spawn_grown_golem`, `has_lifetime()` abschalten. Phasen als Skript; Sitzen und Aufstehen liegt in `AIGolems`. |
| Golemin eskortieren | S–M | `guardians` existiert, dazu eine Zielzone. |
| Fahrzeug-Konvoi | M | `_setup_vehicle_battle` als Vorlage; Wegpunktfolge und Ankunftsprüfung sind neu. |
| Terrain-Rätsel | M | Die Zauber existieren; es braucht Kartenzuschnitt, eine Zielzone und einen Schutz vor Sackgassen. |
| Lava als Zeitdruck | M | `TotemWorld.erupt` und `VolcanoZone` nach Zeitplan. |
| Steigendes Wasser | L | Meeresspiegel konstant; Ersatz wäre flächiges Absenken per `TerrainMorph` (M). |
| Welt zerbricht | S–M | `WorldBreak` ist fertig, aber an Golem und Remis gekoppelt. |
| Nur bestimmte Zauber und Gebäude | S–M | `set_spells` und ein Sperrfeld in `building_unlocked`; die Sidebar muss ausblenden. |
| Kampagnenfortschritt | M | ConfigFile, Menüseite, Freischaltungen in die Mission. |
| Briefing | S | Textseite vor dem Start. |
| Sprechblasen im Spiel | M | Neue UI mit Warteschlange und Auslösern. |

## 4. VORSCHLAG

**Stufe 1 — erste Mission läuft:**
- `MatchConfig.Mode.MISSION` (hinten anhängen, die Nummern sind gespeichert) plus `mission_id`, in `to_dict`/`from_dict`, `can_save`, `mode_label`, `tribe_count` und der `map_id`-Wahl.
- `MissionDef` als GDScript-Resource oder Dictionary je Mission unter `scripts/missions/`. Felder: `map_id`, `tribes` (Schamanin, KI ja/nein, Persönlichkeit), `setup` (Gebäude- und Einheitenlisten im Format von `_place_chamber_buildings`), `allowed_spells`, `locked_buildings`, `objectives`, `briefing`.
- `MissionDirector extends Node` nach dem Vorbild `SurvivalMode`: `setup()`, `tick()`, `save_state()`/`load_state()`. Eingehängt in `Main` als `_setup_mission()`, in `SnapshotContext`/`GameSnapshot` als Block `"mission"`.
- `Objective`-Basisklasse (`start`, `tick`, `is_done`, `is_failed`, `text`) mit ersten Typen `ReachZone`, `Survive(time)`, `DestroyTribe`, `Protect`.
- Missionssieg über eine neue öffentliche Methode an `GameState` neben `declare_draw()`; der Stamm-Check wird per `set_defeat_exempt` ausgesetzt.
- `MissionHud` als Kopie von `SurvivalHud` (Zielliste, Timer), eine Briefing-Seite im Menü.

**Stufe 2:** Wellen und Zeitplan (`SurvivalMode` als Kindknoten mit eigenem Stamm), Ziele `GatherWood`, `CastSpell`, `Convert`, `KillShaman`, `TotemSacrifice`, die Sperrfelder am Stamm samt Sidebar-Ausblendung, `CampaignProgress` als ConfigFile und die Kampagnenseite mit Freischaltungen.

**Stufe 3:** Ereignisliste (`at_time` oder `on_objective` → `spawn`, `erupt`, `morph`, `dialog`, `camera`), Sprechblasen, Boss-Golemin mit Phasen, Konvoi-Wegpunkte, neutrale Totems.

**Stufe 4 (Finale):** Bündnisse über eine zentrale Feindmaske, mehr als vier Stämme, erst danach mehrere Schamaninnen auf Spielerseite.