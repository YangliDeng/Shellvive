shader_type canvas_item;

#include "res://scripts/marker_hatching.gdshaderinc"

uniform float outline_radius = 5.0;
uniform vec4 outline_ink : source_color = vec4(0.83, 0.12, 0.15, 0.84);
uniform float ink_hue_offset = 0.0;
uniform bool hide_red_edge = false;

vec3 rotate_pigment(vec3 rgb) {
	float brightest = max(rgb.r, max(rgb.g, rgb.b));
	float darkest = min(rgb.r, min(rgb.g, rgb.b));
	float chroma = brightest - darkest;
	float divisor = max(chroma, 0.001);
	float hue;
	if (brightest == rgb.r) {
		hue = (rgb.g - rgb.b) / divisor;
	} else if (brightest == rgb.g) {
		hue = 2.0 + (rgb.b - rgb.r) / divisor;
	} else {
		hue = 4.0 + (rgb.r - rgb.g) / divisor;
	}

	hue = mod(hue, 6.0);
	// Preserve the dark marker strokes and the red contour in the sprite sheet.
	float pigment = smoothstep(0.16, 0.36, brightest) * smoothstep(0.035, 0.11, chroma);
	float distance_from_red = min(hue, 6.0 - hue);
	pigment *= smoothstep(0.15, 0.34, distance_from_red);

	vec3 shifted = clamp(abs(mod(hue + ink_hue_offset + vec3(0.0, 4.0, 2.0), 6.0) - 3.0) - 1.0, 0.0, 1.0);
	return mix(rgb, darkest + chroma * shifted, pigment);
}

float red_edge_alpha(vec3 source_ink) {
	float red_edge = source_ink.r - max(source_ink.g, source_ink.b);
	float red_hue = abs(source_ink.g - source_ink.b) / max(red_edge, 0.001);
	return smoothstep(0.10, 0.29, red_edge) * (1.0 - smoothstep(0.14, 0.35, red_hue));
}

float body_alpha(vec4 pigment) {
	return pigment.a * (hide_red_edge ? 1.0 - red_edge_alpha(pigment.rgb) : 1.0);
}

void fragment() {
	vec4 plastic = COLOR;
	if (hide_red_edge) {
		plastic.a *= 1.0 - red_edge_alpha(texture(TEXTURE, UV).rgb);
	}
	if (ink_hue_offset != 0.0) {
		plastic.rgb = rotate_pigment(plastic.rgb);
	}
	float ink_alpha = 0.0;
	if (outline_radius > 0.0 && outline_ink.a > 0.0 && plastic.a < 0.999) {
		vec2 pixel = UV / TEXTURE_PIXEL_SIZE;
		vec2 direction = vec2(0.7071, -0.7071);
		vec2 perpendicular = vec2(-direction.y, direction.x);
		float index;
		float stroke = marker_stroke(dot(pixel, perpendicular), dot(pixel, direction), 0.0,
			outline_radius * 1.85, outline_radius * 0.43, 0.0, index);
		if (stroke > 0.001) {
			float length_scale = warning_hatch_length(mod(index, 4.0), TIME);
			vec2 reach = outline_radius * TEXTURE_PIXEL_SIZE;
			float steps[3] = float[3](WARNING_HATCH_SHORT, WARNING_HATCH_MEDIUM, 1.0);
			float coverage = 0.0;
			for (int band = 0; band < 3; band++) {
				if (steps[band] > length_scale) {
					break;
				}
				for (int side = 0; side < 8; side++) {
					float angle = TAU * float(side) / 8.0;
					vec2 at = UV + vec2(cos(angle), sin(angle)) * reach * steps[band];
					coverage = max(coverage, body_alpha(texture(TEXTURE, at)));
				}
			}
			ink_alpha = stroke * coverage * (1.0 - plastic.a) * outline_ink.a;
		}
	}
	float alpha = plastic.a + ink_alpha;
	vec3 ink = plastic.rgb * plastic.a + outline_ink.rgb * ink_alpha;
	COLOR = vec4(ink / max(alpha, 0.0001), alpha);
}
