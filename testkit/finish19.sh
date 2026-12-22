cd /e/Claude/hunter-godot; K=/e/Claude/hunter-godot/testkit
git add -A; git commit -qm "Loading a world never moves an animal more than a few steps

Co-Authored-By: Claude Code <noreply@anthropic.com>"
W() { cygpath -m $(mktemp -d $K/at/world.XXXX); }
(for r in northwoods granite cascade prairie northwoods northwoods; do bash $K/suite.sh "keep reserve=$r world_dir=$(W)"; done; bash $K/suite.sh "predators reserve=prairie" "bucks reserve=cascade" "hunt reserve=northwoods"; echo ALLDONE) > $K/s3.txt 2>&1
BAD=$(grep -E "CHECK FAIL|SCRIPT ERROR|Parse Error|TIMEOUT|exit [1-9]" $K/s3.txt | grep -v "'process_frame' on a base object" | cut -c1-300)
if [ -n "$BAD" ] || ! grep -q ALLDONE $K/s3.txt; then echo "NOT CLEAN, no build:"; echo "$BAD"
else
	echo "all tests clean"
	for f in windows macos; do [ -f HunterSim-v0.19.0-$f.zip ] && mv HunterSim-v0.19.0-$f.zip HunterSim-test-0.19.0-dec22b-$f.zip; done
	V=0.19.0 bash $K/build_release.sh > $K/b.txt 2>&1
	grep -E "EXE|exit|FAILS|normal|zip:|WARN|export:|\*Hunter|Done|BUILDDONE|syntax" $K/b.txt | cut -c1-250
	python - <<'E'
from PIL import Image, ImageDraw, ImageFont
A='E:/Claude/hunter-godot/testkit/at/'
T=[('A grown buck looks like one',A+'bucks_reserve_northwoods/a0_old_buck.png'),('Fawns and cubs stay with their mothers',A+'bucks_reserve_northwoods/a1_deer_young.png'),
('Your first hunt, guided',A+'guide_reserve_cascade/b0_guide_binos.png'),('Bigger text, if you want it',A+'guide_reserve_cascade/b1_text_huge_menu.png'),
('Every menu works with a game controller',A+'pad_reserve_cascade/95_pad_lodge.png'),('Walk and watch, with a camera instead of a gun',A+'peace_reserve_granite/97_finder.png')]
W,H=960,540; f=ImageFont.truetype('C:/Windows/Fonts/segoeuib.ttf',26); o=Image.new('RGB',(W*2+12,(H+52)*3),(18,24,22)); d=ImageDraw.Draw(o)
for i,(t,p) in enumerate(T):
    x=(i%2)*(W+12); y=(i//2)*(H+52); o.paste(Image.open(p).convert('RGB').resize((W,H),Image.LANCZOS),(x,y+44)); d.text((x+10,y+6),t,font=f,fill=(232,163,61))
o.save('E:/Claude/hunter-godot/screenshots/v0.19.0/whats-new.jpg',quality=86); o.resize((966,888)).save('E:/Claude/hunter-godot/testkit/a.jpg'); print('picture ok')
E
fi
echo READY
