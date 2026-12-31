extends SceneTree
# Printed stock must agree with the 36-card deck and have no floating ink.
const PrintedCard=preload("res://scripts/cards/spatial/card_visual_3d.gd")
const Salon=preload("res://scripts/twenty_one/stage.gd")
const Tray=preload("res://scripts/jobs/guard_durak_tray.gd")
func _initialize()->void:_test.call_deferred()
func _test()->void:
 var salon:=Salon.new()
 var tray:=Tray.new()
 root.add_child(salon);root.add_child(tray)
 var suit_map:=[2,3,1,0]
 for id in 36:
  var face_id:int=suit_map[id/9]*13+(0 if id%9==8 else id%9+5)
  var visible:=salon._make_card(id,false)
  var hidden:=salon._make_card(id,true)
  var laid:=tray._card(id)
  assert(visible.get_child(0).mesh==PrintedCard._mesh(face_id))
  assert(hidden.get_child(0).mesh==PrintedCard._mesh(52))
  assert(laid.mesh==PrintedCard._mesh(face_id))
  assert(visible.find_children("*","Label3D",true,false).is_empty())
  assert(hidden.find_children("*","Label3D",true,false).is_empty())
  assert(laid.find_children("*","Label3D",true,false).is_empty())
 print("PRINT_REUSE 36/36 salon and guard deck mappings, hidden backs, no floating ink")
 quit()
