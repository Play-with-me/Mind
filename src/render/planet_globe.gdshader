shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back;

// AAA 3D Planet Globe Shader for MInd v8.0
// Samples packed RGBA8 globe_tex (RGB = biome/ocean/ice/FoW albedo, A = elevation/surface code):
//   A < 0.04        : Campaign FoW UNEXPLORED slate (#1D2A36 / graticule #2D3F4F) — 0% spoiler
//   0.04 .. 0.24    : Deep ocean (glossy PBR, ROUGHNESS = 0.14, SPECULAR = 0.85)
//   0.25 .. 0.385   : Coastal shallows (glossy PBR, ROUGHNESS = 0.14, SPECULAR = 0.85)
//   0.386 .. 0.495  : Polar ice cap (ROUGHNESS = 0.28)
//   0.496 .. 1.00   : Land elevation (bump-mapped, ROUGHNESS = 0.86)

uniform sampler2D globe_tex : source_color, filter_linear, repeat_enable;
uniform vec2 tex_pixel_size = vec2(0.0078125, 0.015625);
uniform vec3 sun_dir_world = vec3(0.55, 0.47, 0.69);
uniform float cloud_speed = 0.020;
uniform float cloud_coverage : hint_range(0.0, 1.0) = 0.42;
uniform vec3 night_fill_color : source_color = vec3(0.106, 0.180, 0.259); // #1B2E42
uniform vec3 atmo_day_color : source_color = vec3(0.36, 0.72, 0.94);
uniform vec3 atmo_twilight_color : source_color = vec3(0.92, 0.56, 0.36);

varying vec3 v_local_pos;
varying vec3 v_world_normal;

void vertex() {
	v_local_pos = normalize(VERTEX);
	v_world_normal = normalize((MODEL_NORMAL_MATRIX * NORMAL));
}

float hash31(vec3 p) {
	p = fract(p * 0.1031);
	p += dot(p, p.yzx + 33.33);
	return fract((p.x + p.y) * p.z);
}

float noise3(vec3 p) {
	vec3 i = floor(p);
	vec3 f = fract(p);
	vec3 u = f * f * (3.0 - 2.0 * f);

	float n000 = hash31(i + vec3(0.0, 0.0, 0.0));
	float n100 = hash31(i + vec3(1.0, 0.0, 0.0));
	float n010 = hash31(i + vec3(0.0, 1.0, 0.0));
	float n110 = hash31(i + vec3(1.0, 1.0, 0.0));
	float n001 = hash31(i + vec3(0.0, 0.0, 1.0));
	float n101 = hash31(i + vec3(1.0, 0.0, 1.0));
	float n011 = hash31(i + vec3(0.0, 1.0, 1.0));
	float n111 = hash31(i + vec3(1.0, 1.0, 1.0));

	float x00 = mix(n000, n100, u.x);
	float x10 = mix(n010, n110, u.x);
	float x01 = mix(n001, n101, u.x);
	float x11 = mix(n011, n111, u.x);
	return mix(mix(x00, x10, u.y), mix(x01, x11, u.y), u.z);
}

float fbm3(vec3 p) {
	float v = 0.0;
	float a = 0.52;
	for (int i = 0; i < 4; i++) {
		v += a * noise3(p);
		p = p * 2.07 + vec3(7.3, 13.1, 19.7);
		a *= 0.48;
	}
	return v;
}

vec3 rotate_y(vec3 p, float ang) {
	float c = cos(ang);
	float s = sin(ang);
	return vec3(p.x * c + p.z * s, p.y, -p.x * s + p.z * c);
}

void fragment() {
	vec4 samp_raw = texture(globe_tex, UV);
	// Campaign FoW UNEXPLORED sentinel (A < 0.04): keep clean slate with zero warp/spoiler.
	float is_fow = 1.0 - smoothstep(0.02, 0.055, samp_raw.a);

	// Gentle 3D FBM domain-warp UV jitter (+/- 0.010) breaks up straight/boxy biome lines organically.
	vec3 warp_p = v_local_pos * 7.5;
	vec2 uv_warp = vec2(fbm3(warp_p) - 0.5, fbm3(warp_p + vec3(4.3, 9.7, 2.1)) - 0.5) * 0.022 * (1.0 - is_fow);
	vec2 s_uv = vec2(fract(UV.x + uv_warp.x), clamp(UV.y + uv_warp.y, 0.002, 0.998));

	vec4 samp = texture(globe_tex, s_uv);
	float h_center = mix(samp.a, samp_raw.a, is_fow);
	vec3 base_albedo = mix(samp.rgb, samp_raw.rgb, is_fow);

	float is_ocean = smoothstep(0.04, 0.08, h_center) * (1.0 - smoothstep(0.36, 0.40, h_center));
	float is_ice = smoothstep(0.37, 0.40, h_center) * (1.0 - smoothstep(0.48, 0.51, h_center));
	float is_land = smoothstep(0.48, 0.52, h_center);

	// Smooth height gradient across continents/mountains for crisp tangent-space bump normal
	vec2 px = max(tex_pixel_size, vec2(0.004));
	float h_r = texture(globe_tex, s_uv + vec2(px.x, 0.0)).a;
	float h_l = texture(globe_tex, s_uv - vec2(px.x, 0.0)).a;
	float h_d = texture(globe_tex, s_uv + vec2(0.0, px.y)).a;
	float h_u = texture(globe_tex, s_uv - vec2(0.0, px.y)).a;

	// Suppress height spikes across FoW boundaries and ocean flats
	float bump_land = is_land * (1.0 - is_fow);
	float d_x = (h_r - h_l) * bump_land;
	float d_y = (h_d - h_u) * bump_land;

	// Subtle procedural water wave ripple perturbation on oceans
	vec3 p_wave = v_local_pos * 30.0 + vec3(TIME * 0.14, 0.0, -TIME * 0.10);
	float wx = noise3(p_wave) - 0.5;
	float wy = noise3(p_wave + vec3(5.2, 9.1, 3.7)) - 0.5;
	d_x += wx * 0.018 * is_ocean;
	d_y += wy * 0.018 * is_ocean;

	// Crisp continental relief bump
	float bump_scale = 3.6;
	vec3 n_pert = normalize(NORMAL + TANGENT * (-d_x * bump_scale) + BINORMAL * (-d_y * bump_scale));
	NORMAL = normalize(mix(NORMAL, n_pert, 1.0 - is_fow));

	// Procedural drifting cloud layer + soft cloud shadow (3D seamless sphere noise)
	vec3 sun_n = normalize(sun_dir_world);
	float ndl = dot(normalize(v_world_normal), sun_n);
	float day_mask = smoothstep(-0.18, 0.35, ndl);

	float cloud_t = TIME * cloud_speed;
	vec3 cp = rotate_y(v_local_pos, cloud_t) * 4.2;
	cp += vec3(fbm3(cp * 0.72) * 0.52);
	float cloud_n = fbm3(cp);
	float cloud_thresh = mix(0.74, 0.44, cloud_coverage);
	float cloud_alpha = smoothstep(cloud_thresh, cloud_thresh + 0.25, cloud_n) * (1.0 - is_fow);

	// Soft offset shadow cast by clouds onto underlying terrain/ocean
	vec3 cp_sh = rotate_y(v_local_pos, cloud_t - 0.042) * 4.2;
	cp_sh += vec3(fbm3(cp_sh * 0.72) * 0.52);
	float cloud_sh_n = fbm3(cp_sh);
	float cloud_shadow = smoothstep(cloud_thresh, cloud_thresh + 0.23, cloud_sh_n) * (1.0 - is_fow) * 0.28;

	// Deepen ocean slightly & darken surface under cloud shadows for crisp landmass contrast
	vec3 surface_col = base_albedo * mix(1.0, 0.90, is_ocean) * (1.0 - cloud_shadow * (1.0 - cloud_alpha * 0.65));

	// Crisp coastal shelf cyan rim where ocean rises near continents
	float shore_prox = is_ocean * smoothstep(0.26, 0.38, h_center);
	surface_col = mix(surface_col, mix(surface_col, vec3(0.32, 0.64, 0.78), 0.42), shore_prox * 0.55);

	// Blend softer translucent wisps so continents stay unmistakable
	vec3 cloud_col = mix(vec3(0.58, 0.68, 0.78), vec3(0.92, 0.95, 0.98), smoothstep(-0.1, 0.5, ndl));
	vec3 final_albedo = mix(surface_col, cloud_col, cloud_alpha * 0.68);

	// PBR Material Response: broad silky ocean sheen (no blown-out white blob!), crisp ice, tactile land & matte FoW
	float rough = 0.86;
	float spec = 0.22;
	rough = mix(rough, 0.30, is_ice);
	spec = mix(spec, 0.56, is_ice);
	rough = mix(rough, 0.36, is_ocean);
	spec = mix(spec, 0.38, is_ocean);
	rough = mix(rough, 0.92, cloud_alpha * 0.85);
	spec = mix(spec, 0.14, cloud_alpha * 0.85);
	rough = mix(rough, 0.94, is_fow);
	spec = mix(spec, 0.06, is_fow);

	ALBEDO = clamp(final_albedo, vec3(0.0), vec3(1.0));
	ROUGHNESS = rough;
	SPECULAR = spec;
	METALLIC = 0.02 * is_ocean;

	// Atmospheric Fresnel limb scattering (cerulean day limb + faint warm twilight terminator)
	float fresnel = pow(1.0 - clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0), 3.1);
	float twilight = smoothstep(-0.28, 0.06, ndl) * (1.0 - smoothstep(0.06, 0.42, ndl));
	vec3 limb_col = mix(atmo_day_color * 0.35, atmo_day_color * 1.05, day_mask);
	limb_col = mix(limb_col, atmo_twilight_color, twilight * 0.55);

	// Midnight-blue hemisphere fill so the dark side is rich #1B2E42, NEVER pitch black
	float night_mask = 1.0 - smoothstep(-0.35, 0.25, ndl);
	vec3 night_fill = mix(final_albedo * 0.22, night_fill_color * (0.78 + 0.30 * (1.0 - is_fow)), 0.72) * night_mask;

	// Subtle cool ocean sky sheen on day side
	float ocean_sky_glint = is_ocean * day_mask * fresnel * 0.18;
	EMISSION = night_fill + limb_col * fresnel * mix(0.28, 0.62, 1.0 - is_fow) + vec3(0.42, 0.72, 0.92) * ocean_sky_glint;
}
