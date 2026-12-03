# hanabi.sh

A pixel art rhythm runner that lives in your terminal. Written in bash and awk.

![title](docs/title.png)

## The story

Hoshimachi, the night of the summer festival. Once a year the door to the spirit world opens for one night.

Hana takes her little brother Ren to scoop goldfish. Ren follows a lantern that walks by itself, every light in town goes out, and when they come back on, Ren is gone. Kurokage, a shadow that eats light, has taken him into the spirit festival.

The only light left is Hibi, the tiny spark of grandpa's last firework. Hibi only shines while Hana moves to the music. So Hana runs, over the rooftops, on the beat, with the shadow right behind her.

Ren's memories are locked behind spirit seals all over the festival. Break the seals and you get his things back. Find too few and he might come home without remembering his sister.

- 16 chapters across 4 places: Hoshimachi, Lantern Street, Sakura Hill and the Frost Shrine
- a spirit boss at the end of every place
- choices that matter: help the spirits or fight them, set bosses free or seal them
- 4 endings, depending on how many clues you find and how kind you are

One full story takes a couple of hours. Finding every ending takes a lot longer.

![run](docs/run.png)

## How to play

| Key | What it does |
| --- | --- |
| Up, W, Z | jump over barrels, drums and fire wheels |
| Down, S | slide under banners, shrine ropes and kites |
| Space, Right, D, Enter | shoot a firework at ghosts, foxes and umbrella spirits |
| Esc | pause |

Press when the little arrow over an obstacle flashes. Right on the beat is a PERFECT.

Every miss lets the shadow get closer. If it reaches Hana the run is over. Hitting the beat pushes it back.

**Pickups** work the moment Hana grabs them, no extra keys:

- Lucky charm: pushes the shadow back the moment you grab it (coins push it back a little too)
- Daruma: blocks your next miss
- Star rocket: Fever right away (double points)
- Firework bomb: clears everything on screen
- Spirit wisp: Hana dodges by herself for a few seconds

**Spirit gates**: when you reach a new place, a glowing torii gate comes running at you. Run into it and a spirit seal asks you a puzzle. It's a different kind each time: repeat the lantern pattern, answer the fox's riddle, light all the stone lanterns, find the next number, unscramble a word or spot the odd one out. A short card explains each one before the clock starts. Break the seal and you get a shield that blocks your next miss.

The first time you meet something new, the game stops and tells you what it is.

![puzzle](docs/puzzle.png)

## Install

You need bash 5, awk (gawk or mawk is faster), and a terminal with true color. For sound you need one of `pw-play`, `paplay`, `ffplay` or `mpv`.

Every pixel is one terminal cell wide, so a smaller font means a sharper picture. 100x30 works, around 200x55 looks best. In kitty zoom out with Ctrl+Shift+Minus, in most other terminals with Ctrl+Minus. You can do it while the game is running.

```
git clone https://github.com/lilithCode/hanabi.git
cd hanabi
./hanabi.sh
```

Or put it on your PATH:

```
./install.sh
hanabi
```

On macOS install a newer bash first: `brew install bash`.

## More

```
hanabi play goldfish hard     play one song
hanabi demo starfall          watch it play by itself
hanabi import song.mp3        turn any song into a level (needs ffmpeg)
hanabi songs                  list songs
hanabi reset                  start over
```

Imported songs show up in Free Run. The beat finder looks at the low, mid and high parts of the song and places obstacles on the beats.

## How it works

bash runs the game: timing, keys, scoring, story and puzzles. A small awk program draws the picture. Every pixel is half of a `▀` character, so a terminal cell holds two pixels, and only the cells that changed get printed each frame. The sprites are plain text in `assets/pixel/sprites.txt`, one letter per pixel.

Progress is saved in `~/.config/hanabi/config` and scores in `~/.local/share/hanabi/scores`.

## Credits

See [CREDITS.md](CREDITS.md). Code is MIT.
