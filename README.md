# Fenyőfa-begyűjtő (Pine Pickup)

Januári, belső nézetes gyűjtögetős szimulátor. Egy havas, éjszakai lakótelepen összeszeded a kidobott karácsonyfákat, leszeded róluk a maradék díszt, kötélen az aprítóhoz húzod őket, és a pénzből fejlesztesz.

Motor: **Godot 4.8** (Forward+), GDScript. Minden pálya, modell, ikon, hang és zene kódból készül, külső asset nélkül.

## Játékmenet röviden

- Minden nap 16:00-tól 20:00-ig tart. A felső sáv mutatja a dátumot, az órát és a hátralévő időt.
- **Napi feladat** (bal felső kártya): pl. darálj le 6 fát, szedj le 450 Ft értékű díszt, vigyél egyszerre 5 fát. Teljesítéskor pénzjutalom és tapasztalati pont jár.
- **Szint és rang** (bal oldali második kártya): a munkáért tapasztalati pont (TP) jár. Minden szintlépés +3% bevételt ad, a rangok az „Újonc”-tól „A január uráig” mennek.
- **Minitérkép** (jobb felső sarok): zöld pöttyök a szabad fák, narancs négyzet az aprító, fehér nyíl te vagy, kék pötty a szomszéd gyerek.
- **Értesítések** a térkép alatt (ajándék, megtelt a kötél, fogy az idő), nagy felirat szintlépéskor és teljesített feladatnál.
- Az utolsó 30 másodpercben a zene kicsit felgyorsul.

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
| `scripts/ui.gd` | Menük, HUD (napi feladat, szint, értesítések, nagy feliratok), beállítások, nap végi bolt |
| `scripts/minimap.gd` | A minitérkép |
| `scripts/hud_icon.gd` | Kódból rajzolt ikonok (érme, fa, óra, csillag, kupa, a bolt fejlesztései…) |
| `shaders/` | Hó, panelhomlokzat kivilágított ablakokkal, fenyőág, nyomok |
| `assets/fonts` | Fredoka és Nunito (SIL Open Font License) |
| `assets/sounds` | Saját szintetizált hangok, plusz a szintlépés és a feladat dallama |
| `assets/music` | Saját zenék: főmenü („Csendes udvar”), játék („Fenyőfa-futam”), bolt („Nap vége”) |

A hangokat a `tools/sounds.py`, a zenéket a `tools/music.py` készíti. A zenék hangjegyről hangjegyre a `music.py`-ban vannak megírva. A FluidSynth a FluidR3 GM hangtárral (MIT licenc) játssza le őket, aztán a szkript hézagmentes loopot vág belőlük. Újrageneráláshoz kell: `fluidsynth`, `fluid-soundfont-gm`, `vorbis-tools`, Pythonban `numpy` és `mido`.

## Teszthorgok

A `main.gd` a `--` utáni parancssori kapcsolókra automatikus tesztet futtat (pl. `-- --auto --press --quit_at=20000`). Ezek normál indításnál nem csinálnak semmit; a Steam-kiadás előtt kivesszük őket.
