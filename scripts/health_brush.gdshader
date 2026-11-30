shader_type canvas_item;

uniform sampler2D paint : source_color, filter_linear, repeat_disable;
uniform vec4 swatch;
uniform vec2 painted_span;
uniform vec2 panel_size;
uniform float filled = 0.0;
uniform float elapsed = 0.0;
uniform bool turtle_icon = false;

varying float opacity;

void vertex() {
	opacity = COLOR.a;
}

vec4 read_paint(vec2 local) {
	return texture(paint, swatch.xy + clamp(local, vec2(0.0), vec2(1.0)) * swatch.zw);
}

float line_seed(float index) {
	return fract(sin(index * 12.9898) * 43758.5453);
}

float stroke_length(float index) {
	float tick = floor(elapsed * 8.0);
	float hold_frames = 2.0 + floor(line_seed(index + 9.0) * 6.0);
	float offset = floor(line_seed(index + 32.0) * 24.0);
	float shape = mod(floor((tick + offset) / hold_frames), 4.0);
	if (shape < 1.0) {
		return 1.5;
	}
	if (shape < 2.0) {
		return 4.8;
	}
	if (shape < 3.0) {
		return 3.0;
	}
	return 6.7;
}

void fragment() {
	vec2 pixel = UV * panel_size;
	vec4 pigment = read_paint(UV);
	float paint_boundary = mix(painted_span.x, painted_span.y, filled);
	float cut = paint_boundary + 0.004 * sin(pixel.y * 0.48);
	float active = (1.0 - smoothstep(cut - 0.004, cut + 0.004, UV.x)) * step(0.001, filled);
	active = max(active, step(0.999, filled));

	float spacing = turtle_icon ? 4.8 : 4.4;
	float across = pixel.x + pixel.y * (turtle_icon ? 0.23 : 0.10);
	float index = floor(across / spacing);
	float seed = line_seed(index);
	float line_x = (index + mix(0.27, 0.73, seed)) * spacing;
	float width = mix(0.45, 0.86, seed);
	float line = 1.0 - smoothstep(width, width + 0.65, abs(across - line_x));
	float length = stroke_length(index) * mix(0.72, 1.13, seed) * (turtle_icon ? 1.18 : 1.0);
	vec2 reach = vec2(turtle_icon ? -0.23 : -0.10, 1.0) * length / panel_size;
	vec4 above = read_paint(UV - reach);
	vec4 below = read_paint(UV + reach * mix(0.69, 1.0, seed));
	vec4 edge = above.a > below.a ? above : below;
	float coverage = edge.a;
	vec3 stroke_rgb = clamp(edge.rgb * 1.10 + vec3(0.05), 0.0, 1.0);
	if (turtle_icon) {
		vec2 side_reach = vec2(length * 0.7, 0.0) / panel_size;
		coverage = max(coverage, max(read_paint(UV + side_reach).a, read_paint(UV - side_reach).a));
		stroke_rgb = mix(vec3(0.28, 0.54, 0.18), vec3(0.50, 0.75, 0.28), seed);
	}
	float stroke_alpha = line * coverage * (1.0 - pigment.a) * 0.93;
	float body_alpha = pigment.a;
	float alpha = body_alpha + stroke_alpha * (1.0 - body_alpha);
	vec3 rgb = (pigment.rgb * body_alpha + stroke_rgb * stroke_alpha * (1.0 - body_alpha)) / max(alpha, 0.0001);
	COLOR = vec4(rgb, alpha * active * opacity);
}
