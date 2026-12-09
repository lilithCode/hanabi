#!/usr/bin/env bash
# Builds the files for a GitHub release into dist/:
#   hanabi                 the whole game in one file, unpacks itself on first run
#   hanabi-linux.tar.gz    the game folder
set -e
cd "$(dirname "$0")/.."
files=(hanabi.sh install.sh lib maps assets tools CREDITS.md LICENSE README.md)
rm -rf dist && mkdir dist

git archive --format=tar --prefix=hanabi/ HEAD -- "${files[@]}" | gzip -9n >dist/hanabi-linux.tar.gz

git archive --format=tar HEAD -- "${files[@]}" | gzip -9n >dist/game.tar.gz
id=$(sha256sum dist/game.tar.gz | cut -c1-12)
{
	cat <<EOF
#!/usr/bin/env bash
# hanabi.sh in one file. The first run unpacks the game, after that it just starts it.
dir=\${XDG_DATA_HOME:-\$HOME/.local/share}/hanabi/game-$id
if [[ ! -f \$dir/hanabi.sh ]]; then
	tmp=\$dir.\$\$
	mkdir -p "\$tmp" || exit 1
	n=\$(awk '/^__GAME__\$/ { print NR + 1; exit }' "\$0")
	if ! tail -n +"\$n" "\$0" | tar -xz -C "\$tmp"; then
		rm -rf "\$tmp"
		echo "hanabi: could not unpack the game into \$dir" >&2
		exit 1
	fi
	mv "\$tmp" "\$dir" 2>/dev/null || rm -rf "\$tmp"
fi
exec "\$dir/hanabi.sh" "\$@"
__GAME__
EOF
	cat dist/game.tar.gz
} >dist/hanabi
rm dist/game.tar.gz
chmod +x dist/hanabi
ls -lh dist
