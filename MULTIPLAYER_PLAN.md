# Hunter Sim — co-op multiplayer plan

Goal: 2–8 friends hunt the same reserve together. Each player keeps their own save (cash, gear, trophies).

## Connection
- Godot ENet (UDP), default port **24565**. One player **hosts**, the others **join** by IP address.
- Host tries **UPnP** (built into Godot) to open the port on their router automatically and shows the address to share.
- If UPnP fails: forward UDP 24565 on the router, or all players join the same free virtual LAN
  (ZeroTier / Tailscale / Radmin VPN) and use that address. Same-house LAN works directly.
- Steam networking can replace this later if the game goes on Steam.

## Who runs what
| Thing | Runs on | Others get |
|---|---|---|
| World (terrain, trees, rocks, buildings) | everyone | built from the same reserve seed, identical |
| Time of day, clouds, wind | host | state every 2 s |
| Animals (AI, senses, herds, spawning) | host | id + position/heading/speed/state at 10 Hz (2 Hz far away), spawn/despawn events |
| Animal senses | host | — (they react to every hunter: sight, sound, scent per player) |
| Your hunter (movement, stance, gear) | you | position/look/stance/item at 15 Hz |
| Shots | shooter | gunshot sound/noise to everyone; hits on animals reported to host, host applies the wound |
| Deaths | host | dead + death pose |
| Harvest | the hunter who first hit it | trophy + cash go to that player's own save; carcass removed for all |
| Blood, tracks | host events / each client from animal movement | — |
| Rest (skip time), travel to another reserve | host only | follow the host |

## Status (v0.8.0)
Stages 1–3 are in and pass the two-copy test (host + guest on one PC, 127.0.0.1) on Loon Lake and Granite Peaks:
connect, version check, reserve switch, avatars with names, time/weather/wind, 150–190 animals streamed and moving,
guest shoots → host kills → guest harvests and is paid → carcass removed for both, chat, clean leave.
v0.8.1: other hunters are a rigged CC0 character (Quaternius Universal Base Characters, Superhero Male) dressed in
code (vertex colours from each vertex's main bone: orange vest and cap, olive jacket, pants, boots; cap brim and rifle
on BoneAttachment3D), animated with the Quaternius Universal Animation Library (Idle, Walk, Jog_Fwd, Sprint,
Crouch_Idle/Fwd; prone = Pistol_Aim_Neutral with the body tipped flat; head follows the look pitch).
Still to do: a real test over the internet with a friend, rejoin after a dropped connection, Steam networking if the
game goes on Steam. The free animation pack has no crawl clip, so moving while prone slides the prone pose.

## Stages
1. **Core**: Multiplayer menu (name, Host, Join, address), connect, client loads the host's reserve,
   other hunters appear (simple blaze-orange avatar + name tag), time/weather/wind follow the host, chat (T).
2. **Animals**: host-authoritative herds, client puppets with smoothing, senses use all hunters.
3. **Hunting together**: shots, hits, kills, harvest ownership, blood, tracks, calls, alarm sounds, map markers for friends.
4. **Polish**: rigged hunter model with walk/crouch/prone animation (CC0), disconnect/rejoin handling,
   two-copy automated test (`autotest mp_host` / `mp_client` on 127.0.0.1).
