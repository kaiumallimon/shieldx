#!/usr/bin/env python3
"""Generate native splash assets from assets/svgs/shieldx-mark.svg."""
import os, subprocess
SRC = "assets/svgs/shieldx-mark.svg"
def render(path, size):
    os.makedirs(os.path.dirname(path), exist_ok=True)
    subprocess.run(["rsvg-convert","-w",str(size),"-h",str(size),SRC,"-o",path],check=True)
# Android: 168dp mark per density
for name, scale in [("mdpi",1),("hdpi",1.5),("xhdpi",2),("xxhdpi",3),("xxxhdpi",4)]:
    render(f"android/app/src/main/res/drawable-{name}/splash_icon.png", int(168*scale))
# iOS LaunchImage 168pt
base="ios/Runner/Assets.xcassets/LaunchImage.imageset"
render(f"{base}/LaunchImage.png",168)
render(f"{base}/LaunchImage@2x.png",336)
render(f"{base}/LaunchImage@3x.png",504)
print("splash assets done")
