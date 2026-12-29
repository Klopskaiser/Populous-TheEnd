"""blender -b -noaudio --factory-startup --python-exit-code 1 -P tools/trailer/hirschkrieger_nah.py

Bake the game's stag warrior and its continuous motion curves for shots 9 and 10.
"""
from pathlib import Path
import runpy
import shutil
import sys

import bpy

root = Path(__file__).resolve().parents[2]
work = root / "build/studio/hirschkrieger"
dest = root / "build/studio/einheiten/out/nah"
work.mkdir(parents=True, exist_ok=True)
dest.mkdir(parents=True, exist_ok=True)
# The workshop writes its log and rig beside its sources. Keep them out of tools.
for source in (root / "tools/einheiten").glob("*.py"):
    shutil.copyfile(source, work / source.name)
sys.argv = [str(work / "einheit_bauen.py"), "--", "hirschkrieger", "bau"]
runpy.run_path(sys.argv[0], run_name="film_hirsch")
# The workshop logs exceptions instead of raising them. Never export a stale rig.
log = work / "bau_protokoll_hirschkrieger_bau.txt"
if not log.read_text(encoding="utf-8").rstrip().endswith("fertig"):
    raise RuntimeError(f"Hirschkrieger konnte nicht gebaut werden, siehe {log}")

import hirschkrieger as stag
import hirschkrieger_clips as clips
import echse_natur

fig = stag.laden()
for obj in fig.objekte.values():
    echse_natur.stammesfarbe_backen(obj, "#ffe4a3")
    material = obj.data.materials[0]
    material.node_tree.nodes.get("Principled BSDF").inputs["Base Color"].default_value = (1, 1, 1, 1)

sk = fig.sk
sk.animation_data_create()
bpy.context.scene.render.fps = 60
for name, length in (("stand", 1), ("walk", 40), ("punch", 48), ("kick", 48)):
    action = bpy.data.actions.new(name)
    sk.animation_data.action = action
    sample = getattr(clips, "c_" + name)
    for frame in range(length + 1):
        # The attack curves use tenths of a second. Disable the sprite cell
        # constraint so a reaching fist cannot shift the planted feet.
        pose = sample(fig, "hirschkrieger", frame / 6, length / 6)
        pose.passen = False
        fig.setzen(pose)
        for bone in sk.pose.bones:
            bone.keyframe_insert("rotation_quaternion", frame=frame)
        sk.pose.bones["hips"].keyframe_insert("location", frame=frame)
    sk.animation_data.action = None
    track = sk.animation_data.nla_tracks.new()
    track.name = name
    track.strips.new(name, 0, action)
    track.mute = True

for track in sk.animation_data.nla_tracks:
    track.mute = False
bpy.ops.object.select_all(action="DESELECT")
for obj in [sk, *fig.objekte.values()]:
    obj.hide_render = False
    obj.select_set(True)
bpy.ops.export_scene.gltf(
    filepath=str(dest / "hirschkrieger.glb"), export_format="GLB",
    use_selection=True, export_animations=True, export_animation_mode="NLA_TRACKS",
    export_force_sampling=True, export_vertex_color="ACTIVE", export_all_vertex_colors=True)
