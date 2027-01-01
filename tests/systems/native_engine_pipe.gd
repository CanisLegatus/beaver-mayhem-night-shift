extends SceneTree
## Actual Linux subprocess pipes with deterministic fixture protocols. No native
## engine/weights are bundled by this test; the existing native suites exercise
## actual engines when those binaries are available.
const Pipe = preload("res://scripts/systems/native_engine_pipe.gd")
const Chess = preload("res://scripts/chess/stockfish.gd")
const Go = preload("res://scripts/go/katago.gd")
const Strategy = preload("res://scripts/intellectual/strategy/native_engine.gd")
const Host = preload("res://scripts/intellectual/shared/host.gd")
const Store = preload("res://scripts/intellectual/shared/store.gd")
const Provider = preload("res://scripts/intellectual/strategy/provider.gd")
var checks := 0
var failures := 0
var fixture := ""
var tmp := ""
var seen: Array = []
var error := ""

func _initialize() -> void:
 _run.call_deferred()

func _run() -> void:
 if not OS.has_feature("linux"):
  print("Native pipe fixture is Linux-only; skip")
  quit()
  return
 fixture = ProjectSettings.globalize_path("res://tests/fixtures/native_engine_stub.py")
 tmp = OS.get_cache_dir().path_join("ns-native-pipe-" + str(OS.get_process_id()))
 DirAccess.make_dir_recursive_absolute(tmp)
 var pipe := Pipe.new()
 _check(pipe.launch(fixture), "launch genuine subprocess")
 var initial_revision := pipe.revision
 var child_pid := pipe.pid
 _check(pipe.alive() and child_pid > 0, "running child")
 _check(pipe.send("fragment"), "write command")
 await _wait(func():pipe.receive();return not pipe.pending.is_empty())
 _check(pipe.pending.get_string_from_ascii() == "part", "partial bytes retained")
 _check(pipe.take_lines().is_empty(), "partial line not released")
 _check(pipe.send("finish"), "request remainder of fragmented message")
 await _wait(func():pipe.receive();return pipe.pending.size() >= 14)
 _check(pipe.take_lines() == ["partial", "next"], "CRLF line framing")
 await _wait(func():
  var stderr := pipe.read_stderr()
  if not stderr.is_empty():seen.append(stderr.get_string_from_ascii())
  return not seen.is_empty())
 _check(seen.has("diagnostic"), "separate stderr")
 pipe.arm_timeout(25)
 await _wait(func():return pipe.expired())
 _check(pipe.expired(), "timeout")
 pipe.clear_timeout()
 _check(not pipe.expired(), "idle has no timeout")
 pipe.stop()
 _check(pipe.pid == -1 and pipe.pending.is_empty() and not pipe.alive() and not pipe.send("quit"), "stop closes and clears transport")
 _check(not DirAccess.dir_exists_absolute("/proc/"+str(child_pid)), "stop reaps real child")
 _check(pipe.launch(fixture) and pipe.revision != initial_revision, "restart revision")
 _check(pipe.send("die"), "request child death")
 await _wait(func():return not pipe.alive())
 _check(pipe.pid == -1, "poll reaps naturally exited child")
 pipe.stop()

 OS.set_environment("STOCKFISH_BIN", fixture)
 OS.set_environment("BEAVER_YANEURAOU_BIN", fixture)
 OS.set_environment("BEAVER_FAIRY_STOCKFISH_BIN", fixture)
 OS.set_environment("NS_ENGINE_TEST_MODE", "")
 var chess := Chess.new()
 root.add_child(chess)
 seen.clear();error=""
 chess.ready_for_play.connect(func(identity):seen.append(identity))
 chess.failed.connect(func(reason):error=reason)
 chess.position_received.connect(func(fen,legal,in_check):seen.append([fen,legal,in_check]))
 chess.best_move.connect(func(move):seen.append(move))
 chess.hint_move.connect(func(move):seen.append(["hint",move]))
 _check(chess.start(), "chess adapter starts through production API")
 await _wait(func():return not seen.is_empty() or not error.is_empty())
 _check(seen == ["Stockfish 19"] and chess.phase == Chess.Phase.IDLE, "UCI handshake")
 _check(not chess.request_best(["e2e4\nquit"]), "reject newline injection")
 seen.clear()
 _check(chess.request_position([]), "chess position request")
 await _wait(func():return not seen.is_empty())
 _check(seen.size()==1 and seen[0][1] == ["e2e4"] and not seen[0][2], "chess position framing preserved")
 seen.clear()
 _check(chess.request_best([]), "chess search request")
 await _wait(func():return not seen.is_empty())
 _check(seen == ["e2e4"] and chess.phase==Chess.Phase.IDLE, "chess bestmove signal")
 seen.clear()
 _check(chess.request_hint([]), "chess hint request")
 await _wait(func():return not seen.is_empty())
 _check(seen == [["hint","e2e4"]] and chess.phase==Chess.Phase.IDLE, "hint restoration acknowledged")
 chess.stop()
 _check(chess.phase == Chess.Phase.CLOSED and chess._transport.pid == -1, "chess teardown")
 seen.clear();error=""
 OS.set_environment("NS_ENGINE_TEST_MODE","stall")
 _check(chess.start(), "chess timeout fixture starts")
 chess._transport.arm_timeout(50)
 await _wait(func():return not error.is_empty())
 _check(error.contains("вовремя") and chess.phase == Chess.Phase.CLOSED, "chess timeout closes transport")
 OS.set_environment("NS_ENGINE_TEST_MODE","")
 chess.queue_free()

 var copy := tmp.path_join("katago")
 DirAccess.copy_absolute(fixture, copy)
 FileAccess.set_unix_permissions(copy, FileAccess.UNIX_READ_OWNER | FileAccess.UNIX_WRITE_OWNER | FileAccess.UNIX_EXECUTE_OWNER)
 var go := Go.new()
 root.add_child(go)
 go.answered.connect(func(tag,ok,body):seen.append([tag,ok,body]))
 go.failed.connect(func(reason):error=reason)
 seen.clear();error=""
 _check(go.start(Go.RANKS.size()-1,0.2,tmp), "GTP adapter starts and sends version")
 var go_config: String = go._temp_config
 await _wait(func():return not seen.is_empty() or not error.is_empty())
 _check(seen == [["version",true,"transport-test-gtp"]], "GTP split frame with CRLF")
 _check(not go.request("injection","name\nquit"), "GTP rejects injection")
 seen.clear()
 _check(go.request("invalid","reject"), "GTP request")
 await _wait(func():return not seen.is_empty())
 _check(seen == [["invalid",false,"illegal"]] and not go.busy(), "GTP error frame with matching tag")
 error=""
 _check(go.request("drop","stall",60), "GTP timeout request")
 await _wait(func():return not error.is_empty())
 _check(error.contains("вовремя") and go._transport.pid == -1, "GTP timeout closes transport")
 _check(not FileAccess.file_exists(go_config), "GTP temporary config removed")
 seen.clear();error=""
 _check(go.start(Go.RANKS.size()-1,0.2,tmp), "GTP restart")
 await _wait(func():return not seen.is_empty())
 _check(go.request("die","die"), "GTP death request")
 await _wait(func():return not error.is_empty())
 _check(error.contains("test child exit") and go._transport.pid == -1, "GTP preserves stderr on child death")
 seen.clear();error=""
 _check(go.start(Go.RANKS.size()-1,0.2,tmp), "GTP restart after death")
 await _wait(func():return not seen.is_empty())
 _check(go.request("oversized","oversized"), "GTP oversized request fixture")
 await _wait(func():return not error.is_empty())
 _check(error.contains("длинный") and go._transport.pending.is_empty(), "GTP rejects oversized unterminated frame, clears buffer")
 go.queue_free()

 var strategy := Strategy.new()
 root.add_child(strategy)
 strategy.answered.connect(func(tag,action,diagnostic):seen.append([tag,action,diagnostic]))
 strategy.failed.connect(func(tag,reason):error=tag+": "+reason)
 for game in ["shogi", "xiangqi"]:
  seen.clear();error=""
  var state := Provider.new_game(game,"standard" if game=="shogi" else "wxf",0)
  _check(strategy.request(Provider.view(state),"rev-"+game,120), "strategy request "+game)
  await _wait(func():return not seen.is_empty() or not error.is_empty())
  _check(seen.size() == 1 and seen[0][0] == "rev-"+game and Provider.apply_action(state,seen[0][1]).ok, "locally authorized response "+game)
 seen.clear();error=""
 strategy.stop()
 OS.set_environment("NS_ENGINE_TEST_MODE","illegal")
 var state := Provider.new_game("shogi","standard",0)
 _check(strategy.request(Provider.view(state),"reject",120), "strategy illegal reply fixture")
 await _wait(func():return not error.is_empty())
 _check(error.begins_with("reject:") and seen.is_empty() and strategy._transport.pid == -1, "strategy failure path preserves request tag and never emits illegal action")
 strategy.queue_free()
 await _host_fallback()
 OS.set_environment("NS_ENGINE_TEST_MODE","")
 DirAccess.remove_absolute(copy)
 DirAccess.remove_absolute(tmp)
 print("Native subprocess transport: %d/%d passed" % [checks-failures,checks])
 quit(0 if failures == 0 else 1)

func _host_fallback() -> void:
 # Production physical-game host must continue with its independent legal AI
 # when the actual native pipe emits an invalid-answer failure.
 var room:=Node3D.new();root.add_child(room)
 var camera:=Camera3D.new();room.add_child(camera)
 camera.position=Vector3(0,1.3,1.0);camera.look_at(Vector3.ZERO);camera.current=true
 var anchor:=Node3D.new();room.add_child(anchor)
 var data:=Store.fresh()
 var record:=Store.create(data,"transport-fixture","board","shogi",77)
 var host:=Host.new()
 host.setup(data,record.id,anchor,camera,Vector2(.84,.77));room.add_child(host)
 seen.clear();error=""
 host.notice.connect(func(message):seen.append(message))
 var deadline:=Time.get_ticks_msec()+15000
 while not host._ready_session and Time.get_ticks_msec()<deadline:
  await create_timer(.01).timeout
 _check(host._ready_session,"physical strategy host mounts")
 if host._ready_session:
  var legal:Array=host.provider.legal_actions(record.state,0)
  _check(not legal.is_empty() and host.action_requested(legal[0]),"human move enters production host")
  while int(record.get("moves",0))<2 and Time.get_ticks_msec()<deadline:
   await create_timer(.01).timeout
  var fallback_notice := false
  for message: String in seen:
   fallback_notice = fallback_notice or message.contains("Встроенный соперник продолжает")
  _check(host._native_failed and fallback_notice,"native rejection reaches actual host fallback")
  _check(int(record.get("moves",0))>=2 and host.provider.validate(record.state),"fallback AI performs validated response")
 # Let the real physical piece-contact recording finish before releasing the room.
 await create_timer(.8).timeout
 host.suspend();room.queue_free()
 await process_frame
 await process_frame

func _wait(condition: Callable) -> void:
 var deadline := Time.get_ticks_msec()+2500
 while not condition.call() and Time.get_ticks_msec()<deadline:
  await create_timer(0.005).timeout

func _check(ok: bool, label: String) -> void:
 checks+=1
 if not ok:
  failures+=1
  printerr("FAIL: ",label, " (", error, ")")
