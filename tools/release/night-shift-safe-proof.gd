extends SceneTree
# Company issue route. Uses the actual apartment exit ray, physical company tray,
# physical terminal/phone/door dispatch and accepted puzzle completion,
# but deterministically positions the walker and accelerates the late clock.
const Campaign=preload("res://scripts/nightshift/campaign.gd")
const CampaignLoan=preload("res://scripts/nightshift/campaign_loan.gd")
const Night=preload("res://scripts/jobs/guard_night.gd")
var passed:=0
var capture_folder:=""

func _initialize()->void:
 call_deferred("_probe")

func check(ok:bool,label:String)->bool:
 if not ok:
  printerr("FAIL company route: ",label);quit(1)
 else:
  passed+=1;print("PASS company route: ",label)
 return ok

func wait_for(predicate:Callable,ms:int=10000)->bool:
 var deadline:=Time.get_ticks_msec()+ms
 while Time.get_ticks_msec()<deadline:
  if predicate.call():return true
  await process_frame
 return bool(predicate.call())

func capture(name:String)->void:
 if capture_folder.is_empty() or DisplayServer.get_name()=="headless":return
 await RenderingServer.frame_post_draw
 await RenderingServer.frame_post_draw
 var img:=root.get_texture().get_image()
 if img!=null and not img.is_empty():img.save_png(capture_folder.path_join(name+".png"))

func focus_company(t)->bool:
 var cell=t.company_cell
 if not is_instance_valid(cell):return false
 var at:Vector3=cell.target_position()
 var head=t.head_look;var walk=head.walk
 for delta:Vector3 in [Vector3(-.78,0,.03),Vector3(-.90,0,.20),Vector3(-.86,0,-.18),Vector3(-1.03,0,.05)]:
  walk._reset_motion(Vector3(at.x,.032,at.z)+delta)
  walk.active=true;walk.suspended=false;walk._set_outdoor(false)
  var eye:Vector3=walk.body.position+Vector3.UP*walk.EYE_HEIGHT
  var pose:=Transform3D(Basis.looking_at(at-eye,Vector3.UP),eye)
  t.camera.transform=pose
  head.looking=true;head.wanted=pose;head._angles(pose.basis);head.refresh()
  if head.tool=="company_loan":return true
 return false

func cold_safe(instance,opened:bool,taken:bool)->bool:
 var save:="user://safe-proof-%d.dat"%Time.get_ticks_usec()
 instance.save_path=save;instance.saving_allowed=true;instance.save_local()
 var cold=load("res://scripts/nightshift/root.gd").new()
 cold.save_path=save;cold.restore_local()
 var ok:bool=not cold.shift.is_empty() and CampaignLoan.code(cold.shift.night)==CampaignLoan.code(instance.shift.night) and CampaignLoan.opened(cold.shift.night)==opened and CampaignLoan.taken(cold.shift.night,cold.inventory)==taken
 cold.free();instance.saving_allowed=false;DirAccess.remove_absolute(save)
 return ok

func tap_key(t,key:String)->bool:
 for node in t.guard_overlay.find_children("*","Button",true,false):
  if node is Button and node.text==key:node.pressed.emit();return true
 return false

func pick_company(instance,day:int)->bool:
 var t=instance.table
 var assigned_id:String=instance.campaign_loan_id()
 var code:=CampaignLoan.code(instance.shift.night)
 if not check(code.length()==4 and not instance.campaign_safe_open(),"registered code, closed safe"):return false
 if DisplayServer.get_name()=="headless" and not check(cold_safe(instance,false,false),"cold root restore locked safe"):return false
 if not check(focus_company(t) and t.head_look.primary.text=="Ввести код","safe target and keypad action"):return false
 if not check(t.company_cell.find_child("Brass issue plaque",true,false)==null and t.company_cell.kit.find_children("*","Label3D",true,false).is_empty(),"no instruction plaque or floating kit lettering"):return false
 var printed:MeshInstance3D=t.company_cell.kit.find_child("Printed Fifteen lid" if day==1 else "Solitaire printed carton face",true,false)
 if not check(is_instance_valid(printed) and is_instance_valid(printed.material_override.albedo_texture),"printed case texture is present"):return false
 await capture("day%d-closed"%day)
 t.head_look.primary.pressed.emit()
 if not check(t.guard_overlay_kind=="safe_code","keypad mounted"):return false
 instance.campaign_hud.status_age=0.;instance.campaign_hud._process(.01)
 if not check(not instance.campaign_hud.subtitle_panel.visible and not instance.campaign_hud.subtitle_text.text.contains(code) and not str(instance.campaign_status().get("subtitle","")).contains(code),"keypad never reveals phone code"):return false
 await capture("day%d-keypad"%day)
 for digit in "0000":
  if not tap_key(t,digit):return false
 tap_key(t,"✓")
 if not check(not instance.campaign_safe_open() and instance.safe_display.text=="НЕВЕРНЫЙ КОД","wrong code rejected"):return false
 tap_key(t,"Отмена")
 if not check(not t.guard_overlay_open() and not instance.campaign_safe_open(),"cancel leaves safe locked"):return false
 if not check(focus_company(t),"refocus after cancel"):return false
 t.head_look.primary.pressed.emit()
 for digit in code:
  if not tap_key(t,digit):return false
 tap_key(t,"✓")
 if not check(instance.campaign_safe_open() and not t.guard_overlay_open(),"correct code opens safe"):return false
 if not check(await wait_for(func():return t.company_cell.available(),10000),"door fully opened before pickup"):return false
 if DisplayServer.get_name()=="headless" and not check(cold_safe(instance,true,false),"cold root restore open unclaimed safe"):return false
 if not check(focus_company(t),"open safe target"):return false
 if not check(not instance.campaign_hud.subtitle_panel.visible and not instance.campaign_hud.subtitle_text.text.contains(code),"open safe never reveals code"):return false
 await capture("day%d-open"%day)
 if DisplayServer.get_name()!="headless":
  # Same real player camera and lighting, close look at the case in place.
  var at:Vector3=t.company_cell.kit.global_position+Vector3(0.,-.04,0.)
  var forward:Vector3=t.company_cell.global_transform.basis.z
  var eye:Vector3=at+forward*.42+Vector3.UP*.13
  var view:=Transform3D(Basis.looking_at(at-eye,Vector3.UP),eye)
  t.camera.global_transform=view;t.head_look.wanted=view;t.head_look._angles(view.basis)
  await capture("day%d-case-close"%day)
  if not focus_company(t):return false
 t.head_look.primary.pressed.emit()
 if not check(instance.campaign_loan_id()==assigned_id and instance.campaign_has_loan() and not t.company_cell.kit.visible,"physical pickup only after unlocking"):return false
 await capture("day%d-empty"%day)
 if not check(focus_company(t),"empty safe target"):return false
 t.head_look.primary.pressed.emit()
 if not check(not instance.campaign_safe_open(),"close empty safe"):return false
 if DisplayServer.get_name()=="headless" and not check(cold_safe(instance,false,true),"cold root restore empty closed safe"):return false
 return true

func focus_terminal(t)->bool:
 var head=t.head_look;var walk=head.walk
 walk._reset_motion(Vector3(-1.55,.032,-3.18))
 walk.active=true;walk.suspended=false;walk._set_outdoor(false)
 var eye:Vector3=walk.body.position+Vector3.UP*walk.EYE_HEIGHT
 var pose:=Transform3D(Basis.looking_at(t.CHECKIN_TARGET-eye,Vector3.UP),eye)
 t.camera.transform=pose
 head.looking=true;head.wanted=pose;head._angles(pose.basis);head.refresh()
 return head.tool=="checkin" and t.guard_terminal_reached()

func focus_phone(t)->bool:
 var head=t.head_look;var walk=head.walk
 var at:Vector3=head._targets().phone[0]
 for delta:Vector3 in [Vector3(.58,0,.65),Vector3(-.60,0,.65),Vector3(.30,0,.82)]:
  walk._reset_motion(Vector3(at.x,.032,at.z)+delta)
  walk.active=true;walk.suspended=false;walk._set_outdoor(false)
  var eye:Vector3=walk.body.position+Vector3.UP*walk.EYE_HEIGHT
  var pose:=Transform3D(Basis.looking_at(at-eye,Vector3.UP),eye)
  t.camera.transform=pose
  head.looking=true;head.wanted=pose;head._angles(pose.basis);head.refresh()
  if head.tool=="phone" and head._campaign_phone_reachable():return true
 return false

func _probe()->void:
 root.size=Vector2i(1200,540)
 capture_folder=OS.get_environment("NS_LOAN_CAPTURE_DIR")
 if not capture_folder.is_empty():DirAccess.make_dir_recursive_absolute(capture_folder)
 var day:=clampi(int(OS.get_environment("NS_LOAN_DAY")),1,2)
 var main:PackedScene=load(ProjectSettings.get_setting("application/run/main_scene"))
 var instance=main.instantiate();root.add_child(instance);current_scene=instance
 await process_frame
 instance.campaign_day=day
 instance.shift=Night.create_shift(0,1234567+day)
 instance.shift.night[Campaign.KEY]=Campaign.create(day)
 instance._mount_shift()
 var t=instance.table
 var warm=t.find_child("GuardShiftLoading",true,false)
 if is_instance_valid(warm):
  warm.free();t.remove_meta("guard_warming");t.process_mode=Node.PROCESS_MODE_INHERIT
 # This capture harness skips only deferred software GL prewarm.
 for i in 4:await process_frame
 if not check(focus_company(t) and not instance.campaign_pickup_loan(),"closed safe blocks pickup before briefing"):return
 if not check(focus_terminal(t) and t.check_in(),"actual check-in"):return
 t.night.seconds=Campaign.CALL_AFTER
 instance._process(.01)
 if not check(focus_phone(t) and t.head_look.primary.text=="Снять трубку","briefing telephone target"):return
 t.head_look.primary.pressed.emit()
 if not check(instance.campaign_status().subtitle.contains(CampaignLoan.code(t.night)),"briefing contains saved four-digit code"):return
 instance.campaign_hud.status_age=0.;instance.campaign_hud._process(.1)
 await capture("day%d-phone-code"%day)
 if not check(instance.campaign_hud.subtitle_panel.visible and instance.campaign_hud.subtitle_text.text.contains(CampaignLoan.code(t.night)),"actual phone conversation displays code"):return
 if not check(focus_company(t),"leave phone for safe"):return
 instance.campaign_hud._process(.01)
 if not check(not instance.campaign_hud.subtitle_panel.visible and not instance.campaign_hud.subtitle_text.text.contains(CampaignLoan.code(t.night)),"leaving phone immediately clears code"):return
 if not check(focus_phone(t) and t.head_look.primary.text=="Уточнить код","repeat code phone action"):return
 t.head_look.primary.pressed.emit()
 if not check(instance.campaign_status().subtitle.contains(CampaignLoan.code(t.night)),"repeat gives exact same code"):return
 instance.campaign_hud.status_age=0.;instance.campaign_hud._process(.1)
 if not check(instance.campaign_hud.subtitle_panel.visible and instance.campaign_hud.subtitle_text.text.contains(CampaignLoan.code(t.night)),"repeat actual phone subtitle"):return
 if not await pick_company(instance,day):return
 var copy:Dictionary=bytes_to_var(var_to_bytes(instance.shift.night))
 if not check(CampaignLoan.unlocked(copy) and not CampaignLoan.opened(copy) and CampaignLoan.code(copy)==CampaignLoan.code(instance.shift.night),"empty closed state persisted"):return
 print("NIGHT_SHIFT_SAFE_OK")
 if is_instance_valid(t.company_cell.hinge) and t.company_cell.hinge.is_running():await t.company_cell.hinge.finished
 instance.queue_free();current_scene=null;instance=null
 for i in 12:await process_frame
 quit(0)

