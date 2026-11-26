# Hunter Sim: itch.io page kit

Copy each block into the matching box on itch.io (Dashboard → Create new project).
Images to upload are in this folder: `cover.png` (cover image) and `screenshots\`.

---

## Basic settings

| Field | What to enter |
|---|---|
| Title | Hunter Sim |
| Project URL | hunter-sim (gives you yourname.itch.io/hunter-sim) |
| Short description / tagline | Quiet, realistic big-game hunting across three wild North American reserves. |
| Classification | Games |
| Kind of project | Downloadable |
| Release status | In development (early access) |
| Pricing | **No payments** for free, or **Donate** to let people tip (see "Money" below) |
| Uploads | `HunterSim-v0.8.1-windows.zip`, tick **Windows** |
| Genre | Simulation |
| Tags | hunting, simulation, open-world, first-person, realistic, nature, singleplayer, multiplayer, co-op, 3d |
| AI generation disclosure | Yes. Say that code and design were made with AI assistance (Claude), and that the 3D models, textures and sounds are credited third-party assets |
| App store links | leave empty |
| Custom noun | leave empty |
| Community | Comments (lets players report bugs on the page) |
| Visibility | Draft while you set up → **Public** when ready (or **Restricted** for a private link) |

---

## Description (paste into the Description box)

**Hunter Sim** is a slow, realistic hunting game. You read the wind, follow tracks, glass meadows at first light and close the distance on animals that can see, hear and smell you.

There are no missions and no timers. Pick a reserve, walk out of the lodge and hunt.

### Three reserves
- **Cascade Valley**: Pacific Northwest coast. Black-tailed deer, Roosevelt elk, black bear and wild turkey among fir timber, river meadows, two lakes and a driftwood beach.
- **Granite Peaks**: Rocky Mountain high country. Mule deer, Rocky Mountain elk, grizzly and black bear under snow-capped summits.
- **Loon Lake Lowlands**: Northwoods lake country. White-tailed deer, black bear, elk and turkey in spruce bogs and along shorelines.

### Real hunting
- **Wind and scent.** Animals smell you downwind. They see movement and hear footsteps, and a message tells you why one bolted.
- **Daily rhythm.** Deer and elk feed in the open at dawn and dusk, go to water mid-morning, and bed in the timber at midday.
- **Tracking.** Read prints and follow a fresh trail across the reserve.
- **Calls.** Use the deer bleat, the elk bugle or the turkey gobble, then sit still and see who comes in.
- **Ballistics.** Bullets drop and slow down, scopes are zeroed, and shot placement matters. Wounded game must be tracked down.

### Lodge and gear
- Earn money for every clean harvest. Trophy-class animals pay more.
- **Weapons:** .243 and .300 Magnum rifles, 12-gauge pump (buckshot or slugs), .357 revolver, compound and recurve bows.
- **Gear:** scopes, rangefinder binoculars, calls, scent spray, camo, a ghillie suit, quiet boots and shooting sticks.
- **Trophy room:** every animal you take is saved.
- **Places to hunt from:** outpost camps with fast travel, and hunting towers you can climb.

### Atmosphere
- Full day and night cycle with sunrise, stars and a moon.
- Morning mist, drifting clouds, wildflowers and real field recordings of elk, coyotes, wolves, owls and more.
- Optional **webcam head tracking** through OpenTrack (free).

### Early access
**Co-op:** hunt the same reserve with up to 7 friends (host & join by address; the readme explains internet play).

This is an early build made by one person. Weather is on the way. Bug reports in the comments are very welcome.

**System requirements:** Windows 10/11 64-bit, GTX 1060 / 1660-class graphics card or better, 8 GB RAM, 2 GB disk space.

**How to install:** unzip the whole folder, then run HunterSim.exe. If Windows SmartScreen appears, click *More info → Run anyway*. Your progress is saved separately and survives updates.

All 3D model, texture and sound credits are in CREDITS.md inside the download.

---

## Money: free, donations, or paid

On the project page, under **Pricing**:
- **No payments**: completely free.
- **Donate** (recommended to start): the game is free, and players see an optional "Support the developer" box. Set the suggested donation to $3–5.
- **Paid**, with "Let people pay more than the minimum" ticked: a minimum price such as $4.99. Players can still pay more.

Before money can come in, fill in **Settings → Payouts** (PayPal or Stripe) and the **tax interview**. itch.io asks for this the first time you turn on payments. Only you can do this step.

In **Settings → Revenue sharing** you choose how much itch.io keeps: 0–100%, default 10%. Payment processor fees are about 3–5% on top.

All assets in the game allow commercial use. The one non-commercial model, the buck antlers, was replaced in v0.6.1 with antlers built into the game itself.

---

## Upload steps (one-time)

1. Make a free account at itch.io and verify your email.
2. Dashboard → **Create new project**. Fill in the settings and description above.
3. **Uploads**: click "Upload files" and pick `E:\Claude\hunter-godot\HunterSim-v0.8.1-windows.zip`. Tick the **Windows** platform icon next to it.
4. **Cover image**: `store\cover.png` (630×500).
5. **Screenshots**: everything in `store\screenshots\`.
6. Save as **Draft** and use "View page" to check it. Then switch Visibility to **Public** and save. The link to share is `https://<your-username>.itch.io/hunter-sim`.

### Updating later
Bump the version (for example 0.6.2), run `Build Share Zip.bat`, then on the project's **Edit** page upload the new zip and delete the old one. Players' saves are kept.

---

## Steam (later)

- Sign up at partner.steamgames.com with identity, tax and bank details, and pay $100 per game. You get the $100 back once the game has earned $1,000.
- Valve reviews the build and the store page (a few days each). The store page must be public as "Coming Soon" for at least 2 weeks before launch.
- Steam needs: capsule images in several sizes, at least 5 screenshots, a trailer (recommended), and content descriptors (realistic violence toward animals).
- A Steam game can be free or paid, but has no "donate" button. Paid on Steam (with free on itch) is a common setup.

## About the name
"Hunter Sim" is your choice. Be aware that Nacon sells a game called "Hunting Simulator". Using the full name "Hunter Sim", not "Hunting Simulator", and an original logo keeps it distinct.
