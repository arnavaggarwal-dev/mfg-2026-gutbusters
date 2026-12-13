shader_type canvas_item;

uniform vec2 center;
uniform float radius = 10.0;
uniform float t = 0.0;
uniform float born = 1.0;
uniform float gap_deg = 0.0;
uniform float gap_at = 0.0;
uniform float y_ratio = 1.0;
uniform vec4 floor_rect = vec4(12.0, 22.0, 296.0, 150.0);
uniform vec4 edge_color : source_color = vec4(0.094, 0.078, 0.145, 1.0);
uniform vec4 body_color : source_color = vec4(0.388, 0.78, 0.302, 1.0);
uniform vec4 crest_color : source_color = vec4(0.996, 0.906, 0.38, 1.0);

varying vec2 world;

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
}

void fragment() {
	vec2 p = floor(world) + 0.5;
	vec2 d = (p - center) / vec2(1.0, y_ratio);
	float a = atan(d.y, d.x);
	bool off = p.x < floor_rect.x || p.y < floor_rect.y || p.x > floor_rect.x + floor_rect.z
			|| p.y > floor_rect.y + floor_rect.w;
	float gap = abs(mod(a - gap_at + PI, TAU) - PI);
	if (off || (gap_deg > 0.0 && gap < radians(gap_deg) * 0.5 + 0.035)) {
		discard;
	}
	float i = a / TAU * 90.0;
	float dr = (length(d) - radius - 0.8 * sin(t * 9.0 + i * 1.1)) / born;
	float puff = 1.6 * abs(sin(i * 0.55 + t * 2.0));
	float outer = 1.5 + puff;
	bool dith = mod(p.x + p.y, 2.0) < 1.0;
	vec4 c = vec4(0.0);
	if (dr > outer && dr <= outer + 1.0) {
		c = edge_color;
	} else if (dr > outer - 1.0 && dr <= outer && puff > 0.9) {
		c = crest_color;
	} else if (dr >= -3.5 && dr <= outer) {
		c = body_color;
	} else if (dr >= -5.5 && dr < -3.5 && dith) {
		c = body_color;
	}
	if (c.a <= 0.0) {
		discard;
	}
	COLOR = c * COLOR;
}
