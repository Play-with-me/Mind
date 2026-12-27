shader_type canvas_item;

// GPU Hit-Flash Shader for MInd (CY-02 — replaces CPU _get_silhouette_texture pixel-loop)
// Applies crisp flash tint strictly inside sprite alpha with zero CPU pixel iteration.
// - overlay_mode = false: direct sprite shader using mix(c.rgb, flash_color.rgb, s * c.a)
// - overlay_mode = true:  lightweight pooled Sprite2D overlay outputting alpha-masked tint only

uniform vec4 flash_color : source_color = vec4(1.0, 0.96, 0.92, 1.0);
uniform float flash_strength : hint_range(0.0, 1.0) = 0.0;
uniform bool overlay_mode = false;

void fragment() {
	vec4 c = texture(TEXTURE, UV);
	float s = clamp(flash_strength, 0.0, 1.0);
	if (overlay_mode) {
		COLOR = vec4(flash_color.rgb, c.a * s);
	} else {
		COLOR = vec4(mix(c.rgb, flash_color.rgb, s * c.a), c.a);
	}
}
