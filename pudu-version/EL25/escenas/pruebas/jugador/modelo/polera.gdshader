// polera.gdshader — Pinta el uniforme encima del cuerpo (va como "material_overlay"):
// camiseta con cuello y puños, short, medias con franja y zapatillas con suela.
// Las marcas de cada prenda las pone uniforme.gd en la malla (COLOR y CUSTOM0), así el uniforme sigue
// al cuerpo en todas las animaciones. Cada prenda se infla un poco hacia afuera para que parezca tela encima.
// Los colores los pone modelo_persona.gd (grupo Apariencia).
shader_type spatial;

uniform vec4 color_polera : source_color = vec4(0.1, 0.3, 0.9, 1.0);
uniform vec4 color_borde : source_color = vec4(0.95, 0.95, 0.95, 1.0);
uniform vec4 color_short : source_color = vec4(0.95, 0.95, 0.95, 1.0);
uniform vec4 color_medias : source_color = vec4(0.1, 0.3, 0.9, 1.0);
uniform vec4 color_zapatillas : source_color = vec4(0.08, 0.08, 0.08, 1.0);
uniform vec4 color_suela : source_color = vec4(0.92, 0.92, 0.9, 1.0);
uniform bool con_polera = true;
// Cuánto se infla cada prenda (en metros del modelo, antes de escalarlo).
uniform float inflar_polera = 0.018;
uniform float inflar_short = 0.03;
uniform float inflar_medias = 0.006;
uniform float inflar_zapatillas = 0.012;

varying vec4 prendas;  // camiseta, short, medias, zapatillas
varying vec2 extra;    // borde, suela

void vertex() {
	prendas = COLOR;
	extra = CUSTOM0.xy;
	vec4 inflar = vec4(con_polera ? inflar_polera : 0.0, inflar_short, inflar_medias, inflar_zapatillas) * COLOR;
	VERTEX += NORMAL * max(max(inflar.x, inflar.y), max(inflar.z, inflar.w));
}

void fragment() {
	vec4 p = prendas;
	if (!con_polera) {
		p.r = 0.0;
	}
	float mayor = max(max(p.r, p.g), max(p.b, p.a));
	if (mayor < 0.5) {
		discard;  // piel: se ve el cuerpo de abajo
	}
	vec3 color;
	float aspereza = 0.85;
	if (p.r >= 0.5) {
		color = extra.x > 0.5 ? color_borde.rgb : color_polera.rgb;
	} else if (mayor == p.g) {
		color = color_short.rgb;
	} else if (mayor == p.b) {
		color = extra.x > 0.5 ? color_borde.rgb : color_medias.rgb;
	} else {
		color = extra.y > 0.5 ? color_suela.rgb : color_zapatillas.rgb;
		aspereza = 0.6;
	}
	ALBEDO = color;
	ROUGHNESS = aspereza;
	SPECULAR = 0.3;
}
