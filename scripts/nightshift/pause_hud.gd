extends Control
## Separate always-processing HUD layer; both first-person scenes genuinely pause.
signal pause_requested
signal resume_requested
signal menu_requested

const HEAVY:Font=preload("res://assets/ui/front_menu/menu-bold.ttf")
const TEXT:Font=preload("res://assets/ui/front_menu/menu-text.ttf")
const PAPER:=Color("#f1dfb6")
const GOLD:=Color("#efb765")
var pause_button:Button
var shade:ColorRect
var resume_button:Button
var menu_button:Button
var watch:Control
var apartment_mode:=false
var test_day:=0
var test_badge:Label
var pause_touch_id:=-1

func setup(owner:Control,room_mode:=false,technical_day:=0)->void:
 watch=owner;apartment_mode=room_mode;test_day=technical_day

func _ready()->void:
 process_mode=Node.PROCESS_MODE_ALWAYS
 mouse_filter=Control.MOUSE_FILTER_IGNORE
 z_index=80
 set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
 pause_button=_button("PauseShift","",16,_request_pause)
 pause_button.custom_minimum_size=Vector2(44.,44.)
 pause_button.focus_mode=Control.FOCUS_NONE
 for state in ["normal","hover","pressed","focus","disabled","hover_pressed"]:
  pause_button.add_theme_stylebox_override(state,StyleBoxEmpty.new())
 pause_button.draw.connect(_draw_pause_icon)
 pause_button.tooltip_text="Пауза"
 add_child(pause_button)
 pause_button.set_anchors_preset(Control.PRESET_TOP_RIGHT)
 pause_button.offset_left=-50.;pause_button.offset_right=-6.
 pause_button.offset_top=4.;pause_button.offset_bottom=48.
 if test_day!=0:
  test_badge=Label.new();test_badge.name="TechnicalTestBadge";test_badge.text="ТЕСТ · ДЕНЬ %d"%maxi(0,test_day)
  test_badge.mouse_filter=Control.MOUSE_FILTER_IGNORE
  test_badge.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT;test_badge.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
  test_badge.add_theme_font_override("font",HEAVY);test_badge.add_theme_font_size_override("font_size",14)
  test_badge.add_theme_color_override("font_color",GOLD);test_badge.add_theme_color_override("font_outline_color",Color("#172944"));test_badge.add_theme_constant_override("outline_size",4)
  add_child(test_badge);test_badge.set_anchors_preset(Control.PRESET_TOP_RIGHT)
  test_badge.offset_left=-245.;test_badge.offset_right=-57.;test_badge.offset_top=7.;test_badge.offset_bottom=40.
 shade=ColorRect.new();shade.name="PausedOverlay";shade.color=Color(0.035,0.055,0.085,.57)
 shade.mouse_filter=Control.MOUSE_FILTER_STOP
 add_child(shade);shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
 var center:=CenterContainer.new();center.mouse_filter=Control.MOUSE_FILTER_IGNORE
 shade.add_child(center);center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
 var panel:=PanelContainer.new();panel.custom_minimum_size.x=316.
 panel.add_theme_stylebox_override("panel",_style(Color("#172944"),GOLD,12,16))
 center.add_child(panel)
 var content:=VBoxContainer.new();content.add_theme_constant_override("separation",10);panel.add_child(content)
 var title:=Label.new();title.text="ПАУЗА";title.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
 title.add_theme_font_override("font",HEAVY);title.add_theme_font_size_override("font_size",29)
 title.add_theme_color_override("font_color",GOLD);content.add_child(title)
 var note:=Label.new();note.text="Тестовый режим. Прогресс не сохраняется." if test_day!=0 else ("Время и движение остановлены." if apartment_mode else "Время смены остановлено.");note.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
 note.add_theme_font_override("font",TEXT);note.add_theme_font_size_override("font_size",16)
 note.add_theme_color_override("font_color",PAPER);content.add_child(note)
 resume_button=_button("ResumeShift","Продолжить" if apartment_mode else "Продолжить смену",19,resume_requested.emit);content.add_child(resume_button)
 menu_button=_button("SaveAndMenu","Выйти из теста" if test_day!=0 else "Сохранить и в меню",17,menu_requested.emit);content.add_child(menu_button)
 set_paused(false)

func _request_pause()->void:
 # GUI touch fallback can arrive one frame before visibility catches up.
 if _available() and not shade.visible:pause_requested.emit()

func _draw_pause_icon()->void:
 # Small, clear diegetic-style mark; preserve a 44x44 logical touch target.
 var center:=pause_button.size*0.5
 var color:=GOLD if pause_button.button_pressed or pause_button.is_hovered() else PAPER
 for x in [-5.,2.]:
  var bar:=Rect2(center+Vector2(x,-8.),Vector2(4.,16.))
  pause_button.draw_rect(bar.grow(1.25),Color(0.025,0.04,0.06,.88))
  pause_button.draw_rect(bar,color)

func _available()->bool:
 var marker:Variant=get_tree().root.get_meta("nightshift_book_fullscreen",false)
 # BookFullscreen uses a positive integer ownership token; tests/older
 # callers may use a boolean. Never compare unlike Variant types.
 if (marker is bool and marker) or (marker is int and int(marker)>0):return false
 if not is_instance_valid(watch) or not watch.is_visible_in_tree() or watch.has_meta("guard_warming"):return false
 if watch.has_method("has_open_periodicals") and watch.has_open_periodicals():return false
 if apartment_mode and watch.has_method("has_open_newspaper") and watch.has_open_newspaper():return false
 # Once the physical departure animation begins, don't capture a pause tap
 # while its one-shot completion is already queued for the next scene.
 return not apartment_mode or watch.get("exiting")!=true

func _process(_dt:float)->void:
 var available:=_available()
 if pause_button.visible!=available and not shade.visible:pause_button.visible=available
 if is_instance_valid(test_badge):test_badge.visible=available and not shade.visible

# Godot's raw touch input is dispatched before Control GUI input. The same
# pause icon must win over the FPS look handler in either scene, and only
# capture its own finger; unrelated movement/look touches still route normally.
func _input(event:InputEvent)->void:
 if Input.emulate_mouse_from_touch or not is_instance_valid(pause_button) or not pause_button.visible:return
 if not _available():
  pause_touch_id=-1
  return
 if event is InputEventScreenTouch:
  var touch:=event as InputEventScreenTouch
  var inside:=pause_button.get_global_rect().has_point(touch.position)
  if touch.pressed and not touch.canceled and pause_touch_id<0 and inside:
   pause_touch_id=touch.index
   get_viewport().set_input_as_handled()
  elif touch.index==pause_touch_id and (not touch.pressed or touch.canceled):
   pause_touch_id=-1
   get_viewport().set_input_as_handled()
   if inside and not touch.canceled:_request_pause()
 elif event is InputEventScreenDrag and event.index==pause_touch_id:
  get_viewport().set_input_as_handled()

func _unhandled_input(event:InputEvent)->void:
 if shade.visible and event.is_action_pressed("ui_cancel"):
  get_viewport().set_input_as_handled();resume_requested.emit()

func set_paused(value:bool)->void:
 if not is_instance_valid(shade):return
 shade.visible=value
 pause_touch_id=-1
 pause_button.visible=not value and _available()
 if value:resume_button.grab_focus()
 else:resume_button.release_focus();menu_button.release_focus()

func _style(bg:Color,rim:Color,radius:int,margin:int)->StyleBoxFlat:
 var s:=StyleBoxFlat.new();s.bg_color=bg;s.border_color=rim;s.set_corner_radius_all(radius)
 s.set_border_width_all(1);s.border_width_bottom=3
 s.content_margin_left=margin;s.content_margin_right=margin
 s.content_margin_top=margin;s.content_margin_bottom=margin
 return s

func _button(id:String,caption:String,px:int,callback:Callable)->Button:
 var b:=Button.new();b.name=id;b.text=caption;b.custom_minimum_size.y=44
 b.add_theme_font_override("font",HEAVY);b.add_theme_font_size_override("font_size",px)
 for state in ["font_color","font_hover_color","font_pressed_color","font_focus_color"]:
  b.add_theme_color_override(state,PAPER)
 b.add_theme_stylebox_override("normal",_style(Color("#233b4a"),GOLD,8,6))
 b.add_theme_stylebox_override("hover",_style(Color("#315d65"),GOLD,8,6))
 b.add_theme_stylebox_override("pressed",_style(Color("#254756"),GOLD,8,6))
 b.pressed.connect(callback)
 b.gui_input.connect(func(event:InputEvent):
  if event is InputEventScreenTouch and not Input.emulate_mouse_from_touch and not event.canceled:
   if event.pressed:b.set_meta("pause_touch",event.index)
   elif b.get_meta("pause_touch",-100)==event.index:
    b.remove_meta("pause_touch")
    b.accept_event();callback.call())
 return b
