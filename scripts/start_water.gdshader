shader_type canvas_item;
render_mode unshaded;

uniform vec4 sky : source_color = vec4(0.388235, 0.772549, 0.854902, 1.0);
uniform vec4 teal : source_color = vec4(0.282353, 0.666667, 0.678431, 1.0);
uniform vec4 cerulean : source_color = vec4(0.015686, 0.572549, 0.760784, 1.0);
uniform vec4 ocean : source_color = vec4(0.003922, 0.376471, 0.392157, 1.0);
uniform vec4 arctic : source_color = vec4(0.509804, 0.933333, 0.992157, 1.0);

float speed_lines(vec2 uv) {
	float lane = uv.y * 25.0;
	vec3 variation = fract(sin(floor(lane) * vec3(127.1, 311.7, 74.7) + vec3(1.6, 3.2, 5.1)) * 43758.5453);
	float flow = uv.x + TIME * mix(0.18, 0.42, variation.y) + variation.x;
	float along = (fract(flow) - 0.5) / mix(0.013, 0.055, variation.z);
	float taper = smoothstep(-1.0, -0.68, along) * (1.0 - smoothstep(-0.40, 1.0, along));
	float center = mix(0.22, 0.78, variation.z) - clamp(along, -1.0, 1.0) * 0.035;
	float width = mix(0.032, 0.064, variation.y) * mix(0.33, 1.0, taper);
	float aa = fwidth(uv.y) * 18.0;
	float stroke = 1.0 - smoothstep(width - aa, width + aa, abs(fract(lane) - center));
	float clear_center = mix(0.47, 1.0, smoothstep(0.15, 0.44, abs(uv.x - 0.5)));
	return stroke * taper * clear_center * mix(0.20, 0.38, variation.y);
}

void fragment() {
	float depth = UV.y;
	vec3 water = mix(sky.rgb, teal.rgb, smoothstep(0.12, 0.55, depth));
	water = mix(water, cerulean.rgb, smoothstep(0.30, 0.78, depth));
	water = mix(water, ocean.rgb, smoothstep(0.65, 1.0, depth));
	vec2 surface_center = vec2(0.72 + sin(TIME * 0.42) * 0.07, -0.06);
	float surface = 1.0 - smoothstep(0.0, 0.68, length((UV - surface_center) * vec2(0.86, 1.0)));
	float bend = sin(TAU * (depth * 0.68 + TIME * 0.035)) * 0.18;
	float current = 0.5 + 0.5 * sin(TAU * (UV.x * 2.25 - depth * 0.78 + TIME * 0.15 + bend));
	float light = smoothstep(0.48, 1.0, current) * (1.0 - depth * 0.52) * 0.22;
	water = mix(water, arctic.rgb, surface * 0.75);
	water = mix(water, arctic.rgb, light);

	vec2 drift = vec2(sin(TIME * 0.61 + depth * 2.0) * 0.026, sin(TIME * 0.53 + UV.x * 3.0) * 0.006);
	vec2 sample_uv = mix(vec2(0.03, 0.015), vec2(0.945, 0.985), UV) + drift;
	float marker = texture(TEXTURE, sample_uv).g - texture(TEXTURE, sample_uv + vec2(0.027, 0.0)).g;
	vec3 speed_ink = mix(arctic.rgb, vec3(0.92, 1.0, 0.99), 0.26);
	COLOR = vec4(mix(water + marker * 0.48, speed_ink, speed_lines(UV)), 1.0);
}
