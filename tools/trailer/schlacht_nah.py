"""Blender -b --factory-startup --python tools/trailer/schlacht_nah.py
Build the two close-up assets from the local unit workshop.
"""
import math
import os
import sys
import types
from pathlib import Path
import bpy
import numpy as np
from mathutils import Vector

work = Path(__file__).resolve().parents[2] / "build/studio/einheiten"
dest = work / "out/trailer/modelle"
dest.mkdir(exist_ok=True, parents=True)
os.environ["EINHEITEN_AUSGABE"] = str(dest)
# The workshop is a Blender entry point. Load its definitions without running
# the sprite-sheet driver at the bottom of the file.
source = work / "einheit_bauen.py"
module = types.ModuleType("film_einheit")
module.__file__ = str(source)
sys.modules[module.__name__] = module
definitions, marker, _ = source.read_text().rpartition("\ntry:\n    os.makedirs(os.path.join(AUSGABE, 'werkbank')")
assert marker, "Check unit workshop entry point"
exec(compile(definitions, str(source), "exec"), module.__dict__)
import bewegung as B
import frau as F
import tiere as T
F.E = T.E = module.wolf_wild.E = module
bpy.ops.object.select_all(action="SELECT")
bpy.ops.object.delete()


def export(name, objects, animation=False):
    bpy.ops.object.select_all(action='DESELECT')
    for o in objects:
        o.hide_render = False
        o.select_set(True)
    bpy.ops.export_scene.gltf(filepath=str(dest / name), export_format="GLB",
        use_selection=True, export_animations=animation, export_animation_mode="NLA_TRACKS",
        export_force_sampling=True, export_skins=True, export_yup=True, export_morph=True,
        export_vertex_color="ACTIVE", export_all_vertex_colors=True)


def deer():
    # Build the actual rig, with darker pasterns and a soft, mottled coat.
    fig = T.figur_bauen("reh")
    points, _ = F.punkte(fig.koerper)
    x,y,z = points.T
    albedo = np.array([F.srgb(T.FARBEN[k]) for k in ("rh_fell","rh_hell","rh_spiegel","rh_dunkel")])
    colors = albedo[[T.hirsch_ton(v.co) for v in fig.koerper.data.vertices]]
    shade = .91 + .14*F.rauschen(x*36, y*23, z*58, 65) + .11*F.rauschen(x*140,y*170,z*220,3)
    shade *= 1-.40*np.exp(-((z-.915)/.082)**2-(x/.075)**2)
    shade *= 1-.45*np.exp(-((z-1.228)/.026)**2-((y+.656)/.036)**2)
    shade *= 1-.36*np.exp(-((z-.095)/.09)**2)
    F.farbe_setzen(fig.koerper, colors*shade[:,None])
    for m in fig.koerper.data.materials:
        m.node_tree.nodes.get('Principled BSDF').inputs['Base Color'].default_value=(1,1,1,1)
    sk = fig.sk
    sk.animation_data_create()
    action = bpy.data.actions.new("Flucht")
    sk.animation_data.action = action
    bpy.context.scene.render.fps=48
    for frame in range(25):
        phase = frame/24
        wave = math.sin(math.tau*phase)
        spec = {"chest":[(B.X,-5*wave)], "neck":[(B.X,-8+6*wave)],
                "head":[(B.X,5-3*wave)],"tail":[(B.X,58+14*wave)]}
        for suffix,lag in ((".L",0),(".R",.105)):
            spec["ear"+suffix]=[(B.X,22+10*math.sin(math.tau*(phase+lag)))]
            for front in (True,False):
                t=(phase+lag+(0 if front else .47))%1
                u=min(1.,t/.32)
                swing=max(0.,(t-.32)/.68)
                angle=-31+62*u-62*swing*swing*(3-2*swing)
                fold=math.sin(math.pi*swing)**2
                bends=(angle-13*fold,-17*fold,78*fold,29*fold) if front else (angle-26*fold,29*fold,33*fold,23*fold)
                for joint,bend in zip(("up","low","can","hoof"),bends):
                    spec[("f_" if front else "h_")+joint+suffix]=[(B.X,bend)]
        spec["hoch"]=.083*max(0.,math.sin(math.tau*(phase-.28)))**2
        fig.setzen(B.P(spec))
        for bone in sk.pose.bones:
            bone.keyframe_insert("rotation_quaternion",frame=frame)
        sk.pose.bones["hips"].keyframe_insert("location",frame=frame)
    sk.animation_data.action=None
    track=sk.animation_data.nla_tracks.new()
    track.name="Flucht"
    track.strips.new("Flucht",0,action)
    export("reh_flucht.glb",[sk,*fig.objekte.values()],True)


def hand(side):
    # The same skin field, nails and proportions as the Brave, with the
    # wrist as origin. Deform its continuous surface around each finger joint.
    tone=types.SimpleNamespace(haut="#B4713F",haut_rot="#98442e")
    F.DAUMEN=[(.012,.018,.010),(.046,.044,.017),(.076,.060,.019),(.09,.073,.021)]
    axes=np.array([[0,1,0],[-side,0,0],[0,0,-1.]])
    scale=1.13
    ob=F.hand_bauen(-side,tone,lambda s:[None,None,Vector((0,0,0))],
                    lambda s:(axes[0],axes[2],axes[1]),nagel='#cc8d68',nagel_lang=.001,groesse=scale,ziel=19000)
    ob.name="Greifhand"
    for m in ob.data.materials:
        m.node_tree.nodes.get('Principled BSDF').inputs['Base Color'].default_value=(1,1,1,1)
    # The hidden wrist end tapers inside the bracer when the wrist bends.
    for v in ob.data.vertices:
        if v.co.y<-.001:
            taper=max(.14,1.+(v.co.y+.001)*26)
            v.co.x*=taper
            v.co.z*=taper
            v.co.y=max(v.co.y,-.022)
    base=ob.shape_key_add(name="Basis")
    p=np.array([v.co[:] for v in base.data])@axes.T/scale
    a,b,c=p.T
    fingers=np.array([np.abs(b-f[1]-np.maximum(a-f[0],0)*f[5]) for f in F.FINGER]).argmin(axis=0)
    thumb=(b>.033+np.maximum(0,a-.09)*.15)&(c>.004)
    thumb |= (b>.044)
    def ease(u):
        v=np.clip(u,0,1)
        return v*v*(3-2*v)
    for k in range(1,6):
        w=k/5
        result=p.copy()
        for i,fg in enumerate(F.FINGER):
            start,lateral,segments,radius,_,spread=fg
            idx=(fingers==i)&(~thumb)
            q=p.copy()
            # Curl distal joints first, with a soft transition at each crease.
            for j,deg in ((2,49),(1,74),(0,60+2*i)):
                at=start+sum(segments[:j])
                ang=np.radians(deg)*ease(w*1.14-.037*(3-i))*ease((a-at+.009)/.018)
                dx,dz=q[:,0]-at,q[:,2].copy()
                q[:,0]=at+dx*np.cos(ang)-dz*np.sin(ang)
                q[:,2]=dx*np.sin(ang)+dz*np.cos(ang)
            q[:,1]-=np.maximum(a-start,0)*spread*w*.98
            result[idx]=q[idx]
        u=ease((a-.018)/.077)*w
        result[thumb,1]-=(.057*u**1.55)[thumb]
        result[thumb,2]+=(.037*u)[thumb]
        result[thumb,0]+=(.005*u)[thumb]
        shape=ob.shape_key_add(name="Griff%d"%k,from_mix=False)
        shape.data.foreach_set("co",np.asarray(result@axes*scale,dtype=np.float32).ravel())
    export("greifhand.glb" if side==1 else "stuetzhand.glb",[ob])


if __name__ == "__main__":
    deer()
    F.FINGER = [f[:4]+((0,0,0),f[5]*1.33) for f in F.FINGER]
    hand(1)
    hand(-1)
