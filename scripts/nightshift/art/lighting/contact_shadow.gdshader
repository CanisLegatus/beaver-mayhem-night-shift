shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
uniform bool use_baked=false;
uniform sampler2D baked_mask : filter_linear, repeat_disable;
varying vec3 world_pos;
void vertex(){world_pos=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;}
void fragment(){
 // Black alpha-over is multiplicative attenuation of the diffuse ground seen
 // through it; no luminous component, no global screen sampling.
 float d=length((UV-.5)*2.);
 float strength=(1.-smoothstep(.10,.99,d))*.56;
 if (use_baked) strength=texture(baked_mask, (world_pos.xz-vec2(-6.195,-.070))/vec2(1.95,3.25)).r;
 ALBEDO=vec3(.007,.012,.020);
 ALPHA=strength;
}
