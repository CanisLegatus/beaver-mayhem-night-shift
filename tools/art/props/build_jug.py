import os,sys,math,bpy
sys.path.insert(0,os.path.dirname(__file__))
from build_tea import *
src=sys.argv[sys.argv.index('--')+2]
clear()
bpy.ops.import_scene.gltf(filepath=src)
objects={o.name:o for o in bpy.context.scene.objects}
for o in bpy.context.scene.objects:print('ORIGINAL',o.name,o.type)
root=objects['Jug'];liquid=objects['Liquid'];oldlabel=objects['Bottling label'];labelmat=oldlabel.data.materials[0]
for name in ['Batched Tank closure','Continuous Blow Molded Shell','Bottling label']:
 bpy.data.objects.remove(objects[name],do_unlink=True)
pet=mat('Molded cyan PET',(.28,.52,.57),.22,0,.60);capmat=mat('Blue HDPE closure',(.17,.30,.45),.44);neckmat=mat('Pale cyan carry grip',(.25,.55,.57),.43)
# Subtle recessed reinforcement bands physically integrated in the shell.
profile=[(0.,.002),(.064,.002),(.077,.006),(.085,.012),(.087,.020),(.085,.032)]
for y in [.051,.100,.149,.198,.247]:
 profile.extend([(.086,y-.012),(.089,y-.006),(.089,y),(.086,y+.007),(.085,y+.013)])
profile +=[(.085,.266),(.081,.277),(.068,.292),(.050,.308),(.036,.318),(.031,.325),(.030,.339),(.026,.342),(.024,.340),(.024,.325)]
shell=lathe('Continuous Blow Molded Shell',profile,pet,64,4,.88);shell.parent=root
# curved label conforms to continuous central surface, no detached rectangle.
verts=[];faces=[];uv=[]
# Follow every molded groove under the paper (1mm adhesive clearance);
# consistent UV winding makes the print readable from the exterior.
y0,y1=.116,.194
ys=sorted(set([y0,y1]+[y for r,y in profile if y0<y<y1]))
def skin_radius(y):
 for i in range(len(profile)-1):
  r0,h0=profile[i];r1,h1=profile[i+1]
  if h0<=y<=h1 and h1>h0:return r0+(r1-r0)*(y-h0)/(h1-h0)
 return .085
N=24;V=len(ys)
for i in range(N+1):
 a=math.radians(56+i*68/N);k=(abs(cos(a))**4+abs(sin(a))**4)**(-.25)
 for y in ys:
  r=skin_radius(y)+.001
  verts.append((r*cos(a)*k,y,r*sin(a)*k*.88))
for i in range(N):
 for j in range(V-1):
  q=i*V+j
  faces.append((q,q+1,q+V+1,q+V))
  u=1-i/N;un=1-(i+1)/N
  v=(ys[j]-y0)/(y1-y0);vn=(ys[j+1]-y0)/(y1-y0)
  uv.append(((u,v),(u,vn),(un,vn),(un,v)))
label=mesh('Bottling label',verts,faces,labelmat,uv);label.parent=root
# Molded carry handle thick web, stationary with jug body, unscrewed cap independent.
grip=[(.027,.325,0),(.049,.343,0),(.076,.345,0),(.093,.336,0),(.100,.317,0),(.094,.298,0),(.077,.291,0),(.066,.293,0),(.056,.302,0)]
pts,rad=smooth_path(grip,[.007,.008,.009,.009,.009,.008,.008,.007,.007])
handle=tube('Integrated carry eye',pts,rad,neckmat,20,1.15);handle.parent=root
seal=lathe('Neck collar',[(.026,.321),(.036,.321),(.036,.328),(.025,.330)],neckmat,48);seal.parent=root
cap=lathe('Batched Tank closure',[(.023,.336),(.033,.336),(.035,.342),(.035,.363),(.031,.368),(.0,.368)],capmat,48)
# Join knurling to closure, not to shell.
ribs=[]
for i in range(36):
 a=2*pi*i/36
 p=(.0345*cos(a),.345,.0345*sin(a));q=(.0345*cos(a),.360,.0345*sin(a));ribs.append(tube('Cap grip rib',[p,q],[.0018,.0018],capmat,8))
cap=merge('Batched Tank closure',[cap]+ribs);cap.parent=root
wm=liquid.data.materials[0];ps=wm.node_tree.nodes.get('Principled BSDF');ps.inputs['Base Color'].default_value=(.57,.74,.76,1);ps.inputs['Alpha'].default_value=.40;ps.inputs['Roughness'].default_value=.17
export('jug.glb')
