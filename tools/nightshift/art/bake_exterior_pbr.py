"""Original authored hand-painted PBR atlas generator for Night Shift props.
No rasterized photo or external texture; broad brush pigment, purposeful wear,
material channels and macro fold/curvature accents. 256² refuse and 512² skip.
"""
from pathlib import Path
import numpy as np
from PIL import Image
ROOT = Path(__file__).resolve().parents[3] / "assets/nightshift/art/props/exterior"
ROOT.mkdir(parents=True,exist_ok=True)
def write(stem, color, height, rough, metallic, ao):
    # Height derivatives mapped to tangent-space normal (OpenGL +Y).
    dy,dx=np.gradient(height)
    n=np.stack((-dx*2.7,-dy*2.7,np.ones_like(height)),axis=-1)
    n/=np.linalg.norm(n,axis=-1,keepdims=True)
    imgs={"color":color,"normal":(n*.5+.5)*255,
          "orm":np.stack((ao,rough,metallic),axis=-1)*255}
    for k,data in imgs.items():
        Image.fromarray(np.uint8(np.clip(data,0,255)),"RGB").save(ROOT/f"{stem}_{k}.png",optimize=True)

def refuse():
    n=256;Y,X=np.mgrid[0:n,0:n]/(n-1)
    # Large restrained brush gradients follow the drawstring folds. Narrow,
    # soft curved crease paths (not indiscriminate white speckle).
    phase=2*np.pi*(X+0.07*np.sin(2*np.pi*Y))
    fold=np.sin(5*phase+Y*4)*np.sin(np.pi*Y)**2
    broad=.5*np.cos(2*np.pi*X)*np.sin(2*np.pi*Y)+.26*np.sin(3*phase-3*Y)
    seam=np.exp(-(np.sin(np.pi*(X-.11+.035*np.sin(Y*5)))/.05)**2)
    height=.27*fold+.19*broad-.17*seam
    tone=6.5*fold+7*broad-4.8*seam
    base=np.array([57.,61.,58.])
    color=base+tone[...,None]*np.array([.88,1.,1.02])
    rough=np.clip(.69-.095*fold+.07*seam,.52,.86)
    ao=np.clip(.94+.05*fold-.08*seam,.76,1.)
    write("refuse",color,height,rough,np.zeros_like(X),ao)

def skip():
    n=512;Y,X=np.mgrid[0:n,0:n]/(n-1)
    steel=Y>=.5;v=np.where(steel,(Y-.5)*2,Y*2)
    edge=np.clip(np.minimum(np.minimum(X,1-X),np.minimum(v,1-v))/.12,0,1)
    brush=(.46*np.sin(2*np.pi*(X*2.2+v*.78))+.31*np.cos(2*np.pi*(v*2.1-X*.3))+.16*np.sin(2*np.pi*(X*5.2-v*1.1)))
    # Chips restricted to edge wear and a few elongated handling scars,
    # no stochastic per-pixel grain or photocopied rust.
    wear=(1-edge)*(.5+.5*np.sin(2*np.pi*(X*7+v*6)))**4
    scratch=np.zeros_like(X)
    for u,y,length,slope in [(0.23,.43,.27,.11),(.63,.28,.18,-.21),(.39,.72,.22,.06),(.76,.55,.09,-.34)]:
        line=np.exp(-((v-y-slope*(X-u))/.011)**2)*np.exp(-((X-u)/length)**6)
        scratch=np.maximum(scratch,line)
    chipped=np.clip(wear*.62+scratch*.26,0,1)
    base=np.where(steel[...,None],np.array([139.,144.,137.]),np.array([158.,91.,66.]))
    pigment=base+(brush*14+edge*4)[...,None]*np.array([1.,.88,.75])
    bare=np.array([132.,132.,119.])
    color=pigment*(1-chipped[...,None]) + bare*chipped[...,None]
    color*= (.84+.16*edge)[...,None]
    height=.33*brush+.32*(edge-.5)-.27*chipped
    rough=np.clip(np.where(steel,.53,.73)+.08*brush+.10*chipped,.40,.90)
    metallic=np.where(steel,.68,.05+.53*chipped)
    ao=np.clip(.83+.17*edge-.055*chipped,.72,1.)
    write("skip",color,height,rough,metallic,ao)
if __name__=="__main__":
    refuse();skip()
