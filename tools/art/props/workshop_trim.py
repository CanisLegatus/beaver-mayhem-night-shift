"""Low-poly lathe profiles layered into existing workshop batches, in GLTF y-up coordinates."""
import numpy as np
from audit_islands import array

def workshop_trim(g,b,append_view):
 parts={}
 def lathe(key,at,axis,profile,sides=20):
  axis=np.array(axis,float);axis/=np.linalg.norm(axis);aux=np.array([0,1,0]) if abs(axis[1])<.9 else np.array([0,0,1]);right=np.cross(aux,axis);right/=np.linalg.norm(right);up=np.cross(axis,right)
  vp=[];vn=[];uv=[];ff=[];at=np.array(at)
  for t,(d,r) in enumerate(profile):
   span=np.subtract(profile[min(t+1,len(profile)-1)],profile[max(0,t-1)])
   for i in range(sides+1):
    theta=i*2*np.pi/sides;rad=np.cos(theta)*right+np.sin(theta)*up
    no=span[0]*rad-span[1]*axis;no/=max(np.linalg.norm(no),1e-8)
    vp.append(at+d*axis+r*rad);vn.append(no);uv.append((i/sides,t/(len(profile)-1)))
    if i<sides and t<len(profile)-1:
     j=t*(sides+1)+i;ff.extend([j,j+1,j+sides+1,j+1,j+sides+2,j+sides+1])
  parts.setdefault(key,[]).append((vp,vn,uv,ff))
 for at,xz in [((-5.305,.907,1.687),(.736,.678)),((-5.041,.907,1.979),(.755,-.655))]:
  axis=np.array([xz[0],.025,xz[1]]);axis/=np.linalg.norm(axis)
  lathe('blue',at,axis,[(-.102,.003),(-.10,.014),(-.086,.034),(-.062,.048),(-.040,.054),(-.014,.055),(-.006,.052)],24)
  lathe('brass',at,axis,[(-.019,.051),(-.016,.054),(-.012,.056),(-.007,.056),(-.002,.053),(.001,.049)],24)
  lathe('dark',at,axis,[(-.027,.052),(-.025,.0545),(-.021,.0545),(-.019,.052)],24)
 # Visible angled square-shoulder brass pins through the two steel aprons, countersunk rims on the tabletop.
 for x in [-6.13,-5.85,-5.57]:
  for z in [-.443,.34]:
   lathe('brass',(x,.9345,z),(0,1,0),[(-.001,.008),(.0003,.012),(.0014,.0115),(.0027,.009),(.0029,.0001)],12)
 # Vise thumbscrew handle tips and stamped silver jaw ribs.
 for z in [.337,.351,.365]:
  lathe('steel',(-5.747,1.052,z),(1,0,0),[(0,.0001),(.001,.002),(.153,.002),(.154,.0001)],8)
 append_parts(g,b,append_view,parts)

def append_parts(g,b,append_view,parts):
 for k,items in parts.items():
  m=next(x for x in g['meshes'] if x['name']==k);q=m['primitives'][0];attrs=q['attributes']
  ids=[attrs['POSITION'],attrs['NORMAL'],attrs['TEXCOORD_0'],q['indices']]
  original=[array(g,b,i).copy() for i in ids];base=len(original[0]);attrs_add=[[],[],[],[]]
  for pt,no,uv,faces in items:
   for j,d in enumerate((pt,no,uv)):attrs_add[j].extend(d)
   attrs_add[3].extend((np.asarray(faces)+base).tolist());base+=len(pt)
  for j,idx in enumerate(ids):
   acc=g['accessors'][idx];old=original[j];new=np.concatenate((old,np.asarray(attrs_add[j],dtype=old.dtype).reshape(-1,old.shape[1])),axis=0)
   view=append_view(g,b,new.tobytes());g['bufferViews'][view]['target']=34963 if j==3 else 34962
   acc.update({'bufferView':view,'count':len(new)});acc.pop('byteOffset',None)
   if 'min' in acc:acc['min']=new.min(0).tolist();acc['max']=new.max(0).tolist()
