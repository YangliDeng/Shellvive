shader_type canvas_item;

#include "res://scripts/marker_hatching.gdshaderinc"

uniform sampler2D body_mask : filter_linear, repeat_disable;
uniform vec4 stroke_color : source_color = vec4(0.95, 0.64, 0.16, 0.96);
uniform float stroke_spacing_pixels : hint_range(12.0, 36.0, 1.0) = 16.0;
uniform float stroke_length_pixels : hint_range(20.0, 180.0, 1.0) = 82.0;
uniform float stroke_width_pixels : hint_range(3.0, 15.0, 0.5) = 9.0;
uniform float stroke_sway_pixels : hint_range(0.0, 24.0, 1.0) = 13.0;
uniform float stroke_cycles_per_second : hint_range(0.0, 4.0, 0.1) = 1.5;

uniform vec2 stroke_direction = vec2(0.259, 0.966);
uniform vec2 side_stroke_direction = vec2(0.94, 0.342);
uniform float outline_padding : hint_range(0.0, 180.0, 1.0) = 64.0;
uniform bool full_outline = false;
uniform bool show_outline = true;
uniform bool anchored_warning = false;
uniform float ink_hue_offset = 0.0;

varying vec4 sprite_tint;

void vertex() {
	sprite_tint = COLOR;
	if (show_outline) {
		VERTEX += (UV - vec2(0.5)) * (2.0 * outline_padding);
	}
}

float outline_alpha(vec2 art_uv, float silhouette, vec2 pixel_size) {
	vec2 pixel = art_uv / pixel_size;
	float side_weight = smoothstep(0.62, 0.71, art_uv.x) * smoothstep(0.06, 0.14, art_uv.y)
		* (1.0 - smoothstep(0.59, 0.68, art_uv.y));
	vec2 direction = normalize(mix(stroke_direction, side_stroke_direction, side_weight));
	vec2 side_anchor = vec2(0.70, 0.39) / pixel_size;
	vec2 from_anchor = pixel - side_anchor;
	float across = dot(from_anchor, vec2(-direction.y, direction.x))
		+ dot(side_anchor, vec2(-stroke_direction.y, stroke_direction.x));
	float along = dot(from_anchor, direction) + dot(side_anchor, stroke_direction);
	float animation_phase = anchored_warning ? 0.0 : TAU * TIME * stroke_cycles_per_second;
	float sway = anchored_warning ? 0.0 : stroke_sway_pixels;
	float index;
	float stroke = marker_stroke(across, along, animation_phase, stroke_spacing_pixels, stroke_width_pixels, sway, index);
	if (stroke <= 0.001 || silhouette >= 0.999) {
		return 0.0;
	}
	float reach = marker_reach(index, animation_phase, stroke_length_pixels);
	float visible_length = anchored_warning ? warning_hatch_length(mod(index, 4.0), TIME) : 1.0;
	float sample_count = anchored_warning ? 8.0 : 6.0;
	float near_body = 0.0;
	for (int sample_index = 1; sample_index <= 8; sample_index++) {
		float distance_ratio = float(sample_index) / sample_count;
		if (distance_ratio > visible_length) {
			break;
		}
		vec2 offset = direction * reach * distance_ratio * pixel_size;
		float coverage = max(texture(body_mask, art_uv + offset).a, texture(body_mask, art_uv - offset).a);
		if (full_outline) {
			vec2 perpendicular = vec2(-direction.y, direction.x);
			vec2 side_offset = perpendicular * reach * 0.8 * distance_ratio * pixel_size;
			coverage = max(coverage, max(texture(body_mask, art_uv + side_offset).a, texture(body_mask, art_uv - side_offset).a));
			vec2 diagonal_a = normalize(direction + perpendicular) * reach * 0.9 * distance_ratio * pixel_size;
			vec2 diagonal_b = normalize(direction - perpendicular) * reach * 0.9 * distance_ratio * pixel_size;
			coverage = max(coverage, max(texture(body_mask, art_uv + diagonal_a).a, texture(body_mask, art_uv - diagonal_a).a));
			coverage = max(coverage, max(texture(body_mask, art_uv + diagonal_b).a, texture(body_mask, art_uv - diagonal_b).a));
		}
		near_body = max(near_body, coverage * (1.0 - 0.24 * distance_ratio));
	}

	return stroke_color.a * stroke * near_body * (1.0 - silhouette);
}

void fragment() {
	float padding = show_outline ? outline_padding : 0.0;
	vec2 art_uv = UV + (UV - vec2(0.5)) * (2.0 * padding) * TEXTURE_PIXEL_SIZE;
	vec4 box = texture(TEXTURE, art_uv);
	float silhouette = texture(body_mask, art_uv).a;
	box.a *= silhouette;

	if (ink_hue_offset != 0.0) {
		float red_pigment = smoothstep(0.04, 0.2, box.r - max(box.g, box.b));
		float low = min(box.g, box.b);
		float chroma = max(box.r - low, 0.001);
		float hue = (box.g - box.b) / chroma + ink_hue_offset;
		vec3 shifted = clamp(abs(mod(hue + vec3(0.0, 4.0, 2.0), 6.0) - 3.0) - 1.0, 0.0, 1.0);
		vec3 pigment = low + chroma * shifted;
		float luminance = dot(pigment, vec3(0.2126, 0.7152, 0.0722));
		pigment = mix(vec3(luminance), pigment, 0.63) * 0.88;
		box.rgb = mix(box.rgb, pigment, red_pigment);
	}

	float stroke_alpha = show_outline ? outline_alpha(art_uv, silhouette, TEXTURE_PIXEL_SIZE) : 0.0;
	float alpha = box.a + stroke_alpha * (1.0 - box.a);
	vec3 rgb = (box.rgb * box.a + stroke_color.rgb * stroke_alpha * (1.0 - box.a)) / max(alpha, 0.0001);
	COLOR = vec4(rgb, alpha) * sprite_tint;
}
