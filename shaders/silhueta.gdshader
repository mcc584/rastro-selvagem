shader_type canvas_item;
// Bicho que o caçador ainda não conhece: só o contorno preenchido.
uniform vec4 cor : source_color = vec4(.46, .48, .40, .62);
void fragment() { COLOR = vec4(cor.rgb, texture(TEXTURE, UV).a * cor.a); }
