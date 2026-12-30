shader_type spatial;
render_mode blend_mix,cull_disabled,depth_draw_never,shadows_disabled;
uniform float watch_seconds;
uniform float wetness;
uniform float rain_amount;
uniform float flash;
uniform bool broad_wetness=false;
uniform float lamp_power=0.;
uniform int lamp_mask=0;
uniform sampler2D reflected_sky_atlas : filter_linear, repeat_disable;
uniform bool sky_atlas_bound=false;
uniform float sky_darkness=0.;
varying float patch_id;
varying vec3 world_pos;
void vertex(){patch_id=float(INSTANCE_ID);world_pos=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;}
// Mobile approximation of specular reflection of the real, fixed practicals.
// No painted light blob: response depends on view ray, source distance and
// angle, and source power. Blackout explicitly zeros the reflected radiance.
float lamp_reflect(vec3 p,vec3 r,vec3 source,float strength) {
 vec3 delta=source-p;
 float d2=max(dot(delta,delta),.25);
 float angle=max(dot(r,normalize(delta)),0.);
 float lobe=pow(angle,14.)*.53+pow(angle,58.)*.47;
 return lobe*strength/(1.+d2*.09);
}
void fragment(){
 vec2 p=2.*(UV-vec2(.5));float theta=atan(p.y,p.x);
 float shore=length(p*vec2(.94,1.05))+.11*sin(3.*theta+patch_id)+.045*cos(7.*theta-patch_id)+.026*sin(13.*theta+patch_id*.8);
 float flood=mix(.32,1.,sqrt(clamp(wetness,0.,1.)));
 float edge=1.-smoothstep(.72,.96,shore/flood);
 // Two migrating circular wave fields, per pond phase, flattened by drying.
 vec2 q=world_pos.xz;
 vec2 center_a=vec2(.12,-.14)+.13*vec2(sin(patch_id),cos(patch_id));
 vec2 center_b=vec2(-.26,.24)+.17*vec2(cos(patch_id*1.7),sin(patch_id*1.3));
 float phase_a=28.*length(p-center_a)-watch_seconds*15.+patch_id;
 float phase_b=42.*length(p-center_b)-watch_seconds*17.6+patch_id*2.7;
 float ripple=.63*sin(phase_a)+.37*sin(phase_b);
 vec2 slope=(normalize(p-center_a+vec2(.001))*cos(phase_a)*.014+normalize(p-center_b+vec2(.001))*cos(phase_b)*.009)*rain_amount;
 vec3 n=normalize(vec3(slope.x,1.,slope.y));
 vec3 view_dir=normalize(CAMERA_POSITION_WORLD-world_pos);
 vec3 reflection=reflect(-view_dir,n);
 float fresnel=.14+.86*pow(1.-clamp(dot(view_dir,n),0.,1.),4.);
 // Read the same cached astronomical cloud atlas used for the real sky;
 // a single texture lookup, never SSR, another camera or a sky redraw.
 vec3 sky=mix(vec3(.44,.55,.69),vec3(.055,.105,.23),sky_darkness);
 if (sky_atlas_bound) {
  vec2 oct=.5+.5*reflection.xz/max(abs(reflection.x)+abs(reflection.y)+abs(reflection.z),.001);
  vec4 atlas=texture(reflected_sky_atlas,oct);
  vec3 radiance=(exp2(atlas.rgb*log2(46.))-1.)/45.;
  sky=vec3(1.)-exp(-radiance*mix(8.,6.,sky_darkness));
  sky+=mix(vec3(.025,.038,.071),vec3(.034,.079,.161),1.-max(reflection.y,0.))*sky_darkness*(1.-atlas.a*.36);
  // Keep the same encoded/decoded colors in both renderer families.
  if (OUTPUT_IS_SRGB) {sky=sqrt(max(sky,vec3(0.)));}
 }

 // Underlying actual pavement stays readable; no opaque ink patches.
 ALBEDO=mix(vec3(.16,.23,.31),vec3(.24,.34,.43),rain_amount*.30);
 ROUGHNESS=clamp(.15+.12*rain_amount+.025*ripple*rain_amount,.10,.38);
 METALLIC=.02;SPECULAR=.72;
 float g=((lamp_mask & 1) != 0 ? lamp_reflect(world_pos,reflection,vec3(2.36,3.35,-9.55),.94) : 0.);
 g+=((lamp_mask & 4) != 0 ? lamp_reflect(world_pos,reflection,vec3(5.18,2.31,-18.43),.60) : 0.);
 g+=((lamp_mask & 2) != 0 ? lamp_reflect(world_pos,reflection,vec3(-7.21,3.70,-19.58),.68) : 0.);
 g+=((lamp_mask & 8) != 0 ? lamp_reflect(world_pos,reflection,vec3(7.21,3.70,-19.58),.68) : 0.);
 g+=((lamp_mask & 16) != 0 ? lamp_reflect(world_pos,reflection,vec3(-6.37,2.41,.135),.65) : 0.);
 g+=((lamp_mask & 32) != 0 ? lamp_reflect(world_pos,reflection,vec3(6.37,2.41,-1.005),.65) : 0.);
 // The independently switched service door practical is also visible from the rear court.
 g+=((lamp_mask & 64) != 0 ? lamp_reflect(world_pos,reflection,vec3(0.,2.025,-.71),.35) : 0.);
 // Natural sky cannot be turned off; only actual switched lamps contribute amber.
 vec3 warm=vec3(1.,.58,.22)*g*lamp_power*1.72;
 vec3 cool=sky*(.25+.75*fresnel)*(.73+.20*ripple*rain_amount);
 EMISSION=(warm+cool+flash*vec3(.14,.20,.30))*wetness;
 ALPHA=edge*wetness*(.24+.42*fresnel+.30*clamp(g*lamp_power,0.,1.));
 NORMAL_MAP=vec3(.5+.045*ripple*rain_amount,.5+.025*cos(ripple*3.)*rain_amount,1.);
 NORMAL_MAP_DEPTH=.25;
}
