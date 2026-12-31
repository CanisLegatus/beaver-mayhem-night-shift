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
 // Hand-painted blade tint: narrow warm midrib, subtle diagonal
 // secondary veins and shaded edges. No new texture read.
 float blade=step(.02,UV.x)*(1.-step(1.,UV.x));
 float u=abs(UV.x-.5);
 float t=clamp(UV.y/.85,0.,1.);
 float midrib=1.-smoothstep(.012,.065,u);
 float vein=1.-smoothstep(.015,.065,abs(fract((t-u*.73)*4.0+.5)-.5));
 vein*=smoothstep(.075,.16,u)*(1.-smoothstep(.30,.43,u));
 float edge=smoothstep(.33,.43,u);
 vec3 color=COLOR.rgb*(1.+blade*(.115*midrib+.060*vein-.07*edge));
 float petal=step(1.9,UV.x)*(1.-step(2.97,UV.x));
 color*=1.+petal*.075*smoothstep(.25,.42,abs(UV.x-2.5));
 // Project broad painted leaflet pattern only onto canopy lobes. This
 // breaks up homogeneous round blobs without changing silhouette or adding
 // extra geometry. A separate UV sentinel excludes stems/soil/leaf blades.
 if(abs(UV.x)<.001){
  vec3 pigment=texture(canopy_paint,(world_pos.xy+world_pos.zy*.37)*.73).rgb;
  float tone=dot(pigment,vec3(.2126,.7152,.0722));
  color*=mix(.87,1.15,smoothstep(.29,.61,tone));
 }
 if(UV.x<-.5){
  vec3 soil=texture(soil_paint,world_pos.xz*1.85).rgb;
  color*=mix(.72,1.28,smoothstep(.15,.72,dot(soil,vec3(.2126,.7152,.0722))));
 }
 ALBEDO=color;
 ROUGHNESS=UV.x<-.5?.98:mix(.74+.16*(1.-UV.y),.70,petal);
 SPECULAR=mix(.19,.27,petal);
}
