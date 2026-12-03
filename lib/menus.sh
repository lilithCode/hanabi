# Title screen, song select, how to play and settings.
# They are drawn by the pixel renderer over Hana running through town.

ui_bg_start() { # [place]
	render_on
	now_ms
	UI0=$NOW UI_FW=$((NOW + 2000)) UI_PLACE=${1:--1} RMODE=1
	rsetup $'LC\nS0 2200 0 100000000 24 600 500000 0\nBOSS off 0\nCUT 0\nUC\n'
	ev "TH ${1:-0} now"
	((UI_PLACE < 0)) && UI_PLACE=-1
}

ui_frame() {
	local rt=${EPOCHREALTIME/[.,]/}
	now_ms
	T=$((NOW - UI0))
	# on the title the town changes every few seconds
	((UI_PLACE < 0)) && ((T / 9000 != UI_LASTP)) && { UI_LASTP=$((T / 9000)); ev "TH $((UI_LASTP % 4))"; }
	if ((NOW > UI_FW)); then
		ev "FW -1 -1 $((RANDOM % 2))"
		UI_FW=$((NOW + 2500 + RANDOM % 2500))
	fi
	rframe "$T 0 0 0 0 70 0 0 0 0 1 0 0 0 0 --- $((rt / 1000 % 10000000))"
}

ui_small() { # true if the terminal is too small (and shows a message)
	if ((COLS < 100 || ROWS < 30)); then
		render_stop
		screen_too_small
		return 0
	fi
	return 1
}

title_screen() {
	local items=("STORY" "FREE RUN" "HOW TO PLAY" "SETTINGS" "QUIT") sel=0 i y bw=110 bh my
	music "$HANABI/assets/music/menu.ogg" 0 loop
	if ((!CFG_INTRO)); then
		story_load
		songs_scan
		story_chapter 1
		music "$HANABI/assets/music/menu.ogg" 0 loop
	fi
	UI_LASTP=-1
	ui_bg_start
	while :; do
		if ui_small; then
			key 0.5
			[[ $KEY == q || $KEY == ESC ]] && return
			term_size
			ui_small || ui_bg_start
			continue
		fi
		# the logo shrinks on short terminals so the menu still fits
		# z logo size, sp menu line gap, sub shows the subtitle
		local z ly sp=9 h2=$((ROWS * 2)) zs sub
		for zs in 5:9:1 4:9:1 3:9:1 3:8:1 2:8:1 2:8:0 1:8:0; do
			IFS=: read -r z sp sub <<<"$zs"
			((COLS < 124)) && sub=0
			((sub)) && ly=$((h2 * 6 / 100)) || ly=2
			my=$((ly + 7 * z + (sub ? 17 : 5))) bh=$((${#items[@]} * sp + 7))
			((my + bh <= h2 - 2)) && break
		done
		bw=110
		((bw > COLS - 4)) && bw=$((COLS - 4))
		ev "UC"
		ev "U t c $ly $z grad HANABI"
		((sub)) && ev "U t c $((ly + 7 * z + 5)) 1 lav FIND REN BEFORE DAWN"
		ev "U box $(((COLS - bw) / 2)) $my $bw $bh"
		for i in "${!items[@]}"; do
			y=$((my + 4 + i * sp))
			if ((i == sel)); then ev "U t c $y 1 gold > ${items[i]} <"; else ev "U t c $y 1 white ${items[i]}"; fi
		done
		# small terminals get chunky pixels, tell how to fix it
		((COLS < 170 && my + bh + 11 <= h2)) && ev "U t c $((h2 - 9)) 1 gold ZOOM OUT: CTRL SHIFT -"
		ui_frame
		key 0.03 || continue
		case $KEY in
		UP | k | w) sel=$(((sel + 4) % 5)); sfx move ;;
		DOWN | j | s) sel=$(((sel + 1) % 5)); sfx move ;;
		q | Q | ESC) sel=4; KEY=ENTER ;;
		esac
		if [[ $KEY == ENTER || $KEY == SPACE ]]; then
			sfx ok
			ev "UC"
			case $sel in
			0) story_mode ;;
			1) song_select ;;
			2) how_to_play ;;
			3) settings_menu ;;
			4) return ;;
			esac
			[[ -z $MUSIC_PID ]] && music "$HANABI/assets/music/menu.ogg" 0 loop
			UI_LASTP=-1
			ui_bg_start
		fi
	done
}

# ---- free run: pick a song ----
song_select() {
	local sel=${LAST_SONG:-0} diffs=(easy normal hard) d=${LAST_DIFF:-1} i n top=0 rows y t bw bh bx by changed=1 preview_at=0 rk dc
	songs_scan
	n=${#SONG_ID[@]}
	((sel >= n)) && sel=0
	ui_bg_start 1
	while :; do
		bw=190 bh=$((ROWS * 2 - 24))
		((bw > COLS - 4)) && bw=$((COLS - 4))
		((bh > 120)) && bh=120
		bx=$(((COLS - bw) / 2)) by=10
		rows=$(((bh - 56) / 10))
		((sel < top)) && top=$sel
		((sel >= top + rows)) && top=$((sel - rows + 1))
		ev "UC"
		ev "U dim"
		ev "U box $bx $by $bw $bh"
		ev "U t c $((by + 5)) 2 gold FREE RUN"
		for ((i = top; i < n && i < top + rows; i++)); do
			y=$((by + 26 + (i - top) * 10))
			t=${SONG_TITLE[i]^^}
			((${#t} > 22)) && t=${t:0:22}
			best_get "${SONG_ID[i]}" "${diffs[d]}"
			rk=$BEST_RANK
			[[ $rk == - ]] && rk=
			if ((i == sel)); then ev "U t $((bx + 8)) $y 1 gold > $t"; else ev "U t $((bx + 8)) $y 1 white   $t"; fi
			[[ -n $rk ]] && ev "U t $((bx + bw - 22)) $y 1 lav $rk"
		done
		y=$((by + bh - 30))
		case $d in 0) dc=green ;; 1) dc=cyan ;; 2) dc=red ;; esac
		best_get "${SONG_ID[sel]}" "${diffs[d]}"
		fmt_time "${SONG_LEN[sel]}"
		ev "U t c $y 1 $dc < ${diffs[d]^^} >"
		ev "U t c $((y + 10)) 1 dim BEST $(printf '%07d' "$BEST_SCORE")   ${SONG_BPM[sel]%.*} BPM   $REPLY"
		ev "U t c $((by + bh + 3)) 1 dim UP DOWN: SONG   LEFT RIGHT: LEVEL   ENTER: RUN"
		ui_frame
		if ((changed)); then changed=0 preview_at=$((NOW + 350)); fi
		if ((preview_at && NOW >= preview_at)); then
			preview_at=0
			map_load "${SONG_FILE[sel]}" normal >/dev/null
			music "$MAP_AUDIO" $((SONG_PREVIEW[sel] / 1000)) loop
		fi
		key 0.03 || continue
		case $KEY in
		UP | k | w) sel=$(((sel + n - 1) % n)); changed=1; sfx move ;;
		DOWN | j | s) sel=$(((sel + 1) % n)); changed=1; sfx move ;;
		LEFT | h | a) d=$(((d + 2) % 3)); sfx move ;;
		RIGHT | l | d) d=$(((d + 1) % 3)); sfx move ;;
		ESC | q | BACK) sfx back; music_stop; ev "UC"; return ;;
		ENTER | SPACE)
			sfx ok
			ev "UC"
			LAST_SONG=$sel LAST_DIFF=$d
			while :; do
				run_song "${SONG_FILE[sel]}" "${diffs[d]}"
				case $? in 3) continue ;; 2) break ;; esac
				run_results "$sel" "${diffs[d]}" || continue
				break
			done
			changed=1
			ui_bg_start 1
			;;
		esac
	done
}
fmt_time() { REPLY="$(($1 / 60000)):$(printf '%02d' $(($1 / 1000 % 60)))"; }

# ---- how to play: three pages with the real sprites ----
how_to_play() {
	local page=0 bw=196 bh bx by x y t
	ui_bg_start 0
	while :; do
		bh=$((ROWS * 2 - 12))
		((bh > 104)) && bh=104
		((bw > COLS - 4)) && bw=$((COLS - 4))
		bx=$(((COLS - bw) / 2)) by=2
		x=$((bx + 30))
		ev "UC"
		ev "U dim"
		ev "U box $bx $by $bw $bh"
		case $page in
		0)
			ev "U t c $((by + 5)) 1 gold HOW TO RUN   1/3"
			y=$((by + 16))
			ev "U spr barrel $((bx + 8)) $y 0 - 1"
			ev "U t $x $((y + 2)) 1 white JUMP:  UP, W OR Z"
			y=$((y + 16))
			ev "U spr rope $((bx + 4)) $y 0 - 1"
			ev "U t $x $((y + 2)) 1 white SLIDE: DOWN OR S"
			y=$((y + 16))
			ev "U spr ghost0 $((bx + 8)) $((y - 2)) 1 - 1"
			ev "U t $x $((y + 2)) 1 white FIREWORK: SPACE OR RIGHT"
			y=$((y + 17))
			ev "U t $((bx + 8)) $y 1 lav PRESS WHEN THE ARROW FLASHES."
			ev "U t $((bx + 8)) $((y + 9)) 1 lav ON THE BEAT = PERFECT."
			ev "U t $((bx + 8)) $((y + 18)) 1 dim ESC PAUSES THE GAME."
			;;
		1)
			ev "U t c $((by + 5)) 1 gold PICKUPS   2/3"
			y=$((by + 14))
			ev "U spr koban $((bx + 10)) $y 0 - 1"; ev "U t $x $((y + 1)) 1 white COIN: +2000, SHADOW BACKS OFF"
			y=$((y + 10)); ev "U spr omamori $((bx + 10)) $y 0 - 1"; ev "U t $x $((y + 1)) 1 white CHARM: PUSHES THE SHADOW BACK"
			y=$((y + 10)); ev "U spr daruma $((bx + 9)) $y 0 - 1"; ev "U t $x $((y + 1)) 1 white DARUMA: BLOCKS ONE MISS"
			y=$((y + 10)); ev "U spr star $((bx + 10)) $((y - 2)) 0 - 1"; ev "U t $x $((y + 1)) 1 white STAR: FEVER RIGHT NOW"
			y=$((y + 10)); ev "U spr bomb $((bx + 10)) $y 0 - 1"; ev "U t $x $((y + 1)) 1 white BOMB: CLEARS THE SCREEN"
			y=$((y + 10)); ev "U spr spirit $((bx + 10)) $y 0 - 1"; ev "U t $x $((y + 1)) 1 white WISP: HANA DODGES ALONE"
			ev "U t c $((by + bh - 10)) 1 gold THEY WORK AS SOON AS YOU GRAB THEM"
			;;
		2)
			ev "U t c $((by + 5)) 1 gold THE SHADOW AND THE GATES   3/3"
			y=$((by + 18))
			for t in "THE SHADOW CHASES YOU." "EVERY MISS LETS IT CLOSER." "IF IT REACHES HANA, YOU LOSE." "" \
				"SPIRIT SEALS BLOCK THE WAY." "SOLVE THE PUZZLE TO BREAK IT." "BREAK ONE TO GET A SHIELD." \
				"FILL THE GOLD BAR FOR FEVER:" "DOUBLE POINTS!"; do
				[[ -n $t ]] && ev "U t $((bx + 8)) $y 1 white $t"
				y=$((y + 8))
			done
			;;
		esac
		ev "U t c $((by + bh + 3)) 1 dim LEFT RIGHT: PAGE   ESC: BACK"
		ui_frame
		key 0.03 || continue
		case $KEY in
		LEFT | h | a) page=$(((page + 2) % 3)); sfx move ;;
		RIGHT | l | d | ENTER | SPACE) page=$(((page + 1) % 3)); sfx move ;;
		ESC | q | BACK) sfx back; ev "UC"; return ;;
		esac
	done
}

# ---- settings ----
settings_menu() {
	local sel=0 n=6 i y bw=170 bh=86 bx by v names=("SCROLL SPEED" "AUDIO OFFSET" "VOLUME" "SOUND EFFECTS" "SHOW TIPS AGAIN" "BACK")
	ui_bg_start 2
	while :; do
		((bw > COLS - 4)) && bw=$((COLS - 4))
		bx=$(((COLS - bw) / 2)) by=$((ROWS - bh / 2 - 4))
		ev "UC"
		ev "U dim"
		ev "U box $bx $by $bw $bh"
		ev "U t c $((by + 5)) 1 gold SETTINGS"
		for ((i = 0; i < n; i++)); do
			y=$((by + 18 + i * 10))
			case $i in
			0) v="< $CFG_SPEED >" ;;
			1) v="< ${CFG_OFFSET}MS >" ;;
			2) v="< $CFG_VOLUME% >" ;;
			3) v="< ${CFG_SFX^^} >" ;;
			4) [[ $CFG_SEEN == "|" ]] && v="DONE" || v="ENTER" ;;
			*) v= ;;
			esac
			if ((i == sel)); then ev "U t $((bx + 10)) $y 1 gold > ${names[i]}"; else ev "U t $((bx + 10)) $y 1 white   ${names[i]}"; fi
			[[ -n $v ]] && ev "U t $((bx + bw - 10 - ${#v} * 6)) $y 1 lav $v"
		done
		ui_frame
		key 0.03 || continue
		case $KEY in
		UP | k | w) sel=$(((sel + n - 1) % n)); sfx move ;;
		DOWN | j | s) sel=$(((sel + 1) % n)); sfx move ;;
		LEFT | h | a | RIGHT | l | d)
			local dir=1
			[[ $KEY == LEFT || $KEY == h || $KEY == a ]] && dir=-1
			case $sel in
			0) CFG_SPEED=$((CFG_SPEED + dir)); ((CFG_SPEED < 1)) && CFG_SPEED=1; ((CFG_SPEED > 12)) && CFG_SPEED=12 ;;
			1) CFG_OFFSET=$((CFG_OFFSET + dir * 10)) ;;
			2) CFG_VOLUME=$((CFG_VOLUME + dir * 10)); ((CFG_VOLUME < 0)) && CFG_VOLUME=0; ((CFG_VOLUME > 100)) && CFG_VOLUME=100 ;;
			3) [[ $CFG_SFX == on ]] && CFG_SFX=off || CFG_SFX=on ;;
			esac
			sfx move
			config_save
			;;
		ENTER | SPACE)
			if ((sel == 4)); then CFG_SEEN="|"; config_save; sfx ok; fi
			((sel == 5)) && { sfx back; ev "UC"; return; }
			;;
		ESC | q | BACK) sfx back; ev "UC"; return ;;
		esac
	done
}
