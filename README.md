# hanabi.sh

A pixel art rhythm game that runs in the terminal. Made with bash and awk for Hack Club's bashed.

![title](docs/title.jpg)

## Story

It's the night of the summer festival in Hoshimachi. Hana takes her little brother Ren out to catch goldfish, and then all the lights in town go out. When they come back on, Ren is gone. A shadow spirit called Kurokage took him into the spirit festival.

The only light left is Hibi, a small spark from grandpa's last firework. It only glows while Hana moves to the music, so she has to run on the beat to find Ren.

Ren's memories are locked behind spirit seals. Break enough of them and he remembers everything. Break too few and he might not even remember Hana. You can see him at the end of every run, but he stays locked in a cage until the last chapter.

![story](docs/story.jpg)

- 16 chapters in 4 places
- a boss at the end of each place
- choices, like helping the spirits or fighting them
- 4 endings

![chapter](docs/chapter.jpg)

## How to play

![run](docs/run.jpg)

- **Up, W, Z:** jump over barrels, drums and fire wheels
- **Down, S:** slide under banners and ropes
- **Space, Right, D, Enter:** shoot a firework at ghosts, foxes and umbrella spirits
- **Esc:** pause

Every obstacle has an arrow over it so you know which key to press. If you miss, the shadow gets closer, and if it catches Hana the run is over. Hitting on the beat pushes it back.

Pickups work as soon as you touch them. Coins give points, the lucky charm pushes the shadow back, the daruma blocks one miss, the star rocket starts fever, the firework bomb clears the screen and the spirit wisp dodges for you for a few seconds.

Sometimes a torii gate shows up. Run into it and you get a puzzle. There are 6 kinds: remember the lantern pattern, the fox's riddle, light all the lanterns, next number, unscramble the word and odd one out. Solve it and you get a shield.

![puzzle](docs/puzzle.jpg)

If you forget the keys, there's a How to Play page in the menu.

<p>
<img src="docs/how-to-play.jpg" width="49%">
<img src="docs/paused.jpg" width="49%">
</p>

## Install

You need bash 5, awk and a terminal with true color. For sound you need one of `pw-play`, `paplay`, `ffplay` or `mpv`. Without them it still works, just with no sound.

```
git clone https://github.com/lilithCode/hanabi.git
cd hanabi
./hanabi.sh
```

`./install.sh` adds a `hanabi` command so you can start it from anywhere.

On macOS, install a newer bash first: `brew install bash`.

Smaller font means sharper pixels. Zoom out with Ctrl+Shift+Minus in kitty or Ctrl+Minus in most other terminals. 100x30 works, but around 200x55 looks best.

## Other commands

```
hanabi play goldfish hard     play one song
hanabi demo starfall          watch it play by itself
hanabi import song.mp3        make a level from any song (needs ffmpeg)
hanabi songs                  list songs
hanabi reset                  start over
```

Imported songs show up in Free Run.

![title at night](docs/title-night.jpg)

## How it works

Bash runs the game: keys, timing, score, story and puzzles. An awk script draws everything. Each terminal cell shows two pixels with the `▀` character, and only the cells that changed get redrawn. The sprites are plain text in `assets/pixel/sprites.txt`.

Saves go in `~/.config/hanabi/config` and scores in `~/.local/share/hanabi/scores`.

## Credits

Music credits are in [CREDITS.md](CREDITS.md). Code is MIT.
