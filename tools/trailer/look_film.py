"""Apply the trailer's look in one MPEG-1 pass, from the original render frames.

python -B tools/trailer/look_film.py build/studio/v3/cut .preview9/fee5final \
    .preview9/battle7 build/studio/r1/lage.json build/studio/v11
python -B tools/trailer/look_film.py --battle .preview9/battle10 build/studio/v13
"""
import json
from concurrent.futures import ProcessPoolExecutor
from itertools import islice
from pathlib import Path
import subprocess
import sys
from PIL import Image
from look import klein_bild, KLEIN, GROSS


def frame(job):
    files, position = job
    with Image.open(files[0]) as first:
        picture = first
        if len(files) == 2:
            with Image.open(files[1]) as second:
                picture = Image.blend(first, second, .5)
        return klein_bild(picture, position).tobytes()


def film(cut, fairy, battle, sun, out):
    out.mkdir(exist_ok=True, parents=True)
    positions = {row[0]:row for row in json.loads(sun.read_text())} if sun else {}
    shots = [(p,) for p in sorted(cut.glob("????.png"))] if cut else []
    start = 0 if cut else 3663  # same grain seed at 02:32.625 in both exports
    for folder in ((fairy, battle) if fairy else (battle,)):
        samples = sorted(folder.glob("????.jpg"))
        assert samples and len(samples) % 2 == 0
        assert all(int(p.stem)==i for i,p in enumerate(samples))
        shots.extend(zip(samples[::2], samples[1::2]))
    jobs = iter((files, positions.get(i, (i,999,999,0))) for i,files in enumerate(shots,start))
    ff = ["ffmpeg","-v","error","-nostdin","-y"]
    mpeg = out / "film.mpg"
    with ProcessPoolExecutor(12) as pool, subprocess.Popen(ff+[
        "-f","rawvideo","-pix_fmt","rgb24","-s","%dx%d"%KLEIN,"-r","24","-i","pipe:0",
        "-c:v","mpeg1video","-b:v","3100k","-maxrate","6200k","-bufsize","611k",
        "-g","12","-pix_fmt","yuv420p",str(mpeg)],stdin=subprocess.PIPE) as encoder:
        count = 0
        while batch := list(islice(jobs, 144)):
            for rgb in pool.map(frame,batch):
                encoder.stdin.write(rgb)
                count += 1
            print(count, "of", len(shots), flush=True)
        # A forked worker may still hold the pipe open until its exit.
        pool.shutdown(wait=True)
        encoder.stdin.close()
        if encoder.wait():
            raise RuntimeError("MPEG-1 encoding failed")
    subprocess.run(ff+["-xerror","-i",str(mpeg),"-vf","scale=%d:%d:flags=lanczos,setsar=1,settb=1/24,setpts=N"%GROSS,
                       "-r","24","-c:v","libx264","-preset","fast","-crf","15","-g","24",
                       "-pix_fmt","yuv420p","-threads","10",str(out/"look.mp4")],check=True)


if __name__ == "__main__":
    if sys.argv[1] == "--battle":
        film(None, None, Path(sys.argv[2]), None, Path(sys.argv[3]))
    else:
        film(*map(Path,sys.argv[1:]))
