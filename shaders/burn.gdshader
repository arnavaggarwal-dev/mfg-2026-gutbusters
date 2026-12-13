shader_type canvas_item;

uniform float burn : hint_range(0.0, 1.0) = 0.0;
uniform vec4 edge_color : source_color = vec4(0.996, 0.682, 0.204, 1.0);
uniform vec4 char_color : source_color = vec4(0.635, 0.149, 0.2, 1.0);
uniform float edge = 0.18;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453);
}

void fragment() {
	vec2 texel = floor(UV / TEXTURE_PIXEL_SIZE);
	float h = hash(texel) * 0.45 + hash(floor(texel * 0.5)) * 0.55;
	vec4 c = texture(TEXTURE, UV) * COLOR;
	float b = burn * (1.0 + edge);
	if (h < b - edge) {
		c.a = 0.0;
	} else if (h < b - edge * 0.5) {
		c.rgb = char_color.rgb;
	} else if (h < b) {
		c.rgb = edge_color.rgb;
	}
	COLOR = c;
}
