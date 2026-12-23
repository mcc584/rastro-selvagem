shader_type canvas_item;
// Desfoque do jogo atrás dos menus.
uniform sampler2D tela : hint_screen_texture, filter_linear_mipmap, repeat_disable;
uniform float escuro = .66;
void fragment() {
	vec2 px = 1. / vec2(textureSize(tela, 0)); vec3 c = vec3(0.);
	for (int i = 0; i < 6; i++) { float a = float(i) * 1.0472; c += textureLod(tela, SCREEN_UV + vec2(cos(a), sin(a)) * px * 9., 3.5).rgb; }
	c /= 6.; vec2 p = UV - .5; COLOR = vec4(mix(c, vec3(.040, .047, .038), clamp(escuro + dot(p, p) * .45, 0., 1.)), 1.);
}
