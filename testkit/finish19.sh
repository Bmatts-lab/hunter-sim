cd /e/Claude/hunter-godot; K=/e/Claude/hunter-godot/testkit
python - <<'E'
import sys; sys.path.insert(0, r'E:\Claude\hunter-godot\testkit')
from pl import F
g = F('game.gd')
g.rep('''	if _writer >= 0: WorkerThreadPool.wait_for_task_completion(_writer); _writer = -1
	if now: _write_safely(p, JSON.stringify(w))
	else: _writer = WorkerThreadPool.add_task(func(): _write_safely(p, JSON.stringify(w)))          # turning it into text takes longer than writing it
''', '''	if now:
		if _writer >= 0: WorkerThreadPool.wait_for_task_completion(_writer); _writer = -1
		_queued = []; _write_safely(p, JSON.stringify(w)); return
	if _writer >= 0 and not WorkerThreadPool.is_task_completed(_writer): _queued = [p, w]; return          # still busy with the last one: this one goes next
	_write_later(p, w)

var _queued := []
func _write_later(p: String, w: Dictionary) -> void:
	if _writer >= 0: WorkerThreadPool.wait_for_task_completion(_writer)
	_writer = WorkerThreadPool.add_task(func(): _write_safely(p, JSON.stringify(w)))          # turning it into text takes longer than writing it
''')
g.rep('''func forget_worlds() -> void:
''', '''func forget_worlds() -> void:
	_queued = []
''')
g.rep('''func _process(dt: float) -> void:
''', '''func _process(dt: float) -> void:
	if _queued.size() and WorkerThreadPool.is_task_completed(_writer):
		var q := _queued; _queued = []; _write_later(q[0], q[1])
''')
g.rep('''	_writer = -1; _photo_job = -1
''', '''	_writer = -1; _photo_job = -1
	if _queued.size(): _write_safely(_queued[0], JSON.stringify(_queued[1])); _queued = []
''')
g.save()
s = open(r'E:\Claude\hunter-godot\testkit\build_release.sh', encoding='utf-8').read().split('\n')
for i, x in enumerate(s):
    if x.startswith('for t in "'): s[i] = 'for t in "guide reserve=cascade" "bucks reserve=northwoods" "pad reserve=cascade" "lessons reserve=cascade" "peace reserve=granite" "hunt reserve=cascade" "savefile reserve=cascade" "keep reserve=northwoods world_dir=$(cygpath -m $(mktemp -d /e/Claude/hunter-godot/testkit/at/world.XXXX))"; do bash $S/suite.sh "$t" 2>&1 | cut -c1-260 | sed "s/^/EXE /"; done'
open(r'E:\Claude\hunter-godot\testkit\build_release.sh', 'w', encoding='utf-8', newline='\n').write('\n'.join(s))
E
[ $? = 0 ] || { echo "patch failed"; exit 1; }
git add -A; git commit -qm "Saving never waits for the save before it; loading leaves every animal where it was

Co-Authored-By: Claude Code <noreply@anthropic.com>"
bash $K/s3.sh > $K/s3.txt 2>&1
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
# the report waits until the usage window has started over
while [ $(date -u +%H%M) -lt 1942 ]; do sleep 30; done; echo READY
