#!/usr/bin/env python3
"""Deterministic original hand-directed pine/whitewashed ceiling/stained joists.
World-coordinate textures: each wall is unique and actual board joints are at
0.02 + 0.153*n metres; ceiling boards are 5.3/26 m wide. Static contacts only.
No lamps/emission or screenshot treatment. The existing bevel geometry remains.
"""
from pathlib import Path
import numpy as np
from PIL import Image, ImageFilter

ROOT=Path(__file__).resolve().parents[3]/'assets/nightshift/art/guard_joinery'
ROOT.mkdir(exist_ok=True,parents=True)

def tex(W,H,length,span,seed,base,board_width,origin=0.,ceiling=False,beam=False,world_y=False,joints=None):
    rng=np.random.default_rng(seed)
    x=np.arange(W,dtype=np.float32)[None,:]/(W-1)*length
    y=np.arange(H,dtype=np.float32)[:,None]/(H-1)*span
    if world_y:y=span-y
    x,y=np.broadcast_arrays(x,y)
    across=y+origin
    if world_y: across-=.02
    board=np.maximum(0,np.floor(across/board_width)).astype(np.int32)
    f=np.mod(across,board_width)/board_width
    # Per-board palette and wood fiber, not a texture stretched over the room.
    count=int(span/board_width)+5
    bias=rng.normal(0,10.0 if not ceiling else 6.2,count)
    shift=rng.uniform(-2.2,2.2,count)
    offset=shift[np.minimum(board,count-1)]
    ph=rng.uniform(0,2*np.pi,count)[np.minimum(board,count-1)]
    joint_shade=np.zeros_like(x);joint_bias=np.zeros_like(x)
    if joints:
        for row,ends in joints.items():
            at_row=board==row
            for end in ends:
                right=at_row&(x>end)
                offset[right]+=.013+.005*(row%3)
                ph[right]+=.75
                joint_bias[right]+=rng.uniform(-7.,7.)
                d=np.abs(x-end)
                joint_shade+=at_row*(np.exp(-(d/.0042)**2)*.24+np.exp(-d/.011)*.07)
    wave=np.zeros_like(x)
    details=np.zeros_like(x)
    # Grain displacement is narrow along the length of the wood, not the broad
    # watercolor smears of the original shared map.
    for i in range(3):
        wave+=(.0031/(i+1))*np.sin((x*(4.2+i*4.4)+np.cos(x*1.7+ph)*.20+ph)*(i+1))
    knots=rng.uniform(.16,length-.12,(count,2))
    knheight=rng.uniform(.22,.78,(count,2))
    for k in range(2):
        dx=x-knots[np.minimum(board,count-1),k]
        dy=(f-knheight[np.minimum(board,count-1),k])*board_width
        sx=.10+rng.random()*.06;sy=.016+rng.random()*.009
        r=np.sqrt((dx/sx)**2+(dy/sy)**2)
        knot=np.exp(-r*r*.6)
        wave+=np.sign(dy)*(.012 if ceiling else .018)*knot
        rings=(.5+.5*np.cos(r*9.4))*np.exp(-r*r*.30)
        details-=rings*(14 if ceiling else 24)+np.exp(-r*r*5.5)*(15 if ceiling else 31)
    wood_y=y+wave+offset
    coarse=np.sin(wood_y*180.+1.2*np.sin(x*5.3+ph))
    fine=np.sin(wood_y*620.+.8*np.sin(x*6.4+ph))
    fine2=np.sin(wood_y*1050.+1.2*np.sin(x*9.+ph))
    grain=2.2*coarse+1.4*fine+0.9*fine2
    grain-=5.8*np.power(np.maximum(0,-coarse),7.)
    grain-=2.2*np.power(np.maximum(0,-fine),8.)
    grain+=2.1*np.sin(x*4.3+ph)*np.sin(wood_y*95.)
    # Broken long growth rings and discrete scratches. Fine-scale roughness,
    # not noisy photographs or a black groove painted all over the surface.
    grains=rng.normal(0,.63,(H,W)).astype(np.float32)
    boardvar=bias[np.minimum(board,count-1)]+joint_bias
    ramp=4.5*np.sin(x*1.5+ph)+2.4*np.sin(y*31+ph)+3.0*np.sin(x*2.7+ph)*np.sin(f*4.8+ph)
    dist=np.minimum(f,1.-f)*board_width
    if beam:
        seam=0.;lip=0.;contact=0.
    else:
        seam=np.exp(-(dist/.0033)**2)*.24+np.exp(-dist/.008)*.11+joint_shade
        lip=np.exp(-((f*board_width-.008)/.0045)**2)*.055
        # All contacts are permanent wood-on-wood. No lighting baked in.
        edge=np.minimum(x,length-x)
        contact=np.exp(-edge/.032)*.18
        if ceiling:
            # Exact underside beam footprint spans X across roof at five Zs.
            beam_z=[.073,.933,1.853,2.783,3.393]
            for z in beam_z:
                d=np.maximum(0,np.abs(x-z)-.052)
                contact+=np.exp(-d/.028)*.16
            cross=np.minimum(y,span-y)
            contact+=np.exp(-cross/.035)*.12
        else:
            top=span-y if world_y else y
            contact+=np.exp(-top/.06)*.14+np.exp(-y/.045)*.09
    value=boardvar+grain+details+ramp+grains
    if ceiling: value*=.73
    rgb=np.array(base,dtype=np.float32)[None,None,:]+value[...,None]*np.array([1.0,.92,.78],np.float32)
    rgb*=1.-np.minimum(.56,np.asarray(seam)+np.asarray(contact))[...,None] if not beam else 1.
    rgb+=np.asarray(lip)[...,None]*np.array([44,39,26],np.float32) if not beam else 0.
    # Normal and roughness/ambient occlusion. Height from grain/detailed knots;
    # grooves use existing mesh bevels plus a subtle local material gradient.
    height=(grain+details*.45)*.00048
    if not beam: height-=np.asarray(seam)*.009
    gy,gx=np.gradient(height,span/(H-1),length/(W-1))
    normal=np.stack([-gx,-gy,np.ones_like(gx)],axis=-1)
    normal/=np.linalg.norm(normal,axis=-1)[...,None]
    normal=np.uint8(np.clip((normal*.5+.5)*255,0,255))
    occ=np.clip(1.-(seam+contact)*.65,.55,1.) if not beam else np.ones((H,W),np.float32)
    rough=np.clip((.83 if not beam else .75)+(grain+details)*.002, .68,.94)
    orm=np.uint8(np.clip(np.stack([occ,rough,np.zeros_like(occ)],-1)*255,0,255))
    return [np.uint8(np.clip(rgb,0,255)),normal,orm]

def store(name,buffers):
    for k,b in zip(('color','normal','orm'),buffers):
        image=Image.fromarray(b,'RGB')
        # Preserve readable fine-grain albedo; half-resolution normal/ORM is
        # sufficient at phone viewing scale and halves total texture memory.
        if k!='color':
            image=image.resize((image.width//2,image.height//2),Image.Resampling.LANCZOS)
            if k=='normal':
                normal=np.asarray(image,dtype=np.float32)/127.5-1.
                normal/=np.maximum(1e-6,np.linalg.norm(normal,axis=-1)[...,None])
                image=Image.fromarray(np.uint8(np.clip((normal*.5+.5)*255,0,255)),'RGB')
        image.save(ROOT/f'{name}_{k}.png',optimize=True)

# Padded atlas eliminates cross-wall filter bleeding on mipmaps. Each plane
# has its own UV and timber variation (front, rear, left, right respectively).
W,H=1024,512;PAD=8
atlases=[np.zeros((H*2,W*2,3),np.uint8) for _ in range(3)]
# Existing box-bevel segment boundaries from keeper-shell-r11.glb, expressed
# in the same world-local U coordinates (5.4/3.64 m) as CabinJoinery.wall_uv.
# Only real butt joints, not imaginary painted end lines across openings.
front={r:[3.7315] for r in (0,2,4,6,12)}
front.update({r:[2.7085] for r in (1,3,5,7,11)})
front.update({13:[2.0635,2.7085],14:[3.336],15:[2.0635]})
rear={12:[3.336],13:[2.0635],14:[3.336],15:[2.0635]}
side={r:[2.2355 if r%2==0 else 1.4045] for r in range(16)}
for i in range(4):
    data=tex(W-2*PAD,H-2*PAD,5.4 if i<2 else 3.64,2.45,100+i,[172,132,90] if i in (0,3) else [167,127,87],.153,world_y=True,joints=[front,rear,side,side][i])
    for dest,source in zip(atlases,data):
        patch=np.pad(source,((PAD,PAD),(PAD,PAD),(0,0)),mode='edge')
        px=(i%2)*W;py=(i//2)*H;dest[py:py+H,px:px+W]=patch
store('wall',atlases)
# Ceiling UV coordinates follow real Z-length / X-width (different grain,
# board widths and finish than wall), with permanent beam contact mask.
store('ceiling',tex(1024,1024,3.46,5.30,197,[188,166,131],5.30/26,ceiling=True))
# A unique 5.26m grain strip per actual joist; no repeat seam or repeated knot.
beams=[np.zeros((256,1024,3),np.uint8) for _ in range(3)]
for i in range(5):
    row=tex(1024,42,5.26,.112,731+i,[120+i*2,81+i*2,49+i*2],.112,beam=True)
    for dest,source in zip(beams,row):
        dest[i*50:i*50+50]=np.pad(source,((4,4),(0,0),(0,0)),mode='edge')
for dest in beams:dest[250:]=dest[249:250]
store('beam',beams)
