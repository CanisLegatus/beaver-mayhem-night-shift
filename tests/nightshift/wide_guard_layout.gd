extends SceneTree
## Run the standalone game's actual entry path at 16:9, 20:9 and a runtime resize.
const Game=preload("res://scripts/nightshift/root.gd")
var checks:=0
var failures:=0
func _initialize()->void:_test.call_deferred()
func expect(ok:bool,label:String)->void:
 checks+=1
 if not ok:failures+=1;printerr("FAIL WIDE GUARD: ",label)
func frames(n:=2)->void:
 for i in n:await process_frame
func _test()->void:
 root.size=Vector2i(2048,921)
 var g=Game.new();g.saving_allowed=false;root.add_child(g);await frames()
 # Standard --script headless runs may not honour physical Window sizes.
 # Drive the actual root Control's resize as well, not a mock table.
 g.set_anchors_preset(Control.PRESET_TOP_LEFT)
 g.size=Vector2(1200,540);await frames()
 g.start_shift();await frames()
 var t=g.table
 expect(is_instance_valid(t) and t.checkin_waiting(),"actual standalone shift")
 if not is_instance_valid(t):quit(1);return
 for dims:Vector2 in [Vector2(1200,540),Vector2(960,540),Vector2(1280,540),Vector2(960,600),Vector2(1200,540)]:
  g.size=dims;await frames(3)
  t.head_look.refresh()
  var full:=Rect2(Vector2.ZERO,dims)
  expect(t.table_hit.get_rect().is_equal_approx(full),"3D surface fills "+str(dims))
  expect(t.frame_plate.get_rect().is_equal_approx(full),"background fills "+str(dims))
  expect(t.salt.get_rect().is_equal_approx(full),"interaction overlay covers "+str(dims))
  expect(t.eyelids.get_rect().is_equal_approx(full),"eyelid covers "+str(dims))
  expect(absf(t.head_look.reticle.position.x+10.-dims.x*.5)<1.,"reticle centred on actual view "+str(dims))
  expect(absf(t.head_look.primary.get_rect().end.x-(dims.x-24.))<1.,"action near right edge "+str(dims))
  expect(absf(t.head_look.primary.get_rect().end.y-(dims.y-28.))<1.,"action near bottom "+str(dims))
  expect(absf(t.salt.toggle.get_rect().end.x-(dims.x-103.))<1.,"secondary thumb arc "+str(dims))
  expect(t.shift_countdown.get_theme_font("font").get_string_size(t.shift_countdown.text,HORIZONTAL_ALIGNMENT_LEFT,-1,t.shift_countdown.get_theme_font_size("font_size")).x<=t.shift_countdown.size.x,"full timer visible "+str(dims))
  expect(t.supply.action.get_rect().end.x<=dims.x and t.supply.action.get_rect().end.x>=dims.x-20.,"supply action right "+str(dims))
  print("WIDE_GUARD dims=",dims," view=",t.table_hit.get_rect()," native=",t.viewport.size," reticle=",t.head_look.reticle.position," right=",t.head_look.primary.get_rect())
 t._make_guard_overlay("test",Rect2(267,161,426,228),Color.WHITE)
 expect(absf(t.guard_overlay.get_rect().get_center().x-g.size.x*.5)<1.,"dialog centred on wide screen")
 t.close_guard_overlay()
 t._make_guard_overlay("cards",Rect2(0,0,960,540),Color.WHITE)
 expect(t.guard_overlay.get_rect().size==g.size,"physical cards overlay full width")
 t.close_guard_overlay()
 print("NIGHTSHIFT_WIDE_GUARD ",checks-failures,"/",checks)
 quit(0 if failures==0 else 1)
