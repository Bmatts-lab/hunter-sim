import re
R="E:/Claude/hunter-godot/"
def rd(p): return open(R+p,encoding="utf-8",newline="").read()
def wr(p,s): open(R+p,"w",encoding="utf-8",newline="").write(s)
for p in ["project/project.godot","project/export_presets.cfg"]:
    s=rd(p); n=s.count("0.20.0"); s=s.replace("0.20.0","0.21.0"); wr(p,s); print(p,n)
p="README - How to play.txt"; s=rd(p); nl="\r\n" if "\r\n" in s else "\n"; s=s.replace("\r\n","\n")
def r(a,b):
    global s
    assert s.count(a)==1,(s.count(a),a); s=s.replace(a,b)
r("HUNTER SIM v0.20.0","HUNTER SIM v0.21.0")
r("  B            set up or pack up your ground blind, tree stand or trail camera\n","  B            set up or pack up your ground blind, tree stand, decoy or trail camera\n  P            let time pass while you sit still (any key stops it)\n")
r("  T            chat (multiplayer)\n","  T            talk to your partner (hunting alone) or chat (multiplayer)\n")
r("Safety lessons\n  - On the main menu:","""A hunting partner (when you hunt alone)
  - Main menu > Partner. Sam comes along, walks behind you and crouches when you crouch. Animals notice both of you.
  - Sam points out animals you may have missed, with the distance and direction.
  - Press T (or use the quick menu) to ask Sam to wait, to follow a blood trail with you, or to push the game toward you:
    look at the woods you want pushed, ask, and Sam walks round and comes back through them. Sit downwind and watch the edges.
  - Know where Sam is before you shoot. The screen warns you when Sam is in your line of fire. A shot that goes past Sam ends
    the day together. Sam takes a fifth of what a harvest pays.

Letting time pass
  - In a stand, in a blind or anywhere you sit still: press P. The hours run by in seconds. It stops when an animal comes
    into view, when Sam has something to say, at first light and when it gets too dark to shoot. Not in multiplayer hunts.

Goals
  - The lodge's Goals page lists 29 things to work toward, from your first harvest to ten clean shots in a row. Each pays a
    little, and enough of them earn you a better title. What you did before counts too.
  - After a harvest you can give the meat to a food pantry. It pays less, and the page keeps count of the meals.
    (Many states have real programs like this. Ask your state wildlife agency.)

Safety lessons
  - On the main menu:""")
r("    Rest & Travel, Trail Cameras.\n","    Rest & Travel, Trail Cameras, Goals.\n")
r("Trail cameras (from the outfitter, a set of four)\n","""Decoys (from the outfitter)
  - Set one out in the open with B, and pick it up with E. A doe decoy brings in bucks that see it, most of all in the rut. A
    hen decoy brings in toms. They keep their eyes on the decoy instead of on you. Sit downwind, 20 to 40 yards off.

Trail cameras (from the outfitter, a set of four)
""")
wr(p,s.replace("\n",nl))
p="CHANGELOG.md"; s=rd(p); nl="\r\n" if "\r\n" in s else "\n"; s=s.replace("\r\n","\n")
i=s.index("## 0.20.0")
s=s[:i]+"""## 0.21.0 — 2026-12-23
- **A hunting partner.** When you hunt alone, Sam can come along (main menu > Partner). Sam walks behind you, crouches when you do, rides a second quad, and points out animals you may have missed. Press T to ask Sam to wait, to follow a blood trail with you, or to walk round the far side of the woods and push the game toward you. The screen warns you when Sam is in your line of fire. Sam takes a fifth of what a harvest pays.
- **Let time pass.** Sitting in a stand or a blind, press P and the hours run by in seconds. It stops by itself when an animal comes into view, at first light, and when it gets too dark to shoot.
- **Goals.** A page at the lodge with 29 things to work toward, from your first harvest to ten clean shots in a row. Each pays a little, and enough of them earn you a better title. What is already in your log counts.
- **Give the meat to a food pantry** after a harvest. It pays less, and the Goals page keeps count of the meals.
- **Decoys.** A doe decoy brings in bucks that see it, most of all in the rut, and a hen decoy brings in toms. They watch the decoy instead of you.
- The harvest screen tells you when it is your best animal of its kind so far.

"""+s[i:]
wr(p,s.replace("\n",nl))
print("ok")
