# Hunter Sim changelog

Versions follow MAJOR.MINOR.PATCH: PATCH = bug fixes, MINOR = new features/content, MAJOR = 1.0 public release / breaking changes (saves).

## 0.10.2 — 2026-11-27
- **Saved cash is rescaled once for the new economy.** Cash saved under the old, higher pay is divided by 3 the first time you start 0.10.2, so the new guns and gear have to be earned. Everything you own is kept, and a message on the main menu shows the before and after.

## 0.10.1 — 2026-11-27
Everything from 0.10.0 below, plus:
- **Bobcats on Coyote Creek.** 14 bobcats join the coyotes, foxes and raccoons. They are rarer, silent, slower and warier to come to a call (they stalk in at a walk), and pay a little more. They walk, run, feed and look around, glow on thermal, and leave round cat tracks with no claw marks.

## 0.10.0 — 2026-11-27 (test build, not released)
- **New night map: Coyote Creek.** Rolling high-plains prairie with a creek, stock ponds and pine draws, and it is always night. Hunt coyotes, red foxes and raccoons. Coyotes yip and foxes bark in the dark.
- **Thermal optics.** A thermal rifle scope and a thermal monocular in the store. Press V while looking through one: warm animals glow white against a cold grey world, and a carcass slowly cools.
- **Predator calls.** A rabbit-distress mouth call, and an electronic caller you set down, walk away from and play from the remote, so predators come to the speaker instead of you.
- **Seven new guns.** AR-15 (.223, semi-auto), .22-250 varmint rifle, 6.5 Creedmoor, .30-06, .45-70 lever action, .50 cal muzzleloader and a scoped compound crossbow, each with its own ammunition.
- **More gear.** A 5-25x precision scope and a bipod (much steadier lying prone).
- **Holdover marks in every scope.** Tick marks under the crosshair labelled with the range (200, 300, 400...), worked out from the actual bullet and right at any zoom. Bow pins are labelled with their range.
- **Yards.** Distances are shown in yards by default (rangefinder, map, pins, scope marks, harvest card), with wind in mph and bullet speed in fps. Settings > Distances switches back to metres.
- **Harder to buy everything.** Harvest pay is roughly halved and store prices are up about 60%, with lots more to buy.
- **Hills are easier to climb.** Steep slopes slow you a little instead of a lot; only near-cliffs stop you.
- Belt slots 9 and 0 for the extra items.

## 0.9.2 — 2026-11-26
- **Other hunters in multiplayer look real now.** A friend's hunter is a realistic, motion-captured character in an olive field jacket, trousers and leather boots, wearing a blaze-orange cap and vest (replacing the old cartoon bodybuilder with painted-on clothes).
- **He holds what he's holding.** The rifle or shotgun is in both hands and moves with him: carried while walking and running, shouldered when he aims, held crouched and lying prone. Binoculars are held at the chest and raised to his eyes when he's glassing; bows, the revolver, calls and scent spray are in his hand too. His head and shoulders follow where he's looking.
- Fixed: other players never showed the rifle they were carrying (the game sent "weapon" instead of which weapon).

## 0.9.1 — 2026-11-26 (test build, not released)
- First attempt at re-dressing the multiplayer hunter; replaced by 0.9.2.

## 0.9.0 — 2026-11-26
- **Updates itself.** The main menu now checks the game's GitHub Releases page; when a newer version is out, click "Update now" and it downloads, installs and restarts. Your progress (cash, gear, trophies, settings) is kept, as always.
- **Graphics mode in Settings:** Normal, Simpler, Older PCs (OpenGL) or DirectX 12 - applies on the next start and is remembered. If you started the game with one of the "If it crashes - try Mode N" files, that mode is remembered automatically. New rescue file: "If it won't start - reset graphics mode".
- Older PCs (OpenGL) mode looks much closer to Normal now: distance haze instead of crisp, flat hills, and less washed-out ground.
- **Rocks are solid all the way through.** Before, a rock's collision was a shell of spheres hugging its surface, so big boulders were hollow inside: a herd could appear inside one and be trapped (the three elk stuck in a rock). Rocks are now filled completely, shaped to each model.
- Animals now have proper bodies (nose to rump, sized to the species) instead of a single point, so heads and rumps no longer poke into rocks, logs or trees, and turning on the spot can't swing them into one.
- Animals steer round boulders, logs and trees: they pick the shortest way round instead of turning one fixed way, and an animal that's getting nowhere gives up and heads off elsewhere instead of standing against a rock.
- Animals spawn with room for their whole body, so nothing starts inside a rock or tree.
- You can no longer walk through animals (alive or dead) or through other hunters, and herd animals don't walk through each other.
- **Animals that die in water float.** A carcass in a lake or pond rides at the surface and drifts to the nearest shallows, where you can wade out and harvest it. Before, it lay hidden underwater and could be out of reach. You get a message when it happens.
- Multiplayer: the Multiplayer screen now lists every way friends can reach you - same-house address, internet address (and whether your router opened the port), and your Tailscale address - with a "Copy my address" button. It recognises when your internet provider shares one address between homes (carrier-grade NAT), where direct connections can't work, and points you to Tailscale. Step-by-step Tailscale setup is in the README. Clearer advice when joining fails.

## 0.8.1 — 2026-11-17
- Friends in multiplayer are now proper animated hunters instead of a figure made of simple shapes: a rigged character in a blaze-orange vest and cap, olive jacket, pants and boots, with a rifle slung on the back. They idle, walk, jog, sprint, crouch and creep, lie prone with the rifle forward, and turn their head to look up and down. (Character and animations: Quaternius, CC0.)

## 0.8.0 — 2026-11-17
- **Co-op multiplayer (first version).** Hunt the same reserve with up to 7 friends: Multiplayer on the main menu → Host, or type the host's address and Join. Everyone keeps their own cash, gear and trophies.
- The host's game runs the animals, the time of day, the weather and the wind; joined players see the same herds move, hear the same calls and alarm snorts, and find the same blood trails and tracks.
- Animals see, hear and smell every hunter, not just the host.
- Your friends show up as hunters in blaze orange with their name above them (and on the map), standing, walking, crouched or lying prone. You hear their shots from where they fire.
- Shots, wounds and kills are shared; only the hunter who hit an animal first can harvest it, and the money goes into their own save.
- Chat with T. Only the host can rest or move the clock on; in a multiplayer hunt the game does not pause.
- Hosting asks your router to open the port by itself (UPnP). If that fails, see the readme for port forwarding or a free virtual LAN.

## 0.7.0 — 2026-11-17
- Everything that should be solid now is: tree trunks and young trees, boulders (shaped to each rock), stumps, fallen logs and driftwood, the lodge (walls, roof, chimney, porch posts and rails, firewood stack, table, barrels, crates), camp tents, fire rings and log seats, and hunting towers (legs, bracing, ladder, platform, walls and roof). Bullets and arrows stop on them with dust or rock chips; you and the animals walk around them.
- Low things (small rocks, stumps and logs under knee height) can be stepped over, and you can walk up the steps onto the lodge porch.
- A tent stops you walking through it and hides you from animals, but a bullet goes through the canvas.
- Solid things block an animal's view: hide behind a boulder, a building or (lying down) a log.
- Frame-rate fix: V-Sync used to drop the game to 30 fps whenever a frame took a little longer than 1/60 s. The new default "Smooth" V-Sync has no tearing and no drop — dense forest on Cascade Valley goes from about 30 to about 50 fps on a GTX 1660. Choose V-Sync in Settings.
- Distant animals you cannot see update less often, freeing processor time.
- Fixed: animals could walk through rocks; you could squeeze into the gap between two boulders; the "Press E to climb down" hint stayed up after you climbed down.

## 0.6.2 — 2026-11-17
- Boulders and young trees are now solid. Bullets and arrows stop on them with a puff of rock dust, and you and the animals walk around them instead of through them. Low rocks can still be stepped over.
- Animals can no longer see you through a boulder, so hiding behind rocks now works as cover.

## 0.6.1 — 2026-11-17
- Deer antlers are now generated by the game: forked racks for black-tailed and mule deer, typical tined racks for white-tails, from spikes on young bucks to 10-pointers. This replaces a model that was licensed for non-commercial use only, so every asset in the game now allows commercial use.
- Antler points now match what you see on the head.
- Fixed rocks, trees and props floating (or sinking) by up to 3 m on steep mountain slopes, mostly on Granite Peaks. The game now reads ground height from the drawn terrain, so animals' and your feet also sit right on cliffs.
- Added THIRD_PARTY_LICENSES.txt (Godot Engine, Terrain3D).
- Version number shown on the main menu.

## 0.6.0 — 2026-11-17
- Three reserves: Cascade Valley, Granite Peaks, Loon Lake Lowlands; travel between them from any lodge.
- Log lodge with Outfitter store, Loadout, Trophy Room, Rest & Travel; two tent camps and four climbable hunting towers per reserve.
- New weapons: .300 Magnum rifle, 12 GA pump shotgun (buckshot/slugs), .357 revolver, compound and recurve bows. New gear: long-range scope, rangefinder binoculars, deer/elk/turkey calls, scent spray, camo, ghillie, soft boots, shooting sticks.
- Wild turkey; species variants (mule deer, whitetail, Rocky Mountain elk, grizzly); daily feed/drink/rest routines; animals answer calls.
- Optional OpenTrack webcam head tracking.
- Dynamic sky (sunrise, clouds, stars, moon), ten ground textures, wildflowers, logs and driftwood.
- Fixes: harvesting on slopes, carcasses frozen standing, smeared Granite cliffs.

## 0.5.0 — 2026-11-15
- Coastal reserve layout with lakes, creek and trails; water shader; Roosevelt elk and black bear; real animal recordings; Scout handheld device.

## 0.4.0 — 2026-11-14
- Scout handheld, real sound recordings, calmer deer senses.

## 0.3.0 — 2026-11-14
- Track reading, grass, time-of-day settings, share zip.

## 0.2.0 — 2026-11-14
- Moved to Godot 4 + Terrain3D for realistic visuals; gameplay ported.

## 0.1.0 — 2026-11-13
- First playable browser prototype.
