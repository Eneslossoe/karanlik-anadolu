shader_type spatial;
render_mode cull_disabled;
// Procedural Anatolian terrain: dry grass, dark meadow, dirt, limestone, river sand.
// PLACEHOLDER textures: noise-driven. Swap the uniforms for scanned PBR sets later.

uniform sampler2D noise_tex : hint_default_white, filter_linear_mipmap, repeat_enable;
uniform sampler2D detail_tex : hint_default_white, filter_linear_mipmap, repeat_enable;
uniform vec3 c_grass : source_color = vec3(0.30, 0.33, 0.14);
uniform vec3 c_dry : source_color = vec3(0.56, 0.49, 0.28);
uniform vec3 c_dirt : source_color = vec3(0.40, 0.31, 0.21);
uniform vec3 c_rock : source_color = vec3(0.55, 0.53, 0.49);
uniform vec3 c_sand : source_color = vec3(0.58, 0.52, 0.41);
uniform float water_level = 3.0;
uniform vec2 settlement = vec2(-70.0, 60.0);

varying vec3 wpos;
varying vec3 wnorm;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wnorm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

vec3 triplanar(sampler2D t, vec3 p, vec3 n, float s) {
	vec3 w = pow(abs(n), vec3(4.0));
	w /= (w.x + w.y + w.z);
	return texture(t, p.zy * s).rgb * w.x + texture(t, p.xz * s).rgb * w.y + texture(t, p.xy * s).rgb * w.z;
}

void fragment() {
	float big = texture(noise_tex, wpos.xz * 0.004).r;
	float mid = texture(noise_tex, wpos.xz * 0.03).r;
	float fine = texture(detail_tex, wpos.xz * 0.35).r;
	float slope = 1.0 - wnorm.y;

	vec3 col = mix(c_grass, c_dry, smoothstep(0.35, 0.7, big + (mid - 0.5) * 0.5));
	col = mix(col, c_dirt, smoothstep(0.62, 0.8, mid) * 0.6);
	// Trodden earth in the settlement.
	float ds = distance(wpos.xz, settlement);
	col = mix(c_dirt * 1.05, col, smoothstep(22.0, 45.0, ds + (mid - 0.5) * 18.0));
	// River banks.
	float bank = 1.0 - smoothstep(water_level + 0.6, water_level + 1.6 + mid, wpos.y);
	col = mix(col, c_sand, bank);
	// Wet darkening right at the water.
	col *= mix(1.0, 0.62, 1.0 - smoothstep(water_level - 0.1, water_level + 0.35, wpos.y));
	// Limestone on slopes.
	vec3 rk = c_rock * (0.7 + 0.6 * triplanar(detail_tex, wpos, wnorm, 0.12).r);
	float rockmix = smoothstep(0.22, 0.38, slope + (mid - 0.5) * 0.15);
	col = mix(col, rk, rockmix);

	col *= 0.82 + fine * 0.36;
	ALBEDO = col;
	ROUGHNESS = mix(0.92, 0.75, rockmix) - bank * 0.15;
	SPECULAR = 0.3;
	// Fake micro normal from detail noise.
	float fx = texture(detail_tex, wpos.xz * 0.35 + vec2(0.01, 0.0)).r - fine;
	float fz = texture(detail_tex, wpos.xz * 0.35 + vec2(0.0, 0.01)).r - fine;
	NORMAL_MAP = normalize(vec3(0.5 - fx * 6.0, 0.5 - fz * 6.0, 1.0)) * 0.5 + 0.5;
	NORMAL_MAP_DEPTH = 0.6;
}
