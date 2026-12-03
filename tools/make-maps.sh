#!/usr/bin/env bash
# Builds the levels for the bundled songs. Tempos are given by hand so the
# beat grid is exact, the rest is found by the same code as "hanabi import".
set -euo pipefail
HANABI=$(cd "$(dirname "$0")/.." && pwd)
source "$HANABI/lib/import.sh"
cd "$HANABI"

# id|title|bpm|preview start (s)
n=0
while IFS='|' read -r id title bpm preview; do
	n=$((n + 1))
	echo "mapping $title"
	analyze "assets/music/$id.ogg" "$title" "SubspaceAudio" "$id.ogg" "$bpm" |
		awk -v p=$((preview * 1000)) -v n="$n" '{ print } $1 == "length" { print "preview", p; print "order", n }' >"maps/$id.map"
done <<'EOF'
lantern_street|Lantern Street|160|20
paper_moon|Paper Moon|109|24
starfall|Starfall|169|30
yuki_battle|Ice and Fire|98|28
neon_taiko|Neon Taiko|101.9|20
goldfish|Goldfish Scoop|134.86|25
summer_rush|Summer Rush|118.24|18
EOF
