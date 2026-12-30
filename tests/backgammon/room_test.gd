extends SceneTree
const Room=preload("res://scripts/backgammon/room.gd")
const R=preload("res://scripts/backgammon/rules.gd")
var count:=0
var fail:=0
func check(v:bool,msg:String)->void:
 if v:count+=1
 else:fail+=1;printerr("FAIL: ",msg)
func _initialize()->void:
 call_deferred("_test")
func _test()->void:
 var room=Room.new();room.save_enabled=false;room.setup(null,Vector2.ZERO);root.add_child(room)
 await process_frame;await process_frame
 check(room.stage.checkers[0].size()==15 and room.stage.checkers[1].size()==15,"30 physical checkers")
 check(room.stage.die_nodes.size()==2,"2 physical dice")
 check(room.stage.markers.size()==26,"26 physical interaction destinations")
 room.session.reset(42);room.session.opening=false;room.session.player=1;room.session.rolled=[3,1];room.session.dice=[3,1];room._refresh()
 var legal:Array=room.legal
 check(not legal.is_empty(),"legal human moves visible")
 var m:Array=legal[0];room._tap_point(m[0]);check(room.selected==m[0],"click source")
 check(room.stage.markers[m[1]].visible,"legal destination marked")
 var old:Dictionary=room.session.state.duplicate(true);room._tap_point(m[1]);check(room.session.state!=old and R.valid(room.session.state),"click destination moves physical game")
 await create_timer(.37).timeout
 room._show_help();check(is_instance_valid(room.help_panel),"manual")
 room._show_help();check(not is_instance_valid(room.help_panel),"close manual")
 if "--capture" in OS.get_cmdline_user_args():
  await process_frame;await RenderingServer.frame_post_draw
  var img:=root.get_texture().get_image();img.save_png("/tmp/backgammon-godot.png")
 room.audio.stop();room.audio.stream=null
 await create_timer(.1).timeout
 room.active=false;room.queue_free()
 await process_frame;await process_frame
 print("BACKGAMMON_ROOM ",count," passed, ",fail," failed")
 quit(0 if fail==0 else 1)
