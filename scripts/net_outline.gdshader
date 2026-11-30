shader_type canvas_item;

#include "res://scripts/marker_hatching.gdshaderinc"

uniform bool draw_warning_strokes = false;
uniform vec4 stroke_ink : source_color = vec4(0.86, 0.10, 0.14, 0.96);

varying vec4 sprite_tint;

float red_ink(vec3 ink) {
	float saturation = smoothstep(0.12, 0.24, ink.r - max(ink.g, ink.b));
	float green_ratio = ink.g / max(ink.r, 0.001);
	float hue = 1.0 - smoothstep(0.23, 0.31, green_ratio);
	float cool_red = smoothstep(-0.15, -0.08, ink.b - ink.g);
	return saturation * hue * cool_red;
}

void vertex() {
	sprite_tint = COLOR;
	if (draw_warning_strokes) {
		float offset = floor(INSTANCE_CUSTOM.x * 4.0 + 0.01);
		VERTEX.x = mix(INSTANCE_CUSTOM.y, VERTEX.x, warning_hatch_length(offset, TIME));
	}
}

void fragment() {
	if (draw_warning_strokes) {
		float edge = 1.0 - smoothstep(0.32, 0.50, abs(UV.y - 0.5));
		float tip = 1.0 - smoothstep(0.93, 1.0, UV.x);
		COLOR = vec4(stroke_ink.rgb, stroke_ink.a * edge * tip) * sprite_tint;
	} else {
		vec4 mesh = texture(TEXTURE, UV);
		mesh.a *= 1.0 - red_ink(mesh.rgb);
		COLOR = mesh * sprite_tint;
	}
}
