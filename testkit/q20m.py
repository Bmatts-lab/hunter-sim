from pl import F
R = r'E:\Claude\hunter-godot'
# ---------------------------------------------------------------- version
f = F('project.godot', R + r'\project'); f.rep('config/version="0.19.0"', 'config/version="0.20.0"'); f.save()
f = F('export_presets.cfg', R + r'\project')
f.rep('version="0.19.0.0"', 'version="0.20.0.0"', 2); f.rep('version="0.19.0"', 'version="0.20.0"', 2); f.save()

# ---------------------------------------------------------------- changelog
f = F('CHANGELOG.md', R)
f.rep('## 0.19.0 — 2026-12-22\n', '''## 0.20.0 — 2026-12-23
- **Seasons.** Pick one beside Start Hunt, or change it in the middle of a hunt from the menu. *Early fall* is the game as you know it. *November, the rut:* grown bucks leave the herds and are on their feet all day, going from doe to doe. *Late season, snow:* snow lies on every reserve, it is cold, and deer feed through much of the day. In a multiplayer hunt everyone has the host's season.
- **Trail cameras.** A set of four from the outfitter. Strap one to a tree, or stand it on its stake, and it takes a picture of every animal that walks past, also while you sleep. Walk back to see them: the real animals of that reserve, in the light of that hour, black and white at night, with the time and temperature. The lodge has a page for each camera that shows at what hours they pass.
- **Buck rubs and scrapes.** Bucks tear the bark off trees and paw the ground bare. Read a rub or scrape the way you read tracks: how big the buck was, and how long ago. In the rut bucks keep coming back to scrapes, so one is a good place for a camera or a stand.
- **Grunt call and rattling antlers.** They bring in bucks, and work best by far in the rut. Rattling can bring a big one from 490 yards away. Your belt now shows only the calls that something on this reserve answers to.
- **Tracks in the snow** are easy to see and follow from a long way off. Everywhere else, prints are a little bigger, and they no longer vanish into sloping ground.
- **You can see them breathe** on cold mornings, and yourself too.
- **Fixed for "Older PCs (OpenGL)" mode: blood was never drawn there.** Now you can follow a blood trail in that mode too.
- Fixed: with the color setting that makes blood blue, it could turn red again a few steps away.
- Fixed: the guide for new hunters could send you in from the wrong side of the wind when there was water or a steep slope in the way.

## 0.19.0 — 2026-12-22
''')
f.save()

# ---------------------------------------------------------------- how to play
f = F('README - How to play.txt', R)
f.rep('HUNTER SIM v0.19.0 - early access', 'HUNTER SIM v0.20.0 - early access')
f.rep('  B            set up or pack up your ground blind or tree stand\n', '  B            set up or pack up your ground blind, tree stand or trail camera\n')
f.rep('down: blind or tree stand,', 'down: blind, stand or camera,')
f.rep('''Controls (keys and mouse)
''', '''Seasons (beside Start Hunt on the main menu; you can also change it in the middle of a hunt: Esc)
  Early fall           Mild. Elk bugle, deer keep to their feed, water and bedding.
  November, the rut    Bucks are on the move all day, looking for does. They come to grunts and rattling antlers.
  Late season, snow    Snow on the ground, and cold. Tracks are easy to follow, and deer feed through much of the day.

Controls (keys and mouse)
''')
f.rep('''Trophy photos
''', '''Trail cameras (from the outfitter, a set of four)
  - Stand against a tree, facing away from it or not, and press B: the camera is strapped to the side you stand on and looks
    out past you. Away from trees it goes on a stake and looks the way you look.
  - It takes a picture of every animal that walks past, up to about 18 yards, by day and by night, also while you sleep.
  - Press E beside it to look at the pictures, B to take it down. The lodge's Trail Cameras page keeps them all, and shows at
    what hours animals pass each place.
  - Good places: water, the edge of a meadow, and in the rut a scrape. They show on the map.

Rubs and scrapes
  - A rub is a tree with the bark torn off by antlers. A scrape is ground pawed bare beside a tree. Press E by one to read it.
  - In the rut, bucks keep checking the scrapes.

Trophy photos
''')
f.rep('Stand against a tree, facing away from it or not, and press B: the camera is strapped to the side you stand on and looks\n    out past you.', 'Stand right against a tree and press B: the camera is strapped to the side you stand on, and looks out past you.')
f.rep('''    Rest & Travel.
''', '''    Rest & Travel, Trail Cameras.
''')
f.rep('''  - Calls: select one, left click, then stay still.''', '''  - Your belt shows only the calls that something on this reserve answers to.
  - Grunt call and rattling antlers bring in bucks: very well in the rut, now and then at other times.
  - Calls: select one, left click, then stay still.''')
f.rep('''  - Dawn and dusk they feed in the open.''', '''  - In early fall: dawn and dusk they feed in the open.''')
f.save()

f = F('controls.gd'); f.rep('"name": "Set up or pack up the blind or tree stand"', '"name": "Set up or pack up a blind, tree stand or trail camera"'); f.save()
f = F('breath.gd'); f.rep('* 0.35 + 0.15 if cold <= COLD else 0.0', '* 0.45 + 0.2 if cold <= COLD else 0.0'); f.save()

# ---------------------------------------------------------------- two players: the season and the sign are the host's
f = F('autotest.gd')
i = f.s.index('func _mp_host() -> void:'); j = f.s.index('\n', i) + 1
f.s = f.s[:j] + '	Game.settings.season = "winter"                             # the guest must find himself in it too\n' + f.s[j:]
f.save()
print('ok')
