from pathlib import Path
from PIL import Image,ImageDraw
import json,math
root=Path(__file__).resolve().parents[1]
im=Image.new('RGB',(1024,1024),(59,72,82));d=ImageDraw.Draw(im)
for y in range(1024):
 t=y/1024;d.line((0,y,1024,y),fill=tuple(round(a+(b-a)*t) for a,b in zip((106,119,128),(49,62,72))))
d.arc((188,150,836,798),155,385,fill=(129,223,208),width=26)
d.line([(311,613),(363,476),(642,476),(704,613)],fill=(242,245,245),width=26,joint='curve')
d.rounded_rectangle((276,597,748,743),radius=43,outline=(242,245,245),width=25)
d.line((334,656,392,656),fill=(242,245,245),width=21)
d.line((632,656,690,656),fill=(242,245,245),width=21)
d.line((315,742,315,774),fill=(242,245,245),width=25)
d.line((708,742,708,774),fill=(242,245,245),width=25)
for density,size in [('mdpi',48),('hdpi',72),('xhdpi',96),('xxhdpi',144),('xxxhdpi',192)]:
 im.resize((size,size),Image.Resampling.LANCZOS).save(root/f'android/app/src/main/res/mipmap-{density}/ic_launcher.png')
p=root/'ios/Runner/Assets.xcassets/AppIcon.appiconset'
for item in json.loads((p/'Contents.json').read_text())['images']:
 if 'filename' not in item:continue
 size=round(float(item['size'].split('x')[0])*float(item['scale'].replace('x','')))
 im.resize((size,size),Image.Resampling.LANCZOS).save(p/item['filename'])
im.save(root/'assets/images/app-icon.png')
