shader_type spatial;
render_mode cull_disabled, diffuse_burley, world_vertex_coords;
// Relva: a posição vem da peça de terreno; altura, densidade e cor vêm do mapa.
#include "common.gdshaderinc"
global uniform float wetness; global uniform vec3 wind; global uniform vec3 player_pos;
uniform sampler2D alt : filter_linear, repeat_disable; uniform sampler2D chao_a : filter_linear, repeat_disable; uniform sampler2D chao_b : filter_linear, repeat_disable; uniform sampler2D normal : filter_linear, repeat_disable; uniform sampler2D nivel_ : filter_linear, repeat_disable; uniform sampler2D correnteza : filter_linear, repeat_disable;
uniform sampler2D tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable; uniform sampler2D tex2 : source_color, filter_linear_mipmap_anisotropic, repeat_enable; uniform vec2 luma_ = vec2(.15, .2); uniform sampler2D tex3 : source_color, filter_linear_mipmap_anisotropic, repeat_enable; uniform float luma3 = .12; uniform float talhe3 = .6; uniform vec3 cor3 = vec3(1.);      // tex3: samambaias e brotos do chão da mata
uniform bool carta = false; uniform float larg = 1.; uniform float raio0 = 0.; uniform float raio = 40.; uniform float talhe = .5; uniform float densidade = 1.;
uniform vec3 c_relva_a : source_color; uniform vec3 c_relva_b : source_color;
#include "relva_cor.gdshaderinc"
varying vec3 cor; varying float pe; varying vec3 nn; varying float tom; varying flat float qual; varying float lado; varying flat float sem;
void vertex() {
	lado = UV.x / larg;
	vec3 o = MODEL_MATRIX[3].xyz; vec3 cam = MAIN_CAM_INV_VIEW_MATRIX[3].xyz; float d = distance(o.xz, cam.xz); vec2 uv = ((o.xz + 2048.) * .5 + .5) / 2048.; float yy = VERTEX.y; vec3 lp = vec3(VERTEX.x - o.x, 0., VERTEX.z - o.z); vec3 fn = NORMAL;
	float h1 = hash12(o.xz * 7.13), h2 = hash12(o.zx * 3.7 + 9.); float some = smoothstep(raio, raio * .62, d) * (raio0 > 0. ? smoothstep(raio0 * .60, raio0 * .95, d) : 1.);
	bool mato = false; bool viva = h1 < some && max(abs(o.x), abs(o.z)) < 2040.; vec4 A = vec4(0.), B = vec4(0.); float mid = 0., mac = 0., tufo = 0., de = 0., ralo = 0., gr = 0., prof = -1.;
	if (viva) {
		A = textureLod(chao_a, uv, 0.); B = textureLod(chao_b, uv, 0.); mid = fbm2(o.xz * .21); mac = fbm2(o.xz * .013); de = A.g * (1. - smoothstep(.15, .5, B.r)) * (1. - B.g) * mix(1., .55, B.b);
		tufo = smoothstep(.22, .62, vnoise(o.xz * .47) * .65 + mid * .5); de *= mix(.78, 1.15, tufo) * densidade; ralo = de; if (carta) de = mix(de, sqrt(de), .8 * smoothstep(.04, .16, de)); gr = textureLod(alt, ((o.xz + 2048.) * .5 + .5) / 2049., 0.).r; float mt = 0.; if (carta) mt = A.r * smoothstep(.25, .75, B.b) * (1. - smoothstep(.12, .45, B.r)) * (1. - B.g) * smoothstep(.26, .52, vnoise(o.xz * .115 + 31.) * .62 + mid * .38) * .66 * densidade; viva = h1 < (de + mt) * some; mato = viva && h1 >= de * some;
		vec2 uw = ((o.xz + 2048.) * .25 + .5) / 1025.; prof = textureLod(correnteza, uw, 0.).a > .5 ? textureLod(nivel_, uw, 0.).r - gr : -1.; if (prof > .38) viva = false;
	}
	if (viva) {
		float ht = talhe * (.60 + .70 * h2) * mix(.55, 1.22, smoothstep(.25, .7, mac * .5 + mid * .6)) * mix(.76, 1.10, tufo) * mix(.72, 1., A.g) + max(prof, 0.) * .8; if (carta && h2 < .30) ht *= .68; if (carta) ht *= mix(.42, 1., smoothstep(.10, .62, ralo));      // onde é ralo o capim é baixo e miúdo, não meia dúzia de tufos altos
		if (mato) ht = talhe3 * (.55 + .75 * h2) * mix(.74, 1.18, mid);
		float raj = vnoise(o.xz * .045 - wind.xy * TIME * .75); float s = wind.z * (.25 + 1.25 * raj); vec2 b = wind.xy * s * (.42 + .22 * sin(TIME * 2.6 + o.x * .7 + o.z * .6)) + vec2(sin(TIME * 4.7 + h1 * 40.), cos(TIME * 5.3 + h2 * 40.)) * .035 * (.3 + s);
		if (carta) lp.xz *= mix(mato ? .42 : mix(.38, .86, smoothstep(.30, .95, ralo)), 1., smoothstep(0., .85, yy));      // tufo sozinho nasce de um ponto; no capinzal fechado a base fica cheia
		vec2 q = o.xz - player_pos.xz; float pl = length(q); float k = smoothstep(1.05, .15, pl) * smoothstep(1.6, .4, abs(gr - player_pos.y)); b += q / max(pl, .05) * k * 1.1; float ab = 1. - k * .55;
		b += (vec2(h1, h2) - .5) * (carta ? .16 : .45); vec3 w = vec3(o.x, gr, o.z) + lp; w.xz += b * yy * yy * ht; w.y += yy * ht * ab * (1. - dot(b, b) * yy * .28) - (carta ? .06 * ht : .01);
		if (carta) { w.y += (textureLod(alt, ((w.xz + 2048.) * .5 + .5) / 2049., 0.).r - gr) * (1. - yy * .6); if (fract(h1 * 17.) > .5) UV.x = 1. - UV.x; UV.x += floor(h2 * 16.) / 16.; }
		VERTEX = w; vec2 n2 = textureLod(normal, uv, 0.).rg * 2. - 1.; vec3 gn = vec3(n2.x, sqrt(max(.05, 1. - dot(n2, n2))), n2.y); nn = normalize(gn + vec3(fn.x, 0., fn.z) * (carta ? .20 : .38));
		float madura = smoothstep(.30, .68, mac * .75 + mid * .25); qual = mato ? 2. : step(hash12(o.xz * 2.31 + 4.), madura);
		cor = cor_relva(o.xz, mac, mid) * mix(.84, 1.18, h2); if (mato) cor = luma(cor) * cor3 * mix(.86, 1.16, mac); else cor = mix(cor, cor * vec3(1.14, 1.00, .80), smoothstep(.80, 1., h1 / max(de, .01)) * .6); pe = yy; tom = B.b; sem = h2;
	} else { VERTEX = vec3(0., -9000., 0.); cor = vec3(0.); pe = 0.; tom = 0.; qual = 0.; sem = 0.; nn = vec3(0., 1., 0.); }
}
void fragment() {
	vec3 c = cor; float oc = mix(.58, 1.08, smoothstep(.05, .70, pe));
	if (carta) {
		// contorno de moita: a faixa encolhe para os lados em vez de acabar num corte reto, e cada peça tem um perfil
		float f = smoothstep(.0, .38, min(lado, 1. - lado) + (vnoise(vec2(lado * 5. + sem * 41., sem * 13.)) - .5) * .20); float alto = pe / max(f * (.74 + .30 * vnoise(vec2(lado * 11. + sem * 91., 5.))), .02);
		vec2 ts = vec2(1024., 512.), uv = vec2(UV.x, 1. - min(alto, 1.)); vec4 t = qual > 1.5 ? texture(tex3, uv) : (qual > .5 ? texture(tex2, uv) : texture(tex, uv));
		// de longe cada coluna de pixels vira uma folha: a altura sai da cobertura da faixa, e não de um bloco cheio
		vec2 dx = dFdx(UV) * ts, dy = dFdy(UV) * ts; float mip = max(0., .5 * log2(max(dot(dx, dx), dot(dy, dy)))); float nv = floor(mip); vec2 cel = floor(vec2(UV.x * ts.x) / vec2(exp2(nv), exp2(nv + 1.)));
		float hs = mix(hash12(vec2(cel.x, nv * 7. + sem * 61.)), hash12(vec2(cel.y, nv * 7. + 7. + sem * 61.)), mip - nv); float lim = mix(.42, mix(.12, .90, hs), smoothstep(.6, 2.4, mip)); float L = qual > 1.5 ? luma3 : (qual > .5 ? luma_.y : luma_.x);
		ALPHA = alto > 1. ? 0. : t.a; ALPHA_SCISSOR_THRESHOLD = lim;
		c = mix(cor * luma(t.rgb) / L, t.rgb * luma(cor) / L, qual > 1.5 ? .80 : .38); oc = mix(.70, 1.08, smoothstep(.0, .75, pe));
	} else c *= mix(.95, 1.25, pe) * (1. - .16 * abs(UV.x * 2. - 1.));
	ALBEDO = c * oc * mix(1., .72, wetness) * mix(1., .84, tom); NORMAL = normalize((VIEW_MATRIX * vec4(nn, 0.)).xyz); ROUGHNESS = mix(.72, .38, wetness); SPECULAR = .22 * pe; BACKLIGHT = c * oc * .50; AO = mix(.55, 1., pe); AO_LIGHT_AFFECT = .25;
}
