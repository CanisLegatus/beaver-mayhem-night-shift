shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;
uniform float opacity : hint_range(0.0, 1.0) = 0.0;
uniform float drift_time = 0.0;
uniform float variation = 0.0;

void fragment() {
 vec2 q = UV - 0.5;
 float wave = 0.14*sin(UV.y*5.2+drift_time*1.35+variation);
 float soft = 1.0-smoothstep(0.08,0.43,length(vec2((q.x-wave)*1.24,q.y)));
 // Rounded rising brush ribbons, rather than high-frequency grain.
 float phase=UV.y*5.7+drift_time*1.16+variation;
 float ribbon=abs(q.x-wave-.09*sin(phase));
 float filaments=.28+.64*(1.-smoothstep(.035,.22,ribbon));
 ALBEDO=mix(vec3(.74,.80,.85),vec3(.99,.88,.71),1.-UV.y);
 ALPHA = opacity * soft * filaments;
}
