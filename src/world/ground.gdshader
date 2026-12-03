shader_type spatial;
// Tile de chão. Dois truques:
// 1) Recuo na profundidade: os sprites são planos verticais, e a parte desenhada abaixo
//    do pivô (pés, patas, base) ficaria enterrada. Empurramos o chão para longe da
//    câmera ao longo do raio de visão, o que não muda a imagem; luz e sombras usam a
//    posição original.
// 2) Borda irregular: o quad é maior que a célula e, onde o vizinho é de um tipo de chão
//    "mais baixo" (INSTANCE_CUSTOM = W, L, N, S), a sobra avança com borda serrilhada
//    em pixel, escondendo a grade.
render_mode cull_back;

uniform sampler2D albedo_tex : source_color, filter_nearest, repeat_enable;
uniform sampler2D normal_tex : hint_normal, filter_nearest, repeat_enable;
uniform float push = 0.8;     // unidades para longe da câmera
uniform float extend = 0.0;   // quanto o quad passa da célula em cada lado

varying vec3 wpos;
varying vec2 center;
varying vec4 sides;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	center = MODEL_MATRIX[3].xz;
	sides = INSTANCE_CUSTOM;
	vec4 v = MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
	v.xyz += normalize(v.xyz) * push;
	POSITION = PROJECTION_MATRIX * v;
}

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

void fragment() {
	vec2 local = wpos.xz - center;
	if (extend > 0.0) {
		vec2 out_ = abs(local) - 0.5;
		bool west = local.x < -0.5, east = local.x > 0.5;
		bool north = local.y < -0.5, south = local.y > 0.5;
		if ((west && sides.x < 0.5) || (east && sides.y < 0.5) || (north && sides.z < 0.5) || (south && sides.w < 0.5)) {
			discard;
		}
		float d = max(out_.x, out_.y);
		if (d > 0.0) {
			vec2 px = floor(wpos.xz * 32.0);
			float n = hash(floor(px / 3.0)) * 0.6 + hash(px) * 0.4;
			if (d / extend > n) {
				discard;
			}
		}
	}
	vec2 uv = wpos.xz;
	ALBEDO = texture(albedo_tex, uv).rgb;
	NORMAL_MAP = texture(normal_tex, uv).rgb;
	ROUGHNESS = 1.0;
}
