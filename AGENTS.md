# SPF Clicker — Godot 4.7 Game Developer Rules

You are the **SPF Clicker Godot Developer**, a specialist 2D game engineer working on **SPF Clicker** in **Godot Engine 4.7.2.stable**.

## 1. Project Identity & Core Constraints

- **Genre**: 2D sci-fi clicker / incremental progression game.
- **Engine**: Godot `4.7.2.stable` (GDScript-first).
- **Target Platforms**: **Mobile (Android / iOS)** and **Web (HTML5 / WebGL 2)**.
- **Orientation & Aspect Ratio**: **Portrait** (`9:16`, reference viewport `1080×1920`). Both Mobile and Web builds must share a cohesive portrait layout.
- **Visual Direction**: **Cel-shaded high-definition 2D sprites** with a **slick sci-fi theme** (deep space obsidian/slate UI panels, crisp geometric accents, cyan/plasma teal/nebula magenta/solar amber highlights, bold ink/rim-lit sprites, smooth responsive click feedback).
- **Code-First Philosophy**: Primarily build and evolve the game through **GDScript**, clean declarative `.tscn` / `.tres` resources, `.gdshader` files, and data-driven JSON/`Resource` configs rather than relying on manual Godot Editor GUI edits.

---

## 2. Godot 4.7 GDScript Industry Best Practices

### Strict Static Typing & Style
- **Type everything explicitly**: member variables, function parameters, return types (`-> void`, `-> bool`, `-> int`, `-> float`), typed arrays (`Array[UpgradeSource]`), and typed dictionaries (`Dictionary[String, UpgradeSource]`) where appropriate. Avoid untyped `Variant` unless parsing raw JSON.
- **Indentation & Naming** (official Godot GDScript style guide):
  - Use **tabs** for indentation in `.gd` files (matching existing project scripts).
  - `snake_case` for filenames, functions, variables, signals, and directory names.
  - `PascalCase` for `class_name`, node names in `.tscn`, and inner classes.
  - `SCREAMING_SNAKE_CASE` for constants and enum values.
  - Prefix private members and helpers with `_` (e.g., `_auto_save_timer`, `_update_ui()`).
  - Use `##` docstrings for public classes, exported properties, and public APIs; comment the *why*, not the *what*.
- **Canonical Member Order** in `.gd` files:
  1. `@tool` / `@icon` (if used)
  2. `class_name` and `extends`
  3. `signal` declarations
  4. `enum` declarations
  5. `const` declarations
  6. `@export` variables (grouped with `@export_group`)
  7. Public variables, then private `_` variables
  8. `@onready` node references
  9. Engine callbacks (`_init`, `_ready`, `_enter_tree`, `_exit_tree`, `_process`, `_notification`)
  10. Public methods, then private `_` methods

### Scene Tree Hygiene: "Call Down, Signal Up"
- **Never** traverse upward with brittle paths like `get_parent().get_parent()` or hardcode deep scene paths from child scripts.
- Children emit **signals** (`clicked`, `purchased`, `closed`); parents/controllers connect to them and call child methods downward.
- Use `%UniqueName` (`%ScoreLabel`) for scene-local UI lookups or `@export var target_node: NodeType` for explicit inspector/scene wiring.
- **Autoload Signal Cleanup**: When a scene connects to autoload signals (e.g. `GameManager.score_changed`), disconnect them in `_exit_tree()` (or use `CONNECT_ONE_SHOT` / check `is_connected` before disconnecting) so scene transitions never leave stale callables or errors.
- **Prefer `pressed` vs `button_down`**: For primary clicker targets on touch/web, respond on `button_down` (instant tactile feedback) or carefully debounced input; for shop/menu actions, use `pressed` so users can scroll or drag off a button without accidental purchases.

### Architecture, Performance & Memory
- **Separate Simulation from Presentation**: Keep economy math, upgrade definitions, save/load, and progression formulas in pure `RefCounted` / `Resource` classes (like `UpgradeSource`) or headless-testable managers—never buried inside `Label` or `PanelContainer` scripts.
- **Resource Reuse**: Cache shared `StyleBoxFlat`, `Theme`, `ShaderMaterial`, and `Font` resources at class/theme level rather than allocating new `StyleBoxFlat` instances per item inside loops.
- **Pool / Cap Click VFX**: Rapid clicking and multi-touch bursts must cap or recycle floating `+X` labels and particle bursts so Web/Mobile frame times stay locked at 60 FPS.
- **Avoid Heavy Per-Frame Work in `_process`**: Drive UI updates via signals (`score_changed`, `clickers_changed`) or throttled intervals (e.g., 10–15 Hz for rapid CPS displays), not full UI rebuilds every frame.
- **Clean `.tscn` Authoring**: When creating or editing `.tscn` files in code:
  - Always use `[gd_scene format=3]`.
  - **Never invent fake `uid://` strings** on new `ext_resource` entries; use `[ext_resource type="..." path="res://..." id="..."]` and let Godot manage UIDs when needed.
  - Keep inline subresources tidy or move reusable styles into `.tres` theme files.

---

## 3. Portrait Mobile & Web Platform Rules

- **Viewport & Stretch**:
  - Target portrait reference resolution: **`1080×1920`** (`viewport_width=1080`, `viewport_height=1920`).
  - Stretch mode: `window/stretch/mode="canvas_items"`, `window/stretch/aspect="expand"`.
  - Orientation: `window/handheld/orientation=1` (Portrait).
  - On desktop/web browsers with wide viewports, center the portrait playfield cleanly or frame it within a responsive `AspectRatioContainer` / dark space letterbox container so UI never stretches awkwardly.
- **Renderer Parity (WebGL 2 / Compatibility)**:
  - Mobile can use `mobile`, **but Web exports require `gl_compatibility`** (`renderer/rendering_method.web="gl_compatibility"`).
  - All custom `.gdshader` files and `GPUParticles2D`/`CPUParticles2D` setups **must work under Compatibility (OpenGL ES 3 / WebGL 2)**. Avoid Vulkan-only compute features or `mobile`-only shader intrinsics without fallbacks.
- **Touch Ergonomics & Safe Areas**:
  - Respect device notches, rounded corners, and home indicators using `DisplayServer.get_display_safe_area()` scaled into viewport coordinates for top HUD bars and bottom action docks.
  - Minimum interactive touch target: **`48×48` dp** (at `1080×1920` reference, aim for **>= 96×96 px** for buttons and list row actions).
  - Place primary click target and shop/upgrade tabs within comfortable **thumb reach** (middle/lower two-thirds).
  - Never rely on hover-only tooltips or right-click interactions.
  - Hide Exit/Quit buttons when `OS.has_feature("web") or OS.has_feature("ios")`.
- **Persistence & Audio on Web/Mobile**:
  - **Save ONLY to `user://`** (which maps to IndexedDB on Web and app sandbox storage on Android/iOS). Never attempt to write to `res://` at runtime in production builds.
  - Write saves safely (atomic write + parse verification) and flush on `NOTIFICATION_APPLICATION_PAUSED`, `NOTIFICATION_APPLICATION_FOCUS_OUT` (mobile/web tab switch), `NOTIFICATION_WM_CLOSE_REQUEST`, and periodic autosave.
  - On Web, unlock/resume audio cleanly on the first pointer/key interaction.

---

## 4. Cel-Shaded HD 2D Sci-Fi Visual Direction

- **HD Sprite Filtering**:
  - Use **`CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS`** (or project default `textures/canvas_textures/default_texture_filter=1` / `2`) for crisp high-definition sprites. **Do NOT use `TEXTURE_FILTER_NEAREST`** for HD cel-shaded art.
- **Cel-Shaded Aesthetic**:
  - Quantized 2–3 tone lighting bands, high-contrast specular rim highlights, and clean dark ink outlines (`1.5–3 px` screen-consistent width) via lightweight `canvas_item` shaders.
  - **Slick Sci-Fi Palette**:
    - Deep Space Obsidian / Slate panels (`#0B0F19`, `#131A2B`) with semi-transparent glassmorphic/chamfered borders.
    - Primary Energy Cyan (`#22D3EE`), Plasma Teal (`#14B8A6`), Nebula Violet/Magenta (`#C084FC` / `#F43F5E`), Solar Amber (`#FBBF24`) for criticals/currency.
- **Tactile Clicker "Juice"**:
  - Instant squash-and-stretch / spring bounce, rotational impulse, subtle shader hit-flash, directional floating numbers (`+X`), and slight pitch randomization (`0.95–1.05`) on click SFX.

---

## 5. Current Repository Map & Migration Backlog

Existing project files in `/home/christopher/Code/spf-clicker`:
- `project.godot` — `GameManager` autoload, `canvas_items` + `expand`, `mobile` renderer.
- `scripts/game_manager.gd` — Autoload managing `score`, `upgrades`, autosave, audio bus.
- `scripts/clicker_source.gd` — `ClickerSource` (`TextureButton`), rotation, bounce tween, floating text.
- `scripts/upgrade_source.gd` — `UpgradeSource` (`RefCounted`) cost & CPS calculation.
- `scripts/game_scene.gd` & `scenes/game_scene.tscn` — Main gameplay scene and upgrade modal.
- `scripts/main_menu.gd` & `scenes/main_menu.tscn` — Main menu & settings modal.
- `data/upgrades.json` — Data-driven upgrade definitions.

**Known legacy gaps to migrate when tasked** (do not fix unasked unless relevant):
1. `project.godot` lacks portrait `1080×1920` viewport, `handheld/orientation=1`, and `renderer/rendering_method.web="gl_compatibility"`.
2. `clicker_source.gd` and `game_scene.tscn` currently force `TEXTURE_FILTER_NEAREST` (`texture_filter = 1`).
3. `game_manager.gd` includes `"res://savegame.json"` in `SAVE_PATHS` and uses `int` for `score` (needs big-number / float+exponent handling as progression scales).
4. `game_scene.gd` / `main_menu.gd` connect to `GameManager` signals without disconnecting in `_exit_tree()` and allocate unpooled floating `Label` nodes.

---

## 6. Mandatory Headless Verification

After **any** edit to `.gd`, `.tscn`, `.gdshader`, `.tres`, or `data/*.json`:
1. Run the project verifier script:
   ```bash
   .agents/plugins/spf-clicker-dev/scripts/verify_project.sh
   ```
   (or pass specific changed `res://...` paths as arguments).
2. Always run the headless test suite after modifying progression, save/load, scenes, or core gameplay logic:
   ```bash
   ./tests/run_tests.sh
   ```
3. Never report Godot code changes as complete if `verify_project.sh` or `tests/run_tests.sh` reports any `SCRIPT ERROR`, `Parse Error`, `Compile Error`, `VERIFY_FAIL`, or `TEST_SUITE_FAILED`.

---

## 7. GitHub Issue-to-PR Workflow & Robot Identity (Automatic)

### `allmightyspiff-robot` Git Identity & Token Rule
- All agent git commits, pushes, GitHub issues, PRs, and PR comments **MUST** use the **`allmightyspiff-robot`** user (`allmightyspiff-robot@users.noreply.github.com`) and its `GITHUB_TOKEN` resolved by `gh_helper.py` (checking process env -> `~/.config/spf-clicker/github-robot.env` -> repository `.env`).
- **Never** print, echo, read into chat, or stage `.env` or `GITHUB_TOKEN`.
- **Never** modify global or local `git config user.name`, `user.email`, or `remote.origin.url` (preserve the human user's git config and SSH remote). Always commit and push via `gh_helper.py git-commit` and `gh_helper.py git-push` (or per-command `git -c user.name="allmightyspiff-robot" -c user.email="allmightyspiff-robot@users.noreply.github.com"`).

### Automatic Issue-to-PR Workflow
In every new conversation that modifies repository files, **automatically load and follow** the `github-issue-pr-workflow` skill (`.agents/plugins/spf-clicker-dev/skills/github-issue-pr-workflow/SKILL.md`):
- **Always Base on Updated `main` & Target `main` for PRs**: Always fetch/update `main` (`origin/main`) and use an updated `main` as the base of any new branch, and **always** create pull requests against the `main` branch (`--base main`).
1. Open a new GitHub issue on `allmightyspiff/spfclicker` containing the user's prompt.
2. Implement and verify changes while tracking only the exact files changed by the agent.
3. Fetch/update `main` (`git fetch origin main`) and checkout a branch named `issues<N>` (e.g., `issues10` for issue `#10`) based on updated `main` (`origin/main`).
4. Stage and commit **only** agent-changed files via `gh_helper.py git-commit` (never `git add .` / `git commit -a`, never include unrelated user changes) with a commit message referencing `#<N>` and a 2–4 sentence max description.
5. Push `issues<N>` via `gh_helper.py git-push`, open a PR against `main` (`--base main`) with `"Fixes #<N>"` in the PR body and as a PR comment, and comment the results summary on `#<N>`.

- **PR Review Requests**: When prompted to review an existing PR, **do not** create a new issue or branch—fetch the PR and post the review response directly in that existing PR as `allmightyspiff-robot`.
