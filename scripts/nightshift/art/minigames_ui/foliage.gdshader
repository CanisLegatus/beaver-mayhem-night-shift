shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;
// Closed, folded geometry: opacity is never discarded, so stems read against the sky.
// UV.y marks flexibility; roots stay put. No CPU animation or texture fetch.
void vertex(){
 vec3 world=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
 float sway=sin(world.x*0.81+world.z*0.49+TIME*1.35);
 VERTEX.xz+=vec2(.019,.011)*UV.y*sway;
}
void fragment(){
 // Subdued midrib, visible only on leaf blades. No additional sampler.
 float blade=step(.02,UV.x);
 float midrib=1.-smoothstep(.012,.065,abs(UV.x-.5));
 ALBEDO=COLOR.rgb*(1.+.055*blade*midrib);
 ROUGHNESS=.74+.16*(1.-UV.y);
 SPECULAR=.19;
}
