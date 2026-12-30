extends SceneTree
var ok:=true
func _initialize()->void:_test.call_deferred()
func _test()->void:
 var main=load("res://scenes/main.tscn").instantiate()
 main.saving_allowed=false;root.add_child(main)
 for dims in [Vector2i(960,540),Vector2i(1280,720),Vector2i(1200,540),Vector2i(960,450),Vector2i(720,540)]:
  root.size=dims
  for i in 4:await process_frame
  var menu=main.menu
  var screen:=root.get_visible_rect()
  var column:Rect2=menu.get_node("MenuColumn").get_global_rect()
  var footer:Rect2=menu.get_node("BuildVersion").get_global_rect()
  print("PUBLIC LAYOUT ",dims," logical=",screen," menu=",menu.get_global_rect()," column=",column," footer=",footer)
  if not screen.grow(.5).encloses(column) or not screen.grow(.5).encloses(footer):
   printerr("FAIL public application layout at ",dims)
   ok=false
 main.queue_free()
 main=null
 for i in 12:await process_frame
 await create_timer(.2).timeout
 quit(0 if ok else 1)
