shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;
// Yaprak/iğne kartları: alfa kesme, rüzgâr salınımı (COLOR.r = salınım ağırlığı), ağaç başına renk varyasyonu

uniform sampler2D tex : source_color, filter_linear_mipmap_anisotropic;
uniform vec3 tint : source_color = vec3(1.0);
uniform float wind = 0.18;
uniform float wind_speed = 1.2;
uniform float variation = 0.18;

varying vec3 inst_origin;

void vertex() {
	inst_origin = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	float w = COLOR.r;
	float t = TIME * wind_speed + inst_origin.x * 0.13 + inst_origin.z * 0.17;
	VERTEX.x += (sin(t) * 0.7 + sin(t * 2.3 + VERTEX.y) * 0.3) * wind * w;
	VERTEX.z += cos(t * 0.8 + VERTEX.x * 0.3) * wind * w * 0.7;
	VERTEX.y += sin(t * 1.7 + VERTEX.z) * wind * w * 0.15;
}

void fragment() {
	vec4 c = texture(tex, UV);
	float v = fract(sin(dot(inst_origin.xz, vec2(12.9898, 78.233))) * 43758.5453);
	vec3 col = c.rgb * tint * mix(1.0 - variation, 1.0 + variation, v);
	col = mix(col, col * vec3(1.08, 1.0, 0.82), step(0.7, v) * 0.6);   // bazı ağaçlar daha kuru
	ALBEDO = col;
	ALPHA = c.a;
	ALPHA_SCISSOR_THRESHOLD = 0.42;
	ROUGHNESS = 0.92;
	SPECULAR = 0.2;
	BACKLIGHT = col * 0.45;
	if (!FRONT_FACING) { NORMAL = -NORMAL; }
}
