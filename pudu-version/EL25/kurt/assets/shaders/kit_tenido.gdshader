// kit_tenido.gdshader — (mixto-kurt) La camiseta y el short de un personaje de Kurt, con otro color.
// Cambia solo el color principal de cada parte (arriba de la textura: polera y gorro; abajo: short) y deja
// ribetes, números y estampados como vienen. Mantiene las sombras y arrugas de la textura.
// Los colores van en sRGB (como se ven); "*_nuevo" con alfa 0 = esa parte queda como viene.
shader_type spatial;
render_mode cull_disabled;

uniform sampler2D textura : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D textura_normal : hint_normal, filter_linear_mipmap, repeat_enable;
uniform bool con_normal = false;
uniform float fuerza_normal = 1.0;
uniform float rugosidad = 0.78;
uniform vec3 polera_original = vec3(1.0);
uniform vec4 polera_nueva = vec4(0.0);
uniform vec3 short_original = vec3(0.0);
uniform vec4 short_nuevo = vec4(0.0);

const vec3 LUMA = vec3(0.2126, 0.7152, 0.0722);

vec3 tenir(vec3 c, vec3 original, vec4 nuevo) {
	if (nuevo.a < 0.5) {
		return c;
	}
	float lc = dot(c, LUMA);
	float lo = dot(original, LUMA);
	// parecido al color principal: mismo tono (sin importar lo iluminado) y brillo no muy distinto
	float d = length(c / (lc + 0.06) - original / (lo + 0.06)) * 0.35 + abs(log((lc + 0.04) / (lo + 0.04))) * 0.45;
	float w = 1.0 - smoothstep(0.18, 0.32, d);
	float k = clamp((lc + 0.04) / (lo + 0.04), 0.3, 1.5);  // las sombras de la tela
	return mix(c, nuevo.rgb * k, w);
}

void fragment() {
	vec3 c = pow(texture(textura, UV).rgb, vec3(1.0 / 2.2));  // a sRGB, como se calcularon los colores
	c = UV.y < 0.5 ? tenir(c, polera_original, polera_nueva) : tenir(c, short_original, short_nuevo);
	ALBEDO = pow(clamp(c, 0.0, 1.0), vec3(2.2));
	ROUGHNESS = rugosidad;
	if (con_normal) {
		NORMAL_MAP = texture(textura_normal, UV).rgb;
		NORMAL_MAP_DEPTH = fuerza_normal;
	}
}
