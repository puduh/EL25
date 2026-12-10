// EL 25 — El mar de la bahía de Valparaíso (cancha "La joya del Pacífico").
// v2: olas de verdad con dos mapas de normales que se desplazan (ruido generado en Godot, sin archivos),
// más fuertes cerca y más calmas lejos; reflejo del cielo por el ángulo de mirada (Fresnel); el CAMINO DE LUZ
// del sol poniente sobre el agua (brillo hacia sun_dir), y el agua lejana tomando el color del horizonte.
shader_type spatial;

uniform sampler2D wave_a : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D wave_b : hint_normal, filter_linear_mipmap, repeat_enable;
uniform vec3 deep_color : source_color = vec3(0.03, 0.14, 0.24);
uniform vec3 horizon_color : source_color = vec3(0.72, 0.48, 0.42);
uniform vec3 sun_color : source_color = vec3(1.0, 0.62, 0.3);
uniform vec3 sun_dir = vec3(0.94, 0.008, -0.342);   // hacia el sol (mundo); lo pone StreetLook

varying vec3 wpos;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float dist = length(wpos - CAMERA_POSITION_WORLD);
	vec2 uv1 = wpos.xz * 0.045 + TIME * vec2(0.012, 0.007);
	vec2 uv2 = wpos.xz * 0.013 - TIME * vec2(0.005, 0.009);
	vec3 na = texture(wave_a, uv1).rgb * 2.0 - 1.0;
	vec3 nb = texture(wave_b, uv2).rgb * 2.0 - 1.0;
	float k = mix(1.0, 0.3, smoothstep(40.0, 600.0, dist));       // lejos, el mar se ve más liso
	vec3 n_world = normalize(vec3((na.x + nb.x * 1.4) * k, 1.0, (na.y + nb.y * 1.4) * k));
	NORMAL = normalize((VIEW_MATRIX * vec4(n_world, 0.0)).xyz);
	vec3 v_world = normalize(CAMERA_POSITION_WORLD - wpos);
	float fres = pow(1.0 - clamp(dot(n_world, v_world), 0.0, 1.0), 4.0);
	vec3 r = reflect(-v_world, n_world);
	float s = max(dot(r, normalize(sun_dir)), 0.0);
	float glint = pow(s, 180.0) * 5.0 + pow(s, 18.0) * 0.35;        // destellos + el camino de luz
	float far = smoothstep(250.0, 1600.0, dist);
	vec3 col = mix(deep_color, horizon_color * 0.55, fres * 0.7);
	col = mix(col, horizon_color * 0.8, far * 0.55);
	ALBEDO = col;
	EMISSION = sun_color * glint;
	ROUGHNESS = 0.06;
	SPECULAR = 0.5;
	METALLIC = 0.0;
}
