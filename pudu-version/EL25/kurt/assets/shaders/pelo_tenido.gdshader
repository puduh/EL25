// pelo_tenido.gdshader — (mixto-kurt) El pelo (y las cejas) de un personaje de Kurt, de otro color.
// Usa solo el brillo de la textura (los mechones) y lo pinta del color elegido. Recorte por transparencia, como StreetLook.
shader_type spatial;
render_mode cull_disabled;

uniform sampler2D textura : source_color, filter_linear_mipmap, repeat_enable;
uniform vec3 color_nuevo = vec3(0.25, 0.15, 0.08);  // sRGB
uniform float brillo_medio = 0.05;  // brillo promedio (sRGB) de la textura original
uniform float oscurecer = 1.0;  // las cejas un poco más oscuras que el pelo
uniform float rugosidad = 0.6;

void fragment() {
	vec4 t = texture(textura, UV);
	float l = dot(pow(t.rgb, vec3(1.0 / 2.2)), vec3(0.2126, 0.7152, 0.0722));
	float k = clamp(pow((l + 0.02) / (brillo_medio + 0.02), 0.6), 0.45, 1.5);
	ALBEDO = pow(clamp(color_nuevo * k * oscurecer, 0.0, 1.0), vec3(2.2));
	ALPHA = t.a;
	ALPHA_SCISSOR_THRESHOLD = 0.35;
	ROUGHNESS = rugosidad;
}
