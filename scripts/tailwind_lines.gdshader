shader_type canvas_item;
render_mode unshaded;

uniform float flow_time = 0.0;

void fragment() {
	float lane = UV.y * 29.0;
	vec3 seed = fract(sin(floor(lane) * vec3(127.1, 311.7, 74.7) + vec3(1.6, 3.2, 5.1)) * 43758.5453);
	float repeat = UV.x * mix(1.1, 2.0, seed.x) + flow_time * mix(0.62, 1.26, seed.y) + seed.x;
	float lengthwise = (fract(repeat) - 0.5) / mix(0.06, 0.16, seed.z);
	float taper = smoothstep(-1.0, -0.60, lengthwise) * (1.0 - smoothstep(-0.64, 1.0, lengthwise));
	float center = mix(0.20, 0.79, seed.z) - clamp(lengthwise, -1.0, 1.0) * 0.065;
	float thickness = mix(0.036, 0.070, seed.y) * mix(0.35, 1.0, taper);
	float edge = fwidth(lane) * 0.55;
	float stroke = 1.0 - smoothstep(thickness - edge, thickness + edge, abs(fract(lane) - center));
	float edge_strength = mix(0.34, 1.0, smoothstep(0.14, 0.44, abs(UV.x - 0.5)));
	float water = smoothstep(0.12, 0.22, UV.y) * (1.0 - smoothstep(0.69, 0.86, UV.y));
	float alpha = COLOR.a * stroke * taper * edge_strength * water * mix(0.43, 0.81, seed.z);
	COLOR = vec4(0.75, 0.97, 1.0, alpha);
}
