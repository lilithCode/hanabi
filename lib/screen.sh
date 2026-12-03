# Terminal setup and keyboard input

E=$'\e'

term_init() {
	# a copy of the screen, for the renderer when there is no /dev/tty
	exec {SCREEN_FD}>&1
	OLD_STTY=$(stty -g)
	stty -echo -icanon min 1 time 0
	# mouse clicks come in as keys too
	printf '%s' "$E[?1049h$E[?25l$E[?7l$E[?1000h$E[?1006h$E[2J"
	trap term_quit EXIT
	trap 'RESIZED=1' WINCH
	trap 'exit 130' INT TERM
	term_size
}

term_quit() {
	audio_stop_all 2>/dev/null
	render_stop 2>/dev/null
	printf '%s' "$E[0m$E[2J$E[?1000l$E[?1006l$E[?7h$E[?25h$E[?1049l"
	[[ -n $OLD_STTY ]] && stty "$OLD_STTY"
}

term_size() {
	local s
	s=$(stty size)
	ROWS=${s% *} COLS=${s#* }
	RESIZED=0
}

now_ms() { NOW=$((${EPOCHREALTIME/[.,]/} / 1000)); }

# Reads one key into KEY, waiting at most $1 seconds. Returns 1 on timeout.
# Arrow keys come back as UP DOWN LEFT RIGHT, plus ENTER SPACE ESC BACK.
key() {
	local k rest
	KEY=
	IFS= read -rsn1 -t "${1:-0.05}" k || return 1
	case $k in
	"$E")
		rest=
		IFS= read -rsn2 -t 0.02 rest
		case $rest in
		'[A' | 'OA') KEY=UP ;;
		'[B' | 'OB') KEY=DOWN ;;
		'[C' | 'OC') KEY=RIGHT ;;
		'[D' | 'OD') KEY=LEFT ;;
		'[<')
			mouse_read || return 1
			KEY=ENTER ;;
		'') KEY=ESC ;;
		*) KEY=OTHER; IFS= read -rsn8 -t 0.002 rest ;;
		esac ;;
	'') KEY=ENTER ;;
	' ') KEY=SPACE ;;
	$'\x7f' | $'\b') KEY=BACK ;;
	*) KEY=$k ;;
	esac
	return 0
}

# reads the rest of a mouse report. MBTN is the button, fails for releases and scrolling
mouse_read() {
	local m= c
	while IFS= read -rsn1 -t 0.01 c; do
		m+=$c
		[[ $c == [Mm] ]] && break
	done
	MBTN=${m%%;*}
	[[ $m == *M && $MBTN =~ ^[0-2]$ ]]
}

# drop keys that piled up while we were busy
key_flush() { while IFS= read -rsn1 -t 0.001 _; do :; done; }

screen_too_small() {
	local msg="Make the terminal bigger: at least 100x30 (now ${COLS}x$ROWS)"
	printf '%s' "$E[0m$E[2J$E[$((ROWS / 2));$(((COLS - ${#msg}) / 2 + 1))H$msg"
}
