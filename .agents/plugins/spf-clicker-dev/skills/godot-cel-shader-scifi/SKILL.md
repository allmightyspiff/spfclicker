---
name: godot-cel-shader-scifi
description: >-
  Use this skill when building cel-shaded high-definition 2D sprites, WebGL 2 compatible
  canvas_item .gdshader effects, slick sci-fi HUD StyleBoxFlat/Theme styling, or tactile
  clicker VFX and audio feedback in SPF Clicker.
---

# Cel-Shaded HD 2D Sci-Fi Visuals & Juice

Craft **SPF Clicker** with crisp high-definition 2D cel-shaded sprites, a sleek dark sci-fi HUD, and responsive tactile feedback that runs smoothly under both `mobile` and Web `gl_compatibility` renderers.

## 1. HD Sprite & Import Standards

- **Filter Mode**: Always use `CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS` (or `TEXTURE_FILTER_LINEAR`) on HD cel-shaded textures and `TextureRect`/`Sprite2D`/`TextureButton` nodes. Never set `TEXTURE_FILTER_NEAREST` on HD art.
- **Crisp Edges**: Author HD sprites at 2× display size (e.g., `512×512` to `1024×1024` for the central clicker core) with clean alpha borders and `Mipmaps` enabled so downscaling on smaller mobile screens stays razor-sharp without shimmering.

## 2. WebGL 2-Safe Cel-Shaded 2D Shader Patterns

All `.gdshader` files must be `shader_type canvas_item;` and avoid Vulkan-only extensions so they compile cleanly under `gl_compatibility`:

- **Stepped Cel-Shading + Rim Highlight + Click Hit-Flash**:

```glsl
shader_type canvas_item;

uniform int cel_bands : hint_range(2, 5) = 3;
uniform vec2 light_dir = vec2(-0.6, -0.8);
uniform vec4 rim_color : source_color = vec4(0.13, 0.83, 0.93, 1.0);
uniform float rim_strength : hint_range(0.0, 1.0) = 0.45;
uniform float hit_flash : hint_range(0.0, 1.0) = 0.0;

void fragment() {
	vec4 tex = texture(TEXTURE, UV);
	vec2 centered_uv = UV * 2.0 - 1.0;
	float radial = clamp(1.0 - length(centered_uv), 0.0, 1.0);
	vec2 n2 = normalize(centered_uv + vec2(0.0001));
	float ndotl = clamp(dot(n2, normalize(light_dir)) * 0.5 + 0.5, 0.0, 1.0);

	float bands = float(cel_bands);
	float stepped = floor(ndotl * bands) / (bands - 1.0);
	float shade = mix(0.68, 1.12, stepped);

	float rim = smoothstep(0.62, 0.95, length(centered_uv)) * rim_strength * tex.a;
	vec3 col = tex.rgb * shade + rim_color.rgb * rim;
	col = mix(col, vec3(1.0, 0.96, 0.88), hit_flash);

	COLOR = vec4(col, tex.a) * COLOR;
}
```

- **Crisp 2D Ink Outline**: Sample 4/8 cardinal neighbors at `TEXTURE_PIXEL_SIZE * outline_px` to draw an ink or neon energy outline around transparent edges without altering interior sprite detail.
- **Shader Parameter Updates**: Drive `hit_flash` or energy pulse via `material.set_shader_parameter("hit_flash", ...)` using a lightweight `Tween`—never recompile or recreate `ShaderMaterial` per click.

## 3. Slick Sci-Fi UI Design System

Use a shared `Theme` or cached `StyleBoxFlat` constants for consistent HUD styling:

| Token | Hex / Value | Usage |
| :--- | :--- | :--- |
| Space Void BG | `#070B14` | Root backdrop behind starfield |
| Panel Obsidian | `#0F172A` (92% alpha) | HUD bars, upgrade cards, modals |
| Panel Elevated | `#16213A` | Card hover/active surfaces |
| Cyan Energy | `#22D3EE` | Primary highlights, CPS telemetry, borders |
| Plasma Teal | `#14B8A6` | Affordable purchase CTA buttons |
| Nebula Magenta | `#E879F9` / `#F43F5E` | Prestige / overdrive / boss-core accents |
| Solar Amber | `#FBBF24` | Critical click popups, milestones |
| Text Primary | `#F1F5F9` | Headers, values (tabular/monospaced numerals) |
| Text Muted | `#94A3B8` | Descriptions, secondary labels |

- Set `corner_radius` (`8–14 px`) and crisp `1–2 px` borders with subtle glow shadows (`shadow_color` with low alpha) to achieve a clean sci-fi tactical console feel.
- Use `font_variant` / tabular figures or fixed-width alignment on rapidly ticking score labels so numbers do not jitter horizontally every frame.

## 4. Tactile Clicker Juice & Pooling

- **Core Feedback**: Combine instant scale punch (`0.88` -> `1.0` with `TRANS_BACK`, `EASE_OUT`), rotational velocity burst, and `hit_flash` decay (`0.12s`).
- **Object-Pooled Floating Numbers**: Pre-allocate a fixed pool (e.g., `24–32` `Label` nodes) inside `%FXContainer` at `_ready()`, reusing idle labels on click instead of calling `Label.new()` and `queue_free()` on every tap.
- **Audio Polish**: Vary `pitch_scale` subtly (`0.95` to `1.05`) and cap simultaneous click voices or use `AudioStreamPlayer` polyphony so rapid tapping sounds punchy without clipping.
