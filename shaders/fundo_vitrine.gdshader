shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, fog_disabled, depth_draw_never;
// Parede do mostruário: uma claridade suave atrás da peça. Preso à câmera, cobre a tela inteira no fundo.
void vertex() { POSITION = vec4(VERTEX.xy * 2., 1e-6, 1.); }
void fragment() {
	vec2 q = (SCREEN_UV - vec2(.5, .46)) * vec2(VIEWPORT_SIZE.x / VIEWPORT_SIZE.y, 1.); float g = exp(-dot(q, q) * 2.6);
	ALBEDO = mix(vec3(.010, .012, .009), vec3(.105, .112, .088), g) + (fract(52.9829189 * fract(dot(FRAGCOORD.xy, vec2(.06711056, .00583715)))) - .5) * .004;      // o grão evita degraus no escuro
}
