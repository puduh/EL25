// EL 25 — Muro de revoque pintado: color propio sobre escaneo PBR + suciedad (abajo y chorreado desde arriba).
shader_type spatial;

uniform sampler2D plaster_albedo : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D plaster_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D plaster_orm : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec3 paint_color : source_color = vec3(0.30, 0.55, 0.52);
uniform vec3 paint_color_b : source_color = vec3(0.80, 0.62, 0.28);
uniform float split_x = 0.0;  // de este X hacia la derecha cambia el color del muro
uniform float wall_height = 3.2;
uniform float uv_scale = 1.0;
varying vec3 wpos;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 uv = UV * uv_scale;
	vec3 c = texture(plaster_albedo, uv).rgb;
	vec3 orm = texture(plaster_orm, uv).rgb;
	float lum = dot(c, vec3(0.3333));
	vec3 base = (wpos.x > split_x ? paint_color_b : paint_color) * (0.55 + 0.9 * lum);
	float ground = 1.0 - smoothstep(0.0, 0.9, wpos.y);  // salpicado del suelo
	float streak = smoothstep(0.55, 0.9, textureLod(plaster_albedo, vec2(wpos.x * 0.35, 0.1), 6.0).r)
		* smoothstep(wall_height * 0.35, wall_height, wpos.y);  // chorreado bajo el remate
	vec3 dirt = vec3(0.17, 0.15, 0.13);
	vec3 col = mix(base, dirt, clamp(ground * 0.55 + streak * 0.45, 0.0, 0.8));
	ALBEDO = col;
	ROUGHNESS = clamp(orm.g + 0.1, 0.0, 1.0);
	AO = orm.r;
	NORMAL_MAP = texture(plaster_normal, uv).rgb;
}
