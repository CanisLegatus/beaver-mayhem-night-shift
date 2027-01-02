shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;
uniform float watch_seconds;
uniform float rain_amount;
uniform float flash;
uniform vec2 wind_velocity;
uniform vec2 wind_displacement;
uniform bool quarry = false;
uniform float sky_darkness=0.;
uniform int lamp_mask=0;
uniform bool portable_beam=false;
uniform vec3 west_fixture_point=vec3(-6.265,1.905,-.60);
varying float id_seed;
varying float height_fade;
varying vec3 world_position;
varying float drop_local_light;
float lamp_visibility(vec3 p,vec3 source,float reach) {
 float f=1.-smoothstep(.15,reach,length(source-p));
 return f*f;
}
float local_visibility(vec3 p,vec3 camera_pos,mat4 camera_basis){
 float light=0.;
 if ((lamp_mask&1)!=0)light=max(light,lamp_visibility(p,vec3(2.36,3.35,-9.55),8.1));
 if ((lamp_mask&2)!=0)light=max(light,lamp_visibility(p,vec3(-7.21,3.70,-19.58),6.2));
 if ((lamp_mask&4)!=0)light=max(light,lamp_visibility(p,vec3(6.08,2.31,-18.43),6.7));
 if ((lamp_mask&8)!=0)light=max(light,lamp_visibility(p,vec3(7.21,3.70,-19.58),5.0));
 if ((lamp_mask&16)!=0)light=max(light,lamp_visibility(p,west_fixture_point,6.8));
 if ((lamp_mask&32)!=0)light=max(light,lamp_visibility(p,vec3(6.37,2.41,-1.005),6.8));
 if ((lamp_mask&64)!=0)light=max(light,lamp_visibility(p,vec3(0.,2.025,-.71),4.4));
 if (portable_beam){
  vec3 forward=-normalize(camera_basis[2].xyz);
  vec3 origin=camera_pos+camera_basis[0].xyz*.195-camera_basis[1].xyz*.160+forward*.45;
  vec3 d=p-origin;
  float range=length(d);
  float beam=smoothstep(.9135,.973,dot(d/max(range,.001),forward))*(1.-smoothstep(13.,18.,range))/(1.+range*range*.08);
  light=max(light,beam);
 }
 return light;
}

void vertex() {
 float id = float(INSTANCE_ID);
 id_seed=fract(sin(id*0.672+0.151)*419.71);
 // Resolved, optically prominent drops keep their diameter for their life:
 // changing rain intensity changes visibility, never the existing fall phase.
 // Atlas et al. (1973), empirical fit to Gunn & Kinzer (1949), mm -> m/s.
 float diameter = mix(1.25,4.8,pow(id_seed,1.35));
 float speed = 9.65-10.3*exp(-.6*diameter);
 float y = mod(MODEL_MATRIX[3].y - watch_seconds*speed,6.7) + .09;
 vec2 lower=quarry?vec2(-16.,-27.):vec2(-10.6,-23.);
 vec2 upper=quarry?vec2(16.,5.):vec2(10.6,5.8);
 vec2 xz=lower+mod(MODEL_MATRIX[3].xz-lower+wind_displacement,upper-lower);
 vec3 center=vec3(xz.x,y,xz.y);
 // Light varies over metres, so evaluate once per drop at its center.
 drop_local_light=(!quarry && sky_darkness>.005)?local_visibility(center,CAMERA_POSITION_WORLD,INV_VIEW_MATRIX):0.;
 vec3 to_camera=CAMERA_POSITION_WORLD-center;
 vec3 sideways=normalize(vec3(to_camera.z,0.,-to_camera.x)+vec3(.0001,0.,0.));
 // Approximately 1/40 sec of world-space trail; not stationary elongated
 // rods. Its exact angle follows the horizontal and downward velocities.
 vec3 trail=vec3(-wind_velocity.x,speed,-wind_velocity.y)*.025;
 world_position=center+VERTEX.x*length(MODEL_MATRIX[0].xyz)*sideways
  +VERTEX.y*length(MODEL_MATRIX[1].xyz)*trail;
 VERTEX=(inverse(MODEL_MATRIX)*vec4(world_position,1.)).xyz;
 vec2 edge=min(xz-lower,upper-xz);
 height_fade=smoothstep(.09,.54,y)*(1.-smoothstep(5.5,6.8,y))*smoothstep(0.,.6,min(edge.x,edge.y));
}
void fragment() {
 // The authored cabin roof intercepts the surrounding rain field.
 if (quarry && abs(world_position.x)<2.12 && world_position.z>0.02 && world_position.z<4.13 && world_position.y<2.66) discard;
 if (!quarry && abs(world_position.x)<2.78 && world_position.z> -4.48 && world_position.z< -.88 && world_position.y<2.51) discard;
 float tail=smoothstep(0.,.13,UV.y)*(1.-smoothstep(.50,1.,UV.y));
 vec3 daylight=mix(vec3(.34,.50,.70),vec3(.65,.81,.89),id_seed);
 float night=quarry?0.:1.-pow(1.-clamp(sky_darkness,0.,1.),2.);
 float local_light=drop_local_light;
 // Airborne drops are lit by the real local lights, not luminous blue rods
 // floating in a blacked-out yard. Their trajectory is unchanged.
 ALBEDO=mix(daylight,daylight*.105+vec3(.70,.62,.47)*local_light,night)+vec3(.35,.43,.52)*flash;
 ALPHA=height_fade*tail*mix(.22,.74,id_seed)*rain_amount*step(id_seed,mix(.37,1.,rain_amount))*mix(1.,.28+.67*max(local_light,flash),night);
}
