shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
// Kızıl Vadi arazi shader'ı
// 7 katman (Texture2DArray): 0 çim, 1 orman zemini, 2 kuru toprak, 3 kaya, 4 kızıl çöl, 5 nehir çakılı, 6 yol
// Vertex rengi: r=yol, g=nehir, b=çöl, a=orman. Eğim -> kaya (triplanar). Tekrar kırma: çift ölçekli örnekleme.

uniform sampler2DArray albedo_arr : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2DArray normal_arr : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2DArray rough_arr : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D macro_noise : filter_linear_mipmap, repeat_enable;
uniform vec3 tints[7];
uniform float scales[7];
uniform float wetness : hint_range(0.0, 1.0) = 0.0;
uniform vec3 dry_grass_tint = vec3(1.08, 0.98, 0.72);
uniform vec3 lush_grass_tint = vec3(0.82, 0.95, 0.70);

varying vec3 wpos;
varying vec3 wnorm;
varying vec4 vcol;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wnorm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	vcol = COLOR;
}

vec2 rot(vec2 p, float a) { float c = cos(a), s = sin(a); return vec2(c * p.x - s * p.y, s * p.x + c * p.y); }

// Tekrarı kıran albedo örneklemesi
vec3 alb(int l, vec2 p, float n) {
	vec2 uv = p * scales[l];
	vec3 a = texture(albedo_arr, vec3(uv, float(l))).rgb;
	vec3 b = texture(albedo_arr, vec3(rot(uv, 1.3) * 0.37 + 0.31, float(l))).rgb;
	return mix(a, b, smoothstep(0.35, 0.65, n) * 0.55) * tints[l];
}
vec3 nrm(int l, vec2 p) {
	vec3 n = texture(normal_arr, vec3(p * scales[l], float(l))).rgb;
	return n;
}
float rgh(int l, vec2 p) { return texture(rough_arr, vec3(p * scales[l], float(l))).r; }

void fragment() {
	vec2 p = wpos.xz;
	float n1 = texture(macro_noise, p * 0.0035).r;
	float n2 = texture(macro_noise, p * 0.021).r;
	float n3 = texture(macro_noise, p * 0.11).r;
	float slope = 1.0 - clamp(wnorm.y, 0.0, 1.0);

	float desert = vcol.b;
	float forest = vcol.a * (1.0 - desert);
	float river = vcol.g;
	float road = vcol.r;

	// --- temel karışım
	float w_grass = (1.0 - desert) * (1.0 - forest);
	float w_dirt = smoothstep(0.52, 0.72, n2 + (n3 - 0.5) * 0.25) * 0.85 * (1.0 - forest * 0.5) * (1.0 - desert);
	w_grass *= (1.0 - w_dirt);
	float w_forest = forest;
	float w_desert = desert;
	float tot = w_grass + w_dirt + w_forest + w_desert + 0.0001;
	w_grass /= tot; w_dirt /= tot; w_forest /= tot; w_desert /= tot;

	vec3 col = vec3(0.0);
	vec3 nn = vec3(0.0);
	float rr = 0.0;
	if (w_grass > 0.01) {
		vec3 g = alb(0, p, n3);
		g *= mix(lush_grass_tint, dry_grass_tint, smoothstep(0.3, 0.7, n1));
		col += g * w_grass; nn += nrm(0, p) * w_grass; rr += rgh(0, p) * w_grass;
	}
	if (w_forest > 0.01) { col += alb(1, p, n3) * w_forest; nn += nrm(1, p) * w_forest; rr += rgh(1, p) * w_forest; }
	if (w_dirt > 0.01) { col += alb(2, p, n3) * w_dirt; nn += nrm(2, p) * w_dirt; rr += rgh(2, p) * w_dirt; }
	if (w_desert > 0.01) {
		vec3 d = alb(4, p, n3);
		// kumtaşı katmanlaşması: yüksekliğe bağlı hafif renk bantları
		float band = sin(wpos.y * 1.7 + n2 * 4.0) * 0.5 + 0.5;
		d *= mix(vec3(1.0), vec3(1.08, 0.92, 0.82), band * 0.35);
		col += d * w_desert; nn += nrm(4, p) * w_desert; rr += rgh(4, p) * w_desert;
	}

	// --- nehir çakılı
	if (river > 0.01) {
		float w = smoothstep(0.0, 1.0, river + (n3 - 0.5) * 0.4);
		col = mix(col, alb(5, p, n3), w); nn = mix(nn, nrm(5, p), w); rr = mix(rr, rgh(5, p), w);
	}
	// --- yol
	if (road > 0.01) {
		float w = smoothstep(0.15, 0.75, road + (n3 - 0.5) * 0.35);
		col = mix(col, alb(6, p, n3), w); nn = mix(nn, nrm(6, p), w); rr = mix(rr, rgh(6, p), w);
	}
	// --- kaya (eğim) : triplanar
	float w_rock = smoothstep(0.30, 0.46, slope + (n2 - 0.5) * 0.12);
	if (w_rock > 0.01) {
		vec3 bw = pow(abs(wnorm), vec3(4.0)); bw /= (bw.x + bw.y + bw.z);
		float s = scales[3];
		vec3 rx = texture(albedo_arr, vec3(wpos.zy * s, 3.0)).rgb;
		vec3 ry = texture(albedo_arr, vec3(wpos.xz * s, 3.0)).rgb;
		vec3 rz = texture(albedo_arr, vec3(wpos.xy * s, 3.0)).rgb;
		vec3 rc = (rx * bw.x + ry * bw.y + rz * bw.z) * tints[3];
		rc = mix(rc, rc * vec3(1.18, 0.86, 0.7), desert * 0.8);   // çölde kızıl kaya
		vec3 rn = texture(normal_arr, vec3((bw.y > 0.5 ? wpos.xz : (bw.x > bw.z ? wpos.zy : wpos.xy)) * s, 3.0)).rgb;
		float rro = texture(rough_arr, vec3(wpos.xz * s, 3.0)).r;
		col = mix(col, rc, w_rock); nn = mix(nn, rn, w_rock); rr = mix(rr, rro, w_rock);
	}

	// --- makro renk varyasyonu (uzaktan tekrar görünmesin)
	col *= mix(0.86, 1.1, n1);
	// --- ıslaklık (yağmur)
	float wet = wetness * (1.0 - slope * 0.5);
	col *= mix(1.0, 0.62, wet);
	rr = mix(rr, 0.18, wet * 0.85);

	ALBEDO = col;
	NORMAL_MAP = nn;
	NORMAL_MAP_DEPTH = 1.0;
	ROUGHNESS = clamp(rr, 0.05, 1.0);
	SPECULAR = 0.35;
}
