import sys,glob
from PIL import Image
d,out=sys.argv[1],sys.argv[2]; pat=sys.argv[3] if len(sys.argv)>3 else 'ph_*.jpg'; c=int(sys.argv[4]) if len(sys.argv)>4 else 4
fs=sorted(glob.glob(d+'/'+pat)); W,H=(1920//c),int(1920//c*0.625)
o=Image.new('RGB',(W*c,H*((len(fs)+c-1)//c)))
for i,f in enumerate(fs):
    im=Image.open(f).convert('RGB').resize((W,H)); o.paste(im,((i%c)*W,(i//c)*H))
o.save(out,quality=86); print(o.size,len(fs))
