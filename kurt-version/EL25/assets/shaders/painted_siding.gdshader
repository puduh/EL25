// EL 25 — Calamina pintada (plancha acanalada de las casas de Valparaíso; también contenedores).
// Color propio + relieve del ondulado + chorreado + pintura saltada que deja ver el óxido.
// Texturas: tools/court/gen_valparaiso_textures.py (siding_normal / siding_detail) y el óxido PBR del proyecto.
shader_type spatial;

uniform vec3 paint_color : source_color = vec3(0.85, 0.65, 0.25);
uniform sampler2D siding_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D siding_detail : hint_default_black, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D rust_albedo : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D rust_orm : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
uniform float rust_amount : hint_range(0.0, 1.0) = 0.35;
uniform float relief : hint_range(0.0, 1.5) = 1.0;   // 0 = plancha lisa
uniform float uv_scale = 1.0;                        // UV en metros (1 repetición = 1 m)

void fragment() {
	vec2 uv = UV * uv_scale;
	vec3 det = texture(siding_detail, uv * 0.5).rgb;
	vec3 r = texture(rust_albedo, uv * 0.7).rgb;
	float chip = smoothstep(1.0 - rust_amount, 1.0 - rust_amount + 0.15, det.g + det.b * 0.25);
	vec3 paint = paint_color * (0.86 + 0.24 * det.b);
	vec3 col = mix(paint, r * vec3(0.9, 0.75, 0.6), chip);
	col = mix(col, col * vec3(0.55, 0.5, 0.45), det.r * 0.55);   // chorreado y suciedad
	ALBEDO = col;
	ROUGHNESS = mix(0.55, 0.85, chip);
	METALLIC = mix(0.15, 0.3, chip);
	NORMAL_MAP = mix(vec3(0.5, 0.5, 1.0), texture(siding_normal, uv).rgb, relief);
}
