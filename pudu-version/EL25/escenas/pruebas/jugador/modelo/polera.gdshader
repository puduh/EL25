// polera.gdshader — Pinta la polera y las zapatillas encima del cuerpo (va como "material_overlay").
// Pinta cada vértice según los huesos que lo mueven: si lo mueven sobre todo los huesos de la polera
// (espalda, clavículas, brazos), va del color de la polera; si son los del pie, de las zapatillas.
// Así la polera sigue al cuerpo en todas las animaciones. Los índices los pone modelo_persona.gd.
shader_type spatial;

uniform vec4 color_polera : source_color = vec4(0.1, 0.3, 0.9, 1.0);
uniform vec4 color_zapatillas : source_color = vec4(0.08, 0.08, 0.08, 1.0);
uniform bool con_polera = true;
// Índices de huesos (de la "skin" de la malla). -1 = vacío.
uniform int huesos_polera[8];
uniform int huesos_zapatillas[4];

varying float peso_polera;
varying float peso_zapatillas;

void vertex() {
	peso_polera = 0.0;
	peso_zapatillas = 0.0;
	for (int i = 0; i < 4; i++) {
		int hueso = int(BONE_INDICES[i]);
		for (int j = 0; j < 8; j++) {
			if (hueso == huesos_polera[j]) { peso_polera += BONE_WEIGHTS[i]; }
		}
		for (int j = 0; j < 4; j++) {
			if (hueso == huesos_zapatillas[j]) { peso_zapatillas += BONE_WEIGHTS[i]; }
		}
	}
}

void fragment() {
	bool polera = con_polera && peso_polera > 0.5;
	bool zapatilla = peso_zapatillas > 0.5;
	if (!polera && !zapatilla) {
		discard;
	}
	ALBEDO = zapatilla ? color_zapatillas.rgb : color_polera.rgb;
	ROUGHNESS = 0.85;
}
