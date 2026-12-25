shader_type canvas_item;
// Nhuộm màu quần áo người chơi. Ảnh "<dáng>_do": đỏ = độ sáng của áo, xanh lá = nón, xanh dương = quần.
// Màu có alpha = 0 nghĩa là giữ nguyên đồng phục gốc. kiểu: 0 trơn, 1 sọc, 2 ca rô, 3 hoa.
uniform vec4 shirt : source_color = vec4(0.0);
uniform vec4 shirt2 : source_color = vec4(0.0);
uniform int shirt_kind = 0;
uniform vec4 hat : source_color = vec4(0.0);
uniform vec4 hat2 : source_color = vec4(0.0);
uniform int hat_kind = 0;
uniform vec4 pants : source_color = vec4(0.0);

vec3 pattern(vec3 a, vec3 b, int kind, vec2 p) {
	if (kind == 1) return mod(p.y, 4.0) < 2.0 ? a : b;
	if (kind == 2) return mod(p.x, 4.0) < 1.0 || mod(p.y, 4.0) < 1.0 ? b : a;
	if (kind == 3) return mod(p.x + 2.0 * floor(p.y / 3.0), 5.0) < 2.0 && mod(p.y, 3.0) < 2.0 ? b : a;
	return a;
}

void fragment() {
	vec4 m = texture(TEXTURE, UV);
	vec2 p = floor(UV / TEXTURE_PIXEL_SIZE);
	vec4 c = vec4(0.0);
	if (m.a > 0.5) {
		if (m.r > 0.0) c = vec4(pattern(shirt.rgb, shirt2.rgb, shirt_kind, p) * m.r, shirt.a);
		else if (m.g > 0.0) c = vec4(pattern(hat.rgb, hat2.rgb, hat_kind, p) * m.g, hat.a);
		else c = vec4(pants.rgb * m.b, pants.a);
	}
	COLOR = c;
}
