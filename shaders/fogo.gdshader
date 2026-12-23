shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
// Chama feita de três línguas de ruído que sobem, sempre de frente para quem olha. "claro" acompanha a exposição da câmera para o fogo
// não virar uma bola branca de noite.
#include "common.gdshaderinc"
uniform float claro = 1.;
varying flat float fase;
void vertex() {
	vec3 o = MODEL_MATRIX[3].xyz; fase = hash12(o.xz * 3.1) * 40.; vec2 c = normalize(INV_VIEW_MATRIX[3].xz - o.xz + vec2(1e-4));
	vec3 w = o + vec3(c.y, 0., -c.x) * VERTEX.x * length(MODEL_MATRIX[0].xyz) + vec3(0., VERTEX.y * length(MODEL_MATRIX[1].xyz), 0.); VERTEX = (inverse(MODEL_MATRIX) * vec4(w, 1.)).xyz;
}
const vec3 LINGUA[5] = vec3[](vec3(-.40, .36, .17), vec3(.03, .62, .23), vec3(.42, .32, .16), vec3(-.17, .48, .16), vec3(.22, .44, .15));      // centro, altura, largura
void fragment() {
	float x = UV.x * 2. - 1., y = 1. - UV.y, t = TIME + fase, f = 0.;
	float onda = (vnoise(vec2(x * 2.4 + fase, y * 2.6 - t * 2.5)) - .5) * .62 * smoothstep(.02, .55, y) + (vnoise(vec2(x * 6.5 - fase, y * 5.5 - t * 4.6)) - .5) * .26 * smoothstep(.06, .5, y);
	for (int i = 0; i < 5; i++) {
		float k = float(i); float h = y / (LINGUA[i].y + .30 * vnoise(vec2(k * 3.7 + 9., t * 2.1 + k * 5.))); if (h >= 1.) continue;
		float cx = LINGUA[i].x * (1. - h * .45) + (vnoise(vec2(k * 7. + fase, t * 1.3)) - .5) * .40 * y; float la = LINGUA[i].z * sqrt(1. - h) * mix(.45, 1., smoothstep(0., .24, h));
		f = 1. - (1. - f) * (1. - smoothstep(0., 1., 1. - abs(x - cx + onda) / max(la, .001)) * (1. - h * h * .35) * .8);
	}
	f *= smoothstep(0., .07, y - .10 * x * x); vec3 c = mix(vec3(.80, .055, .004), vec3(1., .27, .022), smoothstep(.05, .45, f)); c = mix(c, vec3(1., .60, .17), smoothstep(.45, .95, f) * (1. - y * .65));
	ALBEDO = c * f * claro * 2.3;
}
