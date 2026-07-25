shader_type canvas_item;

uniform float temperature : hint_range(0.0, 1.0) = 0.0;
uniform vec4 glow_color : source_color = vec4(1.0, 0.02, 0.02, 1.0);
uniform float gray_tolerance : hint_range(0.01, 0.5) = 0.12;

void fragment() {
	vec4 tex = texture(TEXTURE, UV);
	if( abs(tex.r - tex.b) < 0.05 && abs(tex.r - tex.g) < 0.05 ) {
		COLOR = COLOR + vec4(temperature * 0.3, 0.0, 0.0, 0.0);
	}
	else{
		COLOR = tex;
	}
}
