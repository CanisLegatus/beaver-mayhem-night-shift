extends Control
## Short editorial win accent over the real, still-interactive board. No modal,
## extra viewport, physics, input capture, shader or per-frame cost when idle.
const FONT=preload("res://assets/ui/front_menu/menu-bold.ttf")
const INK:=Color("#13201f")
const GOLD:=Color("#edc381")
const PAPER:=Color("#fff0d4")
const LIFE:=2.8
var title:="ПОБЕДА"
var detail:=""
var age:=0.
static func show_for(owner:Node,subtitle:String="",headline:String="ПОБЕДА")->Control:
 var canvas:=owner
 while is_instance_valid(canvas) and not canvas is Control:canvas=canvas.get_parent()
 if not is_instance_valid(canvas) or not canvas.is_inside_tree():return null
 var old:=canvas.get_node_or_null("VictoryAccent")
 if is_instance_valid(old):canvas.remove_child(old);old.queue_free()
 var effect:Control=load("res://scripts/nightshift/victory_accent.gd").new()
 effect.name="VictoryAccent"
 effect.set("title",headline)
 effect.set("detail",subtitle)
 canvas.add_child(effect)
 effect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
 if OS.has_feature("android"):Input.vibrate_handheld(60,.40)
 return effect
func _ready()->void:
 mouse_filter=Control.MOUSE_FILTER_IGNORE
 focus_mode=Control.FOCUS_NONE
 z_index=200
 set_process(true)
func _process(dt:float)->void:
 age+=dt
 if age>=LIFE:queue_free();return
 queue_redraw()
func _draw()->void:
 if size.x<20 or size.y<20:return
 var u:=clampf(age/.42,0.,1.)
 var alpha:=smoothstep(0.,1.,u)*(1.-smoothstep(LIFE-.55,LIFE,age))
 var scale_factor:=clampf(minf(size.x/960.,size.y/540.),.72,1.3)
 var width:=minf(size.x*.57,426.*scale_factor)
 var center:=Vector2(size.x*.5,size.y*.255+16.*scale_factor*(1.-u))
 var rect:=Rect2(center-Vector2(width*.5,42.*scale_factor),Vector2(width,84.*scale_factor))
 # Layered translucent strips taper at the ends. Warm gold keyline opens as
 # if a tiny engraved ribbon is revealed, with the physical board behind it.
 for i in 8:
  var inset:=float(i)*2.5*scale_factor
  draw_rect(Rect2(rect.position+Vector2(inset,0),rect.size-Vector2(2.*inset,0)),Color(INK,.06*alpha))
 var span:=width*.43*u
 for sign_y:float in [-1.,1.]:
  var y:float=center.y+sign_y*36.*scale_factor
  draw_line(Vector2(center.x-span,y),Vector2(center.x+span,y),Color(GOLD,.87*alpha),maxf(1.,1.3*scale_factor),true)
 var main_size:=roundi(34.*scale_factor)
 var detail_size:=roundi(14.*scale_factor)
 var main_w:=FONT.get_string_size(title,HORIZONTAL_ALIGNMENT_LEFT,-1,main_size).x
 var detail_w:=FONT.get_string_size(detail,HORIZONTAL_ALIGNMENT_LEFT,-1,detail_size).x
 draw_string(FONT,Vector2(center.x-main_w*.5+1.,center.y+3.+1.),title,HORIZONTAL_ALIGNMENT_LEFT,-1,main_size,Color(INK,.95*alpha))
 draw_string(FONT,Vector2(center.x-main_w*.5,center.y+3.),title,HORIZONTAL_ALIGNMENT_LEFT,-1,main_size,Color(PAPER,alpha))
 draw_string(FONT,Vector2(center.x-detail_w*.5,center.y+22.*scale_factor),detail,HORIZONTAL_ALIGNMENT_LEFT,-1,detail_size,Color(GOLD,alpha))
 # Four glints outside the typography, no particle allocation.
 for sign_x:float in [-1.,1.]:
  var p:=center+Vector2(sign_x*(width*.45+9.*(1.-u)),0)
  var r:=5.*scale_factor
  draw_line(p-Vector2(r,0),p+Vector2(r,0),Color(GOLD,alpha),1.2,true)
  draw_line(p-Vector2(0,r),p+Vector2(0,r),Color(GOLD,alpha),1.2,true)
