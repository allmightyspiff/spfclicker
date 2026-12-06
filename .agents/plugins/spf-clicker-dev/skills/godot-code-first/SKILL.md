---
name: godot-code-first
description: >-
  Use this skill when writing or refactoring GDScript architecture, code-built Control UI
  and Theme resources, clean declarative .tscn scenes, autoload signal management, or
  headless Godot 4.7 automated test suites for SPF Clicker.
---

# Godot 4.7 Code-First Architecture & Testing

Build **SPF Clicker** cleanly in code so features, UI cards, themes, and tests can be authored, reviewed, and verified without manual clicks in the Godot Editor.

## 1. Typed GDScript & Modular Structure

- **Domain vs. Presentation Split**:
  - Put economy, upgrade formulas, save serialization, and config loading in pure `RefCounted` or custom `Resource` classes (`class_name UpgradeSource extends RefCounted`, `class_name SciFiThemeBuilder`).
  - Keep `Node2D` and `Control` scripts focused on input, visual tweens, audio triggers, and signal binding.
- **Explicit Static Typing**:
  - Type every variable, parameter, return value (`-> void`), and typed array (`Array[UpgradeSource]`).
  - Prefer `Signal` connections with strongly-typed signatures and explicit helper methods over large anonymous lambdas when disconnecting later is needed.
- **Autoload Signal Hygiene**:
  - Whenever a scene script connects to `GameManager.*` signals in `_ready()`, store or reference the callable cleanly and disconnect in `_exit_tree()`:

```gdscript
func _ready() -> void:
	GameManager.score_changed.connect(_on_score_changed)


func _exit_tree() -> void:
	if GameManager.score_changed.is_connected(_on_score_changed):
		GameManager.score_changed.disconnect(_on_score_changed)
```

## 2. Code-Built UI & Shared Theme Resources

- **Never allocate duplicate `StyleBoxFlat` per list item**: build a shared `Theme` (or cached `StyleBoxFlat` instances) once—or generate a `.tres` resource—and assign `theme = shared_theme` on the root `Control`.
- **Reusable Component Pattern**:
  - For repeatable widgets (upgrade cards, milestone badges, prestige nodes), define a dedicated small script + `.tscn` (e.g., `scenes/ui/upgrade_card.tscn` + `scripts/ui/upgrade_card.gd`) with a `bind(upgrade: UpgradeSource) -> void` method and `buy_requested(upgrade: UpgradeSource)` signal.
  - Parent containers instantiate and pool/update cards without duplicating style code.

## 3. Clean `.tscn` Authoring Rules

- Always start scene files with `[gd_scene format=3]`.
- For newly added `ext_resource` entries, omit fabricated `uid://` attributes:
  ```ini
  [ext_resource type="Script" path="res://scripts/ui/upgrade_card.gd" id="1_card"]
  ```
- Use `%UniqueName` (`unique_name_in_owner = true`) for stable scene-local node references (`@onready var score_label: Label = %ScoreLabel`).
- Set `mouse_filter = 2` (`MOUSE_FILTER_IGNORE`) on decorative overlays, glow rects, and FX layers so they never steal clicks or touch events from underlying buttons.

## 4. Headless Automated Testing

Place headless unit and integration tests under `res://tests/` (e.g., `tests/test_progression.gd` + `tests/test_progression.tscn`):

```gdscript
extends Node


func _ready() -> void:
	var failed: bool = false
	failed = not _test_upgrade_cost_curve() or failed
	failed = not _test_save_roundtrip() or failed
	get_tree().quit(1 if failed else 0)


func _assert_eq(actual: Variant, expected: Variant, label: String) -> bool:
	if actual != expected:
		printerr("ASSERT FAIL [%s]: expected=%s actual=%s" % [label, str(expected), str(actual)])
		return false
	return true
```

Run tests and project verification headlessly with temporary XDG paths:

```bash
.agents/plugins/spf-clicker-dev/scripts/verify_project.sh
XDG_DATA_HOME=/tmp/godot_data XDG_CONFIG_HOME=/tmp/godot_config XDG_CACHE_HOME=/tmp/godot_cache \
  godot --headless --path /home/christopher/Code/spf-clicker res://tests/test_progression.tscn
```
