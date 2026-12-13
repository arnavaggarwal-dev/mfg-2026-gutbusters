shader_type canvas_item;

uniform float length_px = 340.0;
uniform float back_px = 10.0;
uniform float width_px = 32.0;
uniform float thick = 5.0;
uniform float reach = 1.0;
uniform float burn = 0.0;
uniform float flow = 80.0;
uniform vec4 core : source_color = vec4(0.996, 0.906, 0.380, 1.0);
uniform vec4 body : source_color = vec4(0.388, 0.780, 0.302, 1.0);
uniform vec4 shade : source_color = vec4(0.243, 0.537, 0.282, 1.0);
uniform vec4 rim : source_color = vec4(0.149, 0.361, 0.259, 1.0);
uniform vec4 crumb : source_color = vec4(0.545, 0.608, 0.706, 1.0);

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

void fragment() {
	vec2 p = floor(vec2(UV.x * (length_px + back_px) - back_px, (UV.y - 0.5) * width_px));
	float x = p.x + 0.5;
	float y = abs(p.y + 0.5);
	float t = TIME * flow;
	float wob = sin((x - t) * 0.16) + 0.5 * sin((x - t * 1.3) * 0.07 + 1.7);
	float root = (thick + 1.0) * exp(-max(x, 0.0) / 4.0);
	float r = max(thick * (1.0 + 0.16 * wob), root);
	if (x < 0.0) {
		r = sqrt(max(root * root - x * x, 0.0));
	} else {
		float tip = reach * length_px;
		r = min(r, sqrt(max(tip - x, 0.0) * 5.0));
	}
	r = floor(r + 0.5);
	if (y > r) {
		discard;
	}
	vec4 c = body;
	if (y > r - 1.0) {
		c = rim;
	} else if (y < max(r * 0.38, 1.0)) {
		c = core;
	} else if ((p.y > 0.0 && y > r * 0.55) || sin((x - t * 1.2) * 0.21 + 2.0) * sin(p.y * 0.9 + x * 0.05) > 0.7) {
		c = shade;
	}
	if (burn > 0.0) {
		float n = 0.7 * hash(floor(p / 2.0)) + 0.3 * clamp(x / (reach * length_px), 0.0, 1.0);
		if (burn > n) {
			discard;
		}
		if (burn > n - 0.12) {
			c = burn > n - 0.06 ? crumb : shade;
		}
	}
	COLOR = c;
}
