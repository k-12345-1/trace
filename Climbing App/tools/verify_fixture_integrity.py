"""Portable fixture/film smoke checks; does NOT execute the Swift pipeline."""
from pathlib import Path
import json
import math
import shutil
import subprocess
from PIL import Image

app = Path(__file__).resolve().parents[1]
root = app / "Climbing AppTests" / "Fixtures"
for p in sorted(root.glob("*.jpg")):
    with Image.open(p) as im:
        im.verify()
    with Image.open(p) as im:
        print("WALL", p.name, im.size)
for name in ("sample0", "realclimb", "climb0514", "katie0672", "katie0673", "katie0674", "katie0675", "katie0676"):
    frames = json.loads((root / (name + ".json")).read_text())
    times = [f["time"] for f in frames]
    assert len(times) > 1 and times == sorted(times)
    assert all(math.isfinite(t) for t in times)
    print("POSE", name, "frames", len(frames), "duration", round(times[-1] - times[0], 2),
          "COM present", sum(f.get("com") is not None for f in frames))
if shutil.which("ffmpeg"):
    for video in (app.parent / "docs/sample/climb.mp4", root / "climber.mp4"):
        subprocess.run(["ffmpeg", "-v", "error", "-i", str(video), "-f", "null", "-"], check=True)
        print("VIDEO", video.name, "decode: PASS")
else:
    print("VIDEO: skipped (ffmpeg missing)")
