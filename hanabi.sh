#!/usr/bin/env bash
# hanabi.sh - an anime rhythm game for the terminal

if ((BASH_VERSINFO[0] < 5)); then
	echo "hanabi needs bash 5 or newer (you have $BASH_VERSION)." >&2
	echo "On macOS: brew install bash, then run it with that bash." >&2
	exit 1
fi

HANABI=$(cd "$(dirname "$(readlink -f "${BASH_SOURCE[0]}" 2>/dev/null || echo "${BASH_SOURCE[0]}")")" && pwd)
VERSION=1.0.0

for f in screen audio data run puzzle import menus story; do
	# shellcheck source=/dev/null
	source "$HANABI/lib/$f.sh"
done

usage() {
	cat <<EOF
hanabi $VERSION - run across a festival night to find your brother

  hanabi                      start the game
  hanabi play <song> [diff]   jump straight into a song (easy, normal, hard)
  hanabi demo [song] [diff]   watch the game play a song by itself
  hanabi import <file> [title] [artist]
                              turn any song (mp3, ogg, wav, flac...) into a level
  hanabi songs                list all songs
  hanabi reset                forget scores and story progress
  hanabi help                 show this

Keys: Space/Up jump, Down slide, Right firework, 1 2 3 powers, Esc pause.
EOF
}

check_tools() {
	local missing=()
	command -v awk >/dev/null || missing+=(awk)
	command -v stty >/dev/null || missing+=(stty)
	if ((${#missing[@]})); then
		echo "hanabi needs: ${missing[*]}" >&2
		exit 1
	fi
	[[ -t 0 && -t 1 ]] || { echo "hanabi has to run in a terminal." >&2; exit 1; }
}

main() {
	config_load
	audio_init
	case $1 in
	help | -h | --help) usage ;;
	version | -v | --version) echo "hanabi $VERSION" ;;
	import)
		shift
		[[ -z $1 ]] && { echo "usage: hanabi import <audio file> [title] [artist]" >&2; exit 1; }
		import_song "$@"
		;;
	songs)
		songs_scan
		local i
		for i in "${!SONG_ID[@]}"; do
			printf '  %-16s %-22s %s bpm\n' "${SONG_ID[i]}" "${SONG_TITLE[i]}" "${SONG_BPM[i]%.*}"
		done
		;;
	reset)
		read -rp "Delete all scores and story progress? [y/N] " a
		[[ $a == [yY]* ]] && rm -f "$DATA_DIR/scores" "$CONF_DIR/config" && echo "Done."
		;;
	play | demo)
		check_tools
		songs_scan
		local want=$2
		[[ $1 == demo ]] && P_AUTO=1 && want=${2:-starfall}
		song_index "$want" || { echo "No song called '$want'. Try: hanabi songs" >&2; exit 1; }
		local idx=$REPLY diff=${3:-normal}
		[[ $1 == demo ]] && diff=${3:-hard}
		term_init
		((COLS < 100 || ROWS < 30)) && { screen_too_small; key 5; exit 1; }
		while :; do
			run_song "${SONG_FILE[idx]}" "$diff"
			case $? in
			3) continue ;;
			2) break ;;
			esac
			if ((P_AUTO)); then render_stop; break; fi
			run_results "$idx" "$diff" && break
		done
		;;
	"")
		check_tools
		term_init
		title_screen
		;;
	*)
		usage
		exit 1
		;;
	esac
}

main "$@"
