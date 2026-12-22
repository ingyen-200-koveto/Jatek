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

Every key can be rebound in Settings → Controls (the arrows and C stay as spares while they are free).

Every snail can go in the bucket. A snail you step on is lost and spoils the night's goal. Sprinting through mud can put you flat on your back, and a few snails fly out of the bucket; rubber boots help.

## The first night (tutorial)

`scripts/tutorial.gd` teaches a new picker on their first night, on a blue-pinned paper slip under the night's job: walk, headlamp, find a snail (a pencil-style ring and arrow mark the nearest one, or an arrow at the screen edge when it is behind you), pick it, keep it, pick five in all with careful steps, hand the bucket in at the van. Each step ticks itself off whenever it is done, in whatever order the player finds, with a chime; the hedgehog and the deer wait until the lesson is over, and the hints it already covers stay quiet. Esc → "Skip the tutorial" ends it; Settings → General → "First-night tutorial" brings it back for the next night. It runs per machine (`tutorial_done` in the settings), so a newcomer joining an experienced team gets it too; players with progress from before this version are marked done. Test runs only show it with `--tut`; `--tut_play` plays it through with real key presses (`--tut_hold=aim` stops in front of the first snail for screenshots), `--pause_at=N` presses Esc and `--skip_at=N` presses the skip button.

## Grandad's notebook (the story)

Grandad left you his caravan and his notebook. Its seven pages are the game's chapters, each with two or three tasks (hand in so many kilos, reach a place, keep rare snails, build in the garden, buy upgrades, meet nightly goals). When every task on a page is done, the team turns the page, takes a reward from grandad's tin and reads the next chapter: *The inheritance, A garden of our own, The old beech wood, Mud on your boots, What lies beneath, New wheels* and *The Snail Festival*. The notebook is the first tab at the base and lies on the table in the caravan; the main menu shows the page you're on. At the end the Golden Snail goes on the shelf and the season goes on.

## Places

The host picks where the team goes. New places are bought with the team's money; one has to be found.

* **Bükkös-dűlő** (forest edge): the meadow by the village where it starts.
* **Öreg bükkös** (old beech wood, 6 000 Ft): huge beeches, a stream with a footbridge, mossy logs and the ruin of a forester's house. Darker, more snails, and the left-coiled "snail king".
* **Nádas-mocsár** (reed marsh, 14 000 Ft): a boardwalk through the reeds to a bird hide, mist and frogs. Off the boardwalk the water slows you down; great pond snails and red ramshorns live at the pool edges.
* **Titkos pince** (secret cellar): open the hatch in the forester's ruin to find it. Vaulted passages, an old wine gallery, a root cellar, a spring and a cave. No rain and no moon, only your headlamp; cellar glass snails live here.

Every place has deep mud patches that hold your boots.

## The ground and what grows on it

`scripts/cover.gd` plants grass, tussocks, flowering stems, clover, daisies, dandelions, wood anemones, violets, moss and dead leaves in small patches on a plain grid. The patches know nothing about the place: `shaders/cover.gdshaderinc` reads maps of the land (what the ground is made of, how much room there is, the exact terrain heights) and decides plant by plant what stands where. Grass that has been walked on lies down the way the feet went and rises again over a few minutes (`World.step_at()`), so the way to the van becomes a path, and a deer that ran off with a bucket leaves a trail. `shaders/ground.gdshader` draws the soil under it: wheel ruts with tyre marks, boot prints, and water that stands at a level and fills whatever lies lower. The thickness follows the grass setting, the distance the view setting.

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
* **The Snail Bus**: from page 6 of the notebook the caravan can be traded for a painted old bus (45 000 Ft). It goes under a tarp, there's hammering, drilling and sparks, and the tarp flies off to a toot of the horn. Inside: the cab, a kitchen, a dinette with the notebook, a bed across the back, four terrariums on the counter and six places in the aquarium. You can walk round it and in.
* **Team, gear and shop**: buckets, picking tools, headlamp, boots and coat.
* **Walk**: the "Walk" button leaves the team panel so you can walk about the yard and into the caravan (bench, kitchen, logbook, the tanks on the counter). E on the map board, the shed, the garden or the tanks opens that tab; Esc goes back. Everyone sees who is walking where.

The shed is a workshop (bench and vice, a pegboard with painted tool outlines, a clamp lamp), and its shelves and pegs show the gear the team has bought. The buyer's van has a striped canopy, a hurricane lantern and a chalkboard with the day's price; the buyer has a line for every kind of hand-in.

## The deer, the snail rush and the night's titles

* **The deer**: a roe deer (sometimes a buck) comes out of the wood and goes for whoever carries the most snails far from the van. It sneaks up from behind (listen for a snapping twig); shine your lamp on it and it freezes, then bolts. If it gets the bucket, a few snails spill and it runs into the dark with the rest; chase it and it drops the bucket, or follow the marker to where it left it. No picking without a bucket. It can't carry off a handcart, only nose a few snails out of it.
* **Snail rush**: most nights, once, somewhere past the middle, the sky opens, lightning flashes and for 45 seconds far more snails crawl out around everyone.
* **Runs**: keep picking within five seconds of the last snail and a count pops up under the crosshair (×3 Nice!, ×5 Snail shower!, …).
* **Tonight's titles**: the end-of-night ticket hands out up to four funny titles from what each picker did: Snail Magnet, The Deer's Favourite, Shell Cruncher, Mud Wrestler, Lightning Hands, Mushroom Gourmet, The Tourist, Bucket Hunter, Big Trader.

## Awards

The team screen has an Awards tab with 22 personal awards (first snail, 100 and 1000 snails, 50 and 250 kg, nights, the snail king, a rare snail, falling in the mud, waving, the deer, a run of ten, snail rushes…). They are kept on the player's own computer in `user://awards.json`, whoever they pick with.

## Settings

* **General:** language (Hungarian, English, German, Spanish, French, Polish), mouse sensitivity, field of view, invert vertical look, head bob.
* **Graphics:** a preset (Low / Medium / High / Ultra, chosen from the GPU on first start) and each option on its own: display mode, window size, VSync, frame rate limit, render resolution (FSR), anti-aliasing, shadows, SSAO, glow, volumetric fog, view distance, grass density, brightness.
* **Controls:** rebinding for every action.
* **Audio:** volume, music, voice chat.

If the game did not close cleanly last time, it starts one preset lower and says so ("safe start").

Extra languages are plain JSON files in `assets/lang/<code>.json`: each maps a text key (from `Game.TXT`) to its translation, and the English month and rank names to theirs. `date_fmt` may use `{d}` and `{m}` to put the day first.

## Start-up

A short studio card ("PAPRIKASSS presents", a sizzling pepper) plays while the first map builds; any key skips it once the game is ready. Loading between places shows a crawling snail with a slime trail and a tip.

Characters blink, glance about, and move their mouths (lips, teeth, tongue) with the player's voice-chat level.

## Co-op

* **Steam:** with the GodotSteam extension installed (see below), "Host a team" opens a friends-only Steam lobby, and "Invite a friend" opens the Steam overlay. Friends join from the invite or the "Join game" button on the friends list.
* **Without Steam (LAN / direct IP):** "Host a team" opens UDP port 24567 and asks the router to forward it (UPnP). The lobby shows the home-network address and, once the router agrees, the internet address, each with a Copy button. The others choose "Join a team", paste the address and join; a join that gets no answer gives up after 12 seconds with a hint. On Windows the host has to allow the game through the firewall the first time (tick "Private networks"). Friends far away who can't reach the internet address (the router refused UPnP, or the provider shares one address between homes, CGNAT, which the game spots and says) all join one free VPN network (Radmin VPN, ZeroTier, Hamachi, Tailscale): the lobby lists the VPN address on its own row with a Copy button, and virtual adapters (WSL, Hyper-V, Docker) are left out.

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
* `--lang=hu|en|de|es|fr|pl`: choose the language
* `--screen=settings|settings_graphics|settings_controls|settings_audio|loading`: open a screen
* `--splash --splash_shots=400,800`: the studio card, with screenshots at those milliseconds
* `--auto --map=szel --slip=120`: fall in the mud after 120 frames (headless check)
* `--solo --home --tab=awards`: the awards tab
* `--solo --roam=x,z,yaw[,pitch]`: walk about the base from there (`--walk_in` walks straight ahead)
* `--face=0..3 --face_mouth=mosoly|vigyor|o --talk=0..1`: one character's face up close, mouth held open by the amount (`--talk=2` chatters)
* `--voice_test`: send a hummed test tone on voice chat and print what arrives
* `--deer=5`: the deer comes out 5 seconds into the night (`--deer_dbg` prints what it is doing)
* `--rush=60`: the snail rush starts 60 seconds into the night
* `--autoplay --ap_at=x,z --ap_hold`: the auto-picker stands out in the field and keeps filling its bucket (it hops to a dropped bucket)
* `--deer_zoo=side|face|run`: four deer posing on the menu meadow (`--zoo_k`, `--zoo_e`: time of night, lamp strength)
* `--tour="x,z,yaw,pitch[,k];…" --tour_every=40`: screenshots from several spots (`--nan` marks NaN pixels in magenta, `--nan_probe` adds a test box, `--no_guard` turns the black-square guard off)

## Licences

* Fonts: Fredoka and Nunito, SIL Open Font License (`assets/fonts/OFL-*.txt`)
* FluidR3_GM soundfont (used to render the music): MIT
* Everything else: made for this game (all textures are generated in code; no asset packs and no AI-generated art)
