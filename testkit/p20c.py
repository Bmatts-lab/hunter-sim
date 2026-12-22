import sys, re; sys.path.insert(0, r'E:\Claude\hunter-godot\testkit')
from pl import F
h = F('hud.gd')
h.rep('toast.offset_left = -w * 0.5; toast.offset_right = w * 0.5; toast.reset_size()', 'toast.offset_left = -w * 0.5; toast.offset_right = w * 0.5; toast.offset_bottom = toast.offset_top')
h.rep('''	_backed(prompt); _backed(toast); _backed(status_lbl)
''', '''	_backed(prompt); _backed(toast); _backed(status_lbl); toast.modulate.a = 0.0
''')
h.rep('''	var title := HBoxContainer.new(); title.alignment = BoxContainer.ALIGNMENT_CENTER; v.add_child(title)
''', '''	var title := HBoxContainer.new(); title.alignment = BoxContainer.ALIGNMENT_CENTER; v.add_child(title); menu_title = title
''')
h.rep('''bank_lbl.visible = p == menu_main; sub_lbl''', '''bank_lbl.visible = p == menu_main; menu_title.visible = p == menu_main or root.size.y > 800.0; sub_lbl''')
h.rep('var menu_credits: RichTextLabel\n', 'var menu_credits: RichTextLabel\nvar menu_title: Control\n')
h.save()
c = F('catalog.gd')
c.rep('score * 1.15', 'score * 1.0')
for a, b in [('AR-15 .223 Semi-Auto', '.223 Semi-Auto Rifle'), ('"slot": "AR-15"', '"slot": ".223 Semi"')]: c.rep(a, b)
c.s = c.s.replace('143 gr ELD-X', '143 gr Hunting').replace('V-Max', 'Varmint').replace('AR-15', 'semi-auto')
c.save()
print('brand words left:', sorted(set(re.findall(r'Hornady|Remington|Winchester|Marlin|AR-15|ELD|V-Max|Nosler|Leupold|Vortex|Ruger|Glock|Colt|Mossberg|Federal|Hoyt|Mathews', c.s))))
t = F('autotest.gd'); print('tests naming the old gun:', t.s.count('AR-15'))

R = 'E:/Claude/hunter-godot/'
def doc(p, pairs):
    s = open(R + p, encoding='utf-8', newline='').read()
    for a, b in pairs:
        assert s.count(a) == 1, (p, s.count(a), a[:70]); s = s.replace(a, b)
    open(R + p, 'w', encoding='utf-8', newline='').write(s)
doc('CHANGELOG.md', [('## 0.19.0 — 2026-12-22\n', '''## 0.19.0 — 2026-12-22
- **Better bucks.** Most bucks are grown now: about four in five have 8 points or more, and only one in fourteen is a spike or a fork. A buck's age shows. A yearling is slim, a grown buck has a thick neck and a deep chest, and an old one carries heavy antlers with long tines, up to 14 points. The bucks on a reserve you have already hunted are redrawn once, right where they stand (not the ones you have shot).
- **Fawns, calves and cubs.** About half the does and sows, and some cow elk, have young that stay close by. They are protected, and so is a sow with cubs: the warden takes the animal and fines you. The binoculars say what is protected. The young don't count as game.
- **Your first hunt, guided.** A guide leads new hunters from the lodge door to a harvest: the wind, a quiet approach, the binoculars, the shot, the blood trail. It starts by itself on your very first hunt, and any time under Safety lessons.
- **Bigger text,** in Settings: Large or Extra large, for everything on the screen. Messages now sit on a dark strip, so you can read them against the sky.
- **Colors for color blindness,** in Settings: blood is blue instead of red.
''')])
doc('README - How to play.txt', [('Walk and watch (no gun)\n', '''Easier to see (main menu > Settings)
  - Text size: Normal, Large or Extra large. Colors: "Easy to tell apart" makes blood blue instead of red.

Your first hunt
  - A guide walks you through your very first hunt, one step at a time. To do it again: Safety lessons > Your first hunt.
    To send the guide away: quick menu (G or wheel click) > Leave the guide.

Bucks, and what is protected
  - A buck's build and antlers show his age. The old ones, 5 years and up, carry the heaviest racks and pay the most.
  - Fawns, calves and cubs are protected, and so is a sow with cubs. Shoot one and the warden fines you. The binoculars
    tell you before you make the mistake.

Walk and watch (no gun)
'''), ('.223 AR-15 and .22-250', '.223 semi-auto and .22-250')])
