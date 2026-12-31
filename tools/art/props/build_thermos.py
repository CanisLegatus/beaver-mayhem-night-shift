import os,sys,math,bpy
sys.path.insert(0,os.path.dirname(__file__))
from build_tea import *
src=sys.argv[sys.argv.index('--')+2]
clear();bpy.ops.import_scene.gltf(filepath=src)
for name in ['Vacuum flask body','Vacuum flask screw cup']:
 bpy.data.objects.remove(bpy.data.objects[name],do_unlink=True)
paint=mat('Flask hammered sage enamel',(.14,.28,.21),.39,.12)
rim=mat('Flask nickel rolled rim',(.52,.45,.33),.40,.73)
rub=mat('Flask bakelite grip',(.038,.031,.023),.50)
base=(.28,.79,-.13)
pre_existing=set(bpy.context.scene.objects)
lathe('Vacuum flask body',[(.0,0),(.032,0),(.042,.006),(.046,.016),(.046,.025),(.044,.045),(.043,.16),(.041,.177),(.035,.191),(.030,.195),(.024,.195),(.0,.194)],paint,48,offset=base)
for y in [.012,.178]:
 r=.044 if y<.1 else .043
 lathe('Rolled alloy trim',[(r-.001,y),(r+.001,y+.002),(r+.001,y+.009),(r-.001,y+.011)],rim,48,offset=base)
lathe('Vacuum flask screw cup',[(.031,.185),(.044,.187),(.046,.191),(.046,.236),(.041,.245),(.0,.245)],rub,48,offset=base)
for i in range(24):
 a=i*2*pi/24
 tube('Cup grip flute',[(base[0]+.045*cos(a),base[1]+.200,base[2]+.045*sin(a)),(base[0]+.045*cos(a),base[1]+.231,base[2]+.045*sin(a))],[.002,.002],rub,8)
merge('Vintage flask assembly',[o for o in bpy.context.scene.objects if o not in pre_existing and o.type=='MESH'])
export('keeper-tea-utensils-r11.glb')
