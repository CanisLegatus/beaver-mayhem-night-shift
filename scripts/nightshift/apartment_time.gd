extends RefCounted
## Apartment-local accelerated time; the existing guard shift is independent.
const REAL_SECONDS_PER_HOUR:=60.0
const REAL_SECONDS_PER_DAY:=1440.0
static func start_hour(phase:String)->float:
 match phase:
  "dawn":return 6.
  "day":return 12.
  "night":return 1.
  _:return 18.
static func hour(start:float,elapsed:float)->float:
 return fposmod(start+maxf(0.,elapsed)/REAL_SECONDS_PER_HOUR,24.)
static func phase(hour_:float)->String:
 var h:=fposmod(hour_,24.)
 if h<5.5 or h>=21.:return "night"
 if h<7.:return "dawn"
 if h<17.:return "day"
 return "evening"
static func recording(hour_:float)->String:
 var p:=phase(hour_)
 if p=="day" or p=="dawn":return "dawn"
 return p
## Hold approved endpoint palettes; interpolate only during dawn/dusk.
static func palette(hour_:float)->Array:
 var h:=fposmod(hour_,24.)
 if h<5. or h>=22.:return ["night","night",0.]
 if h<6.:return ["night","dawn",smoothstep(5.,6.,h)]
 if h<8.:return ["dawn","day",smoothstep(6.,8.,h)]
 if h<16.:return ["day","day",0.]
 if h<18.:return ["day","evening",smoothstep(16.,18.,h)]
 if h<20.:return ["evening","evening",0.]
 return ["evening","night",smoothstep(20.,22.,h)]
