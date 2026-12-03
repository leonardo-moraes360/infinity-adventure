shader_type spatial;
// Tufo de capim/flores em pixel art: corte binário no alfa e balanço de vento que
// cresce da base (parada) para a ponta.
render_mode cull_disabled;

uniform sampler2D tex : source_color, filter_nearest;
uniform float wind_strength = 0.05;
uniform float wind_speed = 1.6;

void vertex() {
	vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float tip = 1.0 - UV.y;
	float gust = sin(TIME * wind_speed + w.x * 0.7 + w.z * 0.45) + 0.4 * sin(TIME * 2.9 + w.x * 1.9);
	VERTEX.x += gust * wind_strength * tip;
}

void fragment() {
	vec4 c = texture(tex, UV);
	if (c.a < 0.5) {
		discard;
	}
	ALBEDO = c.rgb;
	ROUGHNESS = 1.0;
	NORMAL = (VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz;
}
