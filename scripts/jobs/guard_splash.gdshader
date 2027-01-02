shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;
uniform float time_seconds;
uniform float rain_amount;
uniform float flash;
uniform bool guard_surface=false;
uniform float sky_darkness=0.;
uniform int lamp_mask=0;
uniform bool portable_beam=false;
uniform vec3 west_fixture_point=vec3(-6.265,1.905,-.60);
varying float seed_id;
varying vec3 world_position;
varying vec2 world_origin;
varying float world_radius;
void vertex(){seed_id=float(INSTANCE_ID);world_position=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;world_origin=MODEL_MATRIX[3].xz;world_radius=.5*length(MODEL_MATRIX[0].xyz);}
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
void fragment(){
 float phase=fract(time_seconds*(1.16+fract(seed_id*.618)*1.25)+fract(seed_id*.75487766));
 float rho=guard_surface?length(world_position.xz-world_origin)/max(world_radius,.001):length((UV-.5)*2.);
 float radius=mix(.05,.81,phase);
 float ring_width=max(.023,fwidth(rho));
 float ripple=1.-smoothstep(ring_width,ring_width+.044,abs(rho-radius));
 float crown=exp(-rho*rho*42.)*(1.-smoothstep(.0,.13,phase));
 float lifespan=(1.-smoothstep(.21,.47,phase))*(.36+.64*rain_amount);
 float night=guard_surface?1.-pow(1.-clamp(sky_darkness,0.,1.),2.):0.;
 float local_light=0.;
 if(night>.01) local_light=local_visibility(world_position,CAMERA_POSITION_WORLD,INV_VIEW_MATRIX);
 ALBEDO=mix(vec3(.39,.57,.70),vec3(.049,.073,.092)+vec3(.62,.54,.39)*local_light,night)+vec3(.35,.47,.60)*flash;
 ALPHA=(ripple*.34+crown*.44)*lifespan*rain_amount*mix(1.,.18+.82*max(local_light,flash),night);
}
