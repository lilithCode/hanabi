# Story mode: 16 chapters over 4 places, scenes with choices, clues and 4 endings.
# Scenes live in assets/story/NN.txt with a [before] and an [after] part.

CLUE_NAME=(
	"" "REN'S GOLDFISH BAG" "REN'S FOX MASK" "REN'S SPINNING TOP" ""
	"REN'S DRAWING" "REN'S WOODEN SWORD" "REN'S KITE" ""
	"REN'S BELL" "REN'S PAPER CRANE" "REN'S WISH TAG" ""
	"REN'S SANDAL" "GRANDPA'S LETTER" "THE OLD LANTERN" ""
)
ENDING_NAME=("THE BOY WHO FORGOT" "HOME BEFORE DAWN" "LIGHTS FOR EVERYONE" "TWO FESTIVALS")

story_load() {
	CH_PLACE=() CH_SONG=() CH_DIFF=() CH_GATE=() CH_TITLE=()
	local n p s d g t
	while IFS='|' read -r n p s d g t; do
		[[ $n == \#* || -z $n ]] && continue
		CH_PLACE[n]=$p CH_SONG[n]=$s CH_DIFF[n]=$d CH_GATE[n]=$g CH_TITLE[n]=$t
	done <"$HANABI/assets/story/chapters.txt"
}

count1() { local s=${1//0/}; REPLY=${#s}; }

# ---- the scene player ----
sc_frame() {
	local rt=${EPOCHREALTIME/[.,]/}
	now_ms
	T=$((NOW - SC0))
	rframe "$T 0 0 0 $SC_DARK 40 0 0 0 0 1 0 0 0 0 --- $((rt / 1000 % 10000000))"
}

# split text into boxes of at most 3 lines that fit the dialog box
sc_wrap() { # text -> PAGES
	local maxc=$(((${COLS} - 8 > 220 ? 208 : COLS - 20) / 6)) w line= lines=() i
	PAGES=()
	for w in $1; do
		if ((${#line} + ${#w} + 1 > maxc)) && [[ -n $line ]]; then lines+=("$line"); line=$w
		else line=${line:+$line }$w; fi
	done
	[[ -n $line ]] && lines+=("$line")
	for ((i = 0; i < ${#lines[@]}; i += 3)); do
		w=${lines[i]}
		((i + 1 < ${#lines[@]})) && w+="|${lines[i + 1]}"
		((i + 2 < ${#lines[@]})) && w+="|${lines[i + 2]}"
		PAGES+=("$w")
	done
}

sc_say() { # name color text
	local name=$1 color=$2 p n t0 shown
	sc_wrap "$3"
	for p in "${PAGES[@]}"; do
		n=${#p}
		now_ms
		t0=$NOW
		key_flush
		while :; do
			now_ms
			shown=$(((NOW - t0) / 22 + 1))
			((shown > n)) && shown=$n
			ev "SAY $name $color ${p:0:shown}"
			ev "SAYD $((shown >= n))"
			sc_frame
			key 0.025 || continue
			[[ $KEY == ESC ]] && { SC_SKIP=1; return; }
			if ((shown < n)); then t0=$((NOW - n * 22)); else sfx move 40; break; fi
		done
	done
}

sc_choice() { # "A|B" -> SC_CH 1 or 2
	local a b sel=0 bw y w
	IFS='|' read -r a b <<<"$1"
	w=$(((${#a} > ${#b} ? ${#a} : ${#b}) * 6 + 30))
	((w < 150)) && w=150
	((w > COLS - 4)) && w=$((COLS - 4))
	y=$((ROWS * 2 * 40 / 100))
	ev "SAY - lav "
	key_flush
	while :; do
		ev "UC"
		ev "U box $(((COLS - w) / 2)) $y $w 36"
		ev "U t c $((y + 5)) 1 gold WHAT WILL HANA DO?"
		if ((sel == 0)); then ev "U t c $((y + 16)) 1 white > $a"; ev "U t c $((y + 25)) 1 dim $b"
		else ev "U t c $((y + 16)) 1 dim $a"; ev "U t c $((y + 25)) 1 white > $b"; fi
		sc_frame
		key 0.03 || continue
		case $KEY in
		UP | DOWN | k | j | w | s) sel=$((1 - sel)); sfx move ;;
		ENTER | SPACE) break ;;
		esac
	done
	sfx ok
	ev "UC"
	SC_CH=$((sel + 1))
}

sc_wait() { # ms
	local end
	now_ms
	end=$((NOW + $1))
	while ((NOW < end)); do sc_frame; key 0.03 && [[ $KEY == ESC ]] && { SC_SKIP=1; return; }; done
}

# scene_play <file> [section]: returns 1 if the player skipped with Esc
scene_play() {
	local file=$1 sec=$2 on=1 line cmd arg nm col txt
	[[ -f $file ]] || return 0
	[[ -n $sec ]] && on=0
	render_on
	now_ms
	SC0=$NOW SC_DARK=0 SC_SKIP=0 SC_CH=0 RMODE=1
	rsetup $'LC\nS0 2000 0 100000000 24 600 500000 0\nBOSS off 0\nUC\n'
	ev "CUT 1 - - -"
	ev "SAY - lav "
	# the file is read on fd 3 so stdin stays the keyboard
	while IFS= read -r line <&3 || [[ -n $line ]]; do
		if [[ $line == \[*\] ]]; then
			[[ -z $sec ]] && continue
			[[ $line == "[$sec]" ]] && on=1 || { ((on)) && break; }
			continue
		fi
		((on)) || continue
		((SC_SKIP)) && [[ $line != *@kind* && $line != *@choice* ]] && continue
		[[ -z $line || $line == \#* ]] && continue
		if [[ $line == \?[12cn]\ * ]]; then
			case ${line:1:1} in
			c) ((SC_CLUE)) || continue ;;
			n) ((SC_CLUE)) && continue ;;
			*) [[ ${line:1:1} == "$SC_CH" ]] || continue ;;
			esac
			line=${line:3}
		fi
		if [[ $line == @* ]]; then
			cmd=${line%% *} arg=
			[[ $line == *" "* ]] && arg=${line#* }
			case $cmd in
			@place) ev "TH $arg now" ;;
			@cut) ev "CUT 1 $arg" ;;
			@run) ev "CUT 0" ;;
			@dark) SC_DARK=$arg ;;
			@fw) for ((k = 0; k < arg; k++)); do ev "FW -1 -1 1"; done ;;
			@flash) ev "FLS 150"; sfx boom 60 ;;
			@shake) ev "SHK 500" ;;
			@big) ev "BIG ${arg%% *} 2500 ${arg#* }" ;;
			@music) if [[ $arg == stop ]]; then music_stop; else music "$HANABI/assets/music/$arg.ogg" 0 loop; fi ;;
			@wait) sc_wait "$arg" ;;
			@choice) SC_SKIP=0; sc_choice "$arg" ;;
			@kind) SC_KIND=1 ;;
			esac
			continue
		fi
		if [[ $line == '> '* ]]; then
			sc_say - lav "${line:2}"
			continue
		fi
		nm=${line%%:*} txt=${line#*: }
		case $nm in
		HANA) col=pink ;; REN) col=cyan ;; HIBI) col=gold ;; KUROKAGE) col=red ;; *) col=lav ;;
		esac
		sc_say "${nm// /_}" "$col" "$txt"
	done 3<"$file"
	ev "SAY - lav "
	ev "SAYD 0"
	ev "UC"
	ev "CUT 0"
	return $SC_SKIP
}

# a title card for a chapter
sc_card() { # line1 line2
	render_on
	now_ms
	SC0=$NOW SC_DARK=0
	rsetup $'LC\nS0 2000 0 100000000 24 600 500000 0\nBOSS off 0\nUC\n'
	ev "CUT 0"
	ev "TH ${3:-0} now"
	ev "UC"
	ev "U dim"
	ev "U t c 30% 1 lav $1"
	ev "U t c 39% 3 grad $2"
	ev "U t c 70% 1 dim PRESS ANY KEY"
	local end=$((NOW + 6000))
	key_flush
	while ((NOW < end)); do sc_frame; key 0.03 && break; done
	ev "UC"
}

# ---- chapters ----
story_chapter() { # n -> 0 done, 1 back to menu
	local n=$1 nn file idx rc first= gate boss= place
	printf -v nn '%02d' "$n"
	file=$HANABI/assets/story/$nn.txt
	place=${CH_PLACE[n]} gate=${CH_GATE[n]}
	song_index "${CH_SONG[n]}" || return 1
	idx=$REPLY
	SC_KIND=${CFG_KINDS:n-1:1}
	((SC_KIND)) || SC_KIND=0
	music "$HANABI/assets/music/story.ogg" 0 loop
	sc_card "CHAPTER $n" "${CH_TITLE[n]}" "$place"
	scene_play "$file" before
	((n == 1)) && ((!CFG_INTRO)) && first=1
	if [[ $gate == boss* ]]; then
		boss=${gate#boss }
		boss="${boss%% *}|${boss#* }"
		gate=
	fi
	SC_CLUE=0
	while :; do
		# Ren only gets out of his cage in the last chapter
		AREA_LOCK=$place STORY_PUZ=$gate REN_FREE=$((n == ${#CH_TITLE[@]}))
		run_song "${SONG_FILE[idx]}" "${CH_DIFF[n]}" "$boss" "$first"
		rc=$?
		AREA_LOCK= STORY_PUZ= REN_FREE=0
		case $rc in
		3) continue ;;
		2) render_stop; return 1 ;;
		esac
		run_results "$idx" "${CH_DIFF[n]}" || continue
		break
	done
	CFG_INTRO=1
	# a clue for breaking the seal
	if [[ -n $gate ]]; then
		if ((R_PUZ == 1)); then
			[[ ${CFG_CLUES:n-1:1} == 1 ]] || sc_card "CLUE FOUND" "${CLUE_NAME[n]}" "$place"
			CFG_CLUES=${CFG_CLUES:0:n-1}1${CFG_CLUES:n}
		elif [[ ${CFG_CLUES:n-1:1} != 1 ]]; then
			sc_card "THE SEAL HELD. THE CLUE SLIPPED AWAY..." "PLAY AGAIN LATER" "$place"
		fi
	fi
	SC_CLUE=$((R_PUZ == 1))
	music "$HANABI/assets/music/story.ogg" 0 loop
	scene_play "$file" after
	CFG_KINDS=${CFG_KINDS:0:n-1}$SC_KIND${CFG_KINDS:n}
	((CFG_CHAPTER < n + 1)) && CFG_CHAPTER=$((n + 1))
	config_save
	((n == 16)) && story_ending
	return 0
}

story_ending() {
	local clues kind e
	count1 "$CFG_CLUES"
	clues=$REPLY
	count1 "$CFG_KINDS"
	kind=$REPLY
	if ((clues >= 12 && kind >= 7)); then e=3
	elif ((clues >= 9 && kind >= 5)); then e=2
	elif ((clues >= 9)); then e=1
	else e=0
	fi
	scene_play "$HANABI/assets/story/ending$e.txt"
	CFG_ENDS=${CFG_ENDS:0:e}1${CFG_ENDS:e+1}
	config_save
	count1 "$CFG_ENDS"
	local hint="CLUES $clues/12   KINDNESS $kind/7"
	sc_card "ENDING $((e + 1)) OF 4   ($REPLY FOUND)   $hint" "${ENDING_NAME[e]}" 3
	if ((e < 3)); then
		case $e in
		0) hint="REN NEEDS MORE OF HIS MEMORIES. FIND MORE CLUES." ;;
		1) hint="THE SPIRITS ARE NOT ALL BAD. TRY BEING KINDER." ;;
		2) hint="FIND EVERY CLUE AND HELP EVERY SPIRIT..." ;;
		esac
		sc_card "$hint" "THERE IS MORE TO FIND" 3
	fi
}

# chapter select, one place (act) per page
story_mode() {
	local act sel i n y x t mark col last
	story_load
	songs_scan
	last=$CFG_CHAPTER
	((last > 16)) && last=16
	sel=$(((last - 1) % 4)) act=$(((last - 1) / 4))
	local places=("HOSHIMACHI" "LANTERN STREET" "SAKURA HILL" "FROST SHRINE")
	ui_bg_start "$act"
	while :; do
		count1 "$CFG_CLUES"
		local nc=$REPLY
		count1 "$CFG_ENDS"
		local ne=$REPLY
		local bw=190 bh=98
		((bw > COLS - 4)) && bw=$((COLS - 4))
		local bx=$(((COLS - bw) / 2)) by=$((ROWS - bh / 2 - 8))
		((by < 2)) && by=2
		ev "UC"
		ev "U dim"
		ev "U box $bx $by $bw $bh"
		ev "U t c $((by + 5)) 1 dim STORY   ACT $((act + 1)) OF 4"
		ev "U t c $((by + 14)) 2 gold ${places[act]}"
		for i in 0 1 2 3; do
			n=$((act * 4 + i + 1))
			y=$((by + 33 + i * 11))
			if ((n > CFG_CHAPTER)); then t="? ? ?" col=dark
			else t="$n ${CH_TITLE[n]}" col=white; fi
			((i == sel)) && { [[ $col == dark ]] && col=dim || col=gold; t="> $t"; }
			ev "U t $((bx + 8)) $y 1 $col $t"
			mark=
			if [[ ${CH_GATE[n]} == boss* ]]; then mark="BOSS" col=red
			elif [[ ${CFG_CLUES:n-1:1} == 1 ]]; then mark="CLUE" col=gold
			elif ((n < CFG_CHAPTER)); then mark="----" col=dim
			fi
			[[ -n $mark ]] && ev "U t $((bx + bw - 32)) $y 1 $col $mark"
		done
		ev "U t c $((by + bh - 13)) 1 lav CLUES $nc/12    ENDINGS $ne/4"
		ev "U t c $((by + bh + 3)) 1 dim ENTER: PLAY   LEFT RIGHT: PLACE"
		ui_frame
		key 0.03 || continue
		case $KEY in
		UP | k | w) sel=$(((sel + 3) % 4)); sfx move ;;
		DOWN | j | s) sel=$(((sel + 1) % 4)); sfx move ;;
		LEFT | h | a) act=$(((act + 3) % 4)); ev "TH $act"; sfx move ;;
		RIGHT | l | d) act=$(((act + 1) % 4)); ev "TH $act"; sfx move ;;
		ESC | q | BACK) sfx back; ev "UC"; return ;;
		ENTER | SPACE)
			n=$((act * 4 + sel + 1))
			if ((n > CFG_CHAPTER)); then sfx back; continue; fi
			sfx ok
			ev "UC"
			while story_chapter "$n" && ((n < 16)); do n=$((n + 1)); done
			last=$CFG_CHAPTER
			((last > 16)) && last=16
			act=$(((n - 1) / 4)) sel=$(((n - 1) % 4))
			music "$HANABI/assets/music/menu.ogg" 0 loop
			ui_bg_start "$act"
			;;
		esac
	done
}
