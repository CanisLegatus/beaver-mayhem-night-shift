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
static var _cache: Dictionary = {}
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

static func _apply(entry: Dictionary) -> void:
 var m := entry.mat as StandardMaterial3D
 var t := float(_wet_step) / LEVELS
 var p := float(entry.p)
 var source := entry.tint as Color
 m.albedo_color = Color(source.r * (1.-.19*p*t),source.g * (1.-.15*p*t),source.b * (1.-.10*p*t),source.a)
 # Preserve green-channel local roughness variation and avoid universal mirrors.
 m.roughness = 1. - t * (.18 + .19*p) if entry.kind != &"water" else 1.0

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
 _exposed.clear()
 _wet_step=0
