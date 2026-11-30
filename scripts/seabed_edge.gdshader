shader_type canvas_item;

uniform sampler2D sand_texture : source_color, filter_linear;
uniform sampler2D surface_profile : filter_linear, repeat_disable;
uniform float surface_y = 1120.0;
uniform float surface_relief = 140.0;
uniform float solid_sand_y = 1165.0;

varying vec4 tint;

void vertex() {
	tint = COLOR;
}

void fragment() {
	float source_height = 1.0 / TEXTURE_PIXEL_SIZE.y;
	float y = UV.y * source_height;
	float cut = surface_y + (texture(surface_profile, vec2(UV.x, 0.5)).r - 0.5) * surface_relief;
	float coverage = smoothstep(cut - 1.2, cut + 1.2, y);
	if (coverage <= 0.0) {
		COLOR = vec4(0.0);
	} else {
		float progress = clamp((y - cut) / (source_height - cut), 0.0, 1.0);
		float fill_y = mix(solid_sand_y, source_height, progress) / source_height;
		// Skip the pale paper edge at the mirror join.
		float inset = TEXTURE_PIXEL_SIZE.x * 5.0;
		float art_x = mix(inset, 1.0 - inset, UV.x);
		vec4 sand = texture(sand_texture, vec2(art_x, fill_y));
		vec4 original = texture(TEXTURE, vec2(art_x, UV.y));
		COLOR = vec4(mix(sand.rgb, original.rgb, original.a), coverage) * tint;
	}
}
