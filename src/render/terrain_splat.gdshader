shader_type canvas_item;

// GPU Terrain Splatting Shader for MInd v6.0 (Nordic Slate & Copper Clockwork + Real Canyon Rock Walls 3B)
// Zero Bayer dithering (0% Bayer), zero fake biome elevation cliffs.
// Samples packed RGBA8 terrain_data_tex (filter_nearest):
//   R: biome_idx * 16 + variant_idx (variant 0..3 for a..d)
//   G: deposit_idx (0 = none, 1..21 = deposit slot + 1)
//   B: shore_mask (bits 0..3: N=1, E=2, S=4, W=8) + tile_noise (bits 4..7)
//   A: flags (bit 0: gravel_road, bit 1: is_rock_wall, bits 2..3: wall_darkness 0..3)

uniform sampler2D terrain_data_tex : filter_nearest, repeat_disable;
uniform sampler2D biome_atlas : source_color, filter_nearest, repeat_disable;
uniform sampler2D deposit_atlas : source_color, filter_nearest, repeat_disable;

uniform vec2 map_size_tiles = vec2(128.0, 128.0);
uniform float anim_time = 0.0;
uniform float gloss_strength = 1.0;
uniform int water_dep_idx = 17;
uniform int seawater_dep_idx = 26;
uniform int lava_dep_idx = 21;
uniform int wood_dep_idx = -1;

uniform vec2 biome_atlas_cells = vec2(4.0, 12.0);
uniform vec2 deposit_atlas_cells = vec2(6.0, 5.0);
uniform float biome_pad_frac = 0.0555556;
uniform float deposit_pad_frac = 0.0555556;

// Nordic Slate & Copper Water / Lava / Canyon Rock Uniforms (sRGB -> Linear via : source_color)
uniform vec3 COL_WATER_DEEP : source_color = vec3(0.118, 0.200, 0.259);    // #1E3342
uniform vec3 COL_WATER_CYBER : source_color = vec3(0.290, 0.549, 0.678);   // #4A8CAD
uniform vec3 COL_WATER_FOAM : source_color = vec3(0.525, 0.765, 0.871);    // #86C3DE
uniform vec3 COL_LAVA_SHORE : source_color = vec3(0.149, 0.129, 0.133);    // #262122
uniform vec3 COL_LAVA_THERMAL : source_color = vec3(0.490, 0.231, 0.149);  // #7D3B26
uniform vec3 COL_LAVA_FLOW : source_color = vec3(0.784, 0.369, 0.329);     // #C85E54
uniform vec3 COL_LAVA_HOT : source_color = vec3(0.922, 0.612, 0.286);      // #EB9C49

uniform vec3 COL_ROCK_SLATE_BASE : source_color = vec3(0.306, 0.357, 0.412); // #4E5B69
uniform vec3 COL_ROCK_EDGE_DARK : source_color = vec3(0.365, 0.431, 0.486);  // #5D6E7C
uniform vec3 COL_ROCK_EDGE_MID : source_color = vec3(0.600, 0.663, 0.710);   // #99A9B5
uniform vec3 COL_ROCK_EDGE_LIGHT : source_color = vec3(0.784, 0.831, 0.863); // #C8D4DC
uniform vec3 COL_ROCK_BEVEL_NW : source_color = vec3(0.886, 0.925, 0.949);   // #E2ECF2
uniform vec3 COL_ROCK_STEP : source_color = vec3(0.173, 0.227, 0.278);       // #2C3A47
uniform vec3 COL_ROCK_CORE : source_color = vec3(0.118, 0.165, 0.204);       // #1E2A34
uniform vec3 COL_ROCK_STRATA : source_color = vec3(0.149, 0.204, 0.251);     // #263440
uniform vec3 COL_ROCK_SHADOW : source_color = vec3(0.082, 0.114, 0.141);     // #151D24
uniform vec3 COL_ROCK_OUTLINE : source_color = vec3(0.102, 0.129, 0.161);    // #1A2129

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float value_noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	float a = hash21(i);
	float b = hash21(i + vec2(1.0, 0.0));
	float c = hash21(i + vec2(0.0, 1.0));
	float d = hash21(i + vec2(1.0, 1.0));
	return mix(mix(a, b, u.x), mix(c, d, u.x), u.y);
}

float fbm2(vec2 p) {
	float v = 0.0;
	float a = 0.55;
	for (int i = 0; i < 3; i++) {
		v += a * value_noise(p);
		p = p * 2.07 + vec2(17.3, 31.7);
		a *= 0.45;
	}
	return v;
}

// 8 exact dihedral (D4) UV transforms: 0/90/180/270 deg + optional X-flip.
vec2 apply_dihedral_uv(vec2 uv, int sym) {
	int s = sym & 7;
	vec2 p = (s >= 4) ? vec2(1.0 - uv.x, uv.y) : uv;
	int rot = s & 3;
	if (rot == 1) {
		return vec2(1.0 - p.y, p.x);
	} else if (rot == 2) {
		return vec2(1.0 - p.x, 1.0 - p.y);
	} else if (rot == 3) {
		return vec2(p.y, 1.0 - p.x);
	}
	return p;
}

vec4 fetch_data(ivec2 tc, ivec2 max_tc) {
	return texelFetch(terrain_data_tex, clamp(tc, ivec2(0), max_tc), 0);
}

int unpack_biome_idx(float r_norm) {
	int r_byte = int(round(r_norm * 255.0));
	return clamp(r_byte / 16, 0, int(biome_atlas_cells.y) - 1);
}

int unpack_variant_idx(float r_norm) {
	int r_byte = int(round(r_norm * 255.0));
	return clamp(r_byte % 16, 0, int(biome_atlas_cells.x) - 1);
}

int unpack_dep_idx(float g_norm) {
	return int(round(g_norm * 255.0));
}

bool unpack_is_rock_wall(float a_norm) {
	int a_byte = int(round(a_norm * 255.0));
	return (a_byte & 2) != 0;
}

float unpack_rock_depth(float a_norm) {
	int a_byte = int(round(a_norm * 255.0));
	if ((a_byte & 2) == 0) {
		return 0.0;
	}
	return float(max(1, (a_byte >> 2) & 3));
}

vec3 sample_biome(int b_idx, int b_var, vec2 local_uv) {
	vec2 clamped = clamp(local_uv, vec2(0.0), vec2(1.0));
	vec2 inner = mix(vec2(biome_pad_frac), vec2(1.0 - biome_pad_frac), clamped);
	vec2 cell_uv = (vec2(float(b_var), float(b_idx)) + inner) / biome_atlas_cells;
	return texture(biome_atlas, cell_uv).rgb;
}

vec4 sample_deposit_raw(int slot_idx, vec2 local_uv) {
	int cols = max(1, int(deposit_atlas_cells.x));
	int cx = slot_idx % cols;
	int cy = slot_idx / cols;
	vec2 clamped = clamp(local_uv, vec2(0.0), vec2(1.0));
	vec2 inner = mix(vec2(deposit_pad_frac), vec2(1.0 - deposit_pad_frac), clamped);
	vec2 cell_uv = (vec2(float(cx), float(cy)) + inner) / deposit_atlas_cells;
	return texture(deposit_atlas, cell_uv);
}

vec4 sample_deposit(int slot_idx, vec2 local_uv, ivec2 tc) {
	int sym = int(floor(hash21(vec2(tc)) * 8.0)) & 7;
	vec2 rot_uv = apply_dihedral_uv(local_uv, sym);
	return sample_deposit_raw(slot_idx, rot_uv);
}

// Smooth rounded SDF shore distance using 4 cardinal + 4 diagonal neighbors.
float compute_rounded_shore_sdf(
	int target_dep,
	vec2 local_uv,
	int shore_mask,
	int dep_nw,
	int dep_ne,
	int dep_sw,
	int dep_se
) {
	bool ln = (shore_mask & 1) != 0;
	bool le = (shore_mask & 2) != 0;
	bool ls = (shore_mask & 4) != 0;
	bool lw = (shore_mask & 8) != 0;
	bool lnw = (dep_nw != target_dep);
	bool lne = (dep_ne != target_dep);
	bool lsw = (dep_sw != target_dep);
	bool lse = (dep_se != target_dep);

	float d = 1.0;
	if (ln) d = min(d, local_uv.y);
	if (le) d = min(d, 1.0 - local_uv.x);
	if (ls) d = min(d, 1.0 - local_uv.y);
	if (lw) d = min(d, local_uv.x);

	float r_out = 0.44;
	if (ln && lw) {
		vec2 q = vec2(r_out - local_uv.x, r_out - local_uv.y);
		if (q.x > 0.0 && q.y > 0.0) d = min(d, r_out - length(q));
	}
	if (ln && le) {
		vec2 q = vec2(local_uv.x - (1.0 - r_out), r_out - local_uv.y);
		if (q.x > 0.0 && q.y > 0.0) d = min(d, r_out - length(q));
	}
	if (ls && lw) {
		vec2 q = vec2(r_out - local_uv.x, local_uv.y - (1.0 - r_out));
		if (q.x > 0.0 && q.y > 0.0) d = min(d, r_out - length(q));
	}
	if (ls && le) {
		vec2 q = vec2(local_uv.x - (1.0 - r_out), local_uv.y - (1.0 - r_out));
		if (q.x > 0.0 && q.y > 0.0) d = min(d, r_out - length(q));
	}

	float r_in = 0.16;
	if (!ln && !lw && lnw) {
		d = min(d, length(local_uv) - r_in);
	}
	if (!ln && !le && lne) {
		d = min(d, length(local_uv - vec2(1.0, 0.0)) - r_in);
	}
	if (!ls && !lw && lsw) {
		d = min(d, length(local_uv - vec2(0.0, 1.0)) - r_in);
	}
	if (!ls && !le && lse) {
		d = min(d, length(local_uv - vec2(1.0, 1.0)) - r_in);
	}

	return d;
}

vec3 render_rock_wall(
	ivec2 tc,
	ivec2 max_tc,
	vec2 tile_pos,
	vec2 local_uv,
	int wall_darkness,
	bool open_n,
	bool open_e,
	bool open_s,
	bool open_w,
	vec3 ground_col
) {
	vec2 warp_v = vec2(
		fbm2(tile_pos * 1.55 + vec2(4.1, 9.2)),
		fbm2(tile_pos * 1.55 + vec2(13.7, 2.8))
	) - 0.5;
	vec2 warped_p = tile_pos + warp_v * 0.48;
	float strata_n = fbm2(vec2(warped_p.x * 1.45, warped_p.y * 2.65));
	float facet_n = value_noise(warped_p * 4.2);

	// Continuous bilinear depth across neighboring tile centers (eliminates 3-tier rectangular grid steps)
	vec2 p0 = tile_pos - vec2(0.5);
	ivec2 b_tc = ivec2(floor(p0));
	vec2 bf = fract(p0);
	float d00 = unpack_rock_depth(fetch_data(b_tc, max_tc).a);
	float d10 = unpack_rock_depth(fetch_data(b_tc + ivec2(1, 0), max_tc).a);
	float d01 = unpack_rock_depth(fetch_data(b_tc + ivec2(0, 1), max_tc).a);
	float d11 = unpack_rock_depth(fetch_data(b_tc + ivec2(1, 1), max_tc).a);
	float smooth_depth = mix(mix(d00, d10, bf.x), mix(d01, d11, bf.x), bf.y);
	float elev = smooth_depth + (strata_n - 0.5) * 0.72 + (facet_n - 0.5) * 0.16;

	// Outer rock edge SDF across 8 neighbors for organic canyon contours
	int rock_nw = unpack_is_rock_wall(fetch_data(tc + ivec2(-1, -1), max_tc).a) ? 1 : 0;
	int rock_ne = unpack_is_rock_wall(fetch_data(tc + ivec2(1, -1), max_tc).a) ? 1 : 0;
	int rock_sw = unpack_is_rock_wall(fetch_data(tc + ivec2(-1, 1), max_tc).a) ? 1 : 0;
	int rock_se = unpack_is_rock_wall(fetch_data(tc + ivec2(1, 1), max_tc).a) ? 1 : 0;
	int open_mask = (open_n ? 1 : 0) | (open_e ? 2 : 0) | (open_s ? 4 : 0) | (open_w ? 8 : 0);
	bool has_open_edge = (open_mask != 0) || (rock_nw == 0) || (rock_ne == 0) || (rock_sw == 0) || (rock_se == 0);

	float edge_dist = 1.0;
	float edge_cut = 0.0;
	if (has_open_edge) {
		edge_dist = compute_rounded_shore_sdf(1, local_uv, open_mask, rock_nw, rock_ne, rock_sw, rock_se);
		float edge_noise = (fbm2(warped_p * 3.1) - 0.5) * 0.13 + (value_noise(warped_p * 6.8) - 0.5) * 0.04;
		edge_cut = 0.075 + edge_noise;
		if (edge_dist < edge_cut) {
			float se_shade = 0.0;
			if (open_s) se_shade = max(se_shade, 0.52);
			if (open_e) se_shade = max(se_shade, 0.45);
			if (rock_se == 0 && !open_s && !open_e) se_shade = max(se_shade, 0.36);
			return mix(ground_col, COL_ROCK_SHADOW, se_shade);
		}
	}

	// Stepped slate strata ledges across d=1..3 (zero Bayer, crisp slate bands; d=3 stays #1E2A34 distinct from FoW #0C1015)
	float strata_band = strata_n * 3.2 + (edge_dist * 0.32);
	float ledge_frac = fract(strata_band);
	float ledge_edge = smoothstep(0.86, 0.98, ledge_frac);

	vec3 ridge_col = mix(COL_ROCK_SLATE_BASE, COL_ROCK_EDGE_DARK, 0.32 + strata_n * 0.44);
	ridge_col = mix(ridge_col, COL_ROCK_EDGE_MID, ledge_edge * 0.22);

	vec3 step_col = mix(COL_ROCK_STEP, COL_ROCK_STRATA, strata_n * 0.52);
	step_col = mix(step_col, COL_ROCK_SLATE_BASE, ledge_edge * 0.25);

	float core_seam = smoothstep(0.58, 0.78, sin((warped_p.y * 2.8 + strata_n * 1.8) * 3.14159) * 0.5 + 0.5);
	vec3 core_col = mix(COL_ROCK_CORE, COL_ROCK_STRATA, core_seam * 0.74 + facet_n * 0.16);

	vec3 rock_col = ridge_col;
	if (wall_darkness >= 3 || elev >= 2.28) {
		rock_col = core_col;
		if (elev < 2.38 && wall_darkness < 3) {
			rock_col = mix(COL_ROCK_OUTLINE, core_col, smoothstep(2.28, 2.38, elev));
		}
	} else if (elev >= 1.38) {
		rock_col = step_col;
		if (elev < 1.46) {
			rock_col = COL_ROCK_OUTLINE;
		}
	}

	// Organic NW bevel rim & SE cliff drop along exposed boundary contour
	if (has_open_edge) {
		float rim_d = edge_dist - edge_cut;
		bool lit_nw = (open_n && local_uv.y < 0.55) || (open_w && local_uv.x < 0.55) || (rock_nw == 0 && !open_n && !open_w && (local_uv.x + local_uv.y) < 0.65);
		bool lit_se = (open_s && local_uv.y > 0.45) || (open_e && local_uv.x > 0.45) || (rock_se == 0 && !open_s && !open_e && (local_uv.x + local_uv.y) > 1.35);
		if (lit_nw && rim_d < 0.026) {
			rock_col = COL_ROCK_EDGE_LIGHT;
		} else if (lit_nw && rim_d < 0.052) {
			rock_col = COL_ROCK_EDGE_MID;
		} else if (lit_se && rim_d < 0.032) {
			rock_col = COL_ROCK_OUTLINE;
		} else if (lit_se && rim_d < 0.095) {
			rock_col = COL_ROCK_STEP;
		}
	}

	return rock_col;
}

void fragment() {
	ivec2 max_tc = ivec2(map_size_tiles) - ivec2(1);
	vec2 tile_pos = UV * map_size_tiles;
	ivec2 tc = clamp(ivec2(floor(tile_pos)), ivec2(0), max_tc);
	vec2 local_uv = fract(tile_pos);
	vec2 px_uv = local_uv * 64.0;

	vec4 cur = fetch_data(tc, max_tc);
	int b_idx = unpack_biome_idx(cur.r);
	int b_var = unpack_variant_idx(cur.r);
	int dep_idx = unpack_dep_idx(cur.g);
	int b_byte = int(round(cur.b * 255.0));
	int shore_mask = b_byte % 16;
	float tile_noise = float(b_byte / 16) / 15.0;

	int a_byte = int(round(cur.a * 255.0));
	bool is_gravel = (a_byte & 1) != 0;
	bool is_rock_wall = (a_byte & 2) != 0;
	int wall_darkness = (a_byte >> 2) & 3;

	// Calm flat base biome color with gentle macro variation
	vec3 col = sample_biome(b_idx, b_var, local_uv);
	float macro = value_noise(tile_pos * 0.20) * 0.6 + value_noise(tile_pos * 0.75) * 0.4;
	col *= mix(0.97, 1.03, macro);

	vec4 d_n = fetch_data(tc + ivec2(0, -1), max_tc);
	vec4 d_e = fetch_data(tc + ivec2(1, 0), max_tc);
	vec4 d_s = fetch_data(tc + ivec2(0, 1), max_tc);
	vec4 d_w = fetch_data(tc + ivec2(-1, 0), max_tc);
	int bn = unpack_biome_idx(d_n.r);
	int be = unpack_biome_idx(d_e.r);
	int bs = unpack_biome_idx(d_s.r);
	int bw = unpack_biome_idx(d_w.r);

	// Calm flat biome transitions across all 4 cardinal neighbors (zero fake cliffs)
	if (bn != b_idx || be != b_idx || bs != b_idx || bw != b_idx) {
		float n_edge = (value_noise(tile_pos * 3.8) - 0.5) * 0.26 + (value_noise(tile_pos * 8.4) - 0.5) * 0.10;
		float edge_width = 0.42;
		if (bn != b_idx) {
			float wn = (1.0 - smoothstep(0.0, edge_width, local_uv.y + n_edge)) * 0.52;
			col = mix(col, sample_biome(bn, unpack_variant_idx(d_n.r), local_uv), wn);
		}
		if (bs != b_idx) {
			float ws = (1.0 - smoothstep(0.0, edge_width, (1.0 - local_uv.y) + n_edge)) * 0.52;
			col = mix(col, sample_biome(bs, unpack_variant_idx(d_s.r), local_uv), ws);
		}
		if (bw != b_idx) {
			float ww = (1.0 - smoothstep(0.0, edge_width, local_uv.x + n_edge)) * 0.52;
			col = mix(col, sample_biome(bw, unpack_variant_idx(d_w.r), local_uv), ww);
		}
		if (be != b_idx) {
			float we = (1.0 - smoothstep(0.0, edge_width, (1.0 - local_uv.x) + n_edge)) * 0.52;
			col = mix(col, sample_biome(be, unpack_variant_idx(d_e.r), local_uv), we);
		}
	}

	if (is_rock_wall) {
		bool open_n = !unpack_is_rock_wall(d_n.a);
		bool open_e = !unpack_is_rock_wall(d_e.a);
		bool open_s = !unpack_is_rock_wall(d_s.a);
		bool open_w = !unpack_is_rock_wall(d_w.a);
		col = render_rock_wall(tc, max_tc, tile_pos, local_uv, max(1, wall_darkness), open_n, open_e, open_s, open_w, col);
	} else {
		// Liquid & deposit layers on open ground
		if (dep_idx == water_dep_idx || dep_idx == seawater_dep_idx) {
			int dep_nw = unpack_dep_idx(fetch_data(tc + ivec2(-1, -1), max_tc).g);
			int dep_ne = unpack_dep_idx(fetch_data(tc + ivec2(1, -1), max_tc).g);
			int dep_sw = unpack_dep_idx(fetch_data(tc + ivec2(-1, 1), max_tc).g);
			int dep_se = unpack_dep_idx(fetch_data(tc + ivec2(1, 1), max_tc).g);
			int nw_w = (dep_nw == water_dep_idx || dep_nw == seawater_dep_idx) ? dep_idx : dep_nw;
			int ne_w = (dep_ne == water_dep_idx || dep_ne == seawater_dep_idx) ? dep_idx : dep_ne;
			int sw_w = (dep_sw == water_dep_idx || dep_sw == seawater_dep_idx) ? dep_idx : dep_sw;
			int se_w = (dep_se == water_dep_idx || dep_se == seawater_dep_idx) ? dep_idx : dep_se;

			float wave_x = sin(tile_pos.y * 5.0 + anim_time * 1.35 + tile_pos.x * 1.8) * 0.022;
			float wave_y = cos(tile_pos.x * 4.2 + anim_time * 1.05 - tile_pos.y * 1.4) * 0.018;
			vec2 w_uv = clamp(local_uv + vec2(wave_x, wave_y), vec2(0.0), vec2(1.0));
			vec3 dep_water = sample_deposit_raw(dep_idx - 1, w_uv).rgb;

			// Smooth deep-to-coastal gradient (reduces busy cracked pixel noise to calm Nordic water)
			float depth_n = value_noise(tile_pos * 0.95 + vec2(anim_time * 0.08, -anim_time * 0.05));
			vec3 w_col = mix(COL_WATER_DEEP, COL_WATER_CYBER, 0.28 + depth_n * 0.24);
			w_col = mix(w_col, dep_water, 0.24);

			float r1 = value_noise(tile_pos * 1.85 + vec2(anim_time * 0.26, -anim_time * 0.14));
			float r2 = value_noise(tile_pos * 3.25 + vec2(-anim_time * 0.18, anim_time * 0.24));
			float ripple = smoothstep(0.60, 0.90, (r1 + r2) * 0.5);
			w_col = mix(w_col, COL_WATER_CYBER, ripple * 0.14);

			// Analytical ripple normal & crisp NW wave-crest specular (0.0 in PIPE_XRAY)
			float g_amt = clamp(gloss_strength, 0.0, 1.5);
			float r1_x = value_noise((tile_pos + vec2(0.10, 0.0)) * 1.85 + vec2(anim_time * 0.26, -anim_time * 0.14));
			float r1_y = value_noise((tile_pos + vec2(0.0, 0.10)) * 1.85 + vec2(anim_time * 0.26, -anim_time * 0.14));
			float r2_x = value_noise((tile_pos + vec2(0.08, 0.0)) * 3.25 + vec2(-anim_time * 0.18, anim_time * 0.24));
			float r2_y = value_noise((tile_pos + vec2(0.0, 0.08)) * 3.25 + vec2(-anim_time * 0.18, anim_time * 0.24));
			float d_wave_x = cos(tile_pos.x * 3.4 + anim_time * 1.05 - tile_pos.y * 1.2) * -0.07;
			float d_wave_y = cos(tile_pos.y * 4.0 + anim_time * 1.35 + tile_pos.x * 1.5) * 0.09;
			vec2 w_grad = vec2(
				((r1_x - r1) * 4.2 + (r2_x - r2) * 2.8) + d_wave_x,
				((r1_y - r1) * 4.2 + (r2_y - r2) * 2.8) + d_wave_y
			);
			vec3 w_norm = normalize(vec3(-w_grad.x, -w_grad.y, 1.0));
			vec3 sun_l = normalize(vec3(-0.62, -0.68, 0.48));
			vec3 sun_h = normalize(sun_l + vec3(0.0, 0.0, 1.0));
			float w_spec = pow(max(dot(w_norm, sun_h), 0.0), 34.0);
			float w_fres = pow(1.0 - max(w_norm.z, 0.0), 2.2);
			w_col = mix(w_col, vec3(0.54, 0.80, 0.94), w_fres * 0.18 * g_amt);
			w_col += vec3(0.84, 0.94, 1.0) * w_spec * 0.19 * g_amt;

			// Soft clean diagonal sky-reflection ribbons across water surface
			float diag = tile_pos.x * 0.78 + tile_pos.y * 0.56;
			float band_a = sin(diag * 0.82 - anim_time * 0.46 + r1 * 1.15);
			float band_b = sin(diag * 1.65 - anim_time * 0.30 - r2 * 0.90);
			float shimmer = smoothstep(0.68, 0.98, band_a * 0.68 + band_b * 0.32);
			w_col = mix(w_col, COL_WATER_FOAM, shimmer * 0.16 * (0.45 + 0.55 * clamp(g_amt, 0.0, 1.0)));

			bool has_edge = (shore_mask != 0) || (nw_w != dep_idx) || (ne_w != dep_idx) || (sw_w != dep_idx) || (se_w != dep_idx);
			if (has_edge) {
				float s_dist = compute_rounded_shore_sdf(dep_idx, local_uv, shore_mask, nw_w, ne_w, sw_w, se_w);
				// Subtle brighter coastal shelf gradient near pond edges
				float shelf_t = 1.0 - smoothstep(0.04, 0.34, s_dist);
				w_col = mix(w_col, COL_WATER_CYBER * 1.08, shelf_t * 0.24);
				float foam_n = (value_noise(tile_pos * 6.5 + vec2(anim_time * 0.35, 0.0)) - 0.5) * 0.04;
				float sd = s_dist + foam_n;
				float crest = 0.115 + 0.022 * sin(anim_time * 2.0 + tile_noise * 6.283 + (tile_pos.x + tile_pos.y) * 1.4);
				float land_mask = 1.0 - smoothstep(-0.015, 0.015, sd);
				float bank_px = s_dist * 64.0;
				float rim = smoothstep(-0.01, 0.018, sd) * (1.0 - smoothstep(0.038, 0.068, sd));
				float foam = smoothstep(0.048, 0.088, sd) * (1.0 - smoothstep(crest, crest + 0.055, sd));
				// Dark glossy wet shoreline rim (< 0.08)
				float wet_band = smoothstep(0.0, 0.02, s_dist) * (1.0 - smoothstep(0.055, 0.085, s_dist));
				if (bank_px >= 0.0 && bank_px < 4.5) {
					float bank_t = smoothstep(0.0, 4.5, bank_px);
					float bank_shade = mix(0.46, 0.72, bank_t);
					w_col = mix(w_col, col * bank_shade, 0.72 * (1.0 - bank_t * 0.65));
				}
				w_col = mix(w_col, col * 0.44, rim * 0.40);
				w_col += vec3(0.55, 0.78, 0.90) * wet_band * pow(max(dot(w_norm, sun_h), 0.0), 18.0) * 0.22 * g_amt;
				w_col = mix(w_col, COL_WATER_FOAM, foam * 0.44);
				w_col = mix(w_col, col * 0.94, land_mask);
			}
			col = w_col;
		} else if (dep_idx == lava_dep_idx) {
			int dep_nw = unpack_dep_idx(fetch_data(tc + ivec2(-1, -1), max_tc).g);
			int dep_ne = unpack_dep_idx(fetch_data(tc + ivec2(1, -1), max_tc).g);
			int dep_sw = unpack_dep_idx(fetch_data(tc + ivec2(-1, 1), max_tc).g);
			int dep_se = unpack_dep_idx(fetch_data(tc + ivec2(1, 1), max_tc).g);

			float flow_n = value_noise(tile_pos * 1.9 + vec2(anim_time * 0.20, anim_time * 0.11));
			float vein_n = value_noise(tile_pos * 4.1 + vec2(-anim_time * 0.18, anim_time * 0.24) + flow_n * 0.75);
			float ember_n = value_noise(tile_pos * 7.8 + vec2(anim_time * 0.35, -anim_time * 0.28));
			vec2 l_uv = clamp(local_uv + vec2(flow_n - 0.5, vein_n - 0.5) * 0.06, vec2(0.0), vec2(1.0));
			vec3 l_col = sample_deposit_raw(lava_dep_idx - 1, l_uv).rgb;

			float hot_pulse = 0.74 + 0.26 * sin(anim_time * 2.5 + tile_noise * 6.283 + flow_n * 4.0);
			float vein = smoothstep(0.46, 0.76, vein_n);
			float core_hot = smoothstep(0.69, 0.89, vein_n);
			float ember = smoothstep(0.79, 0.94, ember_n) * (0.5 + 0.5 * sin(anim_time * 4.0 + tile_pos.x * 3.1));
			l_col = mix(l_col, COL_LAVA_FLOW, vein * 0.48 * hot_pulse);
			l_col = mix(l_col, COL_LAVA_HOT, (core_hot * 0.56 + ember * 0.35) * hot_pulse);

			bool has_edge = (shore_mask != 0) || (dep_nw != lava_dep_idx) || (dep_ne != lava_dep_idx) || (dep_sw != lava_dep_idx) || (dep_se != lava_dep_idx);
			if (has_edge) {
				float s_dist = compute_rounded_shore_sdf(lava_dep_idx, local_uv, shore_mask, dep_nw, dep_ne, dep_sw, dep_se);
				vec2 lava_warp = vec2(
					fbm2(tile_pos * 2.1 + vec2(3.7, 8.1)),
					fbm2(tile_pos * 2.1 + vec2(11.4, 5.3))
				) - 0.5;
				vec2 crust_p = tile_pos + lava_warp * 0.45;
				float crust_fbm = fbm2(crust_p * 4.2);
				float crack_n = abs(value_noise(crust_p * 9.6) - 0.5) * 2.0;
				float crust_n = (crust_fbm - 0.5) * 0.16 + (value_noise(tile_pos * 10.0) - 0.5) * 0.04;
				float sd = s_dist + crust_n;
				float land_mask = 1.0 - smoothstep(-0.04, 0.035, sd);
				float outer = 1.0 - smoothstep(0.0, 0.22, sd);
				float inner_rim = (1.0 - smoothstep(0.14, 0.34, sd)) * (1.0 - outer);
				float fissure = (1.0 - smoothstep(0.04, 0.18, crack_n)) * outer;
				l_col = mix(l_col, COL_LAVA_THERMAL, inner_rim * 0.62);
				l_col = mix(l_col, COL_LAVA_SHORE, outer * (1.0 - fissure * 0.65) * 0.68);
				l_col = mix(l_col, COL_LAVA_THERMAL, fissure * 0.58);
				// Subtle warm subsurface backlit glow along cooling crust edge
				l_col += vec3(0.10, 0.035, 0.012) * outer * (1.0 - land_mask) * hot_pulse * clamp(gloss_strength, 0.0, 1.5);
				l_col = mix(l_col, col * 0.82, land_mask);
			}
			col = l_col;
		} else if (wood_dep_idx > 0 && dep_idx == wood_dep_idx) {
			int sym = int(floor(hash21(vec2(tc)) * 8.0)) & 7;
			vec2 rot_uv = apply_dihedral_uv(local_uv, sym);
			vec2 shadow_uv = local_uv - vec2(0.08, 0.11);
			float sh_a = 0.0;
			if (shadow_uv.x >= 0.0 && shadow_uv.x <= 1.0 && shadow_uv.y >= 0.0 && shadow_uv.y <= 1.0) {
				sh_a = sample_deposit_raw(dep_idx - 1, apply_dihedral_uv(shadow_uv, sym)).a;
			}
			vec4 w_col = sample_deposit_raw(dep_idx - 1, rot_uv);
			// Gentle backlit NW canopy edge tint on flora
			float canopy_nw = clamp(1.0 - (local_uv.x * 0.6 + local_uv.y * 0.6), 0.0, 1.0);
			vec3 canopy_rgb = w_col.rgb + vec3(0.035, 0.055, 0.020) * canopy_nw * clamp(gloss_strength, 0.0, 1.5);
			col = mix(col, COL_ROCK_SHADOW, sh_a * 0.42);
			col = mix(col, canopy_rgb, w_col.a);
		} else if (dep_idx > 0 && dep_idx <= int(deposit_atlas_cells.x * deposit_atlas_cells.y)) {
			int dn_dep = unpack_dep_idx(d_n.g);
			int de_dep = unpack_dep_idx(d_e.g);
			int ds_dep = unpack_dep_idx(d_s.g);
			int dw_dep = unpack_dep_idx(d_w.g);
			int ore_edge_mask = ((dn_dep != dep_idx) ? 1 : 0)
				| ((de_dep != dep_idx) ? 2 : 0)
				| ((ds_dep != dep_idx) ? 4 : 0)
				| ((dw_dep != dep_idx) ? 8 : 0);

			int dep_nw = (dn_dep == dep_idx && dw_dep == dep_idx) ? unpack_dep_idx(fetch_data(tc + ivec2(-1, -1), max_tc).g) : dep_idx;
			int dep_ne = (dn_dep == dep_idx && de_dep == dep_idx) ? unpack_dep_idx(fetch_data(tc + ivec2(1, -1), max_tc).g) : dep_idx;
			int dep_sw = (ds_dep == dep_idx && dw_dep == dep_idx) ? unpack_dep_idx(fetch_data(tc + ivec2(-1, 1), max_tc).g) : dep_idx;
			int dep_se = (ds_dep == dep_idx && de_dep == dep_idx) ? unpack_dep_idx(fetch_data(tc + ivec2(1, 1), max_tc).g) : dep_idx;

			float field_mask = 1.0;
			float rim_mask = 0.0;
			bool has_ore_edge = (ore_edge_mask != 0) || (dep_nw != dep_idx) || (dep_ne != dep_idx) || (dep_sw != dep_idx) || (dep_se != dep_idx);
			if (has_ore_edge) {
				float ore_dist = compute_rounded_shore_sdf(dep_idx, local_uv, ore_edge_mask, dep_nw, dep_ne, dep_sw, dep_se);
				float ore_n = (value_noise(tile_pos * 5.2) - 0.5) * 0.14 + (value_noise(tile_pos * 11.4) - 0.5) * 0.06;
				float sd = ore_dist + ore_n;
				field_mask = smoothstep(-0.02, 0.11, sd);
				rim_mask = smoothstep(-0.04, 0.05, sd) * (1.0 - smoothstep(0.05, 0.16, sd));
			}

			vec4 ore_sample = sample_deposit(dep_idx - 1, local_uv, tc);
			vec3 rim_col = mix(col, COL_ROCK_SHADOW, 0.35);
			vec3 base_with_rim = mix(col, rim_col, rim_mask * 0.72);
			float vein_alpha = ore_sample.a * field_mask;
			vec3 ore_rgb = ore_sample.rgb;
			// Slow subtle traveling crystalline/metallic facet glint (zero flicker, clamped <= 1.0)
			if (gloss_strength > 0.001 && vein_alpha > 0.05) {
				bool is_crystal_metal = (dep_idx == 6 || dep_idx == 7 || dep_idx == 8 || dep_idx == 9
					|| dep_idx == 11 || dep_idx == 18 || dep_idx == 22 || dep_idx == 23
					|| dep_idx == 24 || dep_idx == 25 || dep_idx == 27);
				if (is_crystal_metal) {
					float ore_luma = dot(ore_rgb, vec3(0.2126, 0.7152, 0.0722));
					float facet = smoothstep(0.56, 0.88, value_noise(tile_pos * 10.5));
					float sweep = sin(tile_pos.x * 0.65 + tile_pos.y * 0.48 - anim_time * 0.55 + tile_noise * 6.283);
					float glint = smoothstep(0.84, 0.995, sweep) * facet * smoothstep(0.18, 0.52, ore_luma);
					float glint_cap = (dep_idx == 18 || dep_idx == 22 || dep_idx == 27) ? 0.12 : 0.095;
					vec3 glint_tint = (dep_idx == 7) ? vec3(1.0, 0.80, 0.58)
						: ((dep_idx == 18 || dep_idx == 22 || dep_idx == 24) ? vec3(0.82, 0.95, 1.0) : vec3(0.95, 0.96, 0.98));
					ore_rgb += glint_tint * (glint * glint_cap * clamp(gloss_strength, 0.0, 1.5));
				}
			}
			col = mix(base_with_rim, ore_rgb, vein_alpha);
		}

		if (is_gravel) {
			// Subtle warm mineral gravel tint hint beneath gravel_road atlas
			col = mix(col, COL_ROCK_EDGE_DARK, 0.12);
		}

		// Soft blue-slate cast shadow (#151D24) projecting South-East onto open ground from adjacent canyon rock walls
		bool rock_n = unpack_is_rock_wall(d_n.a);
		bool rock_w = unpack_is_rock_wall(d_w.a);
		bool rock_nw = unpack_is_rock_wall(fetch_data(tc + ivec2(-1, -1), max_tc).a);
		float rock_shadow = 0.0;
		if (rock_n) {
			rock_shadow = max(rock_shadow, 1.0 - smoothstep(0.0, 0.16, local_uv.y));
		}
		if (rock_w) {
			rock_shadow = max(rock_shadow, 1.0 - smoothstep(0.0, 0.14, local_uv.x));
		}
		if (rock_nw && !rock_n && !rock_w) {
			rock_shadow = max(rock_shadow, 1.0 - smoothstep(0.0, 0.16, length(local_uv)));
		}
		if (rock_shadow > 0.0) {
			col = mix(col, COL_ROCK_SHADOW, rock_shadow * 0.58);
		}
	}

	col = clamp(col, vec3(0.0), vec3(1.0));
	COLOR = vec4(col, 1.0);
}
