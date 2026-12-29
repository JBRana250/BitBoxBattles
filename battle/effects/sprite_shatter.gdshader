shader_type canvas_item;

// Shatters a fighter's actual sprite texture into grid shards in vertex() space.
// Transparent sprite pixels are discarded so fragments match the real silhouette.
uniform sampler2D sprite_tex : source_color, filter_nearest;
uniform float progress : hint_range(0.0, 1.0) = 0.0;
uniform float grid_size : hint_range(2.0, 16.0) = 8.0;
uniform vec2 sprite_size = vec2(128.0, 128.0);
uniform float explosion_distance : hint_range(20.0, 600.0) = 220.0;
uniform float spin_strength : hint_range(0.0, 16.0) = 8.0;
uniform float gravity_drop : hint_range(0.0, 400.0) = 85.0;
uniform vec4 killer_color : source_color = vec4(1.0, 0.35, 0.35, 1.0);
uniform float color_tint_strength : hint_range(0.0, 1.0) = 0.8;

varying float v_fade;
varying float v_flash;

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

void vertex() {
	vec2 cell = clamp(floor(UV * grid_size), vec2(0.0), vec2(grid_size - 1.0));
	vec2 cell_center_uv = (cell + vec2(0.5)) / grid_size;
	vec2 cell_center_local = (cell_center_uv - vec2(0.5)) * sprite_size;
	vec2 local_offset = VERTEX - cell_center_local;

	float r1 = hash21(cell + vec2(1.7, 3.1));
	float r2 = hash21(cell + vec2(9.2, 5.4));
	float r3 = hash21(cell + vec2(4.8, 12.7));

	vec2 base_dir = cell_center_local;
	float base_len = length(base_dir);
	vec2 outward = base_len > 0.001
		? base_dir / base_len
		: vec2(cos(r1 * 6.283185), sin(r1 * 6.283185));
	float angle_jitter = (r1 - 0.5) * 1.15;
	float ca = cos(angle_jitter);
	float sa = sin(angle_jitter);
	vec2 dir = vec2(outward.x * ca - outward.y * sa, outward.x * sa + outward.y * ca);

	float t = clamp(progress, 0.0, 1.0);
	float burst = 1.0 - pow(max(1.0 - t, 0.0001), 3.0);
	float speed_factor = mix(0.45, 1.45, r2);
	float radial_norm = clamp(base_len / max(length(sprite_size) * 0.5, 1.0), 0.0, 1.0);
	float radial_factor = mix(0.55, 1.25, radial_norm);
	vec2 travel = dir * explosion_distance * speed_factor * radial_factor * burst;
	travel.y += gravity_drop * t * t * mix(0.5, 1.2, r3);

	float spin = (r3 - 0.5) * 2.0 * spin_strength * burst;
	float sc = cos(spin);
	float ss = sin(spin);
	float piece_scale = mix(1.0, 0.35, t * t);
	vec2 rotated_offset = vec2(
		local_offset.x * sc - local_offset.y * ss,
		local_offset.x * ss + local_offset.y * sc
	) * piece_scale;

	VERTEX = cell_center_local + rotated_offset + travel;
	v_fade = clamp(1.0 - pow(max(t, 0.0001), 1.85), 0.0, 1.0);
	v_flash = clamp(1.0 - t * 3.0, 0.0, 1.0);
}

void fragment() {
	vec4 tex = texture(sprite_tex, UV);
	if (tex.a <= 0.02) {
		discard;
	}
	// Initial bright killer flash, then real sprite chunks tinted with killer energy.
	float tint_mix = clamp(v_flash * 0.78 + progress * color_tint_strength * 0.78, 0.0, 0.88);
	vec3 bright_killer = mix(killer_color.rgb, vec3(1.0), v_flash * 0.42);
	vec3 final_rgb = mix(tex.rgb, bright_killer, tint_mix);
	COLOR = vec4(final_rgb, tex.a * v_fade);
}
