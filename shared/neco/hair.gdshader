shader_type canvas_item;
// Dyes Neco-Arc's hair and ears, to tell one from another. Her hair is the only thing in her picture
// that is both yellow or brown and strongly coloured: her skin is paler, and the rest is another hue.

uniform bool is_dyed = false;
uniform vec4 hair : source_color = vec4(1.0);

const float MIN_HUE = 18.0;
const float MAX_HUE = 55.0;
const float MIN_SATURATION = 0.5;

void fragment() {
	vec3 color = COLOR.rgb;
	float high = max(color.r, max(color.g, color.b));
	float low = min(color.r, min(color.g, color.b));
	float range = high - low;
	bool is_warm = color.r >= color.g && color.g >= color.b;

	if (is_dyed && is_warm && range > MIN_SATURATION * high) {
		float hue = 60.0 * (color.g - color.b) / range;
		if (hue > MIN_HUE && hue < MAX_HUE) {
			COLOR.rgb = hair.rgb * high;
		}
	}
}
