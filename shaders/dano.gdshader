shader_type canvas_item;
// Borda vermelha dos ferimentos e escurecimento do cansaço.
uniform float forca = 0.; uniform float fraco = 0.; uniform float agua = 0.;
void fragment() { vec2 p = (UV - .5) * 2.; float r = dot(p * vec2(.80, .92), p * vec2(.80, .92)); float v = smoothstep(.35, 1.45, r); vec3 c = mix(vec3(.0), vec3(.42, .010, .005), step(.001, forca)); float a = v * clamp(forca, 0., 1.) + v * fraco * .55; COLOR = vec4(mix(c, vec3(.05, .13, .12), agua), max(a, agua * .72)); }
