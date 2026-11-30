shader_type canvas_item;

uniform sampler2D paint : source_color, filter_linear, repeat_disable;
uniform vec4 swatch;
uniform vec4 ink_color : source_color = vec4(0.105, 0.172, 0.205, 1.0);

void fragment() {
	vec4 pigment = texture(paint, swatch.xy + UV * swatch.zw);
	float grain = max(pigment.r, max(pigment.g, pigment.b));
	vec3 ink = ink_color.rgb * mix(0.67, 1.38, grain);
	COLOR = vec4(ink, pigment.a * ink_color.a);
}
