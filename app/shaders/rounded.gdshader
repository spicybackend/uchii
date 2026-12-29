shader_type canvas_item;
// A picture cut to a rounded rectangle, cover-fitted, with an optional rim
// and a soft shade on the left for text and logos to sit on.

uniform vec2 size = vec2(100.0);
uniform float radius = 20.0;
uniform float rim = 0.0;
uniform vec4 rim_color : source_color = vec4(1.0);
uniform float shade = 0.0;
varying vec2 at;

void vertex() {
	at = UV * size;
}

void fragment() {
	vec2 tex = 1.0 / TEXTURE_PIXEL_SIZE;
	float fit = max(size.x / tex.x, size.y / tex.y);
	vec2 uv = (at - size * 0.5) / (tex * fit) + 0.5;
	vec4 c = texture(TEXTURE, uv);
	c.rgb = mix(c.rgb, vec3(0.04, 0.03, 0.06), shade * (1.0 - smoothstep(0.0, 0.62, UV.x)));
	vec2 q = abs(at - size * 0.5) - size * 0.5 + radius;
	float d = length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - radius;
	float w = max(fwidth(d), 0.0001);
	if (rim > 0.0) {
		c = mix(c, rim_color, smoothstep(-w, w, d + rim));
	}
	COLOR = vec4(c.rgb, c.a * COLOR.a * (1.0 - smoothstep(-w, w * 0.5, d)));
}
