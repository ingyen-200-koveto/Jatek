# Csigaszedő (Snail Pickers)

A first-person co-op game for 1–4 players. After spring rain a team of pickers goes out from dusk until 1 am to pick snails into buckets by headlamp, and sells the night's catch to the buyer by weight. Between nights the team comes home to its own snail base.

Made with **Godot 4.8** (GDScript, Forward+). Everything in it is made for this project: the characters (built by script in Blender), the plants and props (built in code), the shaders, the sound effects (synthesised) and the music (composed note by note, rendered with FluidSynth).

## Playing

| | |
|---|---|
| WASD / left stick | walk |
| mouse / right stick | look |
| E / left click / A | pick up a snail and keep it, eat a mushroom, open things, hand the bucket in |
| F / Y | headlamp |
| Ctrl / C / left stick press | careful steps (you never tread on a snail) |
| Shift / LB | run (snails pull in, and you squash more of them) |
| G / RB | wave |
| V / D-pad down | talk (with push-to-talk) |
| Esc / Start | pause |

Every snail can go in the bucket. A snail you step on is lost and spoils the night's goal.

## Places

The host picks where the team goes. New places are bought with the team's money; one has to be found.

* **Bükkös-dűlő** (forest edge): the meadow by the village where it starts.
* **Öreg bükkös** (old beech wood, 6 000 Ft): huge beeches, a stream with a footbridge, mossy logs and the ruin of a forester's house. Darker, more snails, and the left-coiled "snail king".
* **Nádas-mocsár** (reed marsh, 14 000 Ft): a boardwalk through the reeds to a bird hide, mist and frogs. Off the boardwalk the water slows you down; great pond snails and red ramshorns live at the pool edges.
* **Titkos pince** (secret cellar): open the hatch in the forester's ruin to find it. Vaulted passages, an old wine gallery, a root cellar, a spring and a cave. No rain and no moon, only your headlamp; cellar glass snails live here.

Every place has deep mud patches that hold your boots.

## Mushrooms

Four kinds of mushroom come up at night and grow while it rains. A ripe one can be eaten for a short power:

* **Csigaszem** (Snail-eye): snails nearby glow faintly, even in the grass.
* **Csalogató** (Lurecap): snails come out around you and crawl your way.
* **Pihelépés** (Featherstep): you can't squash a snail and they don't hide from you.
* **Esőhívás** (Raincaller): calls a downpour for everyone, and more snails come out. Only outdoors.

The mushrooms are made up. The game says so the first time you eat one: never eat a wild mushroom an expert hasn't identified.

## The base

Between nights the team is at home:

* **Garden** (bought once each): lettuce bed, rain barrel, compost heap, greenhouse. Lettuce feeds the kept snails; fed pairs have young.
* **Caravan**: the rare snails you find (albino, left-coiled, water snails, glass and golden snails) go home here instead of into the bucket, into terrariums and an aquarium. Keep them, or sell them to a collector.
* **Team, gear and shop**: buckets, picking tools, headlamp, boots and coat.
* **Walk**: the "Walk" button leaves the team panel so you can walk about the yard and into the caravan (bench, kitchen, logbook, the tanks on the counter). E on the map board, the shed, the garden or the tanks opens that tab; Esc goes back. Everyone sees who is walking where.

Characters blink, glance about, and move their mouths (lips, teeth, tongue) with the player's voice-chat level.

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
* `--map=szel|erdo|mocsar|pince`: the place for `--auto`
* `--solo --home --tab=team|garden|tanks|shop`: open the base on a tab
* `--rain=0.8`: set the rain
* `--fx=eye|lure|feather|rain`: start with a mushroom power
* `--eat_test=90`: eat the nearest ripe mushroom after 90 frames (headless check)
* `--auto --loop=erdo,mocsar,pince`: a short night on each place in turn, through the end screen and home (headless check)
* `--k=0.7`: start at 70% of the night
* `--lamp`: start with the headlamp on
* `--pose=x,z,yaw,pitch`: put the player somewhere
* `--shot=file.png --shot_at=90`: save a screenshot after 90 frames
* `--host` / `--join=127.0.0.1`: two-window network test (`--autoplay` makes a window pick and sell by itself)
* `--end_at=20`: end the night after 20 seconds
* `--lang=hu|en`: choose the language
* `--solo --roam=x,z,yaw[,pitch]`: walk about the base from there (`--walk_in` walks straight ahead)
* `--face=0..3 --face_mouth=mosoly|vigyor|o --talk=0..1`: one character's face up close, mouth held open by the amount (`--talk=2` chatters)
* `--voice_test`: send a hummed test tone on voice chat and print what arrives

## Licences

* Fonts: Fredoka and Nunito, SIL Open Font License (`assets/fonts/OFL-*.txt`)
* FluidR3_GM soundfont (used to render the music): MIT
* Everything else: made for this game
