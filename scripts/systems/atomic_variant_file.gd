extends RefCounted
## File transport only; the owners validate schemas, domain state and
## whether persistence is enabled. No Objects or executable variants loaded.
## A successful rename replaces the target only after complete serialization.
const DEFAULT_MAX_BYTES:=16*1024*1024

static func write(path:String,data:Variant,temporary:String)->bool:
 if path.is_empty() or temporary.is_empty() or path==temporary:return false
 var file:=FileAccess.open(temporary,FileAccess.WRITE)
 if file==null:return false
 file.store_var(data,false)
 file.flush()
 var ok:=file.get_error()==OK
 file=null
 if ok and DirAccess.rename_absolute(temporary,path)==OK:return true
 DirAccess.remove_absolute(temporary)
 return false

static func read(path:String,max_bytes:int=DEFAULT_MAX_BYTES)->Variant:
 if max_bytes<4:return null
 var file:=FileAccess.open(path,FileAccess.READ)
 if file==null:return null
 var length:=file.get_length()
 if length<4 or length>max_bytes:return null
 # store_var writes a 32-bit byte count followed by the Variant encoding.
 # Validate the prefix before get_var can allocate based on a corrupt length.
 var payload:=file.get_32()
 if payload<4 or payload>length-4:return null
 file.seek(0)
 return file.get_var(false)
