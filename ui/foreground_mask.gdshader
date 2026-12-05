shader_type canvas_item;
// МАСКА ДЛЯ ПЕРЕДНЕГО ПЛАНА: вырезает полосу травы над ямой.
//
// Передний план едет быстрее мира (motion_scale.x = 1.35), поэтому «дырку» под яму нельзя
// нарисовать в текстуре — она бы уехала вместе со слоем. Вместо этого каждый кадр из
// ui/foreground.gd приходят экранные координаты ямы, и шейдер гасит там пиксели.
//
// FRAGCOORD — координата пикселя на экране, поэтому сравнение идёт с тем, что видно.

uniform float pit_left = -10000.0;
uniform float pit_right = -10000.0;
// Мягкость краёв выреза, пиксели.
uniform float feather = 12.0;
// Насколько вырез УЖЕ ямы: трава нависает над краем провала.
uniform float pit_inset = 26.0;

void fragment() {
	float x = FRAGCOORD.x;
	// 1.0 внутри ямы, 0.0 снаружи, с плавными краями
	float l = pit_left + pit_inset;
	float r = pit_right - pit_inset;
	float inside = smoothstep(l - feather, l + feather, x)
		* (1.0 - smoothstep(pit_right - feather, pit_right + feather, x));
	COLOR.a *= 1.0 - inside;
}
