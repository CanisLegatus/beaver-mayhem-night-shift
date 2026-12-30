import os, json, struct, numpy as np
from pathlib import Path
from scipy.sparse import coo_matrix
from scipy.sparse.csgraph import connected_components
def read(p):
 b=p.read_bytes();s=struct.unpack_from('<I',b,12)[0];return json.loads(b[20:20+s]),bytearray(b[28+s:])
def array(g,b,i):
 a=g['accessors'][i];v=g['bufferViews'][a['bufferView']];n={'VEC3':3,'VEC4':4,'VEC2':2,'SCALAR':1,'MAT4':16}[a['type']];dt={5126:'<f4',5125:'<u4',5123:'<u2',5121:'u1',5120:'i1',5122:'<i2'}[a['componentType']];d=np.dtype(dt).itemsize
 return np.ndarray((a['count'],n),dt,buffer=b,offset=v.get('byteOffset',0)+a.get('byteOffset',0),strides=(v.get('byteStride',n*d),d))
def islands(p,tri):
 _,r=np.unique(np.round(p,5),axis=0,return_inverse=True);e=r[tri].reshape(-1,3);from scipy.sparse import coo_matrix
 A=coo_matrix((np.ones(e.size),(e.ravel(),np.roll(e,1,axis=1).ravel())),shape=(r.max()+1,)*2)
 _,c=connected_components(A,directed=False);v=c[r];return [np.flatnonzero(v==i) for i in np.unique(v)]
if __name__=='__main__':
 p=next(Path('../../base').rglob('workshop-r13.glb'));g,b=read(p)
 for i,m in enumerate(g['meshes']):
  q=m['primitives'][0];v=array(g,b,q['attributes']['POSITION']);tri=array(g,b,q['indices']);qv=islands(v,tri);print(i,m['name'],len(qv),[(len(k),np.round((v[k].min(0)+v[k].max(0))*.5,2).tolist(),np.round(np.ptp(v[k],axis=0),2).tolist()) for k in sorted(qv,key=len,reverse=True)[:5]])
