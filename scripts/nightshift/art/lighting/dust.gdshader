shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;
varying float grain;
void vertex(){
 float id=float(INSTANCE_ID);
 grain=fract(id*.618);
 vec3 drift=vec3(sin(TIME*.31+id),sin(TIME*.26+id*2.7),cos(TIME*.17+id*1.1))*.035;
 vec3 p=MODEL_MATRIX[3].xyz+drift+INV_VIEW_MATRIX[0].xyz*VERTEX.x+INV_VIEW_MATRIX[1].xyz*VERTEX.y;
 POSITION=PROJECTION_MATRIX*VIEW_MATRIX*vec4(p,1.);
}
void fragment(){
 float fade=1.-smoothstep(.06,.5,length(UV-vec2(.5)));
 ALBEDO=mix(vec3(.84,.59,.32),vec3(1.,.86,.56),grain);
 ALPHA=fade*(.16+.14*grain);
}
