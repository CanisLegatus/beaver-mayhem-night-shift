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
 ALBEDO=COLOR.rgb;
 ROUGHNESS=.74+.16*(1.-UV.y);
 SPECULAR=.26;
}
