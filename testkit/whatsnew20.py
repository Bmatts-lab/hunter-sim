from PIL import Image, ImageDraw, ImageFont
import glob, os
A='E:/Claude/hunter-godot/testkit/at/'
def cam(p):                       # just the picture out of the viewer
    im=Image.open(p).convert('RGB'); w,h=im.size; return im.crop((int(w*.139),int(h*.062),int(w*.861),int(h*.872)))
def full(p): return Image.open(p).convert('RGB')
N=A+'trailcam_reserve_northwoods/'
T=[('Trail cameras: who walks by at night',cam(N+'c3_pic_1.png')),('... and in the evening',cam(N+'c3_pic_2.png')),
('Late season, with snow on the ground',full(A+'winter_reserve_northwoods/b3_puffs.png')),('Tracks you can follow in the snow',full(A+'winter_reserve_northwoods/b2_tracks_near.png')),
('A buck rub: fresh, and a big buck',full(A+'rut_reserve_cascade/a2_rub_read.png')),('Rattling antlers bring in bucks in the rut',full(A+'rut_reserve_northwoods/a1_rattle_use.png'))]
W,H=960,540; f=ImageFont.truetype('C:/Windows/Fonts/segoeuib.ttf',26); o=Image.new('RGB',(W*2+12,(H+52)*3),(18,24,22)); d=ImageDraw.Draw(o)
for i,(t,im) in enumerate(T):
    x=(i%2)*(W+12); y=(i//2)*(H+52); w,h=im.size; k=max(W/w,H/h); im=im.resize((round(w*k),round(h*k)),Image.LANCZOS); im=im.crop(((im.width-W)//2,(im.height-H)//2,(im.width-W)//2+W,(im.height-H)//2+H))
    o.paste(im,(x,y+44)); d.text((x+10,y+6),t,font=f,fill=(232,163,61))
o.save('E:/Claude/hunter-godot/screenshots/v0.20.0/whats-new.jpg',quality=87); o.resize((1160,1066)).save('E:/Claude/hunter-godot/testkit/a.jpg'); print('ok')
