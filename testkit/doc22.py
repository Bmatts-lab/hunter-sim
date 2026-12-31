def ed(p, pairs):
    s=open(p,encoding='utf-8').read()
    for a,b in pairs:
        assert a in s,(p,a[:60]); s=s.replace(a,b,1)
    open(p,'w',encoding='utf-8',newline='\n').write(s)
ed('CHANGELOG.md',[
 ('## 0.21.0 — 2026-12-23','## 0.21.0 — 2026-12-30'),
 ('- **Goals.** A page at the lodge with 31 things','- **Goals.** A page at the lodge with 33 things'),
 ('- The harvest screen tells you when it is your best animal of its kind so far.\n','''- **A trophy room you can walk into.** The lodge has a log hall with a fireplace and room for 35 mounts. The taxidermist on the Trophy Room page mounts animals from your log, old ones included: shoulder mounts with the antlers they really had, small animals on the cupboards, bears on stands. You pay once, and can take a mount down and hang it again for free. Look at one to read when, where and how you took it. Your best trophy photos hang by the door.
- **Better trophy photos.** The hunter and the animal move to a dry, level, open spot close by for the picture, and the camera looks for a side with no trunk, brush or branch in the way. Your hunter no longer disappears behind an elk or a bear.
- **The scope warns you.** Hold it on a protected animal, such as a fawn, a calf or a sow with cubs, and the screen says so, with the fine.
- **Animals slide down cliffs.** One that dies on a very steep slope slides and comes to rest further down, instead of lying on the cliff face.
- The harvest screen tells you when it is your best animal of its kind so far.
''')])
ed('README - How to play.txt',[
 ('lists 31 things','lists 33 things'),
 ('''  - The picture under the photo shows where your shot went in, what it passed through and how deep it got.
''','''  - The picture under the photo shows where your shot went in, what it passed through and how deep it got.

The trophy room
  - Lodge > Trophy Room > "Walk into the trophy room". It is on the main menu's Trophy Room page too.
  - The taxidermist on that page mounts animals from your log for a price. You pay once: a mount you take down hangs again
    for free. There is room for 35.
  - Inside, walk with the usual keys. Look at a mount to see when and how you took it: E shows its photo, B takes it down.
    Press E at the door or Esc to leave.
''')])
ed('project/CREDITS.md',[
 ('wooden_axe, ammo_box.','wooden_axe, ammo_box, sofa_02, ArmChair_01, lantern_chandelier_01, vintage_grandfather_clock_01, mantel_clock_01.')])
