# Puzzle gates. When Hana reaches a new place, a spirit seal blocks the way
# and she has to solve a puzzle. Powers from the bag can help.
# puzzle_gate <memory N | riddle | lights N> sets PZ_RES: 0 solved, 1 failed, 2 blown open

PZ_RIDDLES=(
	"I CLIMB THE DARK SKY|AND FALL AS FLOWERS.|WHAT AM I?;A FIREWORK;A KITE;THE RAIN"
	"I HAVE ONE EYE. I GET|THE OTHER WHEN YOUR|WISH COMES TRUE.;A DARUMA;A NEEDLE;A STORM"
	"THE MORE YOU TAKE,|THE MORE YOU LEAVE|BEHIND. WHAT ARE WE?;FOOTSTEPS;COINS;PHOTOS"
	"3 LANTERNS ARE LIT.|2 GO OUT, YOU LIGHT 4|HOW MANY ARE LIT?;5;9;4"
	"A FOX HAS 9 TAILS. IT|GIVES 3 KITS 1 EACH.|HOW MANY ARE LEFT?;6;3;8"
	"TANUKI BEATS KITSUNE.|KITSUNE BEATS NEKO.|WHO CAME LAST?;NEKO;TANUKI;KITSUNE"
	"WHAT IS HEAVIER, 1KG|OF RICE OR 1KG OF|FEATHERS?;THE SAME;THE RICE;THE FEATHERS"
	"I GLOW IN SUMMER|GRASS BUT I HAVE|NO FIRE. WHAT AM I?;A FIREFLY;A LANTERN;THE MOON"
	"YOU BREAK ME|WHEN YOU SAY|MY NAME.;SILENCE;A PROMISE;A MIRROR"
	"I HAVE KEYS BUT|OPEN NO DOORS.|WHAT AM I?;A PIANO;A SHRINE;A RIVER"
	"WHAT GETS WETTER|THE MORE IT DRIES?;A TOWEL;THE SEA;A FISH"
	"REN IS 7. HANA IS|TWICE HIS AGE. HOW OLD|IS SHE IN 2 YEARS?;16;14;18"
)

pz_layout() { # box height
	PW=$COLS PH=$((ROWS * 2))
	PBW=140
	((PBW > PW - 4)) && PBW=$((PW - 4))
	PBX=$(((PW - PBW) / 2))
	PBH=$1
	PBY=$(((PH - 22 - PBH) / 2))
	((PBY < 2)) && PBY=2
}
pz_ct() { PZU+="U t $((PBX + (PBW - ${#3} * 6 + 1) / 2)) $1 1 $2 $3"$'\n'; }

pz_eff() { # item -> what it does here
	case $1 in
	1) REPLY="SOLVE" ;;
	2) REPLY="+10S" ;;
	3) [[ $PZ_KIND == lights ]] && REPLY="+10S" || REPLY="RETRY" ;;
	5) REPLY="BOOM" ;;
	6) REPLY="HINT" ;;
	esac
}

# the box, the title, the timer and the list of powers on the left
pz_head() { # title desc
	local l y=$((PBY + 15)) i left w lines=()
	PZU="U dim"$'\n'"U box $PBX $PBY $PBW $PBH"$'\n'
	pz_ct $((PBY + 5)) gold "$1"
	[[ -n $2 ]] && IFS='|' read -ra lines <<<"$2"
	for l in "${lines[@]}"; do pz_ct "$y" white "$l"; y=$((y + 9)); done
	w=$((PBW - 12))
	PZU+="U rect $((PBX + 6)) $((PBY + PBH - 6)) $w 2 dark"$'\n'
	if ((PZ_END)); then
		left=$((PZ_END - NOW))
		((left < 0)) && left=0
		((left > PZ_LIM)) && left=$PZ_LIM
		PZU+="U rect $((PBX + 6)) $((PBY + PBH - 6)) $((w * left / PZ_LIM)) 2 $( ((left < 4000)) && echo red || echo cyan)"$'\n'
	fi
	# under the box: a message, or what each power does here
	if ((NOW < PZ_MSGT)); then
		PZU+="U t c $((PBY + PBH + 4)) 1 green $PZ_MSG"$'\n'
	elif ((${#INV})); then
		l=
		for ((i = 0; i < ${#INV}; i++)); do pz_eff "${INV:i:1}"; l+="$((i + 1)):$REPLY  "; done
		PZU+="U t c $((PBY + PBH + 4)) 1 gold POWERS  ${l% }"$'\n'
	else
		PZU+="U t c $((PBY + PBH + 4)) 1 dim NO POWERS. GRAB SOME ON THE WAY!"$'\n'
	fi
}

pz_frame() {
	EVQ+="UC"$'\n'"$PZU"
	local n=$NOW
	NOW=$PZ_NOW0
	r_state
	rframe "$REPLY"
	NOW=$n
}

pz_msg() { PZ_MSG=$1 PZ_MSGT=$((NOW + 1800)); }

# keys 1 2 3 in a puzzle. returns 0 if a power was used
pz_power() {
	local s=$1 k
	((s < ${#INV})) || return 1
	k=${INV:s:1}
	INV=${INV:0:s}${INV:s+1}
	sfx ok
	case $k in
	1) PZ_RES=0; pz_msg "THE LUCKY CHARM GLOWS..." ;;
	2) PZ_END=$((PZ_END + 10000)) PZ_LIM=$((PZ_LIM + 10000)); pz_msg "+10 SECONDS!" ;;
	3) if [[ $PZ_KIND == lights ]]; then PZ_END=$((PZ_END + 10000)) PZ_LIM=$((PZ_LIM + 10000)); pz_msg "+10 SECONDS!"
		else PZ_LIFE=1; pz_msg "DARUMA: ONE MORE TRY"; fi ;;
	5) PZ_RES=2 ;;
	6) PZ_HINT=1; pz_msg "HIBI WHISPERS A HINT..." ;;
	esac
	return 0
}

pz_memory() { # length
	local n=$1 i seq=() inp=0 phase=show step=0 t_next lit=-1 litend=0 c x y z gap cols=(pink gold cyan green) names=(LEFT UP DOWN RIGHT)
	for ((i = 0; i < n; i++)); do seq+=($((RANDOM % 4))); done
	z=3
	((ROWS * 2 < 100)) && z=2
	pz_layout $((34 + 9 * z + 26))
	gap=$(((PBW - 12 - 24 * z) / 3))
	((gap > 18)) && gap=18
	local x0=$((PBX + (PBW - 24 * z - 3 * gap) / 2)) ly=$((PBY + 34))
	now_ms
	t_next=$((NOW + 900))
	while ((PZ_RES < 0)); do
		now_ms
		if [[ $phase == show ]] && ((NOW >= t_next)); then
			if ((lit >= 0)); then lit=-1 t_next=$((NOW + 200)) step=$((step + 1))
			elif ((step < n)); then lit=${seq[step]} t_next=$((NOW + 560)); sfx tick 60
			else
				phase=input inp=0
				((PZ_END)) || PZ_END=$((NOW + 5000 + n * 1500)) PZ_LIM=$((5000 + n * 1500))
			fi
		fi
		[[ $phase == input ]] && ((lit >= 0 && NOW > litend)) && lit=-1
		[[ $phase == input ]] && ((NOW > PZ_END)) && { PZ_RES=1; pz_msg "TOO SLOW!"; break; }
		if ((PZ_HINT)); then PZ_HINT=0 phase=show step=0 lit=-1 t_next=$((NOW + 500)); fi
		pz_head "LANTERN SEAL" "WATCH THE LANTERNS,|THEN REPEAT THEM."
		for i in 0 1 2 3; do
			x=$((x0 + i * (6 * z + gap)))
			PZU+="U lan $x $ly $z ${cols[i]} $((lit == i))"$'\n'
			PZU+="U t $((x + 3 * z - (${#names[i]} * 6 - 1) / 2)) $((ly + 9 * z + 3)) 1 $( ((lit == i)) && echo white || echo dim) ${names[i]}"$'\n'
		done
		y=$((ly + 9 * z + 14))
		if [[ $phase == show ]]; then pz_ct "$y" lav "WATCH..."
		else pz_ct "$y" gold "YOUR TURN  $inp/$n"; fi
		pz_frame
		key 0.03 || continue
		case $KEY in 1 | 2 | 3) pz_power $((KEY - 1)); continue ;; esac
		[[ $phase == input ]] || continue
		case $KEY in LEFT | h | a) c=0 ;; UP | k | w) c=1 ;; DOWN | j | s) c=2 ;; RIGHT | l | d) c=3 ;; *) continue ;; esac
		lit=$c litend=$((NOW + 220))
		if ((c == seq[inp])); then
			inp=$((inp + 1))
			sfx move
			((inp == n)) && PZ_RES=0
		elif ((PZ_LIFE)); then
			PZ_LIFE=0 phase=show step=0 lit=-1 t_next=$((NOW + 700))
			pz_msg "WRONG! THE DARUMA SAVED YOU"
			sfx back
		else
			PZ_RES=1
			pz_msg "WRONG LANTERN!"
		fi
	done
}

pz_riddle() {
	local r=${PZ_RIDDLES[RANDOM % ${#PZ_RIDDLES[@]}]} q ans=() good i j t sel=0 gone=-1 y
	IFS=';' read -r q a b c <<<"$r"
	ans=("$a" "$b" "$c")
	# shuffle the answers, remember where the right one went
	good=0
	for ((i = 2; i > 0; i--)); do
		j=$((RANDOM % (i + 1)))
		t=${ans[i]} ans[i]=${ans[j]} ans[j]=$t
		if ((good == i)); then good=$j; elif ((good == j)); then good=$i; fi
	done
	pz_layout 98
	now_ms
	PZ_END=$((NOW + 25000)) PZ_LIM=25000
	while ((PZ_RES < 0)); do
		now_ms
		((NOW > PZ_END)) && { PZ_RES=1; pz_msg "TIME IS UP!"; break; }
		if ((PZ_HINT)); then
			PZ_HINT=0
			for i in 0 1 2; do ((i != good && i != gone)) && { gone=$i; break; }; done
			((sel == gone)) && sel=$good
		fi
		pz_head "FOX RIDDLE" "$q"
		PZU+="U spr kitsune $((PBX + 4)) $((PBY + 3)) 0 - 1"$'\n'
		for i in 0 1 2; do
			y=$((PBY + 48 + i * 11))
			if ((i == gone)); then PZU+="U t $((PBX + 20)) $y 1 dark   ${ans[i]}"$'\n'
			elif ((i == sel)); then PZU+="U t $((PBX + 20)) $y 1 gold > ${ans[i]}"$'\n'
			else PZU+="U t $((PBX + 20)) $y 1 white   ${ans[i]}"$'\n'; fi
		done
		pz_ct $((PBY + PBH - 15)) dim "ENTER: ANSWER"
		pz_frame
		key 0.03 || continue
		case $KEY in
		1 | 2 | 3) pz_power $((KEY - 1)) ;;
		UP | k | w) sel=$(((sel + 2) % 3)); ((sel == gone)) && sel=$(((sel + 2) % 3)); sfx move ;;
		DOWN | j | s) sel=$(((sel + 1) % 3)); ((sel == gone)) && sel=$(((sel + 1) % 3)); sfx move ;;
		ENTER | SPACE)
			if ((sel == good)); then PZ_RES=0
			elif ((PZ_LIFE)); then PZ_LIFE=0 gone=$sel sel=$good; pz_msg "WRONG! THE DARUMA SAVED YOU"; sfx back
			else PZ_RES=1; pz_msg "THE FOX LAUGHS AT YOU..."; fi
			;;
		esac
	done
}

# lights out on a 3x3 grid of stone lanterns: each press flips it and its neighbours
pz_lights() { # number of scramble presses
	local k=$1 st=111111111 need=0 cur=4 i x y c z=2 cw=16 ch=20 gx gy hint=-1
	pz_flip() {
		local p=$1 r=$(($1 / 3)) q=$(($1 % 3)) j
		for j in $p $((r > 0 ? p - 3 : -1)) $((r < 2 ? p + 3 : -1)) $((q > 0 ? p - 1 : -1)) $((q < 2 ? p + 1 : -1)); do
			((j < 0)) && continue
			st=${st:0:j}$((1 - ${st:j:1}))${st:j+1}
		done
		need=$((need ^ (1 << p)))
	}
	while ((need == 0)) || [[ $st == 111111111 ]]; do
		st=111111111 need=0
		for ((i = 0; i < k; i++)); do pz_flip $((RANDOM % 9)); done
	done
	pz_layout 92
	gx=$((PBX + 8)) gy=$((PBY + 16))
	now_ms
	PZ_END=$((NOW + 40000)) PZ_LIM=40000
	while ((PZ_RES < 0)); do
		now_ms
		((NOW > PZ_END)) && { PZ_RES=1; pz_msg "TIME IS UP!"; break; }
		if ((PZ_HINT)); then
			PZ_HINT=0
			for ((i = 0; i < 9; i++)); do ((need >> i & 1)) && { hint=$i; break; }; done
		fi
		pz_head "STONE LANTERNS" ""
		for ((i = 0; i < 9; i++)); do
			x=$((gx + i % 3 * cw)) y=$((gy + i / 3 * ch))
			PZU+="U lan $((x + 2)) $y $z gold ${st:i:1}"$'\n'
			((i == hint)) && PZU+="U frame $((x + 1)) $((y - 1)) $((cw - 2)) $ch cyan"$'\n'
			((i == cur)) && PZU+="U frame $x $((y - 2)) $cw $((ch + 2)) pink"$'\n'
		done
		x=$((gx + 3 * cw + 6))
		y=$((PBY + 18))
		for c in "LIGHT ALL 9" "LANTERNS." "" "EACH PRESS" "FLIPS IT AND" "THE ONES" "NEXT TO IT."; do
			[[ -n $c ]] && PZU+="U t $x $y 1 white $c"$'\n'
			y=$((y + 8))
		done
		pz_ct $((PBY + PBH - 15)) dim "ARROWS + ENTER"
		pz_frame
		key 0.03 || continue
		case $KEY in
		1 | 2 | 3) pz_power $((KEY - 1)) ;;
		LEFT | h | a) ((cur % 3 > 0)) && cur=$((cur - 1)); sfx move ;;
		RIGHT | l | d) ((cur % 3 < 2)) && cur=$((cur + 1)); sfx move ;;
		UP | k | w) ((cur > 2)) && cur=$((cur - 3)); sfx move ;;
		DOWN | j | s) ((cur < 6)) && cur=$((cur + 3)); sfx move ;;
		ENTER | SPACE)
			pz_flip "$cur"
			((cur == hint)) && hint=-1
			sfx tick 60
			[[ $st == 111111111 ]] && PZ_RES=0
			;;
		esac
	done
}

puzzle_gate() { # kind [arg]
	local t0
	PZ_KIND=$1 PZ_RES=-1 PZ_HINT=0 PZ_LIFE=0 PZ_END=0 PZ_LIM=1 PZ_MSG= PZ_MSGT=0
	now_ms
	t0=$NOW PZ_NOW0=$NOW
	((started)) && music_pause
	sfx boom
	key_flush
	case $1 in
	memory) pz_memory "${2:-4}" ;;
	riddle) pz_riddle ;;
	lights) pz_lights "${2:-3}" ;;
	esac
	# the result, shown over the frozen world for a moment
	now_ms
	local end=$((NOW + 1500))
	EVQ+="UC"$'\n'
	case $PZ_RES in
	0)
		local k=$((RANDOM % 5)) items=(1 2 3 5 6)
		k=${items[k]}
		RSCORE=$((RSCORE + 5000)) DD=$((DD - 300)) GLOW=100
		((DD < 0)) && DD=0
		ev "BIG gold 1500 SEAL BROKEN!"
		if ((${#INV} < 3)); then INV+=$k; ev "SUB white 1500 +5000  AND A ${ITEM_NAME[k]}"
		else ev "SUB white 1500 +5000"; fi
		ev "FW -1 -1 1"
		sfx ok
		;;
	2)
		ev "BIG gold 1500 KA-BOOM!"
		ev "SUB white 1500 THE GATE IS BLOWN OPEN"
		ev "BOMB"
		;;
	*)
		DD=$((DD + 250)) GLOW=$((GLOW / 2))
		((DD > 950)) && DD=950
		ev "BIG red 1500 THE SEAL HOLDS..."
		ev "SUB white 1500 ${PZ_MSG:-THE SHADOW COMES CLOSER}"
		ev "SHK 300"
		sfx fail 60
		;;
	esac
	while ((NOW < end)); do
		NOW=$PZ_NOW0
		r_state
		rframe "$REPLY"
		key 0.03
		now_ms
	done
	key_flush
	r_shift $((NOW - t0))
	((started)) && music_resume
	R_PUZ=$((PZ_RES == 0 ? 1 : 2))
}
