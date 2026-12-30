"""Modelled drawer mouldings, brass escutcheons and tightly sewn leather welt. No extra batches."""
import numpy as np
from scipy.spatial import ConvexHull
from audit_islands import array,islands
from workshop_trim import append_parts

def trims(g,b,append_view):
 parts={}
 def attach(key,points,normals,uv,faces):
  parts.setdefault(key,[]).append((points,normals,uv,faces))
 def sweep(key,path,r,sides,face_normal,flat=1.):
  path=np.asarray(path);N=len(path);normal=np.array(face_normal,float);pt=[];no=[];uv=[];ff=[]
  for j,point in enumerate(path):
   tg=path[(j+1)%N]-path[j-1];tg=tg/np.linalg.norm(tg);lateral=np.cross(tg,normal);lateral/=np.linalg.norm(lateral)
   for i in range(sides):
    t=i*2*np.pi/sides
    n=normal*np.cos(t)+lateral*np.sin(t);pt.append(point+r*(flat*normal*np.cos(t)+lateral*np.sin(t)));no.append(n);uv.append((j/N,i/sides))
    a=j*sides+i;bb=j*sides+(i+1)%sides;c=((j+1)%N)*sides+i;d=((j+1)%N)*sides+(i+1)%sides;ff.extend([a,bb,c,bb,d,c])
  attach(key,pt,no,uv,ff)
 mesh=len(g['meshes']);wood=g['meshes'][1]['name'];brass=g['meshes'][3]['name'];leather=g['meshes'][4]['name']
 # Avoid the path of a hand or card. Escutcheons surround existing drawer handles, not UI labels.
 for x,ys,width in [(-.743,[.184,.339,.494,.649],.333),(.641,[.184,.339,.494],.497)]:
  for y in ys:
   local=[]
   for sx,sy,offset in [(1,1,0),(-1,1,90),(-1,-1,180),(1,-1,270)]:
    for i in range(4):
     t=np.deg2rad(offset+30*i);local.append([x+sx*(width/2-.019)+np.cos(t)*.019,y+sy*.042+np.sin(t)*.011,-3.589])
   sweep(wood,local,.0045,6,(0,0,1))
   ellipse=[[x+np.cos(i*np.pi/12)*.077,y+np.sin(i*np.pi/12)*.023,-3.576] for i in range(24)]
   sweep(brass,ellipse,.0028,6,(0,0,1),.7)
 # Recover actual envelope rather than approximating the seat with a square. Both welt loops
 # live on the leather itself; camera-facing back seam follows its actual side silhouette.
 q=g['meshes'][4]['primitives'][0];p=array(g,b,q['attributes']['POSITION'])
 for ix in islands(p,array(g,b,q['indices'])):
  raw=p[ix];d=np.ptp(raw,axis=0);plane=[0,2] if d[1]<d[2] else [0,1];drop=({0,1,2}-set(plane)).pop();xy=raw[:,plane]
  hull=ConvexHull(xy);ch=xy[hull.vertices];ctr=(np.max(ch,0)+np.min(ch,0))*.5
  pos=(raw[:,drop].max()+raw[:,drop].min())*.5
  # The upholstery turns a thin welt at the broad midsection, not around the outline of a floating plane.
  path=[]
  for pp in ch:
   el=[0.,0.,0.];el[plane[0]],el[plane[1]]=ctr+(pp-ctr)*.997;el[drop]=pos;path.append(el)
  n=np.eye(3)[drop];sweep(leather,path,.0036,7,n)
 append_parts(g,b,append_view,parts)
