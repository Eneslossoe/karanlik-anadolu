shader_type spatial;
render_mode blend_mix, depth_draw_always, cull_disabled, specular_schlick_ggx;
// River water: depth tinted, scrolling normals, flow along the channel.

uniform sampler2D depth_tex : hint_depth_texture, filter_linear;
uniform sampler2D screen_tex : hint_screen_texture, filter_linear_mipmap;
uniform sampler2D n1 : hint_normal, repeat_enable, filter_linear_mipmap;
uniform sampler2D n2 : hint_normal, repeat_enable, filter_linear_mipmap;
uniform vec3 shallow : source_color = vec3(0.36, 0.66, 0.66);
uniform vec3 deep : source_color = vec3(0.12, 0.38, 0.46);
uniform float flow = 0.35;

void fragment() {
	vec2 uv = UV;
	vec3 na = texture(n1, uv * vec2(0.08, 0.04) + vec2(0.0, TIME * flow * 0.05)).rgb;
	vec3 nb = texture(n2, uv * vec2(0.13, 0.09) - vec2(TIME * 0.01, TIME * flow * 0.08)).rgb;
	NORMAL_MAP = normalize(na + nb - 1.0) * 0.5 + 0.5;
	NORMAL_MAP_DEPTH = 0.8;

	float d = texture(depth_tex, SCREEN_UV).r;
	vec4 world = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, d, 1.0);
	world.xyz /= world.w;
	float depth = clamp((VERTEX.z - world.z) * 0.32, 0.0, 1.0);
	vec3 refr = textureLod(screen_tex, SCREEN_UV + (NORMAL_MAP.xy - 0.5) * 0.02, 1.0).rgb;
	vec3 col = mix(shallow, deep, depth);
	ALBEDO = mix(refr * mix(vec3(1.0), shallow * 1.6, 0.6), col, smoothstep(0.05, 0.9, depth));
	// Broken foam where the water meets the banks and stones.
	float edge = 1.0 - smoothstep(0.0, 0.1, depth);
	float fn = texture(n1, uv * vec2(0.5, 0.35) + vec2(TIME * 0.02, TIME * flow * 0.12)).r;
	float foam = edge * smoothstep(0.42, 0.6, fn + edge * 0.25);
	ALBEDO = mix(ALBEDO, vec3(0.88, 0.92, 0.9), foam * 0.75);
	ROUGHNESS = 0.06;
	METALLIC = 0.0;
	SPECULAR = 0.6;
	ALPHA = clamp(0.3 + depth * 0.62 + foam * 0.3, 0.0, 1.0);
}
