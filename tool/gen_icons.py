import json, subprocess, pathlib
for d,size in [('mdpi',48),('hdpi',72),('xhdpi',96),('xxhdpi',144),('xxxhdpi',192)]:
    subprocess.run(['rsvg-convert','-w',str(size),'-h',str(size),'assets/svgs/shieldx-icon.svg','-o',f'android/app/src/main/res/mipmap-{d}/ic_launcher.png'],check=True)
base=pathlib.Path('ios/Runner/Assets.xcassets/AppIcon.appiconset')
data=json.loads((base/'Contents.json').read_text())
for img in data['images']:
    name=img.get('filename')
    if not name: continue
    size=int(float(img['size'].split('x')[0])*int(img['scale'][0]))
    subprocess.run(['rsvg-convert','-w',str(size),'-h',str(size),'assets/svgs/shieldx-icon.svg','-o',str(base/name)],check=True)
print('icons done')
