shader_type spatial;
render_mode unshaded,blend_mix,cull_disabled,depth_draw_never,shadows_disabled;
uniform float watch_seconds;
uniform float wetness;
uniform float rain_amount;
uniform float flash;
uniform bool broad_wetness=false;
uniform float lamp_power=0.;
uniform int lamp_mask=0;
uniform bool portable_beam=false;
uniform vec3 west_fixture_point=vec3(-6.265,1.905,-.60);
uniform sampler2D reflected_sky_atlas : filter_linear, repeat_disable;
uniform bool sky_atlas_bound=false;
uniform sampler2D wet_pool_map : filter_linear, repeat_disable;
uniform bool pool_map_bound=false;
uniform float sky_darkness=0.;
varying float patch_id;
varying vec3 world_pos;
void vertex(){patch_id=float(INSTANCE_ID);world_pos=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;}

// Deterministic independent raindrop impacts on the HORIZONTAL WORLD X/Z plane.
// The expanding ring radius is in metres, not stretched/rotated mesh UVs.
// Each impact stays within its cell with a margin greater than its maximum
// radius; this removes discontinuities and seams between rain cells.
vec2 hash2(vec2 p){
 vec3 a=fract(vec3(p.xyx)*vec3(.1031,.1030,.0973));
 a+=dot(a,a.yzx+33.33);
 return fract((a.xx+a.yz)*a.zy);
}
vec3 world_ring(vec2 q,float cell_size,float seed,float max_radius,float aa){
 vec2 cell=floor(q/cell_size);
 vec2 h=hash2(cell+vec2(seed,seed*.31));
 vec2 center=(cell+.27+.46*h)*cell_size;
 float phase=fract(watch_seconds*(1.18+.82*h.x)+h.y+seed*.17);
 float r=mix(.018,max_radius,phase);
 vec2 rel=q-center;
 float radius=length(rel);
 float dist=radius-r;
 float width=.009+.010*phase;
 float life=smoothstep(.0,.08,phase)*(1.-smoothstep(.68,1.,phase));
 float active=step(h.y,clamp(rain_amount*1.1,0.,1.));
 float band=(1.-smoothstep(width,width+aa,abs(dist)))*life*active;
 float envelope=(1.-smoothstep(.005,.046,abs(dist)))*life*active;
 // Surface height wave derivative: negative gradient is the actual normal.
 vec2 outward=rel/max(radius,.005);
 vec2 normal_slope=-outward*clamp(dist/.021,-1.,1.)*envelope*.045;
 return vec3(normal_slope,band);
}

// Local optical response of an actual switched lamp, mirrored horizontally.
// Restrict the long axis to the eye-to-light projection, not screen UV.
float lamp_reflect(vec3 p,vec3 r,vec3 eye,vec3 source,float strength) {
 vec3 delta=source-p;
 float d2=max(dot(delta,delta),.25);
 float angle=max(dot(r,normalize(delta)),0.);
 float eye_h=max(.06,eye.y-p.y);
 float lamp_h=max(.06,source.y-p.y);
 vec2 hit=mix(eye.xz,source.xz,eye_h/(eye_h+lamp_h));
 vec2 axis=normalize(source.xz-eye.xz+vec2(.0001));
 vec2 side=vec2(-axis.y,axis.x);
 vec2 diff=p.xz-hit;
 float span=clamp(sqrt(d2)*.30,.65,2.1);
 float a=dot(diff,axis)/span;
 float b=dot(diff,side)/(.12+span*.18);
 float streak=exp2(-3.2*(a*a+b*b));
 float a2=angle*angle; float a4=a2*a2; float a8=a4*a4; float a16=a8*a8;
 float lobe=a4*angle*.19+a16*a8*a4*.55+streak*.79;
 return lobe*strength/(1.+d2*.10);
}

float beam_at(vec3 p,vec3 camera_pos,mat4 camera_basis){
 if (!portable_beam) return 0.;
 // Same camera-local offset/axis as the physical SpotLight3D on the hand.
 vec3 forward=-normalize(camera_basis[2].xyz);
 vec3 origin=camera_pos+camera_basis[0].xyz*.195-camera_basis[1].xyz*.160+forward*.450;
 vec3 d=p-origin;
 float range=length(d);
 float angle=dot(d/max(range,.001),forward);
 return smoothstep(.9135,.973,angle)*(1.-smoothstep(13.,18.,range))/(1.+range*range*.075);
}

void fragment(){
 // Geometry is copied from the actual paving triangles, not a huge plane.
 // Exclude the roof interior and outside the authored rain-field extent.
 if (broad_wetness && ((abs(world_pos.x)<2.78 && world_pos.z>-4.48 && world_pos.z<-.88) || abs(world_pos.x)>9. || world_pos.z< -23. || world_pos.z>5.9)) discard;
 vec2 p=world_pos.xz;
 vec2 map_uv=(p-vec2(-9.,-23.))/vec2(18.,28.9);
 vec3 depression=pool_map_bound?texture(wet_pool_map,map_uv).rgb:vec3(0.,.45,.5);
 float flood=sqrt(clamp(wetness,0.,1.));
 float threshold=mix(.38,.09,flood);
 float pool=smoothstep(threshold,threshold+.12,depression.r);
 float film_mask=smoothstep(.22,.72,depression.g);
 if (!broad_wetness) {
  // Emergency fallback only when no authored paving could be registered.
  vec2 q=2.*(UV-vec2(.5));float a=atan(q.y,q.x);
  float shore=length(q*vec2(.94,1.05))+.12*sin(3.*a+patch_id)+.045*cos(5.*a-patch_id);
  pool=max(pool,1.-smoothstep(.80,.98,shore/max(.32,flood)));
  film_mask=0.;
 }
 if (pool<.001 && wetness<.02) discard;

 vec3 rings=vec3(0.);
 float ripple_aa=clamp(length(fwidth(p))*.62,.003,.018);
 if (rain_amount>.005 && pool>.001){
  rings=world_ring(p,.53,2.37,.139,ripple_aa);
 }
 float ripple_strength=mix(.16,1.,pool)*rain_amount;
 vec3 n=normalize(vec3(rings.x*ripple_strength,1.,rings.y*ripple_strength));
 vec3 view_dir=normalize(CAMERA_POSITION_WORLD-world_pos);
 vec3 reflection=reflect(-view_dir,n);
 float fresnel=.025+.975*pow(1.-clamp(dot(view_dir,n),0.,1.),5.);
 float day=1.-clamp(sky_darkness,0.,1.);
 float night=1.-day*day;
 vec3 sky=mix(vec3(.44,.55,.69),vec3(.055,.105,.23),night);
 if (sky_atlas_bound) {
  vec2 oct=.5+.5*reflection.xz/max(abs(reflection.x)+abs(reflection.y)+abs(reflection.z),.001);
  vec4 atlas=texture(reflected_sky_atlas,oct);
  vec3 radiance=(exp2(atlas.rgb*log2(46.))-1.)/45.;
  sky=vec3(1.)-exp(-radiance*mix(8.,6.,night));
  if (OUTPUT_IS_SRGB) {sky=sqrt(max(sky,vec3(0.)));}
 }
 // Reflected sky is moonlight in a blacked-out yard, not an emissive blue
 // road paint. The astronomical sky itself remains unchanged above the yard.
 sky*=mix(1.,.075,night);
 float g=((lamp_mask & 1) != 0 && world_pos.z < -3. ? lamp_reflect(world_pos,reflection,CAMERA_POSITION_WORLD,vec3(2.36,3.35,-9.55),.94) : 0.);
 g+=((lamp_mask & 4) != 0 && world_pos.z < -3. ? lamp_reflect(world_pos,reflection,CAMERA_POSITION_WORLD,vec3(5.18,2.31,-18.43),.60) : 0.);
 g+=((lamp_mask & 2) != 0 && world_pos.z < -3. ? lamp_reflect(world_pos,reflection,CAMERA_POSITION_WORLD,vec3(-7.21,3.70,-19.58),.68) : 0.);
 g+=((lamp_mask & 8) != 0 && world_pos.z < -3. ? lamp_reflect(world_pos,reflection,CAMERA_POSITION_WORLD,vec3(7.21,3.70,-19.58),.68) : 0.);
 g+=((lamp_mask & 16) != 0 && world_pos.z > -5. ? lamp_reflect(world_pos,reflection,CAMERA_POSITION_WORLD,west_fixture_point,.86) : 0.);
 g+=((lamp_mask & 32) != 0 && world_pos.z > -5. ? lamp_reflect(world_pos,reflection,CAMERA_POSITION_WORLD,vec3(6.37,2.41,-1.005),.65) : 0.);
 g+=((lamp_mask & 64) != 0 && world_pos.z > -5. ? lamp_reflect(world_pos,reflection,CAMERA_POSITION_WORLD,vec3(0.,2.025,-.71),.35) : 0.);

 float micro=mix(.86,1.13,depression.b);
 vec3 warm=vec3(1.,.83,.61)*g*lamp_power*2.05*micro;
 warm*=mix(.15,1.,pool)*(1.+rings.z*.25*rain_amount);
 warm/=1.+.42*max(warm.r,max(warm.g,warm.b));
 vec3 pool_blue=mix(vec3(.32,.43,.55),vec3(.009,.015,.029),night);
 vec3 cool=mix(pool_blue,sky,.68)*(.59+.48*fresnel);
 float light_strength=clamp(g*lamp_power*1.6+(1.-night)*.72+flash,0.,1.);
 // Ripple crests can catch light even outside the perfect mirror direction.
 // Distance-field approximation from switched physical fixtures only;
 // there is no independently emissive ring or full-screen reflection pass.
 float nearby=0.;
 if ((lamp_mask & 16)!=0 && world_pos.z>-5.) {
  vec3 d=world_pos-west_fixture_point;
  nearby+=.92/(1.+dot(d,d)*.23);
 }
 if ((lamp_mask & 32)!=0 && world_pos.z>-5.) {
  vec3 d=world_pos-vec3(6.37,2.41,-1.005);
  nearby+=.76/(1.+dot(d,d)*.23);
 }
 if ((lamp_mask & 1)!=0 && world_pos.z<-3.) {
  vec3 d=world_pos-vec3(2.36,3.35,-9.55);
  nearby+=.75/(1.+dot(d,d)*.23);
 }
 float crest_light=clamp(max(light_strength,nearby*lamp_power),0.,1.);
 float beam=beam_at(world_pos,CAMERA_POSITION_WORLD,INV_VIEW_MATRIX);
 // Underlying actual lit PBR surface remains visible under the flashlight.
 // A tiny reflected beam term never illuminates beyond that physical cone.
 cool+=vec3(.86,.74,.50)*beam*.055;
 float crest=rings.z*rain_amount*pool;
 vec3 glints=mix(vec3(.39,.50,.61),vec3(.96,.88,.72),clamp(nearby*lamp_power,0.,1.))*crest*max(crest_light,beam)*.42;
 cool*=1.-crest*.075;
 float reflection_alpha=wetness*(mix(.018,.075,film_mask)*(.45+.55*fresnel)
    +pool*(.23+.40*fresnel+.22*clamp(g*lamp_power,0.,1.))+.18*crest*max(crest_light,beam));
 reflection_alpha*=mix(1.,.58,clamp(beam*1.65,0.,1.));
 ALBEDO=clamp(warm+cool+glints+flash*vec3(.12,.17,.23),vec3(0.),vec3(1.));
 ALPHA=clamp(reflection_alpha,0.,.75);
}
