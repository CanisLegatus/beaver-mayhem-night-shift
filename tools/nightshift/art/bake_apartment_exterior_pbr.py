"""Original artist-directed courtyard facade/car PBR texture sets.
Compact 256² seamless plaster and 512×256 shared vehicle trim atlas.
No photographic noise: authored broad pigment, soft worn zones and
separate tangent normal/packed ambient occlusion, roughness, metallic.
"""
from pathlib import Path
import numpy as np
from PIL import Image, ImageDraw, ImageFont
ROOT = Path(__file__).resolve().parents[3] / "assets/nightshift/art/apartment_exterior"
ROOT.mkdir(parents=True,exist_ok=True)
def save(stem,color,height,rough,metal,ao):
    dy,dx=np.gradient(height)
    n=np.stack((-2.25*dx,-2.25*dy,np.ones_like(height)),axis=-1)
    n/=np.linalg.norm(n,axis=-1,keepdims=True)
    for name,data in {"color":color,"normal":(n*.5+.5)*255,
                      "orm":np.stack((ao,rough,metal),axis=-1)*255}.items():
        Image.fromarray(np.uint8(np.clip(data,0,255)),"RGB").save(ROOT/f"{stem}_{name}.png",optimize=True)

def plaster():
    n=256;Y,X=np.mgrid[0:n,0:n]/n
    # Deliberate soft fields and trowel marks, constrained stain near a few
    # patches and low contrast. Perfectly periodic for repeatable metre UV.
    pi=2*np.pi
    pigment=.49*np.sin(pi*(X+Y*.0)+.7*np.sin(pi*Y))+.23*np.cos(pi*(2*Y-X))+.18*np.sin(pi*(3*X+2*Y))
    brush=.21*np.sin(pi*(X*5+Y*3)+.7*np.cos(pi*Y*2))+.13*np.cos(pi*(X*9-Y*6))
    patch=np.maximum(0.,np.cos(pi*(X*2-Y*3))+.66*np.cos(pi*(Y*4+X))-.88)**2
    # Tiny localized plaster wear; no fake cast shadows or generic grunge.
    tone=9.0*pigment+4.0*brush-9.5*patch
    base=np.array([223.,215.,198.])
    color=base+tone[...,None]*np.array([.85,1.,1.05])
    height=.27*pigment+.20*brush-.21*patch
    rough=np.clip(.87+.045*brush+.045*patch,.76,.98)
    ao=np.clip(.96-.045*patch+.025*pigment,.84,1.)
    save("plaster",color,height,rough,np.zeros_like(X),ao)

def car():
    H,W=256,512
    Y,X=np.mgrid[0:H,0:W]
    u=X/W*3;v=Y/H*2
    col=np.minimum(2,np.floor(u).astype(int));row=np.minimum(1,np.floor(v).astype(int))
    tile=row*3+col;u=u-col;v=v-row
    base=np.array([[91,135,130],[65,95,108],[47,51,48],[170,173,165],[227,211,162],[39,44,42]],float)
    color=base[tile]
    broad=.53*np.cos(2*np.pi*(u*.9+v*.46))+.28*np.sin(2*np.pi*(v*.8-u*.3))
    glass=np.exp(-((v-.34+.18*u)/.16)**2)*13.0
    metal_stripe=np.cos(2*np.pi*(u*1.6+v*.3))*5.0
    tone=np.where(tile==1,glass,np.where(tile==3,metal_stripe,np.where(tile==2,2.4*broad,4.0*broad)))
    color=color+tone[...,None]
    rough=np.array([.43,.30,.86,.37,.38,.80])[tile]+.035*broad
    metallic=np.array([.26,.12,0.,.77,.10,0.])[tile]
    height=np.where(tile==2,.10*np.sin(2*np.pi*u*5)*np.sin(2*np.pi*v*2),.12*broad)
    ao=np.clip(.96+.035*broad,.87,1.)
    save("saloon",color,height,rough,metallic,ao)
def house_number():
    im=Image.new("RGB",(96,128),(65,86,88))
    d=ImageDraw.Draw(im)
    d.rounded_rectangle((5,5,90,122),radius=8,outline=(210,201,172),width=3)
    font=ImageFont.truetype(str(Path(__file__).resolve().parents[3]/"assets/ui/front_menu/menu-bold.ttf"),59)
    d.text((48,64),"12",font=font,fill=(229,216,185),anchor="mm")
    im.save(ROOT/"house_number_12.png",optimize=True)
if __name__=="__main__":
    plaster();car();house_number()
