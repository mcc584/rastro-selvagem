shader_type particles;
// Respingos da chuva no chão ou na água, em volta da câmera.
uniform vec3 cam; uniform sampler2D alt : filter_linear; uniform sampler2D nivel : filter_linear; uniform sampler2D mask : filter_linear;
float h(uint n) { n = (n << 13U) ^ n; n = n * (n * n * 15731U + 789221U) + 1376312589U; return float(n & 0x7fffffffU) / 2147483647.; }
void start() {
	uint s = NUMBER + RANDOM_SEED * 7919U; vec2 p = cam.xz + (vec2(h(s), h(s + 101U)) - .5) * 26.; float y = textureLod(alt, ((p + 2048.) * .5 + .5) / 2049., 0.).r; vec2 u = ((p + 2048.) * .25 + .5) / 1025.; if (textureLod(mask, u, 0.).a > .5) y = max(y, textureLod(nivel, u, 0.).r);
	float k = .6 + h(s + 7U) * .9; TRANSFORM = mat4(vec4(k, 0, 0, 0), vec4(0, k, 0, 0), vec4(0, 0, k, 0), vec4(p.x, y + .01, p.y, 1.)); VELOCITY = vec3(0.); COLOR = vec4(1.);
}
void process() { float t = float(LIFETIME) > 0. ? 1. - fract(TIME / LIFETIME) * 0. : 1.; TRANSFORM[1].y *= .97; COLOR.a = t * .9; }
