shader_type canvas_item;

uniform bool outline_only = false;
uniform float animation_time = 0.0;
uniform float motion_pixels = 6.0;
uniform float animation_fps = 6.666667;
uniform float swim_phase = 0.0;
uniform float swim_motion_scale = 1.0;
uniform float outline_growth_pixels = 16.0;
uniform vec4 mouth_bounds = vec4(140.0, 230.0, 260.0, 310.0);

const float OUTLINE_QUAD_SCALE = 1.18;
varying vec4 tint;

float red_ink(vec4 pigment, vec2 pixel) {
	float red = step(pigment.g * 1.1, pigment.r)
		* step(pigment.b * 1.08, pigment.r) * step(0.25, pigment.r);
	bool mouth = pixel.x >= mouth_bounds.x && pixel.x <= mouth_bounds.z
		&& pixel.y >= mouth_bounds.y && pixel.y <= mouth_bounds.w;
	return mouth ? 0.0 : red;
}

void vertex() {
	tint = COLOR;
	if (outline_only) {
		VERTEX *= OUTLINE_QUAD_SCALE;
	}
}

void fragment() {
	vec2 art_uv = outline_only ? (UV - vec2(0.5)) * OUTLINE_QUAD_SCALE + vec2(0.5) : UV;
	vec2 sample_uv = art_uv;
	float body_weight = smoothstep(0.22, 0.42, art_uv.x) * (1.0 - smoothstep(0.59, 0.78, art_uv.x));
	float tail_weight = smoothstep(0.60, 0.93, art_uv.x);
	float body_bend = 0.5 - 0.5 * cos(swim_phase - (art_uv.x - 0.45) * 2.8);
	float tail_bend = 0.5 - 0.5 * cos(swim_phase + 0.35);
	float swim_offset = 84.0 * tail_weight * tail_bend - 34.0 * body_weight * body_bend;
	sample_uv.x += swim_offset * swim_motion_scale * TEXTURE_PIXEL_SIZE.x;
	if (outline_only) {
		float tick = mod(floor(animation_time * animation_fps), 4.0);
		vec2 wave = vec2(sin(art_uv.y * 12.0 + tick * 2.7), cos(art_uv.x * 10.0 + tick * 1.9));
		sample_uv += wave * motion_pixels * TEXTURE_PIXEL_SIZE;
	}
	vec4 pigment = texture(TEXTURE, sample_uv);
	float ink = red_ink(pigment, sample_uv / TEXTURE_PIXEL_SIZE);
	pigment.a *= outline_only ? ink : 1.0 - ink;
	if (outline_only && outline_growth_pixels > 0.0 && pigment.a < 0.98) {
		vec2 radius_uv = outline_growth_pixels * TEXTURE_PIXEL_SIZE;
		for (int i = 0; i < 8; i++) {
			float angle = TAU * float(i) / 8.0;
			vec2 near_uv = sample_uv + vec2(cos(angle), sin(angle)) * radius_uv;
			vec4 nearby = texture(TEXTURE, near_uv);
			nearby.a *= red_ink(nearby, near_uv / TEXTURE_PIXEL_SIZE) * 0.85;
			if (nearby.a > pigment.a) {
				pigment = nearby;
			}
		}
	}
	COLOR = pigment * tint;
}
