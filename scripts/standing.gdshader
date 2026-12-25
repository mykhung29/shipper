shader_type canvas_item;
// Nhà và cây: khi che mất người chơi (vào hẻm, sau tán cây) thì khoét một lỗ mờ quanh người chơi.
global uniform float player_hidden;  // 0 = đang thấy rõ, 1 = đang bị che; world.gd tính
global uniform vec2 player_iso;
varying vec2 iso;
varying flat float base;

void vertex() {
	iso = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
	base = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).y;
}

void fragment() {
	if (player_hidden > 0.0 && base > player_iso.y + 3.0) {
		vec2 d = floor(iso) - (player_iso - vec2(0.0, 14.0));
		COLOR.a *= mix(1.0, mix(0.1, 1.0, smoothstep(62.0, 92.0, length(d * vec2(0.85, 1.0)))), player_hidden);
	}
}
