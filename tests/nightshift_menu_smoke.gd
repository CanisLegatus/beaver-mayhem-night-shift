extends SceneTree

var checks:=0
var failures:=0
func check(ok:bool, message:String) -> void:
 checks+=1
 if not ok: failures+=1;printerr("FAIL: ",message)

func _initialize() -> void:
 run.call_deferred()

func run() -> void:
 var menu=load("res://scenes/nightshift/front_menu.tscn").instantiate()
 menu.configure(false)
 root.add_child(menu)
 await process_frame
 await process_frame
 var nodes=menu.get_node("MenuColumn")
 check(nodes.get_node("Continue").disabled,"continue without saved shift")
 var events: Array[String]=[]
 menu.start_requested.connect(func():events.append("start"))
 menu.continue_requested.connect(func():events.append("continue"))
 nodes.get_node("NewShift").pressed.emit()
 check(events==["start"],"start action")
 check(nodes.get_node("NewShift").disabled,"disable repeated start")
 menu.set_busy(false)
 menu.configure(true,"Сохранённая смена 22:30")
 check(not nodes.get_node("Continue").disabled,"continue enabled")
 nodes.get_node("Continue").pressed.emit()
 check(events==["start","continue"],"continue action")
 menu.set_busy(false)
 nodes.get_node("NewShift").pressed.emit()
 check(events.size()==2,"no replacing active saved shift")
 check(not nodes.get_node("NewShift").disabled,"restart available only through explicit confirmation")
 check(menu.has_node("Details") and is_instance_valid(menu.find_child("ConfirmNewShift",true,false)),"real destructive restart confirmation shown")
 menu.find_child("Back",true,false).pressed.emit()
 check(not menu.has_node("Details") and events==["start","continue"] and not nodes.get_node("Continue").disabled,"cancel preserves saved shift and does not emit start")
 nodes.get_node("NewShift").pressed.emit()
 menu.find_child("ConfirmNewShift",true,false).pressed.emit()
 check(events==["start","continue","start"] and not menu.has_node("Details") and nodes.get_node("NewShift").disabled,"only confirmed restart emits new shift and prevents duplicate")
 menu.set_busy(false)
 nodes.find_child("Settings",true,false).pressed.emit()
 check(menu.has_node("Details"),"settings opens")
 var found:=menu.find_child("master_volume",true,false) as HSlider
 check(found!=null,"real volume slider")
 var changed: Array = []
 menu.settings_changed.connect(func(p):changed.append(p))
 var new_volume:=0.6 if is_equal_approx(found.value,0.4) else 0.4
 found.value=new_volume
 check(changed.size()==1 and is_equal_approx(changed[0].master_volume,new_volume),"volume signal")
 var low:=menu.find_child("LowQuality",true,false) as CheckButton
 check(low!=null,"graphics setting control")
 var initial=low.button_pressed
 low.button_pressed=not initial
 check(menu.get_settings().low_quality==not initial,"graphics setting changes actual prefs")
 menu.get_node("Details").get_child(0).get_node("Back").pressed.emit()
 check(not menu.has_node("Details"),"settings exits")
 menu.game_requested.connect(func(id):events.append(id))
 nodes.find_child("Games",true,false).pressed.emit()
 check(menu.has_node("Details"),"game catalog opens")
 menu.find_child("Game_chess",true,false).pressed.emit()
 check(events==["start","continue","start","chess"],"direct game id action")
 check(nodes.find_child("Games",true,false).disabled,"games disabled during scene transition")
 menu.set_busy(false)
 var loading=load("res://scenes/nightshift/loading_screen.tscn").instantiate()
 loading.begin(0,"Ожидание плана")
 root.add_child(loading)
 await process_frame
 check(not loading.get_node("RealProgressBar").visible,"no artificial percent before plan")
 loading.begin(9,"Подготовка ресурсов")
 loading.set_progress(4,9,"Загрузка материалов")
 check(loading.get_node("RealProgressBar").value==4,"actual pass count")
 check(loading.get_node("RealProgressPercent").text=="44%","percent floor")
 loading.set_progress(2,9)
 check(loading.completed==4,"monotonic progress")
 loading.advance("Проверка сцен")
 check(loading.completed==5,"advance increments one actual pass")
 loading.set_progress(99,9)
 check(loading.completed==9,"clamp at total")
 check(loading.get_node("RealProgressPercent").text=="100%","100 only on all passes")
 loading.set_error("Нет файлов")
 check(not loading.get_node("RealProgressBar").visible and loading.get_node("ErrorBack").visible,"error returns to menu")
 loading.queue_free()
 menu.queue_free()
 await process_frame
 print("NIGHTSHIFT_MENU ",checks-failures,"/",checks)
 quit(0 if failures==0 else 1)
