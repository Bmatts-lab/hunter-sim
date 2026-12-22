"""Contact sheet: python sheet.py out.jpg cols width img..."""
import sys
from PIL import Image, ImageDraw
out,cols,w=sys.argv[1],int(sys.argv[2]),int(sys.argv[3]); ims=[]
for p in sys.argv[4:]:
    im=Image.open(p).convert('RGB'); im=im.resize((w,int(im.height*w/im.width))); ImageDraw.Draw(im).text((6,4),p.replace('\\','/').split('/')[-1],fill=(255,255,0)); ims.append(im)
h=max(i.height for i in ims); rows=-(-len(ims)//cols)
s=Image.new('RGB',(cols*w,rows*h))
for i,im in enumerate(ims): s.paste(im,((i%cols)*w,(i//cols)*h))
s.save(out,quality=88)
