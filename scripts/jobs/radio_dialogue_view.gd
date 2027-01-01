extends PanelContainer
## Small, non-modal radio response beside the genuine dispatch caption. It
## holds no dialogue state and does not capture world motion outside buttons.
const DialogueChoices=preload("res://scripts/systems/dialogue_choices.gd")
var choices:DialogueChoices
var identity:=""
var _end:Callable
var _event_id:=""
var end_button:Button

func _ready()->void:
 name="RadioDialogueReply"
 mouse_filter=Control.MOUSE_FILTER_IGNORE
 custom_minimum_size.x=336.
 var style:=StyleBoxFlat.new()
 style.bg_color=Color("#172422e6")
 style.set_corner_radius_all(5);style.set_border_width_all(1)
 style.border_color=Color("#9a936377")
 style.content_margin_left=6.;style.content_margin_right=6.
 style.content_margin_top=6.;style.content_margin_bottom=6.
 add_theme_stylebox_override("panel",style)
 choices=DialogueChoices.new()
 choices.size_flags_horizontal=Control.SIZE_EXPAND_FILL
 if "max_height" in choices:choices.set("max_height",170.)
 var stack:=VBoxContainer.new();stack.mouse_filter=Control.MOUSE_FILTER_IGNORE;stack.add_theme_constant_override("separation",3);add_child(stack);stack.add_child(choices)
 end_button=Button.new();end_button.name="EndRadioDialogue";end_button.text="Завершить связь";end_button.custom_minimum_size.y=34.;end_button.focus_mode=Control.FOCUS_NONE
 DialogueChoices.style_button(end_button,14)
 end_button.pressed.connect(func():
  if _end.is_valid() and not _event_id.is_empty():_end.call(_event_id))
 stack.add_child(end_button)
 z_index=4
 hide()

func present(view:Dictionary,callback:Callable,end_callback:=Callable())->void:
 if not is_instance_valid(choices):return
 if view.get("choices",[]).is_empty() or bool(view.get("finished",false)):
  dismiss();return
 var next_identity:="%s/%s/%s"%[view.event_id,view.node,view.serial]
 choices.configure(view,callback);_end=end_callback;_event_id=str(view.event_id)
 end_button.visible=end_callback.is_valid()
 visible=choices.visible
 if visible and identity!=next_identity:
  identity=next_identity
  _resize_choices.call_deferred()
func _resize_choices()->void:
 if not visible:return
 size.y=0.

func dismiss()->void:
 if is_instance_valid(choices):choices.clear_choices()
 identity="";_event_id="";_end=Callable()
 hide()

func _notification(what:int)->void:
 if what in [NOTIFICATION_PAUSED,NOTIFICATION_APPLICATION_FOCUS_OUT,NOTIFICATION_APPLICATION_PAUSED,NOTIFICATION_WM_WINDOW_FOCUS_OUT]:
  dismiss()
