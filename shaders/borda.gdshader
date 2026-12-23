shader_type canvas_item;
// O motor deixa sem oclusão calculada a última coluna da tela em 1920 e 3840 de largura (ssao_interleave.glsl arredonda
// 1/(1/largura) para baixo) e ela sai preta. Aqui as 4 últimas colunas recebem o espelho das vizinhas.
uniform sampler2D tela : hint_screen_texture, filter_nearest, repeat_disable;
void fragment() { float b = 1. - 4. * SCREEN_PIXEL_SIZE.x; COLOR = vec4(textureLod(tela, vec2(SCREEN_UV.x > b ? 2. * b - SCREEN_UV.x : SCREEN_UV.x, SCREEN_UV.y), 0.).rgb, 1.); }
