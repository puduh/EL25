// EL 25 — Pasto sintético (cancha "Sintético", Fase 5).
// UV  = fibras que se repiten (turf_detail / turf_normal).
// UV2 = 0..1 sobre la cancha de 20 x 13 m: franjas de corte, desgaste y líneas (turf_field).
shader_type spatial;

uniform sampler2D field_tex : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D detail_tex : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D detail_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform float detail_strength = 0.55;

void fragment() {
	vec3 field = texture(field_tex, UV2).rgb;
	float fib = texture(detail_tex, UV).r;
	// las líneas blancas casi no llevan fibra visible (pintura sobre el pasto)
	float is_line = smoothstep(0.55, 0.8, min(field.r, field.b));
	float k = mix(detail_strength, detail_strength * 0.35, is_line);
	ALBEDO = field * (1.0 - k + k * 1.6 * fib);
	NORMAL_MAP = texture(detail_normal, UV).rgb;
	NORMAL_MAP_DEPTH = 0.8;
	ROUGHNESS = 0.82 - fib * 0.12;
	SPECULAR = 0.35;
	METALLIC = 0.0;
}
