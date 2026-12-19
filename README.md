# Csigaszedő (Snail Pickers)

A first-person co-op game for 1–4 players. After spring rain, a team of pickers walks the forest edge outside a Hungarian village from dusk until 1 am. They pick Roman snails into buckets, put back the small ones, and sell the night's catch to the buyer at the van by the road.

Made with **Godot 4.8** (GDScript, Forward+). Everything in it is made for this project: the characters (built by script in Blender), the plants and props (built in code), the shaders, the sound effects (synthesised) and the music (composed note by note, rendered with FluidSynth).

## Playing

| | |
|---|---|
| WASD / left stick | walk |
| mouse / right stick | look |
| E / left click / A | pick up a snail, put it in the bucket, hand the bucket in at the van |
| Q / B | put the snail back |
| R / right click / X | ring test (30 mm gauge) |
| F / Y | headlamp |
| Ctrl / C / left stick press | careful steps (you never tread on a snail) |
| Shift / LB | run (snails pull in, and you squash more of them) |
| G / RB | wave |
| Esc / Start | pause |

The rules come from the real Hungarian ones (19/2006 KvVM rendelet): only Roman snails (*Helix pomatia*) with a shell of at least 30 mm may be picked, and only from 1 April to 15 June. The buyer docks money for small snails and for grove snails (yellow, banded shells).

## Co-op

* **Steam:** with the GodotSteam extension installed (see below), "Host a team" opens a friends-only Steam lobby, and "Invite a friend" opens the Steam overlay. Friends join from the invite or the "Join game" button on the friends list.
* **Without Steam (LAN / direct IP):** "Host a team" opens UDP port 24567, and the lobby shows your address. The others choose "Join a team" and type that address.

The host is authoritative: the host decides which snails exist, who picked which one, what buckets hold, and the money. Team progress (cash, gear, level, season) is saved on the host. Clients reload their own save when they leave.

## Adding Steam (GodotSteam)

1. In the Godot editor, open AssetLib, search for **GodotSteam GDExtension 4.4+**, and install it. It goes into `addons/godotsteam`.
2. For development only: put a `steam_appid.txt` next to the project (or the exe) containing your App ID (480 = Spacewar for tests). Do not ship this file.
3. Set `STEAM_APP_ID` in `scripts/net.gd` to your App ID, or leave it at 0 to use the file or the Steam launch.

The game calls Steam only through `Engine.has_singleton("Steam")` and `ClassDB.instantiate("SteamMultiplayerPeer")`. Without the extension it compiles and runs exactly the same, using direct IP.

## Building assets

```
blender -b --factory-startup --python tools/blender/characters.py -- assets/characters/csigasz.glb
python3 tools/sounds.py assets/sounds
python3 tools/music.py && python3 tools/music.py --radio
```

## Test switches

Pass these after `--` on the command line:

* `--auto`: start a solo night
* `--k=0.7`: start at 70% of the night
* `--lamp`: start with the headlamp on
* `--pose=x,z,yaw,pitch`: put the player somewhere
* `--shot=file.png --shot_at=90`: save a screenshot after 90 frames
* `--host` / `--join=127.0.0.1`: two-window network test (`--autoplay` makes a window pick and sell by itself)
* `--end_at=20`: end the night after 20 seconds
* `--lang=hu|en`: choose the language

## Licences

* Fonts: Fredoka and Nunito, SIL Open Font License (`assets/fonts/OFL-*.txt`)
* FluidR3_GM soundfont (used to render the music): MIT
* Everything else: made for this game
