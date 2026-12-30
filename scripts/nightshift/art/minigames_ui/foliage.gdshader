shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;
// Closed, folded geometry: opacity is never discarded, so stems read against the sky.
// UV.y marks flexibility; roots stay put. No CPU animation or texture fetch.
uniform sampler2D canopy_paint:repeat_enable,filter_linear_mipmap;
uniform sampler2D soil_paint:repeat_enable,filter_linear_mipmap;
varying vec3 world_pos;
void vertex(){
 vec3 world=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
 world_pos=world;
 float sway=sin(world.x*0.81+world.z*0.49+TIME*1.35);
 VERTEX.xz+=vec2(.019,.011)*UV.y*sway;
}
void fragment(){
 // Subdued midrib, visible only on leaf blades. No additional sampler.
 float blade=step(.02,UV.x);
 float midrib=1.-smoothstep(.012,.065,abs(UV.x-.5));
 vec3 color=COLOR.rgb*(1.+.055*blade*midrib);
 // Project broad painted leaflet pattern only onto canopy lobes. This
 // breaks up homogeneous round blobs without changing silhouette or adding
 // extra geometry. A separate UV sentinel excludes stems/soil/leaf blades.
 if(abs(UV.x)<.001){
  vec3 pigment=texture(canopy_paint,(world_pos.xy+world_pos.zy*.37)*1.7).rgb;
  float tone=dot(pigment,vec3(.2126,.7152,.0722));
  color*=mix(.80,1.24,smoothstep(.29,.61,tone));
 }
 if(UV.x<-.5){
  vec3 soil=texture(soil_paint,world_pos.xz*1.85).rgb;
  color*=mix(.72,1.28,smoothstep(.15,.72,dot(soil,vec3(.2126,.7152,.0722))));
 }
 ALBEDO=color;
 ROUGHNESS=UV.x<-.5?.98:.74+.16*(1.-UV.y);
 SPECULAR=.19;
}
