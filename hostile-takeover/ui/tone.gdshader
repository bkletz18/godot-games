shader_type canvas_item;
// Three tones only: ink, blood and bone. For the title, boss intros, the death screen and the small portraits.
// screen = true reads the picture behind this rectangle (the world), false the node's own texture.
uniform vec4 ink : source_color = vec4(0.043, 0.031, 0.035, 1.0);
uniform vec4 blood : source_color = vec4(0.702, 0.125, 0.184, 1.0);
uniform vec4 bone : source_color = vec4(0.89, 0.796, 0.651, 1.0);
uniform float lo = 0.2;          // darker than this is ink
uniform float hi = 0.46;         // brighter than this is bone
uniform float cells = 0.0;       // above 0: the picture is cut into this many big pixels across
uniform float dots = 0.5;        // rough dots where two tones meet
uniform float amount = 1.0;      // 0 leaves the picture as it is
uniform float fade = 1.0;
uniform bool screen = false;
uniform sampler2D back : hint_screen_texture, filter_nearest;

void fragment() {
	vec2 uv = screen ? SCREEN_UV : UV;
	vec2 grid = FRAGCOORD.xy / 3.0;
	if (cells > 0.0) {
		vec2 n = vec2(cells, cells * (screen ? SCREEN_PIXEL_SIZE.x / SCREEN_PIXEL_SIZE.y : TEXTURE_PIXEL_SIZE.x / TEXTURE_PIXEL_SIZE.y));
		grid = uv * n;
		uv = (floor(grid) + 0.5) / n;
	}
	vec4 t = screen ? textureLod(back, uv, 0.0) : texture(TEXTURE, uv);
	float l = dot(t.rgb, vec3(0.299, 0.587, 0.114));
	vec2 cell = floor(grid);
	l += (mod(cell.x + cell.y, 2.0) - 0.5) * dots * 0.1;
	vec3 c = l < lo ? ink.rgb : (l < hi ? blood.rgb : bone.rgb);
	float a = screen ? 1.0 : step(0.5, t.a);
	COLOR = vec4(mix(t.rgb, c, amount), a * fade);
}
