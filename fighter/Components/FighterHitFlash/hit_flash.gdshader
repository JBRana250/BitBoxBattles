shader_type canvas_item;

uniform vec4 flash_color : source_color = vec4(1.0, 1.0, 1.0, 1.0);
uniform float flash_amount : hint_range(0.0, 1.0) = 0.0;
uniform vec4 outline_color : source_color = vec4(1.0, 1.0, 1.0, 0.0);
uniform float outline_width : hint_range(0.0, 16.0) = 0.0;

float sample_alpha(sampler2D tex, vec2 uv) {
	if (uv.x < 0.0 || uv.x > 1.0 || uv.y < 0.0 || uv.y > 1.0) {
		return 0.0;
	}
	return texture(tex, uv).a;
}

void fragment() {
	vec4 base_color = COLOR;
	if (base_color.a <= 0.001) {
		if (outline_width > 0.001 && outline_color.a > 0.001) {
			vec2 step_uv = TEXTURE_PIXEL_SIZE * outline_width;
			float neighbor_alpha = 0.0;
			neighbor_alpha = max(neighbor_alpha, sample_alpha(TEXTURE, UV + vec2(step_uv.x, 0.0)));
			neighbor_alpha = max(neighbor_alpha, sample_alpha(TEXTURE, UV + vec2(-step_uv.x, 0.0)));
			neighbor_alpha = max(neighbor_alpha, sample_alpha(TEXTURE, UV + vec2(0.0, step_uv.y)));
			neighbor_alpha = max(neighbor_alpha, sample_alpha(TEXTURE, UV + vec2(0.0, -step_uv.y)));
			vec2 diag_uv = step_uv * 0.70710678;
			neighbor_alpha = max(neighbor_alpha, sample_alpha(TEXTURE, UV + vec2(diag_uv.x, diag_uv.y)));
			neighbor_alpha = max(neighbor_alpha, sample_alpha(TEXTURE, UV + vec2(-diag_uv.x, diag_uv.y)));
			neighbor_alpha = max(neighbor_alpha, sample_alpha(TEXTURE, UV + vec2(diag_uv.x, -diag_uv.y)));
			neighbor_alpha = max(neighbor_alpha, sample_alpha(TEXTURE, UV + vec2(-diag_uv.x, -diag_uv.y)));
			if (neighbor_alpha > 0.15) {
				COLOR = vec4(outline_color.rgb, outline_color.a * clamp(neighbor_alpha, 0.0, 1.0));
			} else {
				COLOR = vec4(0.0);
			}
		} else {
			COLOR = vec4(0.0);
		}
	} else {
		vec3 flashed_rgb = mix(base_color.rgb, flash_color.rgb, flash_amount);
		COLOR = vec4(flashed_rgb, base_color.a);
	}
}
