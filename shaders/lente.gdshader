shader_type canvas_item;
// Luneta e binóculo: borda preta, sombra que acompanha o olho, retículo e visão noturna.
uniform sampler2D tela : hint_screen_texture, filter_linear_mipmap, repeat_disable;
uniform int modo = 0;            // 0 luneta, 1 binóculo
uniform int reticulo = 0;        // 0 duplex, 1 ponto e círculo, 2 graduado, 3 noturno
uniform vec2 desloca = vec2(0.); uniform float razao = 1.777; uniform float noite = 0.; uniform float tempo = 0.; uniform float abre = 1.; uniform float mil = .02;
float ln(float d, float w) { return 1. - smoothstep(w, w + .0016, abs(d)); }
float h(vec2 p) { return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453); }
void fragment() {
	vec2 p = (UV - .5) * vec2(razao, 1.) * 2.; vec3 c; float a = 1.;
	float r, borda;
	if (modo == 0) { r = length(p); borda = .915 * abre; }
	else { float s = .50; vec2 q = vec2(abs(p.x) - s, p.y); r = length(q); borda = .90 * abre; float k = .10; }
	vec2 som = p + desloca; float rs = modo == 0 ? length(som) : length(vec2(abs(som.x) - .50, som.y));
	if (modo == 1) { float d = min(length(p - vec2(.5, 0.)), length(p + vec2(.5, 0.))); r = d; }
	float dentro = smoothstep(borda, borda - .012, r);
	vec2 puv = SCREEN_UV; float br = smoothstep(.55, .92, r / borda);
	c = textureLod(tela, puv, 0.).rgb; vec2 fr = (SCREEN_UV - .5) * .006 * br; c.r = textureLod(tela, puv + fr, 0.).r; c.b = textureLod(tela, puv - fr, 0.).b;
	if (noite > .01) { float l = dot(c, vec3(.35, .55, .10)); l = 1. - exp(-l * 2.2); l += (h(floor(UV * vec2(razao, 1.) * 420.) + floor(tempo * 24.)) - .5) * .09; c = mix(c, mix(vec3(.01, .05, .02), vec3(.62, 1., .66), clamp(l, 0., 1.)), noite); }
	c *= mix(1., .32, smoothstep(.62, 1., r / borda)) * smoothstep(borda * 1.02, borda * .86, rs + .015);
	float m = 0.; vec3 cr = vec3(.01);
	if (modo == 0) {
		vec2 q = abs(p); float f = .0011;
		if (reticulo == 0) { m = max(ln(p.x, f), ln(p.y, f)); m = max(m, max(ln(p.y, .0070) * step(.34, q.x), ln(p.x, .0070) * step(.34, q.y))); }
		else if (reticulo == 1) { m = max(max(ln(p.y, .0060) * step(.30, q.x), ln(p.x, .0060) * step(.30, -(-p.y))), ln(length(p) - .125, .0022)); float pt = 1. - smoothstep(.0075, .0100, length(p)); m = max(m, pt); if (pt > .3) cr = vec3(1., .10, .04); }
		else {
			m = max(ln(p.x, f), ln(p.y, f)) * step(.010, length(p)); m = max(m, max(ln(p.y, .0060) * step(.62, q.x), ln(p.x, .0060) * step(.62, p.y)));
			for (int i = 1; i <= 8; i++) { float d = float(i) * mil; if (d > .60) break; float t = (i % 5 == 0) ? .030 : ((i % 2 == 0) ? .018 : .010); m = max(m, ln(p.y - d, .0010) * step(q.x, t)); m = max(m, ln(q.x - d, .0010) * step(q.y, t)); }
			float pt = 1. - smoothstep(.0035, .0052, length(p)); m = max(m, pt); if (reticulo == 3) cr = vec3(.9, .08, .04);
		}
	}
	c = mix(c, cr, clamp(m, 0., 1.) * dentro); COLOR = vec4(c * dentro, 1.);
}
