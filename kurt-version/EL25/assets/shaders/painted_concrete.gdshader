// EL 25 — Cemento pintado y gastado (cancha).
// UV  = repetición del cemento (escaneo PBR de Poly Haven, CC0).
// UV2 = 0..1 sobre toda la cancha: máscara de pintura (desgaste) y líneas.
shader_type spatial;

uniform sampler2D concrete_albedo : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D concrete_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D concrete_orm : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D paint_mask : hint_default_white, filter_linear_mipmap;
uniform sampler2D lines_mask : hint_default_black, filter_linear_mipmap;
uniform vec3 paint_color : source_color = vec3(0.60, 0.27, 0.17);
uniform vec3 line_color : source_color = vec3(0.88, 0.87, 0.82);
uniform float uv_scale = 1.0;
uniform float paint_coverage : hint_range(0.0, 1.0) = 1.0;

void fragment() {
	vec2 uv = UV * uv_scale;
	vec3 c = texture(concrete_albedo, uv).rgb;
	vec3 orm = texture(concrete_orm, uv).rgb;
	float lum = dot(c, vec3(0.3333));
	// la pintura no entra en los poros más profundos: usa la oclusión del escaneo
	float p = texture(paint_mask, UV2).r * paint_coverage * smoothstep(0.25, 0.65, orm.r);
	vec3 painted = paint_color * (0.62 + 0.75 * lum);
	vec3 col = mix(c, painted, p);
	float l = texture(lines_mask, UV2).r;
	col = mix(col, line_color * (0.78 + 0.35 * lum), l);
	ALBEDO = col;
	ROUGHNESS = mix(orm.g, 0.7, max(p, l) * 0.55);
	METALLIC = 0.0;
	AO = orm.r;
	AO_LIGHT_AFFECT = 0.5;
	NORMAL_MAP = texture(concrete_normal, uv).rgb;
	NORMAL_MAP_DEPTH = mix(1.0, 0.55, max(p, l));
}
