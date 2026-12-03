# Settings, high scores, story progress and the list of levels

CONF_DIR=${XDG_CONFIG_HOME:-$HOME/.config}/hanabi
DATA_DIR=${XDG_DATA_HOME:-$HOME/.local/share}/hanabi

config_load() {
	CFG_SPEED=7 CFG_OFFSET=0 CFG_VOLUME=80 CFG_SFX=on CFG_CHAPTER=1 CFG_SEEN="|" CFG_INTRO=0 CFG_CLUES=0000000000000000 CFG_KINDS=0000000000000000 CFG_ENDS=0000
	local k v
	[[ -f $CONF_DIR/config ]] || return 0
	while IFS='=' read -r k v; do
		case $k in
		speed) [[ $v =~ ^[0-9]+$ ]] && CFG_SPEED=$v ;;
		offset) [[ $v =~ ^-?[0-9]+$ ]] && CFG_OFFSET=$v ;;
		volume) [[ $v =~ ^[0-9]+$ ]] && CFG_VOLUME=$v ;;
		sfx) CFG_SFX=$v ;;
		chapter) [[ $v =~ ^[0-9]+$ ]] && CFG_CHAPTER=$v ;;
		seen) CFG_SEEN=$v ;;
		intro) CFG_INTRO=$v ;;
		clues) [[ ${#v} == 16 ]] && CFG_CLUES=$v ;;
		kinds) [[ ${#v} == 16 ]] && CFG_KINDS=$v ;;
		ends) [[ ${#v} == 4 ]] && CFG_ENDS=$v ;;
		esac
	done <"$CONF_DIR/config"
}

config_save() {
	mkdir -p "$CONF_DIR"
	printf '%s\n' "speed=$CFG_SPEED" "offset=$CFG_OFFSET" "volume=$CFG_VOLUME" \
		"sfx=$CFG_SFX" "chapter=$CFG_CHAPTER" "seen=$CFG_SEEN" "intro=$CFG_INTRO" "clues=$CFG_CLUES" "kinds=$CFG_KINDS" "ends=$CFG_ENDS" >"$CONF_DIR/config"
}

# scores file: one line per "id diff" with the best score, accuracy, rank, full combo flag
best_get() { # id diff -> BEST_SCORE BEST_ACC BEST_RANK BEST_FC
	BEST_SCORE=0 BEST_ACC=0 BEST_RANK=- BEST_FC=0
	[[ -f $DATA_DIR/scores ]] || return 1
	local id d s a r f
	while read -r id d s a r f; do
		if [[ $id == "$1" && $d == "$2" ]]; then
			BEST_SCORE=$s BEST_ACC=$a BEST_RANK=$r BEST_FC=$f
			return 0
		fi
	done <"$DATA_DIR/scores"
	return 1
}

# id diff score acc rank fc -> returns 0 if it is a new best
best_put() {
	best_get "$1" "$2"
	(($3 <= BEST_SCORE)) && return 1
	mkdir -p "$DATA_DIR"
	{
		[[ -f $DATA_DIR/scores ]] && awk -v id="$1" -v d="$2" '!($1 == id && $2 == d)' "$DATA_DIR/scores"
		echo "$*"
	} >"$DATA_DIR/scores.tmp"
	mv "$DATA_DIR/scores.tmp" "$DATA_DIR/scores"
	return 0
}

# Fills SONG_* arrays with every level: bundled ones first, then imported ones
songs_scan() {
	SONG_FILE=() SONG_ID=() SONG_TITLE=() SONG_ARTIST=() SONG_BPM=() SONG_LEN=() SONG_PREVIEW=()
	local f k v id n=0 files list
	# bundled songs in their "order", then imported ones
	# (no <(...) here: some machines have no /dev/fd)
	list=$(
		for f in "$HANABI"/maps/*.map; do echo "$(awk '$1 == "order" { print $2; exit }' "$f") $f"; done | sort -n
	)
	files=()
	while read -r k f; do
		[[ -z $f ]] && f=$k
		[[ -n $f ]] && files+=("$f")
	done <<<"$list"
	for f in "$DATA_DIR"/songs/*/*.map; do [[ -f $f ]] && files+=("$f"); done
	for f in "${files[@]}"; do
		[[ -f $f ]] || continue
		id=${f##*/}
		id=${id%.map}
		SONG_FILE[n]=$f SONG_ID[n]=$id SONG_TITLE[n]=$id SONG_ARTIST[n]=unknown SONG_BPM[n]=0 SONG_LEN[n]=0 SONG_PREVIEW[n]=0
		while read -r k v; do
			case $k in
			title) SONG_TITLE[n]=$v ;;
			artist) SONG_ARTIST[n]=$v ;;
			bpm) SONG_BPM[n]=$v ;;
			length) SONG_LEN[n]=$v ;;
			preview) SONG_PREVIEW[n]=$v ;;
			\[*) break ;;
			esac
		done <"$f"
		((SONG_PREVIEW[n] == 0)) && SONG_PREVIEW[n]=$((SONG_LEN[n] / 3))
		n=$((n + 1))
	done
}

song_index() { # id -> REPLY
	local i
	for i in "${!SONG_ID[@]}"; do [[ ${SONG_ID[i]} == "$1" ]] && REPLY=$i && return 0; done
	return 1
}

# map_load <file> <diff>: fills NT (times ms) and NL (lanes), plus MAP_* info
map_load() {
	local file=$1 diff=$2 k v sec=
	NT=() NL=()
	MAP_TITLE= MAP_ARTIST= MAP_AUDIO= MAP_BPM=120 MAP_OFFSET=0 MAP_LEN=0
	while read -r k v; do
		case $k in
		title) MAP_TITLE=$v ;;
		artist) MAP_ARTIST=$v ;;
		audio) MAP_AUDIO=$v ;;
		bpm) MAP_BPM=$v ;;
		offset) MAP_OFFSET=$v ;;
		length) MAP_LEN=$v ;;
		"[$diff]") sec=1 ;;
		\[*) sec= ;;
		[0-9]*) [[ -n $sec ]] && NT+=("$k") NL+=("$v") ;;
		esac
	done <"$file"
	if [[ -f ${file%/*}/$MAP_AUDIO ]]; then
		MAP_AUDIO=${file%/*}/$MAP_AUDIO
	else
		MAP_AUDIO=$HANABI/assets/music/$MAP_AUDIO
	fi
	# beat length in microseconds-free integer math: ms per beat * 1000
	MAP_BEAT=$(awk -v b="$MAP_BPM" 'BEGIN { printf "%d", 60000000 / b }')
	((${#NT[@]} > 0))
}

notes_count() { # file diff -> REPLY
	REPLY=$(awk -v d="[$2]" '$1 == d { f = 1; next } /^\[/ { f = 0 } f && NF == 2' "$1" | wc -l)
	REPLY=${REPLY// /}
}
