// anillo_carga.gdshader — Barra circular en el piso: se llena en sentido horario según "progreso" (0 a 1).
// Va sobre un plano horizontal (PlaneMesh). Sin luz y con color propio (se ve igual sobre piso claro u oscuro); late para brillar.
shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled;

uniform vec4 color : source_color = vec4(1.0, 0.5, 0.1, 1.0);
uniform float progreso : hint_range(0.0, 1.0) = 0.0;
// Grosor del anillo (en el plano de 0 a 0.5 desde el centro).
uniform float radio_interior = 0.36;
uniform float radio_exterior = 0.48;
// Brillo de la parte llena (más de 1 = más claro) y opacidad de la parte vacía (la pista).
uniform float brillo = 1.15;
uniform float opacidad_pista = 0.3;

void fragment() {
	vec2 p = UV - vec2(0.5);
	float r = length(p);
	float borde = 0.008;
	float anillo = smoothstep(radio_interior - borde, radio_interior, r) * (1.0 - smoothstep(radio_exterior, radio_exterior + borde, r));
	// Ángulo de 0 a 1 empezando "arriba" del plano y girando como el reloj.
	float angulo = fract(atan(p.x, -p.y) / TAU + 1.0);
	float lleno = step(angulo, progreso);
	// Late más rápido y fuerte cuando la carga está completa.
	float latido = progreso >= 0.999 ? 0.6 + 0.4 * sin(TIME * 22.0) : 0.85 + 0.15 * sin(TIME * 9.0);
	ALBEDO = color.rgb * mix(0.55, brillo * (0.8 + 0.35 * latido), lleno);
	ALPHA = anillo * mix(opacidad_pista, 1.0, lleno);
}
