shader_type canvas_item;

#include "res://scripts/marker_hatching.gdshaderinc"

const float LOWER_BODY_HEIGHT_SCALE = 0.36;

uniform bool marker_art = true;
uniform float art_density = 1.0;
uniform vec4 body_ink : source_color;
uniform vec4 lower_body_ink : source_color;
uniform vec4 lower_body_region = vec4(0.0);
uniform vec4 outline_ink : source_color = vec4(0.96863, 0.66275, 0.04314, 0.98);
uniform vec2 rim_anchor;
uniform sampler2D body_atlas : filter_linear, repeat_disable;
uniform sampler2D lower_body_atlas : filter_linear, repeat_disable;
uniform sampler2D mark_atlas : filter_linear, repeat_disable;
uniform vec4 mark_region;
uniform vec4 mark_box;
uniform vec4 mark_ink : source_color;
uniform vec4 ring_fill : source_color = vec4(0.0);

varying vec4 sprite_tint;

void vertex() {
	sprite_tint = COLOR;
}

// Separate the lime border in the source from the dark strokes and painted body.
float body_alpha(vec4 sample_color) {
	float green = sample_color.g - max(sample_color.r, sample_color.b);
	return sample_color.a * (1.0 - smoothstep(0.035, 0.17, green));
}

vec4 sample_body(vec2 uv, vec2 pixel_size) {
	vec4 body = texture(body_atlas, uv);
	if (!marker_art) {
		return body;
	}
	body.a = body_alpha(body);
	if (lower_body_region.w == 0.0 || body.a >= 0.999) {
		return body;
	}

	vec2 pixel = uv / pixel_size;
	float source_depth = (pixel.y - lower_body_region.y) / LOWER_BODY_HEIGHT_SCALE;
	if (source_depth < 0.0 || source_depth >= lower_body_region.w) {
		return body;
	}
	// The bottom of this crop narrows to keep the neighboring tentacles out of it.
	float inset = smoothstep(0.55 * lower_body_region.w, lower_body_region.w, source_depth) * 0.17 * lower_body_region.z;
	if (pixel.x < lower_body_region.x + inset || pixel.x >= lower_body_region.x + lower_body_region.z - inset) {
		return body;
	}

	vec2 source = vec2(pixel.x, lower_body_region.y + source_depth) * pixel_size;
	vec4 center = texture(lower_body_atlas, source);
	float center_alpha = body_alpha(center) * (1.0 - body.a);
	float alpha = body.a + center_alpha;
	return vec4((body.rgb * body.a + center.rgb * center_alpha) / max(alpha, 0.0001), alpha);
}

float hatch_alpha(vec2 uv, vec2 local_pixel, vec2 pixel_size, float body_coverage) {
	vec2 direction = vec2(0.7071, -0.7071);
	vec2 sideways = vec2(-direction.y, direction.x);
	float animation_phase = TAU * TIME * 1.35;
	float index;
	float stroke = marker_stroke(dot(local_pixel, sideways), dot(local_pixel, direction), animation_phase, 22.0, 8.5, 3.8, index);
	if (body_coverage >= 0.99 || stroke <= 0.001) {
		return 0.0;
	}

	float reach = marker_reach(index, animation_phase, 43.0) * art_density;
	float nearby = 0.0;
	for (int sample_index = 1; sample_index <= 4; sample_index++) {
		float distance_ratio = float(sample_index) / 4.0;
		vec2 along = direction * reach * distance_ratio * pixel_size;
		vec2 across = sideways * reach * distance_ratio * pixel_size * 0.82;
		float coverage = max(sample_body(uv + along, pixel_size).a, sample_body(uv - along, pixel_size).a);
		coverage = max(coverage, max(sample_body(uv + across, pixel_size).a, sample_body(uv - across, pixel_size).a));
		nearby = max(nearby, coverage * (1.0 - 0.25 * distance_ratio));
	}
	return stroke * nearby * (1.0 - body_coverage) * outline_ink.a;
}

void fragment() {
	vec4 jelly = sample_body(UV, TEXTURE_PIXEL_SIZE);
	float alpha = jelly.a;
	vec2 pixel = UV / TEXTURE_PIXEL_SIZE;
	if (marker_art) {
		float paint = smoothstep(0.035, 0.16, jelly.r - max(jelly.g, jelly.b)) * smoothstep(0.18, 0.43, jelly.r);
		bool in_lower_body = lower_body_region.w > 0.0 && pixel.y >= lower_body_region.y;
		vec3 ink_color = in_lower_body ? lower_body_ink.rgb : body_ink.rgb;
		float texture_grain = clamp(0.53 + dot(jelly.rgb, vec3(0.33, 0.23, 0.12)), 0.74, 1.10);
		jelly.rgb = mix(jelly.rgb, ink_color * texture_grain, paint);

		// Clip marks to the painted bell, so the long stripes meet its black edges.
		vec2 mark_uv = (pixel - mark_box.xy) / mark_box.zw;
		bool within_mark = all(greaterThanEqual(mark_uv, vec2(0.0))) && all(lessThanEqual(mark_uv, vec2(1.0)));
		if (paint > 0.0 && within_mark) {
			if (ring_fill.a > 0.0) {
				float first_center = length((mark_uv - vec2(0.256, 0.282)) * vec2(1.0, 0.9));
				float second_center = length((mark_uv - vec2(0.745, 0.697)) * vec2(1.0, 0.9));
				float center_fill = 1.0 - smoothstep(0.124, 0.155, min(first_center, second_center));
				jelly.rgb = mix(jelly.rgb, ring_fill.rgb, center_fill * paint * ring_fill.a);
			}
			vec4 mark = texture(mark_atlas, mark_region.xy + mark_uv * mark_region.zw);
			float grain = mix(0.82, 1.18, clamp(mark.r * 2.0, 0.0, 1.0));
			jelly.rgb = mix(jelly.rgb, mark_ink.rgb * grain, mark.a * paint * mark_ink.a);
		}
	}

	float hatch_coverage = hatch_alpha(UV, (pixel - rim_anchor) / art_density, TEXTURE_PIXEL_SIZE, alpha);
	float coverage = alpha + hatch_coverage;
	vec3 ink = (jelly.rgb * alpha + outline_ink.rgb * hatch_coverage) / max(coverage, 0.0001);
	COLOR = vec4(ink, coverage) * sprite_tint;
}
