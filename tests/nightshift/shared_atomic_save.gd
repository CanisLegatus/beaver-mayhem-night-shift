extends SceneTree
## Actual main/menu and backgammon consumer plus transport-level malformed input.
const Atomic=preload("res://scripts/systems/atomic_variant_file.gd")
const RootScript=preload("res://scripts/nightshift/root.gd")
const Backgammon=preload("res://scripts/backgammon/session.gd")
var passed:=0
var failed:=0
var save_path:="user://shared-atomic-%d.dat"%Time.get_ticks_usec()
var dart:="user://shared-atomic-malformed-%d.dat"%Time.get_ticks_usec()
func _initialize()->void:_test.call_deferred()
func ck(ok:bool,label:String)->bool:
 if ok:passed+=1;print("PASS atomic save: ",label)
 else:failed+=1;printerr("FAIL atomic save: ",label)
 return ok
func frames(n:=3)->void:
 for i in n:await process_frame
func wait_for(pred:Callable,ms:=30000)->bool:
 var deadline:=Time.get_ticks_msec()+ms
 while Time.get_ticks_msec()<deadline:
  if pred.call():return true
  await process_frame
 return bool(pred.call())
func tap(c:Control)->void:
 if not is_instance_valid(c):return
 var p:=c.get_global_rect().get_center()
 for pressed in [true,false]:
  var event:=InputEventScreenTouch.new()
  event.position=p;event.index=4;event.pressed=pressed
  root.push_input(event,true);await process_frame
 await frames()
func legacy_write(path:String,data:Variant)->void:
 var f:=FileAccess.open(path,FileAccess.WRITE)
 f.store_var(data);f.flush()
func _test()->void:
 Input.emulate_mouse_from_touch=true
 root.size=Vector2i(1200,540)
 var basic:={"schema":1,"values":[1,2.0,"текст",false,null],"state":{"key":9}}
 legacy_write(dart,basic)
 ck(Atomic.read(dart)==basic,"original FileAccess store_var format readable")
 ck(Atomic.write(dart,{"value":7},dart+".tmp") and Atomic.read(dart)=={"value":7} and not FileAccess.file_exists(dart+".tmp"),"atomic replacement and temp removal")
 var f:=FileAccess.open(dart,FileAccess.READ)
 ck(f.get_var(false)=={"value":7},"old FileAccess reader reads new format");f=null
 ck(not Atomic.write(dart,basic,dart) and Atomic.read(dart)=={"value":7},"same-path temporary rejected without modifying target")
 var folder:=dart+".directory"
 DirAccess.make_dir_absolute(folder)
 ck(not Atomic.write(folder,basic,dart+".tmp") and not FileAccess.file_exists(dart+".tmp") and DirAccess.dir_exists_absolute(folder),"failed rename cleans temp without changing destination")
 DirAccess.remove_absolute(folder)
 f=FileAccess.open(dart,FileAccess.WRITE);f.store_32(0x7fffffff);f.store_8(0);f=null
 ck(Atomic.read(dart)==null,"corrupt oversized encoded length rejected before allocation")
 f=FileAccess.open(dart,FileAccess.WRITE);f.store_8(1);f=null
 ck(Atomic.read(dart)==null,"truncated length prefix rejected")
 legacy_write(dart,basic)
 ck(Atomic.read(dart,8)==null and Atomic.read(dart,0)==null,"file size policy enforced")

 var g=load("res://scenes/main.tscn").instantiate()
 g.save_path=save_path;root.add_child(g);await frames()
 g.saving_allowed=true;g.money=271;g.serial=2;g.completed=1;g.campaign_day=2
 ck(g.backgammon_save_path()=="user://nightshift-backgammon-v1.dat","legacy unnamed profile keeps same backgammon path")
 g.profile_id=Crypto.new().generate_random_bytes(16).hex_encode()
 var board_path:String=g.backgammon_save_path()
 var normal=g.snapshot()
 legacy_write(save_path,normal)
 g.money=99;g.restore_local()
 ck(g.snapshot()==normal,"root restores pre-refactor legacy save bytes")
 g.money=300;g._autosave();g.money=301;g.save_local()
 ck(Atomic.read(save_path).money==301 and not FileAccess.file_exists(save_path+".%d.tmp"%g.save_serial),"normal latest save joins older worker, writes atomically")
 var original_money:int=g.money
 g.save_path=dart
 legacy_write(dart,{"schema":999,"money":999999})
 g.restore_local();ck(g.money==original_money,"wrong schema ignored by root consumer")
 f=FileAccess.open(dart,FileAccess.WRITE);f.store_32(0x7fffffff);f.store_32(0);f=null
 g.restore_local();ck(g.money==original_money,"malformed length ignored by root consumer")
 f=FileAccess.open(dart,FileAccess.WRITE);f.seek(16*1024*1024);f.store_8(1);f=null
 ck(Atomic.read(dart)==null,"16 MiB default bound rejects larger file")
 g.restore_local();ck(g.money==original_money,"root ignores oversized file")
 g.save_path=save_path

 # Pre-refactor backgammon bytes, normal game via its actual menu buttons.
 var board=Backgammon.new();board.reset(7629);var first=board.data().duplicate(true)
 legacy_write(board_path,first)
 await tap(g.menu.find_child("Games",true,false))
 await tap(g.menu.find_child("Game_backgammon",true,false))
 if not ck(await wait_for(func():return g.mode=="backgammon" and is_instance_valid(g.activity)),"real main menu touch opens backgammon"):
  g.saving_allowed=false;g.queue_free();quit(1);return
 await frames(8)
 var room=g.activity
 ck(room.save_enabled and room.save_path==board_path and room.session.data()==first,"legacy room file restored with correct profile path")
 await tap(room.roll_button)
 if not ck(is_instance_valid(room),"roll touch retains room"):g.saving_allowed=false;g.queue_free();quit(1);return
 ck(room.session.turn_no==1 and Atomic.read(board_path).turn_no==1,"actual roll touch persists game")
 var live=room.session.data().duplicate(true)
 # _close is the same callback attached to the visible menu button.
 room._close();await wait_for(func():return g.mode=="menu" and is_instance_valid(g.menu))
 var saved_board=Atomic.read(board_path)
 ck(saved_board is Dictionary and saved_board.turn_no>=live.turn_no,"room close saves current session")
 await tap(g.menu.find_child("Games",true,false))
 await tap(g.menu.find_child("Game_backgammon",true,false))
 if not ck(await wait_for(func():return g.mode=="backgammon" and is_instance_valid(g.activity)),"actual menu reopens board"):
  g.saving_allowed=false;g.queue_free();quit(1);return
 await frames(8)
 room=g.activity
 ck(room.session.seed_value==first.seed and room.session.turn_no>=saved_board.turn_no,"reopened same persisted board identity")
 room._close();await wait_for(func():return g.mode=="menu")
 # No saving in the host's disabled test mode, even when a previous room
 # file exists. Existing normal profile bytes must stay untouched.
 var bytes:=FileAccess.get_file_as_bytes(board_path)
 g.saving_allowed=false
 await tap(g.menu.find_child("Games",true,false))
 await tap(g.menu.find_child("Game_backgammon",true,false))
 if not ck(await wait_for(func():return g.mode=="backgammon" and is_instance_valid(g.activity)),"disabled consumer still opens normally"):
  g.queue_free();quit(1);return
 await frames(8)
 room=g.activity
 ck(not room.save_enabled and room.session.turn_no==0,"disabled consumer does not restore normal match")
 await tap(room.roll_button);room._close();await wait_for(func():return g.mode=="menu")
 ck(FileAccess.get_file_as_bytes(board_path)==bytes,"disabled game cannot replace normal board file")

 # Invalid but syntactically valid Variants cannot overwrite live state.
 g.saving_allowed=true
 legacy_write(board_path,{"schema":999,"seed":123})
 await tap(g.menu.find_child("Games",true,false))
 await tap(g.menu.find_child("Game_backgammon",true,false))
 if not ck(await wait_for(func():return g.mode=="backgammon" and is_instance_valid(g.activity)),"invalid room state still opens"):
  g.saving_allowed=false;g.queue_free();quit(1);return
 await frames(8)
 room=g.activity
 ck(room.session.turn_no==0 and room.session.data().schema==1,"invalid saved room schema ignored")
 room._close();await wait_for(func():return g.mode=="menu")
 g.saving_allowed=false;g.queue_free();await frames(6)
 for p in [save_path,board_path,dart]:DirAccess.remove_absolute(p)
 print("SHARED_ATOMIC_SAVE ",passed," passed, ",failed," failed")
 quit(int(failed>0))
