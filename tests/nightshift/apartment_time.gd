extends SceneTree
const TimeModel=preload("res://scripts/nightshift/apartment_time.gd")
var g
var room
var checks:=0
var failed:=0
func _initialize()->void:_run.call_deferred()
func ck(ok:bool,msg:String)->void:
 checks+=1
 print("APT_TIME ","PASS " if ok else "FAIL ",msg)
 if not ok:failed+=1
func close(a:float,b:float,tol:=.001)->bool:return absf(a-b)<tol
func frames(n:=3)->void:
 for i in n:await physics_frame
 await process_frame
func _run()->void:
 Input.emulate_mouse_from_touch=false
 root.size=Vector2i(1200,540)
 ck(TimeModel.REAL_SECONDS_PER_DAY==1440. and TimeModel.REAL_SECONDS_PER_HOUR==60.,"1440 seconds per full day")
 ck(close(TimeModel.hour(18.,60.),19.),"one real minute is one game hour")
 ck(close(TimeModel.hour(18.,1440.),18.),"full wrapped day")
 ck(close(TimeModel.hour(18.,359.),23.+59./60.),"23:59")
 ck(close(TimeModel.hour(18.,360.),0.),"00:00")
 g=load("res://scenes/main.tscn").instantiate()
 g.saving_allowed=false;root.add_child(g);await frames()
 # This regression starts an established profile; Day 0 has its own live route.
 g.profile_started=true
 var b:Button=g.menu.find_child("NewShift",true,false)
 if not is_instance_valid(b):ck(false,"actual NewShift");quit(1);return
 var p:=b.get_global_rect().get_center()
 for pressed in [true,false]:
  var ev:=InputEventScreenTouch.new()
  ev.index=5;ev.position=p;ev.pressed=pressed
  root.push_input(ev,true);await process_frame
 var deadline:=Time.get_ticks_msec()+60000
 while g.mode!="apartment" and Time.get_ticks_msec()<deadline:await process_frame
 ck(g.mode=="apartment","actual NewShift opens apartment")
 if g.mode!="apartment":quit(1);return
 room=g.home_room
 ck(close(room.start_hour,18.) and close(room._clock_hour(),18.,.005),"new apartment begins 18:00")
 var before:float=room._clock_hour()
 room._advance_clock(60.)
 ck(close(room._clock_hour(),before+1.),"live clock advances exactly one hour")
 ck(close(room.art.hour_hand.rotation.z,-fposmod(room._clock_hour()/12.*TAU,TAU)),"physical hour hand")
 ck(close(room.art.minute_hand.rotation.z,-fposmod(room._clock_hour()*TAU,TAU)),"physical minute hand")
 room.elapsed=179.;room._sync_apartment_time(true)
 var former:AudioStreamPlayer3D=room.outside_audio
 room._advance_clock(1.)
 ck(room.outdoor_key=="night" and room.outside_spare==former and room.outside_audio!=former,"new night bed swaps prepared emitters")
 ck(former.playing and room.outside_audio.playing,"outgoing and incoming recordings overlap")
 room._advance_clock(1.5)
 ck(room.outdoor_fade>1.49 and room.outdoor_fade<1.51 and close(room.outside_audio.volume_db,room.outside_spare.volume_db,.01),"equal-power half crossfade")
 room._advance_clock(1.5)
 ck(room.outdoor_fade<0. and not former.playing and close(room.outside_audio.volume_db,-25.),"outgoing stops only after fade")
 room.elapsed=359.;room._sync_apartment_time(true)
 ck(close(room._clock_hour(),23.+59./60.),"live clock reaches 23:59")
 room._advance_clock(1.)
 ck(close(room._clock_hour(),0.),"live clock wraps midnight")
 room.elapsed=0.;room._sync_apartment_time(true);room._advance_clock(1440.)
 ck(close(room._clock_hour(),18.),"live clock wraps complete day")
 room.configure(1,false,"dawn")
 ck(close(room._clock_hour(),6.),"return-home dawn begins 06:00")
 var shared_voice:AudioStreamPlayer3D=room.outside_audio
 room._advance_clock(120.)
 ck(room.phase=="day" and room.outside_audio==shared_voice and room.outdoor_key=="dawn","dawn→day does not restart shared recording")
 room.configure(1,false,"day")
 ck(close(room.art.environment.ambient_light_energy,.44),"approved daylight endpoint")
 room._advance_clock(300.) # 17:00, halfway into sunset.
 ck(close(room._clock_hour(),17.) and close(room.art.environment.ambient_light_energy,.40),"continuous smooth sunset lighting halfway")
 var mixed:Color=room.art.sky.sky_top_color
 ck(mixed!=Color("6b96b5") and mixed!=Color("435b80"),"sky color actually interpolates")
 room.art.toggle_light("kitchen")
 room.art.toggle_light("entry")
 room.art.toggle_light("bedroom")
 room._advance_clock(240.) # 21:00, midpoint of evening→night.
 var lamp:OmniLight3D=room.art.get_node("KitchenCeilingLight")
 ck(room.art.lamp.light_energy==0. and room.art.desk_lamp.light_energy==0. and room.art.entry_lights[0].light_energy==0. and not lamp.visible,"all fixture switches remain off across sunset")
 ck(close(room.art.environment.ambient_light_energy,.23),"continuous evening→night darkness")
 room.art.toggle_light("kitchen")
 ck(lamp.visible and room.art.lamp.light_energy==0. and room.art.entry_lights[0].light_energy==0. and close(room.art.environment.ambient_light_energy,.23),"switch only local light without snapping transitioning sky")
 room._advance_clock(60.)
 ck(close(room.art.environment.ambient_light_energy,.10),"approved night endpoint")
 var frozen:float=room.elapsed
 g._pause_shift();await frames(4)
 ck(paused and close(room.elapsed,frozen),"actual pause freezes time")
 g._resume_shift();await frames(4)
 ck(not paused and room.elapsed>frozen,"resume advances time")
 # Physical newspaper ray from previous verified reading pose.
 room.body.position=Vector3(-1.24,0.,1.21)
 var d:Vector3=room.newspaper_model.global_position+Vector3.UP*.012-(room.body.position+Vector3.UP*room.EYE)
 room.yaw=atan2(-d.x,-d.z);room.pitch=atan2(d.y,Vector2(d.x,d.z).length());room._apply_look()
 await frames()
 ck(room.interact() and room.has_open_newspaper(),"actual physical newspaper reader")
 frozen=room.elapsed
 await frames(4)
 ck(room.has_open_newspaper() and not room.enabled and room.elapsed>frozen,"reading continues clock with movement captured")
 room.close_newspaper();await frames(3)
 print("APT_TIME ", "OK" if failed==0 else "FAIL"," ",checks-failed,"/",checks)
 g.queue_free();await process_frame
 quit(failed)

