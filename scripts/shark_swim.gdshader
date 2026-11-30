shader_type canvas_item;

uniform vec4 frame_uv = vec4(0.0, 0.0, 0.16666667, 0.25);
uniform float swim_phase = 0.0;
uniform float tail_swing_pixels = 20.0;
uniform float body_sway_pixels = 6.0;
uniform float motion_strength = 1.0;

const float VERTICAL_PADDING = 1.5;
varying vec4 tint;

void vertex() {
	tint = COLOR;
	VERTEX.y *= VERTICAL_PADDING;
}

void fragment() {
	vec2 local_uv = (UV - frame_uv.xy) / frame_uv.zw;
	local_uv.y = (local_uv.y - 0.5) * VERTICAL_PADDING + 0.5;
	float body_weight = smoothstep(0.22, 0.58, local_uv.x);
	float tail_weight = smoothstep(0.55, 0.9, local_uv.x);
	float bend = sin(swim_phase - local_uv.x * 3.6);
	float displacement = bend * (body_sway_pixels * body_weight + tail_swing_pixels * tail_weight);
	local_uv.y += displacement * motion_strength / 204.0;
	vec2 sample_uv = frame_uv.xy + clamp(local_uv, vec2(0.0), vec2(1.0)) * frame_uv.zw;
	vec4 pigment = texture(TEXTURE, sample_uv);
	float inside = step(0.0, local_uv.x) * step(local_uv.x, 1.0)
		* step(0.0, local_uv.y) * step(local_uv.y, 1.0);
	COLOR = pigment * tint * vec4(1.0, 1.0, 1.0, inside);
}
