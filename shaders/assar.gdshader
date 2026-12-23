shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;
// Desenha cor ou normal das árvores para o atlas distante.
uniform sampler2D tex : source_color, filter_linear_mipmap_anisotropic; uniform vec3 tint : source_color = vec3(1.); uniform bool folha = true; uniform int modo = 0; uniform vec2 uvs = vec2(1.);
varying vec3 vc; varying vec3 ln;
void vertex() { vc = COLOR.rgb; ln = NORMAL; }
void fragment() {
	vec4 t = texture(tex, UV * uvs); if (folha && t.a * smoothstep(.10, .38, abs(normalize(cross(dFdx(VERTEX), dFdy(VERTEX))).z)) < .42) discard;
	vec3 c = t.rgb * tint * (folha ? mix(.82, 1.16, vc.b) : 1.) * mix(folha ? .42 : .45, 1., vc.g);
	if (modo == 1) c = normalize(ln) * .5 + .5; if (modo == 2) c = vec3(folha ? 1. : 0., vc.g, 0.);
	ALBEDO = c;
}
