shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_disabled;
// Rüzgârda sallanan prosedürel çimen. INSTANCE_CUSTOM.rgb = renk tonu, a = boy çarpanı

uniform float wind_strength = 0.35;
uniform vec2 wind_dir = vec2(1.0, 0.3);
uniform float wind_speed = 1.4;
uniform vec3 base_color : source_color = vec3(0.30, 0.28, 0.13);
uniform vec3 tip_color : source_color = vec3(0.80, 0.70, 0.42);
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
uniform float fade_start = 34.0;
uniform float fade_end = 46.0;
uniform vec3 player_pos = vec3(0.0, -1000.0, 0.0);
uniform float wetness = 0.0;

varying float vh;
varying vec3 vtint;

void vertex() {
	vec3 wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vh = UV.y;
	vtint = INSTANCE_CUSTOM.rgb;
	float h = vh * vh;
	float n = texture(noise_tex, wp.xz * 0.02 + TIME * 0.03 * wind_dir).r;
	float sway = sin(TIME * wind_speed + wp.x * 0.35 + wp.z * 0.25) * 0.5 + (n - 0.5) * 1.6;
	vec2 off = normalize(wind_dir) * sway * wind_strength * h;
	// oyuncu çimeni ezer
	vec3 d = wp - player_pos;
	float pd = length(d.xz);
	vec2 push = (pd < 1.2) ? normalize(d.xz + vec2(0.001)) * (1.2 - pd) * 0.9 * h : vec2(0.0);
	// uzaklıkta küçülerek kaybol
	float dist = length(wp - CAMERA_POSITION_WORLD);
	float shrink = 1.0 - smoothstep(fade_start, fade_end, dist);
	wp.xz += off + push;
	wp.y = mix((MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).y, wp.y, shrink);
	VERTEX = (inverse(MODEL_MATRIX) * vec4(wp, 1.0)).xyz;
}

void fragment() {
	vec3 c = mix(base_color, tip_color, smoothstep(0.0, 1.0, vh));
	c *= vtint;
	c *= mix(1.0, 0.7, wetness);
	ALBEDO = c;
	ROUGHNESS = mix(0.85, 0.35, wetness);
	BACKLIGHT = vec3(0.25, 0.28, 0.12) * vh;
	AO = mix(0.45, 1.0, vh);
	AO_LIGHT_AFFECT = 0.6;
}
