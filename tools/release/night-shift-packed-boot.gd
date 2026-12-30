extends SceneTree
# External probe (excluded from exported game); load exactly the project main
# scene from the packed settings and exercise the real front menu, not a lab.
func _initialize()->void:
 call_deferred("_probe")

func _probe()->void:
 var main_path=ProjectSettings.get_setting("application/run/main_scene")
 if main_path!="res://scenes/main.tscn":
  printerr("FAIL wrong packed main scene: ",main_path)
  quit(1)
  return
 var main:PackedScene=load(main_path)
 if main==null:
  printerr("FAIL packed main scene missing")
  quit(1)
  return
 var instance=main.instantiate()
 root.add_child(instance)
 current_scene=instance
 for i in 12:
  await process_frame
 var menu=instance.get("menu")
 if instance.get("mode")!="menu" or not is_instance_valid(menu) or not menu.is_visible_in_tree():
  printerr("FAIL packed production menu not visible")
  instance.queue_free()
  await process_frame
  quit(1)
  return
 # The standalone guard is reached through the actual public menu signal.
 # The legacy JobPage fixtures cannot catch a broken host/audio contract.
 if not _check(instance.sound.music_player.stream!=null and instance.sound.music_player.stream.get_length()>1.0,"packed menu recording"):
  quit(1);return
 if not _check(instance.sound.music_player.stream.loop,"menu recording loops"):
  quit(1);return
 menu.start_requested.emit()
 for i in 12:
  await process_frame
 var table=instance.get("table")
 if not _check(instance.mode=="shift" and is_instance_valid(table),"packed real shift mounts"):
  quit(1);return
 var s=table.get("sound")
 if not _check(is_instance_valid(s) and s._available(),"packed guard sound host available"):
  quit(1);return
 if not _check(not instance.sound.music_player.playing,"menu music stops in shift"):
  quit(1);return
 for bus in [&"Master",&"Music",&"SFX",&"Ambience",s.bed_bus,s.traffic_bus]:
  if not _check(AudioServer.get_bus_index(bus)>=0,"packed audio bus "+str(bus)):quit(1);return
 if not _check(s.beds.size()==3 and s.beds.all(func(b):return b.stream!=null and b.stream.get_length()>0.),"all three recorded ambience beds loaded"):
  quit(1);return
 s._process(.5)
 if not _check(s.beds.any(func(b):return b.playing and b.volume_db>-70.),"unmuted ambience actually playing"):
  quit(1);return
 s.card_contact()
 if not _check(s.cards.playing and s.cards.stream!=null,"card foley started"):
  quit(1);return
 var props=table.supply.props
 props.hinge_start("front_door",true,props.door.position,-8.)
 if not _check(props.hinge_voices["front_door"].playing and props.hinge_voices["front_door"].stream!=null,"door foley started"):
  quit(1);return
 props.play_interaction("breaker",Vector3.ZERO)
 if not _check(props.interaction_voices["breaker"].playing,"breaker foley started"):
  quit(1);return
 s.call_zhuchka(100.)
 if not _check(s.player_whistle.playing and s.whistle_count==1,"spatial whistle started"):
  quit(1);return
 instance.sound.muted=true
 s._process(.2)
 if not _check(not s._available() and not s.cards.playing and not s.player_whistle.playing and not s.beds.any(func(b):return b.playing),"mute gates and stops guard sound"):
  quit(1);return
 instance.sound.muted=false
 s._process(.5)
 if not _check(s._available() and s.beds.any(func(b):return b.playing),"unmute resumes ambience"):
  quit(1);return
 s.set_focused(false)
 if not _check(not s._available() and not s.beds.any(func(b):return b.playing),"focus loss stops ambience"):
  quit(1);return
 s.set_focused(true)
 s._process(.5)
 if not _check(s._available() and s.beds.any(func(b):return b.playing),"focus recovery resumes ambience"):
  quit(1);return
 var previous_bus:StringName=s.bed_bus
 instance.show_menu()
 for i in 4:
  await process_frame
 if not _check(instance.mode=="menu" and instance.sound.music_player.playing and AudioServer.get_bus_index(previous_bus)<0,"menu resumes and private watch bus freed"):
  quit(1);return
 print("NIGHT_SHIFT_PACKED_AUDIO_OK")
 # Actual buttons, not a bypass of the menu signals: a saved shift never
 # disables New Shift. Cancellation must leave the entire save untouched.
 var prior:Dictionary=instance.shift
 var prior_serial:int=instance.serial
 var prior_money:int=instance.money
 var prior_completed:int=instance.completed
 var prior_stock:Dictionary=instance.guard_stock
 var prior_cards:Dictionary=instance.card_games
 if not _check(not instance.menu._new.disabled and not instance.menu._continue.disabled,"both new and continue enabled with save"):
  quit(1);return
 instance.menu._new.pressed.emit()
 if not _check(instance.mode=="menu" and instance.menu._detail_open and is_same(instance.shift,prior),"restart confirmation preserves saved watch"):
  quit(1);return
 instance.menu.find_child("Back",true,false).pressed.emit()
 if not _check(not instance.menu._detail_open and is_same(instance.shift,prior) and instance.serial==prior_serial,"cancel leaves saved watch intact"):
  quit(1);return
 instance.menu._new.pressed.emit()
 instance.menu.find_child("ConfirmNewShift",true,false).pressed.emit()
 for i in 12:
  await process_frame
 if not _check(instance.mode=="shift" and is_instance_valid(instance.table) and not is_same(instance.shift,prior) and instance.serial==prior_serial+1,"confirmed new watch starts"):
  quit(1);return
 if not _check(instance.money==prior_money and instance.completed==prior_completed and is_same(instance.guard_stock,prior_stock) and is_same(instance.card_games,prior_cards),"new watch preserves persistent profile"):
  quit(1);return
 print("NIGHT_SHIFT_PACKED_NEW_SHIFT_OK")
 menu=null
 main=null
 instance.queue_free()
 current_scene=null
 instance=null
 for i in 6:
  await process_frame
 print("NIGHT_SHIFT_PACKED_BOOT_OK")
 quit(0)

func _check(ok:bool,label:String)->bool:
 if not ok:printerr("FAIL packed audio: ",label)
 return ok
