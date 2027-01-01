extends RefCounted
## Common nonblocking native subprocess transport. Protocol adapters own their
## command syntax, reply framing, state, time budgets, validation and signals.
## No shell invocation or synchronous waits. Each poll is bounded per stream.
const MAX_READ := 32768
var pid := -1
var revision := 0
var pending := PackedByteArray()
var deadline := 0
var _io: FileAccess
var _stderr: FileAccess

func launch(path: String, args: PackedStringArray = []) -> bool:
 stop()
 var child := OS.execute_with_pipe(path, args, false)
 if child.is_empty():return false
 pid = int(child.pid)
 _io = child.stdio as FileAccess
 _stderr = child.stderr as FileAccess
 if pid <= 0 or _io == null or _stderr == null:
  stop()
  return false
 return true

func stop() -> void:
 revision += 1
 if pid > 0 and OS.is_process_running(pid):
  OS.kill(pid)
 pid = -1
 if _io != null:_io.close()
 if _stderr != null:_stderr.close()
 _io = null
 _stderr = null
 pending.clear()
 deadline = 0

func send(command: String) -> bool:
 return _io != null and _io.store_buffer((command + "\n").to_utf8_buffer())

func _read(stream: FileAccess) -> PackedByteArray:
 if stream == null:return PackedByteArray()
 var available := mini(stream.get_length(), MAX_READ)
 return stream.get_buffer(available) if available > 0 else PackedByteArray()

func receive() -> bool:
 var incoming := _read(_io)
 if incoming.is_empty():return false
 pending.append_array(incoming)
 return true

func read_stderr() -> PackedByteArray:
 return _read(_stderr)

## Line-oriented protocols (UCI/USI) share the same bounded framing. Retain the
## incomplete suffix until the next poll; callers must enforce their own cap.
func take_lines(ascii: bool = false) -> Array[String]:
 var lines: Array[String] = []
 var start_at := 0
 for i in range(pending.size()):
  if pending[i] != 10:continue
  var bytes := pending.slice(start_at, i)
  lines.append((bytes.get_string_from_ascii() if ascii else bytes.get_string_from_utf8()).strip_edges())
  start_at = i + 1
 if start_at > 0:pending = pending.slice(start_at)
 return lines

func alive() -> bool:
 if pid <= 0:return false
 if OS.is_process_running(pid):return true
 pid = -1 # Status poll already reaped the process; do not kill a recycled PID.
 return false

func arm_timeout(milliseconds: int) -> void:
 deadline = Time.get_ticks_msec() + milliseconds

func clear_timeout() -> void:
 deadline = 0

func expired() -> bool:
 return deadline > 0 and Time.get_ticks_msec() >= deadline
