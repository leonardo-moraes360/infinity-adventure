shader_type spatial;
// Sprite billboard iluminado (personagens, animais, árvores, props com normal map).
//
// 1) Billboard em Y de frente para quem está "olhando": no passe normal é a câmera;
//    no passe de sombra é a luz. Assim a sombra projetada tem a silhueta inteira do
//    sprite (antes era um risco fino quando o sol vinha de lado). No passe de sombra o
//    plano também recua ao longo do raio da luz (nada nos pés, mais no alto), para não
//    sombrear o próprio sprite sem descolar a sombra dos pés.
// 2) Luz com "wrap" e terminador suave: a passagem da luz para a sombra no corpo é uma
//    rampa larga e um pouco quente, em vez de metade clara e metade chapada.
render_mode cull_disabled, depth_draw_opaque;

uniform sampler2D albedo_tex : source_color, filter_nearest;
uniform sampler2D normal_tex : hint_normal, filter_nearest;
uniform float alpha_cut = 0.5;
// quanto a luz "dá a volta" no volume (0 = Lambert puro)
uniform float wrap = 0.5;
// largura da rampa luz → sombra
uniform float terminator_softness = 0.6;
// cor somada na faixa do terminador (luz atravessando a borda, quente)
uniform vec3 terminator_tint : source_color = vec3(0.55, 0.28, 0.12);
uniform float terminator_strength = 0.35;
// quanto da sombra projetada de outros objetos chega no sprite (1 = toda)
uniform float received_shadow = 0.85;
// recuo do plano no passe de sombra, em unidades
uniform float shadow_push = 0.45;
// contorno de buff do jogador (habilidades §3.5): cor do buff; alfa 0 = sem contorno.
// Custa 4 leituras a mais por pixel; só o jogador local usa.
uniform vec4 buff_outline : source_color = vec4(0.0);

void vertex() {
	vec3 facing = INV_VIEW_MATRIX[2].xyz;  // de onde o observador olha
	vec3 right = normalize(cross(vec3(0.0, 1.0, 0.0), facing));
	vec3 fwd = normalize(cross(right, vec3(0.0, 1.0, 0.0)));
	mat4 bb = mat4(vec4(right, 0.0), vec4(0.0, 1.0, 0.0, 0.0), vec4(fwd, 0.0), MODEL_MATRIX[3]);
	bb = bb * mat4(
		vec4(length(MODEL_MATRIX[0].xyz), 0.0, 0.0, 0.0),
		vec4(0.0, length(MODEL_MATRIX[1].xyz), 0.0, 0.0),
		vec4(0.0, 0.0, length(MODEL_MATRIX[2].xyz), 0.0),
		vec4(0.0, 0.0, 0.0, 1.0));
	bool shadow_pass = distance(INV_VIEW_MATRIX[2].xyz, MAIN_CAM_INV_VIEW_MATRIX[2].xyz) > 0.001
		|| distance(INV_VIEW_MATRIX[3].xyz, MAIN_CAM_INV_VIEW_MATRIX[3].xyz) > 0.001;
	MODELVIEW_MATRIX = VIEW_MATRIX * bb;
	MODELVIEW_NORMAL_MATRIX = mat3(MODELVIEW_MATRIX);
	// No passe de sombra, recua ao longo do raio da luz (para longe dela), mais no alto
	// do sprite e nada nos pés: a sombra fica colada nos pés e o corpo não sombreia a si
	// mesmo. (POSITION escrito sempre: o Godot passa a usá-lo em todos os passes.)
	vec4 world = bb * vec4(VERTEX, 1.0);
	if (shadow_pass) {
		float height = world.y - bb[3].y;
		world.xyz -= facing * shadow_push * clamp(height / 0.8, 0.0, 1.0);
	}
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * world;
}

void fragment() {
	vec4 c = texture(albedo_tex, UV);
	// contorno de 1 texel: pixel vazio com vizinho opaco, só com buff ativo
	vec2 texel = 1.0 / vec2(textureSize(albedo_tex, 0));
	float around = max(max(texture(albedo_tex, UV + vec2(texel.x, 0.0)).a, texture(albedo_tex, UV - vec2(texel.x, 0.0)).a),
		max(texture(albedo_tex, UV + vec2(0.0, texel.y)).a, texture(albedo_tex, UV - vec2(0.0, texel.y)).a));
	float edge = step(alpha_cut, around) * (1.0 - step(alpha_cut, c.a)) * step(0.001, buff_outline.a);
	if (c.a < alpha_cut && edge < 0.5) {
		discard;
	}
	ALBEDO = mix(c.rgb * COLOR.rgb, buff_outline.rgb, edge);
	EMISSION = buff_outline.rgb * edge;
	NORMAL_MAP = texture(normal_tex, UV).rgb;
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
}

void light() {
	float ndl = dot(NORMAL, LIGHT);
	float w = clamp((ndl + wrap) / (1.0 + wrap), 0.0, 1.0);
	float d = smoothstep(0.0, terminator_softness, w) * mix(1.0, w, 0.35);
	float shadow = mix(1.0, ATTENUATION, received_shadow);
	// faixa do terminador: máximo onde a luz começa a cair
	float band = w * (1.0 - smoothstep(0.0, terminator_softness, w)) * 4.0;
	vec3 lit = LIGHT_COLOR * shadow;
	DIFFUSE_LIGHT += lit * (d + band * terminator_strength * terminator_tint) / PI;
}
