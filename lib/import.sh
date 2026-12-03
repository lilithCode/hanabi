# Turning any audio file into a playable level

# analyze <audio> <title> <artist> <audio name in map> [bpm]  -> map on stdout
analyze() {
	ffmpeg -nostdin -v error -i "$1" -filter_complex \
		"[0:a]aformat=channel_layouts=mono,aresample=11000,asplit=3[a][b][c];
		[a]lowpass=f=160,aformat=channel_layouts=mono[l];
		[b]highpass=f=250,lowpass=f=2500,aformat=channel_layouts=mono[m];
		[c]highpass=f=5000,aformat=channel_layouts=mono[h];
		[l][m][h]amerge=inputs=3,aformat=sample_fmts=s16:channel_layouts=3.0" \
		-f s16le - |
		od -An -v -td2 -w6 |
		awk -v title="$2" -v artist="$3" -v audio="$4" -v bpm="${5:-0}" -f "$HANABI/lib/beatmap.awk"
}

slugify() {
	local s=${1,,}
	s=${s//[^a-z0-9]/_}
	while [[ $s == *__* ]]; do s=${s//__/_}; done
	s=${s#_}
	REPLY=${s%_}
}

# hanabi import <file> [title] [artist]
import_song() {
	local src=$1 title=$2 artist=${3:-unknown} dir pid spin=0 frames='⠋⠙⠹⠸⠼⠴⠦⠧⠇⠏'
	if [[ ! -f $src ]]; then
		echo "No such file: $src" >&2
		return 1
	fi
	if ! command -v ffmpeg >/dev/null; then
		echo "Importing songs needs ffmpeg. Install it first (for example: sudo pacman -S ffmpeg)" >&2
		return 1
	fi
	if [[ -z $title ]]; then
		title=${src##*/}
		title=${title%.*}
		title=${title//_/ }
	fi
	slugify "$title"
	local id=$REPLY
	[[ -z $id ]] && id=song_$RANDOM
	dir="$DATA_DIR/songs/$id"
	mkdir -p "$dir"

	(
		ffmpeg -nostdin -v error -y -i "$src" -vn -ac 2 -ar 44100 -c:a libvorbis -q:a 4 "$dir/$id.ogg" &&
			analyze "$dir/$id.ogg" "$title" "$artist" "$id.ogg" >"$dir/$id.map.tmp" &&
			mv "$dir/$id.map.tmp" "$dir/$id.map"
	) &
	pid=$!
	while kill -0 "$pid" 2>/dev/null; do
		printf '\r\e[38;2;255;110;170m%s\e[0m listening to "%s" and finding the beat...' "${frames:spin++%10:1}" "$title"
		read -rt 0.1 _ </dev/null 2>/dev/null || :
		sleep 0.1 2>/dev/null
	done
	if wait "$pid" && [[ -f $dir/$id.map ]]; then
		local bpm notes
		bpm=$(awk '$1 == "bpm" { print $2 }' "$dir/$id.map")
		notes=$(awk '/^\[hard\]/ { f = 1; next } /^\[/ { f = 0 } f' "$dir/$id.map" | wc -l)
		printf '\r\e[K\e[38;2;120;240;160m✓\e[0m Added "%s"  (%s bpm, %d notes on hard)\n' "$title" "$bpm" "$notes"
		echo "  Find it in Free Play. Level file: $dir/$id.map"
	else
		printf '\r\e[K\e[38;2;255;80;90m✗\e[0m Could not read that file as audio.\n'
		rm -rf "$dir"
		return 1
	fi
}
