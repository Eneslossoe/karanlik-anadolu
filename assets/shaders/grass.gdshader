shader_type spatial;
render_mode cull_disabled, diffuse_lambert_wrap;
// Wind-animated grass blades for MultiMesh. Colour varies per instance.

uniform vec3 base_col : source_color = vec3(0.16, 0.18, 0.07);
uniform vec3 tip_col : source_color = vec3(0.58, 0.52, 0.27);
uniform float wind = 0.18;

varying float vh;

void vertex() {
	vh = UV.y;
	vec3 wp = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	float sway = sin(TIME * 1.7 + wp.x * 0.35 + wp.z * 0.21) + 0.5 * sin(TIME * 3.1 + wp.z * 0.8);
	VERTEX.x += sway * wind * vh * vh;
	VERTEX.z += cos(TIME * 1.3 + wp.x * 0.2) * wind * 0.5 * vh * vh;
	NORMAL = vec3(0.0, 1.0, 0.0);
}

void fragment() {
	vec3 c = mix(base_col, tip_col * COLOR.rgb * 1.6, vh);
	ALBEDO = c;
	ROUGHNESS = 0.85;
	BACKLIGHT = vec3(0.25, 0.25, 0.1);
}
