extends RefCounted
## Existing authored hitboxes for meshes whose rendered silhouette changed.
## Shape resources match exactly what create_trimesh_shape() produced before the art pass.
const PATHS := {
 "Inset door stile": "res://assets/nightshift/art/props/collision/cabinet-r7-Inset door stile.res",
 "Inset door stile_001": "res://assets/nightshift/art/props/collision/cabinet-r7-Inset door stile_001.res",
 "Outer cornice": "res://assets/nightshift/art/props/collision/cabinet-r7-Outer cornice.res",
 "Outer cornice_001": "res://assets/nightshift/art/props/collision/cabinet-r7-Outer cornice_001.res",
 "Outer raised stile": "res://assets/nightshift/art/props/collision/cabinet-r7-Outer raised stile.res",
 "Outer raised stile_001": "res://assets/nightshift/art/props/collision/cabinet-r7-Outer raised stile_001.res",
 "Raised cabinet panel": "res://assets/nightshift/art/props/collision/cabinet-r7-Raised cabinet panel.res",
 "Raised cross moulding": "res://assets/nightshift/art/props/collision/cabinet-r7-Raised cross moulding.res",
 "Raised cross moulding_001": "res://assets/nightshift/art/props/collision/cabinet-r7-Raised cross moulding_001.res",
 "Raised cross moulding_002": "res://assets/nightshift/art/props/collision/cabinet-r7-Raised cross moulding_002.res",
 "Polished optical lens": "res://assets/nightshift/art/props/collision/flashlight-r29-Polished optical lens.res",
 "TAIGA opaque exact material batches": "res://assets/nightshift/art/props/collision/flashlight-r29-TAIGA opaque exact material batches.res",
 "keeper-enamel-kettle": "res://assets/nightshift/art/props/collision/keeper-enamel-kettle-keeper-enamel-kettle.res",
 "keeper-glazed-mug": "res://assets/nightshift/art/props/collision/keeper-glazed-mug-keeper-glazed-mug.res",
 "Aged midnight teal bicycle lacquer": "res://assets/nightshift/art/props/collision/workshop-r13-Aged midnight teal bicycle lacquer.res",
 "Bicycle headlamp frosted glass": "res://assets/nightshift/art/props/collision/workshop-r13-Bicycle headlamp frosted glass.res",
 "Canvas green garden hose": "res://assets/nightshift/art/props/collision/workshop-r13-Canvas green garden hose.res",
 "Classic oxblood bicycle lacquer": "res://assets/nightshift/art/props/collision/workshop-r13-Classic oxblood bicycle lacquer.res",
 "Dark zinced workshop steel": "res://assets/nightshift/art/props/collision/workshop-r13-Dark zinced workshop steel.res",
 "Drawn steel and spokes": "res://assets/nightshift/art/props/collision/workshop-r13-Drawn steel and spokes.res",
 "Old brass hose fittings": "res://assets/nightshift/art/props/collision/workshop-r13-Old brass hose fittings.res",
 "Old enameled workshop steel": "res://assets/nightshift/art/props/collision/workshop-r13-Old enameled workshop steel.res",
 "Old oiled oak work surfaces": "res://assets/nightshift/art/props/collision/workshop-r13-Old oiled oak work surfaces.res",
 "Old timber end grain": "res://assets/nightshift/art/props/collision/workshop-r13-Old timber end grain.res",
 "Reflector amber acrylic": "res://assets/nightshift/art/props/collision/workshop-r13-Reflector amber acrylic.res",
 "Road tyre and grips": "res://assets/nightshift/art/props/collision/workshop-r13-Road tyre and grips.res",
 "Tyre wear tread": "res://assets/nightshift/art/props/collision/workshop-r13-Tyre wear tread.res",
 "Warm cream fender lacquer": "res://assets/nightshift/art/props/collision/workshop-r13-Warm cream fender lacquer.res",
 "Worn natural canvas": "res://assets/nightshift/art/props/collision/workshop-r13-Worn natural canvas.res",
 "Worn saddle leather": "res://assets/nightshift/art/props/collision/workshop-r13-Worn saddle leather.res"
}
static func shape_for(mesh: MeshInstance3D)->ConcavePolygonShape3D:
 var key:=String(mesh.name)
 if not PATHS.has(key):return mesh.mesh.create_trimesh_shape()
 return load(PATHS[key]) as ConcavePolygonShape3D
