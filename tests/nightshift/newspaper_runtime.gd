extends SceneTree
const News=preload("res://scripts/nightshift/newspaper_issue.gd")
const Layout=preload("res://scripts/nightshift/newspaper_page_layout.gd")
const Inventory=preload("res://scripts/nightshift/local_inventory.gd")
var fails:=0
var checks:=0
func _initialize()->void:call_deferred("run")
func ck(ok:bool,label:String)->void:
 checks+=1
 if not ok:fails+=1
 print("PASS " if ok else "FAIL ",label)
func frames(n:int=3)->void:
 for i in n:await process_frame
func tap(p:Vector2,index:int=0)->void:
 var ev=InputEventScreenTouch.new()
 ev.position=p;ev.index=index;ev.pressed=true;root.push_input(ev,true)
 await process_frame
 ev=InputEventScreenTouch.new()
 ev.position=p;ev.index=index;ev.pressed=false;root.push_input(ev,true)
 await process_frame
func swipe(a:Vector2,b:Vector2)->void:
 var t=InputEventScreenTouch.new()
 t.position=a;t.index=0;t.pressed=true;root.push_input(t,true)
 await process_frame
 var d=InputEventScreenDrag.new()
 d.index=0;d.position=b;d.relative=b-a;root.push_input(d,true)
 await process_frame
 t=InputEventScreenTouch.new()
 t.index=0;t.position=b;t.pressed=false;root.push_input(t,true)
 await process_frame
func shot(name:String)->void:
 await frames(3)
 await RenderingServer.frame_post_draw
 var img:=root.get_texture().get_image()
 ck(img.save_png("res://newspaper-review/"+name+".png")==OK,"actual native screenshot "+name)
func layout()->void:
 for day in [1,2]:
  var edition:Dictionary=News.issue(day,day)
  ck(edition.pages.size()==8,"eight articles day "+str(day))
  var chars:=0
  var print_pages:=0
  for i in edition.pages.size():
   var article:Dictionary=edition.pages[i]
   chars+=str(article.text).length()
   ck(str(article.text).length()>300 and not str(article.author).is_empty(),"complete named article %d/%d"%[day,i])
   if article.has("illustration"):ck(ResourceLoader.exists(article.illustration),"authored engraving "+str(article.illustration))
   for px in [36,44]:
    var pages:Array=Layout.paginate({"content":article,"title":article.headline,"chapter":"legacy","page":i},px,960,1024,38,930)
    if px==36:print_pages+=pages.size()
    var fit:=true
    var wrapped:Array[String]=[]
    for pg in pages:
     for col in pg.columns:
      if int(pg.body_start)+col.size()*int(pg.step)>930:fit=false
      for line:String in col:wrapped.append(line)
    var actual:=" ".join(wrapped).replace(" ","").replace("\n","")
    var expected:=str(article.text).replace(" ","").replace("\n","")
    ck(fit and actual==expected,"complete column pagination %d/%d/%d"%[day,i,px])
  ck(chars>5000 and print_pages>=8,"full issue %d: %d characters, %d reading pages"%[day,chars,print_pages])
  print("ISSUE ",day," chars=",chars," pages=",print_pages)
 ck(News.issue(1,1).pages[0].text!=News.issue(2,2).pages[0].text,"different editions")
 ck(News.issue(2,2).id!=News.issue(2,3).id and News.issue(2,2).pages[-1].text!=News.issue(2,3).pages[-1].text,"repeat changes serial and dispatch")
func aim(room)->void:
 room.body.position=Vector3(-1.24,0.,1.21)
 var p:Vector3=room.newspaper_model.global_position+Vector3.UP*.012
 var ray:Vector3=(p-(room.body.position+Vector3.UP*room.EYE)).normalized()
 room.yaw=atan2(-ray.x,-ray.z);room.pitch=asin(ray.y);room._apply_look()
 await frames(3)
func inspect(room,day:int)->bool:
 await aim(room)
 ck(room._context_target(room.surface.size*.5)=="newspaper","physical ray selects newspaper day "+str(day))
 ck(room.action.visible and room.action.text=="Читать газету","shared context radial reads newspaper")
 await shot("01-folded-room-day"+str(day))
 if not room.action.visible:return false
 await tap(room.action.get_global_rect().get_center())
 await frames(4)
 ck(room.has_open_newspaper() and not room.enabled and not room.newspaper_model.visible,"reader takes physical edition and suspends motion")
 if not room.has_open_newspaper():return false
 var reader=room.newspaper_reader
 var book=reader.book
 ck(book.is_inspecting(),"reuses closed Book3D")
 ck(book.legacy_page()==0 and book.page_index==0,"new publication opens front page day "+str(day))
 await shot("02-held-day"+str(day))
 var p:Vector2=reader.get_global_rect().position+reader._physical_rect().get_center()*reader.size/Vector2(reader.viewport.size)
 await tap(p)
 for i in 45:
  if book.is_fullscreen() and not book.is_transitioning():break
  await process_frame
 ck(book.is_fullscreen() and not book.is_transitioning(),"real touch reveals fullscreen newspaper")
 if not book.is_fullscreen():return false
 await shot("03-open-day"+str(day))
 var before:int=book.page_index
 var size:=Vector2(root.size)
 await swipe(size*Vector2(.71,.5),size*Vector2(.29,.5))
 for i in 45:
  if not book.is_transitioning():break
  await process_frame
 ck(book.page_index>before,"real right-to-left swipe turns pages")
 await shot("04-next-day"+str(day))
 room.close_newspaper()
 for i in 45:
  if not book.is_transitioning():break
  await process_frame
 room.close_newspaper()
 await frames(3)
 ck(not room.has_open_newspaper() and room.enabled and room.newspaper_model.visible,"returns intact to room")
 return true
func run()->void:
 root.size=Vector2i(1200,540)
 Input.emulate_mouse_from_touch=false
 DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://newspaper-review"))
 layout()
 var g=load("res://scenes/main.tscn").instantiate()
 g.saving_allowed=false
 root.add_child(g)
 await frames(5)
 g.saving_allowed=false
 # This regression starts an established profile; Day 0 has its own live route.
 g.profile_started=true
 var new_button=g.menu.find_child("NewShift",true,false)
 ck(is_instance_valid(new_button),"actual NewShift button")
 if is_instance_valid(new_button):await tap(new_button.get_global_rect().get_center())
 var apartment_deadline:=Time.get_ticks_msec()+60000
 while g.mode!="apartment" and Time.get_ticks_msec()<apartment_deadline:await process_frame
 ck(g.mode=="apartment" and is_instance_valid(g.home_room),"actual menu enters apartment")
 if not is_instance_valid(g.home_room):quit(1);return
 var room=g.home_room
 ck(room.newspaper_issue.id=="ns.newspaper.1","day1 actual publication")
 if not await inspect(room,1):quit(1);return
 ck(g.mode=="apartment" and g.serial==0,"reading does not start shift")
 var progress:Dictionary=g.book_reading()
 ck(progress.get("books",{}).has("ns.newspaper.1"),"persisted issue reading progress")
 var day1:Dictionary=progress.get("books",{}).get("ns.newspaper.1",{})
 ck(int(day1.get("page",0))>0,"day1 page advanced independently")
 await aim(room)
 await tap(room.action.get_global_rect().get_center())
 await frames(4)
 ck(room.has_open_newspaper() and room.newspaper_reader.book.legacy_page()==int(day1.get("page",0)),"same issue reopens its saved article")
 var esc:=InputEventKey.new();esc.keycode=KEY_ESCAPE;esc.pressed=true
 root.push_input(esc,true);await frames(2)
 esc=InputEventKey.new();esc.keycode=KEY_ESCAPE;esc.pressed=false;root.push_input(esc,true);await frames(4)
 ck(g.mode=="apartment" and not room.has_open_newspaper(),"actual back closes newspaper without leaving apartment")
 var inv=Inventory.new()
 inv.restore(g.inventory.snapshot())
 ck(inv.card_book_progress().get("books",{}).has("ns.newspaper.1"),"round-trip inventory preserves newspaper")
 room.configure(2,false,"dawn",2)
 await frames(4)
 ck(room.newspaper_issue.id=="ns.newspaper.2","day2 separate publication")
 if not await inspect(room,2):quit(1);return
 await aim(room);await tap(room.action.get_global_rect().get_center());await frames(4)
 ck(room.has_open_newspaper(),"second edition reopens physical reader")
 g.notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST);await frames(4)
 ck(g.mode=="apartment" and not room.has_open_newspaper(),"Android Back on closed book returns to room only")
 print("NEWSPAPER CHECKS ",checks," FAIL ",fails)
 quit(0 if fails==0 else 1)
