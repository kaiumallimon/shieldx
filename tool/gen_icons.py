import json, subprocess, pathlib
# Full-bleed blue background with the white shield scaled down and
# centered, so launchers/iOS masks never crop it and it does not fill
# the whole tile.
shield = '<path fill="#FFFFFF" fill-rule="evenodd" d="M56 8C60 8 64 11 71 14C78 17 86 19 94 21C99 22 101 25 101 30V47C101 72 86 92 61 104Q56 106.5 51 104C26 92 11 72 11 47V30C11 25 13 22 18 21C26 19 34 17 41 14C48 11 52 8 56 8ZM51.5 58.037A11 11 0 1 1 60.5 58.037V70Q60.5 73 57.5 73H54.5Q51.5 73 51.5 70Z"/>'
scale = 150 / 98.5  # shield ~150 tall in a 256 canvas
tx = 128 - 56 * scale
ty = 128 - 57.25 * scale
svg = (f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 256 256">'
       f'<rect width="256" height="256" fill="#007AFF"/>'
       f'<g transform="translate({tx:.2f} {ty:.2f}) scale({scale:.4f})">{shield}</g></svg>')
pathlib.Path('/tmp/ic_full.svg').write_text(svg)
for d, size in [('mdpi',48),('hdpi',72),('xhdpi',96),('xxhdpi',144),('xxxhdpi',192)]:
    subprocess.run(['rsvg-convert','-w',str(size),'-h',str(size),'/tmp/ic_full.svg','-o',f'android/app/src/main/res/mipmap-{d}/ic_launcher.png'],check=True)
base = pathlib.Path('ios/Runner/Assets.xcassets/AppIcon.appiconset')
data = json.loads((base/'Contents.json').read_text())
for img in data['images']:
    name = img.get('filename')
    if not name: continue
    size = int(float(img['size'].split('x')[0]) * int(img['scale'][0]))
    subprocess.run(['rsvg-convert','-w',str(size),'-h',str(size),'/tmp/ic_full.svg','-o',str(base/name)],check=True)
print('icons done')
