extends SceneTree
const P=preload("res://scripts/nightshift/art/materials/paint.gd")
var failures:=0
func check(ok:bool,msg:String)->void:
 if not ok:
  failures+=1
  printerr(msg)
func _initialize()->void:
 var count:=0
 for k in P.NORMAL_STRENGTH.keys():
  for v in range(3):
   for w in [false,true]:
    var m=P.get_material(k,v,w)
    check(m!=null and m.albedo_texture!=null and m.roughness_texture!=null and m.normal_texture!=null,str(k)+" import")
    check(m==P.get_material(k,v+3,w),str(k)+" not shared")
    check(m.roughness_texture==m.metallic_texture,str(k)+" not packed")
    check(m.roughness_texture_channel==BaseMaterial3D.TEXTURE_CHANNEL_GREEN and m.metallic_texture_channel==BaseMaterial3D.TEXTURE_CHANNEL_BLUE,str(k)+" invalid channels")
    check(m.normal_enabled and m.texture_repeat,str(k)+" mapping")
    var dim:=384 if k in [&"old_wood",&"lacquered_wood",&"painted_wood",&"painted_metal",&"concrete",&"ceramic",&"leather",&"rubber"] else 192
    check(m.albedo_texture.get_width()==dim and m.albedo_texture.get_height()==dim,str(k)+" dimensions")
    var c=m.albedo_color
    var rough=m.roughness
    P.set_wetness(1.0)
    check((m.albedo_color!=c)==w,str(k)+" wetness isolation")
    check(m.roughness < rough if w and k!=&"water" else is_equal_approx(m.roughness,rough),str(k)+" invalid wet roughness")
    P.set_wetness(0.0)
    check(is_equal_approx(m.roughness,rough),str(k)+" roughness not restored")
    check(m.albedo_color.is_equal_approx(c),str(k)+" dry did not restore")
    count+=1
 P.clear_cache()
 print("Material instances verified: ",count,"; failures: ",failures)
 quit(1 if failures else 0)
