shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
#include "common.gdshaderinc"
global uniform float wetness;
instance uniform float nivel = 0.; uniform float alcance = 150.; uniform bool rico = true;
uniform sampler2D alt : filter_linear, repeat_disable; uniform sampler2D longe : filter_linear, repeat_disable; 
uniform sampler2D normal : filter_linear_mipmap_anisotropic, repeat_disable; uniform sampler2D chao_a : filter_linear_mipmap, repeat_disable; uniform sampler2D chao_b : filter_linear_mipmap, repeat_disable;
uniform sampler2D relva_a : source_color, filter_linear_mipmap_anisotropic; uniform sampler2D relva_n : filter_linear_mipmap_anisotropic; uniform sampler2D folhico_a : source_color, filter_linear_mipmap_anisotropic; uniform sampler2D folhico_n : filter_linear_mipmap_anisotropic;
uniform sampler2D terra_a : source_color, filter_linear_mipmap_anisotropic; uniform sampler2D terra_n : filter_linear_mipmap_anisotropic; uniform sampler2D areia_a : source_color, filter_linear_mipmap_anisotropic; uniform sampler2D areia_n : filter_linear_mipmap_anisotropic;
uniform sampler2D rocha_a : source_color, filter_linear_mipmap_anisotropic; uniform sampler2D rocha_n : filter_linear_mipmap_anisotropic; uniform sampler2D cascalho_a : source_color, filter_linear_mipmap_anisotropic; uniform sampler2D cascalho_n : filter_linear_mipmap_anisotropic;
uniform vec3 c_relva_a : source_color; uniform vec3 c_relva_b : source_color; uniform vec3 c_folhico : source_color; uniform vec3 c_terra; uniform vec3 c_areia; uniform vec3 c_rocha; uniform vec3 c_mata : source_color;
varying vec3 wp;
#include "relva_cor.gdshaderinc"
float altura(vec2 p) { return max(abs(p.x), abs(p.y)) <= 2048.01 ? textureLod(alt, ((p + 2048.) * .5 + .5) / 2049., 0.).r : textureLod(longe, ((p + 8192.) / 16. + .5) / 1025., 0.).r; }
void vertex() {
	vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.)).xyz; float cel = 2. * exp2(nivel); vec3 cam = MAIN_CAM_INV_VIEW_MATRIX[3].xyz;
	float y = altura(w.xz); float d = distance(vec3(w.x, y, w.z), cam); float r = alcance * exp2(nivel); float k = nivel > 7.5 ? 0. : clamp((d - r * .72) / (r * .24), 0., 1.);
	if (k > 0. && !(nivel > 2.5 && nivel < 3.5 && false)) { vec2 g = (w.xz + 8192.) / cel; w.xz -= fract(g * .5) * 2. * cel * k; y = altura(w.xz); }
	w.y = y - UV.y * (cel * .9 + 1.); VERTEX = vec3((w.x - MODEL_MATRIX[3].x) / MODEL_MATRIX[0].x, w.y, (w.z - MODEL_MATRIX[3].z) / MODEL_MATRIX[2].z); wp = w; NORMAL = vec3(0, 1, 0);
}
void camada(sampler2D a, sampler2D n, vec2 p, float e, float dist, out vec4 ca, out vec4 cn) {
	float k = smoothstep(9., 46., dist); vec2 q = mat2(vec2(.81, .59), vec2(-.59, .81)) * p; vec4 a1, n1;
	if (rico && dist < 60.) { // duas amostras deslocadas por região: o desenho não se repete em fileiras
		float v = vnoise(p * .33) * 7.; float i = floor(v), f = fract(v); vec2 oa = sin(vec2(3., 7.) * i), ob = sin(vec2(3., 7.) * (i + 1.)); vec2 u = p / e; vec2 dx = dFdx(u), dy = dFdy(u);
		vec4 x = textureGrad(a, u + oa, dx, dy), y = textureGrad(a, u + ob, dx, dy); float w = smoothstep(.25, .75, f + (y.a - x.a) * .35); a1 = mix(x, y, w); n1 = mix(textureGrad(n, u + oa, dx, dy), textureGrad(n, u + ob, dx, dy), w);
	} else { a1 = texture(a, p / e); n1 = texture(n, p / e); }
	vec4 a2 = texture(a, q / (e * 4.7)), n2 = texture(n, q / (e * 4.7)); n2.rg = (mat2(vec2(.81, -.59), vec2(.59, .81)) * (n2.rg * 2. - 1.)) * .5 + .5;
	float m = mix(.28, .72, k); ca = mix(a1, a2, m); ca.a = mix(a1.a, a2.a, m * .6); cn = mix(n1, n2, m);
}
void soma(inout vec4 A, inout vec4 M, inout float top, float w, vec4 a, vec4 n) {
	// mistura pela altura do material: a pedra fura a areia, a folha cobre a terra
	float h = w + (a.a - .5) * .55 * min(w * 4., 1.); float b = smoothstep(-.16, .16, h - top) * step(.004, w); A = mix(A, a, b); M = mix(M, n, b); top = mix(top, max(h, top), b);
}
void fragment() {
	float dist = length(VERTEX); float lim = max(abs(wp.x), abs(wp.z)); bool dentro = lim < 2047.; vec2 uv = ((wp.xz + 2048.) * .5 + .5) / 2048.;
	vec3 n; float oc = 1., neve = 0.; vec4 A, B; float mac = fbm2(wp.xz * .013); float mid = fbm2(wp.xz * .21);
	if (dentro) { vec4 t = texture(normal, uv); n.xz = t.rg * 2. - 1.; oc = t.b; neve = t.a; A = texture(chao_a, uv); B = texture(chao_b, uv); }
	else { float e = 16.; n.x = altura(wp.xz - vec2(e, 0)) - altura(wp.xz + vec2(e, 0)); n.z = altura(wp.xz - vec2(0, e)) - altura(wp.xz + vec2(0, e)); n.xz /= sqrt(dot(n.xz, n.xz) + 4. * e * e);
		float s = 1. - sqrt(max(0., 1. - dot(n.xz, n.xz))); float mt = smoothstep(.42, .56, fbm2(wp.xz * .0021 + 4.)) * smoothstep(.4, .22, s) * smoothstep(1.5, 5., wp.y); A = vec4(mt * .7, 1. - mt * .8, .2, smoothstep(2.4, .6, wp.y)); B = vec4(0., smoothstep(.22, .36, s), mt, 0.); neve = smoothstep(380., 470., wp.y + mac * 60.) * smoothstep(.40, .22, s); }
	n.y = sqrt(max(.03, 1. - dot(n.xz, n.xz)));
	vec2 p = wp.xz; vec4 a, m; vec4 C, M; float top;
	camada(terra_a, terra_n, p, 2.6, dist, C, M); C.rgb *= c_terra * mix(.80, 1.18, mac); top = .24 + (C.a - .5) * .2 + A.b * .22;
	if (A.g > .01) { camada(relva_a, relva_n, p, 2.2, dist, a, m); vec3 g = cor_relva(p, mac, mid); a.rgb = mix(g * (.24 + 1.05 * luma(a.rgb) / .38), a.rgb * luma(g) / .30 * vec3(1.02, .97, .92), .42) * mix(.60, .92, smoothstep(16., 100., dist)); soma(C, M, top, A.g * .86 + (mid - .5) * .30, a, m); }
	if (A.r > .01) { camada(folhico_a, folhico_n, p, 2.4, dist, a, m); a.rgb *= c_folhico * mix(.75, 1.15, mid); soma(C, M, top, A.r * .95 + (mid - .5) * .25, a, m); }
	if (A.a > .01) { camada(areia_a, areia_n, p, 2.0, dist, a, m); a.rgb *= c_areia; float rp = sin(dot(p, vec2(.8, .6)) * 5.2 + fbm2(p * .35) * 9.) * .5 + .5; m.rg += vec2(.8, .6) * (rp - .5) * .16 * smoothstep(40., 6., dist); a.rgb *= mix(.93, 1.05, rp); soma(C, M, top, A.a * 1.1 + (mid - .5) * .25, a, m); }
	if (B.r > .01) { camada(terra_a, terra_n, p * 1.35, 2.6, dist, a, m); a.rgb = mix(a.rgb, vec3(luma(a.rgb)) * vec3(1.06, 1., .90), .42) * c_terra * mix(vec3(1.30, 1.26, 1.18), vec3(1.78, 1.70, 1.56), smoothstep(.45, .95, B.r)) * mix(.88, 1.12, mid);
		float br = smoothstep(.30, .72, vnoise(p * .37) * .6 + vnoise(p * 1.9) * .4) * smoothstep(.25, .8, B.r); if (br > .02) { vec4 g, q; camada(cascalho_a, cascalho_n, p * 1.7, 2.8, dist, g, q); g.rgb *= c_terra * vec3(1.42, 1.36, 1.24); float k = smoothstep(.42, .62, br * .62 + (g.a - a.a) * .9 + .12); a = mix(a, g, k); m = mix(m, q, k); }      // terra batida com brita solta
		a.a = a.a * .5 + .35; soma(C, M, top, B.r * 1.35, a, m); }
	float leito = dentro ? smoothstep(.55, .95, B.a) * (1. - A.a) * (1. - A.g) : 0.;
	if (leito > .02) { camada(cascalho_a, cascalho_n, p, 2.8, dist, a, m); a.rgb *= c_rocha * .95; soma(C, M, top, leito * .8 + (mid - .5) * .4, a, m); }
	vec3 nn = vec3((M.r * 2. - 1.), 0., -(M.g * 2. - 1.));
	if (B.g > .01) {
		vec3 b = pow(abs(n), vec3(4.)); b /= b.x + b.y + b.z; vec3 q = wp * .135; vec4 ra = texture(rocha_a, q.zy * vec2(1, -1)) * b.x + texture(rocha_a, q.xz) * b.y + texture(rocha_a, q.xy * vec2(1, -1)) * b.z; vec4 rn = texture(rocha_n, q.zy * vec2(1, -1)) * b.x + texture(rocha_n, q.xz) * b.y + texture(rocha_n, q.xy * vec2(1, -1)) * b.z;
		vec4 rb = texture(rocha_a, q.zy * vec2(.23, -.23)) * b.x + texture(rocha_a, q.xz * .23) * b.y + texture(rocha_a, q.xy * vec2(.23, -.23)) * b.z; ra = mix(ra, rb, .45);
		float kd = smoothstep(18., 3., dist); if (kd > .01) { vec3 s = q * 4.6; vec4 rc = texture(rocha_a, s.zy * vec2(1, -1)) * b.x + texture(rocha_a, s.xz) * b.y + texture(rocha_a, s.xy * vec2(1, -1)) * b.z; ra.rgb *= mix(vec3(1.), rc.rgb / .268, kd * .62); vec4 rd = texture(rocha_n, s.zy * vec2(1, -1)) * b.x + texture(rocha_n, s.xz) * b.y + texture(rocha_n, s.xy * vec2(1, -1)) * b.z; rn.rg += (rd.rg - .5) * kd * .85; rn.a *= mix(1., rd.a, kd * .7); }      // de perto a pedra mostra o grão
		 ra.rgb *= c_rocha * mix(.62, 1.12, mac) * mix(.85, 1.1, vnoise(vec2(wp.y * .5, mac * 8.)));
		float h = B.g * 1.25 + (mid - .5) * .45 + (ra.a - .5) * .5; float k = smoothstep(-.14, .14, h - max(top, .30)); C = mix(C, ra, k); M = mix(M, rn, k); vec3 rt = vec3(0., rn.g * 2. - 1., rn.r * 2. - 1.) * b.x + vec3(rn.r * 2. - 1., 0., rn.g * 2. - 1.) * b.y + vec3(rn.r * 2. - 1., rn.g * 2. - 1., 0.) * b.z; nn = mix(nn, rt * 1.25, k);
	}
	// sombra da mata sobre o chão e copa vista de muito longe
	float copa = dentro ? 0. : B.b; vec3 cop = c_mata * (.55 + 1.1 * vnoise(p * .11)) * mix(.8, 1.2, mac); C.rgb = mix(C.rgb * mix(1., .90, B.b), cop, copa * .92); if (copa > 0.) nn += vec3(vnoise(p * .09) - .5, 0., vnoise(p * .09 + 7.) - .5) * 2.2 * copa;
	C.rgb = mix(C.rgb, vec3(.80, .84, .90), smoothstep(.35, .65, neve + (mid - .5) * .5));
	float um = dentro ? smoothstep(.62, 1., B.a) * .55 : 0.; float mol = clamp(max(wetness, um), 0., 1.); float poca = smoothstep(.62, .78, vnoise(p * .33) * .6 + (1. - C.a) * .45) * smoothstep(.985, .998, n.y) * wetness * (1. - A.g * .7);
	nn *= mix(1., .12, smoothstep(90., 420., dist)) * (1. - poca * .9); vec3 w = normalize(n + vec3(nn.x, nn.y, nn.z) * .95);
	NORMAL = normalize((VIEW_MATRIX * vec4(w, 0.)).xyz); ALBEDO = C.rgb * mix(1., .56, mol) * mix(.62, 1.04, oc) * mix(1., .6, poca);
	ROUGHNESS = mix(mix(clamp(M.b, .62, 1.), .60, max(wetness, um * .6) * .8), .05, poca); SPECULAR = mix(mix(.20, .36, mol), .5, poca) * mix(.6, 1., M.a); AO = mix(1., M.a, .55 * smoothstep(60., 10., dist)) * oc; AO_LIGHT_AFFECT = .15;
}
