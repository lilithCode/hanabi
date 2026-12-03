# The runner: Hibi carries the last spark over the rooftops while the shadow chases her.
# bash runs the game and reads keys, lib/runner.awk draws the pixels.

R_WIN_P=60 R_WIN_G=120 R_WIN_O=190
AIR=600
PLACES=("HOSHIMACHI" "LANTERN STREET" "SAKURA HILL" "FROST SHRINE")
ITEM_NAME=("GOLD COIN" "LUCKY CHARM" "STAR ROCKET" "DARUMA SHIELD" "CURSED ORB" "FIREWORK BOMB" "SPIRIT WISP")

# ---- the renderer ----
render_start() {
	render_stop
	local a=(awk)
	command -v gawk >/dev/null && a=(gawk)
	# mawk reads input in big blocks unless told not to, which would freeze the game
	command -v mawk >/dev/null && a=(mawk -W interactive)
	if [[ -n $RTTY ]] || { [[ -c /dev/tty ]] && { : >/dev/tty; } 2>/dev/null; }; then
		coproc RND { exec "${a[@]}" -v cols="$COLS" -v rows="$ROWS" -v sprites="$HANABI/assets/pixel/sprites.txt" -v tty="${RTTY:-/dev/tty}" -f "$HANABI/lib/runner.awk"; }
	else
		# no /dev/tty: the renderer draws through its stderr, pointed at the screen
		coproc RND { exec "${a[@]}" -v cols="$COLS" -v rows="$ROWS" -v sprites="$HANABI/assets/pixel/sprites.txt" -v tty=/dev/stderr -f "$HANABI/lib/runner.awk" 2>&"${SCREEN_FD:-2}"; }
	fi
	RIN=${RND[1]} ROUT=${RND[0]} RBUSY=0 EVQ=
	printf '%s' "$E[0m$E[2J"
}
render_stop() {
	if [[ -n $RND_PID ]] && kill -0 "$RND_PID" 2>/dev/null; then
		printf 'Q\n' >&"$RIN"
		wait "$RND_PID" 2>/dev/null
	fi
	RND_PID=
}
render_on() { [[ -n $RND_PID ]] && kill -0 "$RND_PID" 2>/dev/null || render_start; }
# ev queues a line for the next frame and remembers the lasting ones,
# so a fresh renderer (after a resize) can be put back the way it was
ev() {
	EVQ+="$*"$'\n'
	case ${1%% *} in
	TH) R_TH=${1% now} ;;
	CUT) R_CUT=$1 ;;
	BOSS) R_BOSS=$1 ;;
	SAY) R_SAY=$1 ;;
	SPOT) R_SPOT=$1 ;;
	GATE) R_GATE=$1 ;;
	UC) R_U= ;;
	U) R_U+="$1"$'\n' ;;
	esac
}
# setup lines for a new scene, kept for a resize
rsetup() {
	R_SETUP=$1 R_TH= R_CUT= R_BOSS= R_SAY= R_SPOT= R_GATE= R_U=
	printf '%s' "$1" >&"$RIN"
}
# the terminal changed size: start the renderer again at the new size
render_resize() {
	term_size
	rsync
	render_start
	printf '%s' "$R_SETUP" >&"$RIN"
	[[ -n $R_TH ]] && printf '%s now\n' "$R_TH" >&"$RIN"
	printf '%s\n' "$R_CUT" "$R_BOSS" "$R_SAY" "$R_SPOT" "$R_GATE" "UC" >&"$RIN"
	printf '%s' "$R_U" >&"$RIN"
	if ((IN_RUN)); then
		local i
		for i in "${!IT_D[@]}"; do printf 'G %s 1\n' "$i" >&"$RIN"; done
		for i in "${!OB_V[@]}"; do printf 'V %s %s\n' "$i" "${OB_V[i]}" >&"$RIN"; done
		for i in "${!OB_J[@]}"; do [[ ${OB_J[i]} == X ]] && printf 'X %s\n' "$i" >&"$RIN"; done
		printf 'D0 %s\n' $((DD / 10)) >&"$RIN"
	fi
}
# sends queued events and a frame, unless the renderer is still busy
rframe() {
	[[ $RESIZED == 1 ]] && render_resize
	if ((RBUSY)); then
		read -t 0 -u "$ROUT" || return 1
		read -r -u "$ROUT" _
		RBUSY=0
	fi
	printf '%sF %s\n' "$EVQ" "$*" >&"$RIN"
	EVQ= RBUSY=1
}
rsync() { ((RBUSY)) && read -r -t 2 -u "$ROUT" _; RBUSY=0; }

# ---- levels ----
# notes become obstacles: 0 jump, 1 slide, 2 shoot. Big gaps get pickups.
level_build() {
	local gap
	case $1 in easy) gap=650 ;; hard) gap=300 ;; *) gap=430 ;; esac
	local obl
	obl=$(
		for i in "${!NT[@]}"; do echo "${NT[i]} ${NL[i]}"; done |
			awk -v gap="$gap" -v first="$2" -v seed="$RANDOM" '
			BEGIN { srand(seed) }
			{ t[n] = $1; l[n] = $2; n++ }
			END {
				len = t[n - 1]
				last = -9999
				for (i = 0; i < n; i++) {
					if (t[i] < 1500) continue
					# calm at the start, busier toward the end: the gap goes from 1.6x to 0.8x
					p = t[i] / len
					g = gap * (1.6 - .8 * p)
					if (g < 280) g = 280
					if (t[i] - last < g) continue
					ty = (l[i] == 3) ? 0 : l[i]
					# new moves come in one at a time: jumps, then slides, then shots
					if (p < .12 && ty != 0) ty = 0
					else if (p < .3 && ty == 2) ty = (rand() < .5) ? 0 : 1
					# early on the same move often repeats, later they mix
					if (p < .5 && m > 0 && rand() < .5 - p) ty = lt
					if (first != "" && m < 6) ty = 0
					lt = ty
					if (last > 0 && t[i] - last > 780 && rand() < .45) {
						r = rand() * 100
						k = r < 40 ? 0 : r < 54 ? 1 : r < 68 ? 3 : r < 78 ? 2 : r < 88 ? 5 : 6
						print "I", int((last + t[i]) / 2), k
					}
					print "O", t[i], ty
					last = t[i]; m++
				}
			}'
	)
	OBL=()
	[[ -n $obl ]] && mapfile -t OBL <<<"$obl"
	OB_T=() OB_Y=() OB_J=() OB_V=() IT_T=() IT_K=() IT_D=()
	local l a b c
	for l in "${OBL[@]}"; do
		read -r a b c <<<"$l"
		if [[ $a == O ]]; then OB_T+=("$b") OB_Y+=("$c"); else IT_T+=("$b") IT_K+=("$c"); fi
	done
	ON=${#OB_T[@]} IN=${#IT_T[@]}
}

level_send() {
	local i lines="LC"$'\n'
	for i in "${!OB_T[@]}"; do lines+="O ${OB_T[i]} ${OB_Y[i]}"$'\n'; done
	for i in "${!OB_V[@]}"; do lines+="V $i ${OB_V[i]}"$'\n'; done
	for i in "${!IT_T[@]}"; do lines+="I ${IT_T[i]} ${IT_K[i]}"$'\n'; done
	lines+="S0 $LOOK 0.3 $RLEN 24 $AIR $MAP_BEAT $MAP_OFFSET"$'\n'
	lines+="TH $AREA now"$'\n'
	local th=$R_TH
	rsetup "$lines"
	R_TH=$th
}

seen() { [[ $CFG_SEEN == *"|$1|"* ]]; }

# ---- scoring ----
fever_on() {
	FEVG=0 FEV_END=$((NOW + 8000)) GLOW=100
	ev "BIG gold 1400 FEVER!"
	ev "SUB white 1400 DOUBLE POINTS"
	ev "FLS 90"
	ev "FW -1 -1 1"
	sfx ok
}

r_hit() { # obstacle quality
	local k=$1 q=$2 base
	OB_J[k]=H
	case $q in 3) base=300 RP=$((RP + 1)) ;; 2) base=200 RG=$((RG + 1)) ;; *) base=100 RO=$((RO + 1)) ;; esac
	RCOMBO=$((RCOMBO + 1))
	((RCOMBO > RMAXC)) && RMAXC=$RCOMBO
	local mult=$RCOMBO pts
	((mult > 100)) && mult=100
	pts=$((base + base * mult / 100))
	if ((FEV_END > NOW)); then
		pts=$((pts * 2))
	else
		FEVG=$((FEVG + q + 1))
		((FEVG >= 100)) && fever_on
	fi
	RSCORE=$((RSCORE + pts))
	DD=$((DD - (q == 3 ? 40 : q == 2 ? 25 : 10)))
	((DD < 0)) && DD=0
	GLOW=$((GLOW + q))
	((GLOW > 100)) && GLOW=100
	ev "H $k $q"
	if [[ -n $P_BOSS ]]; then
		BHITS=$((BHITS + 1))
		ev "BOSS ${P_BOSS%%|*} $((1000 - BHITS * 1000 / ON)) ${P_BOSS#*|}"
	fi
	((RCOMBO % 10 == 0)) && ev "FW -1 -1 0"
	if ((RCOMBO % 50 == 0)); then
		ev "BIG pink 1200 $RCOMBO COMBO!"
		ev "FLS 70"
		ev "FW -1 -1 1"
		ev "FW -1 -1 1"
	fi
}

r_miss() {
	local k=$1
	if ((SHIELD)); then
		SHIELD=0 OB_J[k]=B
		ev "MB $k"
		sfx ok
		return
	fi
	OB_J[k]=M
	RM=$((RM + 1)) RCOMBO=0
	DD=$((DD + R_DRAIN))
	GLOW=$((GLOW - 15))
	((GLOW < 0)) && GLOW=0
	FEVG=$((FEVG - 15))
	((FEVG < 0)) && FEVG=0
	HURT_END=$((NOW + 500))
	ev "M $k"
	sfx back 60
}

# a key: 0 jump, 1 slide, 2 shoot, at song time tk
r_act() {
	local a=$1 tk=$2 k t d shot=0 early=$R_WIN_O
	# the renderer counts 1 jump, 2 slide. A shot keeps her jump or slide going
	((a < 2)) && ACT=$((a + 1)) ACT_T=$NOW ACT_TK=$tk
	# a firework flies to its target, so an early shot still hits
	((a == 2)) && shot=1 early=700
	for ((k = OHEAD; k < ON; k++)); do
		t=${OB_T[k]}
		((t > tk + early + 120)) && break
		[[ -n ${OB_J[k]} || ${OB_Y[k]} != "$a" ]] && continue
		d=$((tk - t))
		d=${d#-}
		if ((t - tk > early)); then
			# early: no judgement yet, it counts if she is still in the air or sliding when it arrives
			break
		elif ((d <= R_WIN_P)); then r_hit "$k" 3
		elif ((d <= R_WIN_G)); then r_hit "$k" 2
		else r_hit "$k" 1
		fi
		shot=0
		break
	done
	((shot)) && ev "SHOT"
}

# ---- pickups and powers ----
r_item() { # index got(1/0)
	local i=$1 got=$2 k=${IT_K[$1]}
	IT_D[i]=1
	ev "G $i $got"
	if ((k == 4)); then
		if ((got)); then
			GLOW=0 DD=$((DD + 150))
			ev "POP red CURSED! LIGHTS OUT"
			sfx fail 50
		else
			RSCORE=$((RSCORE + 300))
			ev "POP green DODGED! +300"
		fi
		return
	fi
	((got)) || return
	sfx ok 60
	if ((k == 0)); then
		# coins also scare the shadow back a little
		local p=2000
		((FEV_END > NOW)) && p=4000
		RSCORE=$((RSCORE + p)) DD=$((DD - 60))
		((DD < 0)) && DD=0
		ev "POP gold +$p"
	else
		# every power works the moment you touch it
		r_use "$k"
	fi
}

r_use() { # power kind
	local k=$1 k2
	sfx ok
	case $k in
	1)
		DD=$((DD - 300))
		((DD < 0)) && DD=0
		ev "BIG cyan 1000 SHADOW PUSHED BACK!"
		ev "FLS 80"
		;;
	2) fever_on ;;
	3)
		SHIELD=1
		ev "BIG cyan 900 SHIELD UP!"
		;;
	5)
		ev "BOMB"
		ev "BIG gold 900 KA-BOOM!"
		for ((k2 = OHEAD; k2 < ON; k2++)); do
			((OB_T[k2] - T > LOOK)) && break
			[[ -z ${OB_J[k2]} ]] && r_hit "$k2" 3
		done
		;;
	6)
		AURA_END=$((NOW + 6000))
		ev "BIG cyan 1000 SPIRIT RUN!"
		ev "SUB white 1000 HIBI DODGES BY HERSELF"
		;;
	esac
}

# ---- first-time help: freeze, spotlight, explain ----
HELP_o00="SAKE BARREL|JUMP OVER IT: UP|PRESS WHEN THE ARROW FLASHES"
HELP_o10="FESTIVAL BANNER|SLIDE UNDER IT: DOWN"
HELP_o20="LANTERN GHOST|KUROKAGE'S YOKAI. SHOOT A|FIREWORK AT IT: SPACE"
HELP_o01="TAIKO DRUM|JUMP OVER IT: UP"
HELP_o11="SHIMENAWA|A SACRED SHRINE ROPE, HUNG LOW.|SLIDE UNDER IT: DOWN"
HELP_o21="UMBRELLA GHOST|A HAUNTED UMBRELLA.|SHOOT IT: SPACE"
HELP_o02="FIRE WHEEL|IT ROLLS FASTER THAN YOU RUN!|JUMP OVER IT: UP"
HELP_o12="CARP KITE|IT HANGS LOW.|SLIDE UNDER IT: DOWN"
HELP_o22="FOX SPIRIT|A TRICKY KITSUNE.|SHOOT IT: SPACE"
HELP_i0="GOLD COIN|JUMP TO GRAB IT: +2000 POINTS|AND THE SHADOW BACKS OFF A BIT"
HELP_i1="LUCKY CHARM|GRAB IT AND THE SHADOW|IS PUSHED BACK RIGHT AWAY"
HELP_i2="STAR ROCKET|JUMP TO GRAB IT.|FEVER STARTS RIGHT AWAY!"
HELP_i3="DARUMA SHIELD|GRAB IT FOR A SHIELD|THAT BLOCKS YOUR NEXT MISS"
HELP_i4="CURSED ORB|DON'T TOUCH IT! JUMP OVER IT.|IT PUTS ALL THE LIGHTS OUT"
HELP_i5="FIREWORK BOMB|JUMP TO GRAB IT. IT BLOWS UP|EVERYTHING ON SCREEN"
HELP_i6="SPIRIT WISP|GRAB IT AND HANA DODGES|BY HERSELF FOR A WHILE"
HELP_s="KUROKAGE, THE SHADOW|IT EATS LIGHT AND WANTS YOUR SPARK.|MISS A STEP AND IT GETS CLOSER.|HIT THE BEAT TO PUSH IT BACK!"

r_explain() { # key spot-target text
	local key=$1 target=$2 text=$3 t0=$NOW now0=$NOW
	CFG_SEEN+="$key|"
	config_save
	((started)) && music_pause
	ev "SPOT $target $text"
	sfx tick 70
	key_flush
	while :; do
		NOW=$now0
		r_state
		rframe "$REPLY"
		now_ms
		key 0.03 || continue
		((NOW - t0 > 500)) && break
	done
	ev "SPOT off"
	now_ms
	r_shift $((NOW - t0))
	((started)) && music_resume
	key_flush
}

# after a freeze, move every clock forward so the song carries on from the same spot
r_shift() {
	P_START=$((P_START + $1)) FEV_END=$((FEV_END + $1)) HURT_END=$((HURT_END + $1)) ACT_T=$((ACT_T + $1)) AURA_END=$((AURA_END + $1))
}

r_keys() { # reads keys until $1 (ms)
	local until=$1 left to k rest tk
	while :; do
		now_ms
		left=$((until - NOW))
		((left <= 0)) && return 0
		printf -v to '0.%03d' "$left"
		IFS= read -rsn1 -t "$to" k || continue
		now_ms
		if [[ $k == "$E" ]]; then
			rest=
			IFS= read -rsn2 -t 0.02 rest
			case $rest in
			'[A' | OA) k=UP ;;
			'[B' | OB) k=DOWN ;;
			'[C' | OC) k=RIGHT ;;
			'[<')
				mouse_read || continue
				# left click jumps, right click shoots, middle slides
				case $MBTN in 0) k=UP ;; 1) k=DOWN ;; *) k=RIGHT ;; esac
				;;
			'') RKEY=ESC; return 1 ;;
			*) continue ;;
			esac
		fi
		RKEY=$k
		[[ -n $R_NOPLAY ]] && return 1
		tk=$((NOW - P_START - CFG_OFFSET))
		case $k in
		UP | w | W | k | K | z | Z) r_act 0 "$tk" ;;
		DOWN | s | S | j | J) r_act 1 "$tk" ;;
		" " | RIGHT | d | D | l | L | x | X | "") r_act 2 "$tk" ;;
		esac
	done
}

r_state() { # the frame line for the renderer, in REPLY
	local pt=$((NOW - ACT_T)) hurt=$((HURT_END - NOW)) fev=$((FEV_END - NOW)) aura=$((AURA_END - NOW)) dist prog inv=$INV---
	((hurt < 0)) && hurt=0
	((fev < 0)) && fev=0
	((aura < 0)) && aura=0
	dist=$(((RLEN - T) * 9 / 1000))
	((dist < 0)) && dist=0
	prog=$((T * 1000 / RLEN))
	((prog < 0)) && prog=0
	((prog > 1000)) && prog=1000
	local rt=${EPOCHREALTIME/[.,]/}
	REPLY="$T $ACT $pt $hurt $((DD / 10)) $GLOW $RCOMBO $RSCORE $fev $FEVG $RMODE $dist $prog $SHIELD $aura ${inv:0:3} $((rt / 1000 % 10000000))"
}

# run_song <map> <diff> [boss] [first]: 0 done (R_FAILED says how), 2 quit, 3 restart
# AREA_LOCK set to a place number keeps the whole run in that place
run_song() {
	local rc
	IN_RUN=1
	run_level "$@"
	rc=$?
	IN_RUN=0
	return $rc
}
run_level() {
	P_DIFF=$2 P_BOSS=$3
	local first=$4
	map_load "$1" "$P_DIFF" || return 2
	level_build "$P_DIFF" "$first"
	((ON == 0)) && return 2
	RLEN=$((OB_T[ON - 1] + 2000))
	LOOK=$((2300 - CFG_SPEED * 120))
	((LOOK < 900)) && LOOK=900
	case $P_DIFF in easy) R_DRAIN=80 R_CREEP=2 ;; hard) R_DRAIN=150 R_CREEP=4 ;; *) R_DRAIN=110 R_CREEP=3 ;; esac
	[[ -n $P_BOSS ]] && R_DRAIN=$((R_DRAIN + 20)) R_CREEP=$((R_CREEP + 1))
	AREA=${AREA_LOCK:-0}

	music_stop
	render_on
	level_send
	ev "UC"
	ev "CUT 0"
	BHITS=0
	if [[ -n $P_BOSS ]]; then ev "BOSS ${P_BOSS%%|*} 1000 ${P_BOSS#*|}"; else ev "BOSS off 0"; fi

	RSCORE=0 RCOMBO=0 RMAXC=0 RP=0 RG=0 RO=0 RM=0 OHEAD=0 VHEAD=0 IHEAD=0 HHEAD=0
	DD=200 GLOW=8 FEVG=0 FEV_END=0 HURT_END=0 AURA_END=0 ACT=0 ACT_T=0 ACT_TK=-99999 RMODE=0 SHIELD=0 INV= NEW_SLOT=-1
	R_FAILED=0 R_NOPLAY= R_PUZ=0 PZ_PEND= PZ_STORY=$STORY_PUZ GATE_T=0
	started=0
	local fin_t=$((OB_T[ON - 1] + 900)) fw_next=0 cdown=3 last_cr=0 caught_t=0 res_t=0 k v a pt inair auto t d

	now_ms
	P_START=$((NOW + 3000))
	ev "D0 20"
	key_flush

	while :; do
		now_ms
		T=$((NOW - P_START - CFG_OFFSET))
		if ((!started && NOW >= P_START)); then
			music "$MAP_AUDIO"
			P_START=$NOW started=1
			T=$((-CFG_OFFSET))
		fi
		if ((T < 0 && cdown > 0 && T >= -cdown * 1000)); then
			ev "BIG white 700 $cdown"
			sfx tick 50
			cdown=$((cdown - 1))
		elif ((cdown == 0 && T >= 0)); then
			ev "BIG gold 600 GO!"
			cdown=-1
		fi

		if ((RMODE == 0)); then
			# the first time ever: meet the shadow
			if ((!P_AUTO && T > -2400)) && ! seen s; then r_explain s "s 0" "$HELP_s"; continue; fi

			# arriving in a new place (free play)
			if [[ -z $AREA_LOCK ]]; then
				a=$((T * 4 / RLEN))
				((a > 3)) && a=3
				if ((a > AREA)); then
					AREA=$a
					case $a in 1) PZ_PEND="memory 4" ;; 2) PZ_PEND=riddle ;; 3) PZ_PEND="lights 3" ;; esac
					PZ_AT=$((NOW + 2600))
					ev "TH $a"
					ev "BIG gold 2200 ${PLACES[a]}"
					ev "SUB white 2200 ARRIVED AT"
					ev "FLS 120"
					ev "FW -1 -1 1"
					ev "FW -1 -1 1"
					sfx ok
				fi
			fi
			# story chapters have their gate halfway
			if [[ -n $PZ_STORY ]] && ((T > RLEN * 45 / 100)); then PZ_PEND=$PZ_STORY PZ_STORY= PZ_AT=$NOW; fi
			# a sealed gate: a spirit gate comes running in, the way to it is cleared
			if [[ -n $PZ_PEND ]] && ((NOW >= PZ_AT && !P_AUTO && !GATE_T)); then
				GATE_T=$((T + LOOK + 300))
				for ((k = OHEAD; k < ON; k++)); do
					((OB_T[k] > GATE_T + 1300)) && break
					if [[ -z ${OB_J[k]} ]] && ((OB_T[k] > GATE_T - 900)); then OB_J[k]=X; ev "X $k"; fi
				done
				ev "GATE $GATE_T"
				ev "POP gold A SPIRIT GATE! RUN IN"
				sfx ok
			fi
			# Hana runs into the gate: the puzzle opens
			if ((GATE_T && T >= GATE_T)); then
				ev "FLS 200"
				puzzle_gate $PZ_PEND
				PZ_PEND= GATE_T=0
				ev "GATE 0"
				continue
			fi
			((P_AUTO)) && PZ_PEND=
			# each place brings its own yokai
			while ((VHEAD < ON && OB_T[VHEAD] - T < LOOK + 400)); do
				case $AREA in
				0) v=0 ;;
				1) v=$((RANDOM % 10 < 7 ? 1 : 0)) ;;
				2) v=$((RANDOM % 10 < 7 ? 2 : 1)) ;;
				*) v=$((RANDOM % 3)) ;;
				esac
				OB_V[VHEAD]=$v
				ev "V $VHEAD $v"
				VHEAD=$((VHEAD + 1))
			done
			# first time help for new obstacles and pickups
			if ((!P_AUTO)); then
				for ((k = HHEAD; k < VHEAD; k++)); do
					((OB_T[k] - T > LOOK * 55 / 100)) && break
					HHEAD=$((k + 1))
					v="o${OB_Y[k]}${OB_V[k]}"
					if [[ -z ${OB_J[k]} ]] && ! seen "$v"; then
						local -n hv=HELP_$v
						r_explain "$v" "o $k" "$hv"
						continue 2
					fi
				done
				for ((k = IHEAD; k < IN; k++)); do
					((IT_T[k] - T > LOOK * 50 / 100)) && break
					[[ -n ${IT_D[k]} ]] && continue
					v="i${IT_K[k]}"
					if ! seen "$v"; then
						local -n hv=HELP_$v
						r_explain "$v" "i $k" "$hv"
						continue 2
					fi
					break
				done
			fi

			# obstacles reaching Hana: fine if she is already jumping or sliding, a miss once too late
			while ((OHEAD < ON)); do
				if [[ -n ${OB_J[OHEAD]} ]]; then OHEAD=$((OHEAD + 1)); continue; fi
				t=${OB_T[OHEAD]}
				((t <= T)) || break
				if ((OB_Y[OHEAD] < 2 && ACT == OB_Y[OHEAD] + 1 && t - ACT_TK < AIR - 60 && t - ACT_TK > -R_WIN_O)); then
					d=$((t - ACT_TK)); d=${d#-}
					if ((d <= R_WIN_P)); then r_hit "$OHEAD" 3
					elif ((d <= R_WIN_G)); then r_hit "$OHEAD" 2
					else r_hit "$OHEAD" 1
					fi
				elif ((t < T - R_WIN_O)); then
					r_miss "$OHEAD"
				else
					break
				fi
				OHEAD=$((OHEAD + 1))
			done
			# demo mode, or the spirit power, presses every key on time
			auto=$P_AUTO
			((AURA_END > NOW)) && auto=1
			if ((auto)); then
				for ((k = OHEAD; k < ON && OB_T[k] <= T; k++)); do
					[[ -z ${OB_J[k]} ]] && r_act "${OB_Y[k]}" "${OB_T[k]}"
				done
			fi
			# pickups reach Hibi
			while ((IHEAD < IN && IT_T[IHEAD] <= T)); do
				if [[ -z ${IT_D[IHEAD]} ]]; then
					k=${IT_K[IHEAD]}
					pt=$((NOW - ACT_T))
					inair=0
					((ACT == 1 && pt > AIR / 10 && pt < AIR * 9 / 10)) && inair=1
					if ((auto)); then
						((k == 4)) && r_item "$IHEAD" 0 || r_item "$IHEAD" 1
					elif ((k == 0 || k == 2 || k == 5)); then
						r_item "$IHEAD" "$inair"
					else
						r_item "$IHEAD" $((!inair))
					fi
				fi
				IHEAD=$((IHEAD + 1))
			done
			# the shadow keeps creeping closer
			if ((T > 0 && NOW - last_cr >= 100)); then
				# the shadow is slower in the first third of the song
				a=$R_CREEP
				((T < RLEN / 3 && a > 1)) && a=$((a - 1))
				((FEV_END < NOW && AURA_END < NOW && OHEAD < ON && OB_T[OHEAD] - T < 1500)) && DD=$((DD + a))
				last_cr=$NOW
			fi
			[[ -n $first ]] && ((DD > 850)) && DD=850
			if ((DD >= 1000)); then
				RMODE=2 caught_t=$NOW R_FAILED=1
				music_stop
				sfx fail
				ev "BIG red 99999 CAUGHT!"
				ev "SHK 400"
			elif ((T > fin_t)); then
				RMODE=3
				ev "FIN $fin_t $((REN_FREE))"
				if [[ -n $P_BOSS ]]; then
					ev "BOSS ${P_BOSS%%|*} 0 ${P_BOSS#*|}"
					ev "BIG gold 2600 SPIRIT DEFEATED!"
				else
					ev "BIG pink 2600 YOU MADE IT!"
				fi
				if ((REN_FREE)); then ev "SUB white 2600 REN IS FREE!"
				else ev "SUB white 2600 REN IS THERE, BUT STILL LOCKED AWAY..."; fi
				fw_next=$NOW
			fi
		fi

		if ((RMODE == 2)); then
			if ((NOW - caught_t > 900 && !res_t)); then
				res_t=1
				local away=$(((RLEN - T) * 9 / 1000))
				((away < 1)) && away=1
				ev "UC"
				ev "U t c 60% 1 white THE SHADOW CAUGHT HANA."
				ev "U t c 68% 1 white ONLY ${away}M TO GO!"
				ev "U t c 78% 1 gold ANY KEY: RUN AGAIN"
				ev "U t c 85% 1 dim ESC: MENU"
				key_flush
				R_NOPLAY=1
			fi
		elif ((RMODE == 3)); then
			if ((NOW >= fw_next && T - fin_t < 6000)); then
				ev "FW -1 -1 1"
				fw_next=$((NOW + 700))
			fi
			((T - fin_t > 4600)) && break
		fi

		r_state
		rframe "$REPLY"
		if ! r_keys $((NOW + 8)); then
			if ((RMODE == 2 && res_t)); then
				ev "UC"
				[[ $RKEY == ESC ]] && return 2
				return 3
			fi
			if [[ $RKEY == ESC ]]; then
				run_pause
				a=$?
				((a >= 2)) && return $a
			fi
		fi
		if [[ $RESIZED == 1 ]]; then
			run_pause
			a=$?
			((a >= 2)) && return $a
		fi
	done

	R_SCORE=$RSCORE R_MAXC=$RMAXC R_NP=$RP R_NG=$RG R_NO=$RO R_NM=$RM R_NN=$ON
	R_ACC=$(((RP * 300 + RG * 200 + RO * 100) * 10000 / (ON * 300)))
	R_FC=0
	((RM == 0)) && R_FC=1
	if ((R_ACC >= 9900)); then R_RANK=SS
	elif ((R_ACC >= 9500)); then R_RANK=S
	elif ((R_ACC >= 9000)); then R_RANK=A
	elif ((R_ACC >= 8000)); then R_RANK=B
	elif ((R_ACC >= 7000)); then R_RANK=C
	else R_RANK=D
	fi
	return 0
}

# pause menu. 0 resume, 2 quit, 3 restart
run_pause() {
	local pstart=$NOW sel=0 items=(RESUME RESTART QUIT) i y bw=90 bh=50
	((started)) && music_pause
	R_NOPLAY=1
	while :; do
		ev "UC"
		ev "U dim"
		ev "U box $((COLS / 2 - bw / 2)) $((ROWS - bh / 2)) $bw $bh"
		ev "U t c $((ROWS - bh / 2 + 6)) 2 pink PAUSED"
		for i in 0 1 2; do
			y=$((ROWS - 4 + i * 9))
			if ((i == sel)); then ev "U t c $y 1 gold > ${items[i]} <"; else ev "U t c $y 1 dim ${items[i]}"; fi
		done
		now_ms
		NOW=$pstart
		r_state
		rframe "$REPLY"
		key 0.05 || continue
		case $KEY in
		UP | k | w) sel=$(((sel + 2) % 3)); sfx move ;;
		DOWN | j | s) sel=$(((sel + 1) % 3)); sfx move ;;
		ESC) sel=0; break ;;
		ENTER | SPACE) break ;;
		esac
	done
	sfx ok
	ev "UC"
	R_NOPLAY=
	if ((sel == 0)); then
		if [[ $RESIZED == 1 ]]; then
			term_size
			rsync
			render_start
			level_send
			ev "D0 $((DD / 10))"
		fi
		now_ms
		local d=$((NOW - pstart))
		P_START=$((P_START + d)) FEV_END=$((FEV_END + d)) HURT_END=$((HURT_END + d)) ACT_T=$((ACT_T + d)) AURA_END=$((AURA_END + d))
		((started)) && music_resume
		return 0
	fi
	music_stop
	((sel == 1)) && return 3
	return 2
}

# results over the fireworks. 0 continue, 1 run again
run_results() { # song index, diff
	local idx=$1 diff=$2 newbest=0 acc fw_next=0 rc=0 fc= bw=120 bh=78
	best_put "${SONG_ID[idx]}" "$diff" "$R_SCORE" "$R_ACC" "$R_RANK" "$R_FC" && newbest=1
	printf -v acc '%d.%02d%%' $((R_ACC / 100)) $((R_ACC % 100))
	((R_FC)) && fc="FULL COMBO!"
	((bw > COLS - 4)) && bw=$((COLS - 4))
	local bx=$((COLS / 2 - bw / 2)) by=$((ROWS - bh / 2))
	ev "UC"
	ev "U dim"
	ev "U box $bx $by $bw $bh"
	ev "U t c $((by + 5)) 1 dim ${SONG_TITLE[idx]^^}  -  ${diff^^}"
	ev "U t $((bx + 10)) $((by + 18)) 5 gold $R_RANK"
	ev "U t $((bx + 52)) $((by + 18)) 1 white SCORE $(printf '%07d' "$R_SCORE")"
	ev "U t $((bx + 52)) $((by + 28)) 1 cyan ACC $acc"
	ev "U t $((bx + 52)) $((by + 38)) 1 lav COMBO $R_MAXC"
	ev "U t $((bx + 52)) $((by + 48)) 1 dim MISS $R_NM"
	[[ -n $fc ]] && ev "U t c $((by + 58)) 1 gold $fc"
	((newbest)) && [[ -z $fc ]] && ev "U t c $((by + 58)) 1 pink NEW BEST!"
	ev "U t c $((by + bh - 10)) 1 white ENTER: NEXT   R: AGAIN"
	RMODE=1
	key_flush
	while :; do
		now_ms
		T=$((NOW - P_START - CFG_OFFSET))
		if ((NOW >= fw_next)); then
			case $R_RANK in SS | S | A) ev "FW -1 -1 1" ;; esac
			fw_next=$((NOW + 700))
		fi
		r_state
		rframe "$REPLY"
		key 0.03 || continue
		case $KEY in
		ENTER | SPACE | ESC) break ;;
		r | R) rc=1; break ;;
		esac
	done
	sfx ok
	music_stop
	ev "UC"
	return $rc
}
