# hanabi.sh

A pixel art rhythm runner that runs in your terminal, written in bash and awk.

![title](docs/title.jpg)

## The story

So it's Hoshimachi, on the night of the summer festival. That's the one night a year when the door to the spirit world is left open.

Hana takes her little brother Ren out to scoop goldfish. Then Ren goes off after a lantern that's walking about on its own, and every light in town goes out. When they flicker back on he's gone. Kurokage took him, a shadow that feeds on light, and dragged him off into the spirit festival.

All that's left glowing is Hibi, a tiny spark from grandpa's last firework, and it only shines while Hana keeps moving to the music. So off she runs across the rooftops on the beat, with the shadow right on her heels.

Ren's memories have been locked away behind spirit seals dotted around the festival. Break a seal and you get some of his things back. Find too few though and he might come home not remembering his own sister. You'll spot him at the end of every run, stuck in a shadow cage, but getting him out takes the whole night.

![story](docs/story.jpg)

- 16 chapters over 4 places: Hoshimachi, Lantern Street, Sakura Hill and the Frost Shrine
- a spirit boss waiting at the end of each place
- choices that actually matter: help the spirits or fight them, let bosses go or seal them
- 4 endings, depending on how many clues you find and how kind you are

A full run of the story takes a couple of hours. Getting every ending takes a good while longer.

![chapter](docs/chapter.jpg)

## How to play

![run](docs/run.jpg)

| Key | What it does |
| --- | --- |
| Up, W, Z | jump over barrels, drums and fire wheels |
| Down, S | slide under banners, shrine ropes and kites |
| Space, Right, D, Enter | shoot a firework at ghosts, foxes and umbrella spirits |
| Esc | pause |

Stuff comes at you at three heights. Anything on the ground you jump over, anything hanging on strings you slide under, and the spirits up in the sky you shoot. There's a coloured arrow over each one showing which key to press and it flashes when it's time. Get it right on the beat for a PERFECT.

Miss and the shadow creeps closer. If it catches Hana that's the run over, but hitting the beat shoves it back again. Runs start off calm and get busier towards the end.

**Pickups** kick in as soon as Hana grabs them, no extra keys needed:

- Gold coin: points, plus the shadow backs off a bit
- Lucky charm: pushes the shadow back
- Daruma: blocks your next miss
- Star rocket: Fever right away (double points)
- Firework bomb: clears everything on screen
- Spirit wisp: Hana dodges on her own for a few seconds

**Spirit gates**: whenever you reach a new place a glowing torii gate comes running at you. Run into it and a spirit seal sets you a puzzle. You get a different kind each time. You might have to repeat the lantern pattern, answer the fox's riddle or light all the stone lanterns, or find the next number, unscramble a word or spot the odd one out. Before the clock starts a short card tells you what to do. Break the seal and you're given a shield that blocks your next miss.

![puzzle](docs/puzzle.jpg)

The first time something new shows up, the game stops and tells you what it is. If you forget the keys there's a How to Play page in the menu too.

<p>
<img src="docs/how-to-play.jpg" width="49%">
<img src="docs/paused.jpg" width="49%">
</p>

## Install

You'll need bash 5, awk (gawk or mawk is quicker) and a terminal that does true color. Sound needs one of `pw-play`, `paplay`, `ffplay` or `mpv`. If you haven't got any of them it still plays, just without sound.

Each pixel takes up one terminal cell, so the smaller your font the sharper it looks. 100x30 is fine but about 200x55 looks best. To zoom out in kitty it's Ctrl+Shift+Minus, and in most other terminals Ctrl+Minus. You can do this with the game already running.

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

If you're on macOS, get a newer bash first: `brew install bash`.

## More

```
hanabi play goldfish hard     play one song
hanabi demo starfall          watch it play by itself
hanabi import song.mp3        turn any song into a level (needs ffmpeg)
hanabi songs                  list songs
hanabi reset                  start over
```

Songs you import turn up in Free Run. The beat finder listens to the low, mid and high parts of the song and puts obstacles on the beats.

![title at night](docs/title-night.jpg)

## How it works

Bash handles the game itself: timing, keys, scoring, the story and the puzzles. The picture is drawn by a small awk program. Each pixel is half of a `▀` character, which means one terminal cell holds two pixels, and only cells that changed get printed each frame. The sprites are just plain text in `assets/pixel/sprites.txt` with one letter per pixel.

Progress is saved in `~/.config/hanabi/config` and scores in `~/.local/share/hanabi/scores`.

## Credits

See [CREDITS.md](CREDITS.md). Code is MIT.
