extends Control
const AtomicVariant=preload("res://scripts/systems/atomic_variant_file.gd")
const SceneResolution=preload("res://scripts/systems/scene_resolution.gd")
const FullFrame=preload("res://scripts/systems/full_frame.gd")
const Tabletop=preload("res://scripts/systems/tabletop_interaction.gd")
const VictoryAccent=preload("res://scripts/nightshift/victory_accent.gd")
signal closed
const S=preload("res://scripts/backgammon/session.gd")
const R=preload("res://scripts/backgammon/rules.gd")
const Stage=preload("res://scripts/backgammon/stage.gd")
const FONT=preload("res://assets/ui/front_menu/menu-bold.ttf")
const KNOCK_A=preload("res://assets/audio/jobs/guard/raccoon/pressure/wood_knock_a.ogg")
const KNOCK_B=preload("res://assets/audio/jobs/guard/raccoon/pressure/wood_knock_b.ogg")
const SAVE="user://nightshift-backgammon-v1.dat"
var owner_game
var session=S.new()
var stage:Node3D
var sub:SubViewport
var surface:TextureRect
var status:Label
var score:Label
var die_display:Label
var die_choices:HBoxContainer
var roll_button:Button
var new_button:Button
var help_panel:PanelContainer
var audio:AudioStreamPlayer
var selected:=-1
var chosen_die:=0
var legal:Array=[]
var delay:=0.0
var save_enabled:=true
var save_path:=SAVE
var animation_serial:=0
var tabletop:=Tabletop.new()
var touch_last:=-10000
var focus_present:=true
var layout:HBoxContainer
var pending_new:=false
var active:=false

func setup(owner,_start:Vector2)->void:
 owner_game=owner
 if is_instance_valid(owner) and "saving_allowed" in owner:save_enabled=owner.saving_allowed
 if is_instance_valid(owner) and owner.has_method("backgammon_save_path"):save_path=owner.backgammon_save_path()

func _label(text:String,sz:int)->Label:
 var l:=Label.new();l.text=text;l.add_theme_font_override("font",FONT);l.add_theme_font_size_override("font_size",sz)
 l.add_theme_color_override("font_color",Color("#f0e3c9"));l.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
 return l
func _style(bg:Color,border:Color)->StyleBoxFlat:
 var f:=StyleBoxFlat.new();f.bg_color=bg;f.border_color=border;f.set_border_width_all(1);f.set_corner_radius_all(7)
 f.content_margin_left=7;f.content_margin_right=7;f.content_margin_top=5;f.content_margin_bottom=5;return f
func _button(text:String,handler:Callable)->Button:
 var b:=Button.new();b.text=text;b.custom_minimum_size=Vector2(70,46);b.size_flags_horizontal=Control.SIZE_EXPAND_FILL;b.add_theme_font_override("font",FONT);b.add_theme_font_size_override("font_size",16)
 b.add_theme_color_override("font_color",Color("#ffe6bd"));b.add_theme_stylebox_override("normal",_style(Color("#33433d"),Color("#7e9073")))
 b.add_theme_stylebox_override("hover",_style(Color("#4b6251"),Color("#c1bc87")));b.add_theme_stylebox_override("pressed",_style(Color("#59684e"),Color("#d1c48b")))
 b.add_theme_stylebox_override("disabled",_style(Color("#29332f"),Color("#46524d")));b.pressed.connect(handler)
 return b
func _ready()->void:
 set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT);mouse_filter=Control.MOUSE_FILTER_STOP
 var seed_num:=int(Time.get_unix_time_from_system()) ^ randi()
 session.reset(seed_num);_restore()
 var backdrop:=ColorRect.new();backdrop.color=Color("#172422");backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT);backdrop.mouse_filter=Control.MOUSE_FILTER_IGNORE;add_child(backdrop)
 layout=HBoxContainer.new();layout.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT);layout.add_theme_constant_override("separation",0);add_child(layout)
 surface=TextureRect.new();surface.expand_mode=TextureRect.EXPAND_IGNORE_SIZE;surface.stretch_mode=TextureRect.STRETCH_SCALE;surface.size_flags_horizontal=Control.SIZE_EXPAND_FILL;surface.mouse_filter=Control.MOUSE_FILTER_STOP;layout.add_child(surface)
 sub=SubViewport.new();sub.own_world_3d=true;sub.render_target_update_mode=SubViewport.UPDATE_ALWAYS;sub.msaa_3d=Viewport.MSAA_2X;add_child(sub)
 stage=Stage.new();sub.add_child(stage);stage.build();surface.texture=sub.get_texture()
 tabletop.configure_projection(func():return surface.size,func():return sub.size)
 surface.gui_input.connect(_board_input);sub.size_changed.connect(_resize_surface)
 SceneResolution.watch(surface,sub,false,Viewport.MSAA_2X)
 var side:=PanelContainer.new();side.custom_minimum_size=Vector2(214,0);side.add_theme_stylebox_override("panel",_style(Color("#202e2a"),Color("#5a6858")));layout.add_child(side)
 var panel_column:=VBoxContainer.new();panel_column.add_theme_constant_override("separation",7);side.add_child(panel_column)
 # Keep the existing touch sizes at short phone aspect ratios. The actions
 # may scroll, but leaving the physical table must always remain available.
 var scroll:=ScrollContainer.new();scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED;scroll.size_flags_vertical=Control.SIZE_EXPAND_FILL;panel_column.add_child(scroll)
 var column:=VBoxContainer.new();column.add_theme_constant_override("separation",7);column.size_flags_horizontal=Control.SIZE_EXPAND_FILL;scroll.add_child(column)
 var title:=_label("КОРОТКИЕ НАРДЫ",21);column.add_child(title)
 status=_label("",16);status.custom_minimum_size.y=54;column.add_child(status)
 score=_label("",15);column.add_child(score)
 die_display=_label("",17);column.add_child(die_display)
 die_choices=HBoxContainer.new();column.add_child(die_choices)
 roll_button=_button("Бросить кости",_roll);column.add_child(roll_button)
 column.add_child(_button("Снять шашку",func():_tap_point(R.OFF)))
 var tip:=_label("Коснитесь своей шашки, затем подсвеченной цели.",13);column.add_child(tip)
 column.add_child(_button("Правила",_show_help))
 new_button=_button("Новая партия",_new_game);column.add_child(new_button)
 panel_column.add_child(_button("В меню",_close))
 FullFrame.mount_ui(self,[layout],false)
 audio=AudioStreamPlayer.new();audio.volume_db=-18.0;add_child(audio)
 active=true
 _refresh();_resize_surface.call_deferred()

func _resize_surface()->void:
 if not is_instance_valid(stage) or not is_instance_valid(sub):return
 # Shared native/adaptive renderer owns viewport pixels; camera only fits
 # the actual rendered aspect after its size changes.
 stage.fit(Vector2(sub.size))
func _board_input(event:InputEvent)->void:
 if not active or not focus_present:
  tabletop.cancel();return
 if event is InputEventScreenTouch and event.pressed:touch_last=Time.get_ticks_msec()
 if event is InputEventMouseButton and event.pressed and Time.get_ticks_msec()-touch_last<300:return
 tabletop.route(event,func(px:Vector2)->bool:
  if surface.size.x>0. and surface.size.y>0.:_tap_point(stage.pick_at(px))
  return true,
  func(_px:Vector2,_delta:Vector2)->bool:return true,
  func(_px:Vector2,_delta:Vector2,_duration:int,_claimed:bool):pass,
  func():pass,false)
 if event is InputEventScreenTouch or event is InputEventScreenDrag or (event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT and event.device!=InputEvent.DEVICE_ID_EMULATION):surface.accept_event()

func set_focused(value:bool)->void:
 focus_present=value
 if not value:tabletop.cancel()

func _tap_point(idx:int)->void:
 if not active or session.victor!=0 or session.player!=R.HUMAN or delay>0 or legal.is_empty():return
 if idx<0:selected=-1;chosen_die=0;_refresh();return
 var options:Array=[]
 if selected>=0:
  for m in legal:
   if m[0]==selected and m[1]==idx and (chosen_die==0 or m[2]==chosen_die):options.append(m)
  if not options.is_empty():
   if options.size()>1 and chosen_die==0:
    status.text="Выберите кость для этого снятия.";return
   _move(options[0]);return
 for m in legal:
  if m[0]==idx:
   selected=idx;chosen_die=0;_refresh();return
 selected=-1;chosen_die=0;_refresh()

func _roll()->void:
 if not active or delay>0.0 or session.victor!=0 or not session.rolled.is_empty():return
 session.roll();selected=-1;chosen_die=0;delay=.42
 _refresh();_save()
 for i in 2:
  var die:Node3D=stage.die_nodes[i]
  var final:Vector3=die.rotation
  die.rotation=final+Vector3(TAU,TAU if i==0 else -TAU,0)
  var tween:=create_tween();tween.tween_property(die,"rotation",final,.36).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
 _sound(false)
func _move(m:Array)->void:
 if not session.play(m):return
 selected=-1;chosen_die=0;delay=.31
 _refresh(m[0],m[1]);_sound(true);_save()
 if session.victor==R.HUMAN:VictoryAccent.show_for(self,"НАРДЫ · %d ОЧК."%session.result_points)

func _process(dt:float)->void:
 if not active or not is_instance_valid(status) or session.victor!=0:return
 if is_instance_valid(help_panel) and help_panel.visible:return
 if delay>0:
  delay=maxf(0,delay-dt)
  if delay>0:return
  _refresh()
 if not session.rolled.is_empty() and legal.is_empty():
  session.end_turn();selected=-1;chosen_die=0;delay=.5;_save();_refresh();return
 if session.player==R.CPU and not session.opening:
  if session.rolled.is_empty():_roll()
  elif not legal.is_empty():
   var m:=R.choose(session.state,R.CPU,session.dice)
   if not m.is_empty():_move(m)

func _refresh(source:=-1,dest:=-1)->void:
 legal=R.legal(session.state,session.player,session.dice) if session.victor==0 else []
 var player_label:="Ваш ход" if session.player==1 else "Ход соперника"
 if session.opening:status.text="Первый бросок: большая кость определяет игрока."
 elif session.victor!=0:
  var verdict:="Победа!" if session.victor==1 else "Соперник победил."
  var kind:="Обычная" if session.result_points==1 else ("Марс" if session.result_points==2 else "Кокс")
  status.text="%s %s · %d очк."%[verdict,kind,session.result_points]
 elif session.rolled.is_empty():status.text=player_label+" · бросьте кости." if session.player==1 else player_label+" · бросает…"
 elif legal.is_empty():status.text=player_label+" · нет ходов."
 else:status.text=player_label+" · выберите шашку." if selected<0 else player_label+" · выберите цель."
 score.text="Снято: вы %d / 15 · ИИ %d / 15\nБар: вы %d · ИИ %d\nПипсы: %d / %d"%[session.state.off[0],session.state.off[1],session.state.bar[0],session.state.bar[1],R.pip(session.state,1),R.pip(session.state,-1)]
 die_display.text="Кости: "+(" — " if session.rolled.is_empty() else str(session.rolled[0])+" / "+str(session.rolled[1]))+"\nОсталось: "+str(session.dice)
 for child in die_choices.get_children():
  die_choices.remove_child(child);child.queue_free()
 var unique:Array=[]
 for d in session.dice:
  if not unique.has(d):unique.append(d)
 if session.player==1 and selected>=0:
  for d in unique:
   var val:int=d
   var b:=_button(str(val)+(" •" if chosen_die==val else ""),func():chosen_die=val if chosen_die!=val else 0;_refresh())
   b.custom_minimum_size.x=54;die_choices.add_child(b)
 roll_button.disabled=session.victor!=0 or delay>0 or not session.rolled.is_empty() or (session.player!=1 and not session.opening)
 var display:Array=[]
 if session.player==1:
  for m in legal:
   if chosen_die==0 or chosen_die==m[2]:display.append(m)
 # Don't reset the checker animation while it is in-flight (select/refresh occur after delay).
 stage.sync(session.state,session.rolled,display,selected,source,dest,session.player)

func _sound(move:bool)->void:
 if is_instance_valid(owner_game) and "sound" in owner_game and is_instance_valid(owner_game.sound) and owner_game.sound.muted:return
 audio.stream=KNOCK_A if move else KNOCK_B;audio.play()
func _new_game()->void:
 if session.victor==0 and not pending_new:
  pending_new=true;new_button.text="Сбросить? Ещё раз";return
 pending_new=false;new_button.text="Новая партия";session.reset(int(Time.get_unix_time_from_system()) ^ randi());selected=-1;chosen_die=0;delay=0;_refresh();_save()
func _show_help()->void:
 if is_instance_valid(help_panel):help_panel.queue_free();help_panel=null;return
 help_panel=PanelContainer.new();help_panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER);help_panel.position=Vector2(size.x*.12,size.y*.10);help_panel.size=Vector2(size.x*.76,size.y*.8);help_panel.add_theme_stylebox_override("panel",_style(Color("#202e2a"),Color("#b09e72")));add_child(help_panel)
 var col:=VBoxContainer.new();col.add_theme_constant_override("separation",8);help_panel.add_child(col)
 col.add_child(_label("Правила коротких нард",23))
 var scroll:=ScrollContainer.new();scroll.size_flags_vertical=Control.SIZE_EXPAND_FILL;col.add_child(scroll)
 var explain:=_label("15 светлых шашек идут к нижнему правому дому, противник идёт в обратном направлении. На первом броске большая кость начинает; повтор при равенстве. Каждая кость — отдельный ход; дубль даёт четыре хода. Нельзя ставить шашку на пункт с двумя и более чужими. Одинокая чужая шашка бьётся: она на баре. Бар надо разыграть первым. Используйте обе кости, если возможно, и большую, если доступен лишь один из двух ходов. Снимать можно, только когда все ваши шашки в доме. Большая кость может снять шашку с самого дальнего занятого пункта, если нет шашек дальше. Нажмите шашку, затем подсвеченную цель или «Снять шашку»; при неоднозначности выберите кость. Побеждает тот, кто снял все 15. Если проигравший не снял ничего — марс (2 очка), а если ещё на баре или в доме победителя — кокс (3). Обычная победа — 1. Игра без ставок и куба удвоения. Партия сохраняется при выходе.",17)
 explain.custom_minimum_size.x=maxf(220,size.x*.70);explain.size_flags_horizontal=Control.SIZE_EXPAND_FILL;scroll.add_child(explain)
 col.add_child(_button("Продолжить",_show_help))
func _save()->void:
 if not save_enabled:return
 AtomicVariant.write(save_path,session.data(),save_path+".tmp")
func _restore()->void:
 if not save_enabled:return
 session.restore(AtomicVariant.read(save_path))
func _notification(what:int)->void:
 if what in [NOTIFICATION_APPLICATION_PAUSED,NOTIFICATION_WM_WINDOW_FOCUS_OUT]:tabletop.cancel()
 if what==NOTIFICATION_APPLICATION_PAUSED and active:_save()
func _exit_tree()->void:
 if is_instance_valid(audio):audio.stop();audio.stream=null
func _close()->void:
 tabletop.cancel()
 if not active:return
 active=false;_save()
 if is_instance_valid(audio):audio.stop();audio.stream=null
 closed.emit()
func _unhandled_key_input(event:InputEvent)->void:
 if event.is_action_pressed("ui_cancel"):
  if is_instance_valid(help_panel):_show_help()
  else:_close()
  get_viewport().set_input_as_handled()

# Common public leisure-room lifecycle used by the standalone title host.
func cancel()->void:
 tabletop.cancel();_close()
