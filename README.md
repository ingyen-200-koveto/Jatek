# Fenyőfa-begyűjtő (Pine Pickup)

Januári, belső nézetes gyűjtögetős szimulátor. Egy havas, éjszakai lakótelepen összeszeded a kidobott karácsonyfákat, leszeded róluk a maradék díszt, kötélen az aprítóhoz húzod őket, és a pénzből fejlesztesz.

Motor: **Godot 4.8** (Forward+), GDScript. Minden pálya, modell és hang kódból készül, külső asset nélkül.

## Irányítás

| Gomb | Mit csinál |
|---|---|
| WASD / nyilak | Mozgás |
| Egér | Nézelődés |
| E vagy bal klikk (nyomva tartva) | Dísz leszedése és a fa felvétele |
| Q | Kötél elengedése |
| Shift | Futás |
| Esc | Szünet |

## Futtatás fejlesztés közben

1. Töltsd le a Godot 4.8-at: https://godotengine.org/download
2. Godotban: *Import* → válaszd ki ezt a mappát (`project.godot`).
3. F5-tel indul.

## Felépítés

| Fájl | Mi van benne |
|---|---|
| `scripts/game.gd` | Globális állapot: pénz, nap, fejlesztések, mentés, beállítások, magyar és angol szövegek, hangok |
| `scripts/main.gd` | Játékmenet: menü, napok, bolt, szünet |
| `scripts/world.gd` | A lakótelep felépítése: panelházak, lámpák, utak, autók, játszótér, köd, nyomok a hóban, fák elhelyezése |
| `scripts/mesh_lib.gd` | Procedurális modellek: fenyőfa (tűlevél-textúrás ágakból), kopasz fák, autók, padok, kukák, hópadkák |
| `scripts/tree_actor.gd` | Egy kidobott fa a díszeivel |
| `scripts/player.gd` | Belső nézetes irányítás, díszleszedés, kötélen húzás, havazás |
| `scripts/chipper.gd` | Az aprítógép, forgács, munkalámpa |
| `scripts/kid.gd`, `scripts/cat.gd` | Szomszéd gyerek segítő, a fából kiugró macska |
| `scripts/ui.gd` | Menük, HUD, beállítások, nap végi bolt |
| `shaders/` | Hó, panelhomlokzat kivilágított ablakokkal, fenyőág, nyomok |
| `assets/fonts` | Fredoka és Nunito (SIL Open Font License) |
| `assets/sounds` | Saját szintetizált hangok |

A hangokat a `tools/sounds.py` generálja.

## Teszthorgok

A `main.gd` a `--` utáni parancssori kapcsolókra automatikus tesztet futtat (pl. `-- --auto --press --quit_at=20000`). Ezek normál indításnál nem csinálnak semmit; a Steam-kiadás előtt kivesszük őket.
