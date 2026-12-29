SNAIL PICKERS - test version 0.17.1
===================================

To start: unpack the whole SnailPickers folder, open it, and double-click
SnailPickers (Windows 10/11, 64 bit). Nothing to install.
SnailPickers.pck beside it holds the game's data: keep the two together.
If Windows SmartScreen speaks up: "More info" -> "Run anyway".
(This is an unsigned test build, that is why. From Steam it won't happen.)
Whether Windows writes ".exe" after the name is a setting of Windows itself:
File Explorer -> View -> Show -> "File name extensions".

NEW IN 0.17.1
-------------
 * Fixed: your friends' headlamps lit up their own noses. Now the light falls
   on the grass, wherever they look.
 * Fixed: when a snail pulled in, its shell hung in the air. Now it lies down
   on the ground.
 * Fixed: up close, your headlamp burnt your friends' and the townsfolk's faces
   white. Now you can see them, and the grass is as bright as before.
 * Fixed: in the boat, looking back at the rower, your own hood was in the way.
 * On the handcar, in the boat and on the bicycle the key hints are lower, so
   they don't cover your friends' faces, and every key is drawn on its own cap.
 * Fixed: on the map, the names of friends who stand close together were
   written across each other.
 * Fixed: the row at the bottom covered a part of the map while you held it up.
 * Fixed: the name of a friend standing right in front of you was cut off at the
   top of the screen.
 * Fixed: when a longer tip came, a big dark box flashed up for a moment.
 * Snails are rounder up close, the shell as well as the foot.

NEW IN 0.17.0
-------------
 * Five of you can play together (it used to be four).
 * Bicycles with a wicker basket, one for each of you, beside the camper.
 * Birds: woodcocks come down now and then and peck up a snail.
 * The water is new: the lake, the creek, the mill, the swamp and the cellar's
   pond. You can see down into it, it mirrors what stands around it, and rings
   run out from feet, oars and raindrops.
 * Picking moves like a person does it, with bare hands and with every tool,
   through your own eyes and when you watch the others: a step, the knees give,
   the hand goes to the very snail, and it goes into the bucket.
 * Look down, and you see your own body, legs and boots.
 * Fixed: the gaps around the doors.
 * Fixed: the crackling in the headphones.
 * Voice chat is new: clearer, louder, and you can choose the microphone and try
   it (Settings -> Audio).

WHAT IT IS ABOUT
----------------
Grandpa's last wish was one more Snail Festival in Snail Hollow. He left you
his camper, his notebook, the map he drew himself, and his debt. The town is
dark, the store is closed, the church clock has stopped, and there has been no
festival since 1987. So out you go on rainy nights to pick snails by headlamp,
alone or in a team of up to five, and with that money you bring the town back.

 * More snails, more money: the buyer pays by weight.
 * Mind where you step: a snail you step on is gone, and it can cost you the
   night's job.
 * Don't run in the mud: you may land flat on your back, and a few snails fly
   out of the bucket. Everybody sees it. Rubber boots help a lot.
 * The more of you play, the less a snail is worth: two players get 52, three
   36, four 28, five 23 percent of what one player would get for it.

THE FIRST NIGHT (TUTORIAL)
--------------------------
On the first night a note on the left tells you step by step what to do:
walking, headlamp, the first snail (a yellow ring shows the nearest one), a
few more with careful steps, then handing them in at the buyer's van. Every
step checks itself off. The hedgehog and the deer stay away until it is over.
To skip it: Esc -> "Skip the tutorial". To see it again: Settings -> General
-> "First-night tutorial". A friend who joins later gets it on their own
screen.

CONTROLS
--------
 WASD / left stick ......... walk
 mouse / right stick ....... look around
 E / left click / X ........ pick up a snail, mushroom, door, ladder, pages,
                             hand in the bucket, spare bucket at the buyer
 Space / A ................. jump
 F / Y ..................... headlamp
 M ......................... grandpa's map in your hands (M again: the other
                             sheet, a third time: put it away)
 Q ......................... put down lettuce as bait
 R ......................... watering can: the snails think it is raining
 Ctrl / C / left stick in .. careful steps (you won't step on a snail)
 Shift / LB ................ run (snails pull in, and you crush more)
 G / D-pad left ............ handcart: pull it / let go
 H / RB .................... wave
 on a bicycle .............. W pedals, Shift pedals harder, S brakes (standing
                             still: backs up), A and D steer, E gets off
 V / D-pad down ............ talk (if the setting is "Push to talk")
 Esc / Start ............... pause
All keys can be changed: Settings -> Controls (click one, press the new key;
"Reset keys" puts everything back).

PLAYING TOGETHER (CO-OP)
------------------------
 * In this test version it works on your home network or with an IP address:
   - one of you: "Host a team". The team screen shows the address with a
     "Copy" button beside it: one click, and paste it to your friends.
   - the others: "Join a team" -> "Paste" (or type it in) -> "Connect".
   - On the same home wifi use the "Home network" address.
   - The first time you host, the Windows firewall asks: check "Private
     networks" and press "Allow access". If you hit Cancel by accident:
     Start -> "Allow an app through Windows Firewall" -> SnailPickers ->
     check Private (and Public if needed).
   - FRIENDS IN ANOTHER HOUSE OR TOWN - three ways:
     1) By itself: the game tries to open UDP port 24567 on your router
        (UPnP). If that works, the team screen also shows an "Over the
        internet" address: copy that one for your friends.
     2) A free VPN (this always works, even if your provider shares one
        address between many homes, or the router won't open a port):
        - everybody installs Radmin VPN (radmin-vpn.com, free),
        - the leader: "Network" -> "Create Network" (a name and a password),
        - the others: "Network" -> "Join Network" with the same name and
          password,
        - host a team: the game shows the "Radmin VPN" address (26.x.x.x) in
          its own line with a Copy button. Send that one. ZeroTier, Hamachi
          and Tailscale work the same way.
     3) Opening the port by hand on the router: UDP 24567 to your computer.
     The game tells you which case is yours: if your provider shares its
     addresses (CGNAT) it says so, and then the VPN is the answer.
   - If no connection is made within 12 seconds, the game tells you what is
     worth checking.
 * Everybody needs the same version of the game.
 * In the Steam version all this goes with a Steam invite, without ports or a
   VPN, from anywhere.

VOICE CHAT (PROXIMITY)
----------------------
 * You only hear those standing near you, and from where they stand: beyond
   some 65 feet you hear nobody.
 * Settings -> Audio -> Voice chat: "Open mic" (starts when you speak), "Push
   to talk (V)" or "Off". Your teammates' volume is set there too.
 * Which microphone it listens to is chosen there as well, and "Microphone test"
   plays back what the others would hear.
 * A little green microphone at the bottom left shows that your voice is going
   out; a speaker in the team list at the bottom right shows who is talking.
   Their characters' mouths move along.

THE VALLEY
----------
It is all one big valley, laid out like the map grandpa drew. The leader
chooses where the buyer's van stops; new places are opened with the team's
money.
 * Snail Hollow, Windmill Meadow, Vineyard Hill: you start here.
 * Old Beech Woods: huge beeches, a creek with a bridge, mossy logs and a
   ruined ranger cabin. Darker, but more snails.
 * Cattail Swamp: a boardwalk through the cattails to the duck blind, mist and
   frog song.
 * Lower Valley: a lake with a boat, a watermill, an old fort, the old
   railroad with a two-person handcar, and a quarry.
 * Bootleggers' Cellar: once you have bought it, the trapdoor in the ruined
   cabin is open every night. Vaulted rooms, giant barrels, an old still, a
   cistern, two caves and a pond. No rain down there, only your headlamp.
There are deep mud holes everywhere: your boots get stuck in them.

GRANDPA'S NOTEBOOK (THE STORY)
------------------------------
The notebook has 10 pages, each with things to do. When a page is done you get
a reward from grandpa's cookie tin, and the next chapter begins.
You find it at home on the "Notebook" tab, and inside the camper too (E).
Five pages have been torn out. You can find them in the valley (a red question
mark on the map shows where), and they tell why the festival stopped. After
that comes the last night: there is only one Golden Snail. Do you take it to
the stage, or sell it to Earl? There are two endings.

THE REPO MAN
------------
Mr. Pruitt comes for a payment after every third night (10 payments in all).
If you don't pay, he puts a REPOSSESSED sticker on your most expensive gear,
and you have to pick without it until you buy it back.

FIXING UP THE TOWN
------------------
Every repair helps you at night as well:
 * Street lights ($40): the deer won't come into the light, the snails will.
 * Church clock ($90): the bell tells the time, and the night is half a minute
   longer.
 * Watermill ($150): it grinds again, and the snails grow heavier on the bran.
 * The store ($200): Nell comes home and sells coffee (you are faster), a
   cowbell (the deer keeps away) and spiked soles (you don't slip), each for
   one night.
 * Water tower ($280): on dry nights the sprinklers run all over the meadows,
   and the snails come out as if it were raining.
 * Radio station ($360): every night the announcer reads out what snails are
   worth and what weather is coming, and Earl has to pay 8% more.
 * The stage ($500): no festival without it.
As you go, the windows light up one after the other and people come home.

THE PEOPLE OF SNAIL HOLLOW
--------------------------
You don't have to knock: open the door (E), go in and talk to whoever lives
there (E). They ask you things, you choose what to answer, and everybody has
something to talk about.
 * Answer with 1, 2, 3 or a click, or with W / S and E. Esc: say goodbye.
 * Many of them need something, and pay for it: somebody lost a thing, somebody
   sends one to the other end of the valley, somebody wants snails. You decide
   whether to take it on. What you carry is tied on your back, one thing at a
   time, and a mark shows where to go.
 * The little bell is on top of the fort's wall: that takes a leg up. The
   mailbag is at the end of the railroad: the handcar takes you there. The fish
   trap is on the island: row over with the boat.
 * Earl, the snail buyer, has something to say about every bucket.

CLIMBING, TAKING BUCKETS
------------------------
 * Rare snails sit on top of high walls. One of you gives a leg up at the wall
   (E), the other steps on their hands and gets up. From the top you can climb
   down on either side.
 * You can take a friend's bucket (E at your friend), then give it back, put it
   down, or run.

BICYCLES, BOAT AND HANDCAR
--------------------------
 * Bicycles: one for each of you stands in a row beside the camper. Get on with
   E: your bucket goes into the basket. They are quick on the roads, slower in
   the grass, and they stop in deep mud and at the water. Leave them anywhere.
 * Boat: get in with E at the dock. W rows, A and D turn, E gets out near the
   shore. It holds all five of you.
 * Handcar: it stands at the depot and takes two of you: when the handle is up
   on your side, push it down with W. S brakes, and turns it around when it
   stands still. Three more can ride along.

SNAIL HQ (HOME)
---------------
"Home" in the main menu takes you straight there, and you can walk around.
 * The garden, and what it is good for at night:
     lettuce bed ..... lettuce: food for your snails, and bait (Q)
     rain barrel ..... a watering can: water the grass and they come out (R)
     compost heap .... worms for the hedgehog: it stops eating your snails and
                       sniffs out the rare ones for you
     greenhouse ...... peppers for a pot of chili: you can carry more
     pumpkin patch ... a lot more food for your snails
     snail ranch ..... snails of your own: Earl takes some every morning, and
                       pays for them
 * The camper: rare snails go into the terrariums and the aquarium. As long as
   they live with you, each of them gives you something: a longer lamp beam,
   more rare ones, better footing in the mud, a warning when the deer is
   behind you...
 * The shed: Uncle Walt's workshop. Everything hangs on the wall with a price
   tag. Stand in front of it, look at it, and buy it with E. (It is all on the
   "Gear" tab of the team screen, too.)
 * The Snail Bus: later you can trade the camper for a big yellow bus ($600).

GEAR
----
The team buys these together from Uncle Walt:
 * Containers: small bucket (2.2 lb), enamel bucket (3.5), wicker basket
   (5.3), burlap sack (7.3), picking bag (9.3), pack basket (12), milk can on
   your back (16.5).
 * Handcart: one for the whole team. Take its handle with G and it follows you.
   When your bucket is full, put it on, and go on with an empty one: it holds
   five buckets. Hand them all in at once at the buyer's.
 * Picking tools: bare hands, picking tongs, grabber, snail scoop, snail rake,
   sweep net, nut gatherer. Each one reaches further, takes more or is faster.
 * Headlamp, boots, coat: three steps each.
On the cards green is what gets better, orange what you give in return.
Skills: picking earns you points, and everybody spends their own on the
"Skills" tab: strong, fast, quiet or sharp-eyed.

THE DEER
--------
At night a deer comes out of the woods (not at home and not in the cellar). It
doesn't want your snails, it wants your BUCKET. It sneaks up on whoever has the
most snails and is far from the van.
 * If you hear a crack behind you, turn around and shine your lamp at it: it
   freezes, then runs.
 * If it gets the bucket, a few snails fall out and it runs off into the dark
   with the rest. Go after it, or go where the mark shows, and you get it back.
 * If you don't feel like chasing it: the buyer gives you a spare bucket (E).
 * It can't take the handcart, only stick its nose in it.

THE HEDGEHOG
------------
It comes out at night too, and it also eats snails. Go too close, or run, and
it rolls up. Don't step on it: it pricks!

THE BIRDS
---------
Now and then a few woodcocks come down in the grass. They are after the snails
too: they walk about, peck, and fly off with one or two. Walk up to them and
they are gone.

MUSHROOMS
---------
Four kinds come up at night, and they grow in the rain. A big one can be eaten
(E), and for a short while it does something for you: nearby snails glow, or
they crawl towards you, or you can't crush any, or it pours for everybody.
These mushrooms are made up. Never eat a real one that an expert hasn't
identified for certain!

STORMS, FOG, THE SNAIL RUSH
---------------------------
 * In a storm some snails glow, in fog there are ghost snails. They are worth a
   lot more.
 * Snail rush: once on most nights, around midnight, it pours, lightning
   strikes, and for a good minute far more snails crawl out around everybody.

AFTER THE NIGHT
---------------
The team gets silly titles (Snail Magnet, The Deer's Favorite, Mud Wrestler,
The Tourist...), and there are 34 awards of your own to collect on the "Awards"
tab. They stay on your computer, whoever you play with.

YOUR CHARACTER
--------------
Main menu -> "Character": name, skin, hair, eyes, nose, mouth, eyebrows, beard,
hat, top, trousers, shoes (each in its own color) and something extra.
Click one of the twelve little pictures to start from a ready-made picker;
"Randomize" rolls a new one. Drag sideways to turn around.

SETTINGS
--------
 * General: language, field of view, brightness, head bob, tutorial.
 * Graphics: Low / Medium / High / Ultra, and everything one by one ("Detailed
   water" is the first to switch off on a weak computer). On the
   first start the game chooses by your graphics card. "Lower it when frames
   drop": the game turns its own resolution down if your computer can't keep up.
 * Safe start: if the game did not close properly last time, it starts one step
   lower next time and says so. You can set it back.

WHERE IT SAVES
--------------
The game saves by itself at the end of every night:
 %APPDATA%\Snail Pickers\save.json
Awards and settings are in the same folder. The save before that is kept too
(save.json.bak): if the new one gets damaged, the game loads that by itself.
The saved games of older versions are taken over on the first start.

IF IT FREEZES OR CLOSES
-----------------------
If the game stops at the very start, it starts again by itself after 25 seconds
in a simpler way.
The game's own diary is here:
 %APPDATA%\Snail Pickers\logs\godot.log
If something goes wrong, send that file: it tells what happened. If it stops
already at the start, send this one too:
 %APPDATA%\Snail Pickers\start.txt
