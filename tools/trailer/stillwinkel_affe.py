"""Blender -b --factory-startup --python tools/trailer/stillwinkel_affe.py"""
import sys
sys.dont_write_bytecode=True
from pathlib import Path
sys.path.insert(0, str(Path(__file__).resolve().parent))
from schlacht_nah import bpy, T, F, export
import tiere_clips as clips
import numpy as np

fig=T.figur_bauen("affe")
sk=fig.sk
points,_=F.punkte(fig.koerper)
x,y,z=points.T
palette=np.array([F.srgb(T.FARBEN[k]) for k in ("af_fell","af_hell","af_gesicht")])
colors=palette[[T.affe_ton(v.co) for v in fig.koerper.data.vertices]]
shade=1.+.22*F.rauschen(x*93,y*118,z*148,3)+.09*F.rauschen(x*38,y*40,z*25,4)
F.farbe_setzen(fig.koerper,colors*shade[:,None])
for m in fig.koerper.data.materials:
    m.node_tree.nodes.get('Principled BSDF').inputs['Base Color'].default_value=(1,1,1,1)
sk.animation_data_create()
action=bpy.data.actions.new("Frucht")
sk.animation_data.action=action
bpy.context.scene.render.fps=30
for frame in range(61):
    p=clips.a_fressen(fig,"affe",frame,60)
    p.boden=False
    fig.setzen(p)
    if not frame:
        pts=fig.punkte()
        print("bounds",pts.min(axis=0),pts.max(axis=0))
        for bone in sk.pose.bones:
            print(bone.name,bone.head[:])
    for bone in sk.pose.bones:
        bone.keyframe_insert("rotation_quaternion",frame=frame)
    sk.pose.bones["hips"].keyframe_insert("location",frame=frame)
sk.animation_data.action=None
track=sk.animation_data.nla_tracks.new()
track.name="Frucht"
track.strips.new("Frucht",0,action)
export("affe_ast.glb",[sk,*fig.objekte.values()],True)
