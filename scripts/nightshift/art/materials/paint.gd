extends RefCounted
## Original UV-repeatable, hand-directed painterly PBR. Cached across scenes.
## Do not share mutable gameplay surface/emission between independent light switches.
const TEXTURE_ROOT := "res://assets/nightshift/art/materials/"
const LEVELS := 32
const NORMAL_STRENGTH := {
 &"painted_wood":.32,&"old_wood":.32,&"lacquered_wood":.24,&"painted_metal":.18,
 &"steel":.08,&"brass":.08,&"copper":.08,&"rusted_metal":.20,&"concrete":.35,
 &"asphalt":.12,&"brick":.21,&"rubber":.18,&"leather":.34,&"fabric":.17,
 &"glass":.025,&"ceramic":.10,&"plastic":.06,&"paper":.08,&"cardboard":.14,
 &"soil":.22,&"foliage":.13,&"fur":.18,&"water":.05,
}
# At full saturation, porous surfaces darken more than bare metal/glass.
const POROSITY := {
 &"old_wood":.83,&"painted_wood":.44,&"lacquered_wood":.18,&"concrete":.87,
 &"asphalt":.92,&"brick":.88,&"soil":.96,&"paper":.95,&"cardboard":.96,
 &"leather":.61,&"fabric":.82,&"fur":.79,&"foliage":.34,&"rusted_metal":.56,
}
const FINISHES := {
 &"cabin_wall":[&"old_wood","#FFFFFF",1.0],
 &"cabin_floor":[&"old_wood","#FFFFFF",1.0],
 &"desk_chestnut":[&"lacquered_wood","#FFFFFF",1.0],
 &"cabin_sage":[&"painted_wood","#96A184",0.9],
 &"workshop_sage":[&"painted_wood","#8F9F86",0.86],
 &"painted_wood_trim":[&"painted_wood","#687F78",0.96],
 &"ivory_joinery":[&"painted_wood","#D4C1A0",0.95],
 &"warm_wood_fascia":[&"painted_wood","#AD9680",0.99],
 &"fence_graphite":[&"painted_metal","#697477",0.98],
 &"gate_slate":[&"painted_metal","#77857C",0.89],
 &"service_olive":[&"painted_metal","#7D8669",0.93],
 &"service_green":[&"painted_metal","#687B68",0.96],
 &"roof_zinc":[&"painted_metal","#777D80",0.94],
 &"grey_enamel":[&"painted_metal","#A0A399",0.82],
 &"warm_enamel":[&"painted_metal","#BAB19A",0.86],
}
static var _cache: Dictionary = {}
static var _finish_cache: Dictionary = {}
static var _exposed: Array[Dictionary] = []
static var _wet_step: int = 0

static func get_material(kind: StringName, variant: int = 0, wettable: bool = false) -> StandardMaterial3D:
 if not NORMAL_STRENGTH.has(kind):
  push_error("Unsupported Night Shift material: %s" % kind)
  return null
 var v := posmod(variant, 3)
 var key := "%s/%d/%d" % [kind,v,int(wettable)]
 if _cache.has(key):
  return _cache[key]
 var m := StandardMaterial3D.new()
 m.resource_name = "NS/%s/%d/%s" % [kind,v,"exposed" if wettable else "sheltered"]
 m.albedo_texture = load(TEXTURE_ROOT + str(kind) + "_color.png") as Texture2D
 var orm := load(TEXTURE_ROOT + str(kind) + "_orm.png") as Texture2D
 m.roughness_texture = orm
 m.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_GREEN
 m.metallic_texture = orm
 m.metallic_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_BLUE
 m.metallic = 1.0
 m.normal_enabled = true
 m.normal_scale = float(NORMAL_STRENGTH[kind])
 m.normal_texture = load(TEXTURE_ROOT + str(kind) + "_normal.png") as Texture2D
 m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
 m.texture_repeat = true
 # R6 phase variation between the three cached painted-board palettes.
 # Avoid identical chip and fiber positions on adjacent authored board batches.
 if kind == &"painted_wood":
  m.uv1_offset = [Vector3.ZERO,Vector3(.23,.31,0.),Vector3(.57,.14,0.)][v]
 # Bake AO is intentionally sparse. Disable separate AO texture sample here:
 # game direct lights/ambient remain authoritative; packed R available for ORM shaders.
 var tint := [Color.WHITE,Color(1.0,.955,.895),Color(.89,.955,1.0)][v] as Color
 if kind == &"old_wood":
  tint = [Color.WHITE,Color(1.0,.92,.78),Color(.82,.84,.83)][v]
  m.uv1_offset = [Vector3.ZERO,Vector3(.32,.23,0.),Vector3(.57,.48,0.)][v]
  # Cabin pine GLB UV charts cover 1.46m horizontally versus 0.55m on
  # broad faces vertically: shorten visible grain stretch while retaining direction.
  m.uv1_scale = Vector3(1.55,1.,1.)
 if kind == &"glass" or kind == &"water":
  m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
  tint.a = .27 if kind == &"glass" else .70
 m.albedo_color = tint
 _cache[key] = m
 if wettable:
  var entry := {"mat":m, "tint":tint, "p":float(POROSITY.get(kind,.16)), "kind":kind}
  _exposed.append(entry)
  _apply(entry)
 return m

# Neutral artist-painted source texture + role-specific finish. Unlike tinting a
# cyan albedo, this preserves true local hues. Geometry and texture samplers unchanged.
static func finish(role:StringName, variant:int=0, wettable:bool=false)->StandardMaterial3D:
 if not FINISHES.has(role):
  push_error("Unsupported Night Shift finish: %s"%role)
  return null
 var v:=posmod(variant,3)
 var key:="%s/%d/%d"%[role,v,int(wettable)]
 if _finish_cache.has(key):return _finish_cache[key]
 var profile:Array=FINISHES[role]
 var kind:StringName=profile[0]
 var m:=get_material(kind,v,false).duplicate() as StandardMaterial3D
 m.resource_name="NS/finish/"+key
 if role in [&"cabin_wall",&"cabin_floor",&"desk_chestnut"]:
  # Separate compact hand-painted species for physical wood surfaces; retain
  # sampler count and packed channels. No cyan substrate neutralization.
  m.albedo_texture=load(TEXTURE_ROOT+str(role)+"_color.png") as Texture2D
  m.normal_texture=load(TEXTURE_ROOT+str(role)+"_normal.png") as Texture2D
  var orm:=load(TEXTURE_ROOT+str(role)+"_orm.png") as Texture2D
  m.metallic_texture=orm
  m.roughness_texture=orm
  m.normal_scale=.30 if role==&"cabin_wall" else (.41 if role==&"cabin_floor" else .19)
  m.uv1_scale=Vector3(1.75,1.05,1.) if role==&"cabin_wall" else (Vector3(1.45,.95,1.) if role==&"cabin_floor" else Vector3.ONE)
 else:
  m.albedo_texture=load(TEXTURE_ROOT+str(kind)+"_neutral.png") as Texture2D
 # Stagger wear motifs per role and palette without per-instance resources.
 m.uv1_offset=Vector3(float(posmod(hash(role)+v*31,97))/97.,float(posmod(hash(role)*3+v*47,101))/101.,0.)
 var color:Color=Color(profile[1])*[Color.WHITE,Color(1.0,.965,.91),Color(.93,.975,1.0)][v]
 m.albedo_color=color
 m.roughness=float(profile[2])
 _finish_cache[key]=m
 if wettable:
  var entry:={"mat":m,"tint":color,"p":float(POROSITY.get(kind,.16)),"kind":kind,"dry_roughness":m.roughness}
  _exposed.append(entry)
  _apply(entry)
 return m

static func _apply(entry: Dictionary) -> void:
 var m := entry.mat as StandardMaterial3D
 var t := float(_wet_step) / LEVELS
 var p := float(entry.p)
 var source := entry.tint as Color
 m.albedo_color = Color(source.r * (1.-.19*p*t),source.g * (1.-.15*p*t),source.b * (1.-.10*p*t),source.a)
 # Preserve green-channel local roughness variation and avoid universal mirrors.
 m.roughness = float(entry.get("dry_roughness",1.)) * (1. - t * (.18 + .19*p)) if entry.kind != &"water" else 1.0

static func set_wetness(amount: float) -> void:
 var next := clampi(roundi(clampf(amount,0.,1.) * LEVELS),0,LEVELS)
 if next == _wet_step:
  return
 _wet_step = next
 for entry in _exposed:
  _apply(entry)

## Optional during load screens only. Never fetch unused class resources for a scene.
static func warm(kinds: Array[StringName], wettable: bool = false) -> void:
 for kind in kinds:
  get_material(kind,0,wettable)

## A standalone game can release shared resources at end-of-shift after nodes free.
static func clear_cache() -> void:
 _cache.clear()
 _finish_cache.clear()
 _exposed.clear()
 _wet_step=0
