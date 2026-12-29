/** @resolution */
uniform vec2 u_resolution;
/**
 * @label Ground
 * @color
 * @default #F6EFE9
 */
uniform vec3 u_bg;
/**
 * @label Dot
 * @color
 * @default #E0D2C6
 */
uniform vec3 u_dot;
/**
 * @label Spacing
 * @default 26
 * @range 8, 80
 */
uniform float u_space;
/**
 * @label Radius
 * @default 1.7
 * @range 0.5, 6
 */
uniform float u_radius;
void main(){
  vec2 p=mod(gl_FragCoord.xy,u_space)-u_space*0.5;
  float d=length(p);
  float a=1.0-smoothstep(u_radius-0.7,u_radius+0.7,d);
  gl_FragColor=vec4(mix(u_bg,u_dot,a),1.0);
}
