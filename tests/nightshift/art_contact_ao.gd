extends SceneTree
const G=preload("res://scripts/jobs/freecell_table.gd")
const S=preload("res://scripts/jobs/guard_supply.gd")
const W=preload("res://scripts/jobs/guard_night.gd")
func _initialize()->void: go.call_deferred()
func go()->void:
 var g=G.new();g.supply_stock=S.fresh();root.add_child(g);g.setup(W.create_shift(4,13),func(_action):pass,false)
 for k in 6:await physics_frame
 g.set_process(false)
 var score:=0;var total:=0
 var apron=g.space.find_child("NSWorkshopContactAO",true,false) as MeshInstance3D
 total+=1;score+=int(is_instance_valid(apron))
 if apron:
  total+=1;score+=int(absf(apron.global_position.y-.073)<.0001)
  total+=1;score+=int(apron.get_child_count()==0 and apron.has_meta("guard_walk_collider"))
  total+=1;score+=int(apron.cast_shadow==GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)
  var texture=apron.material_override.get_shader_parameter("baked_mask")
  total+=1;score+=int(texture.get_size()==Vector2(256,432))
 for bag in g.yard.bags:
  var shadow=bag.get_node_or_null("NSSackContactAO") as MeshInstance3D
  total+=1;score+=int(is_instance_valid(shadow))
  if shadow:
   total+=1;score+=int(shadow.get_child_count()==0 and shadow.has_meta("guard_walk_collider"))
   bag.hide();total+=1;score+=int(not shadow.is_visible_in_tree());bag.show()
 print("CONTACT AO ",score,"/",total," real mounted depth-tested geometry")
 quit(0 if score==total else 1)
