#include "common.gdshaderinc"
global uniform float wetness; global uniform vec3 wind; global uniform vec3 player_pos; global uniform float tree_near; global uniform float sombra_perto;
// Janela de distância: aparece a partir de "perto" e some em "longe" (ou em tree_near). A troca é pontilhada e complementar.
uniform float perto = -10.; uniform float longe = 90.; uniform float faixa = 6.; uniform bool ate_impostor = false;
void janela(vec3 o, vec3 cam, out float f0, out float f1) {
	float d = distance(o.xz, cam.xz); float l = ate_impostor ? tree_near : longe; float fx = ate_impostor ? tree_near * .14 : faixa;
	f0 = perto < 0. ? -1. : 1. - smoothstep(perto - faixa, perto, d); f1 = 1. - smoothstep(l - fx, l, d);
}
// Deslocamento do vento em metros: tronco verga, folha treme, rajadas atravessam o mapa.
vec3 vento(vec3 o, float y, float flut, float fase, float alt, float t) {
	float ph = o.x * .13 + o.z * .11; float raj = vnoise(o.xz * .016 - wind.xy * t * .33); float s = wind.z * (.35 + 1.1 * raj);
	vec2 b = wind.xy * s * (.55 + .45 * sin(t * 1.15 + ph)) + vec2(-wind.y, wind.x) * s * .28 * sin(t * .83 + ph * 1.7);
	vec2 f = vec2(sin(t * 5.1 + fase * 40. + ph), cos(t * 6.3 + fase * 31. + ph)) * flut * (.10 + s) * min(alt, 5.) * .012;
	vec2 w = b * y * y * min(alt, 14.) * .040 + f; return vec3(w.x, -dot(b, b) * y * y * .01 * alt * .3 + f.x * .4, w.y);
}
// Até que distância uma árvore de altura alt ainda alcança com a sombra o trecho que está sendo desenhado. Com o sol baixo,
// centenas de árvores do horizonte cobriam o mapa de sombra inteiro sem tocar em nada visível.
float alcance_sombra(mat4 pr, mat4 iv, float alt) {
	float r = 1. / max(abs(pr[0][0]), 1e-5); if (abs(pr[3][3]) < .5 || r < 4.) return 1e9;      // só o sol; lanterna e farol ficam de fora
	vec3 l = normalize(iv[2].xyz); return r * 1.25 + alt * min(length(l.xz) / max(l.y, .05), 12.);
}
// Manchas de sol. pouso_sol diz em que ponto do chão cai o raio de sol que passa por w; furo diz se ali bate sol.
// Todas as copas são furadas pelo mesmo desenho, preso ao chão: a luz atravessa a mata inteira, as manchas ficam paradas quando o
// caçador anda e os raios aparecem na névoa.
global uniform sampler2D chao_alt : filter_linear, repeat_disable;
float chao_em(vec2 p) { return textureLod(chao_alt, ((p + 2048.) * .5 + .5) / 2049., 0.).r; }
// Altura do relevo como ele aparece na tela. Longe a malha é mais grossa (quad_lod.gd e o vertex de terreno.gdshader) e apara a crista
// dos morros: sem acompanhar a malha, a árvore de lá fica no ar.
global uniform float relevo_base;
float chao_visto(vec2 p, vec3 cam) {
	float d = distance(vec3(p.x, chao_em(p), p.y), cam); float n = max(0., ceil(log2(max(d, 1.) / relevo_base))); float r = relevo_base * exp2(n), cel = 2. * exp2(n);
	vec2 m = vec2(1. - clamp((d - r * .72) / (r * .24), 0., 1.)); vec2 g = (p + 8192.) / (cel * 2.), i = floor(g), u = (g - i) * 2.;      // nós do bloco em 0, 1 - k e 2
	vec2 s = step(m, u), a = m * s, b = mix(m, vec2(2.), s), f = (u - a) / max(b - a, vec2(1e-4)); vec2 q0 = (i * 2. + a) * cel - 8192., q1 = (i * 2. + b) * cel - 8192.;
	float hb = chao_em(vec2(q1.x, q0.y)), hc = chao_em(vec2(q0.x, q1.y)); if (f.x + f.y < 1.) { float ha = chao_em(q0); return ha + (hb - ha) * f.x + (hc - ha) * f.y; }
	float hd = chao_em(q1); return hd + (hc - hd) * (1. - f.x) + (hb - hd) * (1. - f.y);
}
vec2 pouso_sol(vec3 w, float base, vec3 l) { vec2 k = l.xz / max(l.y, .08); vec2 p = w.xz - k * (w.y - base); p = w.xz - k * (w.y - chao_em(p)); return w.xz - k * (w.y - chao_em(p)); }
bool furo(vec2 p, float t) {
	p += vec2(sin(t * 1.3 + p.y * .7), cos(t * 1.1 + p.x * .6)) * .05 * wind.z; vec2 q = mat2(vec2(.8, .6), vec2(-.6, .8)) * p;
	return vnoise(q * 2.1) * .55 + vnoise(p * .62 + 9.3) * .45 > .62;
}
vec3 para_local(vec3 w, mat4 m) { return transpose(mat3(m)) * w / dot(m[1].xyz, m[1].xyz); }
