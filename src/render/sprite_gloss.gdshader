shader_type canvas_item;

// World-Space 2D PBR Gloss Shader for MInd v8.0 (Nordic Slate & Copper Clockwork)
// Applied ONLY to single-sprite textured relays (Layer1GroundZ30 & Layer1ActorsZ35).
// Never applied to atlases, 8-frame strip treads, shadows, or untextured primitives.
// Hard clamps final output <= 1.12 (strictly below glow_hdr_threshold = 1.20).

uniform float gloss_strength : hint_range(0.0, 1.5) = 1.0;
uniform vec2 cam_world_pos = vec2(0.0);
uniform vec3 sun_dir_world = vec3(-0.62, -0.68, 0.48);

varying vec2 v_world_pos;

void vertex() {
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
}

float luma_of(vec3 rgb) {
	return dot(rgb, vec3(0.2126, 0.7152, 0.0722));
}

void classify_material(vec3 rgb, float luma, out float metal, out float rough, out float is_copper, out float is_glass) {
	float maxc = max(rgb.r, max(rgb.g, rgb.b));
	float minc = min(rgb.r, min(rgb.g, rgb.b));
	float sat = (maxc > 0.0001) ? ((maxc - minc) / maxc) : 0.0;

	is_copper = 0.0;
	is_glass = 0.0;
	if (rgb.r > rgb.g + 0.08 && rgb.r > rgb.b + 0.14 && sat > 0.25) {
		// Copper / Brass / Bronze
		metal = 0.85;
		rough = 0.24;
		is_copper = 1.0;
	} else if (rgb.b > rgb.r + 0.10 && luma > 0.28) {
		// Glass / Cyan-Blue / Crystal
		metal = 0.35;
		rough = 0.16;
		is_glass = 1.0;
	} else if (sat < 0.22 && luma > 0.28) {
		// Machined Steel / Slate-Silver
		metal = 0.65;
		rough = 0.30;
	} else {
		// Dark painted / stone / wood / soil — stays tactile & matte
		metal = 0.05;
		rough = 0.84;
	}
}

void fragment() {
	vec4 c = texture(TEXTURE, UV);
	float base_luma = luma_of(c.rgb);

	// Skip transparent pixels, disabled gloss, and dark #1A2129 outline pixels.
	if (c.a < 0.05 || gloss_strength <= 0.001 || base_luma < 0.06) {
		COLOR = c;
	} else {
		float g_amt = clamp(gloss_strength, 0.0, 1.5);
		vec2 px = TEXTURE_PIXEL_SIZE * 1.5;

		vec2 uv_r = UV + vec2(px.x, 0.0);
		vec2 uv_l = UV - vec2(px.x, 0.0);
		vec2 uv_d = UV + vec2(0.0, px.y);
		vec2 uv_u = UV - vec2(0.0, px.y);

		vec4 sr = texture(TEXTURE, clamp(uv_r, vec2(0.0), vec2(1.0)));
		vec4 sl_s = texture(TEXTURE, clamp(uv_l, vec2(0.0), vec2(1.0)));
		vec4 sd = texture(TEXTURE, clamp(uv_d, vec2(0.0), vec2(1.0)));
		vec4 su = texture(TEXTURE, clamp(uv_u, vec2(0.0), vec2(1.0)));

		float lr = luma_of(sr.rgb);
		float ll = luma_of(sl_s.rgb);
		float ld = luma_of(sd.rgb);
		float lu = luma_of(su.rgb);

		float hr = (uv_r.x <= 1.0 && sr.a >= 0.5 && lr >= 0.06) ? lr : base_luma;
		float hl = (uv_l.x >= 0.0 && sl_s.a >= 0.5 && ll >= 0.06) ? ll : base_luma;
		float hd = (uv_d.y <= 1.0 && sd.a >= 0.5 && ld >= 0.06) ? ld : base_luma;
		float hu = (uv_u.y >= 0.0 && su.a >= 0.5 && lu >= 0.06) ? lu : base_luma;
		vec2 grad_uv = vec2((hr - hl) * 0.5, (hd - hu) * 0.5);

		// Map UV gradient -> fixed world XY normal using inverse 2x2 Jacobian (dFdx/dFdy).
		vec2 dux = dFdx(UV);
		vec2 duy = dFdy(UV);
		float det = dux.x * duy.y - duy.x * dux.y;
		vec2 grad_world = vec2(0.0);
		if (abs(det) > 1e-8) {
			float inv_scale = 1.0 / max(sqrt(abs(det)), 1e-5);
			vec2 raw_world = vec2(dot(grad_uv, dux), dot(grad_uv, duy)) * inv_scale;
			// Normalize gradient response across sprite resolutions & zoom levels
			float res_scale = max(length(TEXTURE_PIXEL_SIZE) * 64.0, 0.25);
			grad_world = raw_world * clamp(res_scale, 0.4, 2.0);
		}

		float bump_strength = 4.2;
		vec3 N = normalize(vec3(-grad_world.x * bump_strength, -grad_world.y * bump_strength, 1.0));
		vec3 L = normalize(sun_dir_world);
		vec3 V = vec3(0.0, 0.0, 1.0);
		vec3 H = normalize(L + V);

		float metal = 0.05;
		float rough = 0.84;
		float is_copper = 0.0;
		float is_glass = 0.0;
		classify_material(c.rgb, base_luma, metal, rough, is_copper, is_glass);

		float shiny_mask = smoothstep(0.60, 0.25, rough);

		// Subtle hemisphere ambient (NW cool sky vs SE warm ground bounce)
		float hemi_t = clamp(dot(N, normalize(vec3(-0.52, -0.56, 0.64))) * 0.5 + 0.5, 0.0, 1.0);
		vec3 hemi_col = mix(vec3(1.03, 0.97, 0.90), vec3(0.88, 0.95, 1.04), hemi_t);
		vec3 col = c.rgb * mix(vec3(1.0), hemi_col, 0.16 * g_amt * mix(0.45, 1.0, shiny_mask));

		// Key Blinn-Phong specular + soft wide coat highlight
		float ndh = max(dot(N, H), 0.0);
		float ndl = max(dot(N, L), 0.0);
		float shininess = mix(96.0, 12.0, rough * rough);
		float spec_tight = pow(ndh, shininess) * mix(0.04, 0.58, shiny_mask) * (0.35 + 0.65 * ndl);
		float spec_coat = pow(ndh, 12.0) * 0.11 * shiny_mask;

		vec3 spec_tint = mix(vec3(0.92, 0.97, 1.04), clamp(c.rgb * 1.32, vec3(0.0), vec3(1.1)), is_copper * 0.72);
		spec_tint = mix(spec_tint, vec3(0.84, 0.96, 1.08), is_glass * 0.65);

		// Grazing Fresnel rim on interior shiny bevels
		float fresnel = pow(1.0 - max(N.z, 0.0), 3.0) * shiny_mask * 0.20;
		vec3 rim_col = mix(vec3(0.76, 0.88, 0.98), vec3(1.02, 0.86, 0.68), is_copper * 0.65);

		// Subtle camera-parallax diagonal sky sheen on shiny metal/glass
		vec2 rel_p = v_world_pos - cam_world_pos;
		float sheen_wave = sin((rel_p.x * 0.011 + rel_p.y * 0.0085) + dot(cam_world_pos, vec2(0.0022, 0.0017)));
		float sheen = smoothstep(0.74, 0.99, sheen_wave) * shiny_mask * (0.45 + 0.55 * max(metal, is_glass)) * 0.095;

		col += spec_tint * (spec_tight + spec_coat + sheen) * g_amt;
		col += rim_col * fresnel * g_amt;

		// Preserve alpha; clamp strictly below glow_hdr_threshold = 1.20 so Bloom never smears.
		col = min(max(col, vec3(0.0)), vec3(1.12));
		COLOR = vec4(col, c.a);
	}
}

void light() {
	float base_luma = luma_of(COLOR.rgb);
	if (gloss_strength <= 0.001 || COLOR.a < 0.5 || base_luma < 0.06) {
		LIGHT = vec4(LIGHT_COLOR.rgb * LIGHT_ENERGY * COLOR.rgb, LIGHT_COLOR.a * COLOR.a);
	} else {
		float metal = 0.05;
		float rough = 0.84;
		float is_copper = 0.0;
		float is_glass = 0.0;
		classify_material(COLOR.rgb, base_luma, metal, rough, is_copper, is_glass);
		float shiny_mask = smoothstep(0.60, 0.25, rough);

		vec3 ld = normalize(LIGHT_DIRECTION);
		vec3 h = normalize(ld + vec3(0.0, 0.0, 1.0));
		float ndh = max(h.z, 0.0);
		float spec = pow(ndh, mix(48.0, 10.0, rough * rough)) * shiny_mask * 0.38 * clamp(gloss_strength, 0.0, 1.5);
		vec3 spec_tint = mix(vec3(0.92, 0.97, 1.04), clamp(COLOR.rgb * 1.28, vec3(0.0), vec3(1.1)), is_copper * 0.65);

		vec3 lit = COLOR.rgb + spec_tint * spec;
		LIGHT = vec4(min(LIGHT_COLOR.rgb * LIGHT_ENERGY * lit, vec3(1.12)), LIGHT_COLOR.a * COLOR.a);
	}
}
