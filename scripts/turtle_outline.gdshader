shader_type canvas_item;

uniform float outline_growth_pixels = 16.0;
uniform bool oiled = false;
uniform vec4 frame_uv = vec4(0.0, 0.0, 1.0, 1.0);
uniform sampler2D oil_art : source_color, filter_linear, repeat_disable;

varying vec4 tint;

void vertex() {
	tint = COLOR;
}

vec4 oil_stamp(vec2 local_uv, vec4 bounds) {
	vec2 uv = (local_uv - bounds.xy) / bounds.zw;
	if (any(lessThan(uv, vec2(0.0))) || any(greaterThan(uv, vec2(1.0)))) {
		return vec4(0.0);
	}
	return texture(oil_art, uv);
}

void fragment() {
	vec4 pigment = texture(TEXTURE, UV);
	if (oiled && pigment.a > 0.0) {
		vec2 local_uv = (UV - frame_uv.xy) / frame_uv.zw;
		vec4 shell_oil = oil_stamp(local_uv, vec4(0.31, 0.22, 0.33, 0.29));
		vec4 face_oil = oil_stamp(local_uv, vec4(0.72, 0.25, 0.135, 0.165));
		vec4 flipper_oil = oil_stamp(local_uv, vec4(0.20, 0.46, 0.19, 0.16));
		vec4 oil = shell_oil.a > face_oil.a ? shell_oil : face_oil;
		oil = oil.a > flipper_oil.a ? oil : flipper_oil;
		pigment.rgb = mix(pigment.rgb, oil.rgb * 0.68, oil.a * 0.97);
	}
	if (outline_growth_pixels > 0.0 && pigment.a < 0.98) {
		vec4 stroke = vec4(0.0);
		vec2 radius_uv = outline_growth_pixels * TEXTURE_PIXEL_SIZE;
		for (int i = 0; i < 8; i++) {
			float angle = TAU * float(i) / 8.0;
			vec4 nearby = texture(TEXTURE, UV + vec2(cos(angle), sin(angle)) * radius_uv);
			float green = nearby.g - max(nearby.r, nearby.b);
			nearby.a *= smoothstep(0.02, 0.05, green) * 0.85;
			if (nearby.a > stroke.a) {
				stroke = nearby;
			}
		}
		float added_alpha = stroke.a * (1.0 - pigment.a);
		float alpha = pigment.a + added_alpha;
		pigment.rgb = (pigment.rgb * pigment.a + stroke.rgb * added_alpha) / max(alpha, 0.001);
		pigment.a = alpha;
	}
	COLOR = pigment * tint;
}
