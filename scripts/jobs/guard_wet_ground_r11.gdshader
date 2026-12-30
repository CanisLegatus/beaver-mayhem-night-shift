shader_type spatial;
render_mode unshaded,blend_mix,cull_disabled,depth_draw_never,shadows_disabled;
uniform float watch_seconds;
uniform float wetness;
uniform float rain_amount;
uniform float flash;
uniform bool broad_wetness=false;
uniform float lamp_power=0.;
uniform int lamp_mask=0;
uniform vec3 west_fixture_point=vec3(-6.265,1.905,-.60);
uniform sampler2D reflected_sky_atlas : filter_linear, repeat_disable;
uniform bool sky_atlas_bound=false;
uniform float sky_darkness=0.;
varying float patch_id;
varying vec3 world_pos;
void vertex(){patch_id=float(INSTANCE_ID);world_pos=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;}
// Mobile approximation of specular reflection of the real, fixed practicals.
// No painted light blob: response depends on view ray, source distance and
// angle, and source power. Blackout explicitly zeros the reflected radiance.
float lamp_reflect(vec3 p,vec3 r,vec3 eye,vec3 source,float strength) {
 vec3 delta=source-p;
 float d2=max(dot(delta,delta),.25);
 float angle=max(dot(r,normalize(delta)),0.);
 // Exact image of the lamp mirrored across this physical paving plane.
 // A rough wet surface stretches the glint radially rather than painting
 // a fixed circular glow around the fixture.
 float eye_h=max(.06,eye.y-p.y);
 float lamp_h=max(.06,source.y-p.y);
 vec2 hit=mix(eye.xz,source.xz,eye_h/(eye_h+lamp_h));
 vec2 axis=normalize(source.xz-eye.xz+vec2(.0001));
 vec2 side=vec2(-axis.y,axis.x);
 vec2 diff=p.xz-hit;
 float span=clamp(sqrt(d2)*.37,.78,2.4);
 float a=dot(diff,axis)/span;
 float b=dot(diff,side)/(.27+span*.26);
 float streak=exp2(-2.8*(a*a+b*b));
 // Broad rough microfacet tail matters when the exact mirror image is
 // below the camera frame. It still depends on reflected view angle and
 // fades with real source distance; never a fixed painted puddle light.
 float lobe=pow(angle,2.4)*.43+pow(angle,23.)*.28+streak*1.13;
 return lobe*strength/(1.+d2*.10);
}
void fragment(){
 // Respect the actual roof interior and existing rain-field extent, even
 // when a large imported paving triangle continues underneath the cabin.
 if (broad_wetness && ((abs(world_pos.x)<2.78 && world_pos.z>-4.48 && world_pos.z<-.88) || abs(world_pos.x)>9. || world_pos.z< -20. || world_pos.z>5.8)) discard;
 vec2 p=broad_wetness?2.*(fract(world_pos.xz*vec2(.52,.43))-.5):2.*(UV-vec2(.5));float theta=atan(p.y,p.x);
 float shore=length(p*vec2(.94,1.05))+.11*sin(3.*theta+patch_id)+.045*cos(7.*theta-patch_id)+.026*sin(13.*theta+patch_id*.8);
 float flood=mix(.32,1.,sqrt(clamp(wetness,0.,1.)));
 float edge=1.-smoothstep(.72,.96,shore/flood);
 // Coherent irregular pools between dry/wet concrete islands. Most of the
 // shallow film remains thin; pooled pixels become clear and much darker
 // when the reflected hemisphere has no lamp or bright sky.
 float field=sin(world_pos.x*2.35+sin(world_pos.z*1.12))*cos(world_pos.z*1.41+cos(world_pos.x*.83));
 field+=.28*sin(world_pos.x*3.67-world_pos.z*2.51);
 float film_mask=smoothstep(.04,.48,field);
 if (broad_wetness) edge=mix(.13,.96,film_mask);
 // Two migrating circular wave fields, per pond phase, flattened by drying.
 vec2 q=world_pos.xz;
 vec2 center_a=vec2(.12,-.14)+.13*vec2(sin(patch_id),cos(patch_id));
 vec2 center_b=vec2(-.26,.24)+.17*vec2(cos(patch_id*1.7),sin(patch_id*1.3));
 float phase_a=28.*length(p-center_a)-watch_seconds*15.+patch_id;
 float phase_b=42.*length(p-center_b)-watch_seconds*17.6+patch_id*2.7;
 float ripple=.63*sin(phase_a)+.37*sin(phase_b);
 vec2 slope=(normalize(p-center_a+vec2(.001))*cos(phase_a)*.026+normalize(p-center_b+vec2(.001))*cos(phase_b)*.014)*rain_amount;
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

 float g=((lamp_mask & 1) != 0 && world_pos.z < -3. ? lamp_reflect(world_pos,reflection,CAMERA_POSITION_WORLD,vec3(2.36,3.35,-9.55),.94) : 0.);
 g+=((lamp_mask & 4) != 0 && world_pos.z < -3. ? lamp_reflect(world_pos,reflection,CAMERA_POSITION_WORLD,vec3(5.18,2.31,-18.43),.60) : 0.);
 g+=((lamp_mask & 2) != 0 && world_pos.z < -3. ? lamp_reflect(world_pos,reflection,CAMERA_POSITION_WORLD,vec3(-7.21,3.70,-19.58),.68) : 0.);
 g+=((lamp_mask & 8) != 0 && world_pos.z < -3. ? lamp_reflect(world_pos,reflection,CAMERA_POSITION_WORLD,vec3(7.21,3.70,-19.58),.68) : 0.);
 g+=((lamp_mask & 16) != 0 && world_pos.z > -5. ? lamp_reflect(world_pos,reflection,CAMERA_POSITION_WORLD,west_fixture_point,.86) : 0.);
 g+=((lamp_mask & 32) != 0 && world_pos.z > -5. ? lamp_reflect(world_pos,reflection,CAMERA_POSITION_WORLD,vec3(6.37,2.41,-1.005),.65) : 0.);
 // The independently switched service door practical is also visible from the rear court.
 g+=((lamp_mask & 64) != 0 && world_pos.z > -5. ? lamp_reflect(world_pos,reflection,CAMERA_POSITION_WORLD,vec3(0.,2.025,-.71),.35) : 0.);
 // Natural sky cannot be turned off; only actual switched lamps contribute amber.
 vec3 warm=vec3(1.,.51,.13)*g*lamp_power*2.35;
 // Reflected surface is a distinct optical layer, not a fully illuminated
 // diffuse material. Broken broad lobes show the warm paint over real cool sky.
 // Preserve saturation and highlight rolloff instead of clipping to yellow-white.
 warm*=(.87+.23*ripple*rain_amount)*(broad_wetness?mix(.58,1.18,film_mask):1.10);
 warm/=1.+.42*max(warm.r,max(warm.g,warm.b));
 vec3 pool_blue=mix(vec3(.39,.51,.64),vec3(.045,.13,.245),sky_darkness);
 vec3 cool=mix(pool_blue,sky,.68)*(.59+.48*fresnel)*(.92+.13*ripple*rain_amount);
 float depth=broad_wetness?edge*.81:edge;
 float reflected_lamp=clamp(g*lamp_power,0.,1.);
 float reflection_alpha;
 if (broad_wetness) {
  // Deep patches visibly reflect sky and gold, thin surrounding concrete
  // keeps its ordinary PBR scuff. Do not mix a blue veil over the entire yard.
  reflection_alpha=wetness*(mix(.09,.74,film_mask)*(.69+.31*fresnel)
    +reflected_lamp*.55*mix(.22,1.,film_mask));
 } else {
  reflection_alpha=edge*wetness*(.76+.18*fresnel+.35*reflected_lamp);
 }
 ALBEDO=clamp(warm+cool+flash*vec3(.14,.20,.30),vec3(0.),vec3(1.));
 ALPHA=clamp(reflection_alpha,0.,.94);
}
