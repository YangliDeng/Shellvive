shader_type canvas_item;
render_mode unshaded;

uniform sampler2D plastic_piece : source_color, filter_linear, repeat_disable;
uniform int bag_count = 0;
uniform vec2 viewport_size = vec2(1280.0, 720.0);
uniform vec2 turtle_uv = vec2(0.5);
uniform float oil_strength = 0.0;
uniform float bag_time = 0.0;
uniform float bag_enter_progress = 0.0;
uniform float bag_close_progress = 0.0;
uniform float bag_exit_progress = 0.0;
uniform vec3 bag_phase = vec3(0.0);

vec4 piece_at(vec2 uv, vec2 center, vec2 size, float angle, bool mirrored, float brightness) {
	float aspect = viewport_size.x / viewport_size.y;
	vec2 relative = (uv - center) * vec2(aspect, 1.0);
	float turn_cos = cos(angle);
	float turn_sin = sin(angle);
	vec2 local = vec2(turn_cos * relative.x + turn_sin * relative.y,
		-turn_sin * relative.x + turn_cos * relative.y);
	vec2 art_uv = local / (size * vec2(aspect, 1.0)) + 0.5;
	if (mirrored) {
		art_uv.x = 1.0 - art_uv.x;
	}
	if (any(lessThan(art_uv, vec2(0.0))) || any(greaterThan(art_uv, vec2(1.0)))) {
		return vec4(0.0);
	}

	vec4 piece = texture(plastic_piece, art_uv);
	float grain = fract(sin(dot(floor(art_uv * vec2(760.0, 950.0)), vec2(12.9898, 78.233))) * 43758.5453) - 0.5;
	vec3 ink = max(vec3(0.0), piece.rgb * brightness + grain * 0.038);
	return vec4(ink * piece.a, piece.a);
}

vec4 over(vec4 front, vec4 back) {
	return front + back * (1.0 - front.a);
}

vec4 bag_pieces(vec2 uv) {
	float closing = bag_count == 2 ? smoothstep(0.0, 1.0, bag_close_progress) : 0.0;
	float lane_x = mix(clamp(turtle_uv.x, 0.29, 0.71), 0.5, closing);
	float left_swing = sin(bag_time * 3.75 + bag_phase.x);
	float right_swing = sin(bag_time * 4.22 + bag_phase.y);
	float left_space = 1.0 - smoothstep(0.06, 0.16, turtle_uv.x);
	float right_space = smoothstep(0.84, 0.94, turtle_uv.x);
	vec2 left_center = vec2(lane_x - 0.49 + 0.031 * left_swing - 0.033 * left_space * (1.0 - closing), 0.484);
	vec2 right_center = vec2(lane_x + 0.50 + 0.037 * right_swing + 0.033 * right_space * (1.0 - closing), 0.544);
	float left_enter = smoothstep(0.0, 0.87, bag_enter_progress);
	float right_enter = smoothstep(0.11, 1.0, bag_enter_progress);
	float left_exit = smoothstep(0.10, 0.94, bag_exit_progress);
	float right_exit = smoothstep(0.22, 1.0, bag_exit_progress);
	float side_margin = 0.28 + 0.17 * viewport_size.y / viewport_size.x;
	float left_offscreen = -side_margin;
	float right_offscreen = 1.0 + side_margin;
	left_center.x = mix(left_offscreen, mix(left_center.x, left_offscreen, left_exit), left_enter);
	right_center.x = mix(right_offscreen, mix(right_center.x, right_offscreen, right_exit), right_enter);

	// Start the side pieces in opposite directions and let their different rates drift apart.
	float left_tilt = 0.10 * left_swing + 0.023 + 0.13 * (1.0 - left_enter + left_exit);
	float right_tilt = 0.11 * right_swing - 0.045 - 0.12 * (1.0 - right_enter + right_exit);
	vec4 left = piece_at(uv, left_center, vec2(0.53, 1.33), left_tilt, true, 0.90);
	vec4 right = piece_at(uv, right_center, vec2(0.54, 1.27), right_tilt, false, 0.79);
	vec4 sides = over(right, left);
	float middle_exit = smoothstep(0.0, 0.84, bag_exit_progress);
	if (closing <= 0.0 || middle_exit >= 1.0) {
		return sides;
	}

	float middle_swing = sin(bag_time * 3.09 + bag_phase.z);
	float middle_margin = 0.37 + 0.17 * viewport_size.y / viewport_size.x;
	float middle_x = mix(1.0 + middle_margin, lane_x + 0.029 * middle_swing, closing);
	vec2 middle_center = vec2(mix(middle_x, -middle_margin, middle_exit), 0.516);
	float middle_tilt = 0.091 * middle_swing + 0.14 * (1.0 - closing) - 0.10 * middle_exit;
	vec4 middle = piece_at(uv, middle_center, vec2(0.70, 1.22), middle_tilt, false, 1.04);
	return over(middle, sides);
}

void fragment() {
	vec4 bags = vec4(0.0);
	if (bag_count > 0) {
		bags = bag_pieces(UV);
	}

	float radius = min(viewport_size.x, viewport_size.y) * 0.14;
	float distance_to_turtle = length((UV - turtle_uv) * viewport_size);
	float oil_darkness = mix(0.22, 0.985, smoothstep(radius * 0.55, radius * 1.15, distance_to_turtle));
	float visible_oil = oil_darkness * oil_strength * (1.0 - bags.a);
	float alpha = bags.a + visible_oil;
	vec3 shade = bags.rgb + vec3(0.018, 0.025, 0.042) * visible_oil;
	COLOR = vec4(shade / max(alpha, 0.0001), alpha);
}
