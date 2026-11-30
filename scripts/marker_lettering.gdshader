shader_type canvas_item;

uniform vec4 deep_ink : source_color = vec4(0.075, 0.19, 0.34, 1.0);
uniform vec4 teal_ink : source_color = vec4(0.12, 0.52, 0.52, 1.0);
uniform vec4 light_ink : source_color = vec4(0.56, 0.83, 0.74, 1.0);
uniform bool felt_tip = false;
uniform vec2 ink_gradient_span = vec2(70.0, 660.0);

varying float opacity;
varying float lettering_x;

void vertex() {
	opacity = COLOR.a;
	lettering_x = VERTEX.x;
}

float ink_coverage(vec4 pigment) {
	float blue_green = max(pigment.g, pigment.b) - pigment.r;
	return smoothstep(0.045, 0.23, blue_green) * pigment.a;
}

float ink_noise(vec2 cell) {
	return fract(sin(dot(cell, vec2(127.1, 311.7))) * 43758.5453);
}

float ink_wash(vec2 at) {
	vec2 cell = floor(at);
	vec2 weight = smoothstep(vec2(0.0), vec2(1.0), fract(at));
	float top = mix(ink_noise(cell), ink_noise(cell + vec2(1.0, 0.0)), weight.x);
	float bottom = mix(ink_noise(cell + vec2(0.0, 1.0)), ink_noise(cell + vec2(1.0)), weight.x);
	return mix(top, bottom, weight.y);
}

void fragment() {
	vec4 pigment = texture(TEXTURE, UV);
	float ink = ink_coverage(pigment);
	vec2 radius = min(fwidth(UV), TEXTURE_PIXEL_SIZE * 7.0);
	vec2 horizontal = vec2(radius.x, 0.0);
	vec2 vertical = vec2(0.0, radius.y);
	float edge = max(ink_coverage(texture(TEXTURE, UV - horizontal)), ink_coverage(texture(TEXTURE, UV + horizontal)));
	edge = max(edge, max(ink_coverage(texture(TEXTURE, UV - vertical)), ink_coverage(texture(TEXTURE, UV + vertical))));
	vec2 diagonal = radius * 0.71;
	edge = max(edge, max(ink_coverage(texture(TEXTURE, UV - diagonal)), ink_coverage(texture(TEXTURE, UV + diagonal))));
	diagonal.y *= -1.0;
	edge = max(edge, max(ink_coverage(texture(TEXTURE, UV - diagonal)), ink_coverage(texture(TEXTURE, UV + diagonal))));
	vec2 atlas_pixel = UV / TEXTURE_PIXEL_SIZE;
	float wash = ink_wash(atlas_pixel / 54.0);
	float marker_tone = smoothstep(0.19, 0.75, max(pigment.b, pigment.g));
	float teal = clamp(wash * 0.73 + marker_tone * 0.38 - 0.04, 0.0, 1.0);
	float detail = smoothstep(0.43, 0.79, pigment.g) * smoothstep(0.04, 0.23, pigment.g - pigment.r);
	vec3 paint = mix(mix(deep_ink.rgb, teal_ink.rgb, teal), light_ink.rgb, detail);
	vec3 outline = vec3(0.85, 0.95, 0.90);
	float alpha = max(ink, edge);
	vec3 color = mix(outline, paint, ink / max(alpha, 0.0001));
	if (felt_tip) {
		float gradient = smoothstep(ink_gradient_span.x, ink_gradient_span.y, lettering_x);
		vec3 blue = mix(deep_ink.rgb, teal_ink.rgb, gradient);
		// Elongated bands mimic the ink left by the fibers in a felt nib.
		vec2 nib = vec2(atlas_pixel.x + 0.45 * atlas_pixel.y, atlas_pixel.y - 0.45 * atlas_pixel.x);
		float streak = ink_wash(nib / vec2(29.0, 3.2));
		float fiber = ink_noise(floor(atlas_pixel * 0.8));
		float ink_load = smoothstep(0.24, 0.78, streak * 0.66 + wash * 0.23 + fiber * 0.11);
		vec3 saturated = blue * mix(1.0, 0.64, ink_load);
		vec3 drier = mix(saturated, light_ink.rgb, 0.36 * (1.0 - ink_load));
		float bleed = max(0.0, edge - ink) * mix(0.18, 0.52, fiber);
		alpha = clamp(ink * mix(0.88, 1.0, ink_load) + bleed, 0.0, 1.0);
		color = mix(blue * 0.72, drier, ink / max(ink + bleed, 0.0001));
	}
	COLOR = vec4(color, alpha * opacity);
}
