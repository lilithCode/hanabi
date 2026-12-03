# Playing music and sound effects with whatever player the system has

audio_init() {
	PLAYER=
	SEEKER=
	local p
	for p in pw-play paplay ffplay mpv afplay; do
		if command -v "$p" >/dev/null; then
			PLAYER=$p
			break
		fi
	done
	# for menu previews we need a player that can start in the middle
	for p in ffplay mpv; do command -v "$p" >/dev/null && SEEKER=$p && break; done
	MUSIC_PID=
}

# play_cmd <file> [start seconds] [volume 0-100] -> runs the player in the foreground
play_cmd() {
	local f=$1 ss=${2:-0} vol=${3:-100}
	if ((ss > 0)) && [[ -n $SEEKER ]]; then
		case $SEEKER in
		ffplay) exec ffplay -nodisp -autoexit -loglevel quiet -ss "$ss" -volume "$vol" "$f" ;;
		mpv) exec mpv --no-video --really-quiet --start="$ss" --volume="$vol" "$f" ;;
		esac
	fi
	case $PLAYER in
	pw-play) exec pw-play --volume="$(awk -v v="$vol" 'BEGIN { print v / 100 }')" "$f" ;;
	paplay) exec paplay --volume=$((vol * 655)) "$f" ;;
	ffplay) exec ffplay -nodisp -autoexit -loglevel quiet -volume "$vol" "$f" ;;
	mpv) exec mpv --no-video --really-quiet --volume="$vol" "$f" ;;
	afplay) exec afplay -v "$(awk -v v="$vol" 'BEGIN { print v / 100 }')" "$f" ;;
	esac
}

# music <file> [start seconds] [loop]
music() {
	music_stop
	[[ -z $PLAYER || ! -f $1 ]] && return
	local f=$1 ss=${2:-0} loop=$3
	if [[ -n $loop ]]; then
		(
			trap 'kill $kid 2>/dev/null; exit' TERM
			while :; do
				(play_cmd "$f" "$ss" "$CFG_VOLUME") >/dev/null 2>&1 &
				kid=$!
				wait $kid
				ss=0
			done
		) &
	else
		(play_cmd "$f" "$ss" "$CFG_VOLUME") >/dev/null 2>&1 &
	fi
	MUSIC_PID=$!
	MUSIC_FILE=$f
}

music_stop() {
	[[ -z $MUSIC_PID ]] && return
	pkill -TERM -P "$MUSIC_PID" 2>/dev/null
	kill -TERM "$MUSIC_PID" 2>/dev/null
	kill -CONT "$MUSIC_PID" 2>/dev/null
	wait "$MUSIC_PID" 2>/dev/null
	MUSIC_PID= MUSIC_FILE=
}

music_pause() { [[ -n $MUSIC_PID ]] && kill -STOP "$MUSIC_PID" 2>/dev/null; }
music_resume() { [[ -n $MUSIC_PID ]] && kill -CONT "$MUSIC_PID" 2>/dev/null; }

sfx() {
	[[ -z $PLAYER || $CFG_SFX == off ]] && return
	(play_cmd "$HANABI/assets/sfx/$1.ogg" 0 "${2:-70}") >/dev/null 2>&1 &
}

audio_stop_all() {
	music_stop
	local j
	for j in $(jobs -p); do kill "$j" 2>/dev/null; done
}
