shader_type spatial;
render_mode specular_schlick_ggx, depth_draw_always, cull_disabled;
#include "common.gdshaderinc"
global uniform vec3 wind; global uniform float rain;
instance uniform float nivel = 0.; uniform float alcance = 90.;
uniform sampler2D alt : filter_linear, repeat_disable; uniform sampler2D longe : filter_linear, repeat_disable; uniform sampler2D nivel_ : filter_linear, repeat_disable; uniform sampler2D nivel_longe : filter_nearest, repeat_disable; uniform sampler2D correnteza : filter_linear, repeat_disable;
uniform sampler2D onda_n : filter_linear_mipmap_anisotropic; uniform sampler2D espuma : filter_linear_mipmap_anisotropic;
uniform sampler2D tela : hint_screen_texture, filter_linear_mipmap, repeat_disable; uniform sampler2D prof : hint_depth_texture, filter_nearest, repeat_disable;
uniform vec3 raso : source_color; uniform vec3 fundo : source_color; uniform vec3 absorve; uniform float onda = .05; uniform bool mar = false; uniform int reflexo = 1; uniform float tempo = 0.;
varying vec3 wp; varying float seco; varying float amp;
float altura(vec2 p) { return max(abs(p.x), abs(p.y)) <= 2048.01 ? textureLod(alt, ((p + 2048.) * .5 + .5) / 2049., 0.).r : textureLod(longe, ((p + 8192.) / 16. + .5) / 1025., 0.).r; }
float lamina(vec2 p, out float fora) { fora = 0.; if (max(abs(p.x), abs(p.y)) <= 2048.01) return textureLod(nivel_, ((p + 2048.) * .25 + .5) / 1025., 0.).r;
	float l = textureLod(nivel_longe, (floor((p + 8192.) / 16. + .5) + .5) / 1025., 0.).r; if (l < -900.) { fora = 1.; return altura(p) - 3.; } return l; }
// ondas do mar: quatro trens; devolve altura e inclinação
vec3 vagas(vec2 p, float t) {
	vec3 s = vec3(0.); vec2 d = normalize(wind.xy + vec2(.001));
	for (int i = 0; i < 4; i++) { float f = float(i); float a = (f - 1.5) * .55; vec2 q = mat2(vec2(cos(a), sin(a)), vec2(-sin(a), cos(a))) * d; float k = 6.2831853 / (46. / (1. + f * 1.15)); float w = sqrt(9.81 * k); float A = .5 / (1. + f * .9); float h = dot(q, p) * k - w * t + f * 1.7; s += vec3(sin(h) * A, q * cos(h) * A * k); }
	return s;
}
void vertex() {
	vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.)).xyz; float cel = 2. * exp2(nivel); vec3 cam = MAIN_CAM_INV_VIEW_MATRIX[3].xyz; float fo; float y = lamina(w.xz, fo);
	float d = distance(vec3(w.x, y, w.z), cam); float r = alcance * exp2(nivel); float k = nivel > 7.5 ? 0. : clamp((d - r * .72) / (r * .24), 0., 1.);
	if (k > 0.) { vec2 g = (w.xz + 8192.) / cel; w.xz -= fract(g * .5) * 2. * cel * k; y = lamina(w.xz, fo); }
	float pr = y - altura(w.xz); amp = mar && y < .6 ? onda * smoothstep(.2, 7., pr) * smoothstep(900., 250., d) : 0.; if (amp > 0.) y += vagas(w.xz, tempo).x * amp;
	seco = fo; w.y = y - UV.y * .4 * cel * step(.5, nivel); wp = w; VERTEX = vec3((w.x - MODEL_MATRIX[3].x) / MODEL_MATRIX[0].x, w.y, (w.z - MODEL_MATRIX[3].z) / MODEL_MATRIX[2].z); NORMAL = vec3(0, 1, 0);
}
vec3 vista(vec2 uv, float z, mat4 ip) { vec4 q = ip * vec4(uv * 2. - 1., z, 1.); return q.xyz / q.w; }
vec2 nm(vec2 u) { return texture(onda_n, u).rg * 2. - 1.; }
void fragment() {
	bool dentro = max(abs(wp.x), abs(wp.z)) < 2047.5; float dist = length(VERTEX); vec4 f = dentro ? texture(correnteza, ((wp.xz + 2048.) * .25 + .5) / 1025.) : vec4(.5, .5, 0., 1.);
	if (f.a < .5 || (!dentro && seco > .5)) discard;
	vec2 fl = (f.rg * 2. - 1.); float rap = f.b; float vel = length(fl) * (.35 + .65 * rap); fl *= .35 + .65 * rap; vec2 vd = normalize(wind.xy + .001) * .5;
	float chao = altura(wp.xz); float pr = wp.y - chao;
	// ondulação: vento na superfície parada; corrente em duas fases nos rios
	float t = tempo; vec2 n = nm(wp.xz * .055 + vd * t * .035) * .5 + nm(vec2(-wp.z, wp.x) * .13 + vd.yx * t * .05) * .35 + nm(wp.xz * .021 - vd * t * .012) * .45;
	n *= mix(.55, 1.25, clamp(wind.z, 0., 1.)) * mix(1., 1.6, float(mar)); 
	if (vel > .03) { float p0 = fract(t * .28), p1 = fract(t * .28 + .5); vec2 a = nm(wp.xz * .19 - fl * p0 * .9) + nm(wp.xz * .53 - fl * p0 * 1.9) * .6; vec2 b = nm(wp.xz * .19 + .37 - fl * p1 * .9) + nm(wp.xz * .53 + .37 - fl * p1 * 1.9) * .6; n = mix(n, mix(a, b, abs(p0 * 2. - 1.)) * (.7 + rap * 1.9), smoothstep(.03, .3, vel)); }
	if (rain > .01 && dist < 60.) { for (int i = 0; i < 2; i++) { vec2 g = wp.xz * (1.4 + float(i) * .9) + float(i) * 13.7; vec2 c = floor(g); float h = hash12(c); float ph = fract(t * (1.1 + h) + h * 9.); vec2 q = fract(g) - .3 - .4 * vec2(h, hash12(c + 5.)); float r = length(q); float o = sin((r - ph * .5) * 60.) * smoothstep(.09, .0, abs(r - ph * .5)) * (1. - ph); n += q / max(r, .01) * o * rain * 1.6 * step(h, .3 + rain * .7) * smoothstep(60., 20., dist); } }
	vec3 wn = vec3(n.x * .16, 1., n.y * .16); if (amp > 0.) { vec3 v = vagas(wp.xz, t); wn.xz += -v.yz * amp; } wn.xz *= mix(1., .28, smoothstep(60., 900., dist)); wn = normalize(wn);
	vec3 N = normalize((VIEW_MATRIX * vec4(wn, 0.)).xyz); vec3 V = VIEW; if (dot(N, V) < .02) N = normalize(N + V * (.03 - dot(N, V)));
	NORMAL = N; float fr = .02 + .98 * pow(1. - clamp(dot(N, V), 0., 1.), 5.);
	// refração: o fundo aparece deslocado e perde cor com a profundidade
	vec2 sv = SCREEN_UV; float z0 = -vista(sv, textureLod(prof, sv, 0.).r, INV_PROJECTION_MATRIX).z; float gro = max(z0 + VERTEX.z, 0.); vec2 of = (N.xy - normalize((VIEW_MATRIX * vec4(0, 1, 0, 0)).xyz).xy) * .22 * clamp(gro * .4, 0., 1.) / max(1., dist * .12);
	float z1 = -vista(sv + of, textureLod(prof, sv + of, 0.).r, INV_PROJECTION_MATRIX).z; if (z1 < -VERTEX.z) { of = vec2(0.); z1 = z0; } gro = max(z1 + VERTEX.z, 0.) * dist / max(-VERTEX.z, .01);
	float caminho = dentro ? min(gro, max(pr, 0.) * 6. + .4) : gro; vec3 tr = exp(-absorve * caminho); vec3 bg = textureLod(tela, sv + of, 0.).rgb;
	vec3 esp = mix(raso, fundo, 1. - exp(-caminho * .22)); float turvo = 1. - exp(-caminho * (absorve.y + absorve.z) * .5);
	// reflexo do que está na tela
	vec4 hit = vec4(0.);
	if (reflexo > 0 && dist < 900.) {
		vec3 R = reflect(-V, N); float st = max(.25, dist * .022) * (reflexo > 1 ? .7 : 1.); vec3 p = VERTEX + N * .02; float j = ign(FRAGCOORD.xy); int M = reflexo > 1 ? 40 : 22; p += R * st * j;
		for (int i = 0; i < M; i++) {
			p += R * st; st *= reflexo > 1 ? 1.12 : 1.2; if (p.z > -.1) break; vec4 c = PROJECTION_MATRIX * vec4(p, 1.); vec2 u = c.xy / c.w * .5 + .5; if (u.x < 0. || u.x > 1. || u.y < 0. || u.y > 1.) break;
			float dz = textureLod(prof, u, 0.).r; if (dz <= 0.) continue; float z = vista(u, dz, INV_PROJECTION_MATRIX).z; float g = z - p.z;
			if (g > 0. && g < st * 1.6 + 1.) { vec2 e = smoothstep(vec2(0.), vec2(.08), u) * smoothstep(vec2(0.), vec2(.08), 1. - u); hit = vec4(textureLod(tela, u, 1.).rgb, e.x * e.y); break; }
		}
	}
	// espuma: margem, corredeira, crista e arrebentação
	float e1 = texture(espuma, wp.xz * .11 - fl * fract(t * .28) * .5 + vd * t * .02).r; float e2 = texture(espuma, wp.xz * .37 + vd * t * .03).r; float ruido = texture(espuma, wp.xz * .02).b; float es = 0.;
	es += smoothstep(.22, .0, pr) * .30 * smoothstep(.35, .7, e2 + .15) * (mar ? 1. : .5);
	if (rap > .02) { float th = mix(.98, .56, rap); float m = e1 * .5 + e2 * .3 + (ruido - .57) * .25 + (.5 + .5 * n.x) * .2; es += smoothstep(th, th + .17, m) * smoothstep(.02, .2, rap) * .92; }
	if (mar && wp.y < 3.) { float pf = max(pr, 0.); float fase = pf * 1.9 - t * .75 + ruido * 5.; float cr = pow(.5 + .5 * sin(fase), 6.) * smoothstep(3.2, .5, pf) * smoothstep(.0, .12, pf); float ras = smoothstep(.55, .0, pf - .20 - .22 * sin(t * .75 - ruido * 5.)); es += cr * smoothstep(.12, .75, e1 + e2 * .4) * 1.1 + ras * smoothstep(.18, .7, e2 + .12) * .8; float cz = vagas(wp.xz, t).x; es += smoothstep(.55, 1.0, cz * amp * 1.5) * smoothstep(.45, .8, e1) * .7; }
	es = clamp(es, 0., 1.) * smoothstep(1500., 200., dist);
	float bei = smoothstep(.0, .10, max(gro, 0.)); // some rente à margem
	ALBEDO = mix(esp * turvo * (1. - fr), vec3(.86, .89, .90), es); EMISSION = mix(bg * tr * (1. - fr), vec3(0.), es) + hit.rgb * hit.a * fr * (1. - es); SPECULAR = .36 * (1. - hit.a) * (1. - es * .8) ; ROUGHNESS = mix(mix(.045, .22, smoothstep(80., 1500., dist)), .8, es);
	EMISSION = mix(bg, EMISSION, bei); ALBEDO *= bei; SPECULAR *= bei;
	if (!FRONT_FACING) { ALBEDO = esp * .5; EMISSION = bg * .5; SPECULAR = 0.; }
}
