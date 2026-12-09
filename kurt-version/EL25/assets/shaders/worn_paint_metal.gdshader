// EL 25 — Metal pintado con pintura saltada y óxido (rejas, arco, postes, farol).
shader_type spatial;

uniform vec3 paint_color : source_color = vec3(0.16, 0.24, 0.20);
uniform sampler2D rust_albedo : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D rust_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D rust_orm : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
uniform float rust_amount : hint_range(0.0, 1.0) = 0.35;
uniform float uv_scale = 2.0;

void fragment() {
	vec2 uv = UV * uv_scale;
	vec3 r = texture(rust_albedo, uv).rgb;
	vec3 orm = texture(rust_orm, uv).rgb;
	// máscara de óxido de baja frecuencia (zonas grandes de pintura saltada)
	float big = dot(textureLod(rust_albedo, uv * 0.23 + 0.17, 5.0).rgb, vec3(0.3333));
	float fine = dot(r, vec3(0.3333));
	float m = smoothstep(rust_amount + 0.06, rust_amount - 0.06, big * 0.75 + fine * 0.25 - 0.12);
	vec3 paint = paint_color * (0.85 + 0.3 * fine);
	ALBEDO = mix(paint, r, m);
	ROUGHNESS = mix(0.42, orm.g, m);
	METALLIC = mix(0.15, max(orm.b, 0.35), m);
	AO = orm.r;
	NORMAL_MAP = mix(vec3(0.5, 0.5, 1.0), texture(rust_normal, uv).rgb, mix(0.35, 1.0, m));
}
