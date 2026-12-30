extends SceneTree

var failures:=0
var checks:=0
func check(ok:bool, message:String) -> void:
 checks+=1
 if not ok:failures+=1;printerr("FAIL: ",message)
func _initialize() -> void:
 run.call_deferred()
func run() -> void:
 var menu=load("res://scenes/nightshift/front_menu.tscn").instantiate()
 root.add_child(menu)
 await process_frame
 await process_frame
 for dims in [Vector2(960,540),Vector2(1200,540),Vector2(720,540),Vector2(960,450)]:
  menu.set_anchors_preset(Control.PRESET_TOP_LEFT)
  menu.size=dims
  await process_frame
  await process_frame
  var column=menu.get_node("MenuColumn")
  var footer=menu.get_node("BuildVersion")
  print("LAYOUT ",dims," column=",column.get_global_rect()," footer=",footer.get_global_rect())
  check(column.position.y+column.size.y*column.scale.y+6<=footer.position.y,"column vs footer "+str(dims))
  check(column.position.x+column.size.x*column.scale.x<=dims.x,"column inside screen")
  check(column.get_node("NewShift").size.y*column.scale.y>=40,"touch target >=40 logical px")
  menu._show_settings()
  await process_frame
  await process_frame
  var modal=menu.get_node("Details")
  print("MODAL ",modal.get_rect())
  check(modal.position.x>=0 and modal.position.y>=0 and modal.position+modal.size<=dims,"modal within screen")
  menu._close_detail()
  await process_frame
 print("NIGHTSHIFT_LAYOUT ",checks-failures,"/",checks)
 quit(0 if failures==0 else 1)
