shader_type canvas_item;

// GPU Terrain Splatting Shader for MInd (CY-02, < 4 MB VRAM for 128x128 map)
// Samples packed 128x128 RGBA8 terrain_data_tex (filter_nearest):
//   R: biome_idx * 16 + variant_idx (variant 0..3 for a..d)
//   G: deposit_idx (0 = none, 1..21 = deposit slot + 1)
//   B: shore_mask (bits 0..3: N=1, E=2, S=4, W=8) + tile_noise (bits 4..7)
//   A: flags (bit 0: gravel_road, bit 1: border_hint)

uniform sampler2D terrain_data_tex : filter_nearest, repeat_disable;
uniform sampler2D biome_atlas : source_color, filter_nearest, repeat_disable;
uniform sampler2D deposit_atlas : source_color, filter_nearest, repeat_disable;

uniform vec2 map_size_tiles = vec2(128.0, 128.0);
uniform float anim_time = 0.0;
uniform int water_dep_idx = 17;
uniform int lava_dep_idx = 21;
uniform int wood_dep_idx = -1;

uniform vec2 biome_atlas_cells = vec2(4.0, 6.0);
uniform vec2 deposit_atlas_cells = vec2(6.0, 4.0);
uniform float biome_pad_frac = 0.0555556;
uniform float deposit_pad_frac = 0.0555556;

uniform vec3 COL_WATER_DEEP : source_color = vec3(0.133, 0.235, 0.302);   // #223C4D
uniform vec3 COL_WATER_CYBER : source_color = vec3(0.294, 0.576, 0.710);  // #4B93B5 (muted earthy ripple)
uniform vec3 COL_WATER_FOAM : source_color = vec3(0.478, 0.604, 0.651);   // #7A9AA6
uniform vec3 COL_LAVA_SHORE : source_color = vec3(0.165, 0.141, 0.137);   // #2A2423
uniform vec3 COL_LAVA_THERMAL : source_color = vec3(0.490, 0.231, 0.149); // #7D3B26
uniform vec3 COL_LAVA_FLOW : source_color = vec3(0.722, 0.290, 0.153);    // #B84A27
uniform vec3 COL_LAVA_HOT : source_color = vec3(0.902, 0.608, 0.227);     // #E69B3A
uniform vec3 COL_ROCK_TINT_VOLCANIC : source_color = vec3(0.240, 0.212, 0.206); // #3D3635
uniform vec3 COL_ROCK_TINT_DEFAULT : source_color = vec3(0.322, 0.341, 0.365);  // #52575D

int biome_elevation(int b_idx) {
	if (b_idx == 1 || b_idx == 4) {
		return 2; // rocky_hills, volcanic_belt
	}
	if (b_idx == 2 || b_idx == 5) {
		return 1; // desert_salt_flats, polar_tundra
	}
	return 0; // plains_forest, swamp_wetlands
}

float bayer2(ivec2 p) {
	int x = p.x & 1;
	int y = p.y & 1;
	if (y == 0) {
		return (x == 0) ? 0.0 : 0.5;
	}
	return (x == 0) ? 0.75 : 0.25;
}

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
// Returns > 0 inside liquid, 0 right on shoreline edge, < 0 outside rounded corner.
float compute_rounded_shore_sdf(
	int target_dep,
	ivec2 tc,
	ivec2 max_tc,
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

	// Outer convex liquid corners (two adjacent cardinals are land) -> smooth rounded cove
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

	// Inner concave liquid corners (both cardinals are liquid, diagonal is land) -> rounded cape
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

void fragment() {
	ivec2 max_tc = ivec2(map_size_tiles) - ivec2(1);
	vec2 tile_pos = UV * map_size_tiles;
	ivec2 tc = clamp(ivec2(floor(tile_pos)), ivec2(0), max_tc);
	vec2 local_uv = fract(tile_pos);

	vec4 cur = fetch_data(tc, max_tc);
	int b_idx = unpack_biome_idx(cur.r);
	int b_var = unpack_variant_idx(cur.r);
	int dep_idx = unpack_dep_idx(cur.g);
	int b_byte = int(round(cur.b * 255.0));
	int shore_mask = b_byte % 16;
	float tile_noise = float(b_byte / 16) / 15.0;

	// Base biome color with subtle organic macro variation (avoids repetitive tile grid)
	vec3 col = sample_biome(b_idx, b_var, local_uv);
	float macro = value_noise(tile_pos * 0.22) * 0.6 + value_noise(tile_pos * 0.85) * 0.4;
	col *= mix(0.95, 1.05, macro);

	// Soft procedural-noise biome border blending across 4 cardinal neighbors
	vec4 d_n = fetch_data(tc + ivec2(0, -1), max_tc);
	vec4 d_e = fetch_data(tc + ivec2(1, 0), max_tc);
	vec4 d_s = fetch_data(tc + ivec2(0, 1), max_tc);
	vec4 d_w = fetch_data(tc + ivec2(-1, 0), max_tc);
	int bn = unpack_biome_idx(d_n.r);
	int be = unpack_biome_idx(d_e.r);
	int bs = unpack_biome_idx(d_s.r);
	int bw = unpack_biome_idx(d_w.r);

	int elev_cur = biome_elevation(b_idx);
	int elev_n = biome_elevation(bn);
	int elev_e = biome_elevation(be);
	int elev_s = biome_elevation(bs);
	int elev_w = biome_elevation(bw);

	// Blend only same-elevation biome borders so stepped diorama cliffs stay razor crisp.
	if ((bn != b_idx && elev_n == elev_cur) || (be != b_idx && elev_e == elev_cur) || (bs != b_idx && elev_s == elev_cur) || (bw != b_idx && elev_w == elev_cur)) {
		float n_edge = (value_noise(tile_pos * 4.2) - 0.5) * 0.28 + (value_noise(tile_pos * 9.5) - 0.5) * 0.12;
		float edge_width = 0.36;
		if (bn != b_idx && elev_n == elev_cur) {
			float wn = (1.0 - smoothstep(0.0, edge_width, local_uv.y + n_edge)) * 0.55;
			col = mix(col, sample_biome(bn, unpack_variant_idx(d_n.r), local_uv), wn);
		}
		if (bs != b_idx && elev_s == elev_cur) {
			float ws = (1.0 - smoothstep(0.0, edge_width, (1.0 - local_uv.y) + n_edge)) * 0.55;
			col = mix(col, sample_biome(bs, unpack_variant_idx(d_s.r), local_uv), ws);
		}
		if (bw != b_idx && elev_w == elev_cur) {
			float ww = (1.0 - smoothstep(0.0, edge_width, local_uv.x + n_edge)) * 0.55;
			col = mix(col, sample_biome(bw, unpack_variant_idx(d_w.r), local_uv), ww);
		}
		if (be != b_idx && elev_e == elev_cur) {
			float we = (1.0 - smoothstep(0.0, edge_width, (1.0 - local_uv.x) + n_edge)) * 0.55;
			col = mix(col, sample_biome(be, unpack_variant_idx(d_e.r), local_uv), we);
		}
	}

	vec2 px_uv = local_uv * 64.0;
	ivec2 p_xy = ivec2(floor(px_uv));
	float dith = bayer2(p_xy);

	// Liquid & deposit layers
	if (dep_idx == water_dep_idx) {
		// Fetch 4 diagonal neighbors (NW/NE/SW/SE) for rounded SDF shore corners
		int dep_nw = unpack_dep_idx(fetch_data(tc + ivec2(-1, -1), max_tc).g);
		int dep_ne = unpack_dep_idx(fetch_data(tc + ivec2(1, -1), max_tc).g);
		int dep_sw = unpack_dep_idx(fetch_data(tc + ivec2(-1, 1), max_tc).g);
		int dep_se = unpack_dep_idx(fetch_data(tc + ivec2(1, 1), max_tc).g);

		float wave_x = sin(tile_pos.y * 5.0 + anim_time * 1.35 + tile_pos.x * 1.8) * 0.032;
		float wave_y = cos(tile_pos.x * 4.2 + anim_time * 1.05 - tile_pos.y * 1.4) * 0.028;
		vec2 w_uv = clamp(local_uv + vec2(wave_x, wave_y), vec2(0.0), vec2(1.0));
		vec3 w_col = sample_deposit_raw(water_dep_idx - 1, w_uv).rgb;

		// Muted earthy slate-blue water ripples (no neon glow)
		float r1 = value_noise(tile_pos * 2.8 + vec2(anim_time * 0.30, -anim_time * 0.16));
		float r2 = value_noise(tile_pos * 5.2 + vec2(-anim_time * 0.24, anim_time * 0.32));
		float ripple = smoothstep(0.62, 0.90, (r1 + r2) * 0.5);
		float caustic = smoothstep(0.78, 0.95, abs(sin((tile_pos.x + r1 * 1.4) * 4.6 + anim_time * 0.9) * cos((tile_pos.y + r2 * 1.4) * 4.2 - anim_time * 0.7)));
		w_col = mix(COL_WATER_DEEP, w_col, 0.78);
		w_col = mix(w_col, COL_WATER_CYBER, ripple * 0.16 + caustic * 0.10);

		bool has_edge = (shore_mask != 0) || (dep_nw != water_dep_idx) || (dep_ne != water_dep_idx) || (dep_sw != water_dep_idx) || (dep_se != water_dep_idx);
		if (has_edge) {
			float s_dist = compute_rounded_shore_sdf(water_dep_idx, tc, max_tc, local_uv, shore_mask, dep_nw, dep_ne, dep_sw, dep_se);
			float foam_n = (value_noise(tile_pos * 7.5 + vec2(anim_time * 0.38, 0.0)) - 0.5) * 0.045;
			float sd = s_dist + foam_n;
			float crest = 0.125 + 0.025 * sin(anim_time * 2.0 + tile_noise * 6.283 + (tile_pos.x + tile_pos.y) * 1.5);
			float land_mask = 1.0 - step(0.0, sd);
			float bank_px = s_dist * 64.0;
			float rim = smoothstep(-0.01, 0.015, sd) * (1.0 - smoothstep(0.040, 0.062, sd));
			float foam = smoothstep(0.055, 0.095, sd) * (1.0 - smoothstep(crest, crest + 0.06, sd));
			// Stepped ~3px bank wall where solid land borders water (carved diorama lake)
			if (bank_px >= 0.0 && bank_px < 3.2) {
				float bank_shade = (bank_px < 1.5) ? 0.34 : ((dith < 0.5) ? 0.48 : 0.39);
				if ((shore_mask & 1) != 0 && px_uv.y < 3.5) {
					bank_shade *= 0.80; // Deeper face on north wall facing south
				}
				w_col = mix(w_col, col * bank_shade, 0.86);
			} else if (bank_px >= 3.2 && bank_px < 6.0 && (((shore_mask & 1) != 0 && px_uv.y < 6.5) || ((shore_mask & 8) != 0 && px_uv.x < 6.0))) {
				w_col = mix(w_col, w_col * 0.48, (dith < 0.65) ? 0.85 : 0.45);
			}
			w_col = mix(w_col, col * 0.40, rim * 0.42);
			w_col = mix(w_col, COL_WATER_FOAM, foam * 0.52);
			w_col = mix(w_col, col * 0.94, land_mask);
		}
		col = w_col;
	} else if (dep_idx == lava_dep_idx) {
		// Fetch 4 diagonal neighbors (NW/NE/SW/SE) for rounded SDF shore corners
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
		l_col = mix(l_col, COL_LAVA_FLOW, vein * 0.50 * hot_pulse);
		l_col = mix(l_col, COL_LAVA_HOT, (core_hot * 0.56 + ember * 0.35) * hot_pulse);

		bool has_edge = (shore_mask != 0) || (dep_nw != lava_dep_idx) || (dep_ne != lava_dep_idx) || (dep_sw != lava_dep_idx) || (dep_se != lava_dep_idx);
		if (has_edge) {
			float s_dist = compute_rounded_shore_sdf(lava_dep_idx, tc, max_tc, local_uv, shore_mask, dep_nw, dep_ne, dep_sw, dep_se);
			float crust_n = (value_noise(tile_pos * 8.0) - 0.5) * 0.055;
			float sd = s_dist + crust_n;
			float land_mask = 1.0 - smoothstep(-0.025, 0.020, sd);
			float outer = 1.0 - smoothstep(0.01, 0.11, sd);
			float inner_rim = (1.0 - smoothstep(0.09, 0.19, sd)) * (1.0 - outer);
			l_col = mix(l_col, COL_LAVA_THERMAL, inner_rim * 0.80);
			l_col = mix(l_col, COL_LAVA_SHORE, outer * 0.90);
			l_col = mix(l_col, col * 0.60, land_mask);
		}
		col = l_col;
	} else if (wood_dep_idx > 0 && dep_idx == wood_dep_idx) {
		// 3D canopy bio-timber cluster with south-east shader contact shadow
		int sym = int(floor(hash21(vec2(tc)) * 8.0)) & 7;
		vec2 rot_uv = apply_dihedral_uv(local_uv, sym);
		vec2 shadow_uv = local_uv - vec2(0.08, 0.11);
		float sh_a = 0.0;
		if (shadow_uv.x >= 0.0 && shadow_uv.x <= 1.0 && shadow_uv.y >= 0.0 && shadow_uv.y <= 1.0) {
			sh_a = sample_deposit_raw(dep_idx - 1, apply_dihedral_uv(shadow_uv, sym)).a;
		}
		vec4 w_col = sample_deposit_raw(dep_idx - 1, rot_uv);
		col = mix(col, col * 0.38, sh_a * 0.46);
		col = mix(col, w_col.rgb, w_col.a);
	} else if (dep_idx > 0 && dep_idx <= int(deposit_atlas_cells.x * deposit_atlas_cells.y)) {
		// Connected Ore Field SDF using already-fetched cardinal d_n/d_e/d_s/d_w.g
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
			float ore_dist = compute_rounded_shore_sdf(dep_idx, tc, max_tc, local_uv, ore_edge_mask, dep_nw, dep_ne, dep_sw, dep_se);
			float ore_n = (value_noise(tile_pos * 5.2) - 0.5) * 0.14 + (value_noise(tile_pos * 11.4) - 0.5) * 0.06;
			float sd = ore_dist + ore_n;
			field_mask = smoothstep(-0.02, 0.11, sd);
			rim_mask = smoothstep(-0.04, 0.05, sd) * (1.0 - smoothstep(0.05, 0.16, sd));
		}

		vec4 ore_sample = sample_deposit(dep_idx - 1, local_uv, tc);
		vec3 rim_col = col * 0.54;
		vec3 base_with_rim = mix(col, rim_col, rim_mask * 0.85);
		float vein_alpha = ore_sample.a * field_mask;
		col = mix(base_with_rim, ore_sample.rgb, vein_alpha);
	}

	// Miniature Diorama Stepped Cliffs (zero sim edits, pure shader depth):
	// 1) Vertical 4-6px stepped stone strata wall along bottom (+Y) edge when higher than South neighbor.
	if (elev_cur > elev_s && dep_idx != water_dep_idx && dep_idx != lava_dep_idx) {
		int diff_s = elev_cur - elev_s;
		float step_jitter = (hash21(vec2(floor(tile_pos.x * 8.0), float(tc.y) + 17.3)) > 0.62) ? 1.0 : 0.0;
		float cliff_h = (diff_s >= 2) ? (6.0 - step_jitter) : (4.0 + step_jitter * 0.5);
		float from_s = 64.0 - px_uv.y;
		if (from_s <= cliff_h) {
			vec3 rock_tint = (b_idx == 4) ? COL_ROCK_TINT_VOLCANIC : COL_ROCK_TINT_DEFAULT;
			vec3 wall_base = mix(col, rock_tint, 0.48);
			float strata_coord = from_s + (dith - 0.35) * 0.45;
			int band = clamp(int(floor(strata_coord / 2.0)), 0, 2);
			float shade = 0.26;
			if (band == 2) {
				shade = 0.60;
			} else if (band == 1) {
				shade = 0.40;
			}
			// Subtle horizontal pixel-block cracks along the cliff strata
			float crack_n = hash21(vec2(floor(tile_pos.x * 16.0), float(tc.y * 4 + band)));
			if (crack_n > 0.76) {
				shade *= 0.80;
			}
			col = wall_base * shade;
		} else if (from_s <= cliff_h + 1.5) {
			// Crisp 1px NW key-light top lip bevel along the plateau edge
			col = col * 1.24;
		}
	}

	// 2) Directional SE drop shadow cast by higher North (-Y) or West (-X) neighbors.
	float shadow_mask = 0.0;
	if (elev_n > elev_cur) {
		float sh_n = (elev_n - elev_cur >= 2) ? 6.0 : 4.0;
		if (px_uv.y < sh_n) {
			float inner_band = (px_uv.y < sh_n * 0.55) ? 1.0 : ((dith < 0.55) ? 1.0 : 0.0);
			shadow_mask = max(shadow_mask, inner_band);
		}
	}
	if (elev_w > elev_cur) {
		float sh_w = (elev_w - elev_cur >= 2) ? 5.0 : 3.0;
		if (px_uv.x < sh_w) {
			float inner_band = (px_uv.x < sh_w * 0.55) ? 1.0 : ((dith < 0.55) ? 1.0 : 0.0);
			shadow_mask = max(shadow_mask, inner_band);
		}
	}
	if (shadow_mask == 0.0 && px_uv.x < 4.5 && px_uv.y < 4.5) {
		int bnw = unpack_biome_idx(fetch_data(tc + ivec2(-1, -1), max_tc).r);
		if (biome_elevation(bnw) > elev_cur) {
			float d_nw = length(px_uv);
			if (d_nw < 3.0 || (d_nw < 4.5 && dith < 0.5)) {
				shadow_mask = 1.0;
			}
		}
	}
	if (shadow_mask > 0.0) {
		col = mix(col, col * 0.38, shadow_mask);
	}

	COLOR = vec4(col, 1.0);
}
