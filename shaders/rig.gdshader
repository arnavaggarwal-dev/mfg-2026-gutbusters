shader_type canvas_item;

uniform float flash : hint_range(0.0, 1.0) = 0.0;
uniform vec4 flash_color : source_color = vec4(1.0, 1.0, 1.0, 1.0);
uniform float clip_y = 100000.0;

varying vec4 tint;
varying float world_y;

void vertex() {
	tint = COLOR;
	world_y = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).y;
}

void fragment() {
	if (world_y > clip_y) {
		discard;
	}
	vec2 size = 1.0 / TEXTURE_PIXEL_SIZE;
	vec4 c = texture(TEXTURE, (floor(UV * size) + 0.5) / size) * tint;
	c.rgb = mix(c.rgb, flash_color.rgb, flash);
	COLOR = c;
}
