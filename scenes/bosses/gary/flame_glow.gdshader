shader_type canvas_item;
render_mode blend_add;

#include "res://scenes/bosses/gary/flame.gdshaderinc"

uniform float grow = 2.1;
uniform float strength = 0.3;

void fragment() {
	vec2 px;
	vec2 p = art_pixel(px);
	vec3 hit = stream(p, grow);
	float level = hit.x < 0.55 ? 1.0 : (hit.x < 0.8 ? 0.6 : (hit.x < 1.0 ? 0.3 : 0.0));
	if (hit.x < 1.0 && hit.x > 0.7 && bayer(px) > 0.4) {
		level *= 0.5;
	}
	if (level <= 0.0) {
		discard;
	}
	vec3 c = mix(vec3(0.969, 0.463, 0.133), vec3(0.0, 0.600, 0.859), step(0.5, blue * hit.z));
	COLOR = vec4(c * level * strength, 1.0);
}
