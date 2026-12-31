shader_type spatial;
render_mode blend_add, depth_draw_never, cull_front, unshaded;

// Outer atmospheric Fresnel glow halo for PlanetGlobePreview (r = 1.07).
// On a cull_front shell, dot(-NORMAL, VIEW) is 0.0 at the outer silhouette edge
// and peaks gently right against the planet limb, yielding a smooth halo fade.

uniform vec3 day_color : source_color = vec3(0.32, 0.68, 0.94);
uniform vec3 night_color : source_color = vec3(0.09, 0.20, 0.34);
uniform vec3 twilight_color : source_color = vec3(0.86, 0.50, 0.32);
uniform vec3 sun_dir_world = vec3(0.55, 0.47, 0.69);
uniform float halo_intensity : hint_range(0.0, 2.0) = 0.85;

varying vec3 v_world_normal;

void vertex() {
	v_world_normal = normalize((MODEL_NORMAL_MATRIX * NORMAL));
}

void fragment() {
	float ndv = clamp(dot(-normalize(NORMAL), normalize(VIEW)), 0.0, 1.0);
	// Smooth cubic falloff: 0 at outer halo edge, soft peak near planet limb.
	float glow = pow(ndv, 2.4) * smoothstep(0.0, 0.22, ndv);

	float ndl = dot(normalize(v_world_normal), normalize(sun_dir_world));
	float day_t = smoothstep(-0.35, 0.45, ndl);
	float twilight_t = smoothstep(-0.30, 0.02, ndl) * (1.0 - smoothstep(0.02, 0.38, ndl));

	vec3 col = mix(night_color, day_color, day_t);
	col = mix(col, twilight_color, twilight_t * 0.38);

	ALBEDO = col;
	ALPHA = clamp(glow * halo_intensity, 0.0, 1.0);
}
