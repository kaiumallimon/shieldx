#!/usr/bin/env python3
"""Generate native splash assets from assets/svgs/shieldx-mark.svg.

The mark sits inside a padded viewBox so Android 12+ circular splash
masking does not cut the shield.
"""
import os, re, subprocess, tempfile
SRC = "assets/svgs/shieldx-mark.svg"
inner = re.search(r"<svg[^>]*>(.*)</svg>", open(SRC).read(), re.S).group(1)
# 112-unit mark inside a 180-unit canvas: shield is ~62% of the image.
PADDED = f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="-34 -34 180 180">{inner}</svg>'

def render(path, size):
    os.makedirs(os.path.dirname(path), exist_ok=True)
    with tempfile.NamedTemporaryFile("w", suffix=".svg") as tmp:
        tmp.write(PADDED)
        tmp.flush()
        subprocess.run(["rsvg-convert","-w",str(size),"-h",str(size),tmp.name,"-o",path],check=True)

for name, scale in [("mdpi",1),("hdpi",1.5),("xhdpi",2),("xxhdpi",3),("xxxhdpi",4)]:
    render(f"android/app/src/main/res/drawable-{name}/splash_icon.png", int(112*scale))
base="ios/Runner/Assets.xcassets/LaunchImage.imageset"
render(f"{base}/LaunchImage.png",112)
render(f"{base}/LaunchImage@2x.png",224)
render(f"{base}/LaunchImage@3x.png",336)
print("splash assets done")
