shader_type sky;
render_mode use_half_res_pass;
#include "common.gdshaderinc"
uniform sampler3D nuvem : filter_linear_mipmap, repeat_enable; uniform sampler2D lua : source_color, filter_linear_mipmap, repeat_disable;
uniform vec3 sol = vec3(0., 1., 0.); uniform vec3 lua_dir = vec3(0., -1., 0.); uniform float turvo = 1.; uniform float brilho = 14.; uniform float noite = 0.;
uniform float cobre = .4; uniform float grossa = 1.; uniform vec3 luz = vec3(1.); uniform vec3 ambiente = vec3(.4, .5, .65); uniform vec2 desloca = vec2(0.); uniform int passos = 24; uniform float cirro = .35; uniform float raio_luz = 0.; uniform vec3 chao = vec3(.12, .12, .08); uniform float cinza = 0.;
const float RT = 6371e3; const float RA = 6431e3; const vec3 BR = vec3(5.8e-6, 13.5e-6, 33.1e-6); const float BM = 4.0e-6; const vec3 BO = vec3(.65e-6, 1.88e-6, .085e-6);
vec2 esfera(vec3 o, vec3 d, float r) { float b = dot(o, d); float c = dot(o, o) - r * r; float h = b * b - c; if (h < 0.) return vec2(1e9, -1e9); h = sqrt(h); return vec2(-b - h, -b + h); }
vec3 dens3(float h) { return vec3(exp(-h / 8000.), exp(-h / 1200.), max(0., 1. - abs(h - 25000.) / 15000.)); }
vec3 ext(vec3 od) { return exp(-(BR * od.x + vec3(BM * turvo * 1.1) * od.y + BO * od.z)); }
vec3 ate_sol(vec3 p, vec3 s) { float t = esfera(p, s, RA).y; vec3 od = vec3(0.); float st = t / 5.; for (int i = 0; i < 5; i++) { float f = (float(i) + .5) / 5.; f = f * f; od += dens3(max(0., length(p + s * t * f) - RT)) * t * 2. * ((float(i) + .5) / 5.) / 5.; } return od; }
vec3 atmos(vec3 d, vec3 s) {
	vec3 o = vec3(0., RT + 200., 0.); float t = esfera(o, d, RA).y; vec2 g = esfera(o, d, RT); if (g.x > 0.) t = min(t, g.x); const int N = 10; vec3 od = vec3(0.), R = vec3(0.), M = vec3(0.); float pt = 0.;
	for (int i = 0; i < N; i++) { float f = (float(i) + 1.) / float(N); float nt = t * f * f; float dt = nt - pt; vec3 p = o + d * (pt + dt * .5); float h = max(0., length(p) - RT); vec3 q = dens3(h) * dt; od += q; float sombra = esfera(p, s, RT).x > 0. ? 0. : 1.; if (sombra > 0.) { vec3 a = ext(od + ate_sol(p, s)); R += a * q.x; M += a * q.y; } pt = nt; }
	float mu = dot(d, s); float pr = .0597 * (1. + mu * mu); float g_ = .78; float pm = .1194 * (1. - g_ * g_) * (1. + mu * mu) / ((2. + g_ * g_) * pow(1. + g_ * g_ - 2. * g_ * mu, 1.5));
	return (R * BR * (pr + .030) + M * BM * turvo * (pm + .035)) * brilho;
}
const float H0 = 1300.; const float H1 = 3700.;
float dens(vec3 p, float lod, bool fino) {
	float h = clamp((p.y - H0) / (H1 - H0), 0., 1.); vec3 q = p + vec3(desloca.x, 0., desloca.y); float w = textureLod(nuvem, vec3(q.x * .000034, .31, q.z * .000034), 0.).b * .72 + textureLod(nuvem, vec3(q.z * .000085, .77, q.x * .000085), 0.).b * .28;
	float c = smoothstep(.86 - cobre * .95, 1.12 - cobre * .80, w); if (c <= .001) return 0.; float alto = mix(.42, 1., c); float g = smoothstep(0., .10, h) * smoothstep(alto, alto * .35, h);
	vec3 v = q; if (fino) v += (textureLod(nuvem, q * .00058, lod).gag - vec3(.42, .5, .42)) * vec3(620., 300., 620.);      // torce o desenho para a nuvem não sair em gomos lisos
	float s = textureLod(nuvem, v * vec3(.00019, .00026, .00019), lod).r; float d = clamp((s * g - (1. - c * .92)) / max(c * .92, .01), 0., 1.) * (.4 + .6 * c);
	if (fino && d > 0.) { float e = textureLod(nuvem, q * .00112, lod).g * .66 + textureLod(nuvem, q.zxy * .0041, lod).g * .34; e = mix(e, 1. - e, clamp(h * 4., 0., 1.)); d = clamp((d - e * .30) / (1. - e * .30), 0., 1.); }
	return d * grossa;
}
float hg(float m, float g) { return (1. - g * g) / (12.566 * pow(1. + g * g - 2. * g * m, 1.5)); }
vec4 nuvens(vec3 d, vec3 s, int n, float j, vec3 fundo) {
	if (d.y < .015) return vec4(0., 0., 0., 1.); float t0 = H0 / d.y, t1 = H1 / d.y; float lim = 46000.; if (t0 > lim) return vec4(0., 0., 0., 1.); t1 = min(t1, t0 + 9000.); float st = (t1 - t0) / float(n); float t = t0 + st * j; vec3 L = vec3(0.); float T = 1.; float mu = dot(d, s); float fase = mix(hg(mu, .62), hg(mu, -.18), .42) + .035; float lod = clamp(log2(st / 70.), 0., 3.);
	// passo largo no céu vazio e curto dentro da nuvem; em céu fechado os dois são iguais
	float fi = st * mix(.34, 1., smoothstep(.55, .82, cobre)); float lodf = clamp(log2(fi / 70.), 0., 3.); bool dentro = false; int vazio = 0; float visto = t0; float od = 0.; int par = 0;
	for (int i = 0; i < n + n * 3 / 4; i++) {
		if (t > t1) break;
		vec3 p = d * t;
		if (!dentro) { if (dens(p, lod, false) > 0.) { dentro = true; vazio = 0; par = 0; t = max(visto, t - st) + fi * j; } else t += st; continue; }
		float q = dens(p, lodf, true); visto = t + fi;
		if (q > .004) { vazio = 0; if ((par++ & 1) == 0) { od = 0.; float ls = 110.; vec3 lp = p; for (int k = 0; k < 4; k++) { lp += s * ls; od += dens(lp, lod + 1., false) * ls; ls *= 1.75; } } float b = exp(-od * .0070) * .78 + exp(-od * .0016) * .22; float po = 1. - exp(-q * 60.) * .55; float h = (p.y - H0) / (H1 - H0); vec3 e = luz * b * po * fase * 9.5 + ambiente * (.48 + .62 * h) * mix(1., .62, clamp(cobre - .5, 0., .5) * 2.) + vec3(.8, .85, 1.) * raio_luz * .7; float a = 1. - exp(-q * fi * .012); L += e * a * T; T *= 1. - a; if (T < .02) { T = 0.; break; } }
		else if (++vazio > 3) { dentro = false; t += st; continue; }
		t += fi;
	}
	float f = smoothstep(9000., lim, t0); L = mix(L, fundo * (1. - T), f * .92); return vec4(L, mix(T, 1., f * f * .55));
}
float h13(vec3 p) { p = fract(p * .1031); p += dot(p, p.zyx + 31.32); return fract((p.x + p.y) * p.z); }
void sky() {
	vec3 d = normalize(EYEDIR); vec3 e = vec3(d.x, max(d.y, .0), d.z); e = normalize(e);
	if (AT_HALF_RES_PASS) {
		vec3 a = atmos(e, sol); float hz = pow(1. - e.y, 5.); float lz = luma(a); a = mix(a, lz * vec3(.90, .99, 1.20), .55 * hz * smoothstep(.05, .35, sol.y)); a += lz * vec3(.00, .02, .10) * (1. - hz);
		float tw = smoothstep(-.21, -.03, sol.y) * smoothstep(.20, -.01, sol.y); if (tw > 0.) { float az = dot(normalize(d.xz + vec2(1e-4)), normalize(sol.xz + vec2(1e-4))) * .5 + .5; float q = 1. - e.y; a += tw * (vec3(1., .40, .11) * pow(q, 7.) * az * az * .62 + vec3(.60, .24, .30) * q * q * q * .17 * (az * .75 + .25) + vec3(.045, .080, .185) * (1. - .45 * e.y)); }
		if (noite > 0.) a += (vec3(.0035, .0060, .0125) + vec3(.0045, .0060, .0085) * pow(1. - e.y, 4.) + vec3(.012, .015, .022) * pow(max(dot(e, lua_dir), 0.), 18.)) * noite;
		vec3 cz = ambiente * mix(.92, .55, e.y) ; a = mix(a, cz, cinza); float l = luma(a);
		if (cirro > 0. && d.y > .02) { vec2 p = d.xz / (d.y + .12) * .55 + desloca * .000012; float w = textureLod(nuvem, vec3(p.x * .13, .62, p.y * .13), 0.).b; vec2 q = mat2(vec2(.9, .43), vec2(-.43, .9)) * p; float f = textureLod(nuvem, vec3(q.x * .22, .15, q.y * 1.1 + w * .35), 0.).a * .6 + textureLod(nuvem, vec3(q.x * .6, .55, q.y * 2.7 + w * .8), 0.).a * .4; float c = smoothstep(.45, .85, f) * smoothstep(.35, .8, w + cirro * .4) * cirro * smoothstep(.02, .22, d.y); a = mix(a, luz * (.24 + .5 * pow(max(dot(d, sol), 0.), 8.)) + ambiente * .55, c * .62); }
		vec4 n = vec4(0., 0., 0., 1.); int ps = AT_CUBEMAP_PASS ? max(6, passos / 3) : passos; float j = AT_CUBEMAP_PASS ? .5 : mix(.2, .8, hash12(FRAGCOORD.xy)); vec3 s = noite > .5 ? lua_dir : sol; if (cobre > .02) n = nuvens(d, s, ps, j, a);
		vec3 c = a * n.a + n.rgb; if (d.y < 0.) c = mix(c, AT_CUBEMAP_PASS ? chao : c, smoothstep(0., .10, -d.y)); COLOR = c; ALPHA = n.a * (1. - cinza);
	} else {
		vec4 m = HALF_RES_COLOR; vec3 c = m.rgb; float T = d.y > 0. ? m.a : 0.;
		if (!AT_CUBEMAP_PASS && T > .01) {
			float mu = dot(d, sol); if (noite < .999) c += luz * smoothstep(.99990, .99997, mu) * 60. * T + luz * pow(max(mu, 0.), 900.) * .5 * T;
			if (noite > 0.) {
				vec3 g = d * 170.; vec3 i = floor(g); float h = h13(i); if (h > .985) { vec3 o = vec3(h13(i + 3.1), h13(i + 7.7), h13(i + 1.3)) * .5 + .25; float r = length(fract(g) - o); float w = (h - .985) / .015; c += mix(vec3(.75, .85, 1.), vec3(1., .82, .62), h13(i + 9.)) * smoothstep(.16, .0, r) * (.05 + .9 * w * w * w) * noite * T * smoothstep(.0, .2, d.y); }
				float faixa = exp(-pow(dot(d, normalize(vec3(.55, .42, -.72))) * 3.6, 2.)); if (faixa > .05) { float v = fbm2(vec2(atan(d.x, d.z) * 3., d.y * 4.) * 1.7); c += vec3(.0105, .0115, .0165) * faixa * smoothstep(.25, .8, v) * noite * T; }
				vec3 u = normalize(cross(lua_dir, vec3(0., 1., .01))); vec3 v = cross(u, lua_dir); if (dot(d, lua_dir) > .99) { vec2 q = vec2(dot(d, u), dot(d, v)) / .0125; if (dot(q, q) < 1.05) { vec4 l = texture(lua, q * .5 + .5); c = mix(c, l.rgb * vec3(1., .97, .90) * 1.15, l.a * noite * T); } }
			}
		}
		COLOR = c;
	}
}
