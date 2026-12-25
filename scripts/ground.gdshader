shader_type canvas_item;
// Mặt đất isometric: đọc loại ô từ "grid", lấy vật liệu từ "mats", tự thêm bó vỉa, vạch đường, bóng nhà.
uniform sampler2D mats : filter_nearest;   // 384 x (192 * số vật liệu)
uniform sampler2D grid : filter_nearest;   // R = loại ô, G = chiều cao công trình, B = độ sáng đèn đường
uniform vec2 grid_size;
uniform float margin;                       // số ô đệm quanh bản đồ
uniform vec4 lawn;                          // thảm cỏ bầu dục trước Dinh: tâm, bán kính
uniform float sunlight = 1.0;
uniform float lamplight = 0.0;             // 1 = đèn đường đang bật
varying vec2 iso;

const int GRASS = 0, COBBLE = 1, ASPHALT = 2, ALLEY = 3, WATER = 4, PLAZA = 5, FIELD = 6, BRICK = 7, CURB = 8, FLOWER = 9;

void vertex() { iso = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy; }

vec4 cell(vec2 w) {
	vec2 c = clamp(floor(w / 16.0) + margin, vec2(0.0), grid_size - 1.0);
	return texelFetch(grid, ivec2(c), 0) * 255.0;
}
float lamps(vec2 w) {   // nội suy giữa bốn ô để quầng sáng không bị vuông
	vec2 u = w - 8.0, f = fract(u / 16.0);
	return mix(mix(cell(u).b, cell(u + vec2(16, 0)).b, f.x), mix(cell(u + vec2(0, 16)).b, cell(u + vec2(16, 16)).b, f.x), f.y) / 255.0;
}
int kind(vec2 w) { return int(cell(w).r + 0.5); }
bool is_road(int t) { return (t >= 4 && t <= 8) || (t >= 15 && t <= 19); }
bool is_water(int t) { return t == 10 || t == 11; }
bool any_road(vec2 w, float d) { return is_road(kind(w + vec2(d, 0))) || is_road(kind(w - vec2(d, 0))) || is_road(kind(w + vec2(0, d))) || is_road(kind(w - vec2(0, d))); }
bool any_side(vec2 w, float d) { return !is_road(kind(w + vec2(d, 0))) || !is_road(kind(w - vec2(d, 0))) || !is_road(kind(w + vec2(0, d))) || !is_road(kind(w - vec2(0, d))); }

vec3 mat(int m, vec2 q) {
	vec2 u = mod(q, vec2(384.0, 192.0));
	return texelFetch(mats, ivec2(int(u.x), int(u.y) + m * 192), 0).rgb;
}
float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float noise(vec2 p) {
	vec2 i = floor(p), f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}

void fragment() {
	vec2 q = floor(iso) + 0.5;
	vec2 w = vec2(q.x / 1.5 + q.y / 0.75, q.y / 0.75 - q.x / 1.5) * 0.5;
	int t = kind(w);
	vec2 f = mod(w, 16.0);
	vec3 white = vec3(0.84, 0.83, 0.78) * (0.8 + 0.25 * noise(w * 0.9));
	vec3 c;
	if (is_road(t)) {
		c = mat(ASPHALT, q);
		bool wear = noise(w * 0.6) > 0.16;
		if (any_side(w, 2.2)) c *= 0.7;
		else if (any_side(w, 6.6) && !any_side(w, 5.2) && wear) c = white;
		vec3 yellow = vec3(0.86, 0.64, 0.14) * (0.85 + 0.2 * noise(w * 0.9));  // vạch đôi vàng tim đường
		if (t == 5 && (abs(f.y - 11.6) < 0.8 || abs(f.y - 14.8) < 0.8) && wear) c = yellow;
		if (t == 6 && (abs(f.x - 11.6) < 0.8 || abs(f.x - 14.8) < 0.8) && wear) c = yellow;
		// vạch chia làn mờ hơn vạch tim đường
		if (t == 15 && abs(f.y - 8.0) < 0.7 && mod(w.x, 48.0) < 14.0 && wear) c = mix(c, white, 0.7);
		if (t == 16 && abs(f.x - 8.0) < 0.7 && mod(w.y, 48.0) < 14.0 && wear) c = mix(c, white, 0.7);
		// chỗ đậu xe buýt: nền xanh lá, vạch vàng ziczac
		if (t == 17 || t == 18) {
			bool h = t == 17;
			vec2 across = h ? vec2(0, 1) : vec2(1, 0);
			vec2 run = h ? vec2(1, 0) : vec2(0, 1);
			float v = 0.0;   // khoảng cách tới lề
			for (int i = 1; i < 32; i++) { if (!is_road(kind(w + across * float(i))) || !is_road(kind(w - across * float(i)))) { v = float(i); break; } }
			float u = dot(w, run);
			if (v > 2.0 && v < 25.0) {
				c = mix(c, vec3(0.13, 0.40, 0.30), 0.82) * (0.88 + 0.2 * noise(w * 0.7));
				float tri = abs(mod(u, 64.0) / 32.0 - 1.0);
				bool tip = kind(w + run * 5.0) != t || kind(w - run * 5.0) != t;
				if ((abs(v - mix(22.0, 5.0, tri)) < 1.5 || (tip && v > 4.0 && v < 23.0)) && noise(w * 0.8) > 0.12) c = vec3(0.86, 0.66, 0.16);
			}
		}
		// quảng trường nhựa trước chợ: vạch liền ngăn với đường xe chạy, vạch chéo chỗ đậu
		if (t == 19 && wear) {
			int l = kind(w - vec2(2.4, 0)), r = kind(w + vec2(2.4, 0));
			if ((is_road(l) && l != 19) || (is_road(r) && r != 19)) c = mix(c, white, 0.85);
			else if (noise(w * 0.02 + 9.0) > 0.72 && mod(w.x + w.y, 22.0) < 1.4) c = mix(c, white, 0.35);
		}
		// vạch dừng trước lối qua đường, chỉ nửa đường bên phải theo chiều chạy
		if (t != 7 && t != 8 && wear) {
			if ((kind(w + vec2(16, 0)) == 8 && !is_road(kind(w + vec2(0, 48))) && f.x > 9.0 && f.x < 12.0)
				|| (kind(w - vec2(16, 0)) == 8 && !is_road(kind(w - vec2(0, 48))) && f.x > 4.0 && f.x < 7.0)
				|| (kind(w + vec2(0, 16)) == 7 && !is_road(kind(w - vec2(48, 0))) && f.y > 9.0 && f.y < 12.0)
				|| (kind(w - vec2(0, 16)) == 7 && !is_road(kind(w + vec2(48, 0))) && f.y > 4.0 && f.y < 7.0)) c = white;
		}
		if (t == 7 && mod(w.x, 8.0) < 4.4 && f.y > 2.0 && f.y < 14.0 && wear) c = white;
		if (t == 8 && mod(w.y, 8.0) < 4.4 && f.x > 2.0 && f.x < 14.0 && wear) c = white;
	} else if (is_water(t)) {
		c = mat(WATER, q + vec2(floor(TIME * 5.0), floor(sin(TIME * 0.7) * 3.0)));
		if (!is_water(kind(w - vec2(5.0, 0))) || !is_water(kind(w - vec2(0, 5.0)))) c = mat(CURB, q) * 0.42;
	} else {
		int m = GRASS;
		if (t == 3) m = COBBLE; else if (t == 9) m = ALLEY; else if (t == 12) m = PLAZA; else if (t == 13) m = FIELD; else if (t == 2) m = FLOWER;
		float oval = length((w - lawn.xy) / lawn.zw);  // bo tròn đường vòng, dữ liệu ô vuông chỉ gần đúng
		if (oval < 1.12 && (t <= 2 || t == 9)) {
			bool gate = abs(w.x - lawn.x) < 48.0 && w.y < lawn.y;
			m = oval < 0.76 ? GRASS : (oval < 1.0 || gate ? ALLEY : GRASS);
		}
		if (any_road(w, 3.4)) { c = mat(CURB, q) * 1.12; }
		else if (t == 3 && any_road(w, 8.2)) c = mat(BRICK, q);
		else c = mat(m, q);
		if (abs(oval - 0.76) < 0.011) c = mat(CURB, q) * 1.1;
		if (is_water(kind(w + vec2(4.0, 0)))) c = mat(CURB, q) * 1.15;
		// lá rụng
		vec2 lf = floor(q / 2.0);
		if (hash(lf) > 0.9975 && noise(w * 0.03) > 0.45) c = mix(vec3(0.55, 0.42, 0.16), vec3(0.42, 0.45, 0.18), hash(lf + 7.0));
	}
	// bóng nhà: đi ngược về phía mặt trời, gặp công trình đủ cao thì nằm trong bóng
	float sh = 0.0;
	for (int i = 1; i < 15; i++) {
		float s = float(i) * 5.5;
		if (cell(w + vec2(-0.504, 0.864) * s).g > s * 1.2) { sh = 1.0; break; }
	}
	c *= mix(vec3(1.0), vec3(0.56, 0.6, 0.74), sh * sunlight);
	// nắng loang lổ
	c *= mix(1.0, 0.84 + 0.3 * smoothstep(0.35, 0.65, noise(w * 0.035) * 0.65 + noise(w * 0.11) * 0.35), 0.8 * sunlight);
	// đèn đường ban đêm: vàng ấm, nhựa đường tối màu nên cộng thêm một chút cho thấy vệt sáng
	float lit = lamps(w) * lamplight;
	c = c * (1.0 + lit * vec3(1.05, 0.72, 0.18)) + lit * vec3(0.085, 0.055, 0.015);
	COLOR = vec4(c, 1.0);
}
