extends ScrollContainer
## Location-neutral compact dialogue choices. Callers own graph/lifecycle;
## the callback receives stable event/node/choice identities, never a row index.
const TEXT:Font=preload("res://assets/ui/front_menu/menu-text.ttf")
var _identity:=""
var _callback:Callable
var _buttons:Array[Button]=[]
var _locked:=false
var max_height:=212.
var _list:VBoxContainer
var _wanted_height:=0.

func _ready()->void:
 name="DialogueChoices"
 mouse_filter=Control.MOUSE_FILTER_STOP
 horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
 vertical_scroll_mode=ScrollContainer.SCROLL_MODE_AUTO
 follow_focus=true
 _ensure_list();hide()

func _ensure_list()->void:
 if is_instance_valid(_list):return
 _list=VBoxContainer.new();_list.name="ReplyRows";_list.mouse_filter=Control.MOUSE_FILTER_PASS
 _list.size_flags_horizontal=Control.SIZE_EXPAND_FILL
 _list.add_theme_constant_override("separation",4);add_child(_list)

func clear_choices()->void:
 for button in _buttons:
  if is_instance_valid(button):_list.remove_child(button);button.queue_free()
 _buttons.clear();_identity="";_locked=false;_wanted_height=0.;custom_minimum_size.y=0.;hide()

func configure(view:Dictionary,callback:Callable)->void:
 var event_id:=str(view.get("event_id",""))
 var node_id:=str(view.get("node",""))
 var identity:=JSON.stringify([event_id,node_id,view.get("serial",0)])
 if event_id.is_empty() or node_id.is_empty() or bool(view.get("finished",false)):
  clear_choices();return
 _callback=callback
 if identity==_identity:return
 clear_choices();_ensure_list();_identity=identity;scroll_vertical=0
 var options:Variant=view.get("choices",[])
 if options is Array:
  for option:Variant in options:
   if option is Dictionary and not str(option.get("id","")).is_empty():
    _add_option(event_id,node_id,str(option.id),str(option.get("text","")))
 if _buttons.is_empty() and bool(view.get("can_advance",false)):
  _add_option(event_id,node_id,"","Продолжить")
 custom_minimum_size.y=minf(max_height,_wanted_height+maxi(0,_buttons.size()-1)*4.)
 visible=not _buttons.is_empty()

func _add_option(event_id:String,node_id:String,choice_id:String,caption:String)->void:
 var button:=Button.new()
 button.name="DialogueChoice"+str(_buttons.size())
 button.text=caption;button.custom_minimum_size=Vector2(0,36)
 button.size_flags_horizontal=Control.SIZE_EXPAND_FILL
 button.mouse_filter=Control.MOUSE_FILTER_STOP;button.focus_mode=Control.FOCUS_NONE
 button.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
 style_button(button,15)
 button.pressed.connect(_press.bind(event_id,node_id,choice_id))
 _list.add_child(button);_buttons.append(button)
 # Approximate wrapped text height only controls the viewport; actual Button
 # minimum size still determines each row. Excess scrolls, never hides choices.
 _wanted_height+=maxf(36.,float(ceili(float(caption.length())/56.))*19.+10.)

static func style_button(button:Button,px:int=15)->void:
 button.add_theme_font_override("font",TEXT);button.add_theme_font_size_override("font_size",px)
 button.add_theme_color_override("font_color",Color("#f1e7d0"));button.add_theme_color_override("font_hover_color",Color("#fff1c8"))
 for state:String in ["normal","hover","pressed","disabled"]:
  var style:=StyleBoxFlat.new();style.bg_color=Color("#263638") if state=="normal" else (Color("#45534a") if state=="disabled" else Color("#435448"))
  style.set_corner_radius_all(4);style.set_border_width_all(1);style.border_color=Color("#7f785d")
  style.content_margin_left=8.;style.content_margin_right=8.;style.content_margin_top=4.;style.content_margin_bottom=4.
  button.add_theme_stylebox_override(state,style)

func _press(event_id:String,node_id:String,choice_id:String)->void:
 if _locked or not _callback.is_valid():return
 _locked=true
 for button in _buttons:button.disabled=true
 var accepted:Variant=_callback.call(event_id,node_id,choice_id)
 if accepted is bool and not accepted:
  _locked=false
  for button in _buttons:button.disabled=false
