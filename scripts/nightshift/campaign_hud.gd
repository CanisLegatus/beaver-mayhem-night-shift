extends Control
## Campaign status layer: only display state from the real watch host.
## The phone remains a physical interactable; this layer never grants credit.
const HEAVY:Font=preload("res://assets/ui/front_menu/menu-bold.ttf")
const Director=preload("res://scripts/nightshift/day_director.gd")
const DialogueChoices=preload("res://scripts/systems/dialogue_choices.gd")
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
var subtitle_caller:Label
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
var code_subtitle:=false
# Story conversations share the physical receiver/audio and use the same
# pause-aware timers. The saved director, never this HUD, owns queue state.
var story_id:=""
var story_hand:=""
var story_stage:=""
var story_reply:=""
var story_time:=0.
var graph_active:=false
var graph_identity:=""
var graph_line_node:=""
var graph_line_serial:=-1
var phone_speaker:=""
var graph_remote_end:=false
var graph_choices:Variant
var graph_selection:Label
var graph_line_scroll:ScrollContainer
var subtitle_stack:VBoxContainer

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
 subtitle_panel.offset_left=-280.;subtitle_panel.offset_right=200.
 subtitle_panel.offset_top=-132.;subtitle_panel.offset_bottom=-82.
 var stack:=VBoxContainer.new();subtitle_stack=stack
 stack.mouse_filter=Control.MOUSE_FILTER_IGNORE
 stack.add_theme_constant_override("separation",1)
 subtitle_panel.add_child(stack)
 subtitle_caller=_label("Caller",HEAVY,12,GOLD)
 subtitle_caller.text="НАЧАЛЬСТВО  ·  ТЕЛЕФОН";stack.add_child(subtitle_caller)
 subtitle_text=_label("CampaignSubtitleText",TEXT,16,PAPER)
 subtitle_text.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
 stack.add_child(subtitle_text)
 graph_selection=_label("SelectedReply",TEXT,14,GOLD);graph_selection.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART;stack.add_child(graph_selection);stack.move_child(graph_selection,1);graph_selection.hide()
 graph_line_scroll=ScrollContainer.new();graph_line_scroll.name="DialogueLineScroll"
 graph_line_scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
 graph_line_scroll.vertical_scroll_mode=ScrollContainer.SCROLL_MODE_AUTO
 graph_line_scroll.size_flags_horizontal=Control.SIZE_EXPAND_FILL
 stack.add_child(graph_line_scroll);graph_line_scroll.hide()
 graph_choices=DialogueChoices.new();stack.add_child(graph_choices)
 subtitle_panel.grow_vertical=Control.GROW_DIRECTION_BEGIN
 _fit_subtitle_panel()
 resized.connect(_fit_subtitle_panel)
 subtitle_panel.hide()

func _fit_subtitle_panel()->void:
 if not is_instance_valid(subtitle_panel) or size.x<=0.:return
 # Keep the entire dialogue card out of the physical action cluster, even
 # at 16:9 where the old centered 548px panel overlapped the flashlight.
 var right_cap:=size.x-8.
 if is_instance_valid(watch):
  var controls:Array=[watch.get("flashlight_button"),watch.get("dogs_button")]
  var salt:Variant=watch.get("salt")
  if is_instance_valid(salt):controls.append(salt.get("toggle"))
  for item:Variant in controls:
   if is_instance_valid(item) and item is Control and item.is_visible_in_tree():
    right_cap=minf(right_cap,item.get_global_rect().position.x-get_global_rect().position.x-10.)
 var width:=minf(480.,maxf(240.,right_cap-8.))
 var left:=maxf(8.,minf((size.x-width)*.5,right_cap-width))
 subtitle_panel.offset_left=left-size.x*.5
 subtitle_panel.offset_right=left+width-size.x*.5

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
 phone_speaker=""
 var props:Variant=_props()
 if not is_instance_valid(props):return
 props.animate_action("phone" if dial else "phone_answer")
 receiver_raised=true;watch.set_meta("campaign_phone_busy",true)
 # On a report, wait for the real dial click as well as receiver pickup.
 voice_delay=.92 if dial else .39

func _phone_reachable()->bool:
 return is_instance_valid(host) and host.has_method("campaign_phone_subtitle_allowed") and bool(host.call("campaign_phone_subtitle_allowed"))

func _story_read_time(words:String)->float:
 return maxf(2.6,float(words.length())*.046)

func _finish_story(commit:bool=true)->void:
 var id:=story_id
 story_id="";story_stage="";story_reply="";story_time=0.;graph_remote_end=false
 if is_instance_valid(watch):watch.remove_meta("campaign_phone_graph_live")
 graph_active=false;graph_identity="";graph_line_node="";graph_line_serial=-1
 if is_instance_valid(graph_selection):graph_selection.hide();graph_selection.text=""
 if is_instance_valid(graph_line_scroll) and subtitle_text.get_parent()==graph_line_scroll:
  subtitle_text.reparent(subtitle_stack);subtitle_stack.move_child(subtitle_text,2);graph_line_scroll.hide()
 if is_instance_valid(graph_choices):graph_choices.clear_choices()
 if not id.is_empty():story_hand=id
 code_subtitle=false;subtitle_time=0.;subtitle_text.text=""
 subtitle_panel.hide()
 _end_call()
 if commit and not id.is_empty() and is_instance_valid(host) and host.has_method("campaign_story_finish"):
  host.call("campaign_story_finish")

func _start_story(call:Dictionary,resume:=false)->void:
 # Only a live physical pickup has the 'story' pending token. Consumed
 # saved/answered conversations never raise the receiver a second time.
 var id:=str(call.get("id",""))
 if id.is_empty():return
 story_hand=id
 story_id=id
 var view:=Director.dialogue_view(call)
 var has_graph:=not view.is_empty()
 if not _phone_reachable():
  _finish_story(not has_graph);return
 _start_call(false)
 if resume:voice_delay=-1.
 if not receiver_raised:
  _finish_story(not has_graph);return
 if has_graph:
  graph_active=true;graph_identity="";story_stage="graph";watch.set_meta("campaign_phone_graph_live",true)
  _graph_update(view,resume)
  return
 story_stage="caller";story_reply=str(call.get("answer","")).strip_edges()
 code_subtitle=false
 subtitle_caller.text="ВХОДЯЩИЙ ЗВОНОК  ·  ТЕЛЕФОН"
 var who:=str(call.get("caller","")).strip_edges()
 if who.is_empty():who="Неизвестный"
 phone_speaker=who
 var words:=str(call.get("text","")).strip_edges()
 subtitle_text.text=who+": "+words
 # At least one complete recorded line and human-readable text, including
 # the pickup animation. The optional player's reply is text, never a new
 # button, fabricated voice clip, or second caller audio playback.
 story_time=maxf(5.2,_story_read_time(subtitle_text.text))+.39
 subtitle_time=story_time

func _story_step(dt:float)->void:
 if story_id.is_empty():return
 if not _phone_reachable():
  _finish_story(not graph_active);return
 if graph_active:
  # The director owns a remote-party hangup, even while the phone is parked.
  # This view only follows the persisted state and never advances it itself.
  subtitle_time=1.
  return
 story_time=maxf(0.,story_time-dt)
 if story_time>0. or voice_delay>=0. or speech_time>0.:return
 if story_stage=="caller" and not story_reply.is_empty():
  story_stage="reply"
  subtitle_text.text="Вы: "+story_reply
  story_time=_story_read_time(subtitle_text.text)
  subtitle_time=story_time
 else:_finish_story()

func _graph_select(event_id:String,node_id:String,choice_id:String)->bool:
 if not graph_active or event_id!=story_id or not _phone_reachable():return false
 var action:="campaign_story_next" if choice_id.is_empty() else "campaign_story_choose"
 if not host.has_method(action):return false
 var accepted:bool=bool(host.call(action,event_id,node_id)) if choice_id.is_empty() else bool(host.call(action,event_id,node_id,choice_id))
 if accepted:
  status_age=0.
 return accepted

func _graph_update(view:Dictionary,resume:=false)->void:
 if view.is_empty():return
 if bool(view.get("finished",false)):
  _finish_story();return
 var identity:=str(view.get("node",""))+":"+str(view.get("serial",0))
 if identity==graph_identity:return
 var first:=graph_identity.is_empty()
 graph_identity=identity
 subtitle_caller.text="ВХОДЯЩИЙ ЗВОНОК  ·  ТЕЛЕФОН"
 var who:=str(view.get("speaker","")).strip_edges()
 phone_speaker=who
 var line:=str(view.get("text","")).strip_edges()
 subtitle_text.text=(who+": " if not who.is_empty() else "")+line
 if subtitle_text.get_parent()!=graph_line_scroll:
  subtitle_text.reparent(graph_line_scroll);subtitle_text.size_flags_horizontal=Control.SIZE_EXPAND_FILL
 graph_line_scroll.custom_minimum_size.y=clampf(float(ceili(float(subtitle_text.text.length())/58.))*21.,26.,120.)
 graph_line_scroll.scroll_vertical=0;graph_line_scroll.show()
 var selected:=str(view.get("selected_text","")).strip_edges()
 graph_selection.text="Вы: "+selected
 graph_selection.visible=not selected.is_empty()
 code_subtitle=false
 # Every newly chosen line uses the shared recorded mumble once. Restoring
 # or re-opening a parked conversation never replays the accepted node.
 # Claim only when the actual recorded voice starts. Save/leave between
 # accepting a choice and the audio callback must not consume unheard audio.
 graph_line_node=str(view.get("node",""));graph_line_serial=int(view.get("serial",0))
 var unheard:=not bool(view.get("presented",false))
 if not first:
  var sound:Variant=_sound()
  if is_instance_valid(sound) and is_instance_valid(sound.get("checkout_voice")):sound.get("checkout_voice").stop()
  speech_time=0.;voice_delay=.08 if unheard else -1.
 elif resume:voice_delay=.39 if unheard else -1.
 elif not unheard:voice_delay=-1.
 graph_remote_end=str(view.get("end",""))=="remote"
 story_time=0.
 subtitle_time=1.
 if graph_remote_end:graph_choices.clear_choices()
 else:graph_choices.configure(view,_graph_select)

func _story_ringing(state:Dictionary)->bool:
 if receiver_raised or watch.has_meta("campaign_phone_busy"):return false
 var supply:Variant=watch.get("supply")
 # Orders already use this actual handset. Defer the bell until it is
 # down again, but never consume the pending director event.
 if is_instance_valid(supply) and supply.open_now() and str(supply.get("mode"))=="phone":return false
 var head:Variant=watch.get("head_look")
 return is_instance_valid(head) and head.has_method("_campaign_story_ringing") and bool(head.call("_campaign_story_ringing",state))

func _process(dt:float)->void:
 if not is_instance_valid(host) or not is_instance_valid(watch):hide();return
 if not host.has_method("campaign_status"):hide();return
 if watch.has_meta("guard_warming") or not watch.is_visible_in_tree():hide();return
 show()
 # A combination belongs to a physical phone conversation, never to the safe.
 # Clear the text (not just visibility) before the next rendered frame on exit.
 # If the player turns away before the next HUD tick, the pending answer
 # has not raised its receiver or set code_subtitle yet. Release the busy
 # latch too; otherwise the phone can stay occupied until checkout.
 var pending_code:=str(watch.get_meta("campaign_phone_pending","")) in ["answer","repeat"]
 if (code_subtitle or pending_code) and not bool(host.call("campaign_phone_subtitle_allowed")):
  code_subtitle=false;subtitle_time=0.;subtitle_text.text="";subtitle_panel.hide()
  _end_call()
 if not story_id.is_empty() and not _phone_reachable():_finish_story(not graph_active)
 # Timers use the same paused scene tree as the watch, not wall time.
 subtitle_time=maxf(0.,subtitle_time-dt)
 if voice_delay>=0.:
  voice_delay-=dt
  if voice_delay<=0.:
   voice_delay=-1.
   var may_play:=true
   if graph_active:
    may_play=host.has_method("campaign_story_claim_line") and bool(host.call("campaign_story_claim_line",story_id,graph_line_node,graph_line_serial))
   if may_play:
    var sound:Variant=_sound()
    var length:=.45
    if is_instance_valid(sound) and sound.has_method("checkout_answer"):length=maxf(.45,float(sound.checkout_answer(phone_speaker,maxi(0,graph_line_serial))))
    speech_time=maxf(1.0,length+.12)
    subtitle_time=maxf(subtitle_time,speech_time+.8)

 elif speech_time>0.:
  speech_time=maxf(0.,speech_time-dt)
  if speech_time<=0. and story_id.is_empty():_end_call()
 _story_step(dt)
 if ringing:ring_wait-=dt
 status_age-=dt
 if status_age>.0:return
 status_age=.075
 var state:Dictionary=host.call("campaign_status")
 var phase:=str(state.get("phase","awaiting"))
 var active:=bool(state.get("active",false))
 var assignment_ring:=active and phase=="ringing" and not receiver_raised
 var story_ring:=active and _story_ringing(state)
 var should_ring:=assignment_ring or story_ring
 if should_ring and not ringing:
  ringing=true;ring_wait=0.
 if should_ring and ring_wait<=0.:
  ring_wait=5.
  var sound:Variant=_sound()
  if is_instance_valid(sound) and sound.has_method("checkout_ring"):sound.checkout_ring()
 if not should_ring:_stop_ring()
 if not active:
  if not story_id.is_empty():_finish_story(not graph_active)
  else:_end_call()
  subtitle_time=0.
 objective.visible=active and phase!="awaiting"
 progress_line.visible=objective.visible
 if objective.visible:
  var done:=bool(state.get("due_report",false))
  var mission_passed:=bool(state.get("mission_passed",false))
  var first:="ЗВОНОК  ·  НАЧАЛЬСТВО" if assignment_ring else "ДЕНЬ %d  ·  %s  %d/%d"%[int(state.get("day",1)),str(state.get("activity","Задание")),int(state.get("wins",0)),int(state.get("required",1))]
  var second:="Снимите трубку в сторожке" if assignment_ring else ("Отзвонитесь начальству" if done else ("Отчёт принят" if mission_passed else ("Комплект в сейфе." if bool(state.get("loan_waiting",false)) else "")))
  if story_ring:second="Входящий звонок · снимите трубку"
  var tint:=GOLD if should_ring or done else (GREEN if mission_passed else PAPER)
  if objective.text!=first:objective.text=first
  if progress_line.text!=second:progress_line.text=second
  progress_line.visible=not second.is_empty()
  objective.add_theme_color_override("font_color",tint)
 var call:Variant=state.get("story_call",{})
 if active and call is Dictionary and str(call.get("status",""))=="answered":
  var id:=str(call.get("id",""))
  var view:=Director.dialogue_view(call)
  if graph_active and story_id==id:_graph_update(view)
  elif story_id.is_empty() and not id.is_empty():
   var pending:=str(watch.get_meta("campaign_phone_pending",""))
   if bool(view.get("finished",false)):
    if host.has_method("campaign_story_finish"):host.call("campaign_story_finish")
   elif pending in ["story","story_resume"]:_start_story(call,pending=="story_resume")
   elif view.is_empty() and story_hand!=id:
    # A legacy fixed call consumes on reload; an answered graph parks
    # with its exact cursor and requires a physical phone pickup.
    story_hand=id
    if host.has_method("campaign_story_finish"):host.call("campaign_story_finish")
 if graph_active and (not call is Dictionary or str(call.get("id",""))!=story_id or str(call.get("status",""))!="answered"):_finish_story(false)
 var call_id:=str(state.get("subtitle_id",""))
 if active and story_id.is_empty() and not call_id.is_empty() and call_id!=subtitle_hand:
  subtitle_hand=call_id
  var words:=str(state.get("subtitle",""))
  if not words.is_empty():
   code_subtitle=bool(state.get("code_subtitle",false))
   subtitle_caller.text="НАЧАЛЬСТВО  ·  ТЕЛЕФОН"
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
 _fit_subtitle_panel()
 subtitle_panel.visible=active and (graph_active or subtitle_time>0.) and (not code_subtitle or bool(host.call("campaign_phone_subtitle_allowed")))
 if subtitle_panel.visible:subtitle_panel.modulate.a=1. if graph_active else clampf(subtitle_time/.35,0.,1.)

func _exit_tree()->void:
 _stop_ring()
 # Save captures the director's answered state before this visual node is
 # destroyed. Do not mutate the queue during disposal; reload handles it.
 if not story_id.is_empty():_finish_story(false)
 else:_end_call()
