"""Makes the website's music: an MP3 of every track in assets/music/ (every browser,
old iPads too, plays MP3; not all of them play OGG), named by its contents so browsers
never keep an old copy, plus music/tracks.json (track name -> file) for play/music.js.
Needs ffmpeg. Usage: python3 website/web_music.py build/play
"""
import glob
import hashlib
import json
import os
import subprocess
import sys

out = os.path.join(sys.argv[1], "music")
os.makedirs(out, exist_ok=True)
tracks = {}
for ogg in sorted(glob.glob("assets/music/*.ogg")):
    name = os.path.splitext(os.path.basename(ogg))[0]
    tmp = os.path.join(out, name + ".tmp.mp3")
    subprocess.run(["ffmpeg", "-loglevel", "error", "-y", "-i", ogg, "-vn", "-ac", "2",
                    "-ar", "44100", "-b:a", "128k", "-map_metadata", "-1", tmp], check=True)
    digest = hashlib.sha1(open(tmp, "rb").read()).hexdigest()[:10]
    file = "%s-%s.mp3" % (name, digest)
    os.replace(tmp, os.path.join(out, file))
    tracks[name] = file
with open(os.path.join(out, "tracks.json"), "w") as f:
    json.dump(tracks, f)
print("Music for the website: %s" % ", ".join(sorted(tracks)))
