---
name: godot-portrait-mobile-web
description: >-
  Use this skill when configuring project.godot, designing portrait 1080x1920 responsive
  layouts, handling safe areas and touch ergonomics, ensuring WebGL 2 (gl_compatibility)
  parity, or implementing user:// persistence and Web audio unlock for Mobile and Web.
---

# Portrait Mobile & Web Engineering (Godot 4.7)

Design **SPF Clicker** so a single portrait codebase runs crisply on **Android/iOS** phones and **Web** browsers (both mobile portrait browsers and desktop browser windows).

## 1. `project.godot` Portrait + Dual-Target Baseline

Recommended settings when configuring `project.godot`:

```ini
[display]

window/size/viewport_width=1080
window/size/viewport_height=1920
window/size/window_width_override=540
window/size/window_height_override=960
window/stretch/mode="canvas_items"
window/stretch/aspect="expand"
window/handheld/orientation=1

[rendering]

renderer/rendering_method="mobile"
renderer/rendering_method.web="gl_compatibility"
textures/canvas_textures/default_texture_filter=2
```

- `viewport_width=1080`, `viewport_height=1920` gives sharp HD 2D layout coordinates at `9:16`.
- `window_width_override=540`, `window_height_override=960` keeps desktop test windows comfortably sized on 1080p monitors while preserving exact 9:16 scale.
- `default_texture_filter=2` (`Linear Mipmap`) ensures high-definition cel-shaded sprites scale smoothly without nearest-neighbor pixelation.
- `renderer/rendering_method.web="gl_compatibility"` ensures HTML5 exports run on WebGL 2 across desktop & mobile browsers.

## 2. Responsive Portrait Layout & Safe Areas

- **Three-Zone Portrait Architecture**:
  1. **Top Telemetry HUD** (`12–16%` height): Safe-area padded currency, CPS rate, settings/save buttons.
  2. **Center Playfield** (`45–55%` height): Focal sci-fi clicker core, orbital drones/visual upgrades, floating FX layer.
  3. **Bottom Thumb Dock** (`30–38%` height): Primary action tabs (Upgrades, Research, Prestige) and buy buttons within effortless one-handed thumb reach.
- **Wide Desktop Web Framing**:
  - With `stretch/aspect="expand"`, wide browser viewports expose extra horizontal space. Keep background starfields full-bleed (`anchors_preset = 15`), and constrain the interactive HUD column inside a centered max-width container (`custom_minimum_size.x` / centered container up to `1080 px` wide) so buttons never drift to far screen edges.
- **Safe-Area Insets (Notches & Home Bars)**:
  - Query `DisplayServer.get_display_safe_area()` on `_ready()` and `get_viewport().size_changed`. Convert screen rect insets using the canvas transform/viewport ratio and apply extra top/bottom padding to `MarginContainer`s on Mobile.

## 3. Touch & Cross-Platform Input Ergonomics

- **Touch Targets**: Keep interactive buttons at least **`96×96 px`** in `1080×1920` logical space (~48dp physical).
- **Scrollable Lists**: Inside `ScrollContainer` (upgrade shop), avoid `button_down` triggers on item purchase buttons; use `pressed` and keep `mouse_filter = MOUSE_FILTER_PASS` on non-interactive card labels so vertical finger swipes scroll smoothly.
- **Core Clicker Input**: Bind the primary clicker core to `button_down` (or `_gui_input` handling `InputEventScreenTouch` / `InputEventMouseButton`) for zero-latency tactile response and multi-tap support.
- **Platform Conditionals**:
  - Hide Exit/Quit buttons when `OS.has_feature("web") or OS.has_feature("ios")`.
  - Never depend on hover states (`hover` stylebox) for critical information—touch devices do not hover.

## 4. Web & Mobile Persistence + Audio

- **Save Only to `user://`**:
  - On Web, `user://` persists to browser IndexedDB (`IDBFS`); on Mobile, it writes to the app sandbox.
  - Never write to `res://` at runtime (exported `.pck` / Web bundles are read-only).
  - Flush saves on `NOTIFICATION_APPLICATION_PAUSED`, `NOTIFICATION_APPLICATION_FOCUS_OUT` (essential when mobile users switch apps or close browser tabs), `NOTIFICATION_WM_CLOSE_REQUEST`, and periodic autosave.
- **Web Audio Unlock**:
  - Browsers suspend WebAudio until a user gesture. Avoid auto-playing loud loops before first tap, or resume/trigger audio cleanly from the first `pressed`/`button_down` event.
- **WebGL 2 Shader & Export Hygiene**:
  - Test shaders under `--rendering-method gl_compatibility` locally when authoring new `.gdshader` effects.
  - Keep texture sizes power-of-two friendly where practical (`512`, `1024`, `2048`) and enable VRAM/lossy WebP compression on large HD backgrounds to keep Web download sizes fast.
