shader_type spatial;
render_mode cull_disabled, diffuse_lambert, specular_disabled;
// Stylized low-poly terrain, matched to the Quaternius Stylized Nature palette.
// Faceted (flat) shading, flat colour zones, soft large-scale variation.

uniform sampler2D noise_tex : hint_default_white, filter_linear_mipmap, repeat_enable;
uniform sampler2D detail_tex : hint_default_white, filter_linear_mipmap, repeat_enable;
uniform vec3 c_grass : source_color = vec3(0.45, 0.58, 0.24);
uniform vec3 c_meadow : source_color = vec3(0.56, 0.64, 0.27);
uniform vec3 c_dry : source_color = vec3(0.78, 0.68, 0.38);
uniform vec3 c_dirt : source_color = vec3(0.62, 0.46, 0.30);
uniform vec3 c_rock : source_color = vec3(0.70, 0.66, 0.58);
uniform vec3 c_sand : source_color = vec3(0.84, 0.76, 0.56);
uniform float water_level = 3.0;
uniform vec2 settlement = vec2(-70.0, 60.0);
uniform float snow = 0.0;      // winter: 0..1
uniform float autumn = 0.0;    // autumn: browner meadows

varying vec3 wpos;
varying vec3 wnorm;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wnorm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	// Faceted look: face normal from screen-space derivatives.
	NORMAL = normalize(cross(dFdy(VERTEX), dFdx(VERTEX)));
	float big = texture(noise_tex, wpos.xz * 0.004).r;
	float mid = texture(noise_tex, wpos.xz * 0.02).r;
	float slope = 1.0 - wnorm.y;

	vec3 col = mix(c_grass, c_meadow, smoothstep(0.4, 0.6, mid));
	col = mix(col, c_dry, smoothstep(0.52, 0.66, big));
	float ds = distance(wpos.xz, settlement);
	col = mix(c_dirt, col, smoothstep(20.0, 34.0, ds + (mid - 0.5) * 14.0));
	float bank = 1.0 - smoothstep(water_level + 0.5, water_level + 1.3, wpos.y + (mid - 0.5) * 0.6);
	col = mix(col, c_sand, bank);
	// Wet strip at the waterline, then a gravel / silt river bed that darkens with depth.
	float wet = 1.0 - smoothstep(water_level - 0.05, water_level + 0.35, wpos.y);
	col = mix(col, col * 0.72, wet);
	float under = 1.0 - smoothstep(water_level - 0.4, water_level, wpos.y);
	float gravel = texture(detail_tex, wpos.xz * 0.35).r;
	vec3 bed = mix(vec3(0.46, 0.43, 0.36), vec3(0.62, 0.58, 0.47), smoothstep(0.35, 0.65, gravel));
	bed = mix(bed, vec3(0.32, 0.36, 0.26), smoothstep(0.55, 0.75, mid) * 0.6);  // algae patches
	float deep = smoothstep(water_level - 0.5, water_level - 2.2, wpos.y);
	bed *= 1.0 - deep * 0.45;
	col = mix(col, bed, under);
	float rockmix = smoothstep(0.24, 0.32, slope + (mid - 0.5) * 0.1);
	col = mix(col, c_rock * (0.92 + 0.12 * mid), rockmix);
	col *= 0.94 + 0.12 * texture(detail_tex, wpos.xz * 0.05).r;
	// Seasons: autumn turns the grass to straw, winter lays snow on flat ground.
	float grassy = (1.0 - rockmix) * (1.0 - bank) * (1.0 - under);
	col = mix(col, col * vec3(1.18, 0.92, 0.62), autumn * grassy * 0.8);
	float cover = snow * smoothstep(0.35, 0.12, slope + (mid - 0.5) * 0.25) * (1.0 - under)
		* smoothstep(water_level + 0.2, water_level + 0.9, wpos.y);
	col = mix(col, vec3(0.93, 0.95, 0.98) * (0.94 + 0.08 * big), cover);
	ALBEDO = col;
	ROUGHNESS = 1.0;
}
