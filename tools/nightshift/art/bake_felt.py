"""Periodic fine wool heather: very subtle color mottling and microscopic nap, no baked lamp."""
import numpy as np
from PIL import Image,ImageFilter
from pathlib import Path
N=512
rng=np.random.default_rng(16)
y,x=np.mgrid[:N,:N]*2*np.pi/N
height=np.zeros((N,N))
for _ in range(50):
    a,b=rng.integers(28,85,2)
    height+=np.cos(a*x+b*y+rng.uniform(0,2*np.pi))/(2+abs(a)+abs(b))**.72
height=height/height.std()
fiber=rng.normal(size=height.shape)
fiber=(fiber+np.roll(fiber,1,1)*.52+np.roll(fiber,2,1)*.17)/1.2
nap=np.tanh(height*.65)*.45 + np.tanh(fiber*.6)*.14
col=np.clip(np.array([41,92,68])[None,None,:]*(1+nap[:,:,None]*.055),0,255).astype('uint8')
relief=(.045*np.roll(fiber,1,0)+.045*fiber+.004*height)
dx=(np.roll(relief,1,1)-np.roll(relief,-1,1))*.19
dy=(np.roll(relief,1,0)-np.roll(relief,-1,0))*.19
nz=np.ones_like(dx)
normal=np.stack((dx,dy,nz),2);normal/=np.linalg.norm(normal,axis=2,keepdims=True)
out=Path(__file__).resolve().parents[3]/'assets/nightshift/art/minigames_ui'
Image.fromarray(col).save(out/'table_felt.png',optimize=True)
Image.fromarray(((normal*.5+.5)*255).astype('uint8')).save(out/'table_felt_normal.png',optimize=True)
