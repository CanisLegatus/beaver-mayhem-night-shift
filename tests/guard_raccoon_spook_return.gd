extends SceneTree
# Exercise the real guard scene and its actual infestation event entry points.
# No weapon-specific changes or isolated art stand-ins.
const Table=preload("res://scripts/jobs/freecell_table.gd")
const Watch=preload("res://scripts/jobs/guard_night.gd")
const Stock=preload("res://scripts/jobs/guard_supply.gd")
const R=preload("res://scripts/jobs/guard_raccoon_state.gd")
const Context=preload("res://tests/guard_context_fixture.gd")
var checks:=0
var bad:=0
var t:Control
var c:Node3D
var capture:=OS.get_environment("NIGHTSHIFT_CAPTURE_DIR")
func _initialize()->void:_test.call_deferred()
func ck(ok:bool,msg:String)->void:
 checks+=1
 if not ok:bad+=1;printerr("FAIL SPOOK RETURN ",msg)
 else:print("PASS SPOOK RETURN ",msg)
func frames(n:=2)->void:
 for i in n:
  await process_frame
  if DisplayServer.get_name()!="headless":await RenderingServer.frame_post_draw
func advance(seconds:float)->void:
 for i in roundi(seconds/R.STEP):
  t.night.seconds+=R.STEP;c.advance(R.STEP)
  if i%16==0:await process_frame
func snap(name:String,eye:Vector3,target:Vector3)->void:
 if capture.is_empty() or DisplayServer.get_name()=="headless":return
 t.camera.global_position=eye;t.camera.look_at(target,Vector3.UP)
 t.viewport.render_target_update_mode=SubViewport.UPDATE_ALWAYS
 await frames(3)
 var img:Image=t.viewport.get_texture().get_image()
 ck(img!=null and not img.is_empty() and img.save_png(capture.path_join(name+".png"))==OK,"actual scene "+name)
 t.viewport.render_target_update_mode=SubViewport.UPDATE_DISABLED
func roster()->int:
 return c.state.actors.filter(func(a):return a.phase not in ["waiting","gone"]).size()
func _test()->void:
 Input.emulate_mouse_from_touch=false
 root.size=Vector2i(1200,540)
 if not capture.is_empty():DirAccess.make_dir_recursive_absolute(capture)
 var hand:=Watch.create_shift(0,23)
 hand.night.raids=[];hand.night.radio={};hand.night.chatter=[]
 hand.night.raccoons=R.seed_state(int(hand.night.seed),8,2.)
 t=Table.new();t.supply_stock=Stock.fresh();t.supply_stock.satiety=90.
 t.durak_wallet.assign([func():return 100,func(_delta):return true]);root.add_child(t);t.setup(hand,func(_action):pass,false);t.set_process(false)
 await frames(2)
 ck(Context.checked_in(t),"actual production guard check-in")
 if not capture.is_empty():t.viewport.render_target_update_mode=SubViewport.UPDATE_DISABLED
 c=t.raccoons
 var p=t.cozy.portals
 if p.opened.window_left:p.toggle("window_left",Vector3(-1.,0.,-3.1))
 if p.opened.window_right:p.toggle("window_right",Vector3(1.,0.,-3.1))
 if p.front_open():p.toggle("front_door",Vector3(0.,0.,-6.))
 await frames(45)
 ck(not c.apertures().values().has(true),"actual closed portals")
 # Model residents start in ordinary reachable yard locations (not a
 # screenshot-specific model scene). The runtime drives every transform.
 t.night.seconds=40.;c.state.phase="active";c.state.last=40.
 var origins:Array=[]
 for a:Dictionary in c.state.actors:
  a.phase="yard";a.pos=Vector3(-2.1+float(a.id%4)*1.4,R.FLOOR,-8.8-float(a.id/4)*1.8);a.path=[];a.index=0;a.next=1000.
  origins.append(a.pos)
 c.advance(0.)
 ck(roster()==8 and c.actors.all(func(row):return row.node.visible),"initial full population physically visible")
 for i in 9:
  if (t.power_grid.mask()&(1<<i))==0:t.toggle_guard_breaker("breaker_"+str(i))
 t._refresh_environment()
 var eye:=Vector3(0.,1.7,-6.4);var target:=Vector3(0.,.35,-10.0)
 await snap("01_before",eye,target)
 var event_at:Vector3=c.to_global(Vector3(0.,1.,-7.))
 ck(c.frighten(event_at)==8 and c.state.scared==8,"ordinary gameplay noise event frightens all unhit animals")
 var until:Array=c.state.actors.map(func(a):return a.spook_until)
 ck(Array(until).size()==8 and until.all(func(x):return x>=48. and x<=60.),"individual wait deadlines 8–20 seconds")
 await advance(2.)
 var n_moving:=0
 for a:Dictionary in c.state.actors:
  if a.pos.distance_to(origins[a.id])>1.:n_moving+=1
 ck(n_moving>=6 and roster()==8 and c.state.actors.all(func(a):return R.spooked(a) and not a.get("permanent_retreat",false)),"rapid scatter retains all logical actors")
 await snap("02_scatter",eye,target)
 ck(c.frighten(event_at)==8,"repeated fright refreshes existing retreat")
 for a:Dictionary in c.state.actors:ck(a.spook_until>=until[a.id] and a.spook_until>=t.night.seconds+8.,"repeat never shortens frightened deadline "+str(a.id))
 ck(R.valid(bytes_to_var(var_to_bytes(c.state))),"temporary flee and return survive serialization")
 await advance(5.)
 ck(roster()==8 and c.state.phase=="active","quiet interval does not clear infestation")
 var target_id:=0
 ck(c.hit_raccoon(target_id),"individual existing hit event accepted")
 ck(not c.hit_raccoon(target_id) and c.state.actors[target_id].get("permanent_retreat",false),"hit cannot be counted twice")
 await advance(38.)
 ck(c.state.actors[target_id].phase=="gone" and not c.actors[target_id].node.visible,"only struck animal leaves permanently")
 ck(roster()==7 and c.state.actors.filter(func(a):return a.phase=="yard" and not R.spooked(a)).size()==7,"unhit population returns to ordinary wandering")
 ck(c.actors.filter(func(row):return row.node.visible).size()==7 and c.state.phase=="active","unhit actors physically visible again")
 await snap("03_return",eye,target)
 # One animal inside a closed room: actual dog acquisition, then noise
 # immediately releases the fight while preserving its physical indoor body.
 var a:Dictionary=c.state.actors[1]
 a.phase="inside";a.inside=true;a.pos=R.INSIDE;a.path=[];a.index=0;a.next=t.night.seconds+10.;a.loot_next=t.night.seconds+20.
 c.advance(0.);c._dog(.125,true)
 ck(c.fighting() and "енотов" in t._guard_dog_block_reason(),"actual local dog fight blocks command with combat status")
 var before:Vector3=a.pos
 ck(c.frighten(c.to_global(before))>=1,"indoor ordinary fright event")
 ck(not c.fighting() and not ("енотов" in t._guard_dog_block_reason()),"no stale raccoon-combat HUD after target frightened")
 await advance(.125)
 ck(a.inside and a.pos.distance_to(before)<.60,"indoor frightened actor walks, never teleports")
 t.supply_stock.satiety=0. # isolate return; don't allow re-acquisition
 await advance(23.)
 ck(a.inside and a.phase!="gone" and not a.get("permanent_retreat",false),"closed room retains frightened survivor")
 ck(not c.fighting() and not c.busy(),"dog route returns and releases ownership")
 t.head_look.refresh()
 ck(not ("Еноты" in t.head_look.dog_status.text),"actual dog HUD combat label cleared")
 # Existing PEST success while remaining actors are temporarily frightened.
 # The real service opens its own physical front door; no teleport.
 t.supply_stock.satiety=90.
 c.frighten(event_at)
 var delay:int=c.call_service()
 ck(delay>=180 and delay<=300,"real PEST phone call accepted while frightened")
 await advance(float(delay)-2.)
 ck(c.state.phase=="active" and c.service_remaining()==2,"real scheduled service remains pending")
 c.frighten(event_at)
 await advance(5.)
 await frames(45)
 ck(c.state.phase=="service" and c.van.visible,"actual service van enters during temporary fright")
 await advance(86.)
 ck(c.state.phase=="done" and roster()==0 and c.actors.all(func(row):return not row.node.visible),"PEST clears all remaining physical actors")
 ck(c.state.bill_count==7,"PEST bill only includes remaining unhit animals")
 ck(not c.fighting() and not c.busy(),"no stale dog state after service")
 # Independent fresh infestation on same production runtime. Reset the
 # completed event and check actual pursuit after every permanent exit.
 c.state=R.seed_state(int(t.night.seed),8,2.);t.night.raccoons=c.state
 c.state.phase="active";c.state.last=t.night.seconds
 for b:Dictionary in c.state.actors:
  b.phase="yard";b.pos=Vector3(-2.1+float(b.id%4)*1.4,R.FLOOR,-8.8-float(b.id/4)*1.8);b.path=[];b.index=0;b.next=1000.
 var last:Dictionary=c.state.actors[7]
 last.phase="inside";last.inside=true;last.pos=R.INSIDE;last.loot_next=t.night.seconds+200.
 c.advance(0.);c._dog(.125,true)
 ck(c.fighting(),"independent infestation dog physically acquired target")
 ck(c.call_service()>=180,"independent service pending")
 for b:Dictionary in c.state.actors:ck(c.hit_raccoon(b.id),"permanent departure "+str(b.id))
 ck(not c.fighting(),"final permanent departure immediately clears combat target")
 if not p.front_open():ck(p.toggle("front_door",Vector3(0.,0.,-6.)),"real exit opening accepted")
 await frames(45)
 ck(c.apertures().front,"real exit aperture open")
 await advance(80.)
 ck(c.state.phase=="done" and roster()==0,"all permanent departures physically complete")
 ck(c.state.service_due<0. and c.state.get("service_cancelled",false) and c.call_service()<0 and not c.van.visible,"pending call canceled; zero threats cannot summon PEST")
 ck(not c.busy() and not c.fighting(),"dog released after final departure")
 t.supply_stock.satiety=90.;t.night.dogs=0.;t.night.raids=Watch.build_plan(int(t.night.seed));t.night.index=0
 t.night.stage="approach";t.night.progress=.4;t.night.started=t.night.seconds-2.
 t.night.radio={};t.night.outside=true
 ck(t._guard_dog_action_ready(),"actual dog command available again")
 t._intercept("dogs")
 ck(t.night.stage=="flee" and t.night.last=="dogs" and t.night.dogs>0.,"actual dog command intercepts thief and consumes cooldown")
 print("RACCOON SPOOK RETURN ",checks-bad,"/",checks)
 t.queue_free();await frames();quit(int(bad>0))
