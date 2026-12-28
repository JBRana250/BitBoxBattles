shader_type canvas_item;

uniform vec4 flash_color : source_color = vec4(1.0, 1.0, 1.0, 1.0);
uniform float flash_amount : hint_range(0.0, 1.0) = 0.0;

void fragment() {
	vec4 base_color = COLOR;
	if (base_color.a <= 0.001) {
		COLOR = vec4(0.0);
	} else {
		vec3 flashed_rgb = mix(base_color.rgb, flash_color.rgb, flash_amount);
		COLOR = vec4(flashed_rgb, base_color.a);
	}
}
