"""Generate deterministic, linear data mask: R=depression depth, G=thin film, B=roughness variation."""
from pathlib import Path
import numpy as np
from PIL import Image
points=np.array([[.42,-7.90,2.02,.91],[-1.65,-7.95,1.72,.59],[1.62,-9.41,1.72,.92],[-2.44,-11.74,2.25,1.11],[1.18,-13.02,1.38,.83],[-.69,-15.08,2.28,.97],[3.21,-17.87,2.34,1.05],[1.36,-20.32,2.7,.74],[-4.4,-20.64,4.2,1.17],[-3.65,1.38,1.65,.72],[-4.25,4.85,1.48,.77],[4.75,2.95,1.36,.62],[-.91,2.35,1.2,.73],[5.55,5.25,.84,.59],[-5.31,1.08,1.35,1.06],[-5.19,2.35,1.36,.71],[-3.2,3.55,1.69,.67],[4.62,.12,1.40,.73],[-.18,-10.51,2.26,1.06],[-1.85,-13.08,1.39,.96],[4.21,-17.19,1.90,1.11]])
# UV maps exactly to horizontal X/Z metres: (-9,-23) .. (+9,+5.9).
x,z=np.meshgrid(np.linspace(-9,9,384,dtype=np.float32),np.linspace(-23,5.9,640,dtype=np.float32))
depth=np.zeros_like(x)
rng=np.random.default_rng(70649)
for i,(cx,cz,w,d) in enumerate(points):
    ang=rng.uniform(-1.15,1.15)
    ca,sa=np.cos(ang),np.sin(ang)
    dx,dz=x-cx,z-cz
    u=(ca*dx+sa*dz)/(w*.53)
    v=(-sa*dx+ca*dz)/(d*.61)
    a=np.arctan2(v,u)
    # Low-order broad contour lobes with a small secondary asymmetric
    # depression. Nothing is tiled or repeated along a paving diagonal.
    r=np.sqrt(u*u+v*v)
    edge=1+.13*np.sin(3*a+rng.uniform(-np.pi,np.pi))+.075*np.cos(5*a+rng.uniform(-np.pi,np.pi))+.032*np.sin(8*a+i)
    main=np.clip((edge-r)/.55,0,1)
    su=(u-.56*np.cos(i*1.6))/.61
    sv=(v-.32*np.sin(i*1.6))/.78
    secondary=np.clip((1-np.sqrt(su*su+sv*sv))/.69,0,1)*.84
    blend=np.maximum(main,secondary)
    depth=np.maximum(depth,blend)
# Coherent broad material variation below the water, without hard stripes.
film=(.50 + .18*np.sin(x*.77+np.sin(z*.45))*np.cos(z*.88+np.cos(x*.34))
      + .12*np.sin(x*1.82+z*.93+.3*np.sin(z*1.38))
      + .07*np.cos(x*3.4-z*1.9+np.sin(x*1.1)))
rough=.55+.19*np.sin(x*4.1+z*.69)*np.cos(z*3.2-x*.45)+.11*np.sin(x*7.3-z*3.7)
arr=np.stack((depth,np.clip(film,0,1),np.clip(rough,0,1)),axis=-1)
img=Image.fromarray(np.uint8(np.rint(arr*255)),mode="RGB")
img.save(Path(__file__).with_name("guard_wet_pool_mask.png"),optimize=True)
print("mask",img.size,"pools",len(points),"coverage",round(float((depth>.18).mean()),4))
