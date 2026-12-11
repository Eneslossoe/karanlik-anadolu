shader_type spatial;
render_mode blend_mix, depth_draw_always, cull_disabled, specular_schlick_ggx;
// River water: depth tinted, scrolling normals, flow along the channel.

uniform sampler2D depth_tex : hint_depth_texture, filter_linear;
uniform sampler2D screen_tex : hint_screen_texture, filter_linear_mipmap;
uniform sampler2D n1 : hint_normal, repeat_enable, filter_linear_mipmap;
uniform sampler2D n2 : hint_normal, repeat_enable, filter_linear_mipmap;
uniform vec3 shallow : source_color = vec3(0.24, 0.36, 0.30);
uniform vec3 deep : source_color = vec3(0.05, 0.13, 0.14);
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
	float depth = clamp((VERTEX.z - world.z) * 0.6, 0.0, 1.0);
	vec3 refr = textureLod(screen_tex, SCREEN_UV + (NORMAL_MAP.xy - 0.5) * 0.02, 1.0).rgb;
	vec3 col = mix(shallow, deep, depth);
	ALBEDO = mix(refr * shallow * 2.0, col, smoothstep(0.0, 0.7, depth));
	ROUGHNESS = 0.06;
	METALLIC = 0.0;
	SPECULAR = 0.6;
	ALPHA = clamp(0.55 + depth * 0.45, 0.0, 1.0);
}
