extends Node
## Diegetic terminal: the existing physical convex glass is the display. A
## small retained viewport renders only when the text changes; no world overlay.
signal read_complete
signal closed
const SIZE:=Vector2i(640,450)
const TEXT:Font=preload("res://assets/ui/front_menu/menu-text.ttf")
const BOLD:Font=preload("res://assets/ui/front_menu/menu-bold.ttf")
const INK:=Color("#a8e8b3")
const ACCENT:=Color("#efdd9d")
const DIM:=Color("#75a68c")
const SCREEN_CENTER:=Vector3(-.23,1.162,-1.215)
const SCREEN_SIZE:=Vector2(.416,.292)
var mail:Dictionary={}
var viewport:SubViewport
var canvas:Control
var screen:MeshInstance3D
var page:="menu"
var unread:=true
var active:=false
var buttons:Dictionary={}

func setup(glass:MeshInstance3D,unread_mail:bool,record:Dictionary)->void:
 screen=glass;unread=unread_mail;mail=record.duplicate(true)
 viewport=SubViewport.new();viewport.name="HomeCRTText";viewport.size=SIZE
 viewport.transparent_bg=false;viewport.gui_disable_input=true
 add_child(viewport)
 canvas=Control.new();canvas.size=Vector2(SIZE);viewport.add_child(canvas)
 canvas.draw.connect(_render)
 # Actual mesh-local vertex coordinates preserve the original curved glass,
 # including rounded corners. Readable emission does not light the room.
 var shader:=Shader.new()
 shader.code="""shader_type spatial;
render_mode unshaded, cull_back;
uniform sampler2D phosphor : source_color, filter_linear;
varying vec2 text_uv;
void vertex(){text_uv=vec2((VERTEX.x+.458)/.416,(1.308-VERTEX.y)/.292);}
void fragment(){ALBEDO=texture(phosphor,clamp(text_uv,vec2(0.),vec2(1.))).rgb;}
"""
 var mat:=ShaderMaterial.new();mat.shader=shader;mat.set_shader_parameter("phosphor",viewport.get_texture())
 screen.material_override=mat
 _refresh()

func open()->void:
 active=true;page="menu";_refresh()

func close()->void:
 if not active:return
 active=false;page="menu";_refresh();closed.emit()

func _refresh()->void:
 if not is_instance_valid(canvas):return
 buttons.clear()
 match page:
  "menu":buttons["mail"]=Rect2(55,145,530,64);buttons["exit"]=Rect2(65,365,510,45)
  "inbox":buttons["letter"]=Rect2(55,134,530,94);buttons["menu"]=Rect2(65,365,510,45)
  "letter1":buttons["next"]=Rect2(326,362,243,45);buttons["inbox"]=Rect2(71,362,243,45)
  "letter2":buttons["done"]=Rect2(326,362,243,45);buttons["prev"]=Rect2(71,362,243,45)
 canvas.queue_redraw();viewport.render_target_update_mode=SubViewport.UPDATE_ONCE

func _line(value:String,x:float,y:float,size_:int,color:Color=INK,font:Font=TEXT)->void:
 canvas.draw_string(font,Vector2(x,y),value,HORIZONTAL_ALIGNMENT_LEFT,-1,size_,color)

func _wrap(value:String,width:float,font_size:int)->PackedStringArray:
 var lines:=PackedStringArray()
 for paragraph:String in value.split("\n"):
  if paragraph.is_empty():lines.append("");continue
  var row:=""
  for word:String in paragraph.split(" "):
   var proposed:=word if row.is_empty() else row+" "+word
   if not row.is_empty() and TEXT.get_string_size(proposed,HORIZONTAL_ALIGNMENT_LEFT,-1,font_size).x>width:
    lines.append(row);row=word
   else:row=proposed
  lines.append(row)
 return lines

func _button(id:String,label:String)->void:
 var rect:Rect2=buttons[id]
 canvas.draw_rect(rect,Color("#163d31"));canvas.draw_rect(rect,Color("#427b61"),false,2.)
 var text_size:=24
 var line_height:=TEXT.get_height(text_size)
 canvas.draw_string(TEXT,Vector2(rect.position.x+14,rect.position.y+(rect.size.y-line_height)*.5+TEXT.get_ascent(text_size)),label,HORIZONTAL_ALIGNMENT_LEFT,-1,text_size,INK)

func _render()->void:
 canvas.draw_rect(Rect2(Vector2.ZERO,Vector2(SIZE)),Color("#071e19"))
 _line("ДОМАШНИЙ КОМПЬЮТЕР  /  ТЕКСТОВЫЙ РЕЖИМ",65,53,18,DIM,BOLD)
 canvas.draw_line(Vector2(60,66),Vector2(580,66),DIM,1.)
 match page:
  "menu":
   _line("ГЛАВНОЕ МЕНЮ",35,103,30,ACCENT,BOLD)
   _button("mail","[1]  Почта"+("  ·  1 новое письмо" if unread else ""));_button("exit","[0]  Отойти от компьютера")
  "inbox":
   _line("ПОЧТА / ВХОДЯЩИЕ",35,103,30,ACCENT,BOLD)
   canvas.draw_rect(buttons.letter,Color("#163d31"));canvas.draw_rect(buttons.letter,Color("#427b61"),false,2.)
   _line("[1]  "+str(mail.sender)+("   ·   НОВОЕ" if unread else ""),70,174,25,INK,BOLD)
   _line("Тема: "+str(mail.subject),70,207,23)
   _button("menu","[0]  В главное меню")
  "letter1","letter2":
   var index:=0 if page=="letter1" else 1
   _line(str(mail.subject).to_upper()+"  ·  %d/2"%(index+1),35,93,26,ACCENT,BOLD)
   var y:=128.0
   for row:String in _wrap(mail.pages[index],566.,22):
    _line(row,35,y,22);y+=24.5 if not row.is_empty() else 13.0
   if index==0:_button("inbox","[0] Назад");_button("next","[1] Далее →")
   else:_button("prev","[0] ← Назад");_button("done","[1] Прочитано")

func select(id:String)->bool:
 if not active or not buttons.has(id):return false
 match id:
  "exit":close();return true
  "mail":page="inbox"
  "letter":page="letter1"
  "menu":page="menu"
  "next":page="letter2"
  "prev":page="letter1"
  "inbox":page="inbox"
  "done":
   page="inbox"
   if unread:unread=false;read_complete.emit()
 _refresh();return true

func key_pressed(key:int)->bool:
 if key in [KEY_ESCAPE,KEY_Q]:close();return true
 if key in [KEY_0,KEY_KP_0]:
  for back:String in ["exit","menu","inbox","prev"]:
   if buttons.has(back):return select(back)
 if key in [KEY_1,KEY_KP_1,KEY_ENTER,KEY_KP_ENTER]:
  for next:String in ["mail","letter","next","done"]:
   if buttons.has(next):return select(next)
 return false

func tap_at(origin:Vector3,ray:Vector3)->bool:
 if absf(ray.z)<.0001:return false
 var depth:=(SCREEN_CENTER.z-origin.z)/ray.z
 if depth<=0.:return false
 var at:=origin+ray*depth
 var uv:=Vector2((at.x-SCREEN_CENTER.x)/SCREEN_SIZE.x+.5,.5-(at.y-SCREEN_CENTER.y)/SCREEN_SIZE.y)
 if not Rect2(Vector2.ZERO,Vector2.ONE).has_point(uv):return false
 var pos:=uv*Vector2(SIZE)
 for id:String in buttons:
  if buttons[id].has_point(pos):return select(id)
 return false
