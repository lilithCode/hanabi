#!/usr/bin/env bash
# Downloads the free music used by hanabi, cuts it into ogg files and makes the
# sound effects. Only needed when changing assets. Needs: curl, unzip, ffmpeg
set -euo pipefail
cd "$(dirname "$0")/.."

RAW=raw MUS=assets/music SFX=assets/sfx
OGA=https://opengameart.org/sites/default/files
mkdir -p "$RAW" "$MUS" "$SFX"

fetch() {
	[[ -s $RAW/$1 ]] && return
	echo "downloading $1"
	curl -fsSL -A "Mozilla/5.0" -o "$RAW/$1" "$OGA/$2"
}
unpack() {
	[[ -d $RAW/${1%.zip} ]] || unzip -oq "$RAW/$1" -d "$RAW/${1%.zip}"
}

fetch 12_indie_game_music_loops_0.zip 12_indie_game_music_loops_0.zip
unpack 12_indie_game_music_loops_0.zip

LOOPS=$(find "$RAW" -type d -name '12_indie_game_music_loops_0' | head -1)

echo "converting music"
song() { # song <out> <source> <seconds>
	local src="$LOOPS/$2" t=$3
	[[ -s $MUS/$1.ogg ]] && return
	ffmpeg -v error -y -stream_loop 2 -i "$src" -t "$t" \
		-af "afade=t=out:st=$((t - 4)):d=4" -ac 2 -ar 44100 -c:a libvorbis -q:a 3 "$MUS/$1.ogg"
}
song menu "379 [Misc Extras] bgm_menu_title_1_relaxed.ogg" 54
song story "399 [Misc Extras] bgm_storytime.ogg" 68
song lantern_street "129 [Retro Sports] bgm_stage_3.ogg" 90
song paper_moon "216 [Super Action Chiptunes] bgm_stage_7.ogg" 92
song starfall "397 [Misc Extras] bgm_space_upbeat_F.ogg" 96
song yuki_battle "373 [Misc Extras] bgm_gojira_battle_A.ogg" 98
song neon_taiko "006 [Heavy Metal Chiptunes] bgm_stage_F (faster).ogg" 70
song goldfish "218 [Super Action Chiptunes] bgm_stage_9.ogg" 94
song summer_rush "133 [Retro Sports] bgm_stage_final.ogg" 66

echo "making sound effects"
sfx() { ffmpeg -v error -y -f lavfi -i "aevalsrc=$2:s=44100:d=$3" -ac 1 -c:a libvorbis -q:a 4 "$SFX/$1.ogg"; }
sfx tick "0.6*sin(2*PI*1800*t)*exp(-60*t)" 0.08
sfx move "0.3*sgn(sin(2*PI*880*t))*exp(-40*t)" 0.07
sfx ok "0.35*sgn(sin(2*PI*(660+660*gte(t\\,0.06))*t))*exp(-12*t)" 0.18
sfx back "0.3*sgn(sin(2*PI*(520-200*gte(t\\,0.05))*t))*exp(-18*t)" 0.14
sfx boom "0.8*(random(0)*2-1)*exp(-7*t)*(1-exp(-200*t))" 0.6
sfx fail "0.4*sgn(sin(2*PI*(300-200*t)*t))*exp(-3*t)" 0.8

echo "done"
