extends SceneTree
## Checks that the corporate ink uses real pre-existing surfaces in the mounted scene.
const Watch=preload("res://scripts/jobs/guard_night.gd")
const Table=preload("res://scripts/jobs/freecell_table.gd")
const Stock=preload("res://scripts/jobs/guard_supply.gd")
const Context=preload("res://tests/guard_context_fixture.gd")
const Periodicals=preload("res://scripts/nightshift/desk_periodicals.gd")
const Stamp=preload("res://scripts/nightshift/evocorp_print.gd")
class SoundState extends RefCounted:
 var muted:=false
class GameContext extends RefCounted:
 var mode:="jobs"
 var sound:=SoundState.new()
class JobBoardContext extends RefCounted:
 var game:=GameContext.new()
class HostContext extends Control:
 var page:="shift"
 var board:=JobBoardContext.new()
var t:Control
var checks:=0
var fails:=0
var out:String
func _initialize()->void:_test.call_deferred()
func expect(ok:bool,label:String)->void:
 checks+=1
 if not ok:fails+=1
 print("BRAND ","PASS " if ok else "FAIL ",label)
func frames(k:=2)->void:
 for i in range(k):
  await process_frame
  if DisplayServer.get_name()!="headless":await RenderingServer.frame_post_draw
func printed_surfaces(n:Node,texture:String)->int:
 var found:=0
 for part:MeshInstance3D in n.find_children("*","MeshInstance3D",true,false):
  for i in part.mesh.get_surface_count():
   var m:=part.get_active_material(i) as StandardMaterial3D
   if m!=null and is_instance_valid(m.albedo_texture) and m.albedo_texture.resource_path.ends_with(texture):found+=1
 return found
func capture(label:String, pos:Vector3,target:Vector3,fov:float)->void:
 if DisplayServer.get_name()=="headless":return
 var walk=t.head_look.walk
 walk.active=true;walk.suspended=false;walk._reset_motion(Vector3(pos.x,0.,pos.z));walk._set_outdoor(false);walk._supervise_view()
 t.camera.global_position=pos;t.camera.look_at(target,Vector3.UP);t.camera.fov=fov
 await frames(3)
 var img:Image=t.viewport.get_texture().get_image()
 expect(not img.is_empty() and img.save_png(out.path_join(label+".png"))==OK,"native view "+label)
func _test()->void:
 root.size=Vector2i(1200,540)
 out=OS.get_environment("NIGHTSHIFT_CAPTURE_DIR")
 if out.is_empty():out="user://evocorp-brand"
 DirAccess.make_dir_recursive_absolute(out)
 var hand:=Watch.create_shift(0,13);hand.night.raids=[];hand.night.radio={};hand.night.chatter=[]
 var host:=HostContext.new();root.add_child(host);host.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
 t=Table.new();host.add_child(t);t.supply_stock=Stock.fresh();t.durak_wallet.assign([func():return 100,func(_delta):return true]);t.setup(hand,func(_action):pass,false)
 await frames(2);t.fit_full_frame(t.get_global_transform_with_canvas().affine_inverse()*root.get_visible_rect());await frames(1)
 expect(Context.checked_in(t),"actual check-in transaction")
 expect(printed_surfaces(t.checkin_terminal,"terminal_print_evocorp.png")==1,"existing check-in serial fascia has stamped texture")
 expect(printed_surfaces(t.cozy.keeper_details,"keeper_paper_evocorp.png")==1,"existing room paper atlas has stamp")
 # The campaign path installs the exact same object on both original prop sites;
 # mount it on the production desk fixture (non-campaign hand) to test UV print.
 var periodicals:=Periodicals.new();t.space.add_child(periodicals);periodicals.setup(t,1,1)
 expect(printed_surfaces(t.cozy.keeper_details,"keeper_paper_evocorp.png")<=1,"physical desk replacement retains other atlas surfaces")
 for paper:Node3D in [periodicals.paper,periodicals.notebook]:
  var leaf:=paper.find_child("PrintedFrontLeaf",true,false) as MeshInstance3D
  expect(is_instance_valid(leaf) and leaf.material_override.albedo_texture==paper.print_viewport.get_texture(),"physical page has printed leaf viewport: "+str(paper.name))
  expect(paper.find_children("*","Label3D",true,false).is_empty(),"no floating lettering: "+str(paper.name))
 expect(Stamp.INK.get_width()==256 and Stamp.FOIL.get_width()==256 and Stamp.WORD_INK.get_width()==384,"small shared exact reference ink masks")
 t.set_process(false);t.space.process_mode=Node.PROCESS_MODE_DISABLED;t.head_look.walk.set_physics_process(false);t.head_look.set_process(false)
 if is_instance_valid(t.camera_tween):t.camera_tween.kill()
 t.viewport.render_target_update_mode=SubViewport.UPDATE_ALWAYS
 for i in 9:
  if (t.power_grid.mask()&(1<<i))==0:t.toggle_guard_breaker("breaker_"+str(i))
 hand.night.seconds=35.;t.weather.observe(35.);t._refresh_environment()
 var terminal:Node3D=t.checkin_terminal
 await capture("01_terminal_oblique",terminal.position+Vector3(.22,.19,.50),terminal.position+Vector3(0,.15,.07),26.)
 var p:Vector3=periodicals.paper.global_position
 await capture("02_newspaper_oblique",p+Vector3(.11,.38,.26),p,36.)
 p=periodicals.notebook.global_position
 await capture("03_notebook_oblique",p+Vector3(-.12,.38,.26),p,36.)
 print("EVOCORP_PHYSICAL_BRAND ",checks-fails,"/",checks)
 quit(0 if fails==0 else 1)
