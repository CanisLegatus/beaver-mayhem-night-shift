extends RefCounted
## Physical identity and placement, independent of domain game state.
## Existing IDs, persistent slot namespaces and stored record shapes are
## compatibility contracts; do not generate replacements when moving a kit.
const GUARD_TABLES:=["solo","multi"]
const GUARD_LOCATION:="guard"
## Actual authored safe-case variants (CompanyCell uses this registry).
const COMPANY_CASES:={"fifteen":"puzzle","mastermind":"puzzle","lights_out":"puzzle","cards":"deck"}
const DECK_SIZES:={"cards":104,"cards52":52,"cards36":36,"cards32":32}

static func valid_key(key:String)->bool:
 return not key.is_empty() and key.length()<=120 and not key.contains("\n")

static func allocate_id(prefix:String,serial:int,records:Dictionary)->Dictionary:
 var next:=serial+1
 var id:="%s.%d"%[prefix,next]
 while records.has(id):
  next+=1;id="%s.%d"%[prefix,next]
 return {"id":id,"serial":next}

static func guard_anchor(table:String)->String:
 match table:
  "solo":return "workbench"
  "multi":return "multi"
 return ""

static func session_slot(location:String,table:String,kit_id:String="")->String:
 return location+":"+table if kit_id.is_empty() else "%s:kit:%s:%s"%[location,kit_id,table]

static func guard_slot(table:String,kit_id:String="")->String:
 if guard_anchor(table).is_empty():return ""
 return session_slot(GUARD_LOCATION,table,kit_id)

static func at(records:Array,location:String,anchor:String,exclude_exercises:=false)->Dictionary:
 for record:Dictionary in records:
  if exclude_exercises and record.has("exercise_key"):continue
  if record.get("location")==location and record.get("anchor")==anchor:return record
 return {}

static func move(record:Dictionary,records:Array,location:String,anchor:String,advance_revision:=false)->bool:
 if record.is_empty() or not valid_key(location) or (location!="inventory" and not valid_key(anchor)):return false
 if location!="inventory":
  var existing:=at(records,location,anchor)
  if not existing.is_empty() and not is_same(existing,record):return false
 record.location=location;record.anchor="" if location=="inventory" else anchor
 # Intellectual records have a revision used to invalidate asynchronous
 # state actions. Card-kit records use their separate saved session revisions.
 # Do not add a competing field to the existing card save schema.
 if advance_revision and record.get("revision") is int:record.revision+=1
 return true

static func is_loan(record:Dictionary)->bool:
 var value:Variant=record.get("loan",false)
 return value is bool and value

static func deck_size(game:String)->int:return int(DECK_SIZES.get(game,0))
static func deck_compatible(game:String,table:String)->bool:
 var size:=deck_size(game)
 return size>0 and (table=="multi" or (table=="solo" and size>=52))
