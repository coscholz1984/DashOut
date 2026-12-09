shader_type canvas_item;

// Animated light sweep.
uniform float sweep_speed : hint_range(0.0, 2.0) = 0.35;
uniform float sweep_width : hint_range(0.01, 0.2) = 0.055;
uniform float sweep_strength : hint_range(0.0, 2.0) = 0.65;
uniform float sweep_angle : hint_range(-1.0, 1.0) = 0.35;

void fragment() {
	// Preserve the original PNG colors and transparency.
	vec4 tex = texture(TEXTURE, UV);

	// Move the highlight diagonally across the logo.
	float diagonal = UV.x + (UV.y - 0.5) * sweep_angle;
	float sweep_pos = fract(TIME * sweep_speed) * 1.8 - 0.4;

	// Soft, narrow highlight with a smooth falloff.
	float distance_to_sweep = (diagonal - sweep_pos) / sweep_width;
	float sweep = exp(-distance_to_sweep * distance_to_sweep);

	// Restrict the effect to visible parts of the logo.
	sweep *= tex.a;

	// Cool white-blue highlight.
	vec3 highlight = vec3(0.65, 0.9, 1.0);

	// Add brightness without darkening the original image.
	tex.rgb += highlight * sweep * sweep_strength;

	COLOR = tex;
}