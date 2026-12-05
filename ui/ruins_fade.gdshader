shader_type canvas_item;
// РУИНЫ: мягкое размытие + прозрачность. Силуэты становятся «дальним планом в дымке»,
// а не чёрными наклейками поверх сцены.
//
// Почему шейдером, а не размытой картинкой: исходник res://Sprites/background/ruins.png
// остаётся резким и его можно перерисовывать; силу размытия и прозрачность крутим здесь.

uniform float blur : hint_range(0.0, 16.0) = 2.4;
uniform float alpha : hint_range(0.0, 1.0) = 0.45;
uniform vec4 tint : source_color = vec4(0.46, 0.42, 0.58, 1.0);

void fragment() {
	vec2 t = TEXTURE_PIXEL_SIZE * blur;
	vec4 c = texture(TEXTURE, UV) * 0.24;
	c += texture(TEXTURE, UV + vec2(t.x, 0.0)) * 0.12;
	c += texture(TEXTURE, UV - vec2(t.x, 0.0)) * 0.12;
	c += texture(TEXTURE, UV + vec2(0.0, t.y)) * 0.12;
	c += texture(TEXTURE, UV - vec2(0.0, t.y)) * 0.12;
	c += texture(TEXTURE, UV + t) * 0.07;
	c += texture(TEXTURE, UV - t) * 0.07;
	c += texture(TEXTURE, UV + vec2(t.x, -t.y)) * 0.07;
	c += texture(TEXTURE, UV + vec2(-t.x, t.y)) * 0.07;
	COLOR = vec4(c.rgb * tint.rgb, c.a * alpha);
}
