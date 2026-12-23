shader_type spatial;
// Pelo volumétrico: a mesma malha repetida em camadas (UV2.x = altura da camada).
render_mode diffuse_burley, specular_disabled, shadows_disabled;
uniform sampler2D cor : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D orm : hint_default_white, filter_linear_mipmap;
uniform float comprimento = 0.02;
uniform float alcance = 24.0;
global uniform float wetness;
global uniform vec3 wind;
instance uniform vec4 tom : instance_index(0) = vec4(1.0);
// tom.a: 1 comum; perto de 0 albino; perto de 0.5 malhado
float ruido_(vec2 p) { vec2 i = floor(p), f = fract(p); f = f * f * (3. - 2. * f); vec4 h = fract(sin(vec4(dot(i, vec2(127.1, 311.7)), dot(i + vec2(1, 0), vec2(127.1, 311.7)), dot(i + vec2(0, 1), vec2(127.1, 311.7)), dot(i + vec2(1), vec2(127.1, 311.7)))) * 43758.5453); return mix(mix(h.x, h.y, f.x), mix(h.z, h.w, f.x), f.y); }
vec3 raro(vec3 c, float a, vec2 uv) { float l = dot(c, vec3(.3, .55, .15)); vec3 b = mix(vec3(.80, .74, .66), vec3(l * 2.4), .35); if (a < .25) return b; if (a < .75) return mix(c, b, smoothstep(.50, .56, ruido_(uv * 9.) * .65 + ruido_(uv * 23.) * .35)); return c; }
varying float nivel;
varying float some;

void vertex() {
	nivel = UV2.x;
	float l = textureLod(orm, UV, 1.0).b * 2.0 * comprimento * mix(1.0, 0.55, wetness);
	vec2 k = COLOR.rg * 2.0 - 1.0;
	vec3 pente = normalize(TANGENT * k.x + BINORMAL * k.y + NORMAL * 0.12);
	float a = nivel;
	float d = distance((MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz, CAMERA_POSITION_WORLD);
	some = clamp((alcance - d) / (alcance * 0.35), 0.0, 1.0);
	VERTEX += (NORMAL * a * 0.62 + pente * a * a * 0.95) * l * some;
	VERTEX += vec3(0.0, -0.18, 0.0) * l * a * a;
	NORMAL = normalize(NORMAL + pente * a * 0.35);
}

void fragment() {
	vec4 c = texture(cor, UV);
	float comp = texture(orm, UV).b;
	float lim = nivel * 0.93 + 0.04;
	float a = smoothstep(lim - 0.10, lim + 0.12, c.a);
	if (comp < 0.012 || some < 0.02) discard;
	ALPHA = a * smoothstep(0.0, 0.25, some);
	ALPHA_SCISSOR_THRESHOLD = 0.42;
	ALBEDO = raro(c.rgb, tom.a, UV) * tom.rgb * mix(0.66, 1.16, nivel) * mix(1.0, 0.68, wetness * 0.7);
	ROUGHNESS = 0.9;
	float f = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.0);
	BACKLIGHT = c.rgb * (0.10 + 0.35 * f);
}
