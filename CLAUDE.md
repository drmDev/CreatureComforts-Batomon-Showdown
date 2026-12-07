# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## What this is

Creature Comforts is a Godot 4 / GDScript quality-of-life mod for Batomon Showdown, loaded by the community Mod Loader. It adds HUD panels, reminders, trinket tracking and combat stats; it never changes game balance or mechanics. There is no `project.godot`: the repo folder is the mod itself (`Batomon Showdown\Mods\CreatureComforts\`), and scripts reference game code via `res://game/...` paths that only exist at runtime inside the game.

## Commands

Run from the repo root (PowerShell). Each script pins `C:\Code\Godot\Godot_v4.7.2-stable_win64_console.exe` in a `$Godot` variable.

```powershell
.\dev\gdchecks.ps1          # parse-check changed .gd files (+ dependents); -All for every file
.\dev\run_tests.ps1         # headless unit tests (godot --headless --script tests/run_tests.gd)
.\dev\asciicheck.ps1        # fail on any non-ASCII byte in shipped files; -Paths a.gd,b.txt to limit
.\dev\package_release.ps1 -Notes "..."   # builds dist/CreatureComforts-<ver>.zip + dist/update.json
.\dev\validate_release.ps1  # verifies dist/ and the published GitHub release
```

After any `.gd` change, run gdchecks, run_tests and asciicheck, and report results.

- `dev/*` is gitignored (except `dev/dev_config.gd`), as are `plans/`, `dist/` and `agent.md`. These files exist on disk but are hidden from gitignore-respecting tools; read them by path, don't recreate them. `dev/agent.md` holds the project's own agent rules.
- Tests: suites in `tests/test_*.gd` extend `tests/test_runner.gd` (methods named `test_*`, assertions from the base class). A new suite must be registered in the `_test_scripts` dict in `tests/run_tests.gd`. There is no single-test flag; to run one suite, temporarily trim that dict. GDScript has no try/catch, so a runtime error aborts the whole run.
- Do NOT change the version number (`VERSION` in `mod_main.gd` and `version` in `mod.json`); the owner does that.

## Constraints that aren't obvious

- **Shipped files must be plain ASCII** (use `\u2014`-style escapes in strings). The auto-updater rejects anything else. Applies to top-level `.gd/.json/.txt`, `.gd` under `advice/ core/ hud/`, and `dev/dev_config.gd`.
- `tests/`, `dev/*.ps1`, `plans/` and `agent.md` are never shipped; `dev/dev_config.gd` ships because `core/mod_logger.gd` preloads it. The file list in `dev/package_release.ps1` must match `core/auto_updater.gd` exactly.
- Code is tab-indented GDScript.
- New feature toggles go in `mod.json` `settings` and are read via `core/mod_config.gd`. The Mod Volume slider is deliberately *not* declared there (the loader would draw a stepper); it lives in the mod's own store file and is injected by `make_custom_settings_menu_entries()` in `mod_main.gd`.

## Architecture

`mod_main.gd` is the entry point and composition root. `_initialize_mod()` builds a shared `RuntimeContext` (formatter, logger, config, chimes, icon catalogs) and wires the collaborators together; it runs from `mod_ready()` when loaded by the Mod Loader, or from `_ready()` otherwise. Its `_process` drives everything:

1. `ShopOverlayGate.update()` decides every frame whether mod overlays may be visible; its `visibility_changed` signal toggles the UI (`ComfortUi.apply_gate`) and releases queued chimes, and `transition_requested` feeds `BattleCoordinator`.
2. `PhaseRouter.poll()` (every 500 ms) inspects the game's current state node by script path (`res://game/states/shop_state.gd` vs `battle_state.gd`, via `core/node_utils.gd` reflection helpers) and dispatches to `ShopController` or `BattleCoordinator`.
3. `TreeWatcher` is one shared `node_added` subscription used by the gate and shop highlighter.

Directory roles:

- `core/` - controllers and mostly pure, unit-tested helpers: shop snapshotting/diffing (`shop_snapshot`, `shop_changes`), battle detection and result reporting, trinket trackers, per-run persistence (`run_data`, `item_usage_tracker`, `saved_builds`, `battle_replay_store`), config, logging, the auto-updater.
- `advice/` - trainer reminder rules engine: `trainer_catalog` (definitions) -> `rule_factory` -> `trainer_rules` (rule classes), evaluated by `trainer_advisor` against an `advice_context` built from a shop snapshot, orchestrated by `advice_controller`.
- `hud/` - CanvasLayer panels and their controllers. `comfort_ui.gd` builds and owns all layers/panels; panels share bases (`comfort_panel`, `collapsible_panel`, `shop_modal_panel`, `table_modal_panel`). `battle_replay_controller` runs the read-only shop replay overlay.
- Game data is read by reflection against live game nodes (hence `NodeUtils.has_property`/`script_is`), so changes in the game can break the mod silently; keep such access defensive.
- Feature toggles apply live: `config.changed` -> `ComfortUi.on_feature_toggled` / `ShopController.on_feature_toggled`. Panels are created once at startup and only shown/hidden, so toggling never duplicates UI or subscriptions.
- `core/auto_updater.gd` self-updates from GitHub releases (`update.json` + zip), verifying before swap, and refuses to run on a developer install.
