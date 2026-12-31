extends Control
## Campaign status layer: only display state from the real watch host.
## The phone remains a physical interactable; this layer never grants credit.
const HEAVY:Font=preload("res://assets/ui/front_menu/menu-bold.ttf")
const TEXT:Font=preload("res://assets/ui/front_menu/menu-text.ttf")
const PAPER:=Color("#f1e7d0")
const GOLD:=Color("#efb765")
const GREEN:=Color("#c0d0a6")
var host:Control
var watch:Control
var objective:Label
var progress_line:Label
var subtitle_panel:PanelContainer
var subtitle_text:Label
var subtitle_hand:String="" # last logical call event on this mounted watch
var observed:=false
var last_phase:=""
var ringing:=false
var ring_wait:=0.0
var voice_delay:=-1.0
var speech_time:=0.0
var subtitle_time:=0.0
var receiver_raised:=false
var status_age:=0.0
var subtitle_side:=false

func setup(owner:Control,table:Control)->void:
 host=owner;watch=table

func _ready()->void:
 name="CampaignHud"
 mouse_filter=Control.MOUSE_FILTER_IGNORE
 z_index=25
 set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
 objective=_label("CampaignActivity",HEAVY,14,PAPER)
 add_child(objective);objective.set_anchors_preset(Control.PRESET_CENTER_TOP)
 objective.offset_left=-220.;objective.offset_right=220.
 objective.offset_top=43.;objective.offset_bottom=63.
 progress_line=_label("CampaignProgress",TEXT,13,GOLD)
 add_child(progress_line);progress_line.set_anchors_preset(Control.PRESET_CENTER_TOP)
 progress_line.offset_left=-220.;progress_line.offset_right=220.
 progress_line.offset_top=62.;progress_line.offset_bottom=80.
 objective.hide();progress_line.hide()
 subtitle_panel=PanelContainer.new();subtitle_panel.name="CampaignSubtitle"
 subtitle_panel.mouse_filter=Control.MOUSE_FILTER_IGNORE
 var box:=StyleBoxFlat.new();box.bg_color=Color.from_string("#111b22dd",Color.BLACK)
 box.set_corner_radius_all(4)
 box.content_margin_top=7.;box.content_margin_bottom=8.
 box.content_margin_left=12.;box.content_margin_right=12.
 subtitle_panel.add_theme_stylebox_override("panel",box)
 add_child(subtitle_panel);subtitle_panel.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
 subtitle_panel.offset_left=-274.;subtitle_panel.offset_right=274.
 subtitle_panel.offset_top=-132.;subtitle_panel.offset_bottom=-82.
 var stack:=VBoxContainer.new()
 stack.mouse_filter=Control.MOUSE_FILTER_IGNORE
 stack.add_theme_constant_override("separation",1)
 subtitle_panel.add_child(stack)
 var who:=_label("Caller",HEAVY,12,GOLD)
 who.text="НАЧАЛЬСТВО  ·  ТЕЛЕФОН";stack.add_child(who)
 subtitle_text=_label("CampaignSubtitleText",TEXT,16,PAPER)
 subtitle_text.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
 stack.add_child(subtitle_text);subtitle_panel.hide()

func _label(key:String,font:Font,px:int,tint:Color)->Label:
 var label:=Label.new();label.name=key
 label.mouse_filter=Control.MOUSE_FILTER_IGNORE
 label.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
 label.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
 label.add_theme_font_override("font",font)
 label.add_theme_font_size_override("font_size",px)
 label.add_theme_color_override("font_color",tint)
 label.add_theme_color_override("font_outline_color",Color(0.02,.04,.055,.96))
 label.add_theme_constant_override("outline_size",3)
 return label

func _sound()->Variant:
 return watch.get("sound") if is_instance_valid(watch) else null

func _props()->Variant:
 if not is_instance_valid(watch):return null
 var supply:Variant=watch.get("supply")
 if not is_instance_valid(supply):return null
 return supply.get("props")

func _stop_ring()->void:
 if not ringing:return
 var sound:Variant=_sound()
 if is_instance_valid(sound) and sound.has_method("checkout_ring_stop"):sound.checkout_ring_stop()
 ringing=false;ring_wait=0.

func _end_call()->void:
 voice_delay=-1.;speech_time=0.
 if not receiver_raised:
  if is_instance_valid(watch):
   watch.remove_meta("campaign_phone_busy")
   watch.remove_meta("campaign_phone_pending")
  return
 receiver_raised=false
 var sound:Variant=_sound()
 if is_instance_valid(sound) and is_instance_valid(sound.get("checkout_voice")):sound.get("checkout_voice").stop()
 if is_instance_valid(watch):
  watch.remove_meta("campaign_phone_busy")
  watch.remove_meta("campaign_phone_pending")
 var props:Variant=_props()
 if is_instance_valid(props):props.animate_action("phone_hangup")

func _start_call(dial:bool)->void:
 _stop_ring()
 _end_call()
 var props:Variant=_props()
 if not is_instance_valid(props):return
 props.animate_action("phone" if dial else "phone_answer")
 receiver_raised=true;watch.set_meta("campaign_phone_busy",true)
 # On a report, wait for the real dial click as well as receiver pickup.
 voice_delay=.92 if dial else .39

func _process(dt:float)->void:
 if not is_instance_valid(host) or not is_instance_valid(watch):hide();return
 if not host.has_method("campaign_status"):hide();return
 if watch.has_meta("guard_warming") or not watch.is_visible_in_tree():hide();return
 show()
 # Timers use the same paused scene tree as the watch, not wall time.
 subtitle_time=maxf(0.,subtitle_time-dt)
 if voice_delay>=0.:
  voice_delay-=dt
  if voice_delay<=0.:
   voice_delay=-1.
   var sound:Variant=_sound()
   var length:=.45
   if is_instance_valid(sound) and sound.has_method("checkout_answer"):length=maxf(.45,float(sound.checkout_answer()))
   speech_time=maxf(1.0,length+.12)
   subtitle_time=maxf(subtitle_time,speech_time+.8)
 elif speech_time>0.:
  speech_time=maxf(0.,speech_time-dt)
  if speech_time<=0.:_end_call()
 if ringing:ring_wait-=dt
 status_age-=dt
 if status_age>.0:return
 status_age=.075
 var state:Dictionary=host.call("campaign_status")
 var phase:=str(state.get("phase","awaiting"))
 var active:=bool(state.get("active",false))
 var should_ring:=active and phase=="ringing"
 if should_ring and not ringing:
  ringing=true;ring_wait=0.
 if should_ring and ring_wait<=0.:
  ring_wait=5.
  var sound:Variant=_sound()
  if is_instance_valid(sound) and sound.has_method("checkout_ring"):sound.checkout_ring()
 if not should_ring:_stop_ring()
 if not active:
  _end_call()
  subtitle_time=0.
 objective.visible=active and phase!="awaiting"
 progress_line.visible=objective.visible
 if objective.visible:
  var done:=bool(state.get("due_report",false))
  var mission_passed:=bool(state.get("mission_passed",false))
  var first:="ЗВОНОК  ·  НАЧАЛЬСТВО" if should_ring else "ДЕНЬ %d  ·  %s  %d/%d"%[int(state.get("day",1)),str(state.get("activity","Задание")),int(state.get("wins",0)),int(state.get("required",1))]
  var second:="Снимите трубку в сторожке" if should_ring else ("Отзвонитесь начальству" if done else ("Отчёт принят" if mission_passed else ("Комплект в сейфе." if bool(state.get("loan_waiting",false)) else "")))
  var tint:=GOLD if should_ring or done else (GREEN if mission_passed else PAPER)
  if objective.text!=first:objective.text=first
  if progress_line.text!=second:progress_line.text=second
  progress_line.visible=not second.is_empty()
  objective.add_theme_color_override("font_color",tint)
 var call_id:=str(state.get("subtitle_id",""))
 if active and not call_id.is_empty() and call_id!=subtitle_hand:
  subtitle_hand=call_id
  var words:=str(state.get("subtitle",""))
  if not words.is_empty():
   subtitle_text.text=words
   subtitle_time=maxf(5.2,float(words.length())*.046)
   # Restored watches can show a recap without making the handset rise
   # wherever the player happened to save. A live answer/report animates.
   var pending:=str(watch.get_meta("campaign_phone_pending",""))
   if not pending.is_empty():
    _start_call(pending in ["report","repeat"])
   elif observed and (last_phase=="ringing" or phase=="reported"):
    _start_call(phase=="reported")
 last_phase=phase
 observed=true
 var side:bool=watch.get("guard_overlay_kind")=="safe_code"
 if side!=subtitle_side:
  subtitle_side=side
  if side:
   subtitle_panel.set_anchors_preset(Control.PRESET_CENTER_LEFT)
   subtitle_panel.offset_left=14.;subtitle_panel.offset_right=298.
   subtitle_panel.offset_top=-100.;subtitle_panel.offset_bottom=80.
  else:
   subtitle_panel.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
   subtitle_panel.offset_left=-274.;subtitle_panel.offset_right=274.
   subtitle_panel.offset_top=-132.;subtitle_panel.offset_bottom=-82.
 subtitle_panel.visible=active and subtitle_time>0.
 if subtitle_panel.visible:subtitle_panel.modulate.a=clampf(subtitle_time/.35,0.,1.)

func _exit_tree()->void:
 _stop_ring()
 _end_call()
