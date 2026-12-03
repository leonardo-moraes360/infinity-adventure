shader_type spatial;
// Chão recuado na profundidade: os sprites são planos verticais, e a parte desenhada
// abaixo do pivô (quina da frente das casas, pés, patas) ficaria enterrada. A câmera é
// ortográfica, então recuar no eixo da câmera não muda a imagem; luz e sombras usam a
// posição original.
render_mode cull_back;

uniform sampler2D albedo_tex : source_color, filter_nearest, repeat_enable;
uniform sampler2D normal_tex : hint_normal, filter_nearest, repeat_enable;
uniform float push = 3.0; // unidades para longe da câmera

void vertex() {
	vec4 v = VIEW_MATRIX * MODEL_MATRIX * vec4(VERTEX, 1.0);
	v.z -= push;
	POSITION = PROJECTION_MATRIX * v;
}

void fragment() {
	ALBEDO = texture(albedo_tex, UV).rgb;
	NORMAL_MAP = texture(normal_tex, UV).rgb;
	ROUGHNESS = 1.0;
}
