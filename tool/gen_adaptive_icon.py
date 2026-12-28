import subprocess, pathlib
# White shield (from shieldx-icon.svg group) on transparent, padded into
# the adaptive-icon safe zone (center 66 of 108dp).
shield = '<path fill="#FFFFFF" fill-rule="evenodd" d="M56 8C60 8 64 11 71 14C78 17 86 19 94 21C99 22 101 25 101 30V47C101 72 86 92 61 104Q56 106.5 51 104C26 92 11 72 11 47V30C11 25 13 22 18 21C26 19 34 17 41 14C48 11 52 8 56 8ZM51.5 58.037A11 11 0 1 1 60.5 58.037V70Q60.5 73 57.5 73H54.5Q51.5 73 51.5 70Z"/>'
# shield bbox approx x 11..101 (90), y 8..106.5 (98.5); scale to 52dp tall in 108 canvas
scale = 52 / 98.5
tx = 54 - (56 * scale)
ty = 54 - (57.25 * scale)
svg = f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 108 108"><g transform="translate({tx:.2f} {ty:.2f}) scale({scale:.4f})">{shield}</g></svg>'
pathlib.Path('/tmp/ic_foreground.svg').write_text(svg)
for d, size in [('mdpi',108),('hdpi',162),('xhdpi',216),('xxhdpi',324),('xxxhdpi',432)]:
    subprocess.run(['rsvg-convert','-w',str(size),'-h',str(size),'/tmp/ic_foreground.svg','-o',f'android/app/src/main/res/mipmap-{d}/ic_launcher_foreground.png'],check=True)
print('foreground done')
