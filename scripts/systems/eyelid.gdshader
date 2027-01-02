shader_type canvas_item;
// Shared optical eyelids: guard fatigue and home sleep/wake.
uniform float closure : hint_range(0.0, 1.0) = 0.0;
void fragment() {
 float x = abs(UV.x - .5) * 2.0;
 float aperture = (1.0 - closure) * (.57 - .07*x*x);
 float d = abs(UV.y - .51);
 float lid = smoothstep(aperture-.025, aperture+.025, d);
 COLOR = vec4(0.0, 0.0, 0.0, closure <= .001 ? 0.0 : (closure >= .995 ? 1.0 : lid));
}
