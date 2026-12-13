shader_type canvas_item;

#include "res://scenes/bosses/gary/flame.gdshaderinc"

uniform float hole_from = 18.0;
uniform float hole_r = 2.6;

const vec3 FIRE[6] = vec3[](vec3(1.0, 1.0, 1.0), vec3(0.996, 0.906, 0.380), vec3(0.996, 0.682, 0.204),
		vec3(0.969, 0.463, 0.133), vec3(0.894, 0.231, 0.267), vec3(0.745, 0.290, 0.184));
const vec3 PILOT[6] = vec3[](vec3(1.0, 1.0, 1.0), vec3(0.173, 0.910, 0.961), vec3(0.173, 0.910, 0.961),
		vec3(0.0, 0.600, 0.859), vec3(0.0, 0.600, 0.859), vec3(0.071, 0.306, 0.537));

void fragment() {
	vec2 px;
	vec2 p = art_pixel(px);
	vec3 hit = stream(p, 1.0);
	if (hit.x >= 1.0) {
		discard;
	}
	for (int i = split + 1; i < 12; i++) {
		if (i >= count) {
			break;
		}
		if (pts[i].z > hole_from && length(px + 0.5 - pts[i].xy) < hole_r) {
			discard;
		}
	}
	float t = hit.z > 0.5 ? hit.y / max(pilot_len, 1.0) * 0.5 : hit.y / max(reach, 1.0);
	float h = (1.0 - hit.x) * 1.3 - t * 0.6 + (vnoise(px * 0.45 + vec2(-TIME * 9.0, TIME * 4.0)) - 0.5) * 0.4;
	h += (bayer(px) - 0.375) * 0.16;
	int k = h > 0.85 ? 0 : (h > 0.62 ? 1 : (h > 0.44 ? 2 : (h > 0.27 ? 3 : (h > 0.12 ? 4 : 5))));
	vec3 c = (hit.z > 0.5 ? blue : 0.0) > bayer(px) + 0.125 ? PILOT[k] : FIRE[k];
	COLOR = vec4(c, 1.0);
}
