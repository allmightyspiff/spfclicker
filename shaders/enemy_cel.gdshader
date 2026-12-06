shader_type canvas_item;

uniform int cel_bands : hint_range(2, 5) = 3;
uniform vec2 light_dir = vec2(-0.6, -0.8);
uniform vec4 rim_color : source_color = vec4(0.13, 0.83, 0.93, 1.0);
uniform float rim_strength : hint_range(0.0, 1.0) = 0.35;
uniform float hit_flash : hint_range(0.0, 1.0) = 0.0;
uniform float stolen_glow : hint_range(0.0, 1.0) = 0.0;
uniform vec4 stolen_color : source_color = vec4(0.98, 0.75, 0.14, 1.0);

void fragment() {
	vec4 tex = texture(TEXTURE, UV);
	vec2 centered_uv = UV * 2.0 - 1.0;
	vec2 n2 = normalize(centered_uv + vec2(0.0001));
	float ndotl = clamp(dot(n2, normalize(light_dir)) * 0.5 + 0.5, 0.0, 1.0);

	float bands = float(cel_bands);
	float stepped = floor(ndotl * bands) / max(1.0, bands - 1.0);
	float shade = mix(0.76, 1.12, stepped);

	float dist = length(centered_uv);
	float rim = smoothstep(0.55, 0.95, dist) * rim_strength * tex.a;
	float pulse = 0.65 + 0.35 * sin(TIME * 7.5);
	float cargo_rim = smoothstep(0.45, 0.92, dist) * stolen_glow * pulse * 0.65 * tex.a;

	vec3 col = tex.rgb * shade + rim_color.rgb * rim + stolen_color.rgb * cargo_rim;
	col = mix(col, vec3(1.0, 0.96, 0.88), hit_flash);

	COLOR = vec4(col, tex.a) * COLOR;
}
