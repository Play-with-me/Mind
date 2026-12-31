shader_type canvas_item;
render_mode blend_mix;

// Resolution-independent metallic-glass sheen overlay for UI surfaces (v8.0).
// Apply on a MOUSE_FILTER_IGNORE ColorRect or TextureRect; keeps text 100% crisp.

uniform vec4 top_tint : source_color = vec4(0.84, 0.92, 1.0, 0.065);
uniform vec4 bottom_tint : source_color = vec4(0.03, 0.05, 0.09, 0.095);
uniform vec4 rim_color : source_color = vec4(0.92, 0.96, 1.0, 0.22);
uniform float rim_uv_height : hint_range(0.005, 0.18) = 0.045;
uniform float glass_horizon : hint_range(0.1, 0.9) = 0.48;
uniform float intensity : hint_range(0.0, 1.0) = 1.0;

// Silky Gaussian diagonal shimmer sweep (enable on primary CTA / active card / glossy bar)
uniform float sweep_enabled : hint_range(0.0, 1.0) = 0.0;
uniform float sweep_speed : hint_range(0.05, 1.5) = 0.18;
uniform float sweep_width : hint_range(0.03, 0.45) = 0.24;
uniform float sweep_strength : hint_range(0.0, 0.4) = 0.065;
uniform vec4 sweep_color : source_color = vec4(1.0, 0.97, 0.92, 1.0);

void fragment() {
	vec2 uv = UV;

	// Upper translucent glass band + subtle darker grounded bottom
	float upper_mask = 1.0 - smoothstep(0.0, glass_horizon, uv.y);
	float lower_mask = smoothstep(glass_horizon, 1.0, uv.y);
	// Crisp internal gloss step at ~44% height for machined glass bar feel
	float band = smoothstep(glass_horizon + 0.02, glass_horizon - 0.02, uv.y) * 0.28;

	vec3 col = top_tint.rgb * (upper_mask + band) + bottom_tint.rgb * lower_mask;
	float alpha = top_tint.a * (upper_mask * 0.85 + band) + bottom_tint.a * lower_mask;

	// Crisp top-edge specular catchlight
	float rim = 1.0 - smoothstep(0.0, rim_uv_height, uv.y);
	col = mix(col, rim_color.rgb, rim * 0.78);
	alpha = max(alpha, rim * rim_color.a);

	// Silky Gaussian diagonal shimmer sweep (zero hard stripe edges)
	if (sweep_enabled > 0.5) {
		float cycle = fract(TIME * sweep_speed) * 2.8 - 0.9;
		float diag = uv.x * 0.82 + uv.y * 0.28;
		float dist = diag - cycle;
		float sigma = max(0.04, sweep_width * 0.55);
		float s_band = exp(-(dist * dist) / (2.0 * sigma * sigma));
		col = mix(col, sweep_color.rgb, s_band * 0.45);
		alpha = max(alpha, s_band * sweep_strength);
	}

	COLOR = vec4(col, clamp(alpha * intensity, 0.0, 0.65));
}
