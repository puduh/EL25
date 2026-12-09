// EL 25 — Piso de la cancha "Calle": asfalto del pasaje + veredas de cemento + pintura vial + tiza + manchas.
// Las máscaras vienen de street_marks.png (UV2; tools/court/gen_calle_textures.py):
//   R = vereda · G = pintura blanca (PARE, cebra) · B = tiza de los cabros · A = manchas, parches, grietas.
shader_type spatial;

uniform sampler2D asphalt_albedo : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D asphalt_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D asphalt_orm : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D concrete_albedo : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D concrete_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D concrete_orm : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D marks : filter_linear_mipmap;
uniform vec3 paint_color : source_color = vec3(0.9, 0.9, 0.86);
uniform vec3 chalk_color : source_color = vec3(0.95, 0.93, 0.88);
uniform float concrete_scale = 1.6;

void fragment() {
	vec4 m = texture(marks, UV2);
	vec3 a = texture(asphalt_albedo, UV).rgb;
	vec3 ao = texture(asphalt_orm, UV).rgb;
	vec2 cuv = UV * concrete_scale;
	vec3 c = texture(concrete_albedo, cuv).rgb * 1.08;
	vec3 co = texture(concrete_orm, cuv).rgb;
	float side = m.r;
	vec3 col = mix(a, c, side);
	vec3 orm = mix(ao, co, side);
	float lum = dot(col, vec3(0.3333));
	col = mix(col, col * 0.45, m.a * 0.85);                           // aceite, parches, grietas
	col = mix(col, paint_color * (0.7 + 0.4 * lum), m.g);              // pintura vial
	col = mix(col, chalk_color * (0.8 + 0.3 * lum), m.b * 0.85);       // tiza
	ALBEDO = col;
	ROUGHNESS = clamp(mix(orm.g, 0.75, max(m.g, m.b) * 0.6) - m.a * 0.25, 0.05, 1.0);
	AO = orm.r;
	AO_LIGHT_AFFECT = 0.4;
	vec3 n = mix(texture(asphalt_normal, UV).rgb, texture(concrete_normal, cuv).rgb, side);
	NORMAL_MAP = n;
	NORMAL_MAP_DEPTH = mix(1.0, 0.5, max(m.g, m.b));
}
