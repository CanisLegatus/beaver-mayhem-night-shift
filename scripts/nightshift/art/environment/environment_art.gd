extends RefCounted
## Pure presentation. No controller, process, collider or nav mesh is created or modified.
const Paint = preload("res://scripts/nightshift/art/materials/paint.gd")
const ROOT := "res://assets/nightshift/art/environment/"
const SECTORS := ["workshop_bay","perimeter_east","perimeter_west","front_ironwork","district_roofline","depot_canopies","courtyard_slabs"]
const LODGE := ["lodge_joinery","lodge_roofwork","lodge_flanks"]
const NEW_PAINT := {"teal":"painted_wood","wood":"old_wood","paver":"concrete","stone":"concrete","blue":"painted_metal","enamel":"painted_metal","iron":"steel","roof":"painted_metal","brick":"brick","brass":"brass"}
# Only named pieces of *architecture*. Never broadly repaint meshes by a material substring:
# clocks, terminals, lenses, switchable panes, vegetation and NPCs share these visual worlds.
const BUILDINGS := ["street backdrop","apartment residence","northern continuation","west district","east district","southern residential street","far north skyline","far south skyline","rear street","side flagstone access","side extension solid enclosure","rear perimeter solid fence","street service gate screens","r14 continuous side infill","guard gate leaf","walkable service perimeter","rear continuous hardstand","hut exterior","keeper-roof-r11","courier vehicle gate","depot garage","west garage and service lane","east workshop and service lane","east distant industrial block","west distant industrial block","batched distant asphalt","batched distant dirty brick","batched smoke gray fascia","batched weathered","far east skyline","far west skyline","keeper-shell-r11","guardtimbercore","frontdoorleaf","windowleft ·","windowright ·","r14 rear fence closed","r14 vehicle leaf","front station","batched dusty unlit factory window","ground continuity","continuous rear district ground","west tool and bicycle hardstanding · concrete","batched weathered","batched smoke gray fascia"]
# Dark opaque architectural glazing/recesses are distinct from the *active* glass shader
# and occupancy-controlled luminous windows. Preserve depth and avoid permanent light.
const COLORS := {"recess":"24313b","glazing":"435c6e","darktrim":"334556","ochre":"dba86e","limestone":"c5bb9c","ivory":"d7c6a9","stencil":"dab86d","graphite":"39404a","old_enamel":"546b61","warning":"dfa741","oxide":"ab5d44"}
static var _palette:Dictionary={}
static func _coating(slot:String,kind:String)->StandardMaterial3D:
 if _palette.has(slot):return _palette[slot]
 var m:=Paint.get_material(StringName(kind),0,false).duplicate() as StandardMaterial3D
 # Decor tint is shared per surface type, not per mesh. Rain on playable roofs and pavers
 # uses the regular wettable library; these are protected recesses / remote facade trim.
 m.albedo_color=Color(COLORS[slot])
 m.resource_name="NS/architecture/"+slot
 _palette[slot]=m
 return m
static func _kind(s:String)->String:
 if "steel" in s and ("rust" in s or "oxid" in s):return "rusted_metal"
 if "brass" in s or "copper" in s:return "brass"
 if "rubber" in s or "bakelite" in s:return "rubber"
 if "brick" in s or "masonry" in s:return "brick"
 if "asphalt" in s or "bitumen" in s:return "asphalt"
 if "soil" in s or "gravel" in s or "earth" in s or "dirt" in s:return "soil"
 if "concrete" in s or "darkcon" in s or "stone" in s or "mineral" in s or "plinth" in s or "plaster" in s or "mortar" in s:return "concrete"
 if "pine" in s or "timber" in s or "wood" in s or "oiled" in s or "lacquer" in s:return "painted_wood" if ("sage" in s or "paint" in s or "trim" in s or "lacquer" in s) else "old_wood"
 if "rust" in s:return "rusted_metal"
 if "steel" in s or "galvan" in s or "zinc" in s or "flashing" in s or "iron" in s or "railing" in s:return "steel"
 if "teal" in s or "roof" in s or "blue" in s or "enamel" in s or "powdercoat" in s or "olive" in s or "frame" in s or "slate" in s:return "painted_metal"
 return ""
static func _profile(text:String)->String:
 if "olive" in text or "forest green powdercoat" in text:return "old_enamel"
 if "safety yellow" in text:return "warning"
 if "oxid" in text and "red" in text:return "oxide"
 if "shadowglass" in text or "deepest window" in text or "recess" in text or "shadow lining" in text:return "recess"
 if "glazing" in text or "glass" in text or "factory window" in text:return "glazing"
 if "ochre" in text or "warm" in text and "masonry" in text:return "ochre"
 if "cream" in text and "vent" not in text or "sill stone" in text or "lintel" in text or "sandstone" in text:return "limestone"
 if "ivory" in text:return "ivory"
 if "graphite" in text:return "graphite"
 if "stencil" in text or "traffic marking" in text:return "stencil"
 if "black" in text or "fascia" in text:return "darktrim"
 return ""
# Material names describe actual substrate and role, not just color.
static func _existing_finish(label:String,text:String)->StringName:
 if "cabin floor" in text:return &"cabin_floor"
 if "cabin pine" in text and "keeper-shell-r11" in label:return &"cabin_wall"
 if "cabin pine" in text and "keeper-roof-r11" in label:return &"cabin_wall"
 if "sage timber" in text or "old dark painted timber" in text:return &"cabin_sage"
 if "faded teal trim" in text:
  return &"ivory_joinery" if "window" in label else &"painted_wood_trim"
 if "cream enamel vent plate" in text:return &"warm_enamel"
 if "old ivory pine trims" in text:return &"ivory_joinery"
 if "standing seam zinc" in text or "corrugated roofing" in text or "metal roof sheet" in text or "bitumen shingle" in text:return &"roof_zinc"
 if "slate-blue enamel" in text:return &"fence_graphite"
 if "teal sheet" in text or "teal blue sheet paint" in text:
  return &"gate_slate" if "gate" in label or "leaf" in label else &"fence_graphite"
 if "forest green powdercoat" in text:return &"service_green"
 if "service olive" in text:return &"service_olive"
 if "roof fascia" in text:return &"roof_zinc"
 if "olive" in text:return &"service_olive"
 return &""

static func _sector_finish(id:String,key:String)->StringName:
 # Separate functional industrial sheet steel from painted wood siding and joinery.
 if key=="roof":return &"roof_zinc"
 if id in ["sash_left","sash_right"]:
  if key=="teal" or key=="ivory":return &"ivory_joinery"
 if key=="teal":
  if id=="workshop_bay":return &"workshop_sage"
  if id=="lodge_flanks":return &"cabin_sage"
  if id=="lodge_joinery":return &"cabin_sage"
  if id in ["front_door_leaf","rear_door_leaf"]:return &"painted_wood_trim"
  if id=="lodge_roofwork":return &"warm_wood_fascia"
  return &"roof_zinc"
 if key=="blue":
  if id.begins_with("vehicle_leaf") or id=="staff_leaf":return &"gate_slate"
  if id=="depot_canopies":return &"roof_zinc"
  return &"fence_graphite"
 if key=="enamel":
  if id=="workshop_bay":return &"warm_enamel"
  if id in ["perimeter_east","perimeter_west","front_ironwork"]:return &"fence_graphite"
  return &"grey_enamel"
 if key=="ivory" and id=="lodge_joinery":return &"ivory_joinery"
 return &""

static func _existing(root:Node, rear_door:Node3D)->void:
 for mesh:MeshInstance3D in root.find_children("*","MeshInstance3D",true,false):
  var label:=String(mesh.name).to_lower()
  var inside:=label=="roomfaceonly"
  if inside:label=String(mesh.get_parent().name).to_lower()
  var allowed:=is_instance_valid(rear_door) and rear_door.is_ancestor_of(mesh)
  for prefix:String in BUILDINGS:
   if label.begins_with(prefix):allowed=true;break
  if not allowed or mesh.mesh==null or mesh.material_override is ShaderMaterial:continue
  # The scheduled facade lights, porch lens, lightmapped panes and separate plant pass
  # have their own specialised shader and lifetime; never override those.
  if "windowlit" in label or "porch" in label and "lens" in label or "lampglass" in label or "flower" in label or "leaves" in label or "bark" in label or "foliage" in label:continue
  for i in mesh.mesh.get_surface_count():
   var m:=mesh.get_active_material(i) as StandardMaterial3D
   if m==null or m.resource_name.begins_with("NS/") or m.emission_enabled or m.transparency!=BaseMaterial3D.TRANSPARENCY_DISABLED:continue
   var text:=label.get_slice("·",1)+" "+m.resource_name.to_lower()
   if is_instance_valid(rear_door) and rear_door.is_ancestor_of(mesh):text+=" "+label
   var profile:=_profile(text)
   var kind:=_kind(text)
   var paint:StandardMaterial3D
   var role:=_existing_finish(label,text)
   if role!=&"":
    paint=Paint.finish(role,posmod(hash(m.resource_name),3),not inside and role not in [&"cabin_floor",&"cabin_wall"])
   elif profile!="":
    var detail:="concrete" if profile in ["ochre","limestone"] else ("old_wood" if profile=="ivory" else "steel")
    paint=_coating(profile,detail)
   elif kind!="":
    paint=Paint.get_material(StringName(kind),posmod(hash(m.resource_name),3),not inside)
   else:continue
   if mesh.material_override!=null:mesh.material_override=paint
   else:mesh.set_surface_override_material(i,paint)
static func _sector(parent:Node3D,id:String)->void:
 var scene:=load(ROOT+id+".glb") as PackedScene
 if not scene:return
 var s:=scene.instantiate() as Node3D
 s.name="NightShift_"+id;parent.add_child(s)
 for mesh:MeshInstance3D in s.find_children("*","MeshInstance3D",true,false):
  var key:=String(mesh.name).get_slice(" ",1)
  var role:=_sector_finish(id,key)
  if NEW_PAINT.has(key) or role!=&"":
   var base:StandardMaterial3D
   if role!=&"":base=Paint.finish(role,2 if key in ["paver","blue","teal","roof"] else 1,true)
   else:base=Paint.get_material(StringName(NEW_PAINT[key]),2 if key in ["paver","blue","teal","roof"] else 1,true)
   if id=="workshop_bay" and key=="teal":
    # One shared sheltered board material; preserves per-plank bevel luminance.
    if not _palette.has("clapboard_vertex"):
     var boards:=Paint.finish(&"workshop_sage",2,false).duplicate() as StandardMaterial3D
     boards.vertex_color_use_as_albedo=true
     boards.resource_name="NS/architecture/clapboard_vertex"
     _palette["clapboard_vertex"]=boards
    base=_palette["clapboard_vertex"] as StandardMaterial3D
   mesh.material_override=base
  if id in ["front_door_leaf","rear_door_leaf"] and key in ["iron","brass"]:
   mesh.layers=1<<17 # Cabin-isolated inside material: remote yard lights cannot light these faces.
  if id in ["district_roofline","tenement_cornice"]:mesh.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
static func mount(table:Control)->void:
 var space:=table.get("space") as Node3D
 var yard:=table.get("yard") as Node3D
 var roof:=table.get("booth_roof") as Node3D
 if not is_instance_valid(space) or not is_instance_valid(yard) or not is_instance_valid(roof):return
 if yard.has_meta("ns_environment_art"):return
 yard.set_meta("ns_environment_art",true)
 var supply=table.get("supply")
 var props=supply.props if is_instance_valid(supply) else null
 var rear_door:Node3D=props.door if is_instance_valid(props) else null
 # The actual shell collision is already created. Correct only the visible
 # sill board; the sash plane separates the actual indoor/outdoor faces.
 preload("res://scripts/nightshift/art/environment/window_sill.gd").repair(table.get("booth") as Node3D)
 # Static decorative shutter recesses share a plane with their concrete plinths.
 # The collider already owns the original shape; only move the rendered recess.
 if is_instance_valid(props):preload("res://scripts/nightshift/art/environment/garage_recess.gd").repair(props.rear_extensions)
 _existing(space,rear_door)
 for id:String in SECTORS:_sector(yard,id)
 for id:String in LODGE:_sector(roof,id)
 for block:Node3D in yard.get("residential_blocks"):
  if is_instance_valid(block):_sector(block,"tenement_cornice")

 # Add relief to real hinged leaves *after* original collision is built. No new
 # pivots or animation tracks, and detached art cannot accidentally close a gate.
 var extras:Dictionary={"front_door_leaf":space.find_child("FrontDoorHinge",true,false),
  "rear_door_leaf":rear_door,"sash_left":space.find_child("WindowLeftHinge",true,false),
  "sash_right":space.find_child("WindowRightHinge",true,false),
  "staff_leaf":space.find_child("GuardPerimeterRightGate",true,false)}
 if is_instance_valid(props):
  extras["vehicle_leaf_north"]=props.vehicle_gate_north
  extras["vehicle_leaf_south"]=props.vehicle_gate_south
 for id:String in extras:
  var target:=extras[id] as Node3D
  if is_instance_valid(target):_sector(target,id)
