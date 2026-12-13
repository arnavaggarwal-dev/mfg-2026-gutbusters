uniform vec3 pts[12];
uniform int count = 0;
uniform float reach = 40.0;
uniform float break_from = 0.45;
uniform float root_r = 2.5;
uniform float body_r = 4.5;
uniform float ramp = 12.0;
uniform float detached = 0.0;
uniform float s_start = 0.0;
uniform int split = 0;
uniform float pilot_len = 5.0;
uniform float blue = 0.0;

varying vec2 world;

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
}

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x),
			mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

float bayer(vec2 px) {
	vec2 m = mod(px, 2.0);
	return m.x < 1.0 ? (m.y < 1.0 ? 0.0 : 0.75) : (m.y < 1.0 ? 0.5 : 0.25);
}

float radius_at(float s, float u, bool pilot) {
	if (pilot) {
		float lick = 0.8 + 0.4 * vnoise(vec2(s * 0.6 - TIME * 18.0, 9.1));
		float bulb = 2.0 * smoothstep(-1.5, 1.2, s);
		return bulb * pow(max(1.0 - s / max(pilot_len, 0.1), 0.0), 0.75) * lick;
	}
	float t = s / max(reach, 1.0);
	float r = mix(root_r, body_r, smoothstep(0.0, ramp, s));
	float tail = smoothstep(break_from, 1.0, t);
	r *= 1.0 - 0.3 * tail;
	r *= 1.0 - 0.95 * tail * sin(3.14159 * u);
	r *= 1.0 - smoothstep(0.86, 1.0, t);
	r *= mix(1.0, smoothstep(s_start - 1.0, s_start + 7.0, s), detached);
	r *= 0.78 + 0.44 * vnoise(vec2(s * 0.33 - TIME * 15.0, 3.7));
	return r;
}

vec3 stream(vec2 p, float grow) {
	float best = 1e3;
	float bs = 0.0;
	float chain = 0.0;
	for (int i = 0; i < 11; i++) {
		if (i + 1 >= count) {
			break;
		}
		if (i + 1 == split) {
			continue;
		}
		bool pilot = i + 1 < split;
		vec3 a = pts[i];
		vec3 b = pts[i + 1];
		vec2 ab = b.xy - a.xy;
		float u = clamp(dot(p - a.xy, ab) / max(dot(ab, ab), 0.0001), 0.0, 1.0);
		float s = mix(a.z, b.z, u);
		float r = radius_at(s, u, pilot) * grow;
		float nd = length(p - (a.xy + ab * u)) / max(r, 0.01);
		if (nd < best) {
			best = nd;
			bs = s;
			chain = pilot ? 1.0 : 0.0;
		}
	}
	return vec3(best, bs, chain);
}

vec2 art_pixel(out vec2 px) {
	px = floor(world);
	vec2 churn = vec2(vnoise(px * 0.2 + vec2(0.0, TIME * 6.0)), vnoise(px * 0.2 + vec2(7.3, TIME * 6.0))) - 0.5;
	return px + 0.5 + churn * 2.2;
}
