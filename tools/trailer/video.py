"""Blender (Hintergrund) als Videowerkzeug, ffmpeg gibt es hier sonst nicht.

    blender --python video.py -- packen  <ordner> <muster> <ziel> <fps> alt [kbit] | gut [ton.wav]
    blender --python video.py -- lesen   <video> <ordner/praefix_> <fps> <anzahl>
"""
import glob, os, sys, traceback
import bpy

arg = sys.argv[sys.argv.index("--") + 1:]
log = open(os.path.join(arg[1] if arg[0] == "packen" else os.path.dirname(arg[2]), "video_%s.txt" % arg[0]), "a")
try:
    s = bpy.context.scene
    s.view_settings.view_transform = "Standard"
    s.sequence_editor_create()
    streifen = s.sequence_editor.strips
    r = s.render
    r.resolution_percentage = 100
    r.use_sequencer = True
    r.use_file_extension = True
    if arg[0] == "packen":
        ordner, muster, ziel, fps, art = arg[1:6]
        namen = sorted(os.path.basename(f) for f in glob.glob(os.path.join(ordner, muster)))
        st = streifen.new_image("bild", os.path.join(ordner, namen[0]), 1, 1)
        for n in namen[1:]:
            st.elements.append(n)
        e = st.elements[0]
        im = bpy.data.images.load(os.path.join(ordner, namen[0]))
        r.resolution_x, r.resolution_y = im.size
        st.frame_final_duration = len(namen)
        anzahl = len(namen)
        r.fps = int(fps)
        b = r.image_settings
        if hasattr(b, "media_type"):
            b.media_type = "VIDEO"
        b.file_format = "FFMPEG"
        f = r.ffmpeg
        if art == "alt":
            f.format = "MPEG1"
            f.codec = "MPEG1"
            f.constant_rate_factor = "NONE" if "NONE" in [i.identifier for i in f.bl_rna.properties["constant_rate_factor"].enum_items] else f.constant_rate_factor
            k = int(arg[6])
            f.video_bitrate, f.minrate, f.maxrate, f.buffersize = k, 0, k * 2, 224 + k // 8
            f.gopsize = 12
        else:
            f.format = "MPEG4"
            f.codec = "H264"
            f.constant_rate_factor = "HIGH"
            f.gopsize = 24
            if len(arg) > 6 and arg[6]:
                streifen.new_sound("ton", arg[6], 2, 1)
                f.audio_codec = "AAC"
                f.audio_bitrate = 160
                f.audio_mixrate = 48000
                f.audio_channels = "STEREO"
        r.filepath = ziel
        r.use_file_extension = False
    else:
        video, praefix, fps, anzahl = arg[1], arg[2], int(arg[3]), int(arg[4])
        st = streifen.new_movie("film", video, 1, 1)
        r.fps = fps
        r.resolution_x, r.resolution_y = st.elements[0].orig_width, st.elements[0].orig_height
        r.image_settings.file_format = "PNG"
        r.image_settings.color_mode = "RGB"
        r.image_settings.compression = 20
        r.filepath = praefix
        log.write("Streifen %d Bilder, %dx%d\n" % (st.frame_final_duration, r.resolution_x, r.resolution_y))
    s.frame_start, s.frame_end = 1, anzahl
    bpy.ops.render.render(animation=True)
    log.write("fertig %s %d\n" % (arg[0], anzahl))
except Exception:
    log.write("ABBRUCH\n" + traceback.format_exc())
log.close()
