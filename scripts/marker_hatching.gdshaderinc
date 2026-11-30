float marker_variation(float index) {
	return fract(sin(index * 12.9898) * 43758.5453);
}

float marker_stroke(float across, float along, float animation_phase, float spacing, float width_pixels, float sway, out float index) {
	float moving_across = across - sin(animation_phase + along * 0.025) * sway;
	index = floor(moving_across / spacing);
	float seed = marker_variation(index);
	float phase = animation_phase + TAU * seed;
	float center = (index + mix(0.38, 0.62, seed)) * spacing;
	float bend = sin(along * 0.068 + phase) * min(2.5, spacing * 0.075);
	float width = min(width_pixels * mix(0.68, 1.3, marker_variation(index + 7.0)), spacing * 0.56);
	float half_width = width * 0.5;
	float antialias = max(1.0, fwidth(across) * 0.5);
	return 1.0 - smoothstep(half_width - antialias, half_width + antialias, abs(moving_across - center - bend));
}

float marker_reach(float index, float animation_phase, float length_pixels) {
	float phase = animation_phase + TAU * marker_variation(index);
	return length_pixels * (mix(0.58, 1.0, marker_variation(index + 19.0)) + 0.20 * sin(phase));
}

const float WARNING_HATCH_SHORT = 0.39;
const float WARNING_HATCH_MEDIUM = 0.68;

float warning_hatch_length(float offset, float elapsed) {
	float beat = mod(floor(elapsed * 6.0) + offset, 4.0);
	if (beat == 0.0) {
		return 1.0;
	}
	return beat == 2.0 ? WARNING_HATCH_MEDIUM : WARNING_HATCH_SHORT;
}
